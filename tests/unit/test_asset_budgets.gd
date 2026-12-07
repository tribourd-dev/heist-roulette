extends GutTest
## Art budgets (#148, art spec "Budgets"): every model under assets/models has a
## triangle guide, chosen by its name prefix; and the shared palette and
## materials exist. The guide is not a cap (owner's decision, 2026-12-02): models
## over it are listed in the test output and nothing fails.

## Name prefix -> guide triangles. Models without a known prefix use DEFAULT.
const BUDGETS := {"char_": 3000, "mask_": 600, "tool_": 800, "loot_": 400, "prop_": 300,
	"kit_": 1500, "big_": 5000, "hs_dressing_": 25000, "hs_room_props": 3000, "hs_public_props": 24000,
	"hs_mineshaft": 45000}  # the mineshaft's kit (#863, #870, #872): 83 kinds in one file, about 38k triangles. The second pass spent them on depth: walls of separate boulders, roofs of hanging blocks, the seam's cleat, the footing's form marks. hs_public_props: #619, 112 kinds in one file, about 19k triangles
const DEFAULT := 5000


static func budget_for(file_name: String) -> int:
	for prefix: String in BUDGETS:
		if file_name.begins_with(prefix):
			return BUDGETS[prefix]
	return DEFAULT


static func triangles(node: Node) -> int:
	var n := 0
	if node is MeshInstance3D and node.mesh:
		var mesh: Mesh = node.mesh
		for s in mesh.get_surface_count():
			var arrays := mesh.surface_get_arrays(s)
			var idx = arrays[Mesh.ARRAY_INDEX]
			n += (idx.size() if idx != null and idx.size() > 0 else arrays[Mesh.ARRAY_VERTEX].size()) / 3
	for c in node.get_children():
		n += triangles(c)
	return n


func test_budget_by_prefix() -> void:
	assert_eq(budget_for("mask_clown.glb"), 600)
	assert_eq(budget_for("tool_drill.glb"), 800)
	assert_eq(budget_for("sample_crate.glb"), DEFAULT)


func test_models_load_and_report_triangles() -> void:
	var over: Array[String] = []
	var checked := 0
	for dir in DirAccess.get_directories_at("res://assets/models"):
		var path := "res://assets/models".path_join(dir)
		for f in DirAccess.get_files_at(path):
			if not f.ends_with(".glb"):
				continue
			var scene := load(path.path_join(f)) as PackedScene
			if scene == null:
				continue  # LFS pointer: test_assets.gd explains that one
			var inst := scene.instantiate()
			var tris := triangles(inst)
			inst.free()
			checked += 1
			if tris > budget_for(f):
				over.append("%s: %d triangles (guide %d)" % [f, tris, budget_for(f)])
	assert_gt(checked, 0, "found models to check")
	for line in over:
		gut.p("over the guide: " + line)
	pass_test("%d models counted, %d over the guide (docs/art/style-guide.md)" % [checked, over.size()])


func test_shared_palette_and_materials() -> void:
	var tex := load("res://assets/textures/shared/palette.png") as Texture2D
	assert_not_null(tex)
	assert_eq(tex.get_size(), Vector2(256, 256), "16x16 swatches of 16 px")
	for m in ["mat_palette", "mat_palette_emissive", "mat_glass"]:
		assert_not_null(load("res://assets/materials/shared/%s.tres" % m), m)
