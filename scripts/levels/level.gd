class_name Level
extends Node3D
## Base class for a heist target (levels + hostages spec,
## docs/superpowers/specs/2026-11-28-levels-hostages-design.md).
##
## heist.gd owns the rules and creates one Level as a child. A level builds its
## layout in code and hands heist.gd what it needs: guards, cameras, loot bags,
## obstacles (by interact_id), alarm lights and the NPCs. Every level shares the
## street south of the building: the ground, the van, its back door and the
## green zone. heist.gd adds the tool rack and the brief board there.
##
## A subclass overrides level_id(), display_name(), brief() and build_target(),
## and builds with the helpers below. It is built on every peer the same way,
## so node names (and the synchronizers code adds to them) match everywhere.

const GuardScript := preload("res://scripts/gameplay/guard.gd")
const CameraScript := preload("res://scripts/gameplay/security_camera.gd")
const LootScript := preload("res://scripts/gameplay/loot_bag.gd")
const CivilianScript := preload("res://scripts/gameplay/civilian.gd")

const WALL_H := 3.5
const WALL_T := 0.3

const C_GROUND := Color(0.22, 0.23, 0.25)
const C_FLOOR := Color(0.36, 0.33, 0.30)
const C_WALL := Color(0.62, 0.60, 0.56)
const C_PROP := Color(0.45, 0.30, 0.20)
const C_STEEL := Color(0.35, 0.38, 0.42)
const C_CEILING := Color(0.55, 0.54, 0.52)
## What the street and yards sound like underfoot.
const OUTDOOR_SURFACE := "concrete"

## The rules (heist.gd). Set before the level enters the tree.
var heist: Node

# Filled by build(); read by heist.gd.
var guards: Array = []
var cameras: Array = []
var civilians: Array = []
var bags: Array = []
var alarm_lights: Array[OmniLight3D] = []
## interact_id -> the node players aim at ("vault", "panel", "office_door", ...).
var obstacles := {}
## Props that can be knocked over (#229, Prop).
var props: Array = []
## The pay phone (#186): civilians call the police from it. Null if none.
var pay_phone: Node3D
var van_door: Area3D
## The NPC who opens this level's big lock when escorted to it (teller.gd), or null.
var keyholder: Node3D
## The tier this level was built for (Hard adds a guard), so clients can tell
## when the host changed it.
var built_difficulty := Difficulty.DEFAULT
## Layout variant (#81): the seed this level was built from. Odd seeds mirror
## the target left to right; choice() picks the rest. Seed 0 = the original
## layout (dev runs and tests).
var built_seed := 0
var mirrored := false

var _nav: NavigationRegion3D
var _van: StaticBody3D
var _hostage_area := AABB()
## Casing: areas the public doesn't go (floor boxes, already mirrored).
var restricted: Array[AABB] = []
## Footstep surfaces (FootstepAudio): [AABB, surface] for each indoor floor,
## already mirrored. Anywhere else (the street) is OUTDOOR_SURFACE.
var floors: Array = []
var _materials := {}


# --- Overridden by each level ------------------------------------------------------

func level_id() -> String:
	return ""


func display_name() -> String:
	return ""


## The job brief (#47): what the target involves, never naming a tool.
func brief() -> Array[String]:
	return []


## Where hostages buy police time (#55). Empty: this level has none.
func hostage_area() -> AABB:
	return _hostage_area


## Crew objectives that make sense here (Objectives.POOL ids). Default: all.
func objective_ids() -> Array[String]:
	var ids: Array[String] = []
	for id: String in Objectives.POOL:
		ids.append(id)
	return ids


## Which of `count` options this layout uses for `name`. Seed 0 is always
## option 0; any other seed picks deterministically, so every peer agrees.
func choice(name: String, count: int) -> int:
	if built_seed == 0 or count <= 1:
		return 0
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("%d:%s" % [built_seed, name])
	return rng.randi_range(0, count - 1)


## A point in this layout: x flips when mirrored. Every helper below uses it;
## level scripts placing nodes by hand must too.
func _m(v: Vector3) -> Vector3:
	return Vector3(-v.x, v.y, v.z) if mirrored else v


## The patrol Hard adds (#85), or [] for none.
func extra_guard_route() -> Array[Vector3]:
	return []


## Walls, cover, obstacles, guards, cameras, loot and NPCs. The navmesh region
## (_nav) and the street already exist.
func build_target() -> void:
	pass


# --- Building -------------------------------------------------------------------------

