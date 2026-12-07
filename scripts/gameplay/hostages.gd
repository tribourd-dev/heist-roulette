class_name Hostages
extends Node
## Hostages (#55): grabbing, tying, untying and dragging civilians, dragging tied
## players, and the hostage area that buys police time.
## Rules: docs/superpowers/specs/2026-11-28-levels-hostages-design.md
##
## E (interaction provider, host-timed holds like restraints.gd):
## - a free civilian: "Grab" (0.5 s, keep holding E). They follow you. Let go
##   and they run to report (CASING) or panic (alarm).
## - a held civilian (someone else is holding them) or one cowering in the alarm:
##   "Tie them up" (3 s, one person).
## - a tied civilian: "Untie them" (3 s, anyone: a deniable sabotage).
## T on a tied civilian or tied player: drag them (heist.get_take/request_take_target).
##   It uses your hand slot and carry speed; G puts them down.
## While the police are coming, each tied civilian in the level's hostage area
## adds BONUS seconds the first time (MAX_BONUS per heist); untying one that
## counted takes BONUS back off, once. Tied players add no time.
##
## Created by heist.gd. Everything is decided on the host; drags and the bonus
## are synced for the HUD and for dragged players (who move themselves).

const NetUtil := preload("res://scripts/net_util.gd")

const GRAB_TIME := 0.5
const TIE_TIME := 3.0
const UNTIE_TIME := 3.0
const GRAB_RANGE := 2.0
const ACTION_RANGE := 3.0
const BREAK_RANGE := 4.0
const FOLLOW_DISTANCE := 1.2
const DRAG_SPEED := 3.4
const CLONE_TIME := 2.0
const CLONE_RANGE := 2.5
const BONUS := 10.0
const MAX_BONUS := 30.0

## The rules (heist.gd).
var heist: Node

# --- Synced (host -> everyone) ---------------------------------------------------
## dragger peer id -> "civ:<name>" or "player:<id>"
var drags := {}
## Seconds added to the police timer this heist.
var hostage_bonus := 0.0
## actor peer id -> [kind, civilian name, progress 0..1, at the knot (#279)] (HUD)
var actions := {}

# --- Host only ------------------------------------------------------------------------
var _active := {}  # actor -> {kind, civ, t}
## civilian name -> seconds they added (0 once the cap was reached)
var _counted := {}
var _penalized: Array[String] = []


func _ready() -> void:
	add_to_group("hostages")
	add_to_group("interaction_providers")
	NetUtil.add_sync(self, [".:drags", ".:hostage_bonus", ".:actions"])


func reset() -> void:
	drags = {}
	actions = {}
	hostage_bonus = 0.0
	_active.clear()
	_counted.clear()
	_penalized.clear()


# --- Queries (every peer) ---------------------------------------------------------------

## What `peer` is dragging ("civ:<name>" / "player:<id>"), or "".
func dragging(peer: int) -> String:
	return drags.get(peer, "")


## Who is dragging tied player `id`, or 0.
func dragger_of_player(id: int) -> int:
	for dragger in drags:
		if drags[dragger] == "player:%d" % id:
			return dragger
	return 0


## Where a dragged tied player moves this frame: toward `leader`, stopping
## FOLLOW_DISTANCE short. Returns the step to take (Vector3.ZERO when close). Pure.
static func follow_step(pos: Vector3, leader: Vector3, delta: float) -> Vector3:
	var to := Vector3(leader.x - pos.x, 0.0, leader.z - pos.z)
	var gap := to.length()
	if gap <= FOLLOW_DISTANCE + 0.05:
		return Vector3.ZERO
	return to / gap * minf(DRAG_SPEED * 1.3 * delta, gap - FOLLOW_DISTANCE)


# --- Interaction provider (E) -------------------------------------------------------------

func get_interaction(target: String, peer: int) -> Dictionary:
	if heist != null and heist.is_active() and target.begins_with("guard:") and _free(peer):
		var g := _guard(target.substr(6))
		if g == null or drags.values().has(target):
			return {}
		if g.tied:
			return {"prompt": "Untie them", "time": UNTIE_TIME, "hold_action": "untie_guard:" + g.name}
		if g.is_down():
			return {"prompt": "Tie them up", "time": TIE_TIME, "hold_action": "tie_guard:" + g.name}
		return {}
	if heist == null or not heist.is_active() or not target.begins_with("civ:") or not _free(peer):
		return {}
	var civ := _civ(target.substr(4))
	if civ == null or _civ_dragger(civ) != 0:
		return {}
	var cloner = heist.carried_item(peer)
	if cloner != null and cloner.get("tool_id") == "keycard_cloner":
		if civ.staff and civ.cstate == Civilian.CState.IDLE and not cloner.card:
			return {"prompt": "Clone their keycard", "time": CLONE_TIME, "hint": "Stay out of their sight", "clone": true}
		return {}
	var held_by := _holder_of(civ)
	if held_by == peer:
		return {}
	match civ.cstate:
		Civilian.CState.TIED:
			return {"prompt": "Untie them", "time": UNTIE_TIME, "hold_action": "untie_civ:" + civ.name}
		Civilian.CState.HELD, Civilian.CState.PANIC, Civilian.CState.OUT:
			return {"prompt": "Tie them up", "time": TIE_TIME, "hold_action": "tie_civ:" + civ.name}
	if dragging(peer) != "":
		return {}
	return {"prompt": tr("Grab the %s") % tr(civ.role_name), "time": GRAB_TIME, "hold_action": "grab_civ:" + civ.name}


## What the player holding E on a civilian should see: {prompt, progress} or {} when over.
func hold_status(peer: int) -> Dictionary:
	var a = actions.get(peer)
	if a == null:
		return {}
	match a[0]:
		"grab_civ":
			if a[2] >= 1.0:
				if knot_pulled_on(a[1]):
					return {"prompt": "Keep holding them — the knot is being pulled tight", "progress": 0.0}
				return {"prompt": "Holding them — keep holding E (someone can tie them up)", "progress": 0.0}
			return {"prompt": "Grabbing…", "progress": a[2]}
		"tie_civ", "tie_guard":
			if a.size() > 3 and a[3]:
				return {"prompt": "Tie the knot: flick over, under, through as shown",
					"progress": a[2], "knot": knot_target(a[1]), "rope": true}  # the knot's moves (#635), not a needle
			return {"prompt": "Tying them up…", "progress": a[2]}
		"untie_civ", "untie_guard":
			return {"prompt": "Untying…", "progress": a[2]}
	return {}


## Is someone's tie on `who` paused at its knot right now (synced)? The one
## holding them sees it, so they don't let go mid-knot (#279).
func knot_pulled_on(who: String) -> bool:
	for actor in actions:
		var a: Array = actions[actor]
		if a.size() > 3 and a[3] and a[1] == who:
			return true
	return false


## The gauge key for tying `who` (SkillChecks.zone_centre): the knot's sweet spot.
static func knot_target(who: String) -> String:
	return "knot:" + who


## Actor -> host (#279): pressed at the knot of the tie they're doing; `hit`
## = the needle was in the gold on their screen. A slip costs time and a yelp.
@rpc("any_peer", "call_local", "reliable")
func request_knot(hit: bool) -> void:
	if multiplayer.is_server():
		knot_pressed(_sender(), hit)


## Host: `actor` pressed at the knot.
func knot_pressed(actor: int, hit: bool) -> void:
	var a = _active.get(actor)
	if a == null or not a.kind in ["tie_civ", "tie_guard"]:
		return
	var r := SkillChecks.knot_press(a.t, a.knot, hit)
	a.t = r.t
	a.knot = r.knot
	if r.slipped:
		_yelp(actor, a)
	_publish_actions()


## Host: the knot slipped. The hostage yelps (noise guards hear, while casing).
func _yelp(actor: int, a: Dictionary) -> void:
	var who: Node3D = _guard(a.civ) if a.get("guard", false) else _civ(a.civ)
	if who == null:
		return
	print("[heist] the knot slipped: %s yelped" % a.civ)
	heist.make_noise(who.global_position, SkillChecks.YELP_RADIUS)
	heist.heist_event.emit("hostage_yelped", {"by": actor, "who": str(a.civ)})


