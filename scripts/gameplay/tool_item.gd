extends "res://scripts/gameplay/carryable.gd"
## A tool from the van (M4): the second kind of carryable after loot. It shares
## the one hand slot with loot, never slows you and is never secured. Which tool
## it is: `tool_id`, a key of Tools.DEFS.

var tool_id := "drill"
## Synced. Jammer only: seconds until it can be used again (#45). It belongs to the
## item, so handing the jammer over keeps the recharge.
var recharge_left := 0.0
## Synced. Consumables (EMP, smoke): 1 until thrown, then spent until Play again.
var charges := 1
## Synced. Keycard cloner: a card is loaded (from a staff member) and not used yet.
var card := false

var _mat: StandardMaterial3D
var _skinned := false


func extra_sync() -> Array[String]:
	return [".:recharge_left", ".:charges", ".:card"]


func reset() -> void:
	super()
	recharge_left = 0.0
	charges = Weapons.TASER_CHARGES if tool_id == "taser" else 1
	card = false
	visible = true


func _physics_process(delta: float) -> void:
	super(delta)
	if recharge_left > 0.0 and multiplayer.is_server():
		recharge_left = maxf(0.0, recharge_left - delta)


## Tool skins (#78) only change how it looks in *your* hands.
func _process(delta: float) -> void:
	super(delta)
	if is_consumable():
		visible = charges > 0
	if _mat == null:
		return
	var mine := carried_by != 0 and carried_by == multiplayer.get_unique_id()
	var look: Dictionary = Unlocks.tool_skin_look(Profile.data.get("equipped", {}).get("tool_skins", []), tool_id) if mine else {}
	if look.is_empty() == (not _skinned):
		return
	_skinned = not look.is_empty()
	_mat.albedo_color = look.get("color", Tools.color_of(tool_id))
	_mat.metallic = look.get("metal", 0.0)


func is_consumable() -> bool:
	return tool_id in Tools.CONSUMABLES


## A spent consumable is gone until Play again.
func is_pickable() -> bool:
	return super.is_pickable() and not (is_consumable() and charges <= 0)


func _on_landed() -> void:
	if is_consumable() and charges > 0 and thrown_by != 0 and heist != null:
		charges = 0
		heist.spawn_effect(tool_id, global_position, thrown_by)


func pickup_prompt() -> String:
	return tr("Pick up %s") % Tools.name_of(tool_id)


func describe() -> String:
	var n := Tools.name_of(tool_id).to_lower()
	if tool_id == "taser":
		return tr("%s (%d charges)") % [n, charges] if charges > 0 else tr("%s (empty)") % n
	return tr("%s (card loaded)") % n if card else n


func _build_visual() -> void:
	var mesh := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(0.45, 0.2, 0.3)
	_mat = StandardMaterial3D.new()
	_mat.albedo_color = Tools.color_of(tool_id)
	box.material = _mat
	mesh.mesh = box
	add_child(mesh)

	var tag := Label3D.new()
	tag.text = Tools.name_of(tool_id)
	tag.font_size = 32
	tag.outline_size = 8
	tag.visibility_range_end = 4.0  # only up close: ten labels at once are unreadable
	tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	tag.position.y = 0.3
	add_child(tag)
