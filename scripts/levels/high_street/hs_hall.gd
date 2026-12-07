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
const COUNTER_WALL_Z := -14.0  # #847: under the mezzanine's north walk (it was -12, 2 m under the atrium)
const COUNTER_DEPTH := 0.66
const COUNTER_TOP := 1.06
const SCREEN_TOP := 2.42
const SCREEN_DEPTH := 0.3
## A window is 2 m; a pier flanks the staff gate.
const WINDOW_W := 2.0
const GATE_PIER_W := 0.6
## The grand stair's balustrades stand this far either side of its centre line.
const RAIL_OFF := 1.61
## The stair's closed base (#847): a solid stone plinth under the flight, so its underside (a flat green
## sheet seen from the hall) is not seen and nobody walks into the low wedge under it. Its sides stand this
## far either side of the centre line (inside the model's stringers, 1.66), from this far up the flight (the
## model's underside meets the floor about a metre up it), its top this far under the model's underside
## (which rises SLOPE per metre from UNDER_AT up the flight).
const BASE_HALF := 1.5
const BASE_FROM := 1.0
const BASE_GAP := 0.1
const UNDER_SLOPE := 0.336
const UNDER_AT := 0.15
const C_STONE := Color(0.84, 0.81, 0.74)
## The columns under the mezzanine's walks where they overhang the hall (#847): plan centres, each just in
## from the atrium's edge on the walk's side, so the walk reads as held up; none on the front door's axis
## (x -5) or in the bay before the glass door. Floor to the hall's ceiling.
const COLUMNS: Array[Vector2] = [Vector2(-16.25, -3.75), Vector2(-10.5, -3.75), Vector2(0.5, -3.75), Vector2(6.25, -3.75),
	Vector2(6.25, -9.0), Vector2(6.25, -14.25)]
const COLUMN_W := 0.5

static var last_counts := {}


static func build(lvl: HighStreetLevel) -> void:
	_lantern(lvl)
	var rails := _grand_stair(lvl)
	var base := _stair_base(lvl)
	var columns := _columns(lvl)
	var windows := _counter(lvl)
	_glass_door(lvl)
	last_counts = {"rails": rails, "windows": windows, "base": base != null, "columns": columns}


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


## The stair's closed base, as plan points (unmirrored): the wedge under the flight from where the model's
## underside leaves the floor to its top, [front left, front right, back left, back right, back top left,
## back top right] (left/right: either side of the centre line). Pure.
static func base_points() -> Array[Vector3]:
	var s := _stair_spec()
	var low: Vector3 = s.low
	var high: Vector3 = s.high
	var run := Vector2(high.x - low.x, high.z - low.z)
	var dir := run.normalized()
	var side := Vector2(-dir.y, dir.x) * BASE_HALF
	var d0 := maxf(BASE_FROM, (UNDER_AT + BASE_GAP) / UNDER_SLOPE)
	var top := UNDER_SLOPE * run.length() - UNDER_AT - BASE_GAP
	var f := Vector2(low.x, low.z) + dir * d0
	var b := Vector2(high.x, high.z)
	var out: Array[Vector3] = []
	for p: Vector2 in [f - side, f + side, b - side, b + side]:
		out.append(Vector3(p.x, 0.0, p.y))
	for p: Vector2 in [b - side, b + side]:
		out.append(Vector3(p.x, top, p.y))
	return out


## The base: its collider on the navmesh's parent (the navmesh keeps off it), its look on the level (a prop
## to the clip audit). Returns the look.
static func _stair_base(lvl: HighStreetLevel) -> MeshInstance3D:
	if _stair_spec().is_empty():
		return null
	var pts: Array[Vector3] = []
	for p in base_points():
		pts.append(lvl._m(p))
	var body := StaticBody3D.new()
	body.name = "StairBaseSolid"
	var shape := CollisionShape3D.new()
	var hull := ConvexPolygonShape3D.new()
	hull.points = PackedVector3Array(pts)
	shape.shape = hull
	body.add_child(shape)
	lvl._nav.add_child(body, true)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# The top (under the flight), the two sides, the back (under the landing). Both faces drawn: a mirror flips the winding.
	for tri: Array in [[0, 1, 5], [0, 5, 4], [0, 2, 4], [1, 3, 5], [2, 3, 5], [2, 5, 4]]:
		for i: int in tri:
			st.add_vertex(pts[i])
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.name = "HallStairBase"
	mi.mesh = st.commit()
	var mat := StandardMaterial3D.new()
	mat.albedo_color = C_STONE
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mi.material_override = mat
	lvl.add_child(mi, true)
	return mi


## The columns under the mezzanine's overhanging walks, floor to the hall's ceiling: a collider each on the
## navmesh's parent, the look on the level (props to the clip audit). Returns how many.
static func _columns(lvl: HighStreetLevel) -> int:
	var h := Level.WALL_H
	var size := Vector3(COLUMN_W, h, COLUMN_W)
	for c: Vector2 in COLUMNS:
		var at := lvl._m(Vector3(c.x, h / 2.0, c.y))
		_solid(lvl, "HallColumnSolid", Transform3D(Basis.IDENTITY, at), size)
		var mi := MeshInstance3D.new()
		mi.name = "HallColumn"
		var bm := BoxMesh.new()
		bm.size = size
		bm.material = lvl._mat(C_STONE)
		mi.mesh = bm
		mi.position = at
		lvl.add_child(mi, true)
	return COLUMNS.size()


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
