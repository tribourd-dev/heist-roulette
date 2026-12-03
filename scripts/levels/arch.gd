class_name Arch
extends RefCounted
## Architecture kit (#259 follow-up): static helpers that give a level's
## buildings character beyond axis-aligned boxes: angled and curved walls,
## columns, arches, pitched roofs and domes, facade dressing, street furniture,
## floor patterns, wall colour zones, and a static batcher that merges the
## level's visual-only meshes so draw calls fall. See docs/ARCHITECTURE.md
## ("Architecture kit") for how to use it.
##
## Conventions (the same as Level's own helpers):
## - Every point is unmirrored level space; the kit mirrors it (Level._m) on odd
##   seeds, geometry included. A "floor point" has y = the floor it stands on.
## - `out` is a wall's outward normal (unmirrored, horizontal): dressing sits on
##   the wall's face on that side, WALL_T / 2 from the wall's centre line.
## - Solid pieces are StaticBody3D on layer 1 under the level's navmesh region,
##   so players, guards, ApproachCheck and the navmesh all see them. Everything
##   else is visual only: no collision, nothing on the navmesh.
## - Visual-only pieces above 2.75 m are out of a jumping player's reach (2.7 m:
##   player.gd JUMP_VELOCITY 6, GRAVITY 20, a 1.8 m capsule). Visual pieces at
##   walking height are thin (kerbs, steps of at most 0.12 m, wall dressing a few
##   centimetres proud of a face).
## - Edges between public and private ground, or at a fall off the map, must be
##   at least EDGE_MIN high (a running jump clears a 1.0 m rail): fence() and
##   hedge() default to 1.3 m.

## A barrier lower than this can be jumped (a running jump clears 1.0 m).
const EDGE_MIN := Level.EDGE_H
## Static batching: meshes are merged per material within cells this wide (m),
## so frustum culling still works across a big map.
const BATCH_CELL := 16.0

## Small palettes per kind of building: a level picks one and varies from it.
const PALETTES := {
	"bank": {
		"stone": Color(0.80, 0.76, 0.68), "stone_dark": Color(0.56, 0.53, 0.48), "trim": Color(0.90, 0.87, 0.80),
		"roof": Color(0.33, 0.47, 0.44), "glass": Color(0.16, 0.22, 0.28), "frame": Color(0.17, 0.19, 0.18),
		"marble_a": Color(0.82, 0.79, 0.72), "marble_b": Color(0.32, 0.35, 0.33), "border": Color(0.38, 0.16, 0.12),
		"wood": Color(0.32, 0.19, 0.11), "cream": Color(0.90, 0.81, 0.63), "brass": Color(0.78, 0.62, 0.28),
	},
	"street": {
		"pavement": Color(0.52, 0.52, 0.50), "kerb": Color(0.66, 0.65, 0.62), "line": Color(0.92, 0.9, 0.82),
		"iron": Color(0.12, 0.13, 0.13), "lamp": Color(1.0, 0.88, 0.62), "trunk": Color(0.30, 0.22, 0.15),
		"leaf": Color(0.24, 0.42, 0.20), "soil": Color(0.20, 0.15, 0.11), "bench": Color(0.42, 0.28, 0.16),
	},
	"industrial": {
		"brick": Color(0.52, 0.28, 0.22), "steel": Color(0.36, 0.39, 0.42), "roof": Color(0.30, 0.31, 0.33),
		"glass": Color(0.30, 0.40, 0.45), "concrete": Color(0.46, 0.46, 0.44), "hazard": Color(0.85, 0.68, 0.12),
	},
	"luxury": {
		"plaster": Color(0.92, 0.89, 0.84), "gold": Color(0.85, 0.68, 0.30), "velvet": Color(0.45, 0.08, 0.14),
		"marble_a": Color(0.92, 0.91, 0.88), "marble_b": Color(0.12, 0.12, 0.14), "wood": Color(0.25, 0.14, 0.09),
		"roof": Color(0.22, 0.24, 0.30), "glass": Color(0.20, 0.26, 0.34),
	},
}

static var _mats := {}


# --- Materials -------------------------------------------------------------------

## A shared opaque material: same arguments, same material (the batcher merges
## by material). Roughness varies the look between zones: polished stone and
## glass low, plaster and brick high.
static func mat(color: Color, roughness := 0.85, metallic := 0.0, emission := 0.0) -> StandardMaterial3D:
	var key := "%s|%.2f|%.2f|%.2f" % [color.to_html(), roughness, metallic, emission]
	if not _mats.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_color = color
		m.roughness = roughness
		m.metallic = metallic
		if color.a < 1.0:
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		if emission > 0.0:
			m.emission_enabled = true
			m.emission = color
			m.emission_energy_multiplier = emission
		_mats[key] = m
	return _mats[key]


## Glossy dark glass. Opaque on purpose: it batches, and real see-through glass
## would need interiors behind every window.
static func glass(color: Color) -> StandardMaterial3D:
	return mat(color, 0.06, 0.55)


## A palette by name (PALETTES), or {} if there's none.
static func palette(palette_name: String) -> Dictionary:
	return PALETTES.get(palette_name, {})


# --- Mesh building ------------------------------------------------------------------

## Triangles in level space. Points go in unmirrored; the buffer mirrors them
## (and keeps every face pointing the way it was meant to) on a mirrored layout.
class Buf:
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var mirror := false

	func _init(mirrored := false) -> void:
		mirror = mirrored

	func _p(v: Vector3) -> Vector3:
		return Vector3(-v.x, v.y, v.z) if mirror else v

	func is_empty() -> bool:
		return verts.is_empty()

	## A triangle facing `n` (flat-shaded), or smooth with corner normals na, nb, nc.
	func tri(a: Vector3, b: Vector3, c: Vector3, n: Vector3, na := Vector3.ZERO, nb := Vector3.ZERO, nc := Vector3.ZERO) -> void:
		var pa := _p(a)
		var pb := _p(b)
		var pc := _p(c)
		var hint := _p(n)
		var face := (pb - pa).cross(pc - pa)
		if face.length_squared() < 1e-12:
			return
		var flat := face.normalized()
		if flat.dot(hint) < 0.0:
			flat = -flat
		var smooth := na != Vector3.ZERO
		var ma := _p(na).normalized() if smooth else flat
		var mb := _p(nb).normalized() if smooth else flat
		var mc := _p(nc).normalized() if smooth else flat
		# Godot draws faces whose corners run clockwise seen from the front.
		if face.dot(hint) > 0.0:
			var t := pb
			pb = pc
			pc = t
			var tn := mb
			mb = mc
			mc = tn
		verts.append_array([pa, pb, pc])
		norms.append_array([ma, mb, mc])

	## A quad a-b-c-d (corners in order round it) facing `n`.
	func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, n: Vector3) -> void:
		tri(a, b, c, n)
		tri(a, c, d, n)

	## A box: centre, size, and an orientation (columns: along, up, across).
	func box(center: Vector3, size: Vector3, basis := Basis.IDENTITY) -> void:
		var h := [basis.x * size.x / 2.0, basis.y * size.y / 2.0, basis.z * size.z / 2.0]
		for axis in 3:
			var u: Vector3 = h[(axis + 1) % 3]
			var v: Vector3 = h[(axis + 2) % 3]
			for s in [-1.0, 1.0]:
				var f: Vector3 = center + h[axis] * s
				quad(f - u - v, f + u - v, f + u + v, f - u + v, h[axis] * s)

	## A (tapered) cylinder standing on `base`: radius r0 at the bottom, r1 at the top.
	func cylinder(base: Vector3, r0: float, r1: float, height: float, sides: int, cap_top := true, cap_bottom := false) -> void:
		var smooth := sides > 8
		var slope := (r0 - r1) / maxf(height, 0.001)
		var top := base + Vector3(0, height, 0)
		for i in sides:
			var a0 := TAU * i / sides
			var a1 := TAU * (i + 1) / sides
			var d0 := Vector3(cos(a0), 0, sin(a0))
			var d1 := Vector3(cos(a1), 0, sin(a1))
			var n0 := (d0 + Vector3(0, slope, 0)).normalized()
			var n1 := (d1 + Vector3(0, slope, 0)).normalized()
			var mid := (d0 + d1).normalized()
			var b0 := base + d0 * r0
			var b1 := base + d1 * r0
			var t0 := top + d0 * r1
			var t1 := top + d1 * r1
			if smooth:
				tri(b0, b1, t1, mid, n0, n1, n1)
				tri(b0, t1, t0, mid, n0, n1, n0)
			else:
				quad(b0, b1, t1, t0, mid)
			if cap_top and r1 > 0.0:
				tri(top, t0, t1, Vector3.UP)
			if cap_bottom:
				tri(base, b0, b1, Vector3.DOWN)

	## A dome (a half ellipsoid) on `base`: `radius` wide, `height` tall. `inner`
	## adds the inside faces (seen from under it).
	func dome(base: Vector3, radius: float, height: float, sides: int, rings: int, inner := false) -> void:
		for j in rings:
			var p0 := PI / 2.0 * j / rings
			var p1 := PI / 2.0 * (j + 1) / rings
			for i in sides:
				var a0 := TAU * i / sides
				var a1 := TAU * (i + 1) / sides
				var q := [_dp(base, radius, height, a0, p0), _dp(base, radius, height, a1, p0),
					_dp(base, radius, height, a1, p1), _dp(base, radius, height, a0, p1)]
				var n := [_dn(radius, height, a0, p0), _dn(radius, height, a1, p0), _dn(radius, height, a1, p1), _dn(radius, height, a0, p1)]
				var mid: Vector3 = (n[0] + n[2]).normalized()
				tri(q[0], q[1], q[2], mid, n[0], n[1], n[2])
				if j < rings - 1:
					tri(q[0], q[2], q[3], mid, n[0], n[2], n[3])
				if inner:
					tri(q[0], q[1], q[2], -mid, -n[0], -n[1], -n[2])
					if j < rings - 1:
						tri(q[0], q[2], q[3], -mid, -n[0], -n[2], -n[3])

	func _dp(base: Vector3, r: float, h: float, a: float, p: float) -> Vector3:
		return base + Vector3(cos(a) * cos(p) * r, sin(p) * h, sin(a) * cos(p) * r)

	func _dn(r: float, h: float, a: float, p: float) -> Vector3:
		var v := Vector3(cos(a) * cos(p) / r, sin(p) / h, sin(a) * cos(p) / r)
		return v.normalized()

	## A lumpy low-poly blob (a tree's canopy, a shrub): flat-shaded, jittered by `rng`.
	func blob(center: Vector3, radius: float, squash: float, rng: RandomNumberGenerator) -> void:
		var sides := 7
		var rings := 4
		var pts := []
		for j in rings + 1:
			var row := []
			var p := -PI / 2.0 + PI * j / rings
			for i in sides:
				var a := TAU * (i + 0.5 * (j % 2)) / sides
				var k := 1.0 if j == 0 or j == rings else rng.randf_range(0.82, 1.12)
				row.append(center + Vector3(cos(a) * cos(p) * radius * k, sin(p) * radius * squash, sin(a) * cos(p) * radius * k))
			pts.append(row)
		for j in rings:
			for i in sides:
				var a: Vector3 = pts[j][i]
				var b: Vector3 = pts[j][(i + 1) % sides]
				var c: Vector3 = pts[j + 1][(i + 1) % sides]
				var d: Vector3 = pts[j + 1][i]
				var mid := (a + b + c + d) / 4.0
				quad(a, b, c, d, mid - center)

	func to_mesh(material: Material) -> ArrayMesh:
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = verts
		arrays[Mesh.ARRAY_NORMAL] = norms
		var m := ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		m.surface_set_material(0, material)
		m.set_meta(ARRAYS_META, arrays)  # the batcher reads these, not the GPU's copy (surface_arrays)
		return m


