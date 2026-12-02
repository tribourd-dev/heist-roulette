class_name DispatchVan
extends StaticBody3D
## The crew's van on every target (#395): the Pigeon Parcel dispatch van, a
## walk-in box van with an open rear. Built in code from the owner-supplied pack
## (made with ChatGPT, 2026-12-02; docs/ASSET_MANIFEST.md).
##
## Local origin: the middle of the open rear on the ground; the cab is +Z. Level
## parks it at (0, 0, REAR_Z), behind the green zone, unmirrored (the street is
## symmetric, and the rack stays on the cargo's west wall, right of the crew
## walking in from the building).
##
## Only the shell is solid: the side walls, the bulkhead and the cab, the roof
## out of reach. The cargo floor is a visual plate 8 cm high (steps at walking
## height stay visual, arch.gd), so players, guards and the navmesh walk in on
## the street. heist.gd puts the tool rack's cabinet, the tools, the brief board,
## the job board and the tier sign inside; planning.gd the hired-help signs;
## saboteur_levers.gd the hood at the front.
##
## Draw calls: every untextured piece is one vertex-coloured mesh ("Trim"), the
## jade paint another ("Body", recoloured by paint()), the lamps a third; each
## texture is one more. Eight in all, against ~70 boxes drawn one by one.

const JADE := Color("#235347")
const IVORY := Color("#e7dcc0")
const GOLD := Color("#d69c4e")
const IRON := Color("#303f3e")
const DARK := Color("#20292a")
const GLASS := Color("#415957")
const TAIL := Color("#bf552e")
const LAMP := Color("#ffd991")
const STRIP := Color("#ffe9b3")
const CARDBOARD := Color("#bf955f")
const PIGEON := Color("#8a9096")
const PIGEON_NECK := Color("#4f7d6e")
const BEAK := Color("#e0a040")

## Where Level parks the open rear (world z, x 0). The old van's door was here.
const REAR_Z := 7.45
## The van's ground footprint in its own space (x, z): wheels and bumper included.
const FOOTPRINT := Rect2(-2.26, -0.12, 4.52, 8.08)
## The bulkhead's face toward the cargo (local z): the brief and job boards hang on it.
const BULKHEAD_Z := 5.97
## The inside faces of the side walls (local x): the cargo is 4 m wide.
const INNER_X := 1.98
## The tool rack's cabinet against the west wall (local x, z; heist.gd's
## rack_rect() in world space) and its height. The van carries a collider for it
## so the navmesh, baked before heist.gd builds the rack, leaves it out.
const CABINET := Rect2(-INNER_X, 0.425, 0.46, 5.39)
const CABINET_TOP := 0.38
## The textures (assets/textures/shared/, owner-supplied pack).
const TEX := "res://assets/textures/shared/dispatch_van_%s.jpg"

var _paint: MeshInstance3D
var _colours := {}  # Color -> Arch.Buf: the Trim mesh, one buffer per colour
var _paint_buf := Arch.Buf.new(false)
var _glow_buf := {}  # Color -> Arch.Buf: lamps (emissive)
var _panels := {}  # texture id -> [[centre, size, yaw], ...]


## The footprint in world space, parked at REAR_Z (for the layout checks).
static func world_footprint() -> Rect2:
	return Rect2(FOOTPRINT.position + Vector2(0, REAR_Z), FOOTPRINT.size)


## Built at once (not in _ready): Level bakes the navmesh before it enters the tree.
func _init() -> void:
	_build()


