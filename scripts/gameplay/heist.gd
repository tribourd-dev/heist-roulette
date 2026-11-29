extends Node3D
## The bank job. Builds the level in code and owns every heist rule.
##
## Host-authoritative: only the host changes heist state. Clients read the
## synced variables below and ask the host to act through RPCs
## (request_interact / request_drop), which the host re-checks.
##
## Every session and every Play again starts in STAGING: the crew gathers at the
## van, guards and cameras are idle, and only the host can start the heist
## (hold E on the van). See docs/superpowers/specs/2026-11-28-saboteur-design.md.

## Host only: the heist went from STAGING to CASING. Roles are dealt on this.
signal heist_started
## Host only: the heist ended. outcome = {state, result_text, escaped_ids}.
signal heist_ended(outcome: Dictionary)
## Host only: something an objective might care about happened. See
## objective_tracker.gd for the kinds and their data. Never shown to players
## during the heist (e.g. who tripped the alarm stays secret until the reveal).
signal heist_event(kind: String, data: Dictionary)

enum State { STAGING, CASING, ALARM, ESCAPED, FAILED }

const NetUtil := preload("res://scripts/net_util.gd")
const GuardScript := preload("res://scripts/gameplay/guard.gd")
const LootScript := preload("res://scripts/gameplay/loot_bag.gd")
const CameraScript := preload("res://scripts/gameplay/security_camera.gd")
const TellerScript := preload("res://scripts/gameplay/teller.gd")
const ToolScript := preload("res://scripts/gameplay/tool_item.gd")

## Tools in this level's van (M4). The bank carries all six; only some are
## needed here (see docs/superpowers/specs/2026-11-28-van-tools-design.md).
const VAN_TOOLS: Array[String] = ["drill", "laptop", "lockpicks", "bolt_cutters", "glass_cutter", "jammer"]
## The tool rack: a low table along the van's left side, by the back doors.
const RACK_X := -2.0
const RACK_Z0 := 5.4
const RACK_STEP := 0.6
const RACK_TOP := 0.75

## Job brief shown at staging (#47): what this target involves, so the crew can
## plan which tools to grab. Never names a tool; mapping it is the crew's job.
const BRIEF: Array[String] = [
	"VAULT — thermal-locked door",
	"OFFICE — keyed lock",
	"CAMERAS — wired to the office panel",
	"STAFF — one teller at the counter",
]

const POLICE_TIME := 90.0
const INTERACT_RANGE := 3.5
const VAULT_CRACK_TIME := 6.0
const PANEL_HACK_TIME := 4.0
const DOOR_PICK_TIME := 3.0    # office door with lockpicks: quiet
const DOOR_BREAK_TIME := 1.5   # office door without: loud
const DOOR_NOISE_RADIUS := 15.0
const FREE_TIME := 3.0
const START_TIME := 1.0
const THROW_SPEED := 8.0  # along the view direction
const THROW_LIFT := 2.5   # extra upward kick, for an arc
const TAKE_TIME := 1.0    # hold T on a teammate to take the loot they carry
const WALL_H := 3.5
const WALL_T := 0.3
## Players standing in this box (behind the van) count as "in the van".
const VAN_ZONE := AABB(Vector3(-2.5, -1.0, 4.0), Vector3(5.0, 5.0, 3.6))
const SPAWN_POINTS: Array[Vector3] = [
	Vector3(-3, 0.1, 2.5), Vector3(-1, 0.1, 2.5), Vector3(1, 0.1, 2.5), Vector3(3, 0.1, 2.5),
]

const C_GROUND := Color(0.22, 0.23, 0.25)
const C_FLOOR := Color(0.36, 0.33, 0.30)
const C_WALL := Color(0.62, 0.60, 0.56)
const C_PROP := Color(0.45, 0.30, 0.20)
const C_STEEL := Color(0.35, 0.38, 0.42)

# --- Synced state (host -> everyone) -----------------------------------------
var state: int = State.STAGING
var time_left := POLICE_TIME
var cameras_on := true
var vault_open := false
var office_door_open := false
var cash := 0
var cuffed_ids := PackedInt32Array()
var escaped_ids := PackedInt32Array()
var alarm_reason := ""
var result_text := ""

## Set by game.gd: the node holding one Player per peer (named by peer id).
var players_root: Node3D

var _nav: NavigationRegion3D
var _vault_door: StaticBody3D
var _office_door: StaticBody3D
var _panel: StaticBody3D
var _van_door: Area3D
var _alarm_lights: Array[OmniLight3D] = []
var _bags: Array = []   # loot only
var _items: Array = []  # everything carryable (loot and tools), see carryable.gd
var _tools: Array = []  # tool items on the van rack
var _guards: Array = []
var _cameras: Array = []
var _teller: Node3D
var _materials := {}
var _secured_count := 0
var _time := 0.0


