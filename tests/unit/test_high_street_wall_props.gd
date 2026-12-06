extends GutTest
## High Street's wall pieces and three more floor props at the art bar (#785 to
## #789, #791, #792, #794, #755, #737): the ten kinds come from the second props
## file with normals and UVs, stay inside the boxes their stand-ins filled, hang
## on their wall's face instead of inside the wall (HSWallHang), and pick the
## same look for the same place every time.

const HeistScript := preload("res://scripts/gameplay/heist.gd")
## kind -> the box it stays in: [min, max], z from the wall's face for a wall piece (as the builder's BOXES).
const BOXES := {
	"poster": [Vector3(-0.30, 1.10, 0.0), Vector3(0.30, 1.90, 0.04)],
	"extinguisher": [Vector3(-0.12, 0.45, 0.0), Vector3(0.12, 1.40, 0.20)],
	"switch_box": [Vector3(-0.25, 1.10, 0.0), Vector3(0.25, 3.20, 0.14)],
	"sconce": [Vector3(-0.15, 2.04, 0.0), Vector3(0.15, 2.40, 0.24)],
	"picture": [Vector3(-0.45, 1.25, 0.0), Vector3(0.45, 1.95, 0.07)],
	"picture_tall": [Vector3(-0.35, 1.25, 0.0), Vector3(0.35, 2.25, 0.07)],
	"conduit": [Vector3(-2.0, 3.07, 0.0), Vector3(2.0, 3.37, 0.14)],
	"chart": [Vector3(-0.60, 1.15, 0.0), Vector3(0.60, 1.95, 0.08)],
	"drum": [Vector3(-0.30, 0.0, -0.30), Vector3(0.30, 0.90, 0.30)],
	"water_cooler": [Vector3(-0.20, 0.0, -0.20), Vector3(0.20, 1.35, 0.20)],
}
const LOOKS := {"poster": 4, "picture": 3, "picture_tall": 3, "chart": 2, "drum": 2}
const GUIDE := 1500


func _level(seed_value: int) -> HighStreetLevel:
	var h: Node = HeistScript.new()
	h.layout_seed = seed_value
	add_child_autofree(h)
	h.players_root = Node3D.new()
	add_child_autofree(h.players_root)
	h._swap_level("high_street")
	return h.level


func _has_kit() -> bool:
	return HSArtProps.available() and HSArtProps.has("poster")


func test_the_kit_holds_the_kinds_inside_their_boxes() -> void:
	if not _has_kit():
		pass_test("no kit in this checkout (LFS): the dressing kit's stand-ins stay")
		return
	for kind: String in BOXES:
		assert_eq(HSArtProps.variants(kind), int(LOOKS.get(kind, 1)), "%s: its looks" % kind)
		for i in HSArtProps.variants(kind):
			var name := kind if i == 0 else "%s_v%d" % [kind, i]
			assert_true(HSArtProps.has(name), "%s is in the kit" % name)
			var tris := HSArtProps.triangles(name)
			assert_gt(tris, 100, "%s is modelled (%d triangles)" % [name, tris])
			assert_lte(tris, GUIDE, "%s: %d triangles, within the guide" % [name, tris])
			var lo: Vector3 = BOXES[kind][0] - Vector3.ONE * 0.005
			var hi: Vector3 = BOXES[kind][1] + Vector3.ONE * 0.005
			var outside := 0
			for key: String in HSArtProps._kit[name]:
				assert_true(key in [HSArtProps.PAINT, HSArtProps.ART, HSArtProps.LAMP], "%s: key %s" % [name, key])
				var part: Dictionary = HSArtProps._kit[name][key]
				assert_eq(part.v.size(), part.n.size(), "%s: a normal per corner" % name)
				assert_eq(part.v.size(), part.uv.size(), "%s: a UV per corner" % name)
				for v: Vector3 in part.v:
					if v.x < lo.x or v.y < lo.y or v.z < lo.z or v.x > hi.x or v.y > hi.y or v.z > hi.z:
						outside += 1
				for uv: Vector2 in part.uv:
					if uv.x < 0.0 or uv.x > 1.0 or uv.y < 0.0 or uv.y > 1.0:
						outside += 1
			assert_eq(outside, 0, "%s stays inside its stand-in's box, its UVs on the sheet" % name)
	assert_true(HSArtProps._kit["sconce"].has(HSArtProps.LAMP), "the sconce's globe is lit")
	assert_eq(HSArtProps.material(HSArtProps.LAMP), HSWalls.material(HSWalls.GLOW), "with the wall lamps' glow")
	assert_not_null(HSArtProps.material(HSArtProps.ART).albedo_texture, "the pictures have their sheet")


func test_a_place_always_gets_the_same_look() -> void:
	if not _has_kit():
		pass_test("no kit in this checkout (LFS)")
		return
	var seen := {}
	for i in 40:
		var at := Vector3(-14.0 + i * 3.2, 0.0, -29.5 + (i % 5) * 3.0)
		var look := HSArtProps.variant("poster", at)
		assert_eq(look, HSArtProps.variant("poster", at), "the same place, the same poster")
		assert_true(HSArtProps.has(look), "%s exists" % look)
		seen[look] = true
	assert_eq(seen.size(), 4, "every poster is hung somewhere")
	assert_eq(HSArtProps.variant("sconce", Vector3(3, 0, 4)), "sconce", "a kind with one look is itself")


