class_name GBRouteTracker
extends Node
## The chosen route as the crew's main objective (vault routes, #467; spec
## section 5): the host checks the chosen route's steps (RouteBoard) CHECK_HZ
## times a second and on every heist event. A step whose condition is met at
## any time is done, in or out of order; the current step is the first one
## neither done nor skipped. When the crew gets past a vault layer some other
## way (GBRoomRoles.passed), that layer's steps still undone are skipped. The
## HUD shows only the current step's short text (RouteLine); the manual prints
## the lot. Following every step (none skipped) and getting away pays "Stuck to
## the plan" (ROUTE_BONUS, Progression).
##
## Host-authoritative. Synced: `route_id`, `done`, `skipped`, `current`.
## Clients rebuild the route's steps from the layout (GBVaultRoutes is pure).
##
## Level-agnostic (#606): it asks the Level interface (vault_routes(),
## room_code_at(), held_answers(), layers_passed()), so any level with vault
## routes builds one (the Grand Bank, the High Street Branch).

const NetUtil := preload("res://scripts/net_util.gd")
const CHECK_HZ := 8.0  # 8 a second: with the sync and the line, a client sees a step within 0.5 s (A7, #579)
const ROUTE_BONUS := 1000

var lvl: Level
var heist: Node

# Synced
var route_id := ""
var done := PackedInt32Array()
var skipped := PackedInt32Array()
var current := 0

## Host: what this heist has seen: lever ids pulled, events [{kind, data}].
var _levers := {}
var _events: Array[Dictionary] = []
var _acc := 0.0


static func build(level: Level) -> GBRouteTracker:
	var t := GBRouteTracker.new()
	t.name = "RouteTracker"
	t.lvl = level
	t.heist = level.heist
	level.add_child(t, true)
	return t


func _ready() -> void:
	NetUtil.add_sync(self, [".:route_id", ".:done", ".:skipped", ".:current"])
	if heist != null and heist.has_signal("heist_event"):
		heist.heist_event.connect(_on_event)


## Every peer, on Play again.
func reset() -> void:
	route_id = ""
	done = PackedInt32Array()
	skipped = PackedInt32Array()
	current = 0
	_levers.clear()
	_events.clear()
	_acc = 0.0


## The route being followed ({} before one is chosen). Every peer.
func route() -> Dictionary:
	if route_id == "" or lvl == null:
		return {}
	for r: Dictionary in lvl.vault_routes():
		if r.id == route_id:
			return r
	return {}


## The current step ({} when there's none: no route, or all of it behind them).
func current_step() -> Dictionary:
	var r := route()
	return r.steps[current] if not r.is_empty() and current < r.steps.size() else {}


## Every step done by the book, none skipped.
func followed_all() -> bool:
	var r := route()
	return not r.is_empty() and skipped.is_empty() and done.size() == r.steps.size()


## The "Stuck to the plan" bonus for this heist ($): the route followed and the van gone.
func bonus() -> int:
	if is_inside_tree() and multiplayer.is_server():
		check()  # the van just left: its step too
	return ROUTE_BONUS if followed_all() and heist != null and heist.state == heist.State.ESCAPED else 0


## The bonus on the heist node's level (Roles' payout context), 0 elsewhere.
static func bonus_for(h: Node) -> int:
	var l = h.get("level") if h != null else null
	var t = l.get_node_or_null("RouteTracker") if l is Level else null
	return t.bonus() if t != null else 0


# --- Pure (tested) -------------------------------------------------------------------------

## Is `step`'s condition met by `facts` ({keys, notes, events: [{kind, data}],
## open_gates, crew_rooms, passed, secured, escaped, levers})?
static func step_done(step: Dictionary, facts: Dictionary) -> bool:
	var d: Dictionary = step.get("done", {})
	match str(d.get("kind", "")):
		"key":
			return d.id in facts.get("keys", [])
		"note":
			return d.id in facts.get("notes", [])
		"event":
			for e: Dictionary in facts.get("events", []):
				if e.kind == d.id and _matches(e.get("data", {}), d.get("data", {})):
					return true
			return false
		"gate":
			return d.id in facts.get("open_gates", [])
		"zone":
			return d.room in facts.get("crew_rooms", [])
		"layer":
			return int(d.layer) in facts.get("passed", [])
		"lever":
			return d.id in facts.get("levers", [])
		"loot":
			return int(facts.get("secured", 0)) >= int(d.count)
		"escaped":
			return facts.get("escaped", false)
	return false


