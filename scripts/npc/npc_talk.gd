class_name NpcTalk
extends Node
## NPC conversation (a child of heist.gd). While the heist is quiet:
## - Two calm guards who meet on patrol stop and chat: they stand still and are
##   slower to notice anyone (Guard.CHAT_FOCUS), a gap the crew can use. Two
##   customers standing about gossip.
## - Some chats are intel: true facts about tonight's job (NpcLines), so casing
##   unmasked and listening pays.
## - Unmasked, you can chat with customers (CrowdRead), guards and staff (here):
##   they answer in character and sometimes let the job slip (more often to a
##   Smooth Talker). A guard you chat with stops for it; he won't be held up for
##   long (CHAT_LIMIT).
## The host decides; every peer shows the lines as speech bubbles over the
## speaker and, within HEAR_RANGE, as captions. Nothing else is synced here:
## the NPCs' own chat state is (Guard.chatting, Civilian.activity).

const TICK := 0.5
## How close two NPCs stand to strike up a chat, and the chance per tick.
const MEET_RANGE := 3.2
const MEET_CHANCE := 0.3
## Seconds before the same NPC chats with someone again.
const COOLDOWN_MIN := 50.0
const COOLDOWN_MAX := 90.0
## Chance a chat is intel, when the job's facts allow it.
const GUARD_INTEL_CHANCE := 0.4
const CIVILIAN_INTEL_CHANCE := 0.2
## Player chat: hold E this long (host-checked), from this close.
const CHAT_TIME := 0.4
const CHAT_RANGE := 3.5
const CHAT_INTEL_CHANCE := 0.2
const SMOOTH_INTEL_CHANCE := 0.55
## A guard stops this long when you chat.
const GUARD_PAUSE := 3.5
## Anyone answers properly (and stops) at most this many times a minute; then
## they brush you off, so nobody can be pinned in place or farmed for intel.
const CHAT_LIMIT := 3
## Bubbles and captions reach this far.
const HEAR_RANGE := 14.0

var heist: Node
## Tests switch the whole thing off.
var enabled := true

var _t := 0.0
var _rng := RandomNumberGenerator.new()
## Host: running chats: {members: [Node3D, Node3D], lines: [[fmt, args]], i, next}.
var _chats: Array[Dictionary] = []
## Host: npc instance id -> seconds of cooldown left.
var _cooldown := {}
## Host: npc instance id -> [times the crew chatted them up this minute].
var _pestered := {}
## Host: chats already heard this heist (their first line), so they don't repeat.
var _heard := {}


func _ready() -> void:
	add_to_group("interaction_providers")
	add_to_group("npc_talk")
	if heist != null:
		heist.heist_started.connect(reset)


func reset() -> void:
	chats_started = 0
	for c in _chats:
		_end(c)
	_chats.clear()
	_cooldown.clear()
	_pestered.clear()
	_heard.clear()
	_rng.seed = hash(int(heist.get("layout_seed")) if heist != null else 0)


# --- Pure rules (unit-tested) -------------------------------------------------------

## NPCs strike up chats on their own except on layout seed 0 (tests, scripted
## dev runs, --seed=0) and in the tutorial warehouse, which must play the same
## every time (as drill jams and temperaments). Pure.
static func meets_allowed(layout_seed: int, level_id: String) -> bool:
	return layout_seed != 0 and level_id != "training"


## The job facts lines may use: {"item", "where"}, or {} with no job. Pure.
static func job_facts(job: Dictionary) -> Dictionary:
	if job.is_empty() or str(job.get("name", "")) == "" or str(job.get("where", "")) == "":
		return {}
	return {"item": job.name, "where": job.where}


## Everything intel may mention (NpcLines): the job while it's still to do
## (not done or lost: lines stay true), the surprise planned and not yet fired
## (the brief doesn't say), and how many guards are awake. Pure.
static func facts_for(job: Dictionary, job_open: bool, surprise: String, guards_awake: int) -> Dictionary:
	var f := job_facts(job) if job_open else {}
	if surprise != "":
		f[surprise] = "yes"
	if guards_awake > 0:
		f["guards"] = str(guards_awake)
	return f


## Pick a chat for two guards or two civilians: intel when the roll says so and
## the facts allow, else banter. Returns [[fmt, args], ...]. Pure.
static func pick_chat(kind: String, facts: Dictionary, intel_roll: float, pick_roll: float) -> Array:
	var intel: Array = NpcLines.GUARD_INTEL if kind == "guard" else NpcLines.CIVILIAN_INTEL
	var chance := GUARD_INTEL_CHANCE if kind == "guard" else CIVILIAN_INTEL_CHANCE
	if intel_roll < chance and not facts.is_empty():
		var filled := NpcLines.fill_chat(intel[mini(int(pick_roll * intel.size()), intel.size() - 1)], facts)
		if not filled.is_empty():
			return filled
	var banter: Array = NpcLines.GUARD_CHATS if kind == "guard" else NpcLines.CIVILIAN_CHATS
	return NpcLines.fill_chat(banter[mini(int(pick_roll * banter.size()), banter.size() - 1)], {})


