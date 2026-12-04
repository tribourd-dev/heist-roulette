class_name Informant
extends Node
## The informant's evidence missions (#514, docs/superpowers/specs/2026-12-03-informant-design.md
## "Evidence missions"). A child of heist.gd, next to SaboteurLevers.
##
## When the heist starts the host gives the saboteur MISSIONS_PER_HEIST missions
## from POOL, never two of a kind. Each completes on a host-side heist_event (or,
## for face_time, the host's own clock), re-checked by the host: who, where,
## what. Any order, any time the heist runs (casing, alarm, assault). Nothing
## is announced.
##
## Secrecy: the missions and their progress go to the saboteur's peer only, by
## rpc_id: never a synced var, a node or group name, or a client print. The
## tracker in a bag (tag_bag) is a host-only meta, like the confetti rig.
##
## | id          | done when |
## |-------------|-----------|
## | tag_bag     | T on a loose loot bag (TAG_HOLD), and that bag is later secured by anyone (the tracker can be moved; T on the tagged bag is the confetti rig) |
## | witness_job | within WITNESS_RANGE, in sight, when the job's target opens (JOB_EVENTS) |
## | hands_on    | personally used HANDS_ON_TOOLS different van tools on their obstacles |
## | face_time   | within FACE_RANGE of every other player for FACE_TIME s each, while casing |
## | insider     | personally held up, grabbed, led or tied a member of staff (teller, manager, keyholder), or made one open the vault or safe |
##
## The call (#515): once every mission is done, a working pay phone offers the
## saboteur "Make a call" (CALL_HOLD s, PayPhone) and make_call() starts the
## sting (sting.gd). One call per heist.

## The saboteur's own machine: the missions or their progress changed (the HUD, task 6).
signal missions_changed

const POOL: Array[String] = ["tag_bag", "witness_job", "hands_on", "face_time", "insider"]
const MISSIONS_PER_HEIST := 2
const CALL_HOLD := 4.0
## After the call the caller's phone says "Hang up" this long (ms): a second hold
## started before their machine hears the call went through never rips it out.
const HANG_UP_MS := 3000
const TAG_HOLD := 2.0
const TAG_RANGE := 2.6  # SlapstickSabotage.RANGE
const WITNESS_RANGE := 6.0
const HANDS_ON_TOOLS := 2
const FACE_RANGE := 4.0
const FACE_TIME := 3.0
const TAGGED := "informant_tag"  # host-only meta on the tagged bag
const TAGGED_HERE := "informant_tag_mine"  # the saboteur's own machine: where they put it

## The job's target opening: the vault, a safe, the armoured truck.
const JOB_EVENTS: Array[String] = ["vault_cracked", "vault_opened_by_teller", "vault_door_opened", "safe_cracked",
	"safe_opened_by_keyholder", "truck_opened", "cage_unlocked", "keyholder_opened"]
## Staff made to open the job's target by whoever leads them (insider).
const STAFF_OPENS: Array[String] = ["vault_opened_by_teller", "safe_opened_by_keyholder", "keyholder_opened", "teller_grabbed"]
## Events that are a van tool used on its obstacle. A string is the tool
## itself (the drill keeps running after it's put down); "" means whatever the
## doer has in hand (data.tool first, when the event says).
const TOOL_EVENTS := {
	"vault_cracked": "drill", "safe_drilled": "drill", "wall_drilled": "drill", "rollup_drilled": "drill",
	"door_picked": "lockpicks", "cameras_disabled": "", "gate_cut": "", "case_cut": "", "skylight_cut": "",
	"keycard_cloned": "", "terminal_used": "", "truck_opened": "",
}

var heist: Node

# --- Host only ---------------------------------------------------------------------------
var _saboteur := -1
var _missions: Array[String] = []
var _done: Array[String] = []
var _tools_used: Array[String] = []
var _face: Dictionary = {}  # peer -> seconds near them while casing
var _tagged := false
var _called := false
var _called_at := -1  # Time.get_ticks_msec() of the call
var _staff_nodes: Array = []  # the level's Tellers (teller, manager), for a quiet lead