## A mesh built here keeps the arrays it was made from under this meta, so the
## batcher (and GBSurfaces, GBShadows) needn't read them back from the GPU:
## ArrayMesh.surface_get_arrays on a rendering peer copies the buffers back from
## the renderer, which was half the Grand Bank's build time. drop_arrays() frees them.
const ARRAYS_META := &"arrays"


## Surface `s`'s arrays: the kept copy (ARRAYS_META) for surface 0 of a mesh
## built here, else Mesh.surface_get_arrays.
## A primitive (a BoxMesh, a CylinderMesh...) is read back once per shape and
## kept (_primitives); a plain box once at all, scaled to size.
static func surface_arrays(mesh: Mesh, s: int) -> Array:
	if s == 0 and mesh.has_meta(ARRAYS_META):
		return (mesh.get_meta(ARRAYS_META) as Array).duplicate()  # shallow: the caller may set slots
	if s == 0 and mesh is PrimitiveMesh and not (mesh as PrimitiveMesh).flip_faces and not (mesh as PrimitiveMesh).add_uv2:
		return _primitive_arrays(mesh as PrimitiveMesh)
	return mesh.surface_get_arrays(s)


## Each primitive shape's arrays, by _primitive_key().
static var _primitives := {}
const _PRIMITIVE_PROPS: Array[StringName] = [&"size", &"radius", &"top_radius", &"bottom_radius", &"height",
	&"radial_segments", &"rings", &"subdivide_width", &"subdivide_height", &"subdivide_depth", &"is_hemisphere",
	&"cap_top", &"cap_bottom", &"left_to_right", &"sections", &"section_length", &"section_rings",
	&"section_segments", &"inner_radius", &"outer_radius", &"ring_segments", &"orientation", &"center_offset",
	&"curve_step", &"text", &"font_size", &"depth", &"pixel_size"]


static func _primitive_arrays(mesh: PrimitiveMesh) -> Array:
	var box := mesh is BoxMesh and (mesh as BoxMesh).subdivide_width == 0 and (mesh as BoxMesh).subdivide_height == 0 			and (mesh as BoxMesh).subdivide_depth == 0
	var key := "box" if box else _primitive_key(mesh)
	if key == "" or mesh is TextMesh:
		return mesh.surface_get_arrays(0)
	if not _primitives.has(key):
		if box:
			var unit := BoxMesh.new()
			unit.size = Vector3.ONE
			_primitives[key] = unit.surface_get_arrays(0)
		else:
			_primitives[key] = mesh.surface_get_arrays(0)
	var arrays: Array = (_primitives[key] as Array).duplicate()
	if box:
		# A plain box's corners are its size times the unit box's; its normals
		# and triangles are the same (BoxMesh with no subdivisions).
		var size := (mesh as BoxMesh).size
		var unit_verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		arrays[Mesh.ARRAY_VERTEX] = Transform3D(Basis.from_scale(size), Vector3.ZERO) * unit_verts
	return arrays


static func _primitive_key(mesh: PrimitiveMesh) -> String:
	var parts := [mesh.get_class()]
	for p in _PRIMITIVE_PROPS:
		var v = mesh.get(p)
		if v != null:
			parts.append(v)
	return str(parts)


## Forgets the kept arrays (ARRAYS_META) of `level`'s direct children's meshes
## once nothing will merge them again.
static func drop_arrays(level: Node) -> void:
	for c in level.get_children():
		if c is MeshInstance3D and (c as MeshInstance3D).mesh != null and (c as MeshInstance3D).mesh.has_meta(ARRAYS_META):
			(c as MeshInstance3D).mesh.remove_meta(ARRAYS_META)


## A fresh buffer for `level` (mirrored like it).
static func buf(level: Level) -> Buf:
	return Buf.new(level.mirrored)


## The buffer for `material` in `parts` (material -> Buf), made on first use.
static func part(level: Level, parts: Dictionary, material: Material) -> Buf:
	if not parts.has(material):
		parts[material] = buf(level)
	return parts[material]


## One visual mesh node per material in `parts`, children of `parent` (default:
## the level). Returns the nodes made.
static func emit(level: Level, node_name: String, parts: Dictionary, shadow := true, parent: Node = null) -> Array[MeshInstance3D]:
	var out: Array[MeshInstance3D] = []
	for material: Material in parts:
		var b: Buf = parts[material]
		if b.is_empty():
			continue
		var mi := MeshInstance3D.new()
		mi.name = node_name
		mi.mesh = b.to_mesh(material)
		if not shadow:
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		(parent if parent != null else level).add_child(mi, true)
		out.append(mi)
	return out


## A solid body under the navmesh region, at `xform` (level space, already mirrored).
static func _solid(level: Level, node_name: String, xform: Transform3D, shape: Shape3D) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = node_name
	body.transform = xform
	var cs := CollisionShape3D.new()
	cs.shape = shape
	body.add_child(cs)
	level._nav.add_child(body, true)
	return body


## A unit vector along the floor from `a` to `b`, and the basis whose x runs
## along it and z points `out` (both unmirrored).
static func _face_basis(along: Vector3, out: Vector3) -> Basis:
	var x := Vector3(along.x, 0, along.z).normalized()
	var z := x.cross(Vector3.UP)
	if z.dot(out) < 0.0:
		x = -x
		z = -z
	return Basis(x, Vector3.UP, z)


## A collider's rotation (level space, mirrored) for a box whose x runs along
## `along` (unmirrored). Boxes are symmetric, so a rotation always does.
static func _solid_basis(level: Level, along: Vector3) -> Basis:
	var x := Vector3(-along.x if level.mirrored else along.x, 0, along.z).normalized()
	return Basis(x, Vector3.UP, x.cross(Vector3.UP))


## The direction along a wall whose outward normal is `out`.
static func _along(out: Vector3) -> Vector3:
	return Vector3(out.z, 0, -out.x).normalized()


# --- Walls, curves and columns ----------------------------------------------------------

## A straight wall between floor points `a` and `b` at any angle (its centre
## line; a.y is the floor). It overlaps its neighbours by `thick` / 2 at each end
## (like Level._wall_x), so joints with other walls leave no gap. Solid, on the
## navmesh; `ceiling` notes it for the building's ceiling (Level._note_wall:
## the ceiling covers the walls' bounding box).
static func wall(level: Level, a: Vector3, b: Vector3, color := Level.C_WALL, height := Level.WALL_H,
		thick := Level.WALL_T, ceiling := true, extend := -1.0, node_name := "Wall") -> StaticBody3D:  # i18n-ignore (node names)
	if extend < 0.0:
		extend = thick / 2.0
	var flat := Vector3(b.x - a.x, 0, b.z - a.z)
	var size := Vector3(flat.length() + 2.0 * extend, height, thick)
	var mid := (a + b) / 2.0
	var center := Vector3(mid.x, a.y + height / 2.0, mid.z)
	var pa := level._m(a)
	var pb := level._m(b)
	var dir := Vector3(pb.x - pa.x, 0, pb.z - pa.z).normalized()
	var basis := Basis(dir, Vector3.UP, dir.cross(Vector3.UP))
	var shape := BoxShape3D.new()
	shape.size = size
	var body := _solid(level, node_name, Transform3D(basis, level._m(center)), shape)
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	bm.material = mat(color)
	mi.mesh = bm
	body.add_child(mi)
	if ceiling:
		var ub := Basis(flat.normalized(), Vector3.UP, flat.normalized().cross(Vector3.UP))
		var box := Transform3D(ub, center) * AABB(-size / 2.0, size)
		level._note_wall(box.get_center(), box.size)
	return body


## Points on an arc (unmirrored): angle 0° = +x (east), 90° = +z (south).
static func arc_points(center: Vector3, radius: float, from_deg: float, to_deg: float, segments: int) -> PackedVector3Array:
	var out := PackedVector3Array()
	for i in segments + 1:
		var a := deg_to_rad(lerpf(from_deg, to_deg, float(i) / segments))
		out.append(center + Vector3(cos(a), 0, sin(a)) * radius)
	return out


