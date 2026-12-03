class_name NightFireDrill
extends BankNight
## Bank night: the fire drill. FIRE_MIN..FIRE_MAX s into the heist (seeded)
## the fire bell rings, and for DURATION everyone files out to the street
## (ASSEMBLY, west of the van), then walks back to what they were doing.
## Only while the crew is still sneaking: an alarm cancels or ends it.
##
## While it's on:
## - an unmasked crew member who isn't doing anything a customer wouldn't
##   (heist.is_acting: carrying, grabbing...) passes for one of the crowd
##   ANYWHERE, staff-only rooms included: guards and cameras don't notice
##   them (BankNights.blends_in, through heist.spot_factor);
## - a masked one stands out: while anyone of the crowd can see them (the
##   civilian's own view cone), guards and cameras notice them MASK_FACTOR
##   times as fast;
## - SWEEP_DELAY in, every guard on his feet goes and searches the far end of
##   his own route once (the "?" search tell), then carries on.
## Play again sends everyone home (cleanup()).

const FIRE_MIN := 50.0
const FIRE_MAX := 80.0
const DURATION := 40.0
const MASK_FACTOR := 1.75
const SWEEP_DELAY := 4.0
## Where the crowd gathers (unmirrored): on the pavement west of the van.
const ASSEMBLY: Array[Vector3] = [
	Vector3(-6.0, 0, 3.4), Vector3(-7.6, 0, 4.4), Vector3(-9.0, 0, 3.2), Vector3(-10.6, 0, 4.6),
	Vector3(-12.0, 0, 3.4), Vector3(-13.4, 0, 4.4),
]

## Host: each civilian's own route, to give back afterwards.
var _routes := {}
var _swept := false
## Player instance id -> [physics frame, watched?] (crowd_watching's cache).
var _watched := {}


func id() -> String:
	return "fire_drill"


func brief() -> String:
	return tr("TONIGHT: a fire drill — bare faces walk anywhere with the crowd, masks stand out")


func duration() -> float:
	return DURATION


func start(rng: RandomNumberGenerator) -> void:
	fire_at = rng.randf_range(FIRE_MIN, FIRE_MAX)
	print("[night] fire drill due %d s in" % int(fire_at))


func tick(delta: float) -> void:
	if is_on() and heist().is_alarm():
		stop()  # a real alarm: nobody's drilling any more
		return
	tick_timeline(delta)
	if is_on() and not _swept and duration() - nights.left >= SWEEP_DELAY:
		_swept = true
		_sweep()


func begin() -> bool:
	if heist().state != heist().State.CASING:
		return false  # the alarm beat it to it
	_routes.clear()
	_swept = false
	var i := 0
	for c in level.civilians:
		if not is_instance_valid(c):
			continue
		_routes[c] = c.wander.duplicate()
		var spot: Array[Vector3] = [m(ASSEMBLY[i % ASSEMBLY.size()])]
		c.send_to(spot)
		i += 1
	print("[night] fire drill: the bell rings, %d people file out for %d s" % [i, int(duration())])
	heist().heist_event.emit("night_fire_bell", {})
	return true


func end() -> void:
	print("[night] fire drill over: %d of %d made it outside; everyone heads back in" % [outside(), _routes.size()])
	_send_home()
	heist().heist_event.emit("night_fire_over", {})


func cleanup() -> void:
	_send_home()
	_swept = false
	fire_at = -1.0


func _send_home() -> void:
	for c in _routes:
		if is_instance_valid(c):
			var route: Array[Vector3] = []
			route.assign(_routes[c])
			c.send_to(route)
	_routes.clear()


## Host: how many of the crowd are out on the street (z > 0) right now.
func outside() -> int:
	var n := 0
	for c in _routes:
		if is_instance_valid(c) and c.global_position.z > 0.5:
			n += 1
	return n


## Host: every guard on his feet searches the far end of his own route, once.
func _sweep() -> void:
	var n := 0
	for g in level.guards:
		if not is_instance_valid(g) or g.is_out() or g.on_rail or g.waypoints.is_empty():
			continue
		var far: Vector3 = g.waypoints[0]
		for w: Vector3 in g.waypoints:
			if w.distance_to(g.global_position) > far.distance_to(g.global_position):
				far = w
		g.search(far)
		n += 1
	print("[night] fire drill: %d guards sweep the building" % n)


func banner() -> String:
	if not is_on():
		return ""
	return tr("FIRE DRILL — everyone's filing out: bare faces blend in anywhere, masks stand out (%d s)") % ceili(nights.left)


## Can anyone of the crowd see player `p` right now (their own view: cone,
## range, walls)? That's what makes a mask stand out. Worked out once per
## player per physics frame: every guard and camera asks.
func crowd_watching(p: Node3D) -> bool:
	var frame := Engine.get_physics_frames()
	var cached: Array = _watched.get(p.get_instance_id(), [])
	if cached.size() == 2 and cached[0] == frame:
		return cached[1]
	var seen := false
	var at := p.global_position + Vector3(0, 1.2, 0)
	for c in level.civilians:
		if is_instance_valid(c) and not c.is_out() and c.can_see_point(at):
			seen = true
			break
	_watched[p.get_instance_id()] = [frame, seen]
	return seen