## What an NPC says when the crew chats them up: [fmt, args]. `kind` is
## "guard", "staff" or "civilian"; `who` the temperament or the staff role;
## `busy` = chatted to enough this minute (CHAT_LIMIT): a brush-off, no intel. Pure.
static func reply(kind: String, who: String, facts: Dictionary, busy: bool, intel_roll: float,
		pick_roll: float, smooth := false) -> Array:
	if busy:
		return _pick(NpcLines.CHAT_GUARD_BUSY if kind == "guard" else NpcLines.CHAT_CIVILIAN_BUSY, pick_roll)
	var bold := kind == "civilian" and who == "bold"  # bold people give nothing away
	var chance := SMOOTH_INTEL_CHANCE if smooth else CHAT_INTEL_CHANCE
	if not bold and not facts.is_empty() and intel_roll < chance:
		var options: Array = NpcLines.CHAT_INTEL.filter(func(l) -> bool: return not NpcLines.fill(l, facts).is_empty())
		if not options.is_empty():
			return NpcLines.fill(_pick_raw(options, pick_roll), facts)
	match kind:
		"guard":
			return _pick(NpcLines.CHAT_GUARD, pick_roll)
		"staff":
			return _pick(NpcLines.CHAT_STAFF.get(who, NpcLines.CHAT_STAFF.teller), pick_roll)
	return _pick(NpcLines.CHAT_CIVILIAN.get(who, NpcLines.CHAT_CIVILIAN.calm), pick_roll)


static func _pick_raw(list: Array, roll: float):
	return list[mini(int(roll * list.size()), list.size() - 1)]


static func _pick(list: Array, roll: float) -> Array:
	return NpcLines.fill(_pick_raw(list, roll), {})


## "civilian", "staff" (tellers, managers, dealers, clerks…) or "guard".
## Civilians are checked first: hostages have is_out too.
static func kind_of(npc: Node) -> String:
	if npc is Civilian:
		return "staff" if npc.staff else "civilian"
	if npc is Teller:
		return "staff"
	return "guard"


## Caption speaker name for an NPC kind/role, shared with the barks ("Guard",
## "Civilian", "Teller", "Pit boss"…); translated where shown.
static func speaker_name(kind: String, role: String) -> String:
	var key := role if kind == "staff" else kind
	return Barks.SPEAKERS.get(key, NpcLines.SPEAKERS.get(key, role.capitalize()))


# --- Host: chats between NPCs -------------------------------------------------------

func _physics_process(delta: float) -> void:
	if heist == null or not multiplayer.is_server() or not enabled:
		return
	for k in _cooldown.keys():
		_cooldown[k] -= delta
		if _cooldown[k] <= 0.0:
			_cooldown.erase(k)
	_step_chats(delta)
	_t += delta
	if _t < TICK:
		return
	_t = 0.0
	if heist.state != heist.State.CASING or heist.level == null or not meets_allowed(int(heist.layout_seed), heist.level_id):
		return
	_try_meet(heist.level.guards, "guard")
	_try_meet(heist.get_civilians(), "civilian")


func _try_meet(npcs: Array, kind: String) -> void:
	for i in npcs.size():
		var a: Node3D = npcs[i]
		if not _free(a):
			continue
		for j in range(i + 1, npcs.size()):
			var b: Node3D = npcs[j]
			if not _free(b) or a.global_position.distance_to(b.global_position) > MEET_RANGE:
				continue
			if not _in_sight(a, b):
				continue  # a wall between them: no chat through it
			if _rng.randf() > MEET_CHANCE:
				continue
			var lines := _fresh_chat(kind)
			if not lines.is_empty():
				_begin([a, b], lines)
			return


## A chat nobody's heard yet this heist, if there's one left (a few tries).
func _fresh_chat(kind: String) -> Array:
	var lines: Array = []
	for attempt in 6:
		lines = pick_chat(kind, _facts(), _rng.randf(), _rng.randf())
		if not lines.is_empty() and not _heard.has(lines[0][0]):
			break
	if not lines.is_empty():
		_heard[lines[0][0]] = true
	return lines


