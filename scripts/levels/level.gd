class_name Level
extends Node3D
## Base class for a heist target (levels + hostages spec,
## docs/superpowers/specs/2026-11-28-levels-hostages-design.md).
##
## heist.gd owns the rules and creates one Level as a child. A level builds its
## layout in code and hands heist.gd what it needs: guards, cameras, loot bags,
## obstacles (by interact_id), alarm lights and the NPCs. Every level shares the
## street south of the building: the ground, the van (DispatchVan), its back
## door and the green zone. heist.gd puts the tool rack and the boards inside it.
##
## A subclass overrides level_id(), display_name(), brief() and build_target(),
## and builds with the helpers below. It is built on every peer the same way,
## so node names (and the synchronizers code adds to them) match everywhere.

const GuardScript := preload("res://scripts/gameplay/guard.gd")
const CameraScript := preload("res://scripts/gameplay/security_camera.gd")
const LootScript := preload("res://scripts/gameplay/loot_bag.gd")
const CivilianScript := preload("res://scripts/gameplay/civilian.gd")
const PropItemScript := preload("res://scripts/gameplay/prop_item.gd")
## The florist van's x on the street (sting_spot): a lane beside the getaway van.
const STING_X := 8.5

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
## Each prop's carryable half (#335, prop_item.gd): heist.gd adds them to its items.
var prop_items: Array = []
## Tools found on site (the Grand Bank's tool rooms, GBSiteTool): heist.gd treats them as its own tools.
var site_tools: Array = []
## The pay phone (#186): civilians call the police from it. Null if none.
var pay_phone: Node3D
var van_door: Area3D
## The NPC who opens this level's big lock when escorted to it (teller.gd), or null.
var keyholder: Node3D
## The tier this level was built for (Hard adds a guard), so clients can tell
## when the host changed it.
var built_difficulty := Difficulty.DEFAULT
## Built in full (build()), or only the street and the van for the ride
## (build_ride(), #555: the brake builds the target).
var full := false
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


## Which of `count` options this layout uses for `name`. Seeds 0 and 1 are
## always option 0 (1 is the original layout mirrored); any other seed picks
## deterministically, so every peer agrees. An odd seed picks what its even
## neighbour picks (#259): it's that layout mirrored, so a map with many options
## still has a mirrored twin of every layout.
func choice(name: String, count: int) -> int:
	@warning_ignore("integer_division")
	var key := built_seed / 2
	if key == 0 or count <= 1:
		return 0
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("%d:%s" % [key, name])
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
	var t0 := Time.get_ticks_usec()
	_nav = NavigationRegion3D.new()
	_nav.name = "Nav"
	var nm := NavigationMesh.new()
	nm.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_STATIC_COLLIDERS
	nm.geometry_collision_mask = 1
	nm.agent_radius = 0.5   # multiples of the 0.25 m voxel size
	nm.agent_height = 1.75
	_nav.navigation_mesh = nm
	add_child(_nav)
	_read_seed()
	# The street, van and green zone are symmetric; the ground and its holes
	# (a basement's stairs, #259) mirror with the layout like everything else.
	_build_street()
	build_target()
	_pick_phone_carrier()
	_add_ceiling()
	built_difficulty = Difficulty.of(heist)
	var extra := extra_guard_route()
	if Difficulty.value(built_difficulty, "extra_guard") and not extra.is_empty():
		_add_guard("GuardExtra", extra)
	var t1 := Time.get_ticks_usec()
	_bake_navigation()
	bake_ms = (Time.get_ticks_usec() - t1) / 1000.0
	# Draw calls (#259 architecture kit): merge the static visual-only meshes.
	if Arch.batching_enabled():
		_batch_visuals()
	full = true
	build_ms = (Time.get_ticks_usec() - t0) / 1000.0


## The ride's level (#555): only the street, the dispatch van and its door, and
## the green zone, a few milliseconds. Nothing of the target and no navmesh
## bake: the ride hides the level and stands the crew on its own cargo floor,
## and the brake builds the target (TargetLoad). Everything a level answers
## from its seed (brief, ways_in, jobs, choice, the Grand Bank's routes) still
## works on it.
func build_ride() -> void:
	var t0 := Time.get_ticks_usec()
	_nav = NavigationRegion3D.new()
	_nav.name = "Nav"
	add_child(_nav)
	_read_seed()
	_build_street()
	built_difficulty = Difficulty.of(heist)
	full = false
	bake_ms = 0.0
	build_ms = (Time.get_ticks_usec() - t0) / 1000.0


func _read_seed() -> void:
	built_seed = int(heist.get("layout_seed")) if heist != null and heist.get("layout_seed") != null else 0
	mirrored = built_seed % 2 == 1