## A curved wall (a bay, a rotunda, a round tower) on the circle round floor point
## `center`, from `from_deg` to `to_deg` (see arc_points), in straight segments
## about `chord` m long. `gaps` are doorways: Vector2(from_deg, to_deg) ranges left
## open. Segments overlap at every joint, so a curve has no gap anywhere but its
## doorways. Solid, on the navmesh. Returns the segments.
static func curved_wall(level: Level, center: Vector3, radius: float, from_deg: float, to_deg: float,
		gaps: Array = [], color := Level.C_WALL, height := Level.WALL_H, thick := Level.WALL_T,
		ceiling := true, chord := 1.0) -> Array[StaticBody3D]:
	var spans: Array[Vector2] = [Vector2(minf(from_deg, to_deg), maxf(from_deg, to_deg))]
	for g: Vector2 in gaps:
		var next: Array[Vector2] = []
		for s in spans:
			if g.y <= s.x or g.x >= s.y:
				next.append(s)
				continue
			if g.x > s.x:
				next.append(Vector2(s.x, g.x))
			if g.y < s.y:
				next.append(Vector2(g.y, s.y))
		spans = next
	var out: Array[StaticBody3D] = []
	for s in spans:
		var arc := deg_to_rad(s.y - s.x) * radius
		var n := maxi(1, ceili(arc / chord))
		var pts := arc_points(center, radius, s.x, s.y, n)
		var step := deg_to_rad((s.y - s.x) / n)
		# Close the wedge on the outside of each joint, plus a hair.
		var extend := thick / 2.0 * tan(step / 2.0) + 0.02
		for i in n:
			out.append(wall(level, pts[i], pts[i + 1], color, height, thick, ceiling, extend, "CurvedWall"))
	return out


## A free-standing column on floor point `at`: a plinth, a slightly tapering
## shaft and a capital, `height` tall. Round (12 sides) or octagonal (`sides` 8).
## Solid: a cylinder collider covering the base (1.2 × radius), on the navmesh.
## `solid` false: visual only (a column engaged in a wall, behind a railing).
static func column(level: Level, at: Vector3, radius := 0.3, height := Level.WALL_H, color := Color(0.85, 0.82, 0.75),
		sides := 12, solid := true, node_name := "Column") -> Node3D:  # i18n-ignore (node names)
	var parts := {}
	var m := mat(color, 0.45)
	var b := part(level, parts, m)
	var base_h := 0.12
	var cap_h := 0.16
	b.box(at + Vector3(0, base_h / 2.0, 0), Vector3(radius * 2.4, base_h, radius * 2.4))
	b.cylinder(at + Vector3(0, base_h, 0), radius * 1.15, radius, 0.1, sides)
	b.cylinder(at + Vector3(0, base_h + 0.1, 0), radius, radius * 0.9, height - base_h - 0.1 - cap_h - 0.08, sides, false)
	b.cylinder(at + Vector3(0, height - cap_h - 0.08, 0), radius * 0.9, radius * 1.2, 0.08, sides)
	b.box(at + Vector3(0, height - cap_h / 2.0, 0), Vector3(radius * 2.6, cap_h, radius * 2.6))
	var holder: Node3D
	if solid:
		var shape := CylinderShape3D.new()
		shape.radius = radius * 1.2
		shape.height = height
		holder = _solid(level, node_name, Transform3D(Basis(), level._m(at + Vector3(0, height / 2.0, 0))), shape)
		# The mesh is in level space: undo the body's offset.
		var mi: MeshInstance3D = emit(level, "Mesh", parts, true, holder)[0]  # i18n-ignore (node names)
		mi.transform = holder.transform.affine_inverse()
	else:
		holder = Node3D.new()
		holder.name = node_name
		level.add_child(holder, true)
		emit(level, "Mesh", parts, true, holder)  # i18n-ignore (node names)
	return holder


## A pilaster: a flat column on a wall's face at floor point `at` (the wall's
## centre line), sticking out `depth` towards `out`. Visual only.
static func pilaster(level: Level, at: Vector3, out: Vector3, width := 0.6, height := Level.WALL_H,
		depth := 0.12, color := Color(0.85, 0.82, 0.75), face := Level.WALL_T / 2.0) -> void:
	var parts := {}
	var b := part(level, parts, mat(color, 0.6))
	var basis := _face_basis(_along(out), out)
	var o := out.normalized()
	b.box(at + o * (face + depth / 2.0) + Vector3(0, height / 2.0, 0), Vector3(width, height, depth), basis)
	b.box(at + o * (face + depth) + Vector3(0, 0.15, 0), Vector3(width + 0.12, 0.3, 0.1), basis)
	b.box(at + o * (face + depth) + Vector3(0, height - 0.12, 0), Vector3(width + 0.16, 0.24, 0.12), basis)
	emit(level, "Pilaster", parts)  # i18n-ignore (node names)


## The intrados of a segmental arch: its height at offset `x` from the centre,
## for a span `span` springing at `spring` and peaking at `crown`. Pure.
static func arch_height(x: float, span: float, spring: float, crown: float) -> float:
	var half := span / 2.0
	var rise := maxf(crown - spring, 0.001)
	var r := (half * half + rise * rise) / (2.0 * rise)
	var cy := crown - r
	return cy + sqrt(maxf(r * r - x * x, 0.0))


## An arch over a doorway: the wall above floor point `at` (the opening's centre
## on the wall line), across `span`, filled from a segmental curve (from `spring`
## at the jambs up to `crown`) to `top`, with a keystone. `along` runs along the
## wall. Visual only: keep `spring` above 2.75 m, out of a jumping head's reach.
static func door_arch(level: Level, at: Vector3, along: Vector3, span: float, spring := 2.9, crown := 3.3,
		top := Level.WALL_H, thick := Level.WALL_T + 0.04, color := Level.C_WALL, key_color := Color(0.85, 0.82, 0.75),
		segments := 10) -> void:
	var parts := {}
	var b := part(level, parts, mat(color))
	var x := Vector3(along.x, 0, along.z).normalized()
	var z := x.cross(Vector3.UP)
	var f := z * thick / 2.0
	var base := at
	for i in segments:
		var u0 := -span / 2.0 + span * i / segments
		var u1 := -span / 2.0 + span * (i + 1) / segments
		var y0 := arch_height(u0, span, spring, crown)
		var y1 := arch_height(u1, span, spring, crown)
		var p0 := base + x * u0
		var p1 := base + x * u1
		var lo0 := Vector3(p0.x, base.y + y0, p0.z)
		var lo1 := Vector3(p1.x, base.y + y1, p1.z)
		var hi0 := Vector3(p0.x, base.y + top, p0.z)
		var hi1 := Vector3(p1.x, base.y + top, p1.z)
		b.quad(lo0 + f, lo1 + f, hi1 + f, hi0 + f, z)
		b.quad(lo0 - f, lo1 - f, hi1 - f, hi0 - f, -z)
		b.quad(lo0 - f, lo1 - f, lo1 + f, lo0 + f, Vector3.DOWN)
	var k := part(level, parts, mat(key_color, 0.5))
	k.box(base + Vector3(0, crown + 0.12, 0), Vector3(0.3, 0.36, thick + 0.06), Basis(x, Vector3.UP, z))
	emit(level, "Arch", parts)  # i18n-ignore (node names)


## An arcade: `bays` arches in a row from floor point `from` to `to`, on columns
## (solid) at every bay boundary, with a beam on top at `top`. Arches are visual.
static func arcade(level: Level, from: Vector3, to: Vector3, bays: int, radius := 0.25, top := Level.WALL_H,
		spring := 2.9, crown := 3.3, color := Color(0.85, 0.82, 0.75), beam_depth := 0.4) -> void:
	var along := to - from
	for i in bays + 1:
		column(level, from + along * float(i) / bays, radius, spring, color)
	var span := Vector3(along.x, 0, along.z).length() / bays
	for i in bays:
		var c := from + along * (i + 0.5) / bays
		door_arch(level, c, along, span - radius * 2.0, spring, crown, top, beam_depth, color, color)


# --- Roofs (visual; `area`: a footprint box whose position.y is the eaves) -----------

## A gable roof: two slopes up to a ridge `rise` above the eaves, the ridge
## along x (`along_x`) or z, overhanging the walls by `overhang`, with the
## triangular gable ends filled in `gable_color`.
static func gable_roof(level: Level, area: AABB, rise: float, along_x := true, overhang := 0.3,
		color := Color(0.35, 0.22, 0.18), gable_color := Level.C_WALL) -> void:
	var parts := {}
	var r := part(level, parts, mat(color, 0.7))
	var g := part(level, parts, mat(gable_color))
	var a := area.grow(overhang)
	var y := area.position.y
	var x0 := a.position.x
	var x1 := a.end.x
	var z0 := a.position.z
	var z1 := a.end.z
	if along_x:
		var zm := (z0 + z1) / 2.0
		r.quad(Vector3(x0, y, z0), Vector3(x1, y, z0), Vector3(x1, y + rise, zm), Vector3(x0, y + rise, zm), Vector3(0, 1, -1))
		r.quad(Vector3(x0, y, z1), Vector3(x1, y, z1), Vector3(x1, y + rise, zm), Vector3(x0, y + rise, zm), Vector3(0, 1, 1))
		var gz0 := area.position.z
		var gz1 := area.end.z
		for gx in [area.position.x, area.end.x]:
			g.tri(Vector3(gx, y, gz0), Vector3(gx, y, gz1), Vector3(gx, y + rise, zm), Vector3(signf(gx - area.get_center().x), 0, 0))
		r.quad(Vector3(x0, y, z0), Vector3(x1, y, z0), Vector3(x1, y, z1), Vector3(x0, y, z1), Vector3.DOWN)
	else:
		var xm := (x0 + x1) / 2.0
		r.quad(Vector3(x0, y, z0), Vector3(x0, y, z1), Vector3(xm, y + rise, z1), Vector3(xm, y + rise, z0), Vector3(-1, 1, 0))
		r.quad(Vector3(x1, y, z0), Vector3(x1, y, z1), Vector3(xm, y + rise, z1), Vector3(xm, y + rise, z0), Vector3(1, 1, 0))
		var gx0 := area.position.x
		var gx1 := area.end.x
		for gz in [area.position.z, area.end.z]:
			g.tri(Vector3(gx0, y, gz), Vector3(gx1, y, gz), Vector3(xm, y + rise, gz), Vector3(0, 0, signf(gz - area.get_center().z)))
		r.quad(Vector3(x0, y, z0), Vector3(x1, y, z0), Vector3(x1, y, z1), Vector3(x0, y, z1), Vector3.DOWN)
	emit(level, "GableRoof", parts)