static func _matches(have: Dictionary, want: Dictionary) -> bool:
	for k in want:
		if have.get(k) != want[k]:
			return false
	return true


## The first of `n` steps not in `finished`. Pure.
static func current_of(n: int, finished: PackedInt32Array) -> int:
	for i in n:
		if not i in finished:
			return i
	return n


## One round: which steps are done and which skipped, from `facts`. Done
## first (a layer's own step that got the crew past it is done, not skipped),
## then every undone step of a layer the crew is past is skipped. Pure.
static func evaluate(steps: Array, facts: Dictionary, was_done: PackedInt32Array, was_skipped: PackedInt32Array) -> Dictionary:
	var d := was_done.duplicate()
	var s := was_skipped.duplicate()
	for i in steps.size():
		if i in d or i in s:
			continue
		if step_done(steps[i], facts):
			d.append(i)
	var passed: Array = facts.get("passed", [])
	for i in steps.size():
		if i in d or i in s:
			continue
		var layer := int(steps[i].layer)
		if layer >= 1 and layer <= 6 and layer in passed:
			s.append(i)
	var finished := d.duplicate()
	finished.append_array(s)
	return {"done": d, "skipped": s, "current": current_of(steps.size(), finished)}


# --- Host ----------------------------------------------------------------------------------

func _on_event(kind: String, data: Dictionary) -> void:
	if not is_inside_tree() or not multiplayer.is_server() or kind == "route_step_done":
		return
	if kind == "lever_pulled":
		_levers[str(data.get("lever", ""))] = true
	if _event_wanted(kind):
		_events.append({"kind": kind, "data": data.duplicate()})
	check()


func _event_wanted(kind: String) -> bool:
	for s: Dictionary in route().get("steps", []):
		if s.done.kind == "event" and s.done.id == kind:
			return true
	return false


func _physics_process(delta: float) -> void:
	if heist == null or not multiplayer.is_server() or not (heist.is_active() or heist.state == heist.State.ESCAPED):
		return
	_acc += delta
	if _acc < 1.0 / CHECK_HZ:
		return
	_acc = 0.0
	check()


## Host: follow the route the crew chose, and mark what's done.
func check() -> void:
	if heist == null or lvl == null:
		return
	var board = heist.get_node_or_null("RouteBoard")
	var chosen: Dictionary = board.chosen_route() if board != null else {}
	var id: String = chosen.get("id", "")
	if id != route_id:
		route_id = id
		done = PackedInt32Array()
		skipped = PackedInt32Array()
		current = 0
	var r := route()
	if r.is_empty():
		return
	var out := evaluate(r.steps, facts(), done, skipped)
	if out.done == done and out.skipped == skipped:
		return
	for i: int in out.done:
		if not i in done:
			_announce(i, false)
	for i: int in out.skipped:
		if not i in skipped:
			_announce(i, true)
	done = out.done
	skipped = out.skipped
	current = out.current


func _announce(i: int, was_skipped: bool) -> void:
	var step: Dictionary = route().steps[i]
	print("[route] step %d %s %s" % [i + 1, step.id, "skipped" if was_skipped else "done"])
	heist.heist_event.emit("route_step_done", {"index": i, "by": 0, "skipped": was_skipped, "id": step.id})


## Host: the facts the steps are checked against, from the level and the heist.
func facts() -> Dictionary:
	var open_gates: Array[String] = []
	for id: String in lvl.obstacles:
		var o = lvl.obstacles[id]
		if is_instance_valid(o) and o.get("open") == true:
			open_gates.append(id)
	var rooms: Array[String] = []
	for p in heist.get_players():
		var code := lvl.room_code_at(lvl.to_local((p as Node3D).global_position))
		if not code in rooms:
			rooms.append(code)
	var held := lvl.held_answers()
	return {
		"keys": held.get("keys", []),
		"notes": held.get("notes", []),
		"events": _events,
		"open_gates": open_gates,
		"crew_rooms": rooms,
		"passed": lvl.layers_passed(),
		"secured": int(heist.get("_secured_count")),
		"escaped": heist.state == heist.State.ESCAPED,
		"levers": _levers.keys(),
	}
