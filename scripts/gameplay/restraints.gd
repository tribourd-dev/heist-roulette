extends Node
## Grab, tie, untie and struggle between players. Host-authoritative, and works
## in any level: it only asks the level (group "heist") whether the heist is
## running, who is guard-caught, where players are, and to drop a tied player's bag.
##
## Every action is timed on the host. A player's machine calls
## request_action_start(kind, target_id) when E goes down and request_action_end()
## when it's released. The host re-checks the rules and the range every tick and
## finishes the action when its time is up.
##
## - grab:  anyone -> a free player. After GRAB_TIME the target is held for as long
##          as the grabber keeps holding E and stays within HOLD_BREAK_RANGE.
## - tie:   a *second* player -> a held player. After TIE_TIME the target is tied
##          (the grab ends, and their bag is dropped). A player lying limp
##          (knocked out, knocked down, slipped) is tied straight from the
##          floor in LIMP_TIE_TIME, by anyone: no grab first (a downed player
##          isn't grabbed: E ties them, T picks them up, LimpBodies).
##          Their knock-out holds while they're being tied (Punches).
## - untie: one player -> a tied player. After UNTIE_TIME they're free.
## - struggle: the held player taps Space (request_struggle_tap). STRUGGLE_TAPS
##          taps break free, but only while nobody is mid-tie. It decays when idle.
##          Breaking free or being untied gives REGRAB_COOLDOWN seconds of immunity.
##
## Held/tied status is public (synced to everyone). Roles are not handled here.
## Rules: docs/superpowers/specs/2026-11-28-saboteur-design.md

const NetUtil := preload("res://scripts/net_util.gd")

const GRAB_TIME := 0.5
const GRAB_RANGE := 2.0
const HOLD_BREAK_RANGE := 2.5
const TIE_TIME := 4.0
const LIMP_TIE_TIME := 2.5  # a limp player can't fight it
const UNTIE_TIME := 5.0
const ACTION_RANGE := 3.0  # tie/untie: how close you must stay
const STRUGGLE_TAPS := 12
const STRUGGLE_DECAY := 0.15  # struggle bar lost per second when not tapping
## Struggle taps the host counts (K15): a bucket refilling TAP_RATE a second,
## holding up to TAP_BURST, so taps bunched up by lag still count but a script
## can't send a hundred at once.
const TAP_RATE := 15.0
const TAP_BURST := 4.0
var _tap_bucket := {}  # host: target -> [tokens, time (s)]
const REGRAB_COOLDOWN := 3.0

## Host only: held/tied state of `id` changed.
signal restraint_changed(id: int)

# --- Synced (host -> everyone) ------------------------------------------------------
## target peer id -> grabber peer id
var held_by := {}
var tied_ids := PackedInt32Array()
## held target peer id -> struggle bar 0..1
var struggle := {}
## actor peer id -> [kind: String, target: int, progress 0..1], for HUD bars
var actions := {}

## The level (heist.gd). Found by group if not set (tests set a stand-in).
var heist: Node

# --- Host only ------------------------------------------------------------------------
var _active := {}     # actor -> {kind, target, t}
var _cooldown := {}   # target -> seconds left
var _was_running := false
var _last_logged := ""


func _ready() -> void:
	add_to_group("restraints")
	add_to_group("interaction_providers")
	NetUtil.add_sync(self, [".:held_by", ".:tied_ids", ".:struggle", ".:actions"])
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	Network.session_started.connect(_on_session_started)


## --log: every peer prints the (synced) restraint state whenever it changes.
func _process(_delta: float) -> void:
	if not Network.dev_log_positions:
		return
	var line := "held=%s tied=%s" % [held_by, tied_ids]  # i18n-ignore
	if line != _last_logged:
		_last_logged = line
		print("[restraints] me=%d %s" % [multiplayer.get_unique_id(), line])


# --- Queries (every peer) ----------------------------------------------------------------

func is_held(id: int) -> bool:
	return held_by.has(id)


func is_tied(id: int) -> bool:
	return id in tied_ids


## The peer holding `id`, or 0.
func grabber_of(id: int) -> int:
	return held_by.get(id, 0)