func _build() -> void:
	# The shell: floor plate, roof, bulkhead, side walls (solid where it matters).
	_trim(Vector3(0, 0.04, 3.0), Vector3(4.0, 0.08, 6.0), IRON)
	_trim(Vector3(0, 2.96, 3.18), Vector3(4.32, 0.17, 6.6), IVORY)
	_solid(Vector3(0, 2.96, 3.18), Vector3(4.32, 0.17, 6.6))
	_painted(Vector3(0, 1.49, 6.19), Vector3(4.14, 2.95, 0.15))
	_solid(Vector3(0, 1.49, 6.19), Vector3(4.14, 2.95, 0.15))
	for side in [-1.0, 1.0]:
		_painted(Vector3(side * 2.07, 1.46, 3.1), Vector3(0.14, 2.88, 6.2))
		# Out to the wheels, so nobody walks into a tyre.
		_solid(Vector3(side * 2.125, 1.46, 3.1), Vector3(0.25, 2.88, 6.2))
		_trim(Vector3(side * 1.99, 1.45, 3.1), Vector3(0.02, 2.65, 6.12), IVORY)
		for y in [0.34, 2.72]:
			_trim(Vector3(side * 2.15, y, 3.1), Vector3(0.035, 0.07, 6.18), GOLD)
		_panel("livery", Vector3(side * 2.15, 1.56, 3.12), Vector2(5.62, 1.75), side * PI / 2.0)
		_glow(Vector3(side * 2.08, 2.12, -0.05), Vector3(0.12, 0.26, 0.045), TAIL)
		# The rear corner posts: a gold edge round the open back.
		_trim(Vector3(side * 2.07, 1.46, -0.02), Vector3(0.16, 2.88, 0.05), GOLD)
		for z in [1.08, 5.43]:
			_wheel(Vector3(side * 2.13, 0.47, z), side)
	_trim(Vector3(0, 2.86, -0.02), Vector3(4.3, 0.12, 0.05), GOLD)
	_trim(Vector3(0, 0.1, -0.04), Vector3(4.1, 0.2, 0.09), IRON)  # the rear sill
	# The cab beyond the bulkhead: bonnet, windscreen, cab roof, bumper, lamps.
	_painted(Vector3(0, 0.81, 7.0), Vector3(3.92, 1.35, 1.65))
	_trim(Vector3(0, 1.88, 6.84), Vector3(3.72, 1.08, 1.30), GLASS)
	_trim(Vector3(0, 2.46, 6.95), Vector3(3.89, 0.13, 1.3), IVORY)  # behind the bulkhead's face
	_trim(Vector3(0, 0.39, 7.87), Vector3(4.04, 0.22, 0.16), IRON)
	_solid(Vector3(0, 1.25, 7.0), Vector3(3.92, 2.5, 1.9))
	for x in [-1.55, 1.55]:
		_glow(Vector3(x, 1.03, 7.84), Vector3(0.52, 0.27, 0.06), LAMP)
	# Inside: roof ribs, light strips, the dispatch board's frame on the bulkhead.
	for z in [0.42, 2.02, 3.62, 5.22]:
		_trim(Vector3(0, 2.83, z), Vector3(3.98, 0.07, 0.09), IRON)
	for x in [-1.1, 1.1]:
		_glow(Vector3(x, 2.815, 3.04), Vector3(0.105, 0.07, 4.92), STRIP)
	_trim(Vector3(0, 1.57, 6.065), Vector3(3.51, 2.18, 0.09), GOLD)
	_trim(Vector3(0, 1.57, 6.008), Vector3(3.43, 2.10, 0.05), DARK)
	_panel("header", Vector3(0, 2.40, BULKHEAD_Z), Vector2(3.32, 0.49), PI)
	# The left wall: the equipment pegboard and its sign (the tools: heist.gd).
	_solid(Vector3(CABINET.get_center().x, CABINET_TOP / 2.0, CABINET.get_center().y), Vector3(CABINET.size.x, CABINET_TOP, CABINET.size.y))
	# Low enough that the top row (on its shelf) is within a floor's reach (Storey.SAME_FLOOR).
	_panel("toolboard", Vector3(-1.972, 1.22, 3.12), Vector2(5.39, 1.95), PI / 2.0)
	_panel("rack", Vector3(-1.965, 2.63, 3.12), Vector2(3.25, 0.49), PI / 2.0)
	# The right wall: the crew radio (start the job) over its set, a parcel stack.
	_panel("radio", Vector3(1.975, 1.97, 4.93), Vector2(1.48, 0.31), -PI / 2.0)
	_trim(Vector3(1.84, 1.39, 4.93), Vector3(0.27, 0.54, 0.93), IRON)
	for z in [4.72, 4.81, 4.9, 4.99]:
		_trim(Vector3(1.695, 1.38, z), Vector3(0.021, 0.27, 0.036), DARK)
	_trim(Vector3(1.68, 1.46, 5.17), Vector3(0.045, 0.10, 0.13), GOLD)
	_trim(Vector3(1.66, 0.24, 3.75), Vector3(0.55, 0.4, 0.6), CARDBOARD)
	_trim(Vector3(1.7, 0.6, 3.8), Vector3(0.42, 0.32, 0.46), CARDBOARD)
	_trim(Vector3(1.7, 0.761, 3.8), Vector3(0.42, 0.014, 0.08), IVORY)
	# A pigeon on the roof, keeping an eye on the job (the company's mascot).
	_pigeon(Vector3(1.15, 3.045, 5.55))
	_emit()
	var light := OmniLight3D.new()
	light.name = "CargoLight"
	light.position = Vector3(0, 2.58, 3.15)
	light.light_color = Color("#ffe5be")
	light.light_energy = 1.15
	light.omni_range = 5.0
	light.distance_fade_enabled = true
	light.distance_fade_begin = 30.0
	light.distance_fade_length = 10.0
	add_child(light)


## Recolour the body (#78: the host's equipped van colour). The trim keeps its own.
func paint(color: Color) -> void:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = 0.6
	_paint.material_override = m


## The painted body's mesh (tests, paint()).
func paint_mesh() -> MeshInstance3D:
	return _paint


func _buf(table: Dictionary, color: Color) -> Arch.Buf:
	if not table.has(color):
		table[color] = Arch.Buf.new(false)
	return table[color]