## Leaving the tree (Play again, a job-board switch): the map's answers can
## outlive this level until its next sync, so it isn't "ready" for the next (#550).
func _exit_tree() -> void:
	if is_inside_tree() and get_world_3d() != null:
		NavReady.forget(get_world_3d().navigation_map)


## How long the last build() took, all of it and the navmesh bake (ms): the
## Grand Bank's stage 0 measures them (docs/PERFORMANCE.md).
var build_ms := 0.0
var bake_ms := 0.0


## The navmesh bake: one region over the whole level. A big level may bake in parts.
func _bake_navigation() -> void:
	_nav.bake_navigation_mesh(false)


## Rendering peers: merge the static visual-only meshes (Arch.batch_static).
func _batch_visuals() -> void:
	Arch.batch_static(self)
	Arch.drop_arrays(self)


## The shared street: ground under everything, the van, its back door (interact
## target "van") and the green zone (heist.gd's VAN_ZONE).
func _build_street() -> void:
	var g := ground()
	var gr := Rect2(g.position.x, g.position.z, g.size.x, g.size.z)
	var k := 0
	for part in cut_rects(gr, ground_holes()):
		var c := part.get_center()
		_box(_nav, "Ground" if k == 0 else "Ground%d" % k, Vector3(c.x, g.get_center().y, c.y), Vector3(part.size.x, g.size.y, part.size.y), C_GROUND)
		k += 1
	# The Pigeon Parcel dispatch van (#395): walk-in, its open rear at the old door.
	_van = DispatchVan.new()
	_van.name = "Van"
	_van.position = Vector3(0, 0, DispatchVan.REAR_Z)
	_nav.add_child(_van, true)
	van_door = Area3D.new()
	van_door.name = "VanDoor"
	van_door.position = Vector3(0, 1.4, DispatchVan.REAR_Z)
	van_door.collision_layer = 4
	van_door.collision_mask = 0
	van_door.set_meta("interact_id", "van")
	var door_shape := CollisionShape3D.new()
	var door_box := BoxShape3D.new()
	door_box.size = Vector3(3.8, 2.6, 0.2)  # the whole open back
	door_shape.shape = door_box
	van_door.add_child(door_shape)
	add_child(van_door)
	_visual_box(self, Vector3(0, 0.02, 5.8), Vector3(5.0, 0.02, 3.6), Color(0.2, 0.9, 0.3, 0.35))
	# The cargo counts as in the van too (heist.gd VAN_CARGO): green on its floor.
	_visual_box(self, Vector3(0, 0.09, DispatchVan.REAR_Z + DispatchVan.BULKHEAD_Z / 2.0),
		Vector3(3.9, 0.02, DispatchVan.BULKHEAD_Z - 0.1), Color(0.2, 0.9, 0.3, 0.18))  # fainter: lit inside


## The van's paint (#78): the host's equipped van colour.
func paint_van(color: Color) -> void:
	if _van == null:
		return
	(_van as DispatchVan).paint(color)  # the jade body; the trim and livery keep theirs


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
		if not c.inert and not c in neighbours:
			pool.append(c)
	if level_id() == "training" or pool.is_empty():
		return
	pool[pool.size() - 1 - choice("mobile", pool.size())].give_phone()  # seed 0: the last one


## The hostage area: a dim red floor zone with a label (#55).
func _add_hostage_area(area: AABB) -> void:
	# The floor patch goes through _visual_box, which mirrors by itself.
	var c0 := area.get_center()
	_visual_box(self, Vector3(c0.x, Storey.floor_of(area) + 0.03, c0.z), Vector3(area.size.x, 0.02, area.size.z), Color(0.8, 0.15, 0.15, 0.25))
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
	label.position = Vector3(c.x, Storey.floor_of(area) + 0.05, c.z)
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
		if Storey.in_area(a.grow(0.01), point):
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
	# Its carryable half (#335): the prop's own box, a rigid body that topples
	# when it's knocked (#414); picked up once it's down.
	var it = PropItemScript.new()
	it.name = n + "Item"
	it.prop = p
	it.heist = heist
	it.position = p.position
	add_child(it, true)
	p.item = it
	prop_items.append(it)
	return p


## Light furniture (#414, FurnitureItem): a `kind` ("chair", "office_chair",
## "cone", "parcel") standing on the floor at `pos` (unmirrored), turned `yaw`.
## A loose physical thing from the start: shoved, picked up and thrown. Kept
## with the props' items (heist.gd's throwables).
func _add_furniture(n: String, pos: Vector3, kind: String, yaw := 0.0) -> Area3D:
	var f := FurnitureItem.new()
	f.name = n
	f.heist = heist
	f.furniture = kind
	var size: Vector3 = FurnitureItem.KINDS.get(kind, FurnitureItem.KINDS["chair"]).size
	f.position = _m(pos + Vector3(0, size.y / 2.0, 0))
	f.tumble = Quaternion(Vector3.UP, -yaw if mirrored else yaw)
	add_child(f, true)
	prop_items.append(f)
	return f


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
	_dress(body, id)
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
	_dress(body, id)
	return body


