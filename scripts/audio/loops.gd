class_name Loops
extends Node
## Looping sounds and ambience (#71, audio spec "Tools", "Level", "Police"):
## the drill and the laptop while someone uses them, a burning thermal charge,
## live laser grids, active cameras, the van's engine once the alarm is up, police sirens that close
## in as the police timer falls, a room tone per target, and (#444) the
## Founder's Statue wobbling, the gold cart rolling and loose things scraping.
##
## Every peer works these out for itself from synced state (players'
## `using_tool`, the roll-up doors' `burn_left`, the cameras, the heist's state,
## timer and level), a few times a second; nothing new is sent over the network.
## Positional loops play on the Loops bus (under World; ducks −3 dB under voice
## chat) at their source; the sirens and the room tone play flat on the Ambience
## bus (ducks −4 dB). Nothing plays outside a session (the main menu).
## Files: assets/audio/shared/loop_<sound>.ogg and amb_room_<level>.ogg, imported
## with loop=true; a missing file is skipped (no placeholder drones).
## Sfx creates this node. No loop depends on anyone's role.

const HeistScript := preload("res://scripts/gameplay/heist.gd")
const SOUND_DIR := "res://assets/audio/shared/"
## Seconds between re-working-out which loops should play.
const TICK := 0.25
## Seconds to fade a loop in or out.
const FADE := 0.6
## Tools whose use loops while the hold runs: tool id -> sound.
const TOOL_LOOPS := {"drill": "drill", "laptop": "laptop"}
## sound -> [max distance in metres (0 = flat), volume dB, bus, optional fade-in s (else FADE)].
const SOUNDS := {
	"drill": [25.0, 0.0, "Loops"],  # i18n-ignore
	"laptop": [8.0, 0.0, "Loops"],  # i18n-ignore
	"thermal_fuse": [20.0, 0.0, "Loops"],  # i18n-ignore
	"laser_hum": [5.0, 0.0, "Loops"],  # i18n-ignore
	"camera_servo": [6.0, 8.0, "Loops"],  # i18n-ignore (the file is sparse and quiet, -36 LUFS)
	"van_idle": [14.0, -6.0, "Loops"],  # i18n-ignore
	"van_ride": [0.0, -3.0, "Ambience"],  # i18n-ignore (the ride's engine rumble, #400)
	"sirens": [0.0, 0.0, "Ambience"],  # i18n-ignore
	"room": [0.0, -6.0, "Ambience"],  # i18n-ignore
	"statue_wobble": [20.0, 0.0, "Loops"],  # i18n-ignore (#444)
	"cart_roll": [18.0, 0.0, "Loops"],  # i18n-ignore (#444)
	"scrape": [10.0, 0.0, "Loops", 0.12],  # i18n-ignore (#444: a bump is short, so it comes in fast)
}
## Sirens: this quiet (dB) with the whole police timer left, rising to SIREN_NEAR_DB
## as it runs out, and SIREN_ASSAULT_DB once the police storm in.
const SIREN_FAR_DB := -26.0
const SIREN_NEAR_DB := -8.0
const SIREN_ASSAULT_DB := -6.0
## The statue's wobble rises from WOBBLE_START_DB to full over WOBBLE_RISE s
## (the brief: "a hum that rises until it's steadied").
const WOBBLE_START_DB := -12.0
const WOBBLE_RISE := 2.0
## The gold cart rolls (cart_roll) from ROLL_MIN m/s on the flat, at full volume
## from ROLL_FULL (about the pair's pace), quieter (ROLL_QUIET_DB) at a crawl.
const ROLL_MIN := 0.3
const ROLL_FULL := 3.0
const ROLL_QUIET_DB := -10.0
## Faster than this (m/s) between two ticks, it was put somewhere (Play again, a teleport): no roll.
const ROLL_JUMP := 8.0
## At most this many scrapes at once, the nearest to the listener (a pile shoved together).
const MAX_SCRAPES := 3