func _ready() -> void:
	add_to_group("heist")
	add_to_group("interaction_providers")  # player.gd routes "Hold E" through this group
	NetUtil.add_sync(self, [".:state", ".:time_left", ".:cameras_on", ".:vault_open", ".:office_door_open", ".:cash",
		".:cuffed_ids", ".:escaped_ids", ".:alarm_reason", ".:result_text"])
	_build_level()
	_nav.bake_navigation_mesh(false)


# --- Queries (safe on every peer) ----------------------------------------------

## True while the heist is running (guards, cameras and heist actions are live).
func is_active() -> bool:
	return state == State.CASING or state == State.ALARM


func is_staging() -> bool:
	return state == State.STAGING


## True while players may walk around: staging at the van, or a running heist.
func can_move() -> bool:
	return state == State.STAGING or is_active()


func is_alarm() -> bool:
	return state == State.ALARM


func is_cuffed(id: int) -> bool:
	return id in cuffed_ids


func get_players() -> Array[Node]:
	if players_root == null:
		return []
	return players_root.get_children()


func get_player(id: int) -> Node3D:
	if players_root == null:
		return null
	return players_root.get_node_or_null(str(id)) as Node3D


## Still in the game: not guard-caught and not tied up. A merely *held* player
## still counts (otherwise one grab could end the heist). Used for end
## conditions and for who escapes in the van.
func get_free_players() -> Array[Node3D]:
	var out: Array[Node3D] = []
	for p in get_players():
		var id := p.name.to_int()
		if not is_cuffed(id) and not _is_tied(id):
			out.append(p as Node3D)
	return out


## Who guards and cameras can spot: everyone except guard-caught players.
## Tied or held players can still be seen, so getting tied up in view of a
## camera is a deniable way to trip the alarm.
func get_visible_players() -> Array[Node3D]:
	var out: Array[Node3D] = []
	for p in get_players():
		if not is_cuffed(p.name.to_int()):
			out.append(p as Node3D)
	return out


## Who guards chase and catch: not caught, tied or held.
func get_catchable_players() -> Array[Node3D]:
	var out: Array[Node3D] = []
	for p in get_players():
		var id := p.name.to_int()
		if not is_cuffed(id) and not _is_tied(id) and not _is_held(id):
			out.append(p as Node3D)
	return out


## Who won, given how the heist ended. Pure.
## s = {state, saboteur (peer id or -1), escaped_ids}.
static func decide_winner(s: Dictionary) -> String:
	var saboteur: int = s.saboteur
	if saboteur == -1:
		return "none"
	if s.state == State.ESCAPED:
		for id in s.escaped_ids:
			if id != saboteur:
				return "crew"
	return "saboteur"


## The loot bag `peer` is carrying, or null. Loot only: securing, carry speed
## and objectives use this. For "is their hand full?" use carried_item().
func carried_bag(peer: int):
	for b in _bags:
		if b.carried_by == peer:
			return b
	return null


## Whatever `peer` holds in their one free hand (loot or tool), or null.
func carried_item(peer: int):
	for it in _items:
		if it.carried_by == peer:
			return it
	return null


func get_items() -> Array:
	return _items


func get_tools() -> Array:
	return _tools


## The id of the tool `peer` holds (a Tools.DEFS key), or "" if none.
func carried_tool(peer: int) -> String:
	var item = carried_item(peer)
	return item.tool_id if item != null and item in _tools else ""


func in_van_zone(pos: Vector3) -> bool:
	return VAN_ZONE.has_point(pos + Vector3(0, 0.5, 0))


func spawn_point(index: int) -> Vector3:
	return SPAWN_POINTS[maxi(index, 0) % SPAWN_POINTS.size()]


