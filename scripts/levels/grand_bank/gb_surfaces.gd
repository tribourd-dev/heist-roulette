class_name GBSurfaces
extends RefCounted
## The Grand Bank's surface finishes (the owner's texture pack, 2026-12-02;
## docs/ASSET_MANIFEST.md): after the static batching, every plain stone, street,
## steel, ceiling, roof and district-floor mesh gets metre-scaled UVs (a box
## projection in level space, one axis per triangle) and a textured material
## picked by its flat colour: ashlar walls, travertine stonework, granite setts,
## terrazzo floors (keeping their district tint), coffered ceilings, steel stair
## treads, and two tinted finishes made from the same pictures: a mottled patina
## on the green domes and panelled lead on the lead roofs.
## Visual only: it swaps MeshInstance3D meshes and materials, never a collider,
## the navmesh or a node's transform, so no rule or route notices. Mirrored seeds
## are fine: the projection is in level space, and none of the textures has text.
## It runs where the level batches (Level._batch_visuals: a window, not headless).

const DIRECTORY := "res://assets/textures/grand_bank/"
## Metres one texture repeat covers, per finish.
const SCALES := {"ashlar": 3.2, "travertine": 2.6, "setts": 2.4, "terrazzo": 3.0, "coffer": 2.4, "tread": 0.65,
	"patina": 2.0, "lead": 1.6, "walnut": 0.86, "woven_carpet": 0.47, "sealed_concrete": 2.7}
## Every picture finish (a texture and its _normal map in DIRECTORY).
const FINISHES: Array[String] = ["ashlar", "travertine", "setts", "terrazzo", "coffer", "tread"]
## Tinted finishes: [albedo picture, normal map, normal strength]; they keep
## their flat colour (lightened a little) over the picture's grain.
const TINTED := {"patina": ["terrazzo", "coffer", 0.3], "lead": ["terrazzo", "coffer", 0.45]}

const DRY_FINISHES := {
	"walnut": 0.65,
	"woven_carpet": 0.96,
	"sealed_concrete": 0.83,
}
const FLOOR_FINISH := {"carpet": "woven_carpet", "concrete": "sealed_concrete"}
const CARPET_TINT := Color("#7b747f")
const CONCRETE_TINT := Color("#969796")


## Keep each district recognizable while separating pile, stone and concrete.
static func floor_color(district: String, surface: String) -> Color:
	var base: Color = GrandBankRooms.DISTRICT_COLOR.get(district, Level.C_FLOOR)
	match surface:
		"carpet":
			return base.lerp(CARPET_TINT, 0.47)
		"concrete":
			return base.lerp(CONCRETE_TINT, 0.75)
	return base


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
		# One textured copy per flat material (it keeps that material's metallic, cull...).
		var key := mat.get_instance_id()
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
	if color.is_equal_approx(GBStreet.C_PAVE):
		return "sealed_concrete"
	if color.is_equal_approx(Level.C_STEEL):
		return "tread"
	if color.is_equal_approx(Level.C_CEILING):
		return "coffer"
	if color.is_equal_approx(GBSilhouette.C_DOME):
		return "patina"
	if color.is_equal_approx(GBSilhouette.C_LEAD):
		return "lead"
	if color.is_equal_approx(GBLandmarks.WALNUT) or color.is_equal_approx(Color(0.62, 0.45, 0.28)):
		return "walnut"
	for district: String in GrandBankRooms.DISTRICT_COLOR:
		for surface: String in FLOOR_FINISH:
			if color.is_equal_approx(floor_color(district, surface)):
				return FLOOR_FINISH[surface]
		if color.is_equal_approx(GrandBankRooms.DISTRICT_COLOR[district]):
			return "terrazzo"
	return ""


## A textured copy of `flat` for finish `kind`.
static func _material(flat: StandardMaterial3D, kind: String) -> StandardMaterial3D:
	var textured := flat.duplicate() as StandardMaterial3D
	if DRY_FINISHES.has(kind):
		textured.albedo_texture = load(DIRECTORY + kind + ".jpg")
		textured.albedo_color = flat.albedo_color.lightened(0.32)
		textured.roughness = DRY_FINISHES[kind]
		return textured
	textured.normal_enabled = true
	if TINTED.has(kind):
		var t: Array = TINTED[kind]
		textured.albedo_color = flat.albedo_color.lightened(0.12)
		textured.albedo_texture = load(DIRECTORY + str(t[0]) + ".jpg")
		textured.normal_texture = load(DIRECTORY + str(t[1]) + "_normal.png")
		textured.normal_scale = float(t[2])
		return textured
	# Terrazzo keeps a light version of its district's colour (the floors tell the districts apart).
	textured.albedo_color = flat.albedo_color.lightened(0.42) if kind == "terrazzo" else Color.WHITE
	textured.albedo_texture = load(DIRECTORY + kind + ".jpg")
	textured.normal_texture = load(DIRECTORY + kind + "_normal.png")
	textured.normal_scale = 0.48 if kind in ["ashlar", "coffer"] else 0.61
	textured.roughness = 0.54 if kind in ["terrazzo", "travertine"] else 0.84
	return textured


