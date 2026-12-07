extends Node
## Tie, untie and self-untie between players, and who is being carried.
## Host-authoritative, and works in any level: it only asks the level (group
## "heist") whether the heist is running, who is guard-caught, where players
## are, who lies limp or is carried (LimpBodies), and to drop a tied player's bag.
## Spec: docs/superpowers/specs/2026-12-06-pick-up-design.md
##
## Every action is timed on the host. A player's machine calls
## request_action_start(kind, target_id) when E goes down and request_action_end()
## when it's released. The host re-checks the rules and the range every tick and
## finishes the action when its time is up.
##
## - tie:   anyone -> a player lying limp (knocked out, knocked down, slipped)
##          who isn't being carried. After TIE_TIME they're tied (their bag is
##          dropped). Their knock-out holds while they're being tied (Punches).
##          A standing player can't be grabbed or tied: down them first.
## - untie: another player -> a tied player. After UNTIE_TIME they're free.
## - loosen: a tied player holds Jump (request_loosen) to work the ropes loose
##          themselves: SELF_UNTIE_TIME in all, kept if they let go.
##
## Carrying (hold T on someone down or tied) is LimpBodies'; `held_by` mirrors
## which players are carried, by whom, so every rule that asks is_held() still
## works. A carried player wriggles free with Punches.wriggle (not while tied).
##
## Held/tied status is public (synced to everyone). Roles are not handled here.

const NetUtil := preload("res://scripts/net_util.gd")

const TIE_TIME := 2.5  # a limp player can't fight it
const LIMP_TIE_TIME := TIE_TIME  # the old name (#416 callers)
const UNTIE_TIME := 5.0
const SELF_UNTIE_TIME := 20.0  # working the ropes loose alone takes a while
const ACTION_RANGE := 3.0  # tie/untie: how close you must stay

## Host only: held/tied state of `id` changed.
signal restraint_changed(id: int)

# --- Synced state (host writes, everyone reads) -----------------------------------------
## carried player peer id -> carrier peer id (a mirror of LimpBodies)
var held_by := {}
var tied_ids := PackedInt32Array()
## tied player peer id -> how far they've worked the ropes loose, 0..1
var loosen := {}
## actor peer id -> [kind: String, target: int, progress 0..1], for HUD bars
var actions := {}

## The level (heist.gd). Found by group if not set (tests set a stand-in).
var heist: Node

# --- Host only ------------------------------------------------------------------------
var _active := {}     # actor -> {kind, target, t}
var _loosening := {}  # tied player -> holding Jump now
var _was_running := false
var _last_logged := ""


func _ready() -> void:
	add_to_group("restraints")
	add_to_group("interaction_providers")
	NetUtil.add_sync(self, [".:held_by", ".:tied_ids", ".:loosen", ".:actions"])
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	Network.session_started.connect(_on_session_started)


## --log: every peer prints the (synced) restraint state whenever it changes.
func _process(_delta: float) -> void:
	if not Network.dev_log_positions:
		return
	var line := "carried=%s tied=%s" % [held_by, tied_ids]  # i18n-ignore
	if line != _last_logged:
		_last_logged = line
		print("[restraints] me=%d %s" % [multiplayer.get_unique_id(), line])


# --- Queries (every peer) ----------------------------------------------------------------

## Being carried by someone (LimpBodies).
func is_held(id: int) -> bool:
	return held_by.has(id)


func is_tied(id: int) -> bool:
	return id in tied_ids


## The peer carrying `id`, or 0.
func grabber_of(id: int) -> int:
	return held_by.get(id, 0)


## How far tied `id` has worked the ropes loose, 0..1.
func loosened(id: int) -> float:
	return float(loosen.get(id, 0.0))


## Whether `actor` may start `action` ("tie", "untie") on `target`.
## Pure: `s` = {held_by, tied_ids, caught_ids, active, limp_ids, carrying_ids, nabbed_ids}.
static func can_act(action: String, actor: int, target: int, s: Dictionary) -> bool:
	if not s.active or actor == target:
		return false
	var held: Dictionary = s.held_by
	var tied: PackedInt32Array = s.tied_ids
	var caught: PackedInt32Array = s.caught_ids
	var nabbed: Array = s.get("nabbed_ids", [])  # in a guard's grip (GuardCatch)
	# The actor must be free, on their feet and not carrying anyone.
	if held.has(actor) or actor in tied or actor in caught or actor in nabbed \
			or actor in s.get("limp_ids", []) or actor in s.get("carrying_ids", []):
		return false
	match action:
		"tie":
			# Only someone lying limp, and not while they're in someone's arms.
			return target in s.get("limp_ids", []) and not held.has(target) and not target in tied \
				and not target in caught
		"untie":
			return target in tied
	return false


## How long tying `target` takes. Pure (kept for callers).
static func tie_time(_target: int, _s: Dictionary) -> float:
	return TIE_TIME


