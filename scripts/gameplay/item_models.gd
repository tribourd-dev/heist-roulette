class_name ItemModels
extends RefCounted
## Models for carryable items (#262): the van tools and the loot bags. Made in the
## ComfyUI asset pipeline outside this repo, snapped onto the shared palette
## (docs/ASSET_MANIFEST.md). An id without a model (or a model that isn't there,
## e.g. a Git LFS pointer) returns null and the caller keeps its box.
##
## Every model's pivot is at the bottom centre, +Y up, in metres.

const DIR := "res://assets/models/shared/"
## Item id (a Tools.DEFS key, or a loot bag id) -> model file.
const FILES := {
	"drill": "tool_drill.glb",
	"laptop": "tool_laptop.glb",
	"lockpicks": "tool_lockpicks.glb",
	"bolt_cutters": "tool_bolt_cutters.glb",
	"glass_cutter": "tool_glass_cutter.glb",
	"jammer": "tool_jammer.glb",
	"keycard_cloner": "tool_keycard_cloner.glb",
	"spreader": "tool_spreader.glb",
	"emp": "tool_emp.glb",
	"smoke": "tool_smoke.glb",
	"bag": "loot_bag.glb",
	"bag_light": "loot_bag_light.glb",
	"crate": "loot_crate.glb",
	"cash_box": "loot_cash_box.glb",
}
const PALETTE := preload("res://assets/materials/shared/mat_palette.tres")

## id -> loaded scene, or null when it failed (e.g. a Git LFS pointer): tried once.
static var _scenes := {}


static func has_model(id: String) -> bool:
	return _scene(id) != null


static func _scene(id: String) -> PackedScene:
	if not FILES.has(id):
		return null
	if not _scenes.has(id):
		var path: String = DIR + FILES[id]
		_scenes[id] = load(path) as PackedScene if ResourceLoader.exists(path) else null
	return _scenes[id]


## A new instance of id's model with `material` (default: the shared palette) on
## every mesh, or null if there is none.
static func make(id: String, material: Material = null) -> Node3D:
	var scene := _scene(id)
	if scene == null:
		return null
	var node := scene.instantiate() as Node3D
	if node == null:
		return null
	set_material(node, material if material != null else PALETTE)
	return node


static func set_material(node: Node, material: Material) -> void:
	if node is MeshInstance3D:
		(node as MeshInstance3D).material_override = material
	for c in node.get_children():
		set_material(c, material)


static func set_shadows(node: Node, on: bool) -> void:
	if node is GeometryInstance3D:
		(node as GeometryInstance3D).cast_shadow = (GeometryInstance3D.SHADOW_CASTING_SETTING_ON if on
				else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
	for c in node.get_children():
		set_shadows(c, on)


## The bounding box of every mesh under `node`, in node's own space.
static func bounds(node: Node3D) -> AABB:
	var box := AABB()
	var first := true
	for mi: MeshInstance3D in node.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh == null:
			continue
		var rel := node.global_transform.affine_inverse() * mi.global_transform if node.is_inside_tree() \
				else _local_to(node, mi)
		var b: AABB = rel * mi.mesh.get_aabb()
		box = b if first else box.merge(b)
		first = false
	return box


static func _local_to(root: Node3D, n: Node3D) -> Transform3D:
	var t := Transform3D.IDENTITY
	var cur: Node = n
	while cur != null and cur != root:
		if cur is Node3D:
			t = (cur as Node3D).transform * t
		cur = cur.get_parent()
	return t