## Host: nothing solid between two NPCs at chest height (walls and closed doors).
func _in_sight(a: Node3D, b: Node3D) -> bool:
	if not a.is_inside_tree():
		return false
	var from := a.global_position + Vector3(0, 1.3, 0)
	var to := b.global_position + Vector3(0, 1.3, 0)
	var q := PhysicsRayQueryParameters3D.create(from, to, DoorSwing.SIGHT_MASK)
	q.exclude = [a.get_rid(), b.get_rid()]
	return a.get_world_3d().direct_space_state.intersect_ray(q).is_empty()


func _free(npc: Node3D) -> bool:
	return is_instance_valid(npc) and npc.has_method("can_chat") and npc.can_chat() \
		and not _cooldown.has(npc.get_instance_id())


func _begin(members: Array, lines: Array) -> void:
	chats_started += 1
	var total := 0.0
	for l in lines:
		total += NpcLines.line_time(I18n.t(l[0]))
	for k in 2:
		var me: Node3D = members[k]
		me.start_chat(members[1 - k].global_position, total + 0.5)
	_chats.append({"members": members, "lines": lines, "i": 0, "next": 0.0})
	print("[npc-talk] %s and %s chat (%d lines): %s" % [members[0].name, members[1].name, lines.size(), I18n.t(lines[0][0])])


func _step_chats(delta: float) -> void:
	for c in _chats.duplicate():
		var broken := false
		for m in c.members:
			# Gone, done, or pulled away (a customer held up, tied, witnessing…).
			if not is_instance_valid(m) or m.chat_left <= 0.0 or (m is Civilian and m.cstate != Civilian.CState.IDLE):
				broken = true
		if broken or heist.state != heist.State.CASING:
			_end(c)
			_chats.erase(c)
			continue
		c.next -= delta
		if c.next > 0.0:
			continue
		if c.i >= c.lines.size():
			_end(c)
			_chats.erase(c)
			continue
		var line: Array = c.lines[c.i]
		var speaker: Node3D = c.members[c.i % 2]
		var secs := NpcLines.line_time(I18n.t(line[0]))
		say(speaker, I18n.pack(line[0], line[1]), secs)
		c.i += 1
		c.next = secs


func _end(c: Dictionary) -> void:
	for m in c.members:
		if is_instance_valid(m):
			m.end_chat()
			_cooldown[m.get_instance_id()] = _rng.randf_range(COOLDOWN_MIN, COOLDOWN_MAX)


func _job() -> Dictionary:
	var job = heist.get_job() if heist.has_method("get_job") else null
	return job.current if job != null else {}


## Host: this heist's facts for intel (facts_for).
func _facts() -> Dictionary:
	var job = heist.get_job() if heist.has_method("get_job") else null
	var open: bool = job != null and not job.done and not job.lost
	var surprise := ""
	var sur := heist.get_node_or_null("Surprises")
	if sur != null and sur.enabled() and sur.planned != "" and sur.active == "" and not sur.get("_fired"):
		surprise = sur.planned
	var awake := 0
	if heist.level != null:
		for g in heist.level.guards:
			if is_instance_valid(g) and not g.police and not g.is_out():
				awake += 1
	return facts_for(_job(), open, surprise, awake)


## Host: is anyone chatting right now (tests, the overlay)?
func chat_count() -> int:
	return _chats.size()


## Host: NPC-to-NPC chats started since the heist began (tests, scenarios).
var chats_started := 0


# --- Player chat: guards and staff (customers come through CrowdRead) ----------------

func get_interaction(target: String, peer: int) -> Dictionary:
	if heist == null or not heist.is_unmasked(peer) or heist.state != heist.State.CASING:
		return {}
	var npc := _npc_for(target)
	var me: Node3D = heist.get_player(peer)
	if npc == null or me == null or me.global_position.distance_to(npc.global_position) > CHAT_RANGE:
		return {}
	var kind := kind_of(npc)
	if kind == "civilian":
		return {}  # CrowdRead offers the chat, with the temperament read
	if npc is Civilian and npc.cstate != Civilian.CState.IDLE:
		return {}  # staff who've seen something aren't chatting
	if kind == "guard" and (npc.is_out() or npc.alerted or npc.police):
		return {}
	return {"prompt": tr("Chat with the %s") % tr("guard" if kind == "guard" else npc.role_name), "time": CHAT_TIME}


@rpc("any_peer", "call_local", "reliable")
func request_interact(target: String) -> void:
	if not multiplayer.is_server():
		return
	var sender := multiplayer.get_remote_sender_id()
	if sender == 0:
		sender = multiplayer.get_unique_id()
	if get_interaction(target, sender).is_empty() or not heist.hold_ok(sender, target, CHAT_TIME):
		return
	chat_with(sender, _npc_for(target))