## Is someone tying `target` right now (synced: every peer)?
func being_tied(target: int) -> bool:
	for a in actions.values():
		if a[0] == "tie" and int(a[1]) == target:
			return true
	return false


## One step of the self-untie: `value` 0..1, holding Jump or not. Pure.
static func loosen_step(value: float, holding: bool, delta: float) -> float:
	return minf(1.0, value + delta / SELF_UNTIE_TIME) if holding else value


## Interaction provider: what `peer` can do to `target` right now. Restraint
## actions carry "hold_action": the player calls request_action_start/end
## instead of request_interact.
func get_interaction(target: String, peer: int) -> Dictionary:
	if not target.begins_with("player:"):
		return {}
	var id := target.substr(7).to_int()
	var s := _snapshot()
	if can_act("tie", peer, id, s):
		return {"prompt": "Tie up", "time": TIE_TIME, "hold_action": "tie"}
	if can_act("untie", peer, id, s):
		return {"prompt": "Untie", "time": UNTIE_TIME, "hold_action": "untie"}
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


## A tied player starts (true) or stops (false) working the ropes loose.
@rpc("any_peer", "call_local", "reliable")
func request_loosen(on: bool) -> void:
	if multiplayer.is_server():
		set_loosening(_sender(), on)


## Host: `id` holds Jump to work their ropes loose (or lets go).
func set_loosening(id: int, on: bool) -> void:
	if on and is_tied(id):
		_loosening[id] = true
	else:
		_loosening.erase(id)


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
			held_by = {}
		return

	_mirror_carried(lvl)
	_step_loosen(delta)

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
		progress[actor] = [a.kind, a.target, clampf(a.t / _duration(a.kind), 0.0, 1.0)]
	if progress != actions:
		actions = progress


## Host: held_by = the players LimpBodies says are carried, and by whom.
func _mirror_carried(lvl: Node) -> void:
	var now := {}
	var limp = lvl.get_limp_bodies() if lvl.has_method("get_limp_bodies") else null
	if limp != null:
		for b in limp.all():
			var id: int = limp.player_id(limp.character_for(b))
			if id != 0 and b.carried_by != 0:
				now[id] = b.carried_by
	if now == held_by:
		return
	var was := held_by
	held_by = now
	for id in was:
		if not now.has(id):
			restraint_changed.emit(id)
	for id in now:
		if not was.has(id):
			restraint_changed.emit(id)


## Host: tied players holding Jump work their ropes loose.
func _step_loosen(delta: float) -> void:
	var next := {}
	for id in loosen:
		if is_tied(id):
			next[id] = loosen[id]
	for id in _loosening.keys():
		if not is_tied(id):
			_loosening.erase(id)
			continue
		next[id] = loosen_step(float(next.get(id, 0.0)), true, delta)
	var freed: Array = []
	for id in next:
		if float(next[id]) >= 1.0:
			freed.append(id)
	for id in freed:
		next.erase(id)
	if next != loosen:
		loosen = next
	for id in freed:
		_untie(id, id)


## Advances one actor's action. Returns false when the action is over.
func _step_action(actor: int, a: Dictionary, delta: float, s: Dictionary) -> bool:
	var target: int = a.target
	if not can_act(a.kind, actor, target, s) or _dist(actor, target) > ACTION_RANGE:
		return false
	a.t += delta
	if a.t < _duration(a.kind):
		return true
	match a.kind:
		"tie":
			tied_ids.append(target)
			tied_ids = tied_ids.duplicate()
			# Being tied drops whatever you hold (loot or a tool).
			if _level() and _level().has_method("drop_item_of"):
				_level().drop_item_of(target)
			elif _level() and _level().has_method("drop_bag_of"):
				_level().drop_bag_of(target)
			print("[restraints] %d tied by %d" % [target, actor])
			restraint_changed.emit(target)
		"untie":
			_untie(target, actor)
	return false


## Host: `target` is free of their ropes (`by` themselves, or a teammate).
func _untie(target: int, by: int) -> void:
	var i := tied_ids.find(target)
	if i < 0:
		return
	var t := tied_ids.duplicate()
	t.remove_at(i)
	tied_ids = t
	_loosening.erase(target)
	if loosen.has(target):
		var l := loosen.duplicate()
		l.erase(target)
		loosen = l
	if by == target:
		print("[restraints] %d worked the ropes loose" % target)
		var lvl := _level()
		if lvl != null and lvl.has_signal("heist_event"):
			lvl.heist_event.emit("untied_self", {"id": target})
	else:
		print("[restraints] %d untied by %d" % [target, by])
	restraint_changed.emit(target)


func _start_action(actor: int, kind: String, target: int) -> void:
	_end_action(actor)
	if not kind in ["tie", "untie"]:
		return
	if not can_act(kind, actor, target, _snapshot()):
		return
	if _dist(actor, target) > ACTION_RANGE:
		return
	_active[actor] = {"kind": kind, "target": target, "t": 0.0}


