class_name GBSurfaces
extends RefCounted
## The Grand Bank's surface finishes (the owner's texture pack, 2026-12-02;
## docs/ASSET_MANIFEST.md): after the static batching, every plain stone, street,
## steel, ceiling and district-floor mesh gets metre-scaled UVs (a box projection
## in level space) and a textured material picked by its flat colour: ashlar
## walls, travertine stonework, granite setts, terrazzo floors (keeping their
## district tint), coffered ceilings and steel stair treads.
## Visual only: it swaps MeshInstance3D meshes and materials, never a collider,
## the navmesh or a node's transform, so no rule or route notices. Mirrored seeds
## are fine: the projection is in level space, and none of the textures has text.
## It runs where the level batches (Level._batch_visuals: a window, not headless).

const DIRECTORY := "res://assets/textures/grand_bank/"
## Metres one texture repeat covers, per finish.
const SCALES := {"ashlar": 3.2, "travertine": 2.6, "setts": 2.4, "terrazzo": 3.0, "coffer": 2.4, "tread": 0.65}
## Every finish (a texture and its _normal map in DIRECTORY).
const FINISHES: Array[String] = ["ashlar", "travertine", "setts", "terrazzo", "coffer", "tread"]

## How long the last apply() took (ms), and how many meshes it re-skinned.
static var last_ms := 0.0
static var last_count := 0


## Re-skins every finishable mesh under `level` (see the top of this script).
static func apply(level: Level) -> void:
	var t0 := Time.get_ticks_usec()
	var cache := {}
	var count := 0
	for instance: MeshInstance3D in level.find_children("*", "MeshInstance3D", true, false):
		if instance.mesh == null or instance.mesh.get_surface_count() != 1:
			continue
		var mat := instance.get_active_material(0) as StandardMaterial3D
		if mat == null or mat.albedo_texture != null or mat.emission_enabled \
				or mat.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
			continue
		var kind := finish(mat.albedo_color)
		if kind.is_empty():
			continue
		# Only the batches (and the silhouette's massing, which never batches):
		# never a door, a machine or anything else with a script or an id.
		if not Arch.batchable(level, instance) and not String(instance.name).begins_with("Massing"):  # i18n-ignore (node names)
			continue
		var key := "%s|%s" % [kind, mat.albedo_color.to_html()]
		if not cache.has(key):
			cache[key] = _material(mat, kind)
		var mesh := _reprojected(level, instance, float(SCALES[kind]))
		if mesh == null:
			continue
		mesh.surface_set_material(0, cache[key])
		instance.mesh = mesh
		count += 1
	last_count = count
	last_ms = (Time.get_ticks_usec() - t0) / 1000.0


## The finish for a flat colour, or "" for none (glass, brass, props...). Pure.
static func finish(color: Color) -> String:
	if color.is_equal_approx(Level.C_WALL) or color.is_equal_approx(GBSilhouette.C_BLIND):
		return "ashlar"
	if color.is_equal_approx(GBSilhouette.C_STONE):
		return "travertine"
	if color.is_equal_approx(Level.C_GROUND):
		return "setts"
	if color.is_equal_approx(Level.C_STEEL):
		return "tread"
	if color.is_equal_approx(Level.C_CEILING):
		return "coffer"
	for tint: Color in GrandBankRooms.DISTRICT_COLOR.values():
		if color.is_equal_approx(tint):
			return "terrazzo"
	return ""


## A textured copy of `flat` for finish `kind`.
static func _material(flat: StandardMaterial3D, kind: String) -> StandardMaterial3D:
	var textured := flat.duplicate() as StandardMaterial3D
	# Terrazzo keeps a light version of its district's colour (the floors tell the districts apart).
	textured.albedo_color = flat.albedo_color.lightened(0.42) if kind == "terrazzo" else Color.WHITE
	textured.albedo_texture = load(DIRECTORY + kind + ".jpg")
	textured.normal_enabled = true
	textured.normal_texture = load(DIRECTORY + kind + "_normal.png")
	textured.normal_scale = 0.68
	textured.roughness = 0.42 if kind in ["terrazzo", "travertine"] else 0.78
	return textured


## A copy of `instance`'s mesh with box-projected UVs (level space, `scale` m
## per repeat) and matching tangents, or null if it has no normals.
static func _reprojected(level: Level, instance: MeshInstance3D, scale: float) -> ArrayMesh:
	var arrays := instance.mesh.surface_get_arrays(0)
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	if arrays[Mesh.ARRAY_NORMAL] == null:
		return null
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	if normals.size() != verts.size():
		return null
	var xf := level.global_transform.affine_inverse() * instance.global_transform
	var nb := xf.basis.inverse().transposed()
	var to_local := xf.basis.inverse()
	var uv := PackedVector2Array()
	uv.resize(verts.size())
	var tangents := PackedFloat32Array()
	tangents.resize(verts.size() * 4)
	for i in verts.size():
		var p := xf * verts[i]
		var n := (nb * normals[i]).normalized()
		var a := n.abs()
		# u along `t`, v along `b` (level space): floors and ceilings from above,
		# walls from the side they face, v running down the wall.
		var t := Vector3.RIGHT
		var b := Vector3.DOWN
		var projected := Vector2(p.x, -p.y)
		if a.y >= maxf(a.x, a.z):
			projected = Vector2(p.x, p.z)
			b = Vector3.BACK
		elif a.x > a.z:
			projected = Vector2(p.z, -p.y)
			t = Vector3.BACK
		uv[i] = projected / scale
		var tt := (t - n * n.dot(t)).normalized()
		# Godot's (mikktspace's) sign: checked against Mesh.regen_normal_maps() on a box.
		var w := -1.0 if n.cross(tt).dot(b) >= 0.0 else 1.0
		var tl := (to_local * tt).normalized()
		tangents[i * 4] = tl.x
		tangents[i * 4 + 1] = tl.y
		tangents[i * 4 + 2] = tl.z
		tangents[i * 4 + 3] = w
	arrays[Mesh.ARRAY_TEX_UV] = uv
	arrays[Mesh.ARRAY_TANGENT] = tangents
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh
