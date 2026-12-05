class_name HSHall
extends RefCounted
## The High Street Branch's hall as the landmark (#618; spec section 5): the
## glass lantern over the atrium (seen from the street and from the hall floor),
## the grand stair in marble, brass and a green runner, the brass tellers'
## counter along the tellers' line and the glass door onto the antechamber, the
## vault stair in sight through it. The art is Blender's
## (tools/blender/build_high_street_hall.py -> assets/models/high_street/);
## this places it and adds the colliders it needs:
## - the lantern: the roof's slab is cut over the atrium (HighStreetLevel,
##   ROOF_HOLE) and one solid box, on the navmesh, stands where the lantern is,
##   so nobody falls in and the roof guard walks round it;
## - the grand stair: the ramp keeps its collider (its steel mesh goes); a
##   sloped rail along each balustrade and a post at each newel lamp;
## - the counter: solid along the wall's hall face, to the screen's top. The
##   wall behind it stays: the tellers' line is still a staff room behind a wall;
## - the glass door: the door's own swinging mesh takes the glass leaves.
##   Players see through it; guards' sight still stops at it, as before (a
##   shut door is a layer-1 body: DECISIONS.md, 2026-12-05).
## Every point is unmirrored and goes through the level's _m().

## The models (loaded, not preloaded: a checkout without them, an LFS pointer,
## keeps the greybox: the ramp's steel, the door's box; the colliders still go in).
const MODELS := "res://assets/models/high_street/"
const LANTERN := "hs_atrium_lantern"
const STAIR := "hs_grand_stair"
const COUNTER := "hs_tellers_counter"
const PIER := "hs_tellers_pier"
const DOOR := "hs_glass_door"
const DOOR_SURROUND := "hs_glass_door_surround"

## The atrium's hole in the roof (the ATR void's rect), and the lantern's box
## over it: the curb's 0.4 m round it, up to the ridge's finials.
const ROOF_HOLE := Rect2(-16, -14, 22, 10)
const LANTERN_CURB := 0.4
const LANTERN_H := 3.8
## The tellers' line's wall (z, the hall's side) and the counter's depth and height.
const COUNTER_WALL_Z := -12.0
const COUNTER_DEPTH := 0.66
const COUNTER_TOP := 1.06
const SCREEN_TOP := 2.42
const SCREEN_DEPTH := 0.3
## A window is 2 m; a pier flanks the staff gate.
const WINDOW_W := 2.0
const GATE_PIER_W := 0.6
## The grand stair's balustrades stand this far either side of its centre line.
const RAIL_OFF := 1.61

static var last_counts := {}


static func build(lvl: HighStreetLevel) -> void:
	_lantern(lvl)
	var rails := _grand_stair(lvl)
	var windows := _counter(lvl)
	_glass_door(lvl)
	last_counts = {"rails": rails, "windows": windows}


## The roof's hole over the atrium, for the roof slab (k 2). Pure.
static func roof_holes() -> Array[Rect2]:
	return [ROOF_HOLE]


## A model by file name, or null when it isn't there (or is an LFS pointer).
static func scene(file: String) -> PackedScene:
	var path := MODELS + file + ".glb"
	return load(path) as PackedScene if ResourceLoader.exists(path) else null


## The model `file` placed under `parent` (default the level), or null without it.
static func _model(lvl: Level, file: String, n: String, parent: Node = null) -> Node3D:
	var packed := scene(file)
	if packed == null:
		return null
	var inst := packed.instantiate() as Node3D
	inst.name = n
	(parent if parent != null else lvl).add_child(inst, true)
	_no_glass_shadows(inst)
	return inst