## What `peer` can do with `target` right now: {prompt, time} or {} for nothing.
## Targets are the "interact_id" metadata on colliders: vault, panel, van,
## item:<name> (bag:<name> is an older alias), player:<peer id>.
func get_interaction(target: String, peer: int) -> Dictionary:
	if is_staging():
		# The only thing to do at the van before the job: the host starts it.
		if target == "van" and peer == 1:
			return {"prompt": "Start heist", "time": START_TIME}
		return {}
	if not is_active() or is_cuffed(peer) or target == "":
		return {}
	if target == "vault":
		if vault_open:
			return {}
		# The clean way in needs the drill (#43); the dirty way is the teller (teller.gd).
		if carried_tool(peer) != "drill":
			return {"prompt": "Needs a thermal drill", "time": 0.0, "info_only": true}
		return {"prompt": "Crack the vault", "time": VAULT_CRACK_TIME}
	if target == "office_door":
		if office_door_open:
			return {}
		# Lockpicks open it quietly; anyone can break it, but guards hear that (#44).
		if carried_tool(peer) == "lockpicks":
			return {"prompt": "Pick the lock", "time": DOOR_PICK_TIME}
		return {"prompt": "Break the door open (loud)", "time": DOOR_BREAK_TIME,
			"hint": "Needs lockpicks to open quietly"}
	if target == "panel":
		# Needs the laptop, both ways: anyone holding it can turn the cameras back on
		# (a deniable sabotage).
		if carried_tool(peer) != "laptop":
			return {"prompt": "Needs a laptop", "time": 0.0, "info_only": true}
		var prompt := "Disable security cameras" if cameras_on else "Turn security cameras back on"
		return {"prompt": prompt, "time": PANEL_HACK_TIME}
	if target == "van":
		if cash <= 0:
			# Otherwise the saboteur could end the heist in the first second.
			return {"prompt": "Secure some loot first", "time": 0.0, "info_only": true}
		return {"prompt": "Leave in the van (everyone in the green zone escapes)", "time": 2.0}
	var item = _item_for_target(target)
	if item != null:
		# One free hand: nothing to pick up while you're holding something.
		if not item.is_pickable() or carried_item(peer) != null:
			return {}
		return {"prompt": item.pickup_prompt(), "time": item.PICKUP_TIME}
	if target.begins_with("player:"):
		var id := target.substr(7).to_int()
		if id != peer and is_cuffed(id):
			return {"prompt": "Free teammate", "time": FREE_TIME}
	return {}


## The HUD banner during staging: crew count, the job brief, then what to do next.
static func staging_banner(crew: int, max_crew: int, is_host: bool) -> String:
	var lines := PackedStringArray(["STAGING — %d/%d crew at the van" % [crew, max_crew], ""])
	lines.append_array(PackedStringArray(BRIEF))
	lines.append("")
	lines.append("Hold E on the van to start the heist" if is_host else "Waiting for the host to start the heist")
	return "\n".join(lines)


static func money(v: int) -> String:
	var s := str(absi(v))
	var out := ""
	while s.length() > 3:
		out = "," + s.right(3) + out
		s = s.left(s.length() - 3)
	return s + out


# --- Requests from players (run on the host) ---------------------------------------

@rpc("any_peer", "call_local", "reliable")
func request_interact(target: String) -> void:
	if not multiplayer.is_server():
		return
	var sender := _sender()
	var p := get_player(sender)
	var info := get_interaction(target, sender)
	if p == null or info.is_empty() or info.get("info_only", false):
		return  # nothing to do, or just a hint like "Needs a thermal drill"
	var target_pos = _target_position(target)
	if target_pos == null or _flat_dist(p.global_position, target_pos) > INTERACT_RANGE + 1.0:
		return

	if target == "vault":
		vault_open = true
		print("[heist] vault cracked")
		heist_event.emit("vault_cracked", {"by": sender})
	elif target == "office_door":
		office_door_open = true
		if carried_tool(sender) == "lockpicks":
			print("[heist] office door picked")
			heist_event.emit("door_picked", {"by": sender})
		else:
			print("[heist] office door broken open")
			heist_event.emit("door_broken", {"by": sender})
			_make_noise(_office_door.global_position, DOOR_NOISE_RADIUS)
	elif target == "panel":
		cameras_on = not cameras_on
		print("[heist] cameras %s" % ("enabled" if cameras_on else "disabled"))
		heist_event.emit("cameras_enabled" if cameras_on else "cameras_disabled", {"by": sender})
	elif target == "van":
		if is_staging():
			start_heist()
		elif cash > 0:
			_escape()
	elif _item_for_target(target) != null:
		var item = _item_for_target(target)
		item.carried_by = sender
		if item in _bags:
			heist_event.emit("bag_grabbed", {"by": sender, "bag": str(item.name), "kind": item.kind, "value": item.value})
		elif item in _tools:
			heist_event.emit("tool_picked", {"by": sender, "tool": item.tool_id})
	elif target.begins_with("player:"):
		var id := target.substr(7).to_int()
		var i := cuffed_ids.find(id)
		if i >= 0:
			cuffed_ids.remove_at(i)
			print("[heist] %d freed by %d" % [id, sender])
			heist_event.emit("freed", {"id": id, "by": sender})