## Whether `actor` may start `action` ("grab", "tie", "untie") on `target`.
## Pure: `s` = {held_by, tied_ids, caught_ids, cooldown_ids, active}.
static func can_act(action: String, actor: int, target: int, s: Dictionary) -> bool:
	if not s.active or actor == target:
		return false
	var held: Dictionary = s.held_by
	var tied: PackedInt32Array = s.tied_ids
	var caught: PackedInt32Array = s.caught_ids
	var nabbed: Array = s.get("nabbed_ids", [])  # in a guard's grip (GuardCatch)
	# The actor must be free and not busy holding someone.
	if held.has(actor) or actor in tied or actor in caught or actor in held.values() or actor in nabbed \
			or actor in s.get("limp_ids", []):  # lying on the floor themselves
		return false
	match action:
		"grab":
			# Not someone lying limp (knocked out, knocked down, slipped): them you
			# tie from the floor (E) or pick up and carry (LimpBodies, T).
			return not (target in tied or target in caught or held.has(target) or target in s.cooldown_ids or target in nabbed
				or target in s.get("limp_ids", []))
		"tie":
			var limp: bool = target in s.get("limp_ids", []) and not held.has(target)
			return ((held.has(target) and held[target] != actor) or limp) and not target in tied
		"untie":
			return target in tied
	return false


## How long tying `target` takes: quicker if they lie limp (no grab, no fight). Pure.
static func tie_time(target: int, s: Dictionary) -> float:
	return LIMP_TIE_TIME if target in s.get("limp_ids", []) and not s.held_by.has(target) else TIE_TIME


## Is someone tying `target` right now (synced: every peer)?
func being_tied(target: int) -> bool:
	for a in actions.values():
		if a[0] == "tie" and int(a[1]) == target:
			return true
	return false


## One step of the struggle bar. Pure.
static func struggle_step(value: float, tie_in_progress: bool, tapped: bool, delta: float) -> float:
	if tapped:
		return value if tie_in_progress else minf(1.0, value + 1.0 / STRUGGLE_TAPS)
	return maxf(0.0, value - STRUGGLE_DECAY * delta)


## Interaction provider: what `peer` can do to `target` right now. Restraint
## actions carry "hold_action": the player calls request_action_start/end
## instead of request_interact.
func get_interaction(target: String, peer: int) -> Dictionary:
	if not target.begins_with("player:"):
		return {}
	var id := target.substr(7).to_int()
	var s := _snapshot()
	if can_act("tie", peer, id, s):
		return {"prompt": "Tie up", "time": tie_time(id, s), "hold_action": "tie"}
	if can_act("untie", peer, id, s):
		return {"prompt": "Untie", "time": UNTIE_TIME, "hold_action": "untie"}
	if can_act("grab", peer, id, s):
		return {"prompt": "Grab", "time": GRAB_TIME, "hold_action": "grab"}
	return {}


## Interaction provider: restraints have no one-shot interactions (see hold_action).
@rpc("any_peer", "call_local", "reliable")
func request_interact(_target: String) -> void:
	pass


# --- Requests (sent to the host) ----------------------------------------------------------

@rpc("any_peer", "call_local", "reliable")
func request_action_start(kind: String, target_id: int) -> void:
	var lvl := _level()  # the field fills lazily: maybe not yet on the first request
	if multiplayer.is_server() and lvl != null and lvl.move_ok(_sender()):  # #255
		_start_action(_sender(), kind, target_id)


@rpc("any_peer", "call_local", "reliable")
func request_action_end() -> void:
	if multiplayer.is_server():
		_end_action(_sender())


@rpc("any_peer", "call_local", "reliable")
func request_struggle_tap() -> void:
	if multiplayer.is_server():
		_struggle_tap(_sender())


# --- Host logic ----------------------------------------------------------------------------

func _physics_process(delta: float) -> void:
	if multiplayer.is_server():
		_host_step(delta)


func _host_step(delta: float) -> void:
	var lvl := _level()
	var running: bool = lvl != null and lvl.is_active()
	if running and not _was_running:
		_clear_restraints()  # a fresh heist starts with nobody restrained
	_was_running = running
	if not running:
		_active.clear()
		actions = {}
		if not held_by.is_empty():
			for id in held_by.keys():
				_release(id)
		return

	for id in _cooldown.keys():
		_cooldown[id] -= delta
		if _cooldown[id] <= 0.0:
			_cooldown.erase(id)

	for id in struggle.keys():
		struggle[id] = struggle_step(struggle[id], false, false, delta)

	var s := _snapshot()
	var progress := {}
	for actor in _active.keys():
		if not _active.has(actor):
			continue  # ended by an earlier action this tick
		var a: Dictionary = _active[actor]
		if not _step_action(actor, a, delta, s):
			_active.erase(actor)
			continue
		s = _snapshot()
		var duration := float(a.get("dur", _duration(a.kind)))
		progress[actor] = [a.kind, a.target, clampf(a.t / duration, 0.0, 1.0) if duration > 0.0 else 1.0]
	actions = progress


