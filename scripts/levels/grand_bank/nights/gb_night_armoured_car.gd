class_name GBNightArmouredCar
extends GBNight
## Grand Bank night: delivery day. The armoured car is parked in the yard behind
## the bay with BAGS bags of the day's takings in its open back (bonus: they
## count for the take, not the score line), and at minute 3 (ROLLER_AT) the
## bay's roller door goes up for ROLLER_OPEN s while the crew unloads: a way in
## with no noise. The cost: the lane guard (four-player crews) paces the car
## instead of his lane.

const BAGS := 3
const BAG_VALUE := 2000
const ROLLER_AT := 180.0
const ROLLER_OPEN := 60.0
## The car (unmirrored): in the yard east of the pallet store, clear of the bay's and the dock's paths.
const CAR_AT := Vector3(31.0, 1.1, -45.0)
const CAR_SIZE := Vector3(2.3, 2.2, 5.5)
const BEAT: Array[Vector3] = [Vector3(29.0, 0, -41.0), Vector3(29.0, 0, -49.0)]
const GUARD := "GuardLane"
## Under the roller door: it waits for whoever stands here.
const DOORWAY := AABB(Vector3(20.5, -0.5, -38.6), Vector3(3.0, 2.5, 2.7))

var bags: Array = []


func id() -> String:
	return "armoured_car"


func brief() -> String:
	return tr("TONIGHT: delivery day — the armoured car's in the yard, and the bay door opens at minute 3")


func duration() -> float:
	return ROLLER_OPEN


func setup() -> void:
	var green := Color(0.2, 0.3, 0.26)
	var car := solid("ArmouredCar", CAR_AT, CAR_SIZE, green)
	mesh(car, _box(Vector3(2.32, 0.5, 1.2)), Vector3(0, 0.55, -2.2), Color(0.55, 0.75, 0.85))
	for wz in [-1.8, 1.8]:
		mesh(car, _box(Vector3(2.4, 0.7, 0.8)), Vector3(0, -0.8, wz), Color(0.07, 0.07, 0.07))
	label(car, tr("ARMOURED CAR"), Vector3(0, 1.5, 0), Color(1, 0.9, 0.5))
	bags.clear()
	for i in BAGS:
		var bag = level._add_loot("CarCash%d" % i, Vector3(30.2 + i * 0.8, 0.25, CAR_AT.z + CAR_SIZE.z / 2.0 + 0.6), BAG_VALUE, "vault")
		bag.set_meta("bonus", true)  # the take, not the score line
		bags.append(bag)
	var g := guard_named(GUARD)
	if g != null:
		repost(g, BEAT, true)


func start(_rng: RandomNumberGenerator) -> void:
	fire_at = ROLLER_AT
	print("[night] the armoured car unloads at %d s" % int(fire_at))


func tick(delta: float) -> void:
	tick_timeline(delta)
	# The door comes down at the end only once nobody's under it.
	var door = level.obstacles.get("roller_door")
	if nights.stage == BankNights.Stage.OVER and door != null and door.get_meta("night_open", false) and not player_in(mbox(DOORWAY)):
		door.set_meta("night_open", false)
		if door.how == "night":
			door.open = false
			door.how = ""


func begin() -> bool:
	var door = level.obstacles.get("roller_door")
	if door == null or door.open:
		return false
	door.open = true
	door.how = "night"
	door.set_meta("night_open", true)
	heist().heist_event.emit("night_roller_up", {})
	print("[night] the bay's roller door goes up for %d s" % int(ROLLER_OPEN))
	return true


func cleanup() -> void:
	fire_at = -1.0
	var door = level.obstacles.get("roller_door")
	if door != null:
		door.set_meta("night_open", false)


func banner() -> String:
	if not is_on():
		return ""
	return tr("DELIVERY — the bay door is up (%d s)") % ceili(nights.left)


static func _box(size: Vector3) -> BoxMesh:
	var b := BoxMesh.new()
	b.size = size
	return b