var _t := 0.0
var _loops := {}  # key -> {player, node (Node3D or null), sound, target_db, db}
var _last_tools := {}  # player name -> using_tool last seen (for the --log line)
var _wobble_since := {}  # statue instance id -> when its wobble started (ms)
var _last_flat := {}  # cart instance id -> [position, ms] at the last tick


# --- Pure rules (unit-tested) -------------------------------------------------------

## The siren volume (dB) for a heist state and police timer (seconds left of
## `total`), or -80 when there are no sirens (before the alarm, after the end).
static func siren_db(state: int, time_left: float, total: float) -> float:
	if state == HeistScript.State.ASSAULT:
		return SIREN_ASSAULT_DB
	if state != HeistScript.State.ALARM:
		return -80.0
	var near := 1.0 - clampf(time_left / maxf(total, 1.0), 0.0, 1.0)
	return lerpf(SIREN_FAR_DB, SIREN_NEAR_DB, near)


## The wobble's volume (dB) `t` seconds after it started.
static func wobble_db(t: float) -> float:
	return lerpf(WOBBLE_START_DB, 0.0, clampf(t / WOBBLE_RISE, 0.0, 1.0))


## The cart's roll volume (dB) at `speed` m/s on the flat, or -80 below ROLL_MIN.
static func roll_db(speed: float) -> float:
	if speed < ROLL_MIN:
		return -80.0
	return lerpf(ROLL_QUIET_DB, 0.0, clampf((speed - ROLL_MIN) / (ROLL_FULL - ROLL_MIN), 0.0, 1.0))


## Placeholders for loops with no file yet: sound -> [the loop to use, pitch
## scale]. The ride's rumble (#400) was the van's idle pitched down until
## loop_van_ride.ogg existed (2026-12-04); kept for a checkout without it.
const STAND_INS := {"van_ride": ["van_idle", 0.72]}  # i18n-ignore
## A target whose room tone isn't made yet borrows another's: the Head Office
## the small bank's (the Head Office had its own from 2026-12-04, amb_room_grand_bank.ogg);
## High Street the small bank's until amb_room_high_street.ogg is made (ASSET_MANIFEST, #624).
const ROOM_STAND_INS := {"grand_bank": "bank", "high_street": "bank"}  # i18n-ignore


## The file for a loop sound ("room" takes the level id), or "" if none exists.
## A sound with a stand-in uses the stand-in's file until its own exists.
static func file_for(sound: String, level_id := "") -> String:
	var p := SOUND_DIR + ("amb_room_%s.ogg" % level_id if sound == "room" else "loop_%s.ogg" % sound)
	if ResourceLoader.exists(p):
		return p
	if sound == "room" and ROOM_STAND_INS.has(level_id):
		return file_for("room", ROOM_STAND_INS[level_id])
	return file_for(STAND_INS[sound][0]) if STAND_INS.has(sound) else ""


## The pitch scale a loop plays at: 1, or its stand-in's while it has no file.
static func pitch_for(sound: String) -> float:
	if STAND_INS.has(sound) and not ResourceLoader.exists(SOUND_DIR + "loop_%s.ogg" % sound):
		return STAND_INS[sound][1]
	return 1.0


## The loop for a player using a tool, or "".
static func tool_sound(using_tool: String) -> String:
	return TOOL_LOOPS.get(using_tool, "")


# --- Running ------------------------------------------------------------------------

func _process(delta: float) -> void:
	_t += delta
	if _t >= TICK:
		_t = 0.0
		_reconcile(_wanted())
	for key in _loops.keys():
		var l: Dictionary = _loops[key]
		var step := 80.0 * delta / (float(l.fade) if l.db < l.target_db else FADE)
		if l.node != null:
			if not is_instance_valid(l.node) or not l.node.is_inside_tree():
				l.target_db = -80.0  # freed, or a level being swapped out (Play again)
				l.node = null
			else:
				l.player.global_position = l.node.global_position
		l.db = move_toward(l.db, l.target_db, step)
		l.player.volume_db = l.db
		if l.db <= -80.0 and l.target_db <= -80.0:
			l.player.queue_free()
			_loops.erase(key)