## The projection for a level-space normal: 0 from the side along x (u = z),
## 1 from above or below (u = x, v = z), 2 from the side along z (u = x). Pure.
static func axis_of(n: Vector3) -> int:
	var a := n.abs()
	if a.y >= maxf(a.x, a.z):
		return 1
	return 0 if a.x > a.z else 2


## UV (before scaling) and tangent (level space) of point `p` with normal `n`
## under projection `axis`, plus the tangent's sign: [uv, tangent, w]. Pure.
static func project(p: Vector3, n: Vector3, axis: int) -> Array:
	var t := Vector3.RIGHT
	var b := Vector3.DOWN  # v runs down a wall
	var uv := Vector2(p.x, -p.y)
	if axis == 1:
		uv = Vector2(p.x, p.z)
		b = Vector3.BACK
	elif axis == 0:
		uv = Vector2(p.z, -p.y)
		t = Vector3.BACK
	var tt := (t - n * n.dot(t)).normalized()
	# Godot's (mikktspace's) sign: checked against Mesh.regen_normal_maps() (test_grand_bank_finishes.gd).
	var w := -1.0 if n.cross(tt).dot(b) >= 0.0 else 1.0
	return [uv, tt, w]


## A copy of `instance`'s mesh with box-projected UVs (level space, `scale` m
## per repeat) and matching tangents, or null if it can't be (no normals, or
## attributes this doesn't carry over). Each triangle takes one projection, from
## its averaged normal: where a smooth mesh's triangle straddles two (a drum
## turning from facing x to facing z), its corners are split off so the texture
## doesn't smear across it.
static func _reprojected(level: Level, instance: MeshInstance3D, scale: float) -> ArrayMesh:
	var arrays := Arch.surface_arrays(instance.mesh, 0)
	for slot in [Mesh.ARRAY_TEX_UV2, Mesh.ARRAY_CUSTOM0, Mesh.ARRAY_CUSTOM1, Mesh.ARRAY_CUSTOM2, Mesh.ARRAY_CUSTOM3,
			Mesh.ARRAY_BONES, Mesh.ARRAY_WEIGHTS]:
		if arrays[slot] != null:
			return null
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	if arrays[Mesh.ARRAY_NORMAL] == null:
		return null
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	if normals.size() != verts.size():
		return null
	var colors := PackedColorArray()
	if arrays[Mesh.ARRAY_COLOR] != null:
		colors = arrays[Mesh.ARRAY_COLOR]
	var has_colors := colors.size() == verts.size()
	var xf := level.global_transform.affine_inverse() * instance.global_transform
	var nb := xf.basis.inverse().transposed()
	var to_local := xf.basis.inverse()
	var ln := PackedVector3Array()
	var axis := PackedInt32Array()
	ln.resize(verts.size())
	axis.resize(verts.size())
	for i in verts.size():
		ln[i] = (nb * normals[i]).normalized()
		axis[i] = axis_of(ln[i])
	var idx := PackedInt32Array()
	if arrays[Mesh.ARRAY_INDEX] != null:
		idx = arrays[Mesh.ARRAY_INDEX]
	var indexed := idx.size() > 0
	if not indexed:
		idx.resize(verts.size())
		for i in verts.size():
			idx[i] = i
	for tri in range(0, idx.size() - 2, 3):
		var sum := ln[idx[tri]] + ln[idx[tri + 1]] + ln[idx[tri + 2]]
		var face := axis_of(sum if sum.length_squared() > 0.0001 else ln[idx[tri]])
		for k in 3:
			var src := idx[tri + k]
			if axis[src] == face:
				continue
			if not indexed:
				axis[src] = face  # its own vertex: no one else uses it
				continue
			verts.append(verts[src])
			normals.append(normals[src])
			ln.append(ln[src])
			axis.append(face)
			if has_colors:
				colors.append(colors[src])
			idx[tri + k] = verts.size() - 1
	var uv := PackedVector2Array()
	uv.resize(verts.size())
	var tangents := PackedFloat32Array()
	tangents.resize(verts.size() * 4)
	for i in verts.size():
		var pr := project(xf * verts[i], ln[i], axis[i])
		uv[i] = (pr[0] as Vector2) / scale
		var tl := (to_local * (pr[1] as Vector3)).normalized()
		tangents[i * 4] = tl.x
		tangents[i * 4 + 1] = tl.y
		tangents[i * 4 + 2] = tl.z
		tangents[i * 4 + 3] = pr[2]
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors if has_colors else null
	arrays[Mesh.ARRAY_INDEX] = idx if indexed else null
	arrays[Mesh.ARRAY_TEX_UV] = uv
	arrays[Mesh.ARRAY_TANGENT] = tangents
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.set_meta(Arch.ARRAYS_META, arrays)  # for GBShadows (Arch.surface_arrays)
	return mesh