## A hip roof: four slopes up to a ridge along the footprint's longer side.
static func hip_roof(level: Level, area: AABB, rise: float, overhang := 0.3, color := Color(0.35, 0.22, 0.18)) -> void:
	var parts := {}
	var r := part(level, parts, mat(color, 0.7))
	var a := area.grow(overhang)
	var y := area.position.y
	var x0 := a.position.x
	var x1 := a.end.x
	var z0 := a.position.z
	var z1 := a.end.z
	var c := a.get_center()
	var half := minf(a.size.x, a.size.z) / 2.0
	var ra: Vector3
	var rb: Vector3
	if a.size.x >= a.size.z:
		ra = Vector3(x0 + half, y + rise, c.z)
		rb = Vector3(x1 - half, y + rise, c.z)
		r.quad(Vector3(x0, y, z0), Vector3(x1, y, z0), rb, ra, Vector3(0, 1, -1))
		r.quad(Vector3(x0, y, z1), Vector3(x1, y, z1), rb, ra, Vector3(0, 1, 1))
		r.tri(Vector3(x0, y, z0), Vector3(x0, y, z1), ra, Vector3(-1, 1, 0))
		r.tri(Vector3(x1, y, z0), Vector3(x1, y, z1), rb, Vector3(1, 1, 0))
	else:
		ra = Vector3(c.x, y + rise, z0 + half)
		rb = Vector3(c.x, y + rise, z1 - half)
		r.quad(Vector3(x0, y, z0), Vector3(x0, y, z1), rb, ra, Vector3(-1, 1, 0))
		r.quad(Vector3(x1, y, z0), Vector3(x1, y, z1), rb, ra, Vector3(1, 1, 0))
		r.tri(Vector3(x0, y, z0), Vector3(x1, y, z0), ra, Vector3(0, 1, -1))
		r.tri(Vector3(x0, y, z1), Vector3(x1, y, z1), rb, Vector3(0, 1, 1))
	r.quad(Vector3(x0, y, z0), Vector3(x1, y, z0), Vector3(x1, y, z1), Vector3(x0, y, z1), Vector3.DOWN)
	emit(level, "HipRoof", parts)


## A mansard: steep lower slopes rising `rise` while stepping in `inset`, then a
## flat top. (Put dormers on it with window().)
static func mansard_roof(level: Level, area: AABB, rise: float, inset := 0.8, overhang := 0.15,
		color := Color(0.22, 0.24, 0.3)) -> void:
	var parts := {}
	var r := part(level, parts, mat(color, 0.6, 0.2))
	var a := area.grow(overhang)
	var y := area.position.y
	var lo := [Vector3(a.position.x, y, a.position.z), Vector3(a.end.x, y, a.position.z), Vector3(a.end.x, y, a.end.z), Vector3(a.position.x, y, a.end.z)]
	var t := a.grow(-inset)
	var hi := [Vector3(t.position.x, y + rise, t.position.z), Vector3(t.end.x, y + rise, t.position.z), Vector3(t.end.x, y + rise, t.end.z), Vector3(t.position.x, y + rise, t.end.z)]
	var c := a.get_center()
	for i in 4:
		var j := (i + 1) % 4
		var mid: Vector3 = (lo[i] + lo[j]) / 2.0
		r.quad(lo[i], lo[j], hi[j], hi[i], Vector3(mid.x - c.x, 0.5, mid.z - c.z))
	r.quad(hi[0], hi[1], hi[2], hi[3], Vector3.UP)
	r.quad(lo[0], lo[1], lo[2], lo[3], Vector3.DOWN)
	emit(level, "MansardRoof", parts)


## An industrial sawtooth roof: `teeth` ridges across the footprint, each a steep
## glazed face (towards -z, or -x when not `along_x`) and a long slope.
static func sawtooth_roof(level: Level, area: AABB, teeth: int, rise := 1.2, along_x := true,
		color := Color(0.30, 0.31, 0.33), glazing := Color(0.30, 0.40, 0.45)) -> void:
	var parts := {}
	var r := part(level, parts, mat(color, 0.6, 0.3))
	var g := part(level, parts, glass(glazing))
	var y := area.position.y
	for i in teeth:
		if along_x:  # ridges run along x, teeth step along z
			var za := area.position.z + area.size.z * i / teeth
			var zb := area.position.z + area.size.z * (i + 1) / teeth
			var x0 := area.position.x
			var x1 := area.end.x
			g.quad(Vector3(x0, y, za), Vector3(x1, y, za), Vector3(x1, y + rise, za), Vector3(x0, y + rise, za), Vector3(0, 0, -1))
			r.quad(Vector3(x0, y + rise, za), Vector3(x1, y + rise, za), Vector3(x1, y, zb), Vector3(x0, y, zb), Vector3(0, 1, 0.3))
			r.tri(Vector3(x0, y, za), Vector3(x0, y + rise, za), Vector3(x0, y, zb), Vector3.LEFT)
			r.tri(Vector3(x1, y, za), Vector3(x1, y + rise, za), Vector3(x1, y, zb), Vector3.RIGHT)
		else:
			var xa := area.position.x + area.size.x * i / teeth
			var xb := area.position.x + area.size.x * (i + 1) / teeth
			var z0 := area.position.z
			var z1 := area.end.z
			g.quad(Vector3(xa, y, z0), Vector3(xa, y, z1), Vector3(xa, y + rise, z1), Vector3(xa, y + rise, z0), Vector3.LEFT)
			r.quad(Vector3(xa, y + rise, z0), Vector3(xa, y + rise, z1), Vector3(xb, y, z1), Vector3(xb, y, z0), Vector3(0.3, 1, 0))
			r.tri(Vector3(xa, y, z0), Vector3(xa, y + rise, z0), Vector3(xb, y, z0), Vector3.FORWARD)
			r.tri(Vector3(xa, y, z1), Vector3(xa, y + rise, z1), Vector3(xb, y, z1), Vector3.BACK)
	emit(level, "SawtoothRoof", parts)


## The solid for a sawtooth block (with `sawtooth_roof`'s teeth on a plinth from
## `base_y` up to `area.position.y`): a plinth box plus one wedge per tooth that
## matches the drawn teeth, so nothing rests on thin air above a slope (a single
## box over the teeth stopped thrown items in mid-air). Keep each tooth steeper
## than 45° (rise > depth) so nobody walks up it. Unmirrored points.
static func sawtooth_solid(level: Level, node_name: String, area: AABB, teeth: int, rise: float, base_y: float,
		along_x := true) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = node_name
	var y := area.position.y
	if y - base_y > 0.01:
		var plinth := BoxShape3D.new()
		plinth.size = Vector3(area.size.x, y - base_y, area.size.z)
		var pcs := CollisionShape3D.new()
		pcs.shape = plinth
		pcs.position = level._m(Vector3(area.get_center().x, (base_y + y) / 2.0, area.get_center().z))
		body.add_child(pcs)
	for i in teeth:
		var pts := PackedVector3Array()
		if along_x:
			var za := area.position.z + area.size.z * i / teeth
			var zb := area.position.z + area.size.z * (i + 1) / teeth
			for x in [area.position.x, area.end.x]:
				pts.append_array([Vector3(x, y, za), Vector3(x, y + rise, za), Vector3(x, y, zb)])
		else:
			var xa := area.position.x + area.size.x * i / teeth
			var xb := area.position.x + area.size.x * (i + 1) / teeth
			for z in [area.position.z, area.end.z]:
				pts.append_array([Vector3(xa, y, z), Vector3(xa, y + rise, z), Vector3(xb, y, z)])
		for k in pts.size():
			pts[k] = level._m(pts[k])
		var wedge := ConvexPolygonShape3D.new()
		wedge.points = pts
		var cs := CollisionShape3D.new()
		cs.shape = wedge
		body.add_child(cs)
	level._nav.add_child(body, true)
	return body


## A dome on floor point `base` (round, `radius` wide, `height` tall). `inner`:
## also seen from inside (a lantern over an atrium). `solid`: a convex collider
## of its shape (players on a roof walk round it, never through).
static func dome(level: Level, base: Vector3, radius: float, height: float, color := Color(0.33, 0.47, 0.44),
		sides := 16, rings := 6, solid := false, inner := false, roughness := 0.5, metallic := 0.3) -> Node3D:
	var parts := {}
	part(level, parts, mat(color, roughness, metallic)).dome(base, radius, height, sides, rings, inner)
	var meshes := emit(level, "Dome", parts)  # i18n-ignore (node names)
	if not solid:
		return meshes[0]
	var pts := PackedVector3Array()
	for j in rings + 1:
		var p := PI / 2.0 * j / rings
		for i in sides:
			var a := TAU * i / sides
			pts.append(Vector3(cos(a) * cos(p) * radius, sin(p) * height, sin(a) * cos(p) * radius))
	var shape := ConvexPolygonShape3D.new()
	shape.points = pts
	return _solid(level, "DomeBody", Transform3D(Basis(), level._m(base)), shape)


# --- Facade dressing (visual only) -----------------------------------------------------

## A horizontal band on a wall's face from floor point `from` to `to` (the wall's
## centre line), between heights y0 and y1 (absolute), sticking out `depth`
## towards `out`: plinths, string courses, dados, cornice steps. `wrap` extends
## it by `depth` at both ends, so bands on two walls meet round a corner.
static func band(level: Level, from: Vector3, to: Vector3, out: Vector3, y0: float, y1: float, depth: float,
		color: Color, face := Level.WALL_T / 2.0, wrap := false, roughness := 0.75) -> void:
	var parts := {}
	var b := part(level, parts, mat(color, roughness))
	_band_into(b, from, to, out, y0, y1, depth, face, wrap)
	emit(level, "Band", parts, false)  # i18n-ignore (node names)


static func _band_into(b: Buf, from: Vector3, to: Vector3, out: Vector3, y0: float, y1: float, depth: float,
		face: float, wrap: bool) -> void:
	var flat := Vector3(to.x - from.x, 0, to.z - from.z)
	var o := Vector3(out.x, 0, out.z).normalized()
	var length := flat.length() + (2.0 * (depth + face) if wrap else 0.0)
	var mid := (from + to) / 2.0
	var c := Vector3(mid.x, (y0 + y1) / 2.0, mid.z) + o * (face + depth / 2.0)
	b.box(c, Vector3(length, y1 - y0, depth), _face_basis(flat, o))