# --- The saboteur's own machine (the host too, for itself) --------------------------------
## Our own missions and the ones done: only ever set on the saboteur's machine.
var my_missions: Array = []
var my_done: Array = []
var my_tagged := false
var my_called := false
var my_sting := false  # the sting is in place (told once it is)
var my_stalled := false  # the van's stall is used (its corner line ticks)


func _ready() -> void:
	if heist != null:
		heist.heist_event.connect(_on_event)
		heist.heist_started.connect(func() -> void: _deal_from_roles.call_deferred())  # after Roles deals
	Network.session_ended.connect(func() -> void: _receive([], [], false, false, false, false))  # nothing of the last session's left here


func reset() -> void:
	if _saboteur > 0:
		_saboteur_forget(_saboteur)  # their own screen drops last heist's missions
	_saboteur = -1
	_staff_nodes.clear()
	_missions.clear()
	_done.clear()
	_tools_used.clear()
	_face.clear()
	_tagged = false
	_called = false
	_called_at = -1
	for b in heist.get_bags() if heist != null else []:
		if is_instance_valid(b) and b.has_meta(TAGGED):
			b.remove_meta(TAGGED)


# --- Pure rules (unit-tested) ------------------------------------------------------------

## `n` different missions from POOL, picked with `rng`.
static func pick(rng: RandomNumberGenerator, n := MISSIONS_PER_HEIST) -> Array[String]:
	var left := POOL.duplicate()
	var out: Array[String] = []
	while out.size() < n and not left.is_empty():
		out.append(left.pop_at(rng.randi_range(0, left.size() - 1)))
	return out


## The van tool an event of `kind` credits to its doer, given what they hold
## (`held`) and the event's data; "" for none.
static func tool_for(kind: String, data: Dictionary, held: String) -> String:
	if kind == "phone_cut":
		return "" if data.get("loud", true) else "bolt_cutters"  # a rip is by hand, whatever's in it
	if not TOOL_EVENTS.has(kind):
		return ""
	var fixed: String = TOOL_EVENTS[kind]
	if fixed != "":
		return fixed
	if data.has("tool"):
		return str(data.tool)  # the event says ("" = none: a keyholder opened it)
	return held


# --- Host: the deal ----------------------------------------------------------------------

func _deal_from_roles() -> void:
	if not is_inside_tree() or not multiplayer.is_server() or heist == null or not heist.is_active():
		return
	var roles := get_tree().get_first_node_in_group("roles") if is_inside_tree() else null
	var sab: int = roles.saboteur_id() if roles != null else -1
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	deal(sab, rng)


## Host: give `saboteur` (-1: none) their missions for this heist.
func deal(saboteur: int, rng: RandomNumberGenerator) -> void:
	reset()
	if saboteur <= 0:
		return
	_saboteur = saboteur
	_missions = pick(rng)
	if heist != null and heist.level != null:
		for n in heist.level.find_children("*", "CharacterBody3D", true, false):
			if n is Teller:
				_staff_nodes.append(n)
	if Network.dev_log_positions:
		print("[informant] missions for %d: %s" % [saboteur, ", ".join(_missions)])
	_tell()


## Host: give the dealt saboteur these missions instead (the tutorial teaches
## one, #518; dev runs fix theirs). Progress starts over; the saboteur is told.
func set_missions(ids: Array) -> void:
	if _saboteur <= 0:
		return
	_missions.assign(ids)
	_done.clear()
	_tools_used.clear()
	_face.clear()
	_tell()


## Host: the saboteur's missions (for the call, the tutorial and tests).
func missions() -> Array[String]:
	return _missions


## Host: is mission `id` done?
func is_done(id: String) -> bool:
	return id in _done


## Host: every mission done (the call is open, task 4).
func done() -> bool:
	return not _missions.is_empty() and _done.size() >= _missions.size()


## Can `peer` call their contact now? Host: the saboteur, every mission done,
## no call yet, the heist running. A client knows only its own.
func can_call(peer: int) -> bool:
	if not is_inside_tree():
		return false
	if multiplayer.is_server():
		return peer == _saboteur and done() and not _called and heist != null and heist.is_active()
	return peer == multiplayer.get_unique_id() and not my_missions.is_empty() \
		and my_done.size() >= my_missions.size() and not my_called