## Builds the street and the target, then bakes the navmesh (synchronously, so
## guards can path on the first tick).
func build() -> void:
	_nav = NavigationRegion3D.new()
	_nav.name = "Nav"
	var nm := NavigationMesh.new()
	nm.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_STATIC_COLLIDERS
	nm.geometry_collision_mask = 1
	nm.agent_radius = 0.5   # multiples of the 0.25 m voxel size
	nm.agent_height = 1.75
	_nav.navigation_mesh = nm
	add_child(_nav)
	_build_street()  # the shared street is never mirrored (it's symmetric)
	built_seed = int(heist.get("layout_seed")) if heist != null and heist.get("layout_seed") != null else 0
	mirrored = built_seed % 2 == 1
	build_target()
	_pick_phone_carrier()
	_add_ceiling()
	built_difficulty = Difficulty.of(heist)
	var extra := extra_guard_route()
	if Difficulty.value(built_difficulty, "extra_guard") and not extra.is_empty():
		_add_guard("GuardExtra", extra)
	_nav.bake_navigation_mesh(false)


## The shared street: ground under everything, the van, its back door (interact
## target "van") and the green zone (heist.gd's VAN_ZONE).
func _build_street() -> void:
	_box(_nav, "Ground", Vector3(0, -0.25, -6), Vector3(60, 0.5, 50), C_GROUND)
	_van = _box(_nav, "Van", Vector3(0, 1.25, 10), Vector3(2.4, 2.1, 5), Color(0.85, 0.85, 0.88))
	for wx in [-1.1, 1.1]:
		for wz in [8.5, 11.5]:
			_visual_box(self, Vector3(wx, 0.35, wz), Vector3(0.4, 0.7, 0.8), Color(0.08, 0.08, 0.08))
	van_door = Area3D.new()
	van_door.name = "VanDoor"
	van_door.position = Vector3(0, 1.2, 7.45)
	van_door.collision_layer = 4
	van_door.collision_mask = 0
	van_door.set_meta("interact_id", "van")
	var door_shape := CollisionShape3D.new()
	var door_box := BoxShape3D.new()
	door_box.size = Vector3(2.2, 2.0, 0.2)
	door_shape.shape = door_box
	van_door.add_child(door_shape)
	add_child(van_door)
	_visual_box(self, Vector3(0, 0.02, 5.8), Vector3(5.0, 0.02, 3.6), Color(0.2, 0.9, 0.3, 0.35))


## The van's paint (#78): the host's equipped van colour.
func paint_van(color: Color) -> void:
	if _van == null:
		return
	for c in _van.get_children():
		if c is MeshInstance3D:
			var m := StandardMaterial3D.new()
			m.albedo_color = color
			(c as MeshInstance3D).material_override = m


func _add_guard(n: String, route: Array[Vector3]) -> void:
	var g = GuardScript.new()
	g.name = n
	g.heist = heist
	var pts: Array[Vector3] = []
	for p in route:
		pts.append(_m(p))
	g.waypoints = pts
	g.position = pts[0]
	add_child(g)
	guards.append(g)


func _add_camera(n: String, pos: Vector3, yaw: float) -> void:
	var c = CameraScript.new()
	c.name = n
	c.heist = heist
	c.base_yaw = -yaw if mirrored else yaw
	c.position = _m(pos)
	add_child(c)
	cameras.append(c)


## A loot bag. `light`: jewelry (no slowdown). `locked`: behind an obstacle,
## which unlocks it (Obstacle.locked_bags).
func _add_loot(n: String, pos: Vector3, value: int, kind: String, light := false, locked := false):
	var bag = LootScript.new()
	bag.name = n
	bag.heist = heist
	bag.value = value
	bag.kind = kind
	bag.light = light
	bag.starts_locked = locked
	bag.locked = locked
	bag.position = _m(pos)
	add_child(bag)
	bags.append(bag)
	return bag


## A civilian (#54) who wanders between `pos` and the `wander` points.
func _add_civilian(n: String, pos: Vector3, wander: Array[Vector3], color: Color, staff := false) -> void:
	var c = CivilianScript.new()
	c.name = n
	c.heist = heist
	c.color = color
	c.staff = staff
	c.role_name = n.rstrip("0123456789").to_lower()  # "Customer1" -> "customer"
	var route: Array[Vector3] = [_m(pos)]
	for w in wander:
		route.append(_m(w))
	c.wander = route
	c.position = _m(pos)
	add_child(c)
	civilians.append(c)


## Mobile phones (#205): one civilian on every real target carries a phone,
## picked from the layout seed so every peer agrees.
func _pick_phone_carrier() -> void:
	var pool: Array = []
	for c in civilians:
		if not c.inert:
			pool.append(c)
	if level_id() == "training" or pool.is_empty():
		return
	pool[pool.size() - 1 - choice("mobile", pool.size())].give_phone()  # seed 0: the last one