## A stepped cornice along a wall's face at height `y` (its bottom): three
## steps, 0.5 m tall in all, sticking out up to 0.45 m. Wraps round corners.
static func cornice(level: Level, from: Vector3, to: Vector3, out: Vector3, y: float, color: Color,
		face := Level.WALL_T / 2.0, wrap := true) -> void:
	var parts := {}
	var b := part(level, parts, mat(color, 0.6))
	_band_into(b, from, to, out, y, y + 0.15, 0.12, face, wrap)
	_band_into(b, from, to, out, y + 0.15, y + 0.32, 0.28, face, wrap)
	_band_into(b, from, to, out, y + 0.32, y + 0.5, 0.45, face, wrap)
	emit(level, "Cornice", parts)  # i18n-ignore (node names)


## A window on a wall's face: glass, frame, a mullion and transom, a sill, and
## (`arched`) a half-round head with a keystone. `at` is the floor point on the
## wall's centre line under the window's middle; the pane runs from `sill` to
## `sill + height` (plus the arch's width / 2). Visual only; the wall stays solid.
static func window(level: Level, at: Vector3, out: Vector3, width: float, height: float, sill := 1.0, arched := false,
		frame := Color(0.17, 0.19, 0.18), pane := Color(0.16, 0.22, 0.28), stone := Color(0.9, 0.87, 0.8),
		face := Level.WALL_T / 2.0) -> void:
	var parts := {}
	var fr := part(level, parts, mat(frame, 0.5, 0.3))
	var gl := part(level, parts, glass(pane))
	var st := part(level, parts, mat(stone, 0.65))
	var o := Vector3(out.x, 0, out.z).normalized()
	var x := _along(o)
	var basis := _face_basis(x, o)
	var y0 := at.y + sill
	var y1 := y0 + height
	var c := at + o * face
	gl.box(c + o * 0.02 + Vector3(0, (y0 + y1) / 2.0 - at.y, 0), Vector3(width, height, 0.02), basis)
	for s in [-1.0, 1.0]:
		fr.box(c + x * s * (width / 2.0 + 0.04) + o * 0.05 + Vector3(0, (y0 + y1) / 2.0 - at.y, 0), Vector3(0.08, height, 0.1), basis)
	fr.box(c + o * 0.04 + Vector3(0, (y0 + y1) / 2.0 - at.y, 0), Vector3(0.05, height, 0.06), basis)  # mullion
	fr.box(c + o * 0.04 + Vector3(0, y0 + height * 0.62 - at.y, 0), Vector3(width, 0.05, 0.06), basis)  # transom
	st.box(c + o * 0.1 + Vector3(0, y0 - 0.05 - at.y, 0), Vector3(width + 0.3, 0.1, 0.22), basis)  # sill
	if not arched:
		fr.box(c + o * 0.05 + Vector3(0, y1 + 0.04 - at.y, 0), Vector3(width + 0.16, 0.08, 0.1), basis)
		st.box(c + o * 0.06 + Vector3(0, y1 + 0.16 - at.y, 0), Vector3(width + 0.4, 0.16, 0.12), basis)  # lintel
	else:
		var r := width / 2.0
		var seg := 10
		var hub := c + o * 0.02 + Vector3(0, y1 - at.y, 0)
		for i in seg:
			var a0 := PI * i / seg
			var a1 := PI * (i + 1) / seg
			var p0 := hub + x * cos(a0) * r + Vector3(0, sin(a0) * r, 0)
			var p1 := hub + x * cos(a1) * r + Vector3(0, sin(a1) * r, 0)
			gl.tri(hub, p0, p1, o)
			# The archivolt: a stone ring round the head.
			var q0 := hub + x * cos(a0) * (r + 0.18) + Vector3(0, sin(a0) * (r + 0.18), 0) + o * 0.06
			var q1 := hub + x * cos(a1) * (r + 0.18) + Vector3(0, sin(a1) * (r + 0.18), 0) + o * 0.06
			var p0o := p0 + o * 0.06
			var p1o := p1 + o * 0.06
			st.quad(p0o, p1o, q1, q0, o)
			st.quad(p0o - o * 0.06, p1o - o * 0.06, p1o, p0o, -(p0 + p1 - hub * 2.0))  # its underside
			st.quad(q0 - o * 0.06, q1 - o * 0.06, q1, q0, q0 + q1 - hub * 2.0)  # its outside
		st.box(hub + o * 0.08 + Vector3(0, r + 0.1, 0), Vector3(0.22, 0.3, 0.12), basis)  # keystone
	emit(level, "Window", parts)  # i18n-ignore (node names)


## A striped awning over a door or a shop window: `width` wide on the wall at
## floor point `at`, its top edge at `y`, sloping out `depth`. Visual only.
static func awning(level: Level, at: Vector3, out: Vector3, width: float, y := 2.8, depth := 1.1,
		a := Color(0.55, 0.1, 0.18), b := Color(0.93, 0.88, 0.76), stripes := 6, face := Level.WALL_T / 2.0) -> void:
	var parts := {}
	var o := Vector3(out.x, 0, out.z).normalized()
	var x := _along(o)
	var drop := depth * 0.35
	for i in stripes:
		var p := part(level, parts, mat(a if i % 2 == 0 else b, 0.9))
		var u0 := -width / 2.0 + width * i / stripes
		var u1 := -width / 2.0 + width * (i + 1) / stripes
		var w0 := at + o * face + x * u0 + Vector3(0, y - at.y, 0)
		var w1 := at + o * face + x * u1 + Vector3(0, y - at.y, 0)
		var e0 := w0 + o * depth - Vector3(0, drop, 0)
		var e1 := w1 + o * depth - Vector3(0, drop, 0)
		p.quad(w0, w1, e1, e0, Vector3.UP + o * 0.3)
		p.quad(w0, w1, e1, e0, Vector3.DOWN)
		p.quad(e0, e1, e1 - Vector3(0, 0.22, 0), e0 - Vector3(0, 0.22, 0), o)  # the valance
	emit(level, "Awning", parts, true)  # i18n-ignore (node names)


## A flat canopy on two posts: `width` along the wall at floor point `at`,
## reaching out `depth`, its underside at `y`. The posts are solid; keep them
## clear of every way in.
static func canopy(level: Level, at: Vector3, out: Vector3, width: float, depth := 2.0, y := 3.0,
		color := Color(0.2, 0.21, 0.22), face := Level.WALL_T / 2.0) -> void:
	var parts := {}
	var b := part(level, parts, mat(color, 0.4, 0.5))
	var o := Vector3(out.x, 0, out.z).normalized()
	var x := _along(o)
	b.box(at + o * (face + depth / 2.0) + Vector3(0, y + 0.1 - at.y, 0), Vector3(width, 0.2, depth), _face_basis(x, o))
	emit(level, "Canopy", parts)  # i18n-ignore (node names)
	for s in [-1.0, 1.0]:
		var p: Vector3 = at + o * (face + depth - 0.2) + x * s * (width / 2.0 - 0.2)
		post(level, p, 0.07, y, color)


## A thin solid round post (a canopy's, a sign's) on floor point `at`.
static func post(level: Level, at: Vector3, radius: float, height: float, color: Color) -> StaticBody3D:
	var shape := CylinderShape3D.new()
	shape.radius = maxf(radius, 0.08)
	shape.height = height
	var body := _solid(level, "Post", Transform3D(Basis(), level._m(at + Vector3(0, height / 2.0, 0))), shape)  # i18n-ignore (node names)
	var parts := {}
	part(level, parts, mat(color, 0.4, 0.6)).cylinder(at, radius, radius, height, 8)
	for mi in emit(level, "Mesh", parts, true, body):  # i18n-ignore (node names)
		mi.transform = body.transform.affine_inverse()
	return body


## A name board on a wall's face: `width` wide, centred at height `y`. `text` is
## a translation key: the Label3D translates it itself (mark the call's line
## "# i18n-ignore" when the text comes from elsewhere, e.g. display_name()).
static func sign_board(level: Level, at: Vector3, out: Vector3, width: float, y: float, text: String,
		board := Color(0.08, 0.1, 0.16), ink := Color(1.0, 0.8, 0.3), face := Level.WALL_T / 2.0) -> Label3D:
	var parts := {}
	var o := Vector3(out.x, 0, out.z).normalized()
	part(level, parts, mat(board, 0.5)).box(at + o * (face + 0.03) + Vector3(0, y - at.y, 0), Vector3(width, 0.5, 0.06), _face_basis(_along(o), o))
	emit(level, "SignBoard", parts)
	var label := Label3D.new()
	label.name = "Sign"
	label.text = text
	label.font_size = 64
	label.outline_size = 8
	label.pixel_size = 0.0045
	label.modulate = ink
	label.position = level._m(at + o * (face + 0.07) + Vector3(0, y - at.y, 0))
	var mo := Vector3(-o.x, 0, o.z) if level.mirrored else o
	label.rotation.y = atan2(mo.x, mo.z)
	level.add_child(label, true)
	return label


## A chimney stack on floor point `at` (a roof's top): `size` x by z, `height`
## tall, with a cap and two pots. Solid by default (on a walkable roof, cover).
static func chimney(level: Level, at: Vector3, size := Vector2(0.9, 0.9), height := 1.8,
		color := Color(0.5, 0.27, 0.21), solid := true) -> void:
	var parts := {}
	var b := part(level, parts, mat(color, 0.95))
	var cap := part(level, parts, mat(Color(0.45, 0.45, 0.43), 0.8))
	b.box(at + Vector3(0, height / 2.0, 0), Vector3(size.x, height, size.y))
	cap.box(at + Vector3(0, height + 0.06, 0), Vector3(size.x + 0.16, 0.12, size.y + 0.16))
	for s in [-1.0, 1.0]:
		cap.cylinder(at + Vector3(s * size.x * 0.22, height + 0.12, 0), 0.1, 0.09, 0.35, 8)
	if solid:
		var shape := BoxShape3D.new()
		shape.size = Vector3(size.x, height, size.y)
		var body := _solid(level, "Chimney", Transform3D(Basis(), level._m(at + Vector3(0, height / 2.0, 0))), shape)  # i18n-ignore (node names)
		for mi in emit(level, "Mesh", parts, true, body):  # i18n-ignore (node names)
			mi.transform = body.transform.affine_inverse()
	else:
		emit(level, "Chimney", parts)  # i18n-ignore (node names)


