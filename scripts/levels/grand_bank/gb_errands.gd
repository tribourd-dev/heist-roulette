class_name GBErrands
extends Node
## Errands on the Grand Bank (vault routes, #463; spec section 2): a lever
## sends guards or staff somewhere for a while (lunch, a crash, the anthem).
## send() walks each named person on duty to a point, stands him there for
## `seconds`, then puts him back on his own route. Perception stays on: a guard
## who spots the crew drops the errand at once. Knocked out, tied, alerted or
## chasing: no errand. The alarm ends every errand.
##
## send_nearest_along() waits for passers-by instead: the next `count` guards
## who come within `radius` of a point go there (the donut box).
##
## Host-only (guards' and staff's routes are the host's); stepped STEP_HZ times
## a second. Points are level space, already mirrored (lvl._m).

const STEP_HZ := 5.0
## How close counts as "there" (m, flat).
const ARRIVE := 1.5

var lvl: GrandBankLevel
var heist: Node
## Host: person -> {to, left, route, arrived, why}.
var _jobs := {}
## Host: [{at, radius, count, seconds, why, served: Array}].
var _watches: Array[Dictionary] = []
var _acc := 0.0


static func build(level: GrandBankLevel) -> GBErrands:
	var e := GBErrands.new()
	e.name = "Errands"
	e.lvl = level
	e.heist = level.heist
	level.add_child(e, true)
	return e


## Host: send the people named `names` (guards or staff) to `to` for `seconds`
## once there. A later errand replaces an earlier one (his own route is kept).
func send(names: Array[String], to: Vector3, seconds: float, why: String) -> void:
	for n in names:
		var who := _find(n)
		if who != null:
			send_one(who, to, seconds, why)


## Host: `who` on an errand (see send).
func send_one(who: Node3D, to: Vector3, seconds: float, why: String) -> bool:
	if not _can_go(who):
		return false
	var route: Array[Vector3] = _jobs[who].route if _jobs.has(who) else _route_of(who)
	_jobs[who] = {"to": to, "left": seconds, "route": route, "arrived": false, "why": why}
	var pts: Array[Vector3] = [to]
	_set_route_of(who, pts)
	print("[errand] %s goes to %s for %d s (%s)" % [who.name, to, int(seconds), why])
	return true


## Host: the next `count` guards on duty who come within `radius` of `at` stop
## there for `seconds` each.
func send_nearest_along(radius: float, at: Vector3, count: int, seconds: float, why: String) -> void:
	var served: Array = []
	_watches.append({"at": at, "radius": radius, "count": count, "seconds": seconds, "why": why, "served": served})


func on_errand(who: Node3D) -> bool:
	return _jobs.has(who)


## Host: why `who` is away ("" if he isn't).
func errand_of(who: Node3D) -> String:
	return _jobs[who].why if _jobs.has(who) else ""


func _physics_process(delta: float) -> void:
	if heist == null or not multiplayer.is_server() or not heist.is_active():
		return
	_acc += delta
	if _acc < 1.0 / STEP_HZ:
		return
	step(_acc)
	_acc = 0.0


## Host: one round (tests call it).
func step(dt: float) -> void:
	if heist != null and heist.is_alarm():
		for who in _jobs.keys():
			end(who)
		_watches.clear()
		return
	for who in _jobs.keys():
		if not is_instance_valid(who):
			_jobs.erase(who)
			continue
		var job: Dictionary = _jobs[who]
		if who.is_out() or who.get("alerted") == true or _sees_crew(who):
			end(who)
			continue
		if not job.arrived:
			if Vector2(who.global_position.x - job.to.x, who.global_position.z - job.to.z).length() <= ARRIVE \
					and Storey.same(who.global_position, job.to):
				job.arrived = true
			continue
		job.left -= dt
		if job.left <= 0.0:
			end(who)
	_step_watches()


## Host: `who`'s errand is over: back on his own route.
func end(who: Node3D) -> void:
	if not _jobs.has(who):
		return
	var job: Dictionary = _jobs[who]
	_jobs.erase(who)
	if is_instance_valid(who):
		_set_route_of(who, job.route)
		print("[errand] %s back on his round (%s)" % [who.name, job.why])
	if heist != null:
		heist.heist_event.emit("errand_ended", {"who": str(who.name) if is_instance_valid(who) else "", "why": job.why})


## Every peer, on Play again: everyone back on his own route, the cart hatch's laser on.
func reset() -> void:
	for who in _jobs.keys():
		if is_instance_valid(who):
			_set_route_of(who, _jobs[who].route)
	_jobs.clear()
	_watches.clear()
	_acc = 0.0
	var laser := lvl.get_node_or_null("CartHatchLaser") if lvl != null else null
	if laser != null and "off_left" in laser:
		laser.off_left = 0.0


func _step_watches() -> void:
	for w: Dictionary in _watches.duplicate():
		for g in lvl.guards:
			if w.count <= 0:
				break
			if g in w.served or _jobs.has(g) or not _can_go(g):
				continue
			if Storey.same(g.global_position, w.at) and Vector2(g.global_position.x - w.at.x, g.global_position.z - w.at.z).length() <= w.radius:
				if send_one(g, w.at, w.seconds, w.why):
					w.served.append(g)
					w.count -= 1
		if w.count <= 0:
			_watches.erase(w)


func _find(n: String) -> Node3D:
	for p in lvl.guards + lvl.civilians:
		if is_instance_valid(p) and str(p.name) == n:
			return p
	return null


## Free to walk off: on duty, up, calm.
func _can_go(who: Node3D) -> bool:
	if who == null or not is_instance_valid(who) or who.is_out():
		return false
	if who is Civilian:
		return (who as Civilian).cstate == Civilian.CState.IDLE
	return who.get("alerted") != true and who.get("surrendered") != true and who.get("searching") != true \
		and who.get("police") != true


## Does `who` (a guard) see one of the crew right now?
func _sees_crew(who: Node3D) -> bool:
	if not who.has_method("can_spot") or heist == null:
		return false
	for p: Node3D in heist.get_visible_players():
		if who.can_spot(p):
			return true
	return false


func _route_of(who: Node3D) -> Array[Vector3]:
	var out: Array[Vector3] = []
	var pts = who.get("waypoints") if not who is Civilian else (who as Civilian).wander
	if pts != null:
		out.assign(pts)
	return out


func _set_route_of(who: Node3D, pts: Array[Vector3]) -> void:
	if who is Civilian:
		var c := who as Civilian
		c.wander = pts.duplicate()
		c._wp = 0
	elif lvl.population != null:
		lvl.population._set_route(who, pts.duplicate())