@rpc("any_peer", "call_local", "reliable")
func request_drop() -> void:
	if not multiplayer.is_server():
		return
	var sender := _sender()
	var item = carried_item(sender)
	var p := get_player(sender)
	if item != null and p != null:
		_drop_item(item, p.global_position - p.global_basis.z * 0.8)
		_emit_tool_dropped(item, sender)


## What `peer` can take from `target` with the T key: {prompt, time} or {}.
## Hold-to-take a teammate's loot: a hand-off or a theft (it's a separate key
## because E on a player is grab/tie). You must be free and empty-handed; they
## must be carrying and not guard-caught (being held is fine).
func get_take(target: String, peer: int) -> Dictionary:
	if not is_active() or not target.begins_with("player:"):
		return {}
	var from := target.substr(7).to_int()
	if from == peer or is_cuffed(peer) or _is_tied(peer) or _is_held(peer) or carried_item(peer) != null:
		return {}
	if is_cuffed(from) or _is_tied(from):
		return {}
	var item = carried_item(from)
	if item == null:
		return {}
	return {"prompt": "Take their %s" % item.describe(), "time": TAKE_TIME}


@rpc("any_peer", "call_local", "reliable")
func request_take(from: int) -> void:
	if not multiplayer.is_server():
		return
	var sender := _sender()
	var p := get_player(sender)
	var q := get_player(from)
	if p == null or q == null or get_take("player:%d" % from, sender).is_empty():
		return
	if _flat_dist(p.global_position, q.global_position) > INTERACT_RANGE:
		return
	var item = carried_item(from)
	item.carried_by = sender
	print("[heist] %d took %s from %d" % [sender, item.describe(), from])
	if item in _bags:
		heist_event.emit("bag_taken", {"by": sender, "from": from, "bag": str(item.name), "kind": item.kind, "value": item.value})


## Throw whatever you're carrying where you're looking. The host aims with the
## thrower's synced head (yaw from the body, pitch from Head) and simulates the
## flight in carryable.gd. A thrown bag that lands in the green zone is *not*
## secured: only carrying it in does that.
@rpc("any_peer", "call_local", "reliable")
func request_throw() -> void:
	if not multiplayer.is_server() or not is_active():
		return
	var sender := _sender()
	var bag = carried_item(sender)
	var p := get_player(sender)
	if bag == null or p == null:
		return
	var head := p.get_node_or_null("Head") as Node3D
	var aim: Node3D = head if head != null else p
	var forward := -aim.global_basis.z
	var start := aim.global_position + forward * 0.6
	if head == null:
		start += Vector3.UP * 1.5
	bag.launch(start, forward * THROW_SPEED + Vector3.UP * THROW_LIFT)
	if bag in _bags:
		heist_event.emit("bag_thrown", {"by": sender, "bag": str(bag.name), "kind": bag.kind, "value": bag.value})


# --- Host-only rule changes ------------------------------------------------------

## `by` = the player who was spotted (0 if nobody in particular). It only goes to
## heist_event for objective tracking; `reason` (shown to everyone) never names anyone.
func raise_alarm(reason: String, by := 0) -> void:
	if not multiplayer.is_server() or state != State.CASING:
		return
	state = State.ALARM
	time_left = POLICE_TIME
	alarm_reason = reason
	print("[heist] ALARM: ", reason)
	heist_event.emit("alarm_raised", {"by": by})


## The teller (teller.gd, #46): she opened the vault for `by`. Host only. This is
## not "cracking" it: no vault_cracked event, so vault_cracker doesn't count it.
func open_vault_by_teller(by: int) -> void:
	if not multiplayer.is_server() or not is_active() or vault_open:
		return
	vault_open = true
	print("[heist] the teller opened the vault")
	heist_event.emit("vault_opened_by_teller", {"by": by})


func get_teller() -> Node3D:
	return _teller


func vault_door_position() -> Vector3:
	return _vault_door.global_position


## Host: a loud noise at `point`. Guards within `radius` go to check it out
## (only while the heist is quiet; during the alarm they're already chasing).
func _make_noise(point: Vector3, radius: float) -> void:
	if state != State.CASING:
		return
	for g in _guards:
		if g.global_position.distance_to(point) <= radius:
			g.investigate(point)


func cuff(id: int) -> void:
	if not multiplayer.is_server() or is_cuffed(id) or not is_active():
		return
	cuffed_ids.append(id)
	drop_item_of(id)
	print("[heist] %d was caught" % id)
	heist_event.emit("caught", {"id": id})