## Furniture art (#70): a generated model filling box `body` (a `_box` or a
## Prop); the box keeps its collision, navmesh and cover.
func _furnish(body: StaticBody3D, model_id: String, yaw := NAN) -> void:
	ObstacleDress.attach_model(body, model_id, true, mirrored, yaw)


## A generated model over the obstacle's box (#271); the training warehouse keeps
## its cardboard practice vault.
func _dress(body: StaticBody3D, id: String) -> void:
	if not (id == "vault" and level_id() == "training"):
		ObstacleDress.attach(body, id, mirrored)


## An indoor floor: the visual slab plus its footstep surface ("tile",
## "carpet", "concrete", ...; see FootstepAudio.SURFACES).
func _floor(center: Vector3, size: Vector3, color: Color, surface: String) -> void:
	var c := _m(center)
	_visual_box(self, center, size, color)  # it mirrors by itself
	floors.append([AABB(c - size / 2 - Vector3(0, 0.5, 0), size + Vector3(0, 4.0, 0)), surface])


## The footstep surface at `point`: the first floor containing it, else outdoors.
func surface_at(point: Vector3) -> String:
	for f: Array in floors:
		var box: AABB = f[0]
		if point.x >= box.position.x and point.x <= box.end.x and point.z >= box.position.z and point.z <= box.end.z \
				and point.y >= box.position.y and point.y <= box.end.y:
			return f[1]
	return OUTDOOR_SURFACE


## The job (#227): this level's four jobs, each
## {id, name, where, kind, pos, value, light} (+ guard for "frisk"), `pos` mirrored.
## None by default (training).
func jobs() -> Array[Dictionary]:
	return []


## Where the informant's florist van parks (the sting, #515): in sight of the
## getaway van, on the street, clear of anything solid (test_sting.gd checks
## every target). The street is shared and never mirrored.
func sting_spot() -> Transform3D:
	return Transform3D(Basis.IDENTITY, Vector3(STING_X, 0, DispatchVan.REAR_Z))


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


## A wall along x at `z`. `ceiling` false: an outdoor wall (a fence, an alley
## side) that isn't part of a building, so no ceiling goes over it (K2).
## `base` is the floor height it stands on (Storey.y(k)); 0 = street level.
func _wall_x(z: float, x1: float, x2: float, ceiling := true, base := 0.0) -> void:
	var c := Vector3((x1 + x2) / 2, base + WALL_H / 2, z)
	_box(_nav, "Wall", c, Vector3(absf(x2 - x1) + WALL_T, WALL_H, WALL_T), C_WALL)
	if ceiling:
		_note_wall(c, Vector3(absf(x2 - x1) + WALL_T, WALL_H, WALL_T))


func _wall_z(x: float, z1: float, z2: float, ceiling := true, base := 0.0) -> void:
	var c := Vector3(x, base + WALL_H / 2, (z1 + z2) / 2)
	_box(_nav, "Wall", c, Vector3(WALL_T, WALL_H, absf(z2 - z1) + WALL_T), C_WALL)
	if ceiling:
		_note_wall(c, Vector3(WALL_T, WALL_H, absf(z2 - z1) + WALL_T))


## Each building's walls, unmirrored (a ceiling covers each one, K2). A level
## with separate buildings calls _next_building() between them, so the open
## ground in between keeps its sky.
var buildings: Array[AABB] = []
var _new_building := true


## Buildings are kept per storey ("building:storey"), so a two-storey building
## with a one-storey wing gets the wing's ceiling at the wing's height.
var _building_no := -1
var _building_at := {}


func _note_wall(center: Vector3, size: Vector3) -> void:
	var a := AABB(center - size / 2.0, size)
	if _new_building or _building_no < 0:
		_building_no += 1
		_new_building = false
	var key := "%d:%d" % [_building_no, Storey.of(a.position.y)]
	if _building_at.has(key):
		var i: int = _building_at[key]
		buildings[i] = buildings[i].merge(a)
	else:
		_building_at[key] = buildings.size()
		buildings.append(a)


func _next_building() -> void:
	_new_building = true