## The hostage area: a dim red floor zone with a label (#55).
func _add_hostage_area(area: AABB) -> void:
	# The floor patch goes through _visual_box, which mirrors by itself.
	var c0 := area.get_center()
	_visual_box(self, Vector3(c0.x, 0.03, c0.z), Vector3(area.size.x, 0.02, area.size.z), Color(0.8, 0.15, 0.15, 0.25))
	if mirrored:
		area.position.x = -(area.position.x + area.size.x)
	_hostage_area = area
	var c := area.get_center()
	var label := Label3D.new()
	label.name = "HostageLabel"
	label.text = "HOSTAGES"
	label.font_size = 64
	label.outline_size = 10
	label.modulate = Color(1, 0.4, 0.4)
	label.position = Vector3(c.x, 0.05, c.z)
	label.rotation.x = deg_to_rad(-90)  # painted on the floor
	add_child(label)


## Casing: mark `area` (a floor box, mirrored like everything else) restricted.
func _add_restricted(area: AABB) -> void:
	if mirrored:
		area.position.x = -(area.position.x + area.size.x)
	restricted.append(area)


## Casing: is `point` somewhere the public doesn't go?
func is_restricted(point: Vector3) -> bool:
	for a in restricted:
		if a.grow(0.01).has_point(Vector3(point.x, a.position.y + 0.5, point.z)):
			return true
	return false


## A laser grid (M9) across `area` (floor box; mirrored like everything else).
func _add_laser_grid(n: String, area: AABB) -> Node3D:
	if mirrored:
		area.position.x = -(area.position.x + area.size.x)
	var grid = load("res://scripts/gameplay/obstacles/laser_grid.gd").new()
	grid.name = n
	grid.heist = heist
	grid.area = area
	add_child(grid)
	return grid


## A prop that can be knocked over (#229): `pos` is where it stands on the floor;
## it falls towards `fall_yaw` (radians around y).
func _add_prop(n: String, pos: Vector3, size: Vector3, color: Color, fall_yaw := 0.0) -> Prop:
	var p := Prop.new()
	p.name = n
	p.size = size
	p.fall_yaw = -fall_yaw if mirrored else fall_yaw
	p.position = _m(pos + Vector3(0, size.y / 2.0, 0))
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	p.add_child(shape)
	var mesh := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	bm.material = _mat(color)
	mesh.mesh = bm
	mesh.name = "Mesh"
	p.add_child(mesh)
	p.heist = heist
	add_child(p, true)
	props.append(p)
	return p


func _add_alarm_light(pos: Vector3) -> void:
	var light := OmniLight3D.new()
	light.position = _m(pos)
	light.light_color = Color(1, 0.1, 0.1)
	light.omni_range = 14.0
	light.light_energy = 0.0
	add_child(light)
	alarm_lights.append(light)


## The pay phone (#186) at `center`, on a wall: `along_x` = the wall runs
## along x (the phone sticks out in z), otherwise it runs along z.
func _add_pay_phone(center: Vector3, along_x: bool) -> Node3D:
	var size := Vector3(0.5, 0.8, 0.3) if along_x else Vector3(0.3, 0.8, 0.5)
	pay_phone = _add_scripted_obstacle(load("res://scripts/gameplay/obstacles/pay_phone.gd").new(),
		"phone", "PayPhone", center, size, Color(0.15, 0.25, 0.55))
	return pay_phone


## Security tapes (#203): the tape recorder, a cabinet of `size` at `center`.
func _add_tape_recorder(center: Vector3, size: Vector3) -> Node3D:
	return _add_scripted_obstacle(load("res://scripts/gameplay/obstacles/tape_recorder.gd").new(),
		"tapes", "TapeRecorder", center, size, Color(0.22, 0.22, 0.28))


## A solid box players can aim at: interact_id `id`, registered in obstacles.
func _add_obstacle(id: String, n: String, center: Vector3, size: Vector3, color: Color) -> StaticBody3D:
	var body := _box(self, n, center, size, color)
	body.set_meta("interact_id", id)
	obstacles[id] = body
	return body


## Registers a scripted obstacle (scripts/gameplay/obstacles/): `body` gets its
## name, shape, mesh and interact id, and is added to obstacles.
func _add_scripted_obstacle(body: StaticBody3D, id: String, n: String, center: Vector3, size: Vector3, color: Color) -> StaticBody3D:
	body.name = n
	body.position = _m(center)
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.add_child(shape)
	var mesh := _visual_box(body, Vector3.ZERO, size, color)
	mesh.name = "Mesh"
	body.set_meta("interact_id", id)
	body.set("interact_id", id)
	body.set("heist", heist)
	add_child(body, true)
	obstacles[id] = body
	return body