## Advances one actor's action. Returns false when the action is over.
func _step_action(actor: int, a: Dictionary, delta: float, s: Dictionary) -> bool:
	var target: int = a.target
	if a.kind == "grab" and held_by.get(target, 0) == actor:
		# Holding: lasts while the grabber is free and close enough.
		var grabber_free := not (is_tied(actor) or _is_caught(actor) or held_by.has(actor))
		if not grabber_free or _dist(actor, target) > HOLD_BREAK_RANGE:
			_release(target)
			return false
		return true

	var reach := GRAB_RANGE if a.kind == "grab" else ACTION_RANGE
	if not can_act(a.kind, actor, target, s) or _dist(actor, target) > reach:
		return false
	a.t += delta
	if a.t < float(a.get("dur", _duration(a.kind))):
		return true

	match a.kind:
		"grab":
			held_by[target] = actor
			struggle[target] = 0.0
			restraint_changed.emit(target)
			return true  # keeps going as the hold
		"tie":
			var grabber: int = held_by.get(target, 0)
			_release(target)
			_active.erase(grabber)
			tied_ids.append(target)
			# Being tied drops whatever you hold (loot or, in M4, a tool).
			if _level() and _level().has_method("drop_item_of"):
				_level().drop_item_of(target)
			elif _level() and _level().has_method("drop_bag_of"):
				_level().drop_bag_of(target)
			print("[restraints] %d tied by %d" % [target, actor])
			restraint_changed.emit(target)
		"untie":
			var i := tied_ids.find(target)
			if i >= 0:
				tied_ids.remove_at(i)
			_cooldown[target] = REGRAB_COOLDOWN
			print("[restraints] %d untied by %d" % [target, actor])
			restraint_changed.emit(target)
	return false


func _start_action(actor: int, kind: String, target: int) -> void:
	_end_action(actor)
	if not kind in ["grab", "tie", "untie"]:
		return
	if not can_act(kind, actor, target, _snapshot()):
		return
	var reach := GRAB_RANGE if kind == "grab" else ACTION_RANGE
	if _dist(actor, target) > reach:
		return
	var s := _snapshot()
	_active[actor] = {"kind": kind, "target": target, "t": 0.0,
		"dur": tie_time(target, s) if kind == "tie" else _duration(kind)}


func _end_action(actor: int) -> void:
	if not _active.has(actor):
		return
	var a: Dictionary = _active[actor]
	_active.erase(actor)
	if a.kind == "grab" and held_by.get(a.target, 0) == actor:
		_release(a.target)


func _struggle_tap(target: int, now := -1.0) -> void:
	if not held_by.has(target):
		return
	if now < 0.0:
		now = Time.get_ticks_msec() / 1000.0
	var b: Array = _tap_bucket.get(target, [TAP_BURST, now])
	var tokens := minf(TAP_BURST, float(b[0]) + (now - float(b[1])) * TAP_RATE)
	if tokens < 1.0:
		_tap_bucket[target] = [tokens, now]
		return  # faster than any human taps: a script (K15)
	_tap_bucket[target] = [tokens - 1.0, now]
	struggle[target] = struggle_step(struggle.get(target, 0.0), _tie_in_progress(target), true, 0.0)
	if struggle[target] >= 0.999:
		var grabber: int = held_by[target]
		_release(target)
		_active.erase(grabber)
		_cooldown[target] = REGRAB_COOLDOWN
		print("[restraints] %d broke free from %d" % [target, grabber])


func _release(target: int) -> void:
	if held_by.erase(target):
		restraint_changed.emit(target)
	struggle.erase(target)


func _on_peer_disconnected(id: int) -> void:
	if not multiplayer.is_server():
		return
	_end_action(id)
	for target in held_by.keys():
		if held_by[target] == id:
			_release(target)
	_release(id)
	for actor in _active.keys():
		if _active[actor].target == id:
			_active.erase(actor)
	var i := tied_ids.find(id)
	if i >= 0:
		tied_ids.remove_at(i)
	_cooldown.erase(id)


## Host: nobody held, tied or mid-action.
func clear_all() -> void:
	_active.clear()
	actions = {}
	_clear_restraints()


## Nobody held or tied, no cooldowns. Actions in progress are left alone: they
## can only start while the heist is running, so they belong to the new heist.
func _clear_restraints() -> void:
	_cooldown.clear()
	held_by = {}
	tied_ids = PackedInt32Array()
	struggle = {}


func _tie_in_progress(target: int) -> bool:
	for a in _active.values():
		if a.kind == "tie" and a.target == target:
			return true
	return false


func _snapshot() -> Dictionary:
	var lvl := _level()
	var caught := PackedInt32Array()
	if lvl != null and "cuffed_ids" in lvl:
		caught = lvl.cuffed_ids
	return {
		"held_by": held_by, "tied_ids": tied_ids, "caught_ids": caught,
		"cooldown_ids": PackedInt32Array(_cooldown.keys()),
		"nabbed_ids": lvl.get_guard_catch().grabs.keys() if lvl != null and lvl.has_method("get_guard_catch") and lvl.get_guard_catch() != null else [],
		"active": lvl != null and lvl.is_active(),
		"limp_ids": _limp_ids(lvl),
	}