## Host: `peer` chats `npc` up (guard, staff or civilian): it turns to them and
## answers. Called by request_interact and CrowdRead.
func chat_with(peer: int, npc: Node3D) -> void:
	var me: Node3D = heist.get_player(peer)
	if npc == null or me == null:
		return
	var kind := kind_of(npc)
	var id := npc.get_instance_id()
	var now := Time.get_ticks_msec() / 1000.0
	var times: Array = _pestered.get(id, []).filter(func(t: float) -> bool: return now - t < 60.0)
	var busy := times.size() >= CHAT_LIMIT  # pestered: a brush-off, no pause, no intel
	times.append(now)
	_pestered[id] = times
	var who := ""
	if npc is Civilian:
		who = npc.role_name if kind == "staff" else npc.temperament
		if not busy and npc.cstate == Civilian.CState.IDLE and npc.chat_left <= 0.0:
			npc.start_chat(me.global_position, 3.0)  # stops to answer
	elif kind == "guard":
		if not busy and npc.can_chat():
			npc.start_chat(me.global_position, GUARD_PAUSE)
	else:
		who = npc.role_name
	var smooth := Perks.has(me, "perk_smooth_talker")
	var line := reply(kind, who, _facts(), busy, _rng.randf(), _rng.randf(), smooth)
	say(npc, I18n.pack(line[0], line[1]), NpcLines.line_time(I18n.t(line[0])))
	heist.heist_event.emit("npc_chat", {"by": peer, "npc": str(npc.name), "kind": kind})


func _npc_for(target: String) -> Node3D:
	if heist == null or heist.level == null:
		return null
	if target.begins_with("guard:"):
		for g in heist.level.guards:
			if g.name == target.substr(6):
				return g
		return null
	if target.begins_with("civ:"):
		for c in heist.get_civilians():
			if c.name == target.substr(4):
				return c
		return null
	for n in get_tree().get_nodes_in_group("interaction_providers"):
		if n is Teller and n.interact_id == target:
			return n
	return null


# --- Every peer: speech bubbles and captions ----------------------------------------

## Host: `npc` says `packed` (I18n.pack) for `secs`, to everyone.
func say(npc: Node3D, packed: String, secs: float) -> void:
	_show.rpc(heist.get_path_to(npc), packed, secs)


@rpc("authority", "call_local", "reliable")
func _show(path: NodePath, packed: String, secs: float) -> void:
	if heist == null:
		return
	var npc := heist.get_node_or_null(path) as Node3D
	if npc == null:
		return
	show_line(npc, I18n.show(packed), secs)


## This peer only: `text` (already in the player's language, or an AI line) as a
## bubble over `npc` and, within HEAR_RANGE, a caption. NpcVoice uses it (#383).
func show_line(npc: Node3D, text: String, secs: float) -> void:
	if heist == null or npc == null:
		return
	_bubble(npc, text, secs)
	var me: Node3D = heist.get_player(multiplayer.get_unique_id())
	if me != null and me.global_position.distance_to(npc.global_position) <= HEAR_RANGE:
		var kind := kind_of(npc)
		var role: String = str(npc.get("role_name")) if npc.get("role_name") != null else ""
		var caption := I18n.t("%s: %s") % [I18n.t(speaker_name(kind, role)), text]
		get_tree().call_group("captions", "add_line", caption)


## A speech bubble over anyone's head (an NPC, or a crew member's hold-up line, #267).
func bubble(who: Node3D, text: String, secs: float) -> void:
	_bubble(who, text, secs)


## A speech bubble over the NPC's head that fades out.
func _bubble(npc: Node3D, text: String, secs: float) -> void:
	var b := npc.get_node_or_null("SpeechBubble") as Label3D
	if b == null:
		b = Label3D.new()
		b.name = "SpeechBubble"
		b.position.y = 2.05
		b.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		b.font_size = 30
		b.outline_size = 10
		b.pixel_size = 0.0032
		b.width = 400
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		b.modulate = Color(1, 1, 0.92)
		b.outline_modulate = Color(0, 0, 0, 0.85)
		b.visibility_range_end = HEAR_RANGE
		npc.add_child(b)
	b.text = text
	b.modulate.a = 1.0
	if b.has_meta("tween"):
		var old: Tween = b.get_meta("tween")
		if old != null and old.is_valid():
			old.kill()
	var tw := b.create_tween()
	tw.tween_interval(maxf(0.5, secs - 0.4))
	tw.tween_property(b, "modulate:a", 0.0, 0.4)
	b.set_meta("tween", tw)