## A greybox ceiling over the building (K2): visual only (no collision, so
## nothing changes for movement, throws or the navmesh). It hides the sky but
## casts no shadow: with the sun blocked the greybox interior went flat and
## hard to read (Phase 8 screenshots), and indoor lighting is the art pass's
## job (#70).
## Parts of a building under a walkable roof (_add_roof) get the roof instead.
func _add_ceiling() -> void:
	for b in buildings:
		# Slabs (roofs, upper floors) at this building's top replace its ceiling
		# there; just inside their edge (half a wall), so a building that only
		# shares a wall with a roofed one keeps its ceiling whole.
		var roof_rects: Array[Rect2] = []
		for r in roofs:
			if absf(r.position.y - (b.end.y + 0.2)) < 0.4:
				roof_rects.append(Rect2(r.position.x, r.position.z, r.size.x, r.size.z).grow(-0.16))
		for part in cut_rects(Rect2(b.position.x, b.position.z, b.size.x, b.size.z), roof_rects):
			if minf(part.size.x, part.size.y) < 0.5:
				continue  # a wall's thickness beside a roof: nothing to cover
			var c := part.get_center()
			var roof := _visual_box(self, Vector3(c.x, b.end.y + 0.1, c.y), Vector3(part.size.x, 0.2, part.size.y), C_CEILING)
			roof.name = "Ceiling"
			roof.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		# Fittings under the whole building, roofed rooms included (the slab's
		# underside is their ceiling); none across a wall, and none under a hole
		# in the slab above (an atrium, a stairwell: #259).
		var open_above := holes_at(b.end.y + 0.2)
		var half := Vector2(LIGHT_SIZE.x, LIGHT_SIZE.z) / 2.0
		for spot in light_spots(Rect2(b.position.x, b.position.z, b.size.x, b.size.z), b.end.y - LIGHT_SIZE.y / 2.0):
			var panel := Rect2(Vector2(spot.x, spot.z) - half, half * 2.0)
			if open_above.all(func(h: Rect2) -> bool: return not h.intersects(panel)):
				_light_spots.append(_m(spot))
	_light_spots = clear_of_walls(_light_spots, _ceiling_boxes())
	_add_light_fittings()


## Light fittings (#70 part B): flat glowing panels on a grid under every
## ceiling. Visual only: no light, no shadow, no collision, one MultiMesh per
## level. Rooms read as lit interiors; the lighting itself (Lighting, the alarm
## beacons) is unchanged.
const LIGHT_STEP := 4.0
const LIGHT_SIZE := Vector3(0.9, 0.04, 0.9)
const LIGHT_MARGIN := 1.2
var _light_spots := PackedVector3Array()
## [y, Rect2] for every hole left in a slab (unmirrored): no fittings under them.
var _slab_holes: Array = []
var _fittings_mat: StandardMaterial3D
## A fitting stays this far (metres) from any wall that reaches the ceiling.
const LIGHT_WALL_CLEAR := 0.15


## Pure: panel centres on a LIGHT_STEP grid inside `rect` (x/z), at height `y`,
## at least LIGHT_MARGIN from its edges (none in a strip narrower than that).
static func light_spots(rect: Rect2, y: float) -> PackedVector3Array:
	var out := PackedVector3Array()
	var inner := rect.grow(-LIGHT_MARGIN)
	if inner.size.x < 0.0 or inner.size.y < 0.0:
		return out
	var nx := floori(inner.size.x / LIGHT_STEP) + 1
	var nz := floori(inner.size.y / LIGHT_STEP) + 1
	var x0 := inner.get_center().x - (nx - 1) * LIGHT_STEP / 2.0
	var z0 := inner.get_center().y - (nz - 1) * LIGHT_STEP / 2.0
	for i in nx:
		for j in nz:
			out.append(Vector3(x0 + i * LIGHT_STEP, y, z0 + j * LIGHT_STEP))
	return out


## Pure: the spots whose panel (grown by LIGHT_WALL_CLEAR) doesn't overlap any
## of `boxes` (level-space AABBs of walls reaching the ceiling).
static func clear_of_walls(spots: PackedVector3Array, boxes: Array[AABB]) -> PackedVector3Array:
	var out := PackedVector3Array()
	var half := Vector2(LIGHT_SIZE.x, LIGHT_SIZE.z) / 2.0 + Vector2.ONE * LIGHT_WALL_CLEAR
	for p in spots:
		var panel := Rect2(Vector2(p.x, p.z) - half, half * 2.0)
		var h := p.y - 0.2  # just under its ceiling: only walls on its own storey count
		var clear := true
		for b in boxes:
			if b.position.y <= h and b.end.y >= h and Rect2(b.position.x, b.position.z, b.size.x, b.size.z).intersects(panel):
				clear = false
				break
		if clear:
			out.append(p)
	return out


