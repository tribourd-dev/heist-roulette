class_name MaskModels
extends RefCounted
## Generated locker masks (#282): puts a mask's model (ItemModels "mask_*", made
## in the local ComfyUI pipeline and snapped onto the shared palette) on a mask
## node, in place of player.gd's programmer-art shapes. Used by
## player.gd apply_mask_look, so the capsule's mask, the crew body's (#68) and
## anything else that builds a mask get it. Without the model (headless is fine;
## a Git LFS pointer isn't) it returns false and the shapes are built instead.

## The model's width on a mask node: full-head masks (they enclose the head), a
## bit wider than the old 0.5 m box mask on the capsule; the crew body scales its
## mask node down to the cartoon head (ToonBody, #332).
const WIDTH := 0.72
## Metal looks stay readable without reflections around (gold read as brown).
const MAX_METAL := 0.45


static func apply(mesh_node: MeshInstance3D, look: Dictionary) -> bool:
	var model: Node3D
	var design: String = look.get("design", "")
	if not design.is_empty():
		model = preload("res://scripts/gameplay/heist_mask_art.gd").make(design)
	else:
		var id: String = look.get("model", "")
		if id.is_empty() or not ItemModels.has_model(id):
			return false
		model = ItemModels.make(id, material_for(look))
	if model == null:
		return false
	model.name = "MaskModel"
	var b := ItemModels.bounds(model)
	var s := WIDTH / maxf(b.size.x, 0.001)
	model.scale = Vector3.ONE * s
	model.rotation.y = PI  # models face +Z; a mask node faces -Z (forward)
	# Centred on the node (where the old shapes were centred).
	var c := b.get_center() * s
	model.position = Vector3(c.x, -c.y, c.z)  # rotated half a turn: x and z flip
	mesh_node.mesh = null
	mesh_node.add_child(model)
	# Our own mask is shadow-only (first person): child meshes don't inherit that.
	match_shadow(mesh_node)
	return true


## Gives every mesh under `mesh_node` the node's own shadow casting mode.
static func match_shadow(mesh_node: GeometryInstance3D) -> void:
	for gi: GeometryInstance3D in mesh_node.find_children("*", "GeometryInstance3D", true, false):
		gi.cast_shadow = mesh_node.cast_shadow


## The shared palette with the look's finish: some shine, and a glow that keeps
## each swatch's own colour (the neon visor stays black, its stripe glows).
static func material_for(look: Dictionary) -> StandardMaterial3D:
	var mat := ItemModels.PALETTE.duplicate() as StandardMaterial3D
	var metal: float = look.get("metal", 0.0)
	if metal > 0.0:
		mat.metallic = minf(metal, MAX_METAL)
		mat.roughness = 0.35
	var glow: float = look.get("glow", 0.0)
	if glow > 0.0:
		mat.emission_enabled = true
		mat.emission = Color.WHITE
		mat.emission_texture = mat.albedo_texture
		mat.emission_energy_multiplier = glow * 0.15  # more washes the mask out white
	return mat