## Host: did `peer` just make the call (HANG_UP_MS)? The phone offers them
## nothing to hold meanwhile.
func just_called(peer: int) -> bool:
	return _called and peer == _saboteur and Time.get_ticks_msec() - _called_at < HANG_UP_MS


## Host: has the informant made their call this heist?
func called() -> bool:
	return _called


## Host: `peer` held "Make a call" long enough (PayPhone re-checked can_call).
## The event goes to host-side listeners only (the dial sound plays at the
## phone, never with a name).
func make_call(peer: int) -> void:
	if not can_call(peer):
		return
	_called = true
	_called_at = Time.get_ticks_msec()
	if Network.dev_log_positions:
		print("[informant] %d called their contact" % peer)
	var sting = heist.get_sting() if heist != null and heist.has_method("get_sting") else null
	if sting != null:
		sting.start()
	heist.heist_event.emit("phone_call", {"by": peer, "kind": "contact", "loud": false})
	_tell()


func _complete(id: String) -> void:
	if not id in _missions or id in _done:
		return
	_done.append(id)
	if Network.dev_log_positions:
		print("[informant] %d: %s done (%d/%d)" % [_saboteur, id, _done.size(), _missions.size()])
	_tell()


## Host: mission `id` can't be done any more: deal a new one in its place, so
## the call never stays locked for good (#519 review). The informant is told.
func _swap(id: String) -> void:
	var i := _missions.find(id)
	if i < 0 or id in _done:
		return
	var left: Array[String] = []
	for m in POOL:
		if not m in _missions and m != "face_time" and m != "witness_job":
			left.append(m)  # never one that may be gone too
	if left.is_empty():
		_complete(id)
		return
	_missions[i] = left[randi() % left.size()]
	if Network.dev_log_positions:
		print("[informant] %d: %s can't be done any more, now %s" % [_saboteur, id, _missions[i]])
	_tell()


func _pending(id: String) -> bool:
	return id in _missions and not id in _done and heist != null and heist.is_active()


func _stall_used() -> bool:
	var levers = heist.get_levers() if heist != null and heist.has_method("get_levers") else null
	return levers != null and levers.stall_used


func _sting_in_place() -> bool:
	var sting = heist.get_sting() if heist != null and heist.has_method("get_sting") else null
	return sting != null and sting.in_place()


## Host: the sting is in place: the informant's corner says so (#517).
func sting_placed() -> void:
	_tell()


## Host -> the saboteur only.
func _tell() -> void:
	if not is_inside_tree() or _saboteur <= 0 or Network.is_bot(_saboteur):
		return
	if _saboteur == multiplayer.get_unique_id():
		_receive(_missions, _done, _tagged, _called, _sting_in_place(), _stall_used())
	elif _saboteur in multiplayer.get_peers():
		_receive.rpc_id(_saboteur, _missions, _done, _tagged, _called, _sting_in_place(), _stall_used())


func _saboteur_forget(peer: int) -> void:
	if not is_inside_tree() or Network.is_bot(peer):
		return
	if peer == multiplayer.get_unique_id():
		_receive([], [], false, false, false, false)
	elif peer in multiplayer.get_peers():
		_receive.rpc_id(peer, [], [], false, false, false, false)


@rpc("authority", "call_remote", "reliable")
func _receive(missions_now: Array, done_now: Array, tagged: bool, called_now := false, sting_now := false,
		stalled_now := false) -> void:
	my_sting = sting_now
	my_stalled = stalled_now
	my_missions = missions_now.duplicate()
	my_done = done_now.duplicate()
	my_tagged = tagged
	my_called = called_now
	if not tagged and heist != null:
		for b in heist.get_bags():  # Play again or a new deal: no tracker in any bag (#519 review)
			if is_instance_valid(b) and b.has_meta(TAGGED_HERE):
				b.remove_meta(TAGGED_HERE)
	missions_changed.emit()