## An air-conditioning unit on floor point `at`, its fan facing `out`: on a roof
## (solid, cover) or high on a wall (`solid` false; `at.y` its bottom).
static func ac_unit(level: Level, at: Vector3, out: Vector3, solid := true) -> void:
	var parts := {}
	var size := Vector3(1.1, 0.8, 0.7)
	var o := Vector3(out.x, 0, out.z).normalized()
	var basis := _face_basis(_along(o), o)
	part(level, parts, mat(Color(0.72, 0.73, 0.72), 0.5, 0.3)).box(at + Vector3(0, size.y / 2.0, 0), size, basis)
	var fan := part(level, parts, mat(Color(0.12, 0.12, 0.13), 0.7))
	fan.box(at + o * (size.z / 2.0 + 0.01) + _along(o) * 0.2 + Vector3(0, size.y / 2.0, 0), Vector3(0.55, 0.55, 0.02), basis)
	if solid:
		var shape := BoxShape3D.new()
		shape.size = size
		var c := level._m(at + Vector3(0, size.y / 2.0, 0))
		var body := _solid(level, "ACUnit", Transform3D(_solid_basis(level, basis.x), c), shape)
		for mi in emit(level, "Mesh", parts, true, body):  # i18n-ignore (node names)
			mi.transform = body.transform.affine_inverse()
	else:
		emit(level, "ACUnit", parts)


# --- Outdoor dressing --------------------------------------------------------------------

## A deterministic random stream for decoration at `at` (the same on every peer).
static func _rng(at: Vector3) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = hash("%.2f,%.2f,%.2f" % [at.x, at.y, at.z])
	return r


## A street tree on floor point `at`: a trunk (solid, 0.2 m: you can't walk
## through it) under a low-poly canopy starting above head height, and a grate.
static func tree(level: Level, at: Vector3, height := 4.6, spread := 1.7, leaf := Color(0.24, 0.42, 0.20)) -> StaticBody3D:
	var rng := _rng(at)
	var parts := {}
	var trunk := part(level, parts, mat(Color(0.30, 0.22, 0.15), 0.95))
	var leaves := part(level, parts, mat(leaf.lerp(Color(0.35, 0.45, 0.15), rng.randf() * 0.4), 0.9))
	# The canopy's underside stays above 2.8 m, out of a jumping head's reach.
	var low := maxf(height * 0.6, 2.8)
	var mid := at + Vector3(0, low + spread * 0.8, 0)
	trunk.cylinder(at, 0.17, 0.11, mid.y - at.y, 7)
	leaves.blob(mid, spread, 0.8, rng)
	leaves.blob(mid + Vector3(rng.randf_range(-0.5, 0.5), spread * 0.6, rng.randf_range(-0.5, 0.5)), spread * 0.7, 0.85, rng)
	var grate := part(level, parts, mat(Color(0.14, 0.14, 0.15), 0.6, 0.5))
	grate.box(at + Vector3(0, 0.012, 0), Vector3(1.2, 0.02, 1.2))
	var shape := CylinderShape3D.new()
	shape.radius = 0.2
	shape.height = 2.4
	var body := _solid(level, "Tree", Transform3D(Basis(), level._m(at + Vector3(0, 1.2, 0))), shape)  # i18n-ignore (node names)
	for mi in emit(level, "Mesh", parts, true, body):  # i18n-ignore (node names)
		mi.transform = body.transform.affine_inverse()
	return body


## A clipped hedge from floor point `from` to `to`: solid, EDGE_MIN+ high by default.
static func hedge(level: Level, from: Vector3, to: Vector3, height := 1.3, width := 0.8, color := Color(0.2, 0.36, 0.17)) -> StaticBody3D:
	return _long_solid(level, "Hedge", from, to, height, width, mat(color, 0.95), 0.06)  # i18n-ignore (node names)


## A fence from floor point `from` to `to`: posts, rails and pickets on a solid
## collider the full height (EDGE_MIN+ by default: nobody jumps it).
static func fence(level: Level, from: Vector3, to: Vector3, height := 1.3, color := Color(0.12, 0.13, 0.13)) -> StaticBody3D:
	var body := _long_solid(level, "Fence", from, to, height, 0.08, null, 0.0)  # i18n-ignore (node names)
	var parts := {}
	var b := part(level, parts, mat(color, 0.5, 0.6))
	var flat := Vector3(to.x - from.x, 0, to.z - from.z)
	var x := flat.normalized()
	var basis := Basis(x, Vector3.UP, x.cross(Vector3.UP))
	var n := maxi(1, ceili(flat.length() / 0.15))
	for i in n + 1:
		var p := from + flat * float(i) / n
		var big := i % 13 == 0 or i == n
		b.box(p + Vector3(0, height / 2.0, 0), Vector3(0.06 if not big else 0.1, height, 0.06 if not big else 0.1), basis)
	for y in [0.15, height - 0.15]:
		b.box((from + to) / 2.0 + Vector3(0, y, 0), Vector3(flat.length(), 0.05, 0.05), basis)
	for mi in emit(level, "Mesh", parts, true, body):  # i18n-ignore (node names)
		mi.transform = body.transform.affine_inverse()
	return body


## A solid strip from `from` to `to` (hedges, fences): its own mesh unless
## `material` is null, a lumpy top `lump` high.
static func _long_solid(level: Level, node_name: String, from: Vector3, to: Vector3, height: float, width: float,
		material: Material, lump: float) -> StaticBody3D:
	var flat := Vector3(to.x - from.x, 0, to.z - from.z)
	var size := Vector3(flat.length(), height, width)
	var mid := (from + to) / 2.0 + Vector3(0, height / 2.0, 0)
	var pa := level._m(from)
	var pb := level._m(to)
	var dir := Vector3(pb.x - pa.x, 0, pb.z - pa.z).normalized()
	var shape := BoxShape3D.new()
	shape.size = size
	var body := _solid(level, node_name, Transform3D(Basis(dir, Vector3.UP, dir.cross(Vector3.UP)), level._m(mid)), shape)
	if material != null:
		var parts := {}
		var b := part(level, parts, material)
		var x := flat.normalized()
		var basis := Basis(x, Vector3.UP, x.cross(Vector3.UP))
		b.box(mid, size, basis)
		if lump > 0.0:
			b.box(mid + Vector3(0, height / 2.0 + lump / 2.0, 0), Vector3(size.x - 0.2, lump, width - 0.2), basis)
		for mi in emit(level, "Mesh", parts, true, body):  # i18n-ignore (node names)
			mi.transform = body.transform.affine_inverse()
	return body


## A planter box on floor point `at` with a shrub: solid (cover, a seat).
static func planter(level: Level, at: Vector3, size := Vector3(1.0, 0.6, 1.0), color := Color(0.55, 0.52, 0.47)) -> StaticBody3D:
	var rng := _rng(at)
	var parts := {}
	part(level, parts, mat(color, 0.8)).box(at + Vector3(0, size.y / 2.0, 0), size)
	part(level, parts, mat(Color(0.2, 0.15, 0.11), 1.0)).box(at + Vector3(0, size.y + 0.01, 0), Vector3(size.x - 0.12, 0.02, size.z - 0.12))
	part(level, parts, mat(Color(0.22, 0.4, 0.2), 0.9)).blob(at + Vector3(0, size.y + 0.35, 0), minf(size.x, size.z) * 0.42, 0.9, rng)
	var shape := BoxShape3D.new()
	shape.size = size
	var body := _solid(level, "Planter", Transform3D(Basis(), level._m(at + Vector3(0, size.y / 2.0, 0))), shape)  # i18n-ignore (node names)
	for mi in emit(level, "Mesh", parts, true, body):  # i18n-ignore (node names)
		mi.transform = body.transform.affine_inverse()
	return body


## A street lamp on floor point `at`: a base, a post and a glowing lantern (an
## emissive head, no light: lights cost). Solid post.
static func lamp_post(level: Level, at: Vector3, height := 4.2, color := Color(0.12, 0.13, 0.13), glow := Color(1.0, 0.88, 0.62)) -> StaticBody3D:
	var parts := {}
	var iron := part(level, parts, mat(color, 0.45, 0.6))
	iron.cylinder(at, 0.16, 0.12, 0.5, 8)
	iron.cylinder(at + Vector3(0, 0.5, 0), 0.07, 0.055, height - 0.9, 8)
	iron.cylinder(at + Vector3(0, height - 0.4, 0), 0.09, 0.2, 0.08, 8)
	iron.cylinder(at + Vector3(0, height, 0), 0.24, 0.02, 0.22, 8)  # the hat
	part(level, parts, mat(glow, 0.3, 0.0, 2.2)).cylinder(at + Vector3(0, height - 0.32, 0), 0.15, 0.2, 0.32, 8)
	var shape := CylinderShape3D.new()
	shape.radius = 0.16
	shape.height = height
	var body := _solid(level, "LampPost", Transform3D(Basis(), level._m(at + Vector3(0, height / 2.0, 0))), shape)
	for mi in emit(level, "Mesh", parts, true, body):  # i18n-ignore (node names)
		mi.transform = body.transform.affine_inverse()
	return body


## A bollard on floor point `at`: solid.
static func bollard(level: Level, at: Vector3, height := 0.9, color := Color(0.14, 0.15, 0.15)) -> StaticBody3D:
	return post(level, at, 0.12, height, color)


## A park bench on floor point `at`, its seat along `along`, facing `facing`
## (its back on the other side). Solid as one box (you can't walk through it).
static func bench(level: Level, at: Vector3, along: Vector3, facing: Vector3, length := 1.8, wood := Color(0.42, 0.28, 0.16)) -> StaticBody3D:
	var parts := {}
	var w := part(level, parts, mat(wood, 0.85))
	var iron := part(level, parts, mat(Color(0.12, 0.13, 0.13), 0.5, 0.6))
	var basis := _face_basis(along, facing)
	var f := basis.z
	for k in 3:
		w.box(at + f * (0.15 - k * 0.15) + Vector3(0, 0.45, 0), Vector3(length, 0.04, 0.12), basis)
	w.box(at - f * 0.27 + Vector3(0, 0.75, 0), Vector3(length, 0.3, 0.04), basis)
	for s in [-1.0, 1.0]:
		iron.box(at + basis.x * s * (length / 2.0 - 0.15) + Vector3(0, 0.45, 0), Vector3(0.06, 0.9, 0.6), basis)
	var shape := BoxShape3D.new()
	shape.size = Vector3(length, 0.9, 0.6)
	var body := _solid(level, "Bench", Transform3D(_solid_basis(level, basis.x), level._m(at + Vector3(0, 0.45, 0))), shape)  # i18n-ignore (node names)
	for mi in emit(level, "Mesh", parts, true, body):  # i18n-ignore (node names)
		mi.transform = body.transform.affine_inverse()
	return body