## Glass is see-through: it doesn't cast shadows (the Blender script names every pane "Glass...").
static func _no_glass_shadows(root: Node) -> void:
	for mi: MeshInstance3D in root.find_children("Glass*", "MeshInstance3D", true, false):
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## A collider only (the art is the model's), under the navmesh's parent.
static func _solid(lvl: Level, n: String, xform: Transform3D, size: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = n
	body.transform = xform
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.add_child(shape)
	lvl._nav.add_child(body, true)
	return body


# --- The atrium's lantern ----------------------------------------------------------------------

static func _lantern(lvl: HighStreetLevel) -> void:
	var c := ROOF_HOLE.get_center()
	var roof := Storey.y(2)
	var m := _model(lvl, LANTERN, "AtriumLantern")
	if m != null:
		m.position = lvl._m(Vector3(c.x, roof, c.y))
	var size := Vector3(ROOF_HOLE.size.x + LANTERN_CURB * 2.0, LANTERN_H + 0.2, ROOF_HOLE.size.y + LANTERN_CURB * 2.0)
	_solid(lvl, "AtriumLanternSolid", Transform3D(Basis.IDENTITY, lvl._m(Vector3(c.x, roof - 0.2 + size.y / 2.0, c.y))), size)


# --- The grand stair ---------------------------------------------------------------------------

static func _stair_spec() -> Dictionary:
	for s: Dictionary in HSLinks.STAIRS:
		if s.id == "GrandStair":
			return s
	return {}


## The stair's model on the flight, its ramp's steel mesh gone, rails and newels solid.
## Returns the rails made.
static func _grand_stair(lvl: HighStreetLevel) -> int:
	var s := _stair_spec()
	var ramp := lvl._nav.get_node_or_null("GrandStair")
	if s.is_empty() or ramp == null:
		return 0
	var low := lvl._m(s.low)
	var high := lvl._m(s.high)
	var flat := Vector3(high.x - low.x, 0, high.z - low.z).normalized()
	var m := _model(lvl, STAIR, "GrandStairArt")
	if m != null:
		m.transform = Transform3D(Basis.looking_at(flat, Vector3.UP), low)
		for c in ramp.get_children():
			if c is MeshInstance3D:
				ramp.remove_child(c)
				c.free()
	# A rail along each balustrade: from the stringer's foot to the handrail, along the slope.
	var along := (high - low).normalized()
	var basis := Basis.looking_at(along, Vector3.UP)
	var side := flat.cross(Vector3.UP).normalized()
	var length := low.distance_to(high)
	var rails := 0
	for sgn in [-1.0, 1.0]:
		var mid := (low + high) / 2.0 + side * RAIL_OFF * float(sgn) + basis.y * 0.4
		_solid(lvl, "GrandStairRail", Transform3D(basis, mid), Vector3(0.25, 1.4, length + 0.4))
		_solid(lvl, "GrandStairNewel", Transform3D(Basis.IDENTITY, low - flat * 0.35 + side * RAIL_OFF * float(sgn) + Vector3(0, 0.6, 0)),
			Vector3(0.44, 1.2, 0.44))
		rails += 1
	return rails


# --- The tellers' counter ----------------------------------------------------------------------

## The counter's runs along the wall's hall face, either side of the staff gate:
## [x0, x1] (unmirrored), the gate's side first in each. Pure.
static func counter_runs() -> Array:
	var gate: Array = []
	for d: Array in HSRooms.DOORS:
		if int(d[0]) == 0 and d[1] == "HAL" and d[2] == "TLR":
			gate = d
	var tlr: Rect2 = HSRooms.room("TLR").rects[0]
	var t := Level.WALL_T / 2.0
	if gate.is_empty():
		return [[tlr.position.x + t, tlr.end.x + t]]
	var span := HSShell.door_span(gate)
	var g0 := float(span[0])
	var g1 := g0 + float(span[1])
	return [[g0, tlr.position.x + t], [g1, tlr.end.x + t]]


## The pieces of a run: [kind ("pier" or "window"), centre x, width], gate pier first. Pure.
static func counter_pieces(run: Array) -> Array:
	var a := float(run[0])
	var b := float(run[1])
	var dir := signf(b - a)
	var out: Array = [["pier", a + dir * GATE_PIER_W / 2.0, GATE_PIER_W]]
	var x := a + dir * GATE_PIER_W
	var rest := absf(b - x)
	var n := floori(rest / WINDOW_W)
	for i in n:
		out.append(["window", x + dir * WINDOW_W / 2.0, WINDOW_W])
		x += dir * WINDOW_W
	var left := absf(b - x)
	if left > 0.05:
		out.append(["pier", x + dir * left / 2.0, left])
	return out


static func _counter(lvl: HighStreetLevel) -> int:
	var face := COUNTER_WALL_Z + Level.WALL_T / 2.0
	var windows := 0
	for run: Array in counter_runs():
		for p: Array in counter_pieces(run):
			if p[0] == "window":
				windows += 1
			var m := _model(lvl, COUNTER if p[0] == "window" else PIER, "TellersCounter" if p[0] == "window" else "TellersPier")
			if m == null:
				continue
			var scale := Vector3(float(p[2]) if p[0] == "pier" else 1.0, 1, 1)
			m.transform = Transform3D(Basis.from_scale(scale), lvl._m(Vector3(float(p[1]), 0, face)))
		var x0 := minf(float(run[0]), float(run[1]))
		var w := absf(float(run[1]) - float(run[0]))
		_solid(lvl, "TellersCounterSolid", Transform3D(Basis.IDENTITY, lvl._m(Vector3(x0 + w / 2.0, COUNTER_TOP / 2.0, face + COUNTER_DEPTH / 2.0))),
			Vector3(w, COUNTER_TOP, COUNTER_DEPTH))
		_solid(lvl, "TellersScreenSolid", Transform3D(Basis.IDENTITY, lvl._m(Vector3(x0 + w / 2.0, (COUNTER_TOP + SCREEN_TOP) / 2.0, face + SCREEN_DEPTH / 2.0))),
			Vector3(w, SCREEN_TOP - COUNTER_TOP, SCREEN_DEPTH))
	return windows


# --- The glass door ----------------------------------------------------------------------------

static func _glass_door(lvl: HighStreetLevel) -> void:
	var spot := HSLayers.door_at("HAL", "ANT")
	if spot.is_empty():
		return
	var yaw := 0.0 if spot[1] == "x" else PI / 2.0
	var surround := _model(lvl, DOOR_SURROUND, "GlassDoorSurround")
	if surround != null:
		surround.transform = Transform3D(Basis(Vector3.UP, yaw), lvl._m(spot[0]))
	var door := lvl.obstacles.get("glass_door") as Node3D
	var mesh := door.get_node_or_null("Mesh") as MeshInstance3D if door != null else null
	if mesh == null or scene(DOOR) == null:
		return
	mesh.mesh = null  # the leaves are the model's; the node still swings and hides with the door
	var leaves := _model(lvl, DOOR, "GlassLeaves", mesh)
	leaves.basis = Basis(Vector3.UP, yaw)