## Host: `id` drops whatever they carry (loot or tool), where they stand
## (e.g. on being tied up or caught).
func drop_item_of(id: int) -> void:
	if not multiplayer.is_server():
		return
	var item = carried_item(id)
	var p := get_player(id)
	if item != null and p != null:
		_drop_item(item, p.global_position)
		_emit_tool_dropped(item, id)


func _emit_tool_dropped(item, by: int) -> void:
	if item in _tools:
		heist_event.emit("tool_dropped", {"by": by, "tool": item.tool_id})


## Older name for drop_item_of(), kept for existing callers.
func drop_bag_of(id: int) -> void:
	drop_item_of(id)


## Host: STAGING -> CASING. Guards and cameras come alive, and roles get dealt
## (by whoever listens to heist_started).
func start_heist() -> void:
	if not multiplayer.is_server() or state != State.STAGING:
		return
	state = State.CASING
	print("[heist] started")
	heist_started.emit()


## Back to a fresh heist in STAGING: everything reset, guards and cameras idle.
func reset_state() -> void:
	state = State.STAGING
	time_left = POLICE_TIME
	cameras_on = true
	vault_open = false
	office_door_open = false
	cash = 0
	cuffed_ids = PackedInt32Array()
	escaped_ids = PackedInt32Array()
	alarm_reason = ""
	result_text = ""
	_secured_count = 0
	for it in _items:
		it.reset()
	for g in _guards:
		g.reset()
	for c in _cameras:
		c.reset()
	if _teller:
		_teller.reset()


## Host: reset everything and put every player back at the van, in STAGING.
func restart_heist() -> void:
	if not multiplayer.is_server():
		return
	reset_state()
	_respawn_players.rpc()
	print("[heist] restarted")


@rpc("authority", "call_local", "reliable")
func _respawn_players() -> void:
	var my_id := multiplayer.get_unique_id()
	var me = get_player(my_id)
	if me == null:
		return
	var ids: Array[int] = []
	for p in get_players():
		ids.append(p.name.to_int())
	ids.sort()
	me.respawn(spawn_point(ids.find(my_id)))


func _physics_process(delta: float) -> void:
	if not multiplayer.is_server() or not is_active():
		return

	if state == State.ALARM:
		time_left = maxf(0.0, time_left - delta)
		if time_left <= 0.0:
			_end(State.FAILED, "The police arrived. The crew is busted.")
			return

	for item in _items:
		if item.carried_by == 0:
			continue
		var p := get_player(item.carried_by)
		if p == null:
			_drop_item(item, item.global_position)  # carrier disconnected
		elif item in _bags and in_van_zone(p.global_position):
			_secure(item)  # only loot is secured

	# Everyone who isn't the saboteur is tied up or caught at the same time.
	var saboteur := _saboteur()
	var crew_free := 0
	for p in get_free_players():
		if p.name.to_int() != saboteur:
			crew_free += 1
	if not get_players().is_empty() and crew_free == 0:
		_end(State.FAILED, "The whole crew got caught or tied up.")


func _escape() -> void:
	var escaped := PackedInt32Array()
	for p in get_free_players():
		if in_van_zone(p.global_position):
			escaped.append(p.name.to_int())
	escaped_ids = escaped
	var saboteur := _saboteur()
	if escaped.is_empty():
		_end(State.FAILED, "The van left without anyone in it.")
	elif saboteur != -1 and Array(escaped) == [saboteur]:
		_end(State.FAILED, "The van left without the crew.")
	elif cash > 0:
		_end(State.ESCAPED, "Clean getaway! The crew escaped with $%s." % money(cash))
	else:
		_end(State.ESCAPED, "You got away... with nothing. $0 secured.")


func _end(new_state: int, text: String) -> void:
	state = new_state
	result_text = text
	var winner := decide_winner({"state": new_state, "saboteur": _saboteur(), "escaped_ids": escaped_ids})
	print("[heist] END (%s, winner %s): %s" % [State.keys()[new_state], winner, text])
	heist_ended.emit({"state": new_state, "result_text": text, "escaped_ids": escaped_ids, "winner": winner})


## The saboteur's peer id (host only, from Roles), or -1 if there is none or
## they left the game: a saboteur who left counts as no saboteur.
func _saboteur() -> int:
	var roles := get_tree().get_first_node_in_group("roles")
	if roles == null:
		return -1
	var id: int = roles.saboteur_id()
	return id if id != -1 and get_player(id) != null else -1


func _is_tied(id: int) -> bool:
	var r := get_tree().get_first_node_in_group("restraints")
	return r != null and r.is_tied(id)


