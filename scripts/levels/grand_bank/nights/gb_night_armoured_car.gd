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
var _cargo_doors: Array[Node3D] = []
var _latches: Array[Node3D] = []
var _ramp: Node3D
var _unload_pose := 0.0


func id() -> String:
	return "armoured_car"


func brief() -> String:
	return tr("TONIGHT: delivery day — the armoured car's in the yard, and the bay door opens at minute 3")


func duration() -> float:
	return ROLLER_OPEN


func setup() -> void:
	_cargo_doors.clear()
	_latches.clear()
	_unload_pose = 0.0
	var car := solid("ArmouredCar", CAR_AT, CAR_SIZE, GREEN)
	_model(car)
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
	if not is_instance_valid(level):
		return  # Play again during the ride: no target built yet (#569)
	var door = level.obstacles.get("roller_door")
	if door != null:
		door.set_meta("night_open", false)


func banner() -> String:
	if not is_on():
		return ""
	return tr("DELIVERY — the bay door is up (%d s)") % ceili(nights.left)


const GREEN := Color(0.2, 0.3, 0.26)
const PLATE := Color(0.15, 0.22, 0.19)
const GLASS := Color(0.16, 0.24, 0.32)
const STEEL := Color(0.62, 0.64, 0.66)
const TYRE := Color(0.06, 0.06, 0.06)
const CREST_TEXT := "P&U"
const SIDE_TEXT := "PROSPEROUS & UNASSAILABLE\nARMOURED TRANSIT"