## Level-space boxes of every static collider that reaches up to the ceiling
## (walls, pillars), from the level's own nodes (no physics query needed).
func _ceiling_boxes() -> Array[AABB]:
	var out: Array[AABB] = []
	for body: StaticBody3D in find_children("*", "StaticBody3D", true, false):
		if body.has_meta("shapes_folded"):  # GBColliderFold: no holder nodes to read
			push_warning("Level._ceiling_boxes: %s's shapes were folded; call it during the build" % body.name)  # i18n-ignore (dev warning)
		for c in body.get_children():
			if c is CollisionShape3D and ((c as CollisionShape3D).shape is BoxShape3D or (c as CollisionShape3D).shape is CylinderShape3D):
				var t := Transform3D.IDENTITY
				var n: Node = c
				while n != null and n != self:
					if n is Node3D:
						t = (n as Node3D).transform * t
					n = n.get_parent()
				var sh := (c as CollisionShape3D).shape
				var size: Vector3
				if sh is CylinderShape3D:  # columns (Arch.column)
					var cyl := sh as CylinderShape3D
					size = Vector3(cyl.radius * 2.0, cyl.height, cyl.radius * 2.0)
				else:
					size = (sh as BoxShape3D).size
				var box := t * AABB(-size / 2.0, size)
				# Walls reaching a ceiling on any storey (#259), not the slabs themselves.
				var k := Storey.of(box.position.y)
				var top := Storey.y(k) + WALL_H - 0.2
				if box.end.y >= top and box.position.y <= top:
					out.append(box)
	return out


## Unmirrored x/z rects open in the floor at height `y`: holes left in a slab
## there (_slab), or the ground's holes at street level.
func holes_at(y: float) -> Array[Rect2]:
	var out: Array[Rect2] = []
	if absf(y) < 0.4:
		out.append_array(ground_holes())
	for h: Array in _slab_holes:
		if absf(float(h[0]) - y) < 0.4:
			out.append(h[1])
	return out


## The fittings' material: Lighting dims it in lockdown (#70).
func light_fittings_material() -> StandardMaterial3D:
	return _fittings_mat


func _add_light_fittings() -> void:
	if _light_spots.is_empty():
		return
	var mesh := BoxMesh.new()
	mesh.size = LIGHT_SIZE
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.95, 0.95, 0.9)
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.97, 0.88)
	mat.emission_energy_multiplier = 1.4
	mesh.material = mat
	_fittings_mat = mat
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = _light_spots.size()
	for i in _light_spots.size():
		mm.set_instance_transform(i, Transform3D(Basis(), _light_spots[i]))
	var mmi := MultiMeshInstance3D.new()
	mmi.name = "LightFittings"
	mmi.multimesh = mm
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mmi)


## Where the light fittings are (mirrored, level space). Kept: a headless
## renderer doesn't store MultiMesh transforms, and tests read these.
func light_fittings() -> PackedVector3Array:
	return _light_spots


## Wall decor (#70 part B): a generated model flat on a wall, `size` (x along
## the wall, y, a thin depth) at `center` (unmirrored). Visual only: it stands
## a few centimetres proud of the wall face, so the wall itself blocks movement.
func _decor(model_id: String, center: Vector3, size: Vector3) -> void:
	if not ItemModels.has_model(model_id):
		return
	var n := Node3D.new()
	n.name = "Decor"
	n.position = _m(center)
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	n.add_child(mi)
	add_child(n, true)
	ObstacleDress.attach_model(n, model_id, true, false)  # never flipped: a clock reads the same on both seeds


# --- Big maps (docs/superpowers/specs/2026-11-29-big-maps-design.md, #259) -----------

## Civilians next door (a cafe beside the bank): never the target's phone carrier.
var neighbours: Array = []

## Walkable slabs (roofs and upper floors), unmirrored, position.y = their top:
## no visual ceiling under them.
var roofs: Array[AABB] = []

const VENT_W := 1.1
## A crouched player is 1.0 m tall (player.gd CROUCH_HEIGHT); a guard's navmesh
## agent is 1.75 m, so guards never path into a vent.
const VENT_H := 1.05
## The top of a roof slab.
const ROOF_Y := WALL_H + 0.2
## Steepest stairs: the player and the navmesh agent manage 45°; keep a margin.
const MAX_STAIRS_DEG := 38.0


## The ground under the street and the target (unmirrored: it's centred on x).
## Bigger maps override it.
func ground() -> AABB:
	return AABB(Vector3(-30, -0.5, -31), Vector3(60, 0.5, 50))


## Holes in the ground (unmirrored x/z rects, mirrored with the layout like the
## ground itself): stair openings down to basements.
func ground_holes() -> Array[Rect2]:
	return []


## The lowest floor anything can stand on (the deepest basement): falling well
## below it means off the map.
func lowest_floor() -> float:
	var low := 0.0
	for r in roofs:
		low = minf(low, r.position.y)
	return low