## A kerb along floor points `from` to `to` (its outer edge), on the `out` side
## of the pavement. Visual (0.1 m: you walk over it).
static func kerb(level: Level, from: Vector3, to: Vector3, out: Vector3, height := 0.1, width := 0.25,
		color := Color(0.66, 0.65, 0.62)) -> void:
	band(level, from, to, -out, from.y, from.y + height, width, color, -width, false, 0.9)


## Paving over `rect` (x/z) at floor height `y`: a visual slab `thick` thick.
static func pavement(level: Level, rect: Rect2, y := 0.0, thick := 0.03, color := Color(0.52, 0.52, 0.5)) -> void:
	var parts := {}
	var c := rect.get_center()
	part(level, parts, mat(color, 0.95)).box(Vector3(c.x, y + thick / 2.0, c.y), Vector3(rect.size.x, thick, rect.size.y))
	emit(level, "Pavement", parts, false)  # i18n-ignore (node names)


# --- Floors and walls inside ---------------------------------------------------------------

## A floor inlay of square tiles in two colours over `rect` at floor height `y`
## (just above the floor's own slab). Visual: top faces only.
static func checker(level: Level, rect: Rect2, y: float, cell: float, a: Color, b: Color, roughness := 0.25) -> void:
	var parts := {}
	var ma := part(level, parts, mat(a, roughness))
	var mb := part(level, parts, mat(b, roughness))
	var nx := maxi(1, ceili(rect.size.x / cell - 0.001))
	var nz := maxi(1, ceili(rect.size.y / cell - 0.001))
	var h := y + 0.024
	for i in nx:
		for j in nz:
			var x0 := rect.position.x + i * cell
			var z0 := rect.position.y + j * cell
			var x1 := minf(x0 + cell, rect.end.x)
			var z1 := minf(z0 + cell, rect.end.y)
			(ma if (i + j) % 2 == 0 else mb).quad(Vector3(x0, h, z0), Vector3(x1, h, z0), Vector3(x1, h, z1), Vector3(x0, h, z1), Vector3.UP)
	emit(level, "Checker", parts, false)  # i18n-ignore (node names)


## A border `width` wide just inside `rect`'s edge, at floor height `y`. Visual.
static func border(level: Level, rect: Rect2, y: float, width: float, color: Color, roughness := 0.35) -> void:
	var parts := {}
	var b := part(level, parts, mat(color, roughness))
	var h := y + 0.026
	var r := rect
	var inner := rect.grow(-width)
	for q in [[r.position.x, r.position.y, r.end.x, inner.position.y], [r.position.x, inner.end.y, r.end.x, r.end.y],
			[r.position.x, inner.position.y, inner.position.x, inner.end.y], [inner.end.x, inner.position.y, r.end.x, inner.end.y]]:
		b.quad(Vector3(q[0], h, q[1]), Vector3(q[2], h, q[1]), Vector3(q[2], h, q[3]), Vector3(q[0], h, q[3]), Vector3.UP)
	emit(level, "Border", parts, false)  # i18n-ignore (node names)


## A rug over `rect` at floor height `y`, with a trim round it. Visual.
static func rug(level: Level, rect: Rect2, y: float, color: Color, trim: Color, trim_w := 0.12) -> void:
	var parts := {}
	var h := y + 0.03
	var r := rect.grow(-trim_w)
	part(level, parts, mat(color, 1.0)).quad(Vector3(r.position.x, h, r.position.y), Vector3(r.end.x, h, r.position.y),
		Vector3(r.end.x, h, r.end.y), Vector3(r.position.x, h, r.end.y), Vector3.UP)
	emit(level, "Rug", parts, false)  # i18n-ignore (node names)
	border(level, rect, y + 0.004, trim_w, trim, 1.0)


## Wall colour zoning: paints the inside faces of the walls round `rect` (wall
## centre lines, x/z) on the storey whose floor is `base`, in `color`, with an
## optional dado (`dado` below `dado_h`, under a rail). Only where a wall really
## is (doorways, vents and breaches stay as they are: it looks at the level's
## own colliders), so call it after the room's walls exist. Visual: thin panels
## a few millimetres proud. Returns the number of panels.
static func paint_room(level: Level, rect: Rect2, base: float, color: Color, dado := Color(0, 0, 0, 0),
		dado_h := 1.0, roughness := 0.85) -> int:
	var boxes := wall_boxes(level, base)
	var parts := {}
	var top := base + Level.WALL_H
	var count := 0
	# Each side: [line point, run direction, run length, inward normal].
	var sides := [
		[Vector3(rect.position.x, base, rect.position.y), Vector3.RIGHT, rect.size.x, Vector3.BACK],
		[Vector3(rect.position.x, base, rect.end.y), Vector3.RIGHT, rect.size.x, Vector3.FORWARD],
		[Vector3(rect.position.x, base, rect.position.y), Vector3.BACK, rect.size.y, Vector3.RIGHT],
		[Vector3(rect.end.x, base, rect.position.y), Vector3.BACK, rect.size.y, Vector3.LEFT],
	]
	for s: Array in sides:
		count += _paint_runs(level, parts, s, wall_runs(boxes, s[0], s[1], s[2], base, top), base, color, dado, dado_h, roughness)
	emit(level, "Paint", parts, false)  # i18n-ignore (node names)
	# Breaches (#226) get their own paint, under the blocker: it hides with it
	# when the police kick it in, and the wall doesn't give the entry away.
	for body: StaticBody3D in level.find_children("Breach*", "StaticBody3D", true, false):
		var own: Array[AABB] = []
		for c in body.get_children():
			if c is CollisionShape3D and (c as CollisionShape3D).shape is BoxShape3D:
				var size: Vector3 = ((c as CollisionShape3D).shape as BoxShape3D).size
				var box := _to_level(level, c) * AABB(-size / 2.0, size)
				if level.mirrored:
					box.position.x = -(box.position.x + box.size.x)
				own.append(box)
		var bparts := {}
		for s: Array in sides:
			count += _paint_runs(level, bparts, s, wall_runs(own, s[0], s[1], s[2], base, top), base, color, dado, dado_h, roughness)
		for mi in emit(level, "Paint", bparts, false, body):  # i18n-ignore (node names)
			mi.transform = _to_level(level, body).affine_inverse()
	return count


static func _paint_runs(level: Level, parts: Dictionary, s: Array, runs: Array, base: float, color: Color, dado: Color,
		dado_h: float, roughness: float) -> int:
	var count := 0
	for run: Array in runs:
		var inward: Vector3 = s[3]
		# The face on the room's side: the walls' far edge for a room on their + side.
		var face: float = run[4] if inward.x + inward.z > 0.0 else run[3]
		for iv: Vector2 in run[2]:
			var y0 := iv.x
			var y1 := iv.y
			if dado.a > 0.0 and y0 < base + dado_h:
				count += _panel(level, parts, s, run, face, y0, minf(y1, base + dado_h), dado, roughness * 0.7)
				if y1 > base + dado_h:
					count += _panel(level, parts, s, run, face, base + dado_h - 0.03, base + dado_h + 0.04, dado.darkened(0.25), 0.5, 0.025)
					y0 = base + dado_h
			if y1 > y0:
				count += _panel(level, parts, s, run, face, y0, y1, color, roughness)
	return count


static func _panel(level: Level, parts: Dictionary, side: Array, run: Array, face: float, y0: float, y1: float,
		color: Color, roughness: float, proud := 0.006) -> int:
	if y1 - y0 < 0.02 or run[1] - run[0] < 0.05:
		return 0
	var dir: Vector3 = side[1]
	var inward: Vector3 = side[3]
	var p0: Vector3 = side[0] + dir * run[0]
	var p1: Vector3 = side[0] + dir * run[1]
	var mid := (p0 + p1) / 2.0
	var c := Vector3(mid.x, (y0 + y1) / 2.0, mid.z)
	# Put the panel on the face: replace the coordinate across the wall.
	if absf(inward.z) > 0.5:
		c.z = face + inward.z * (0.001 + proud / 2.0)
	else:
		c.x = face + inward.x * (0.001 + proud / 2.0)
	var size := Vector3(run[1] - run[0], y1 - y0, proud)
	part(level, parts, mat(color, roughness)).box(c, size, Basis(dir, Vector3.UP, dir.cross(Vector3.UP)))
	return 1


## The level's wall-like colliders on the storey whose floor is `base`, as
## unmirrored AABBs: boxes at least 2 m tall, not doors or other obstacles, not
## breaches, not bodies marked "no_paint" (a plain box standing in for a shut
## door). (Rotated walls count by their bounding box.) `every_storey`: every
## storey's at once, whatever `base` (the caller sorts them by height).
static func wall_boxes(level: Level, base: float, every_storey := false) -> Array[AABB]:
	var out: Array[AABB] = []
	for body: StaticBody3D in level.find_children("*", "StaticBody3D", true, false):
		if body.get_script() != null or body.has_meta("interact_id") or body.has_meta("no_paint") or str(body.name).begins_with("Breach"):  # i18n-ignore (node names)
			continue
		if body.has_meta("shapes_folded"):  # GBColliderFold: no holder nodes to read
			push_warning("Arch.wall_boxes: %s's shapes were folded; call it during the build" % body.name)  # i18n-ignore (dev warning)
		for c in body.get_children():
			if not (c is CollisionShape3D and (c as CollisionShape3D).shape is BoxShape3D):
				continue
			var size: Vector3 = ((c as CollisionShape3D).shape as BoxShape3D).size
			var box := _to_level(level, c) * AABB(-size / 2.0, size)
			if box.size.y < 2.0 or (not every_storey and (box.end.y < base + 0.5 or box.position.y > base + Level.WALL_H - 0.5)):
				continue
			if level.mirrored:
				box.position.x = -(box.position.x + box.size.x)
			out.append(box)
	return out


