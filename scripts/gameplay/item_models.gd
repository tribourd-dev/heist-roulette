class_name ItemModels
extends RefCounted
## Models for carryable items (#262): the van tools and the loot bags. Made in the
## ComfyUI asset pipeline outside this repo, snapped onto the shared palette
## (docs/ASSET_MANIFEST.md). An id without a model (or a model that isn't there,
## e.g. a Git LFS pointer) returns null and the caller keeps its box.
##
## Every model's pivot is at the bottom centre, +Y up, in metres.
## Obstacle models (OBSTACLES) are fitted to their obstacle's box instead.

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
	"pistol": "tool_pistol.glb",
	"taser": "tool_taser.glb",
	# Placeholder (#259): the smoke canister until the thermal charge's own model (ASSET_MANIFEST).
	"thermal_charge": "tool_smoke.glb",
	"bag": "loot_bag.glb",
	"bag_light": "loot_bag_light.glb",
	"crate": "loot_crate.glb",
	"cash_box": "loot_cash_box.glb",
	# Obstacles (#271, dressed by obstacle_dress.gd): front +Z, fitted to their box.
	"pay_phone": "kit_pay_phone.glb",
	"tape_recorder": "kit_tape_recorder.glb",
	"security_panel": "kit_security_panel.glb",
	"safe": "kit_safe.glb",
	"vault_door": "big_vault_door.glb",
	"fp_glove": "fp_glove.glb",  # first-person hands (#69): a right glove, fingers up, knuckles +Z
	# Locker masks (#282, worn via mask_models.gd): front +Z, pivot bottom centre.
	"mask_plain": "mask_plain.glb",
	"mask_clown": "mask_clown.glb",
	"mask_skull": "mask_skull.glb",
	"mask_fox": "mask_fox.glb",
	"mask_gold": "mask_gold.glb",
	"mask_mirror": "mask_mirror.glb",
	"mask_neon": "mask_neon.glb",
	"mask_graduate": "mask_graduate.glb",
	"mask_crown": "mask_crown.glb",
	# Bank furniture (#70), dressed over a level's boxes and props (obstacle_dress.gd).
	"kit_bank_counter": "kit_bank_counter.glb",
	"kit_bank_desk": "kit_bank_desk.glb",
	"kit_pillar": "kit_pillar.glb",
	"kit_lockers": "kit_lockers.glb",
	"kit_cafe_table": "kit_cafe_table.glb",
	"prop_bin": "prop_bin.glb",
	"prop_plant": "prop_plant.glb",
	"prop_office_chair": "prop_office_chair.glb",
	# Jewelry, casino and depot furniture (#118, #287).
	"kit_card_table": "kit_card_table.glb",
	"kit_slot_machine": "kit_slot_machine.glb",
	"kit_cash_cart": "kit_cash_cart.glb",
	"kit_guard_booth": "kit_guard_booth.glb",
	"kit_boxes": "kit_boxes.glb",
	"kit_display_base": "kit_display_base.glb",
	"kit_shelves_stocked": "kit_shelves_stocked.glb",
	# Wall decor (#70 part B), flat on walls (level.gd _decor).
	"prop_painting": "prop_painting.glb",
	"prop_wall_clock": "prop_wall_clock.glb",
	"prop_bank_emblem": "prop_bank_emblem.glb",
}
## Models fitted to a box in the level (obstacles, #271; furniture, #70), not
## shown at their own size.
const OBSTACLES: Array[String] = ["pay_phone", "tape_recorder", "security_panel", "safe", "vault_door",
	"kit_bank_counter", "kit_bank_desk", "kit_pillar", "kit_lockers", "kit_cafe_table",
	"prop_bin", "prop_plant", "prop_office_chair", "prop_painting", "prop_wall_clock", "prop_bank_emblem",
	"kit_card_table", "kit_slot_machine", "kit_cash_cart", "kit_guard_booth", "kit_boxes", "kit_display_base",
	"kit_shelves_stocked"]
## Models that keep their own colour map instead of the shared palette (CC0
## downloads, #267): Kenney's Blaster Kit. The material passed in still gets
## used (tool skins), with the model's own texture put on it.
const OWN_TEXTURE: Array[String] = ["pistol", "taser"]
## Scale and turn (yaw) for models made at another size or facing (#267): the
## blasters are 0.5-0.8 m long; ours are hand-sized. Both already point -Z (forward).
const FIT := {"pistol": [0.3, 0.0], "taser": [0.45, 0.0]}
const PALETTE := preload("res://assets/materials/shared/mat_palette.tres")
## How far below an item's origin its model's bottom sits (#265), so it rests on
## what it lies on instead of being centred (a tall spreader sank into the rack,
## a flat EMP floated). Loot lies with its origin 0.25 m up (level.gd, carryable
## REST_HEIGHT); tools 0.2 m above the rack top and 0.25 m above a floor.
const LOOT_SEAT := 0.25
const TOOL_SEAT := 0.23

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
	var mat: Material = material if material != null else PALETTE
	if id in OWN_TEXTURE:
		var tex := own_texture(node)
		if material == null:
			mat = PALETTE.duplicate()
		if tex != null and mat is StandardMaterial3D:
			(mat as StandardMaterial3D).albedo_texture = tex
	set_material(node, mat)
	if FIT.has(id):
		var holder := Node3D.new()
		holder.name = node.name
		node.scale = Vector3.ONE * float(FIT[id][0])
		node.rotation.y = float(FIT[id][1])
		holder.add_child(node)
		# Pivot at the bottom centre, like the others.
		var box := bounds(holder)
		node.position = -Vector3(box.get_center().x, box.position.y, box.get_center().z)
		return holder
	return node


## The first albedo texture on any mesh under `node` (its own material), or null.
static func own_texture(node: Node) -> Texture2D:
	for mi: MeshInstance3D in node.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh == null:
			continue
		for i in mi.mesh.get_surface_count():
			var m := mi.mesh.surface_get_material(i) as BaseMaterial3D
			if m != null and m.albedo_texture != null:
				return m.albedo_texture
	return null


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


## Put `model` (a child of an item) so its footprint is centred on the item and
## its bottom is `seat` below the item's origin. Returns the model's height.
static func seat(model: Node3D, seat_depth: float) -> float:
	var box := bounds(model)
	var c := box.get_center()
	model.position = Vector3(-c.x, -seat_depth - box.position.y, -c.z)
	return box.size.y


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