## The ways in (#259): each {id, name, kind ("quiet"/"social"/"loud"), gates:
## [interact ids opened on the way], path: [...]}. `path` runs from the street
## to the prize, unmirrored; each item is a floor point (Vector3) or
## [Vector3, "crouch"] for a point in a vent. Every leg is a straight line a
## player can walk (crouched if either end is) once `gates` are open:
## ApproachCheck proves it. Empty: a level from before big maps.
func approaches() -> Array[Dictionary]:
	return []


## Each layer's alternative answers between the street and the prize (Grand
## Bank stage 2): {layer, id, answer, gates, path} in approaches()' format,
## swept by ApproachCheck too. Empty: a level with no layers.
func layer_routes() -> Array[Dictionary]:
	return []


## The routes into the vault the van's route board offers (vault routes, #465:
## the Grand Bank's three, GBVaultRoutes): {id, style, name, steps}. Empty: no
## route board and no Heisting for Dummies on this level.
func vault_routes() -> Array[Dictionary]:
	return []


# --- The route framework's level interface (#606) ----------------------------------
# The route board, the route tracker, the prep board, Heisting for Dummies and
# the map item ask these instead of a level class. The defaults mean "none":
# no map, no layers. The Grand Bank (GrandBankLevel) answered them first; the
# High Street Branch is the second.

## The level's room table: a script with static rooms(), rooms_on(k) and
## room_at(k, x, z) and the constants PLAN (Rect2), LOWEST and HIGHEST
## (storeys), as GrandBankRooms. null: no room plan (no map item, no photos,
## no rooms for route steps).
func room_table() -> Script:
	return null


## The map item's title (translated): the level's name by default.
func map_title() -> String:
	return display_name().to_upper()


## The map's name for storey `k` (translated), "" when it has none.
func floor_name(_k: int) -> String:
	return ""


## How the map draws a room of `kind`: "room", "open" (open floor), "void" (a
## hole, unnamed) or "well" (a hole with its name on it).
func map_style(kind: String) -> String:
	match kind:
		"open":
			return "open"
		"void":
			return "void"
	return "room"


## The vault's layers in order: {layer (1..n): {"name": untranslated}}. Empty:
## no layers (no prep board).
func vault_layers() -> Dictionary:
	return {}


## The ids (keys, notes, tools, levers) that get the crew past `layer`.
func layer_answers(_layer: int) -> Array[String]:
	return []


## What players call one of this level's answer ids (translated), "" when the
## id isn't the level's own (a van tool: the caller names it).
func answer_name(_id: String) -> String:
	return ""


## Does the level keep route state (keys and notes found, layers passed)?
## False: no prep board, no tracker facts from it.
func has_route_state() -> bool:
	return false


## The keys and the notes the crew holds: {keys, notes}, Arrays of ids. Synced.
func held_answers() -> Dictionary:
	return {"keys": [], "notes": []}


## The layers some crew member has got past. Synced.
func layers_passed() -> Array[int]:
	return []


## The code of the room at a level-local point ("" outside every room).
func room_code_at(at: Vector3) -> String:
	var t: Variant = room_table()
	if t == null:
		return ""
	return t.room_at(Storey.of(at.y), -at.x if mirrored else at.x, at.z)


## A level-local floor point in the room with role code `code` (the
## lost-property tray), or Vector3.INF when the level has none.
func role_spot(_code: String) -> Vector3:
	return Vector3.INF


## Host: send a member of staff `who` to a level-local point on an errand
## (the Grand Bank's GBErrands). False when the level has no errands.
func send_errand(_who: Node3D, _to: Vector3, _wait: float, _why: String) -> bool:
	return false


## The level's pacing (Grand Bank, spec section 4): overrides of the police
## timer and the assault clock per tier ({"police": {tier: s}, "assault":
## {tier: s}}), "wave_interval" (s), "max_officers", a fixed "score_line"
## ({crew size: $}, the largest key for bigger crews), "job_bonus" ($ per
## tier) and "full_pay_time" (s). Empty, the default: nothing changes (Pacing).
func pacing() -> Dictionary:
	return {}


## The brief's line for the ways in, translated here: each peer builds its own brief.
func ways_in() -> Array[String]:
	var names := PackedStringArray()
	for a in approaches():
		names.append(I18n.t(a.name))
	if names.is_empty():
		return []
	return [I18n.t("WAYS IN") + " — " + " · ".join(names)]


