class_name GBBatchMerge
extends RefCounted
## The Grand Bank's static batches, fewer nodes (K40, stage 6). Arch.batch_static
## makes one MeshInstance3D per material per area, storey and cell: about 500
## nodes. Batches that share everything but the material (the same district
## tags, storey, cell and draw settings) become one MeshInstance3D with a surface
## per material. The renderer draws a surface at a time, so the draw calls, the
## look and what GBDistricts hides with a district are the same; only the node
## count falls. Runs after GBSurfaces (the textured surfaces carry over) and
## GBShadows (batches no longer cast the sun), before GBDistricts tracks them.

## How many batches the last merge() found and left (the perf notes, the tests).
static var last_before := 0
static var last_after := 0


## Can batch `mi` share a node? Only the batcher's own output, untouched since:
## one surface, drawn plainly, at the level's origin.
static func mergeable(mi: MeshInstance3D) -> bool:
	if not String(mi.name).begins_with("StaticBatch") or not mi.has_meta("vis"):  # i18n-ignore (node names)
		return false
	if mi.get_script() != null or mi.get_child_count() > 0 or not mi.visible or not mi.mesh is ArrayMesh:
		return false
	if mi.mesh.get_surface_count() != 1 or mi.material_override != null or mi.transparency > 0.0:
		return false
	if mi.visibility_range_end > 0.0 or mi.visibility_range_begin > 0.0 or not mi.visibility_parent.is_empty():
		return false
	return mi.transform.is_equal_approx(Transform3D.IDENTITY)


## What batches must share to share a node. Pure.
static func key_of(mi: MeshInstance3D, cell: float) -> String:
	var c := mi.mesh.get_aabb().get_center()
	var vis: PackedStringArray = mi.get_meta("vis")
	return "%s|%d|%d|%d|%d|%d|%d" % [",".join(vis), int(mi.get_meta("storey", 0)), mi.cast_shadow, mi.layers,
		mi.gi_mode, floori(c.x / cell), floori(c.z / cell)]


## Merges `level`'s mergeable batches (its direct children). Returns the nodes freed.
static func merge(level: Node3D, cell: float) -> int:
	var groups := {}
	var before := 0
	for c in level.get_children():
		var mi := c as MeshInstance3D
		if mi == null or not mergeable(mi):
			continue
		before += 1
		(groups.get_or_add(key_of(mi, cell), []) as Array).append(mi)
	var freed := 0
	for key: String in groups:
		var list: Array = groups[key]
		if list.size() < 2:
			continue
		var mesh := ArrayMesh.new()
		for mi: MeshInstance3D in list:
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, Arch.surface_arrays(mi.mesh, 0))
			mesh.surface_set_material(mesh.get_surface_count() - 1, mi.get_active_material(0))
		var keep: MeshInstance3D = list[0]  # keeps its name, metas and settings
		keep.mesh = mesh
		for i in range(1, list.size()):
			var mi: MeshInstance3D = list[i]
			level.remove_child(mi)
			mi.queue_free()
			freed += 1
	last_before = before
	last_after = before - freed
	return freed
