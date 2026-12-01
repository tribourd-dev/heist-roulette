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
## The unskinned tint: the tool's colour on the box, white on a palette model.
var _base_color := Color.WHITE
## The palette texture of a model tool, restored when a skin comes off.
var _palette_tex: Texture2D
var _tag: Label3D
var _hidden_for_me := false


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
	_hold_weapon()
	_update_tag()
	if _mat == null:
		return
	var mine := carried_by != 0 and carried_by == multiplayer.get_unique_id()
	var look: Dictionary = Unlocks.tool_skin_look(Profile.data.get("equipped", {}).get("tool_skins", []), tool_id) if mine else {}
	if look.is_empty() == (not _skinned):
		return
	apply_skin(look)


## The name label floats over a tool only while the local player aims at it
## (the HUD prompt names it too): thirteen labels on the rack overlapped.
func _update_tag() -> void:
	if _tag == null:
		return
	_tag.visible = carried_by == 0 and is_aimed_at_by(_local_player())
	if _tag.visible:
		_tag.text = display_name()  # the lemon says so (#336)


## Is `p` (a player, or null) aiming at this tool right now?
func is_aimed_at_by(p: Node) -> bool:
	return p != null and p.get("aim_target") == "item:" + name


func _local_player() -> Node:
	if heist == null or heist.players_root == null or multiplayer.multiplayer_peer == null:
		return null
	return heist.players_root.get_node_or_null(str(multiplayer.get_unique_id()))


## Weapons (#267) are held in the right hand, pointing where the carrier
## faces, raised to eye level along their view while they aim (synced
## `aiming`). The carrier's own copy only casts a shadow: they see HeldView.
func _hold_weapon() -> void:
	if not tool_id in Weapons.WEAPON_IDS or heist == null:
		return
	# Held in front of the face, its pick-up sphere would catch the carrier's
	# own interact ray (and anyone's aim): off while carried.
	for c in get_children():
		if c is CollisionShape3D:
			(c as CollisionShape3D).disabled = carried_by != 0
	var mine := carried_by != 0 and carried_by == multiplayer.get_unique_id()
	if mine != _hidden_for_me:
		_hidden_for_me = mine
		for g: GeometryInstance3D in find_children("*", "GeometryInstance3D", true, false):
			if g != _tag:
				g.cast_shadow = (GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY if mine
						else GeometryInstance3D.SHADOW_CASTING_SETTING_ON)
	if carried_by == 0:
		rotation = Vector3.ZERO
		return
	var carrier: Node3D = heist.get_player(carried_by)
	if carrier == null:
		return
	var head := carrier.get_node_or_null("Head") as Node3D
	global_transform = hand_transform(carrier.global_transform,
		head.global_transform if head != null else carrier.global_transform, (carrier.get("aiming") == true))


## Pure: where a weapon sits for a carrier (body and head transforms), held low
## at the hip or raised along the view while aiming.
static func hand_transform(body: Transform3D, head: Transform3D, is_aiming: bool) -> Transform3D:
	if is_aiming:
		return Transform3D(head.basis, head * Vector3(0.14, -0.12, -0.42))
	var low := Basis(body.basis.x, deg_to_rad(-12.0)) * body.basis
	return Transform3D(low, body * Vector3(0.28, 1.08, -0.32))


## Put a tool skin's look on (or, with {}, take it off).
func apply_skin(look: Dictionary) -> void:
	_skinned = not look.is_empty()
	_mat.albedo_color = look.get("color", _base_color)
	_mat.metallic = look.get("metal", 0.0)
	if _palette_tex != null:
		# On a palette model a skin is one solid finish, not a tint over every swatch.
		_mat.albedo_texture = null if _skinned else _palette_tex
		_mat.roughness = (0.35 if _mat.metallic > 0.5 else 0.6) if _skinned else ItemModels.PALETTE.roughness


## The material the held view (#262) shares, so a tool skin shows in your hands too.
func model_material() -> Material:
	return _mat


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
	return tr("Pick up %s") % display_name()


## Its name, with "(lemon)" when it's tonight's lemon (#336).
func display_name() -> String:
	var lemons := get_tree().get_first_node_in_group("lemon_tools") if is_inside_tree() else null
	if lemons != null and lemons.sticker == tool_id:  # what the sticker says (#341: it can lie)
		return tr("%s (lemon)") % Tools.name_of(tool_id)
	return Tools.name_of(tool_id)


func describe() -> String:
	var n := display_name().to_lower()
	if tool_id == "taser":
		return tr("%s (%d charges)") % [n, charges] if charges > 0 else tr("%s (empty)") % n
	return tr("%s (card loaded)") % n if card else n


func _build_visual() -> void:
	var top := 0.3
	# A generated model when there is one (#262); a tint on it is a tool skin.
	_mat = ItemModels.PALETTE.duplicate() as StandardMaterial3D
	var model := ItemModels.make(tool_id, _mat)
	if model != null:
		model.name = "Model"
		_palette_tex = _mat.albedo_texture
		var height := ItemModels.seat(model, ItemModels.TOOL_SEAT)  # resting on the rack or floor
		add_child(model)
		top = height - ItemModels.TOOL_SEAT + 0.15
	else:
		var mesh := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(0.45, 0.2, 0.3)
		_mat = StandardMaterial3D.new()
		_base_color = Tools.color_of(tool_id)
		_mat.albedo_color = _base_color
		box.material = _mat
		mesh.mesh = box
		add_child(mesh)

	var tag := Label3D.new()
	tag.text = Tools.name_of(tool_id)
	tag.font_size = 32
	tag.outline_size = 8
	tag.visibility_range_end = 4.0
	tag.visible = false  # shown only while you aim at it (_update_tag): a rack of labels is a jumble
	tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	tag.position.y = top
	add_child(tag)
	_tag = tag