## key -> {sound, node (Node3D to follow, or null for flat), db}: what should play now.
func _wanted() -> Dictionary:
	var out := {}
	var heist := get_tree().get_first_node_in_group("heist")
	if heist == null or not Network._in_session:  # the menu: the heist node stays, its state too
		return out
	var active: bool = heist.is_active()
	var level_id: String = heist.level_id
	var riding: bool = heist.has_method("riding") and heist.riding()
	if riding:  # the ride (#400): the engine under the floor, not the target's room tone
		out["ride"] = {"sound": "van_ride", "node": null, "db": 0.0}
	elif active or heist.state == HeistScript.State.STAGING:
		out["room:" + level_id] = {"sound": "room", "node": null, "db": 0.0, "level": level_id}
	if heist.is_alarm():  # the getaway driver keeps the engine running (not while the crew talks at the van)
		out["van"] = {"sound": "van_idle", "node": _van_anchor(), "db": 0.0}
	var sirens := siren_db(heist.state, heist.time_left, heist.police_time())
	if sirens > -80.0:
		out["sirens"] = {"sound": "sirens", "node": null, "db": sirens}
	if not active:
		_last_flat.clear()  # a reading across Play again would be a jump, not a roll (QA)
		_wobble_since.clear()
		return out
	var players: Array = heist.players_root.get_children() if heist.players_root else []
	for p: Node in players:
		var using := str(p.get("using_tool")) if p.get("using_tool") != null else ""
		if Network.dev_log_positions and _last_tools.get(p.name, "") != using:  # --log: the synced flag
			print("[loops] player %s using '%s'" % [p.name, using])  # i18n-ignore
		_last_tools[p.name] = using
		var s := tool_sound(using)
		if s != "" and p is Node3D:
			out["tool:%s:%s" % [p.name, s]] = {"sound": s, "node": p, "db": 0.0}
	for n in _scan(heist):
		if (n is RollUpDoor or n is ChargePlug) and n.is_burning():
			out["fuse:%d" % n.get_instance_id()] = {"sound": "thermal_fuse", "node": n, "db": 0.0}
		elif n is LaserGrid and n.is_live():
			out["laser:%d" % n.get_instance_id()] = {"sound": "laser_hum", "node": n, "db": 0.0, "at": n.area.get_center()}
	if heist.cameras_on:
		for c: Node in get_tree().get_nodes_in_group("security_cameras"):
			if c is Node3D and c.get("jammed_left") != null and c.jammed_left <= 0.0:
				out["cam:%d" % c.get_instance_id()] = {"sound": "camera_servo", "node": c, "db": 0.0}
	_loose_loops(out)
	return out


## The statue's wobble, the cart's roll and scrapes (#444), from synced state:
## FounderStatue.wobbling, where the cart is drawn, Carryable.sliding.
func _loose_loops(out: Dictionary) -> void:
	var now := Time.get_ticks_msec()
	var seen := {}
	var scrapes: Array[Node3D] = []
	for it: Node in get_tree().get_nodes_in_group("loose_items"):
		if not it is Node3D or not it.is_inside_tree():
			continue
		var id := it.get_instance_id()
		seen[id] = true
		if it.get("wobbling") == true:
			if not _wobble_since.has(id):
				_wobble_since[id] = now
			out["wobble:%d" % id] = {"sound": "statue_wobble", "node": it, "db": wobble_db((now - int(_wobble_since[id])) / 1000.0)}
		else:
			_wobble_since.erase(id)
		if it is GoldCart:
			var pos: Vector3 = (it as Node3D).global_position
			var last: Array = _last_flat.get(id, [pos, now])
			_last_flat[id] = [pos, now]
			var dt := (now - int(last[1])) / 1000.0
			var d: Vector3 = pos - (last[0] as Vector3)
			# No reading over a long gap (a frame hitch, a pause): only from tick to tick.
			var speed := Vector2(d.x, d.z).length() / dt if dt > 0.0 and dt <= TICK * 3.0 else 0.0
			var db := roll_db(speed)
			if db > -80.0 and speed < ROLL_JUMP and absf(d.y) < 0.5:  # not riding the hoist, not put back by a rule
				out["roll:%d" % id] = {"sound": "cart_roll", "node": it, "db": db}
		elif it.get("sliding") == true and int(it.get("carried_by")) == 0:
			scrapes.append(it)
	var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
	if scrapes.size() > MAX_SCRAPES and cam != null:
		var at := cam.global_position
		scrapes.sort_custom(func(a: Node3D, b: Node3D) -> bool: return a.global_position.distance_squared_to(at) < b.global_position.distance_squared_to(at))
	for it: Node3D in scrapes.slice(0, MAX_SCRAPES):
		out["scrape:%d" % it.get_instance_id()] = {"sound": "scrape", "node": it, "db": 0.0}
	for id in _last_flat.keys():
		if not seen.has(id):
			_last_flat.erase(id)
	for id in _wobble_since.keys():
		if not seen.has(id):
			_wobble_since.erase(id)