## Hostages have no one-shot E interactions (see hold_action).
@rpc("any_peer", "call_local", "reliable")
func request_interact(target: String) -> void:
	if not multiplayer.is_server():
		return
	var peer := _sender()
	var info := get_interaction(target, peer)
	var civ := _civ(target.substr(4)) if target.begins_with("civ:") else null
	var p: Node3D = heist.get_player(peer)
	if not info.get("clone", false) or civ == null or p == null:
		return
	if _flat(p.global_position, civ.global_position) > CLONE_RANGE:
		return
	if not heist.hold_ok(peer, target, float(info.get("time", 0.0))):
		return  # the hold wasn't really held (K15)
	heist.carried_item(peer).card = true
	print("[heist] keycard cloned from %s" % civ.name)
	heist.heist_event.emit("keycard_cloned", {"by": peer, "civilian": str(civ.name)})


@rpc("any_peer", "call_local", "reliable")
func request_action_start(kind: String, _target_id: int) -> void:
	if multiplayer.is_server() and heist.move_ok(_sender()):  # #255
		_start(_sender(), kind)


@rpc("any_peer", "call_local", "reliable")
func request_action_end() -> void:
	if multiplayer.is_server():
		_end(_sender())


# --- Dragging (T / G, via heist.gd) ----------------------------------------------------------

## What T on `target` offers `peer`: {prompt, time} or {}.
func get_drag(target: String, peer: int) -> Dictionary:
	if heist == null or not heist.is_active() or not _free(peer):
		return {}
	if heist.hands_full(peer) or drags.values().has(target):  # incl. the gold cart's other side (#339)
		return {}
	if target.begins_with("civ:"):
		var civ := _civ(target.substr(4))
		if civ == null or not (civ.cstate == Civilian.CState.TIED or civ.cstate == Civilian.CState.OUT):
			return {}
	elif target.begins_with("guard:"):
		var g := _guard(target.substr(6))
		if g == null or not g.is_out():
			return {}
	elif target.begins_with("player:"):
		var id := target.substr(7).to_int()
		var r := _restraints()
		if id == peer or r == null or not r.is_tied(id):
			return {}
	else:
		return {}
	return {"prompt": "Drag them", "time": 0.5}


## Host: start dragging (already range-checked by heist.gd).
func start_drag(peer: int, target: String) -> void:
	if not get_drag(target, peer).is_empty():
		drags[peer] = target
		drags = drags.duplicate()  # reassign so the synchronizer sees the change


## Host: put them down (G).
func stop_drag(peer: int) -> void:
	if drags.has(peer):
		drags.erase(peer)
		drags = drags.duplicate()


# --- Host logic ---------------------------------------------------------------------------

## `auto_knot`: the knot pulls itself tight (dev runs and bots act through
## the host and have no screen to press on).
func _start(actor: int, kind: String, auto_knot := false) -> void:
	_end(actor)  # one hold at a time: a new start ends the previous one
	var r := _restraints()
	if r != null and r.actions.has(actor):
		return  # busy grabbing or tying a player
	var parts := kind.split(":", true, 1)
	if parts.size() != 2:
		return
	if parts[0] in ["tie_guard", "untie_guard"]:
		var g := _guard(parts[1])
		if g != null and get_interaction("guard:" + g.name, actor).get("hold_action", "") == kind:
			_active[actor] = _knotted({"kind": parts[0], "civ": g.name, "guard": true, "t": 0.0, "done": false}, actor, auto_knot)
		return
	var civ := _civ(parts[1])
	if civ == null:
		return
	var offer := get_interaction("civ:" + civ.name, actor)
	if offer.get("hold_action", "") != kind:
		return
	_active[actor] = _knotted({"kind": parts[0], "civ": civ.name, "t": 0.0, "done": false}, actor, auto_knot)


## A new action's knot state (#279): ties get one, from the layout seed.
func _knotted(a: Dictionary, actor: int, auto_knot: bool) -> Dictionary:
	var skip: bool = auto_knot or Network.is_bot(actor) or not a.kind in ["tie_civ", "tie_guard"]
	a.knot = "done" if skip else ""
	a.knot_t = 0.0
	a.knot_at = SkillChecks.knot_point(str(a.civ), int(heist.get("layout_seed")) if heist else 0)
	return a


## Host: one tick of a tie's progress, with its knot. False while it isn't finished.
func _tie_tick(actor: int, a: Dictionary, delta: float) -> bool:
	var r := SkillChecks.tie_tick(a.t, a.knot, a.knot_t, delta, TIE_TIME, a.knot_at)
	a.t = r.t
	a.knot = r.knot
	a.knot_t = r.knot_t
	if r.slipped:
		_yelp(actor, a)
	return a.t >= TIE_TIME