func _end_action(actor: int) -> void:
	_active.erase(actor)


func _on_peer_disconnected(id: int) -> void:
	if not multiplayer.is_server():
		return
	_end_action(id)
	for actor in _active.keys():
		if _active[actor].target == id:
			_active.erase(actor)
	var i := tied_ids.find(id)
	if i >= 0:
		var t := tied_ids.duplicate()
		t.remove_at(i)
		tied_ids = t
	_loosening.erase(id)


## Host: nobody held, tied or mid-action.
func clear_all() -> void:
	_active.clear()
	actions = {}
	_clear_restraints()


## Nobody held or tied. Actions in progress are left alone: they can only
## start while the heist is running, so they belong to the new heist.
func _clear_restraints() -> void:
	held_by = {}
	tied_ids = PackedInt32Array()
	loosen = {}
	_loosening.clear()


func _snapshot() -> Dictionary:
	var lvl := _level()
	var caught := PackedInt32Array()
	if lvl != null and "cuffed_ids" in lvl:
		caught = lvl.cuffed_ids
	return {
		"held_by": held_by, "tied_ids": tied_ids, "caught_ids": caught,
		"nabbed_ids": lvl.get_guard_catch().grabs.keys() if lvl != null and lvl.has_method("get_guard_catch") and lvl.get_guard_catch() != null else [],
		"active": lvl != null and lvl.is_active(),
		"limp_ids": _limp_ids(lvl),
		"carrying_ids": _carrying_ids(lvl),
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


## Players carrying someone right now: their hands are full.
func _carrying_ids(lvl: Node) -> Array:
	var out: Array = []
	var limp = lvl.get_limp_bodies() if lvl != null and lvl.has_method("get_limp_bodies") else null
	if limp == null:
		return out
	for b in limp.all():
		if b.carried_by != 0:
			out.append(b.carried_by)
	return out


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
		"tie":
			return TIE_TIME
		"untie":
			return UNTIE_TIME
	return 0.0


func _on_session_started() -> void:
	if multiplayer.is_server() and Network.dev_restraint_run:
		_dev_restraint_run()


## --dev-restraint-run (host): once two clients have joined, runs the host-side
## rules on real peers (#853): the host knocks client A out, client B ties
## A from the floor, B picks A up (in front: the offset is printed here and, with
## --log, on every peer), A's wriggle is ignored while tied, A works the ropes
## loose, A wriggles free.
## Then a guard grabs a client (DevCatchRun.crew). Clients see it via --log.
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
	var pn = lvl.get_punches()
	var limp = lvl.get_limp_bodies()
	await get_tree().create_timer(1.0).timeout
	pn._hit_crew(1, a, {"result": "ko", "seconds": 3.0})
	await get_tree().create_timer(0.3).timeout
	print("[dev-restraints] host knocked %d out: limp=%s" % [a, a in _limp_ids(lvl)])
	_start_action(b, "tie", a)
	await get_tree().create_timer(TIE_TIME + 0.5).timeout
	print("[dev-restraints] %d tied %d: tied=%s" % [b, a, is_tied(a)])
	var t0 := 0.0
	while a in _limp_ids(lvl) and t0 < 15.0:  # up again, tied
		await get_tree().create_timer(0.25).timeout
		t0 += 0.25
	limp.pick_up_target(b, "player:%d" % a)  # a client carries: its own machine owns where it stands
	await get_tree().create_timer(1.5).timeout
	var carrier: Node3D = lvl.get_player(b)
	var body = limp.body_for(lvl.get_player(a))
	if body != null and carrier != null:
		var rel: Vector3 = carrier.global_basis.inverse() * (body.global_position - carrier.global_position)
		print("[dev-restraints] %d picked up %d: carried=%s ahead=%.2f up=%.2f" % [b, a, is_held(a), -rel.z, rel.y])
	else:
		print("[dev-restraints] %d picked up %d: carried=%s (no body)" % [b, a, is_held(a)])
	var now := Time.get_ticks_msec() / 1000.0
	for i in 10:
		pn.wriggle(a, now + i * 0.2)
	print("[dev-restraints] %d wriggled while tied: carried=%s" % [a, is_held(a)])
	set_loosening(a, true)
	await get_tree().create_timer(SELF_UNTIE_TIME + 0.5).timeout
	print("[dev-restraints] %d worked loose: tied=%s carried=%s" % [a, is_tied(a), is_held(a)])
	now = Time.get_ticks_msec() / 1000.0
	for i in pn.WRIGGLE_TAPS:
		pn.wriggle(a, now + i * 0.2)  # a human pace (K15 caps faster tapping)
	await get_tree().create_timer(0.5).timeout
	print("[dev-restraints] %d wriggled free: carried=%s limp=%s" % [a, is_held(a), a in _limp_ids(lvl)])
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
