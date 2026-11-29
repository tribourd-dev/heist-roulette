extends GutTest
## The asset pipeline (#67): the sample model and texture under assets/ import
## end to end with the project's importer defaults. If these fail with an LFS
## message, the checkout has pointer files: run `git lfs pull`.

const MODEL := "res://assets/models/shared/sample_crate.glb"
const TEXTURE := "res://assets/textures/shared/sample_checker.png"


func _not_a_pointer(path: String) -> void:
	var f := FileAccess.open(path, FileAccess.READ)
	assert_not_null(f, path)
	if f:
		var head := f.get_buffer(32).get_string_from_ascii()
		assert_false(head.begins_with("version https://git-lfs"), "%s is an LFS pointer: run `git lfs pull`" % path)


func test_sample_files_are_real_binaries() -> void:
	_not_a_pointer(MODEL)
	_not_a_pointer(TEXTURE)


func test_sample_model_imports() -> void:
	var scene := load(MODEL) as PackedScene
	assert_not_null(scene, "imported as a scene")
	var root := scene.instantiate()
	add_child_autofree(root)
	var meshes := root.find_children("*", "MeshInstance3D", true, false)
	assert_eq(meshes.size(), 1)
	var aabb: AABB = (meshes[0] as MeshInstance3D).get_aabb()
	assert_almost_eq(aabb.size, Vector3.ONE, Vector3(0.01, 0.01, 0.01), "a 1 m crate")


func test_sample_texture_uses_3d_defaults() -> void:
	var tex := load(TEXTURE) as Texture2D
	assert_not_null(tex)
	assert_eq(tex.get_size(), Vector2(64, 64))
	var cfg := ConfigFile.new()
	assert_eq(cfg.load(TEXTURE + ".import"), OK)
	assert_eq(cfg.get_value("params", "compress/mode"), 2, "VRAM compressed (project default)")
	assert_true(cfg.get_value("params", "mipmaps/generate"))