var _scan_cache: Array = []
var _scan_level: Node = null


## Roll-up doors and laser grids of the current level (rescanned when the level changes).
func _scan(heist: Node) -> Array:
	var level: Node = heist.level if heist.level != null else heist
	if level != _scan_level or _scan_cache.any(func(n: Variant) -> bool: return not is_instance_valid(n)):
		_scan_level = level
		_scan_cache = []
		var stack: Array[Node] = [level]
		while not stack.is_empty():
			var n: Node = stack.pop_back()
			if n is RollUpDoor or n is LaserGrid or n is ChargePlug:
				_scan_cache.append(n)
			stack.append_array(n.get_children())
	return _scan_cache


var _van: Node3D


## A node at the van (made once): its engine, under the cab (#395).
func _van_anchor() -> Node3D:
	if _van == null or not is_instance_valid(_van):
		_van = Node3D.new()
		_van.name = "VanIdleAnchor"
		add_child(_van)
	_van.global_position = Vector3(0, 1.0, DispatchVan.REAR_Z + 7.0)
	return _van


func _reconcile(want: Dictionary) -> void:
	for key in _loops:
		if not want.has(key):
			_loops[key].target_db = -80.0
	for key in want:
		var w: Dictionary = want[key]
		var cfg: Array = SOUNDS[w.sound]
		var target: float = cfg[1] + w.db
		if _loops.has(key):
			_loops[key].target_db = target
			continue
		var f := file_for(w.sound, w.get("level", ""))
		if f == "":
			continue
		var player: Node
		if cfg[0] > 0.0:
			var p3 := AudioStreamPlayer3D.new()
			p3.max_distance = cfg[0]
			# About -31 dB by max_distance, so it fades out rather than cutting off.
			p3.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_SQUARE_DISTANCE
			p3.unit_size = cfg[0] / 6.0
			player = p3
		else:
			player = AudioStreamPlayer.new()
		player.bus = cfg[2]
		player.stream = load(f)
		player.pitch_scale = pitch_for(w.sound)
		player.volume_db = -80.0
		add_child(player)
		var node: Node3D = w.node
		if player is AudioStreamPlayer3D:
			player.global_position = w.at if w.has("at") else node.global_position
			if w.has("at"):
				node = null  # a fixed spot (a laser grid's centre)
		player.play()
		_loops[key] = {"player": player, "node": node, "sound": w.sound, "target_db": target, "db": -80.0, "fade": cfg[3] if cfg.size() > 3 else FADE}
		if Network.dev_log_positions:  # --log: real-run checks
			print("[loops] %s %s %s" % [key, f.get_file(), "flat" if cfg[0] == 0.0 else "%.0f m" % cfg[0]])  # i18n-ignore


## Loops playing now (key -> sound), for tests and the debug log.
func playing() -> Dictionary:
	var out := {}
	for key in _loops:
		if _loops[key].target_db > -80.0:
			out[key] = _loops[key].sound
	return out


func _exit_tree() -> void:
	for key in _loops:  # stop decoding on quit
		_loops[key].player.stop()