# --- Host: the events --------------------------------------------------------------------

func _on_event(kind: String, data: Dictionary) -> void:
	if not is_inside_tree() or not multiplayer.is_server() or _saboteur <= 0 or heist == null or not heist.is_active():
		return
	var by := int(data.get("by", 0))
	if kind == "van_stalled" and by == _saboteur:
		_tell()  # their corner ticks the stall (#517 review)
	if _pending("tag_bag") and kind == "bag_secured":
		var bag := _bag(str(data.get("bag", "")))
		if bag != null and bag.has_meta(TAGGED):
			_complete("tag_bag")
	if _pending("witness_job") and kind in JOB_EVENTS:
		if _witnessed(_job_place(kind, data, by)):
			_complete("witness_job")
		else:
			_swap("witness_job")  # the job's done and nobody saw it: that one's gone (#519 review)
	if _pending("face_time") and kind == "alarm_raised":
		_swap("face_time")  # face time is for casing: the alarm ends it (#519 review)
	if _pending("hands_on") and by == _saboteur:
		var t := tool_for(kind, data, heist.carried_tool(by))
		if t != "" and not t in _tools_used:
			_tools_used.append(t)
			if _tools_used.size() >= HANDS_ON_TOOLS:
				_complete("hands_on")
	if _pending("insider") and by == _saboteur and _is_staff_event(kind, data):
		_complete("insider")


func _physics_process(delta: float) -> void:
	if multiplayer.is_server() and _pending("insider"):
		for t in _staff_nodes:  # led quietly (a compliant teller emits nothing)
			if is_instance_valid(t) and int(t.get("escorted_by")) == _saboteur:
				_complete("insider")
				break
	if not multiplayer.is_server() or not _pending("face_time") or heist.is_alarm() or heist.is_assault():
		return  # casing only
	var me: Node3D = heist.get_player(_saboteur)
	if me == null:
		return
	var others := 0
	var met := 0
	for p in heist.get_players():
		var id: int = p.name.to_int()
		if id == _saboteur:
			continue
		others += 1
		if (p as Node3D).global_position.distance_to(me.global_position) <= FACE_RANGE:
			_face[id] = float(_face.get(id, 0.0)) + delta
		if float(_face.get(id, 0.0)) >= FACE_TIME:
			met += 1
	if others > 0 and met >= others:
		_complete("face_time")


## Where the job's target is: the vault, the safe or the truck, else whoever did it.
func _job_place(kind: String, data: Dictionary, by: int) -> Dictionary:
	var obstacles: Dictionary = heist.level.obstacles if heist.level != null and "obstacles" in heist.level else {}
	var key := ""
	if kind.begins_with("vault"):
		key = "vault"
	elif kind.begins_with("safe"):
		key = "safe"
	elif kind == "truck_opened":
		key = str(data.get("truck", ""))
	var o = obstacles.get(key)
	if o is Node3D and is_instance_valid(o):
		return {"pos": (o as Node3D).global_position, "node": o}
	var doer: Node3D = heist.get_player(by)
	return {"pos": doer.global_position + Vector3.UP, "node": doer} if doer != null else {}


## Host: is the saboteur within WITNESS_RANGE of `place`, with nothing solid between?
func _witnessed(place: Dictionary) -> bool:
	var me: Node3D = heist.get_player(_saboteur)
	if me == null or place.is_empty():
		return false
	var at: Vector3 = place.pos
	var eye := me.global_position + Vector3(0, 1.5, 0)
	if eye.distance_to(at) > WITNESS_RANGE:
		return false
	if not me.is_inside_tree():
		return true
	var q := PhysicsRayQueryParameters3D.create(eye, at, 1)
	var skip: Array[RID] = []
	for n in [me, place.get("node")]:
		if n is CollisionObject3D:
			skip.append((n as CollisionObject3D).get_rid())
	q.exclude = skip
	var hit := me.get_world_3d().direct_space_state.intersect_ray(q)
	return hit.is_empty() or (hit.position as Vector3).distance_to(at) < 0.6