## Pure: where walls stand along a line. The line starts at floor point `start`
## and runs `length` along `dir` (an axis); `boxes` (wall_boxes) that contain the
## line and are thin across it count. Returns runs [t0, t1, [Vector2 y-intervals within y0..y1],
## low face, high face]: the walls' faces across the line (the low one faces
## -x/-z, the high one +x/+z).
static func wall_runs(boxes: Array[AABB], start: Vector3, dir: Vector3, length: float, y0: float, y1: float, step := 0.1) -> Array:
	var along_x := absf(dir.x) > 0.5
	var runs := []
	var cur: Array = []
	var n := maxi(1, ceili(length / step))
	for i in n:
		var t := (i + 0.5) * length / n
		var p := start + dir * t
		var ivs: Array[Vector2] = []
		var lo := INF
		var hi := -INF
		var face_lo := INF
		var face_hi := -INF
		for b in boxes:
			var inside := p.x >= b.position.x - 0.001 and p.x <= b.end.x + 0.001 and p.z >= b.position.z - 0.001 and p.z <= b.end.z + 0.001
			if not inside:
				continue
			var across := b.size.z if along_x else b.size.x
			if across > 0.7:
				continue  # not a wall on this line (a block, a slab edge)
			ivs.append(Vector2(maxf(b.position.y, y0), minf(b.end.y, y1)))
			lo = minf(lo, b.position.x if along_x else b.position.z)
			hi = maxf(hi, b.end.x if along_x else b.end.z)
			face_lo = minf(face_lo, b.position.z if along_x else b.position.x)
			face_hi = maxf(face_hi, b.end.z if along_x else b.end.x)
		var key := _merge_intervals(ivs)
		if key.is_empty():
			if not cur.is_empty():
				runs.append(cur)
				cur = []
			continue
		var t_lo := (lo - (start.x if along_x else start.z)) * (dir.x if along_x else dir.z)
		var t_hi := (hi - (start.x if along_x else start.z)) * (dir.x if along_x else dir.z)
		var a := clampf(minf(t_lo, t_hi), 0.0, length)
		var e := clampf(maxf(t_lo, t_hi), 0.0, length)
		if not cur.is_empty() and str(cur[2]) == str(key):
			cur[0] = minf(cur[0], a)
			cur[1] = maxf(cur[1], e)
			cur[4] = minf(cur[4], face_lo)
			cur[5] = maxf(cur[5], face_hi)
		else:
			if not cur.is_empty():
				runs.append(cur)
			cur = [a, e, key, 0.0, face_lo, face_hi]
	if not cur.is_empty():
		runs.append(cur)
	return runs.map(func(r: Array) -> Array: return [r[0], r[1], r[2], r[4], r[5]])


static func _merge_intervals(ivs: Array[Vector2]) -> Array[Vector2]:
	ivs.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.x < b.x)
	var out: Array[Vector2] = []
	for v in ivs:
		if v.y - v.x < 0.05:
			continue
		if not out.is_empty() and v.x <= out[-1].y + 0.02:
			out[-1].y = maxf(out[-1].y, v.y)
		else:
			out.append(v)
	return out


## `node`'s transform in its level's space (walking up the tree; no need to be
## inside it).
static func _to_level(level: Node, node: Node) -> Transform3D:
	var t := Transform3D.IDENTITY
	var n: Node = node
	while n != null and n != level:
		if n is Node3D:
			t = (n as Node3D).transform * t
		n = n.get_parent()
	return t


# --- Static visual batching -------------------------------------------------------------------

## Batch on rendering peers only: a headless host or test has nothing to draw,
## and tests look meshes up by node name.
static func batching_enabled() -> bool:
	return DisplayServer.get_name() != "headless"


## Can `mi` be merged? Only plain, visible, opaque meshes whose ancestors (up to
## the level) are plain Node3D / StaticBody3D / the navmesh region: never
## anything with a script (NPCs, props, loot, scripted obstacles), an interact
## id (doors, the vault), a breach (hidden in the assault), the van (painted), a
## model dresser (it swaps the box mesh for a model) or "no_batch" meta.
static func batchable(level: Level, mi: MeshInstance3D) -> bool:
	if mi.get_script() != null or mi.mesh == null or mi.get_child_count() > 0 or not mi.visible:
		return false
	if mi.has_meta("dress_hides") or mi.has_meta("no_batch") or mi.transparency > 0.0:
		return false
	if mi.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY:
		return false
	if not (mi.mesh is PrimitiveMesh or mi.mesh is ArrayMesh) or (mi.mesh is ArrayMesh and (mi.mesh as ArrayMesh).get_blend_shape_count() > 0):
		return false
	for s in mi.mesh.get_surface_count():
		var m := mi.get_active_material(s) as BaseMaterial3D
		if m == null or m.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED or m.albedo_texture != null or m.normal_enabled:
			return false
		if m.cull_mode != BaseMaterial3D.CULL_BACK:
			return false
	var n := mi.get_parent()
	while n != level:
		if n == null:
			return false
		if not (n.get_class() in ["Node3D", "StaticBody3D", "NavigationRegion3D"]) or n.get_script() != null:
			return false
		if not (n as Node3D).visible or n.has_meta("interact_id") or n.has_meta("no_batch"):
			return false
		if str(n.name).begins_with("Breach") or n == level._van:  # i18n-ignore (node names)
			return false
		for c in n.get_children():
			if c is ObstacleDress:
				return false
		n = n.get_parent()
	return true


## The storey a mesh's box stands on; anything reaching the street (the ground's
## slab, 0.5 m deep) is the ground floor's, not a basement's. Pure.
static func _storey_of(box: AABB) -> int:
	var k := floori((box.position.y + 0.3) / Storey.HEIGHT)
	return 0 if k < 0 and box.end.y > -0.05 else k


## Merges every batchable mesh (batchable()) into one ArrayMesh per material,
## shadow setting and BATCH_CELL cell, then frees the originals. Colliders, the
## navmesh and every interactive or moving thing are untouched. `by_storey`: a
## batch never spans storeys (the Grand Bank: a storey can be hidden or culled
## on its own). `tagger` (optional, the Grand Bank's district visibility):
## called with a mesh's box in level space, it returns [group, tags]: a batch
## never mixes groups, and keeps the union of its meshes' tags (comma-separated
## strings) as its "vis" meta, a PackedStringArray.
## Returns {"merged": meshes merged, "batches": meshes made}.
static func batch_static(level: Level, cell := BATCH_CELL, by_storey := false, tagger := Callable()) -> Dictionary:
	var groups := {}
	var merged: Array[MeshInstance3D] = []
	for mi: MeshInstance3D in level.find_children("*", "MeshInstance3D", true, false):
		if not batchable(level, mi):
			continue
		var xf := _to_level(level, mi)
		var c := (xf * mi.mesh.get_aabb()).get_center()
		var nb := xf.basis.inverse().transposed()
		var flip := xf.basis.determinant() < 0.0
		for s in mi.mesh.get_surface_count():
			var m := mi.get_active_material(s)
			var key := "%d|%d|%d|%d" % [m.get_instance_id(), mi.cast_shadow, floori(c.x / cell), floori(c.z / cell)]
			if by_storey:  # the builder's own storey, else the storey its bottom stands on
				key += "|%d" % int(mi.get_meta("storey", _storey_of(xf * mi.mesh.get_aabb())))
			var tags := ""
			if tagger.is_valid():
				var r: Array = tagger.call(xf * mi.mesh.get_aabb())
				key += "|" + str(r[0])
				tags = str(r[1])
			if not groups.has(key):
				groups[key] = {"mat": m, "shadow": mi.cast_shadow, "v": PackedVector3Array(), "n": PackedVector3Array(), "i": PackedInt32Array(), "tags": {}}
			var g: Dictionary = groups[key]
			for t in tags.split(",", false):
				g.tags[t] = true
			var arrays := surface_arrays(mi.mesh, s)
			var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var norms = arrays[Mesh.ARRAY_NORMAL]
			var idx = arrays[Mesh.ARRAY_INDEX]
			var offset: int = g.v.size()
			var gv: PackedVector3Array = g.v
			var gn: PackedVector3Array = g.n
			var gi: PackedInt32Array = g.i
			gv.append_array(xf * verts)
			var has_n: bool = norms != null and (norms as PackedVector3Array).size() == verts.size()
			for k in verts.size():
				gn.append((nb * (norms[k] as Vector3)).normalized() if has_n else Vector3.UP)
			var tri_idx := PackedInt32Array()
			if idx != null and (idx as PackedInt32Array).size() > 0:
				tri_idx = idx
			else:
				tri_idx.resize(verts.size())
				for k in verts.size():
					tri_idx[k] = k
			for t in range(0, tri_idx.size() - 2, 3):
				gi.append(offset + tri_idx[t])
				gi.append(offset + (tri_idx[t + 2] if flip else tri_idx[t + 1]))
				gi.append(offset + (tri_idx[t + 1] if flip else tri_idx[t + 2]))
			g.v = gv
			g.n = gn
			g.i = gi
		merged.append(mi)
	var made := 0
	for key: String in groups:
		var g: Dictionary = groups[key]
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = g.v
		arrays[Mesh.ARRAY_NORMAL] = g.n
		arrays[Mesh.ARRAY_INDEX] = g.i
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		mesh.surface_set_material(0, g.mat)
		mesh.set_meta(ARRAYS_META, arrays)
		var out := MeshInstance3D.new()
		out.name = "StaticBatch"
		out.mesh = mesh
		out.cast_shadow = g.shadow
		if by_storey:
			out.set_meta("storey", int(key.get_slice("|", 4)))  # a cutaway can hide it
		if tagger.is_valid():
			var vis := PackedStringArray(g.tags.keys())
			vis.sort()
			out.set_meta("vis", vis)  # GBDistricts
		level.add_child(out, true)
		made += 1
	for mi in merged:
		mi.get_parent().remove_child(mi)
		mi.queue_free()
	return {"merged": merged.size(), "batches": made}