func _trim(at: Vector3, size: Vector3, color: Color) -> void:
	_buf(_colours, color).box(at, size)


func _glow(at: Vector3, size: Vector3, color: Color) -> void:
	_buf(_glow_buf, color).box(at, size)


func _painted(at: Vector3, size: Vector3) -> void:
	_paint_buf.box(at, size)


func _solid(at: Vector3, size: Vector3) -> void:
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	col.shape = shape
	col.position = at
	add_child(col)


## A wheel on the `side` (-1 left, 1 right): tyre and a gold hub, axle along x.
func _wheel(at: Vector3, side: float) -> void:
	var tyre := _buf(_colours, DARK)
	var hub := _buf(_colours, GOLD)
	_axle_cylinder(tyre, at - Vector3(0.115, 0, 0), 0.47, 0.23, 16)
	_axle_cylinder(hub, Vector3(at.x + side * 0.12, at.y, at.z) - Vector3(0.0175, 0, 0), 0.23, 0.035, 10)


## A cylinder lying along +x from `start` (Buf.cylinder stands along y: rotate it).
func _axle_cylinder(b: Arch.Buf, start: Vector3, r: float, length: float, sides: int) -> void:
	var tmp := Arch.Buf.new(false)
	tmp.cylinder(Vector3.ZERO, r, r, length, sides, true, true)
	var turn := Basis(Vector3(0, 0, 1), -PI / 2.0)  # y -> x
	for i in tmp.verts.size():
		b.verts.append(start + turn * tmp.verts[i])
		b.norms.append(turn * tmp.norms[i])


func _pigeon(at: Vector3) -> void:
	_trim(at + Vector3(0, 0.13, 0), Vector3(0.2, 0.18, 0.34), PIGEON)  # body
	_trim(at + Vector3(0, 0.15, -0.21), Vector3(0.12, 0.08, 0.14), PIGEON)  # tail
	_trim(at + Vector3(0, 0.27, 0.13), Vector3(0.13, 0.13, 0.13), PIGEON_NECK)  # head
	_trim(at + Vector3(0, 0.26, 0.23), Vector3(0.04, 0.035, 0.08), BEAK)
	for x in [-0.066, 0.066]:
		_trim(at + Vector3(x, 0.3, 0.16), Vector3(0.01, 0.035, 0.035), DARK)  # eyes
		_trim(at + Vector3(x * 0.6, 0.02, 0.04), Vector3(0.025, 0.04, 0.025), BEAK)  # feet


func _panel(id: String, at: Vector3, size: Vector2, yaw: float) -> void:
	if not _panels.has(id):
		_panels[id] = []
	_panels[id].append([at, size, yaw])


## The meshes: Trim (vertex colours), Body (the paint), Lamps, one per texture.
func _emit() -> void:
	var trim := MeshInstance3D.new()
	trim.name = "Trim"
	trim.mesh = _coloured_mesh(_colours, false)
	add_child(trim)
	var lamps := MeshInstance3D.new()
	lamps.name = "Lamps"
	lamps.mesh = _coloured_mesh(_glow_buf, true)
	lamps.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(lamps)
	var body := StandardMaterial3D.new()
	body.albedo_color = JADE
	body.roughness = 0.6
	_paint = MeshInstance3D.new()
	_paint.name = "Body"
	_paint.mesh = _paint_buf.to_mesh(body)
	add_child(_paint)
	for id: String in _panels:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for p: Array in _panels[id]:
			_quad_into(st, p[0], p[1], p[2])
		var m := StandardMaterial3D.new()
		m.albedo_texture = load(TEX % id)
		m.roughness = 0.8
		st.set_material(m)
		var mi := MeshInstance3D.new()
		mi.name = "Panel_" + id
		mi.mesh = st.commit()
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)


## A textured quad facing +Z turned by `yaw`, at `at` (the image reads upright from the front).
func _quad_into(st: SurfaceTool, at: Vector3, size: Vector2, yaw: float) -> void:
	var b := Basis(Vector3.UP, yaw)
	var right := b * Vector3(size.x / 2.0, 0, 0)
	var up := Vector3(0, size.y / 2.0, 0)
	var n := b * Vector3.BACK
	var corners := [at - right + up, at + right + up, at + right - up, at - right - up]
	var uvs := [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]
	# Clockwise seen from the front: 0-1-2, 0-2-3.
	for k in [0, 1, 2, 0, 2, 3]:
		st.set_normal(n)
		st.set_uv(uvs[k])
		st.add_vertex(corners[k])


func _coloured_mesh(table: Dictionary, glow: bool) -> ArrayMesh:
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var cols := PackedColorArray()
	for c: Color in table:
		var b: Arch.Buf = table[c]
		verts.append_array(b.verts)
		norms.append_array(b.norms)
		for i in b.verts.size():
			cols.append(c)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_COLOR] = cols
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mat.roughness = 0.7
	if glow:
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED  # lamps: full bright
	m.surface_set_material(0, mat)
	return m