func _is_staff_event(kind: String, data: Dictionary) -> bool:
	if kind in STAFF_OPENS:
		return true
	if kind == "held_up":
		var target := str(data.get("target", ""))
		if target.begins_with("civ:"):
			return _staff(target.substr(4))
		if target.begins_with("guard:"):  # HoldupLines keys anyone not a Civilian so: a Teller too
			for t in _staff_nodes:
				if is_instance_valid(t) and str(t.name) == target.substr(6):
					return true
		return false
	if kind == "civilian_grabbed" or kind == "hostage_tied":
		return _staff(str(data.get("civilian", "")))
	return false


func _staff(civ_name: String) -> bool:
	for c in heist.get_civilians():
		if is_instance_valid(c) and str(c.name) == civ_name:
			return c.get("staff") == true
	return false


func _bag(bag_name: String) -> Node3D:
	for b in heist.get_bags():
		if is_instance_valid(b) and str(b.name) == bag_name:
			return b
	return null


# --- tag_bag: T on a loose bag ------------------------------------------------------------

func _is_saboteur(peer: int) -> bool:
	if not is_inside_tree():
		return false
	if multiplayer.is_server():
		return peer == _saboteur and heist.get_player(peer) != null
	var levers = heist.get_levers() if heist.has_method("get_levers") else null
	return levers != null and levers.is_saboteur(peer)


func _wants_tag(peer: int) -> bool:
	if not is_inside_tree():
		return false
	if multiplayer.is_server():
		return _pending("tag_bag") and _is_saboteur(peer)
	return "tag_bag" in my_missions and not "tag_bag" in my_done and _is_saboteur(peer)


## What T on `target` offers `peer` for the tracker ({prompt, time} or {}).
## Only the saboteur with tag_bag still to do; nobody else sees a prompt.
func get_offer(target: String, peer: int) -> Dictionary:
	if heist == null or not heist.is_active() or not heist.can_act(peer) or heist.hands_full(peer):
		return {}
	if not target.begins_with("item:") or not _wants_tag(peer):
		return {}
	var bag := _bag(target.substr(5))
	if bag == null or int(bag.get("carried_by")) != 0 or bag.get("flying") == true or bag.get("secured") == true:
		return {}
	if bag.has_meta(TAGGED) or (not multiplayer.is_server() and bag.get_meta(TAGGED_HERE, false)):
		return {}  # already in it: T here is the confetti rig's
	var prompt := tr("Move the tracker here (only you see this)") if (_tagged or my_tagged) \
		else tr("Slip a tracker in (only you see this)")
	return {"prompt": prompt, "time": TAG_HOLD}


## Host: `peer` held T on `target`. True if it was the tracker (handled here).
func use(target: String, peer: int) -> bool:
	if not is_inside_tree() or not multiplayer.is_server():
		return false
	var offer := get_offer(target, peer)
	if offer.is_empty():
		return false
	if not heist.hold_ok(peer, target, float(offer.time), true):
		return true  # it was ours, but not really held
	var bag := _bag(target.substr(5))
	var p: Node3D = heist.get_player(peer)
	if p == null or p.global_position.distance_to(bag.global_position) > TAG_RANGE:
		return true
	for b in heist.get_bags():  # one tracker: moving it takes it out of the last bag
		if is_instance_valid(b) and b.has_meta(TAGGED):
			b.remove_meta(TAGGED)
	bag.set_meta(TAGGED, peer)
	_tagged = true
	_tell_tagged(str(bag.name))
	_tell()
	return true


## Host -> the saboteur: which bag has the tracker (their own prompt skips it).
func _tell_tagged(bag_name: String) -> void:
	if _saboteur == multiplayer.get_unique_id() or not _saboteur in multiplayer.get_peers():
		return  # the host reads the meta itself
	_receive_tagged.rpc_id(_saboteur, bag_name)


@rpc("authority", "call_remote", "reliable")
func _receive_tagged(bag_name: String) -> void:
	for b in heist.get_bags():
		if is_instance_valid(b):
			b.set_meta(TAGGED_HERE, str(b.name) == bag_name)
