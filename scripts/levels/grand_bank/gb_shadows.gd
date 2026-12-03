class_name GBShadows
extends RefCounted
## The Grand Bank's sun-shadow casters, merged (performance headroom before
## stage 4). Visual only.
##
## After batching (Level._batch_visuals) the shell is about 150 outdoor batches:
## one per district, storey and material, so GBDistricts can hide a district.
## Every one that casts the sun's shadow is drawn again into each of the sun's
## shadow cascades, which made the sun's shadows about half of every frame's
## draw calls (400–700 of ~1,000 at the hall, the bridge and the street).
## The shadow pass needs no material, so build() moves those casters into a
## few shadow-only meshes, one per CELL metres of the plan and cull mode, and
## switches the batches' own shadows off. Same triangles, same normals (the
## shadow's normal bias uses them), same cull mode: the same shadows, in a
## handful of draw calls per cascade.
##
## One difference, on purpose: a proxy casts whether or not its district is in
## sight (a hidden batch cast nothing before), so a wall's shadow no longer
## depends on which room the camera is in.

## Metres of plan per shadow mesh: big enough for few meshes, small enough that
## the nearest cascades (a few metres across) skip most of them.
const CELL := 24.0

## How long the last build took (ms), and what it merged (tests, the perf notes).
static var last_ms := 0.0
static var last_merged := 0
static var last_proxies := 0
## What the last build merged, one entry per mesh: [its "vis" tags (or none), its triangles] (tests).
static var last_sources: Array = []


## Can `mi` (a direct child of the level) hand its sun shadow to a proxy? The
## copy never changes, so only what never moves, hides or goes: the batcher's
## own output (Arch.batch_static: "StaticBatch", tagged "vis"), or a mesh built
## to stay that opts in with the meta "shadow_merge". A stage's set piece that
## hides or moves a plain mesh is therefore never swept in. It must cast, be
## opaque, plainly drawn (no visibility range or parent, layer 1), every
## surface's material cull back or cull disabled. Pure.
static func mergeable(mi: MeshInstance3D) -> bool:
	var batch := String(mi.name).begins_with("StaticBatch") and mi.has_meta("vis")  # i18n-ignore (node names)
	if not batch and not mi.has_meta("shadow_merge"):
		return false
	if mi.get_script() != null or mi.mesh == null or mi.get_child_count() > 0 or not mi.visible:
		return false
	if mi.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_ON or mi.transparency > 0.0:
		return false
	if mi.has_meta("dress_hides") or mi.visibility_range_end > 0.0 or mi.visibility_range_begin > 0.0:
		return false
	if not mi.visibility_parent.is_empty() or mi.layers != 1:
		return false
	if not (mi.mesh is ArrayMesh or mi.mesh is PrimitiveMesh):
		return false
	if mi.mesh is ArrayMesh and (mi.mesh as ArrayMesh).get_blend_shape_count() > 0:
		return false
	for s in mi.mesh.get_surface_count():
		if mi.mesh is ArrayMesh and (mi.mesh as ArrayMesh).surface_get_primitive_type(s) != Mesh.PRIMITIVE_TRIANGLES:
			return false
		var m := mi.get_active_material(s) as BaseMaterial3D
		if m == null or m.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED or m.grow:
			return false
		if not m.cull_mode in [BaseMaterial3D.CULL_BACK, BaseMaterial3D.CULL_DISABLED]:
			return false
	return true


## Merges the sun-shadow casters among `level`'s direct children into
## shadow-only proxies (see the top). Returns {"merged", "proxies"}.
static func build(level: Node3D) -> Dictionary:
	var t0 := Time.get_ticks_usec()
	var groups := {}
	var merged: Array[MeshInstance3D] = []
	var sources: Array = []
	for c in level.get_children():
		var mi := c as MeshInstance3D
		if mi == null or not mergeable(mi):
			continue
		var xf := mi.transform
		var c3 := (xf * mi.mesh.get_aabb()).get_center()
		var identity := xf.is_equal_approx(Transform3D.IDENTITY)
		var nb := xf.basis.inverse().transposed()
		var flip := xf.basis.determinant() < 0.0
		var mi_tris := 0
		for s in mi.mesh.get_surface_count():
			var m := mi.get_active_material(s) as BaseMaterial3D
			var key := "%d|%d|%d" % [m.cull_mode, floori(c3.x / CELL), floori(c3.z / CELL)]
			if not groups.has(key):
				groups[key] = {"cull": m.cull_mode, "v": PackedVector3Array(), "n": PackedVector3Array(), "i": PackedInt32Array()}
			var g: Dictionary = groups[key]
			var arrays := Arch.surface_arrays(mi.mesh, s)
			var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var norms = arrays[Mesh.ARRAY_NORMAL]
			var idx = arrays[Mesh.ARRAY_INDEX]
			var offset: int = (g.v as PackedVector3Array).size()
			var gv: PackedVector3Array = g.v
			var gn: PackedVector3Array = g.n
			var gi: PackedInt32Array = g.i
			var has_n: bool = norms != null and (norms as PackedVector3Array).size() == verts.size()
			if identity:
				gv.append_array(verts)
			else:
				gv.append_array(xf * verts)
			if has_n and identity:
				gn.append_array(norms)
			else:
				for k in verts.size():
					gn.append((nb * (norms[k] as Vector3)).normalized() if has_n else Vector3.UP)
			var tri: PackedInt32Array
			if idx != null and (idx as PackedInt32Array).size() > 0:
				tri = idx
			else:
				tri = PackedInt32Array()
				tri.resize(verts.size())
				for k in verts.size():
					tri[k] = k
			mi_tris += tri.size() / 3
			var base := gi.size()
			gi.resize(base + tri.size())
			if flip:
				for t in range(0, tri.size() - 2, 3):
					gi[base + t] = offset + tri[t]
					gi[base + t + 1] = offset + tri[t + 2]
					gi[base + t + 2] = offset + tri[t + 1]
			else:
				for t in tri.size():
					gi[base + t] = offset + tri[t]
			g.v = gv
			g.n = gn
			g.i = gi
		merged.append(mi)
		sources.append([mi.get_meta("vis", PackedStringArray()), mi_tris])
	var mats := {}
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
		if not mats.has(g.cull):
			var mat := StandardMaterial3D.new()
			mat.cull_mode = g.cull
			mats[g.cull] = mat
		mesh.surface_set_material(0, mats[g.cull])
		var out := MeshInstance3D.new()
		out.name = "SunShadow"
		out.mesh = mesh
		out.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		out.set_meta("gb_vis", true)  # always cast: GBDistricts leaves it alone
		out.set_meta("no_batch", true)
		level.add_child(out, true)
		made += 1
	for mi in merged:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	last_ms = (Time.get_ticks_usec() - t0) / 1000.0
	last_merged = merged.size()
	last_proxies = made
	last_sources = sources
	return {"merged": merged.size(), "proxies": made}