## `rect` minus every rect in `holes`, as non-overlapping rects. Pure.
static func cut_rects(rect: Rect2, holes: Array[Rect2]) -> Array[Rect2]:
	var parts: Array[Rect2] = [rect]
	for h in holes:
		var next: Array[Rect2] = []
		for p in parts:
			if not p.intersects(h):
				next.append(p)
				continue
			var i := p.intersection(h)
			if i.position.y > p.position.y:  # the strip on the smaller-z side
				next.append(Rect2(p.position.x, p.position.y, p.size.x, i.position.y - p.position.y))
			if i.end.y < p.end.y:  # the strip on the larger-z side
				next.append(Rect2(p.position.x, i.end.y, p.size.x, p.end.y - i.end.y))
			if i.position.x > p.position.x:  # west of the hole, between the strips
				next.append(Rect2(p.position.x, i.position.y, i.position.x - p.position.x, i.size.y))
			if i.end.x < p.end.x:  # east of it
				next.append(Rect2(i.end.x, i.position.y, p.end.x - i.end.x, i.size.y))
		parts = next
	return parts


## A walkable flat roof over the storey whose floor is `area.position.y` (a
## floor box, unmirrored): its top one storey up (ROOF_Y on the ground floor),
## with `holes` (skylights) left open. It's in the navmesh: guards can patrol it.
func _add_roof(n: String, area: AABB, holes: Array[AABB] = []) -> void:
	_slab(n, AABB(Vector3(area.position.x, area.position.y + Storey.HEIGHT, area.position.z), area.size), holes)


## A floor slab (an upper storey's floor, a balcony, a landing): its top at
## `area.position.y` (Storey.y(k)), over the x/z of `area`, with `holes` (stair
## openings, atriums, skylights) left open. In the navmesh; casts no shadow.
func _slab(n: String, area: AABB, holes: Array[AABB] = []) -> void:
	roofs.append(area)
	var hole_rects: Array[Rect2] = []
	for h in holes:
		hole_rects.append(Rect2(h.position.x, h.position.z, h.size.x, h.size.z))
		_slab_holes.append([area.position.y, hole_rects[-1]])
	var k := 0
	for r in cut_rects(Rect2(area.position.x, area.position.z, area.size.x, area.size.z), hole_rects):
		var c := r.get_center()
		var slab := _box(_nav, "%s%d" % [n, k], Vector3(c.x, area.position.y - 0.1, c.y), Vector3(r.size.x, 0.2, r.size.y), C_CEILING)
		for m in slab.get_children():
			if m is MeshInstance3D:
				m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF  # like the ceilings (K2)
		k += 1


## Railings and parapets: a running jump clears 1.0 m, so an edge you mustn't
## hop over is 1.25 m (still under a guard's eye line: they see over it).
const EDGE_H := 1.25


## A waist-high wall along a roof's edge from `from` to `to` (unmirrored, axis-
## aligned), where the roof meets a building that keeps its (visual-only) ceiling.
func _add_parapet(from: Vector3, to: Vector3) -> void:
	var along_x := absf(to.x - from.x) > absf(to.z - from.z)
	var c := (from + to) / 2.0
	var length := absf(to.x - from.x) if along_x else absf(to.z - from.z)
	var size := Vector3(length, EDGE_H, 0.2) if along_x else Vector3(0.2, EDGE_H, length)
	_box(_nav, "Parapet", Vector3(c.x, from.y + ROOF_Y + EDGE_H / 2.0, c.z), size, C_WALL)


## A waist-high railing along a balcony or stairwell edge from floor point
## `from` to `to` (unmirrored, axis-aligned; y = that floor's height). Solid to
## walk into, low enough to see over (guards on a balcony see the hall below).
func _add_railing(from: Vector3, to: Vector3) -> void:
	var along_x := absf(to.x - from.x) > absf(to.z - from.z)
	var c := (from + to) / 2.0
	var length := absf(to.x - from.x) if along_x else absf(to.z - from.z)
	var size := Vector3(length, EDGE_H, 0.12) if along_x else Vector3(0.12, EDGE_H, length)
	_box(_nav, "Railing", Vector3(c.x, from.y + EDGE_H / 2.0, c.z), size, C_STEEL)


## A straight flight of stairs (a ramp) from floor point `from` up to `to`
## (unmirrored), `width` wide. At most MAX_STAIRS_DEG steep.
func _add_stairs(n: String, from: Vector3, to: Vector3, width := 1.6, show_ramp := true) -> StaticBody3D:
	var a := _m(from)
	var b := _m(to)
	var dir := (b - a).normalized()
	var length := a.distance_to(b)
	var basis := Basis.looking_at(dir, Vector3.UP)  # -Z runs up the slope
	var thick := 0.3
	var body := StaticBody3D.new()
	body.name = n
	# 0.4 m longer at the bottom (into the floor: no lip there), flush at the top.
	var extra := 0.4
	body.transform = Transform3D(basis, (a + b) / 2.0 - basis.y * (thick / 2.0) + basis.z * (extra / 2.0))
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(width, thick, length + extra)
	shape.shape = box
	body.add_child(shape)
	if show_ramp:
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = box.size
		bm.material = _mat(C_STEEL)
		mi.mesh = bm
		body.add_child(mi)
	_nav.add_child(body, true)
	return body