## The car's look over its collision box (placeholder primitives; ASSET_MANIFEST
## `prop_armoured_car`), in the body's own space: the cab at -z (the lane end),
## the cargo compartment behind it, facing the bags (+z).
func _model(car: StaticBody3D) -> void:
	for c in car.get_children():
		if c is MeshInstance3D:
			(c as MeshInstance3D).mesh = null  # the plain box: the model stands in its place
	mesh(car, _box(Vector3(2.2, 0.3, 5.3)), Vector3(0, -0.72, 0), TYRE)  # chassis
	mesh(car, _box(Vector3(2.25, 0.15, 3.7)), Vector3(0, -0.55, 0.9), PLATE)
	mesh(car, _box(Vector3(2.25, 1.65, 0.12)), Vector3(0, 0.26, -0.89), PLATE)
	for side: float in [-1.0, 1.0]:
		mesh(car, _box(Vector3(0.125, 1.72, 3.7)), Vector3(side * 1.087, 0.24, 0.9), GREEN)
		# The rear tyres sit under raised covers inside the cargo box.
		mesh(car, _box(Vector3(0.38, 0.39, 1.03)), Vector3(side * 0.918, -0.30, 1.75), PLATE)
		mesh(car, _box(Vector3(0.38, 0.032, 1.03)), Vector3(side * 0.918, -0.09, 1.75), STEEL)
	mesh(car, _box(Vector3(2.24, 0.08, 3.74)), Vector3(0, 1.12, 0.9), PLATE)  # its roof plate
	mesh(car, _box(Vector3(2.2, 1.3, 1.72)), Vector3(0, 0.03, -1.86), GREEN)  # the cab
	mesh(car, _box(Vector3(2.0, 0.52, 0.04)), Vector3(0, 0.36, -2.73), GLASS)  # windscreen
	for side: float in [-1.0, 1.0]:
		mesh(car, _box(Vector3(0.04, 0.44, 0.9)), Vector3(side * 1.11, 0.36, -1.95), GLASS)  # cab windows
		mesh(car, _box(Vector3(0.05, 0.16, 0.5)), Vector3(side * 1.12, -0.05, -1.95), STEEL)  # door handle strip
		# Plating lines down the box and a seam along it.
		for k in 6:
			mesh(car, _box(Vector3(0.025, 1.6, 0.04)), Vector3(side * 1.16, 0.24, -0.85 + k * 0.7), PLATE)
		mesh(car, _box(Vector3(0.025, 0.05, 3.7)), Vector3(side * 1.16, 0.85, 0.9), PLATE)
		mesh(car, _box(Vector3(0.025, 0.05, 3.7)), Vector3(side * 1.16, -0.4, 0.9), PLATE)
		# The bank's crest: a jade roundel with a brass rim and the monogram.
		var rim := mesh(car, _disc(0.5, 0.03), Vector3(side * 1.165, 0.3, 0.9), Color(0.83, 0.64, 0.33))
		rim.rotation.z = PI / 2.0
		var jade := mesh(car, _disc(0.43, 0.04), Vector3(side * 1.17, 0.3, 0.9), GBLandmarks.JADE)
		jade.rotation.z = PI / 2.0
		var crest := Label3D.new()
		crest.text = tr(CREST_TEXT)
		crest.font_size = 72
		crest.pixel_size = 0.006
		crest.modulate = Color(0.95, 0.78, 0.4)
		crest.outline_size = 0
		crest.double_sided = false
		crest.position = Vector3(side * 1.2, 0.3, 0.9)
		crest.rotation.y = side * PI / 2.0  # facing out of its side
		car.add_child(crest)
		var words := Label3D.new()
		words.text = tr(SIDE_TEXT)
		words.font_size = 40
		words.pixel_size = 0.004
		words.modulate = Color(0.95, 0.85, 0.6)
		words.outline_size = 0
		words.double_sided = false
		words.position = Vector3(side * 1.2, -0.12, 0.9)
		words.rotation.y = side * PI / 2.0
		car.add_child(words)
		# Wheels, front and back, with steel hubs.
		for wz: float in [-1.9, 1.75]:
			var tyre := mesh(car, _disc(0.46, 0.34), Vector3(side * 1.02, -0.62, wz), TYRE)
			tyre.rotation.z = PI / 2.0
			var hub := mesh(car, _disc(0.22, 0.36), Vector3(side * 1.03, -0.62, wz), STEEL)
			hub.rotation.z = PI / 2.0
		var hinge := Node3D.new()
		hinge.position = Vector3(side * 1.145, 0.24, 2.79)
		car.add_child(hinge)
		_cargo_doors.append(hinge)
		mesh(hinge, _box(Vector3(1.12, 1.63, 0.086)), Vector3(-side * 0.56, 0, 0), GREEN)
		for y: float in [-0.55, 0.55]:
			mesh(hinge, _box(Vector3(0.21, 0.085, 0.10)), Vector3(-side * 0.16, y, 0.045), STEEL)
		var latch := Node3D.new()
		latch.position = Vector3(-side * 0.88, -0.06, 0.08)
		hinge.add_child(latch)
		mesh(latch, _box(Vector3(0.075, 0.34, 0.055)), Vector3(0, 0.15, 0), STEEL)
		_latches.append(latch)
	_ramp = Node3D.new()
	_ramp.position = Vector3(0, -0.50, 2.80)
	car.add_child(_ramp)
	mesh(_ramp, _box(Vector3(1.88, 0.064, 0.65)), Vector3(0, 0, 0.325), PLATE)
	for step in 4:
		mesh(_ramp, _box(Vector3(1.74, 0.018, 0.023)), Vector3(0, 0.04, 0.10 + step * 0.13), STEEL)
	_apply_cargo_pose()
	# The front: grille, headlamps, bumpers; the open back's dark inside.
	mesh(car, _box(Vector3(1.5, 0.42, 0.05)), Vector3(0, -0.32, -2.74), TYRE)
	for k in 7:
		mesh(car, _box(Vector3(0.04, 0.38, 0.06)), Vector3(-0.6 + k * 0.2, -0.32, -2.75), STEEL)
	for hx: float in [-0.85, 0.85]:
		mesh(car, _box(Vector3(0.26, 0.18, 0.05)), Vector3(hx, -0.3, -2.75), Color(1.0, 0.95, 0.8), 1.5)
	mesh(car, _box(Vector3(2.4, 0.16, 0.22)), Vector3(0, -0.66, -2.82), STEEL)
	mesh(car, _box(Vector3(2.4, 0.16, 0.22)), Vector3(0, -0.66, 2.82), STEEL)
	mesh(car, _box(Vector3(0.6, 0.12, 0.12)), Vector3(0, 1.2, -1.2), Color(1.0, 0.6, 0.1), 0.8)  # the roof beacon


func show(delta: float) -> void:
	_unload_pose = move_toward(_unload_pose, 1.0 if is_on() else 0.0, delta / 2.4)
	_apply_cargo_pose()


func _apply_cargo_pose() -> void:
	for i in _cargo_doors.size():
		if not is_instance_valid(_cargo_doors[i]):
			continue
		var side := -1.0 if i == 0 else 1.0
		_latches[i].rotation.z = side * smoothstep(0.0, 0.23, _unload_pose) * 1.15
		_cargo_doors[i].rotation.y = side * smoothstep(0.20, 0.74, _unload_pose) * 1.54
	if is_instance_valid(_ramp):
		_ramp.rotation.x = lerpf(-PI / 2.0, 0.60, smoothstep(0.69, 1.0, _unload_pose))


static func _disc(r: float, h: float) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = r
	c.bottom_radius = r
	c.height = h
	c.radial_segments = 20
	return c


static func _box(size: Vector3) -> BoxMesh:
	var b := BoxMesh.new()
	b.size = size
	return b