func _is_held(id: int) -> bool:
	var r := get_tree().get_first_node_in_group("restraints")
	return r != null and r.is_held(id)


func _drop_item(item, pos: Vector3) -> void:
	item.carried_by = 0
	item.flying = false
	item.global_position = Vector3(pos.x, 0.25, pos.z)


func _secure(bag) -> void:
	var carrier: int = bag.carried_by
	bag.carried_by = 0
	bag.secured = true
	cash += bag.value
	# Stack secured loot on the van roof where everyone can see it.
	var i := _secured_count
	bag.global_position = Vector3(-0.7 + (i % 3) * 0.7, 2.55 + (i / 9) * 0.45, 8.6 + ((i / 3) % 3) * 1.2)
	_secured_count += 1
	print("[heist] secured $%d (total $%d)" % [bag.value, cash])
	var most := 0
	for b in _bags:
		most = maxi(most, b.value)
	heist_event.emit("bag_secured", {"by": carrier, "bag": str(bag.name), "kind": bag.kind,
		"value": bag.value, "max_value": most})


func _sender() -> int:
	var id := multiplayer.get_remote_sender_id()
	return id if id != 0 else multiplayer.get_unique_id()


## The carryable an interaction target names: "item:<name>", or the older
## alias "bag:<name>". Null for any other target.
func _item_for_target(target: String):
	var n := ""
	if target.begins_with("item:"):
		n = target.substr(5)
	elif target.begins_with("bag:"):
		n = target.substr(4)
	else:
		return null
	for it in _items:
		if it.name == n:
			return it
	return null


func _target_position(target: String):
	if target == "vault":
		return _vault_door.global_position
	if target == "office_door":
		return _office_door.global_position
	if target == "panel":
		return _panel.global_position
	if target == "van":
		return _van_door.global_position
	var item = _item_for_target(target)
	if item != null:
		return item.global_position
	if target.begins_with("player:"):
		var p := get_player(target.substr(7).to_int())
		return p.global_position if p != null else null
	return null


static func _flat_dist(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x, a.z).distance_to(Vector2(b.x, b.z))


# --- Visuals (every peer) ----------------------------------------------------------

func _process(delta: float) -> void:
	_time += delta
	_vault_door.visible = not vault_open
	_vault_door.collision_layer = 0 if vault_open else 1
	_office_door.visible = not office_door_open
	_office_door.collision_layer = 0 if office_door_open else 1
	var flash := (sin(_time * 8.0) * 0.5 + 0.5) * 4.0 if state == State.ALARM else 0.0
	for light in _alarm_lights:
		light.light_energy = flash


# --- Level ---------------------------------------------------------------------------
# Bank footprint: x -15..15, z -22..0 (north is -z). Street and van to the south.
#
#   z=-22 +---------------+-----------------------------+
#         | security      | . . |  VAULT (loot)   | . . |
#         | office        |     +-------[door]----+     |
#         |   [panel]     |  antechamber (guard)        |
#   z=-10 +----+ door +---+--------------+ door +-------+
#         |          main hall (guard, camera)          |
#   z=0   +----------------------+ back door +----------+
#                         [green zone]  [VAN]