## An indoor floor: the visual slab plus its footstep surface ("tile",
## "carpet", "concrete", ...; see FootstepAudio.SURFACES).
func _floor(center: Vector3, size: Vector3, color: Color, surface: String) -> void:
	var c := _m(center)
	_visual_box(self, c, size, color)
	floors.append([AABB(c - size / 2 - Vector3(0, 0.5, 0), size + Vector3(0, 4.0, 0)), surface])


## The footstep surface at `point`: the first floor containing it, else outdoors.
func surface_at(point: Vector3) -> String:
	for f: Array in floors:
		var box: AABB = f[0]
		if point.x >= box.position.x and point.x <= box.end.x and point.z >= box.position.z and point.z <= box.end.z:
			return f[1]
	return OUTDOOR_SURFACE


## The job (#227): this level's four jobs, each
## {id, name, where, kind, pos, value, light} (+ guard for "frisk"), `pos` mirrored.
## None by default (training).
func jobs() -> Array[Dictionary]:
	return []


## Where officers come in during the police assault (#226): floor points, already
## mirrored, at least 12 m from the van's green zone. None by default (training).
func police_entries() -> Array[Vector3]:
	return []


## Host and every peer: the assault started: kick in any breach gaps.
func open_breaches() -> void:
	for b in find_children("Breach*", "StaticBody3D", true, false):
		b.collision_layer = 0
		b.visible = false


## Every peer: shut the breaches again (Play again on the same layout).
func close_breaches() -> void:
	for b in find_children("Breach*", "StaticBody3D", true, false):
		b.collision_layer = 1
		b.visible = true


## A breach (#226): a door-sized gap in a wall, baked into the navmesh as open
## floor, but shut by a blocker (not part of the navmesh) until the assault.
func _add_breach(n: String, center: Vector3, size: Vector3) -> void:
	var body := StaticBody3D.new()
	body.name = "Breach" + n
	body.position = _m(center)
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.add_child(shape)
	_visual_box(body, Vector3.ZERO, size, Color(0.45, 0.42, 0.4))
	add_child(body, true)


func _wall_x(z: float, x1: float, x2: float) -> void:
	_box(_nav, "Wall", Vector3((x1 + x2) / 2, WALL_H / 2, z), Vector3(absf(x2 - x1) + WALL_T, WALL_H, WALL_T), C_WALL)
	_note_wall(Vector3((x1 + x2) / 2, WALL_H / 2, z), Vector3(absf(x2 - x1) + WALL_T, WALL_H, WALL_T))


func _wall_z(x: float, z1: float, z2: float) -> void:
	_box(_nav, "Wall", Vector3(x, WALL_H / 2, (z1 + z2) / 2), Vector3(WALL_T, WALL_H, absf(z2 - z1) + WALL_T), C_WALL)
	_note_wall(Vector3(x, WALL_H / 2, (z1 + z2) / 2), Vector3(WALL_T, WALL_H, absf(z2 - z1) + WALL_T))


## Each building's walls, unmirrored (a ceiling covers each one, K2). A level
## with separate buildings calls _next_building() between them, so the open
## ground in between keeps its sky.
var buildings: Array[AABB] = []
var _new_building := true


func _note_wall(center: Vector3, size: Vector3) -> void:
	var a := AABB(center - size / 2.0, size)
	if _new_building or buildings.is_empty():
		buildings.append(a)
		_new_building = false
	else:
		buildings[-1] = buildings[-1].merge(a)


func _next_building() -> void:
	_new_building = true


## A greybox ceiling over the building (K2): visual only (no collision, so
## nothing changes for movement, throws or the navmesh). It hides the sky but
## casts no shadow: with the sun blocked the greybox interior went flat and
## hard to read (Phase 8 screenshots), and indoor lighting is the art pass's
## job (#70).
func _add_ceiling() -> void:
	for b in buildings:
		var c := b.get_center()
		var roof := _visual_box(self, Vector3(c.x, WALL_H + 0.1, c.z), Vector3(b.size.x, 0.2, b.size.z), C_CEILING)
		roof.name = "Ceiling"
		roof.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## A solid box: StaticBody3D (layer 1, "world") with a mesh and collision.
func _box(parent: Node, n: String, center: Vector3, size: Vector3, color: Color) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = n
	body.position = _m(center)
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
	mi.position = _m(center)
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