func _end(actor: int) -> void:
	var a = _active.get(actor)
	if a == null:
		return
	_active.erase(actor)
	if a.kind == "grab_civ" and a.done:
		var civ := _civ(a.civ)
		if civ != null and civ.cstate == Civilian.CState.HELD:
			civ.set_held(0)
	_publish_actions()


func _physics_process(delta: float) -> void:
	if multiplayer.is_server():
		_host_step(delta)


func _host_step(delta: float) -> void:
	if heist == null or not heist.is_active():
		if not _active.is_empty() or not drags.is_empty():
			_active.clear()
			drags = {}
			_publish_actions()
		return
	for actor in _active.keys():
		if not _step_action(actor, _active[actor], delta):
			_end(actor)
	_step_drags(delta)
	_step_area()
	_publish_actions()


## One tick of a hold. False when it's over (refused, out of range, finished).
func _step_action(actor: int, a: Dictionary, delta: float) -> bool:
	if a.get("guard", false):
		return _step_guard_action(actor, a, delta)
	var civ := _civ(a.civ)
	var p: Node3D = heist.get_player(actor)
	if civ == null or p == null or not _free(actor):
		return false
	var dist := _flat(p.global_position, civ.global_position)
	match a.kind:
		"grab_civ":
			if a.done:
				if dist > BREAK_RANGE or civ.cstate != Civilian.CState.HELD:
					return false
				civ.follow(p.global_position, delta)
				return true
			if dist > GRAB_RANGE or civ.is_restrained():
				return false  # someone else got them first (or they're tied)
			a.t += delta
			if a.t >= GRAB_TIME:
				a.done = true
				civ.set_held(actor)
				heist.heist_event.emit("civilian_grabbed", {"by": actor, "civilian": str(civ.name)})
			return true
		"tie_civ":
			var can_tie: bool = (civ.cstate == Civilian.CState.HELD and _holder_of(civ) != actor) \
				or civ.cstate == Civilian.CState.PANIC or civ.cstate == Civilian.CState.OUT
			if dist > ACTION_RANGE or not can_tie:
				return false
			if _tie_tick(actor, a, delta):
				var holder := _holder_of(civ)
				if holder != 0:
					_active.erase(holder)  # their grab is over: the hostage is tied
				civ.set_tied(true)
				heist.heist_event.emit("hostage_tied", {"by": actor, "civilian": str(civ.name)})
				return false
			return true
		"untie_civ":
			if dist > ACTION_RANGE or civ.cstate != Civilian.CState.TIED:
				return false
			a.t += delta
			if a.t >= UNTIE_TIME:
				_untie(civ, actor)
				return false
			return true
	return false


func _untie(civ: Civilian, by: int) -> void:
	var n := str(civ.name)
	var added: float = _counted.get(n, 0.0)
	if added > 0.0 and not n in _penalized and _in_area(civ.global_position):
		_penalized.append(n)  # take back exactly what they bought, once
		heist.time_left = maxf(0.0, heist.time_left - added)
		heist.heist_event.emit("hostage_bonus", {"seconds": -added})
	for dragger in drags.keys():
		if drags[dragger] == "civ:" + n:
			stop_drag(dragger)
	civ.set_tied(false)
	heist.heist_event.emit("hostage_untied", {"by": by, "civilian": n})


func _step_drags(delta: float) -> void:
	for dragger in drags.keys():
		var p: Node3D = heist.get_player(dragger)
		var target: String = drags[dragger]
		if p == null or not _free(dragger):
			stop_drag(dragger)
			continue
		if target.begins_with("civ:"):
			var civ := _civ(target.substr(4))
			if civ == null or not (civ.cstate == Civilian.CState.TIED or civ.cstate == Civilian.CState.OUT) \
					or _flat(p.global_position, civ.global_position) > BREAK_RANGE + 2.0:
				stop_drag(dragger)
				continue
			civ.follow(p.global_position, delta)
		elif target.begins_with("guard:"):
			var g := _guard(target.substr(6))
			if g == null or not g.is_out() or _flat(p.global_position, g.global_position) > BREAK_RANGE + 2.0:
				stop_drag(dragger)
				continue
			g.follow(p.global_position, delta)
		else:
			var id := target.substr(7).to_int()
			var r := _restraints()
			var them: Node3D = heist.get_player(id)
			if them == null or r == null or not r.is_tied(id) \
					or _flat(p.global_position, them.global_position) > BREAK_RANGE + 2.0:
				stop_drag(dragger)  # gone, untied, or stuck far behind