func _build_level() -> void:
	_nav = NavigationRegion3D.new()
	_nav.name = "Nav"
	var nm := NavigationMesh.new()
	nm.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_STATIC_COLLIDERS
	nm.geometry_collision_mask = 1
	nm.agent_radius = 0.5   # multiples of the 0.25 m voxel size
	nm.agent_height = 1.75
	_nav.navigation_mesh = nm
	add_child(_nav)

	_box(_nav, "Ground", Vector3(0, -0.25, -6), Vector3(60, 0.5, 50), C_GROUND)
	_visual_box(self, Vector3(0, 0.01, -11), Vector3(30, 0.02, 22), C_FLOOR)

	# Outer walls, with the back door in the south wall.
	_wall_x(0, -15, -1.2)
	_wall_x(0, 1.2, 15)
	_wall_x(-22, -15, 15)
	_wall_z(-15, -22, 0)
	_wall_z(15, -22, 0)
	# Hall | back rooms, with doorways to the office (x -9..-7) and antechamber (x 6..8).
	_wall_x(-10, -15, -9)
	_wall_x(-10, -7, 6)
	_wall_x(-10, 8, 15)
	# Office | antechamber.
	_wall_z(-2, -22, -10)
	# Vault room x 3..13, z -22..-14, door opening x 7..9.
	_wall_z(3, -22, -14)
	_wall_z(13, -22, -14)
	_wall_x(-14, 3, 7)
	_wall_x(-14, 9, 13)

	# Cover.
	_box(_nav, "DeskW", Vector3(-7, 0.5, -5), Vector3(3, 1, 1), C_PROP)
	_box(_nav, "DeskE", Vector3(7, 0.5, -5), Vector3(3, 1, 1), C_PROP)
	_box(_nav, "Counter", Vector3(0, 0.6, -6.5), Vector3(6, 1.2, 0.8), C_PROP)
	_box(_nav, "PillarW", Vector3(-10, WALL_H / 2, -6), Vector3(0.8, WALL_H, 0.8), C_WALL)
	_box(_nav, "PillarE", Vector3(10, WALL_H / 2, -6), Vector3(0.8, WALL_H, 0.8), C_WALL)
	_box(_nav, "OfficeDesk1", Vector3(-10, 0.5, -15), Vector3(2.5, 1, 1.2), C_PROP)
	_box(_nav, "OfficeDesk2", Vector3(-6, 0.5, -17), Vector3(2.5, 1, 1.2), C_PROP)
	_box(_nav, "Lockers", Vector3(-14.4, 1, -18), Vector3(0.6, 2, 3), C_STEEL)
	_box(_nav, "Crate1", Vector3(0, 0.6, -18), Vector3(1.2, 1.2, 1.2), C_PROP)
	_box(_nav, "Crate2", Vector3(0.6, 0.6, -20), Vector3(1.2, 1.2, 1.2), C_PROP)

	# Vault door (not part of the navmesh: guards never need to go in).
	_vault_door = _box(self, "VaultDoor", Vector3(8, 1.5, -14), Vector3(2.2, 3, 0.5), C_STEEL)
	_vault_door.set_meta("interact_id", "vault")
	_visual_box(_vault_door, Vector3(0, 0, 0.3), Vector3(0.7, 0.7, 0.1), Color(0.85, 0.7, 0.2))

	# Security panel on the office's north wall.
	# Locked office door in the hall -> office doorway (x -9..-7). Not part of the
	# navmesh, like the vault door. Opened by lockpicks (quiet) or force (loud).
	_office_door = _box(self, "OfficeDoor", Vector3(-8, 1.5, -10), Vector3(1.8, 3, 0.25), Color(0.42, 0.3, 0.22))
	_office_door.set_meta("interact_id", "office_door")

	_panel = _box(self, "SecurityPanel", Vector3(-8, 1.3, -21.75), Vector3(1.4, 0.9, 0.2), Color(0.1, 0.55, 0.6))
	_panel.set_meta("interact_id", "panel")

	# Getaway van, its back door, and the green escape zone.
	_box(_nav, "Van", Vector3(0, 1.25, 10), Vector3(2.4, 2.1, 5), Color(0.85, 0.85, 0.88))
	for wx in [-1.1, 1.1]:
		for wz in [8.5, 11.5]:
			_visual_box(self, Vector3(wx, 0.35, wz), Vector3(0.4, 0.7, 0.8), Color(0.08, 0.08, 0.08))
	_van_door = Area3D.new()
	_van_door.name = "VanDoor"
	_van_door.position = Vector3(0, 1.2, 7.45)
	_van_door.collision_layer = 4
	_van_door.collision_mask = 0
	_van_door.set_meta("interact_id", "van")
	var door_shape := CollisionShape3D.new()
	var door_box := BoxShape3D.new()
	door_box.size = Vector3(2.2, 2.0, 0.2)
	door_shape.shape = door_box
	_van_door.add_child(door_shape)
	add_child(_van_door)
	_visual_box(self, Vector3(0, 0.02, 5.8), Vector3(5.0, 0.02, 3.6), Color(0.2, 0.9, 0.3, 0.35))

	# Alarm lights (dark until the alarm goes off).
	for pos in [Vector3(0, 3.3, -5), Vector3(8, 3.3, -12), Vector3(-8, 3.3, -16), Vector3(0, 3.0, 4)]:
		var light := OmniLight3D.new()
		light.position = pos
		light.light_color = Color(1, 0.1, 0.1)
		light.omni_range = 14.0
		light.light_energy = 0.0
		add_child(light)
		_alarm_lights.append(light)

	# Guards with patrol routes.
	_add_guard("GuardHall", [Vector3(-12, 0, -3), Vector3(12, 0, -3), Vector3(12, 0, -8.6), Vector3(-12, 0, -8.6)])
	_add_guard("GuardVault", [Vector3(-0.5, 0, -12), Vector3(14, 0, -12)])
	_add_guard("GuardOffice", [Vector3(-13, 0, -12), Vector3(-13, 0, -20.5), Vector3(-4, 0, -20.5), Vector3(-4, 0, -12)])

	# Security cameras (position, facing yaw).
	_add_camera("CamHall", Vector3(14.4, 3.0, -9.4), deg_to_rad(135))
	_add_camera("CamVault", Vector3(-1.4, 3.0, -13.4), deg_to_rad(-90))

	# The teller, behind the hall counter (#46).
	_teller = TellerScript.new()
	_teller.name = "Teller"
	_teller.heist = self
	_teller.position = Vector3(0, 0, -7.6)
	add_child(_teller)

	# Loot: the vault, plus two cash drawers on the office desks.
	var loot := [
		[Vector3(5, 0.25, -20.5), 2500], [Vector3(7, 0.25, -20.5), 5000], [Vector3(9, 0.25, -20.5), 7500],
		[Vector3(11, 0.25, -20.5), 5000], [Vector3(5, 0.25, -17), 2500], [Vector3(11, 0.25, -17), 2500],
		[Vector3(-10, 1.25, -15), 1000], [Vector3(-6, 1.25, -17), 1000],
	]
	for i in loot.size():
		var bag = LootScript.new()
		bag.name = "Loot%d" % i
		bag.heist = self
		bag.value = loot[i][1]
		bag.kind = "drawer" if i >= 6 else "vault"  # the last two are the office cash drawers
		bag.position = loot[i][0]
		add_child(bag)
		_bags.append(bag)
		_items.append(bag)

	# The van's tool rack: a low table along the van's left side, by the back doors.
	# (Inside the van body the tools couldn't be targeted.)
	var rack_len := RACK_STEP * VAN_TOOLS.size()
	var rack_center_z := RACK_Z0 + RACK_STEP * (VAN_TOOLS.size() - 1) / 2.0
	# The job brief, painted on the van's side above the rack.
	var board := Label3D.new()
	board.name = "BriefBoard"
	board.text = "THE JOB\n" + "\n".join(PackedStringArray(BRIEF))
	board.font_size = 36
	board.outline_size = 8
	board.position = Vector3(-1.26, 1.75, 10.6)
	board.rotation.y = deg_to_rad(-90)  # readable from the west side, where the rack is
	add_child(board)

	_box(self, "ToolRack", Vector3(RACK_X, RACK_TOP / 2.0, rack_center_z),
		Vector3(0.6, RACK_TOP, rack_len), Color(0.3, 0.3, 0.33))
	for i in VAN_TOOLS.size():
		var t = ToolScript.new()
		t.name = "Tool_" + VAN_TOOLS[i]
		t.heist = self
		t.tool_id = VAN_TOOLS[i]
		t.position = Vector3(RACK_X, RACK_TOP + 0.2, RACK_Z0 + RACK_STEP * i)
		add_child(t)
		_tools.append(t)
		_items.append(t)