## Slope of stairs from `from` to `to`, in degrees. Pure.
static func stairs_deg(from: Vector3, to: Vector3) -> float:
	var run := Vector2(to.x - from.x, to.z - from.z).length()
	return rad_to_deg(atan2(absf(to.y - from.y), run))


## A crawl duct (crouch only) along a straight, axis-aligned run between floor
## points `from` and `to` (unmirrored): two side walls and a lid at VENT_H. Its
## ends are open; close them with _add_vent_grate. Where it passes through a
## building wall, leave a VENT_W gap in the wall and call _add_lintel.
func _add_vent(n: String, from: Vector3, to: Vector3) -> void:
	var along_x := absf(to.x - from.x) > absf(to.z - from.z)
	var c := (from + to) / 2.0
	var length := absf(to.x - from.x) if along_x else absf(to.z - from.z)
	var t := 0.1
	var side := VENT_W / 2.0 + t / 2.0
	for s in [-1.0, 1.0]:
		var off := Vector3(0, 0, s * side) if along_x else Vector3(s * side, 0, 0)
		var size := Vector3(length, VENT_H, t) if along_x else Vector3(t, VENT_H, length)
		_box(_nav, n + "Side", Vector3(c.x, c.y + VENT_H / 2.0, c.z) + off, size, C_STEEL)
	var lid := Vector3(length, t, VENT_W + 2 * t) if along_x else Vector3(VENT_W + 2 * t, t, length)
	_box(_nav, n + "Lid", Vector3(c.x, c.y + VENT_H + t / 2.0, c.z), lid, C_STEEL)


## The wall above a VENT_W gap at floor point `at` (unmirrored), so nobody walks
## over the duct's lid through the wall.
func _add_lintel(at: Vector3, along_x: bool) -> void:
	var h := WALL_H - VENT_H
	var size := Vector3(VENT_W + 0.1, h, WALL_T) if along_x else Vector3(WALL_T, h, VENT_W + 0.1)
	_box(_nav, "Lintel", Vector3(at.x, at.y + VENT_H + h / 2.0, at.z), size, C_WALL)


## A vent grate across a duct's end at floor point `at`: unscrew it (quiet).
func _add_vent_grate(id: String, n: String, at: Vector3, along_x: bool) -> StaticBody3D:
	var size := Vector3(VENT_W, VENT_H, 0.08) if along_x else Vector3(0.08, VENT_H, VENT_W)
	return _add_scripted_obstacle(VentGrate.new(), id, n, Vector3(at.x, at.y + VENT_H / 2.0, at.z), size, Color(0.55, 0.57, 0.6))


## A skylight filling a roof hole at `center` (unmirrored; `size` is x by z;
## center.y = the floor of the storey it lights, so the glass sits one storey up).
func _add_skylight(id: String, n: String, center: Vector3, size: Vector2) -> StaticBody3D:
	return _add_scripted_obstacle(Skylight.new(), id, n, Vector3(center.x, center.y + ROOF_Y - 0.08, center.z),
		Vector3(size.x, 0.12, size.y), Color(0.6, 0.8, 0.95, 0.55))


## A thin wall the thermal drill cuts through, at floor point `at`, `width` wide.
## The navmesh is baked as if it's shut: guards never path through it.
func _add_drill_wall(id: String, n: String, at: Vector3, along_x: bool, width := 2.0) -> StaticBody3D:
	var size := Vector3(width, WALL_H, WALL_T) if along_x else Vector3(WALL_T, WALL_H, width)
	_nav_block(at, Vector2(size.x, size.z))
	return _add_scripted_obstacle(DrillWall.new(), id, n, Vector3(at.x, at.y + WALL_H / 2.0, at.z), size, Color(0.55, 0.5, 0.46))


## Keep the navmesh off a floor rectangle (centre `at`, unmirrored; `size` x by z)
## without anything solid there: a baked NavigationObstacle3D.
func _nav_block(at: Vector3, size: Vector2) -> void:
	var o := NavigationObstacle3D.new()
	o.name = "NavBlock"
	o.position = _m(Vector3(at.x, at.y, at.z))
	var hx := size.x / 2.0 + 0.1
	var hz := size.y / 2.0 + 0.1
	o.vertices = PackedVector3Array([Vector3(-hx, 0, -hz), Vector3(hx, 0, -hz), Vector3(hx, 0, hz), Vector3(-hx, 0, hz)])
	o.height = WALL_H
	o.affect_navigation_mesh = true
	o.carve_navigation_mesh = true
	o.avoidance_enabled = false
	_nav.add_child(o, true)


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