## While the police are coming: tied civilians in the hostage area buy time.
func _step_area() -> void:
	if not heist.is_alarm() or heist.is_assault():
		return  # no time bought back once the police storm in (#226)
	for civ in heist.get_civilians():
		if not is_instance_valid(civ) or civ.cstate != Civilian.CState.TIED:
			continue
		var n := str(civ.name)
		if _counted.has(n) or not _in_area(civ.global_position):
			continue
		var add := minf(BONUS, MAX_BONUS - hostage_bonus)
		_counted[n] = add
		if add > 0.0:
			hostage_bonus += add
			heist.time_left += add
			print("[heist] police negotiating: +%d s" % add)
			heist.heist_event.emit("hostage_bonus", {"seconds": add, "civilian": n})


func _publish_actions() -> void:
	var out := {}
	for actor in _active:
		var a: Dictionary = _active[actor]
		var total := GRAB_TIME if a.kind == "grab_civ" else (TIE_TIME if a.kind in ["tie_civ", "tie_guard"] else UNTIE_TIME)
		out[actor] = [a.kind, a.civ, 1.0 if a.done else clampf(a.t / total, 0.0, 1.0), a.get("knot", "") == "waiting"]
	if out != actions:
		actions = out


# --- Helpers ---------------------------------------------------------------------------------

func _civ(n: String) -> Civilian:
	for c in heist.get_civilians():
		if is_instance_valid(c) and c.name == n:
			return c
	return null


func _guard(n: String) -> Node3D:
	if heist == null or heist.get("level") == null:
		return null
	for g in heist.level.guards:
		if is_instance_valid(g) and g.name == n:
			return g
	return null


## Tie or untie an out-cold / tied guard (one person, like a cowering civilian).
func _step_guard_action(actor: int, a: Dictionary, delta: float) -> bool:
	var g := _guard(a.civ)
	var p: Node3D = heist.get_player(actor)
	if g == null or p == null or not _free(actor) or _flat(p.global_position, g.global_position) > ACTION_RANGE:
		return false
	var ok: bool = (g.is_down() and not g.tied) if a.kind == "tie_guard" else g.tied
	if not ok:
		return false
	if a.kind == "tie_guard":
		if not _tie_tick(actor, a, delta):
			return true
	else:
		a.t += delta
		if a.t < UNTIE_TIME:
			return true
	g.set_tied(a.kind == "tie_guard")
	heist.heist_event.emit("guard_tied" if a.kind == "tie_guard" else "guard_untied", {"by": actor, "guard": str(g.name)})
	return false


## Who is holding (a finished grab) this civilian, or 0.
func _holder_of(civ: Civilian) -> int:
	for actor in _active:
		var a: Dictionary = _active[actor]
		if a.kind == "grab_civ" and a.done and a.civ == civ.name:
			return actor
	# Held by someone outside this node's grabs (tests, or set_held directly).
	return -1 if civ.cstate == Civilian.CState.HELD else 0


func _civ_dragger(civ: Civilian) -> int:
	for dragger in drags:
		if drags[dragger] == "civ:" + civ.name:
			return dragger
	return 0


## Can `peer` act: not caught, held or tied.
func _free(peer: int) -> bool:
	return heist.can_act(peer)


func _in_area(pos: Vector3) -> bool:
	var area: AABB = heist.level.hostage_area()
	return Storey.in_area(area, pos)  # on that floor (storeys)


func _restraints() -> Node:
	return get_tree().get_first_node_in_group("restraints") if is_inside_tree() else null


func _sender() -> int:
	if Network.bot_sender != 0:
		return Network.bot_sender  # a tutorial bot acting (#152)
	var id := multiplayer.get_remote_sender_id()
	return id if id != 0 else multiplayer.get_unique_id()


## Flat distance, or INF across floors (storeys).
static func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x, a.z).distance_to(Vector2(b.x, b.z)) if Storey.same(a, b) else INF