func _add_guard(n: String, route: Array[Vector3]) -> void:
	var g = GuardScript.new()
	g.name = n
	g.heist = self
	g.waypoints = route
	g.position = route[0]
	add_child(g)
	_guards.append(g)


func _add_camera(n: String, pos: Vector3, yaw: float) -> void:
	var c = CameraScript.new()
	c.name = n
	c.heist = self
	c.base_yaw = yaw
	c.position = pos
	add_child(c)
	_cameras.append(c)


func _wall_x(z: float, x1: float, x2: float) -> void:
	_box(_nav, "Wall", Vector3((x1 + x2) / 2, WALL_H / 2, z), Vector3(absf(x2 - x1) + WALL_T, WALL_H, WALL_T), C_WALL)


func _wall_z(x: float, z1: float, z2: float) -> void:
	_box(_nav, "Wall", Vector3(x, WALL_H / 2, (z1 + z2) / 2), Vector3(WALL_T, WALL_H, absf(z2 - z1) + WALL_T), C_WALL)


## A solid box: StaticBody3D (layer 1, "world") with a mesh and collision.
func _box(parent: Node, n: String, center: Vector3, size: Vector3, color: Color) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = n
	body.position = center
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.add_child(shape)
	_visual_box(body, Vector3.ZERO, size, color)
	parent.add_child(body, true)
	return body


func _visual_box(parent: Node, center: Vector3, size: Vector3, color: Color) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	bm.material = _mat(color)
	mi.mesh = bm
	mi.position = center
	parent.add_child(mi)
	return mi


func _mat(color: Color) -> StandardMaterial3D:
	if not _materials.has(color):
		var m := StandardMaterial3D.new()
		m.albedo_color = color
		if color.a < 1.0:
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_materials[color] = m
	return _materials[color]
