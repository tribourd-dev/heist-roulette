extends GutTest
## Scene validation (Phase 4): every scene under res://scenes loads and
## instantiates (all but main.tscn also enter the tree), and every script under
## res://scripts loads and parses. main.tscn's _ready is the smoke test's job.
## Catches broken resource paths, missing .uid links and parse errors that only
## show up when a rarely used scene is opened.


func _files(dir: String, ext: String) -> Array[String]:
	var out: Array[String] = []
	for f in DirAccess.get_files_at(dir):
		if f.ends_with(ext):
			out.append(dir.path_join(f))
	for d in DirAccess.get_directories_at(dir):
		out.append_array(_files(dir.path_join(d), ext))
	return out


func test_every_scene_instantiates() -> void:
	var scenes := _files("res://scenes", ".tscn")
	assert_gt(scenes.size(), 5, "found the scenes")
	for path in scenes:
		var packed := load(path) as PackedScene
		assert_not_null(packed, "loads: " + path)
		if packed == null:
			continue
		assert_true(packed.can_instantiate(), "can instantiate: " + path)
		# Main runs the whole game on _ready (networking, menus): loading and
		# instantiating it is checked, adding it to the tree is the smoke test's job.
		if path.ends_with("main.tscn"):
			var inst := packed.instantiate()
			assert_not_null(inst, path)
			inst.free()
			continue
		var node := packed.instantiate()
		add_child_autofree(node)
		assert_true(node.is_inside_tree(), "in the tree: " + path)


func test_every_script_compiles() -> void:
	var scripts := _files("res://scripts", ".gd")
	assert_gt(scripts.size(), 50, "found the scripts")
	for path in scripts:
		var s := load(path) as GDScript
		assert_not_null(s, "loads: " + path)
		if s != null:
			assert_true(s.can_instantiate() or s.is_abstract(), "compiles: " + path)