## Players lying limp right now (every peer: the bodies are synced).
func _limp_ids(lvl: Node) -> Array:
	var out: Array = []
	var limp = lvl.get_limp_bodies() if lvl != null and lvl.has_method("get_limp_bodies") else null
	if limp == null:
		return out
	for b in limp.all():
		var id: int = limp.player_id(limp.character_for(b))
		if id != 0:
			out.append(id)
	return out


## Guard-caught, or in a guard's grip (GuardCatch): either way, hands busy.
func _is_caught(id: int) -> bool:
	var lvl := _level()
	return lvl != null and (lvl.is_cuffed(id) or (lvl.has_method("is_nabbed") and lvl.is_nabbed(id)))


func _dist(a: int, b: int) -> float:
	var lvl := _level()
	if lvl == null:
		return INF
	var pa: Node3D = lvl.get_player(a)
	var pb: Node3D = lvl.get_player(b)
	if pa == null or pb == null:
		return INF
	if not Storey.same(pa.global_position, pb.global_position):
		return INF  # a floor between them (storeys)
	return Vector2(pa.global_position.x, pa.global_position.z).distance_to(
		Vector2(pb.global_position.x, pb.global_position.z))


static func _duration(kind: String) -> float:
	match kind:
		"grab":
			return GRAB_TIME
		"tie":
			return TIE_TIME
		"untie":
			return UNTIE_TIME
	return 0.0


func _on_session_started() -> void:
	if multiplayer.is_server() and Network.dev_restraint_run:
		_dev_restraint_run()


## --dev-restraint-run (host): once two clients have joined, runs the host-side
## rules on real peers: host grabs client A, client B ties A, host unties A,
## then host grabs A again and A struggles free. Then a guard grabs a client
## (DevCatchRun.crew). Clients see it via --log.
## Spawn the clients close to the host, e.g. --start-at=-2,2.5 and --start-at=-1,2.5.
func _dev_restraint_run() -> void:
	var lvl := _level()
	var waited := 0.0
	while lvl.get_players().size() < 3 and waited < 15.0:
		await get_tree().create_timer(0.25).timeout
		waited += 0.25
	if lvl.has_method("start_heist"):
		lvl.start_heist()
	var ids: Array[int] = []
	for p in lvl.get_players():
		if p.name.to_int() != 1:
			ids.append(p.name.to_int())
	ids.sort()
	if ids.size() < 2:
		print("[dev-restraints] FAIL: needs 2 clients, have %d" % ids.size())
		return
	var a := ids[0]
	var b := ids[1]
	await get_tree().create_timer(1.0).timeout
	_start_action(1, "grab", a)
	await get_tree().create_timer(GRAB_TIME + 0.5).timeout
	print("[dev-restraints] host grabbed %d: held=%s" % [a, is_held(a)])
	_start_action(b, "tie", a)
	await get_tree().create_timer(TIE_TIME + 0.5).timeout
	print("[dev-restraints] %d tied %d: tied=%s held=%s" % [b, a, is_tied(a), is_held(a)])
	_end_action(1)
	_start_action(1, "untie", a)
	await get_tree().create_timer(UNTIE_TIME + 0.5).timeout
	print("[dev-restraints] host untied %d: tied=%s" % [a, is_tied(a)])
	await get_tree().create_timer(REGRAB_COOLDOWN + 0.2).timeout
	_start_action(1, "grab", a)
	await get_tree().create_timer(GRAB_TIME + 0.5).timeout
	var now := Time.get_ticks_msec() / 1000.0
	for i in STRUGGLE_TAPS:
		_struggle_tap(a, now + i * 0.1)  # a human pace (K15 caps faster tapping)
	print("[dev-restraints] %d struggled: held=%s" % [a, is_held(a)])
	# Guards grab, then cuff (GuardCatch): a guard grabs a client, who wriggles
	# free, is grabbed again, and the other client bonks the guard.
	await get_tree().create_timer(1.0).timeout
	if lvl.has_method("get_guard_catch"):
		await DevCatchRun.make(self, lvl).crew(a, b)


func _level() -> Node:
	if heist == null or not is_instance_valid(heist):
		heist = get_tree().get_first_node_in_group("heist")
	return heist


func _sender() -> int:
	if Network.bot_sender != 0:
		return Network.bot_sender  # a tutorial bot acting (#152)
	var id := multiplayer.get_remote_sender_id()
	return id if id != 0 else multiplayer.get_unique_id()