func test_a_wall_piece_finds_its_walls_face() -> void:
	var saved := HSWallHang._boxes
	HSWallHang._boxes = [AABB(Vector3(-0.15, 0, -5), Vector3(0.3, 3.5, 10)), AABB(Vector3(9.55, 0, -5), Vector3(0.3, 3.5, 10))]
	assert_almost_eq(HSWallHang._face(Vector3(0, 1.6, 0), Vector2(1, 0)), 0.15, 0.001, "a wall centred on the line: half its thickness out")
	assert_almost_eq(HSWallHang._face(Vector3(0, 1.6, 0), Vector2(-1, 0)), 0.15, 0.001, "and from its other side")
	assert_almost_eq(HSWallHang._face(Vector3(10, 1.6, 0), Vector2(1, 0)), -0.15, 0.001, "a wall standing behind the line: back to it")
	assert_true(is_nan(HSWallHang._face(Vector3(5, 1.6, 0), Vector2(1, 0))), "no wall: nothing hangs in the air")
	assert_true(is_nan(HSWallHang._face(Vector3(0, 1.6, 20), Vector2(1, 0))), "past the wall's end: no wall")
	HSWallHang._boxes = saved


func test_the_wall_pieces_hang_on_their_walls() -> void:
	if not _has_kit():
		pass_test("no kit in this checkout (LFS)")
		return
	var lvl := _level(0)
	var drawn := {}
	var hidden := 0
	for row: Dictionary in lvl.dressing.placed:
		if not row.get("decor", false):
			continue
		var out := HSWallHang.offset(row)
		if is_nan(out):
			hidden += 1
			continue
		assert_almost_eq(out, Level.WALL_T / 2.0 + HSWallHang.SKIN, 0.001, "%s in %s: on its wall's face" % [row.kind, row.room])
		drawn[row.kind] = int(drawn.get(row.kind, 0)) + 1
		if row.kind == "sconce":
			assert_false(HSWallHang._kit_lit(row), "a dressing sconce only where the wall kit hangs no lamp (%s)" % row.room)
	for kind: String in ["poster", "extinguisher", "switch_box", "sconce", "picture", "picture_tall", "conduit", "chart"]:
		assert_gt(int(drawn.get(kind, 0)), 0, "%s hangs somewhere" % kind)
	assert_gt(hidden, 0, "some are not drawn (a pilaster, a cabinet, no wall)")
	# the art: its own meshes, no shadow, and the lit globes
	var art := 0
	var lamp := 0
	for c in lvl.get_children():
		if not (c is MeshInstance3D and str(c.name).begins_with("DressingArt")):
			continue
		var mi := c as MeshInstance3D
		assert_eq(mi.cast_shadow, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, "no shadow, as the dressing")
		var mat := mi.mesh.surface_get_material(0)
		if mat == HSArtProps.material(HSArtProps.ART):
			art += 1
		elif mat == HSArtProps.material(HSArtProps.LAMP):
			lamp += 1
	assert_gt(art, 5, "rooms have pictures (%d meshes)" % art)
	assert_gt(lamp, 0, "a room has lit sconces")
	# nothing a wall piece owns collides: the solids are the floor pieces, as planned
	var solids := 0
	for row: Dictionary in lvl.dressing.placed:
		if HSDressing._solid(row.kind):
			solids += 1
			assert_false(row.get("decor", false), "%s: a wall piece is not solid" % row.kind)
	assert_eq(int(lvl.dressing.solids), solids, "the dressing's colliders are the plan's")


func test_on_both_layouts_the_pictures_are_in_front_of_their_walls() -> void:
	if not _has_kit():
		pass_test("no kit in this checkout (LFS)")
		return
	for seed_value: int in [0, 1]:
		var lvl := _level(seed_value)
		var n := 0
		for row: Dictionary in lvl.dressing.placed:
			if row.get("decor", false) and not is_nan(HSWallHang.offset(row)):
				n += 1
		assert_gt(n, 100, "over a hundred wall pieces show (seed %d: %d)" % [seed_value, n])
		var boxes := Arch.wall_boxes(lvl, 0.0, true)  # unmirrored
		var buried := 0
		var corners := 0
		for c in lvl.get_children():
			if not (c is MeshInstance3D and str(c.name).begins_with("DressingArt")):
				continue
			var mi := c as MeshInstance3D
			if mi.mesh.surface_get_material(0) != HSArtProps.material(HSArtProps.ART):
				continue
			for v: Vector3 in mi.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
				corners += 1
				var p := Vector3(-v.x if lvl.mirrored else v.x, v.y, v.z)
				for box: AABB in boxes:
					if box.grow(-0.002).has_point(p):
						buried += 1
						break
		assert_gt(corners, 300, "pictures are drawn (seed %d)" % seed_value)
		assert_eq(buried, 0, "no picture's corner is inside a wall (seed %d)" % seed_value)
