extends "res://scripts/gameplay/carryable.gd"
## A tool from the van (M4): the second kind of carryable after loot. It shares
## the one hand slot with loot, never slows you and is never secured. Which tool
## it is: `tool_id`, a key of Tools.DEFS.

var tool_id := "drill"
## Synced. Jammer only: seconds until it can be used again (#45). It belongs to the
## item, so handing the jammer over keeps the recharge.
var recharge_left := 0.0


func extra_sync() -> Array[String]:
	return [".:recharge_left"]


func reset() -> void:
	super()
	recharge_left = 0.0


func _physics_process(delta: float) -> void:
	super(delta)
	if recharge_left > 0.0 and multiplayer.is_server():
		recharge_left = maxf(0.0, recharge_left - delta)


func pickup_prompt() -> String:
	return "Pick up " + Tools.name_of(tool_id)


func describe() -> String:
	return Tools.name_of(tool_id).to_lower()


func _build_visual() -> void:
	var mesh := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(0.45, 0.2, 0.3)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Tools.color_of(tool_id)
	box.material = mat
	mesh.mesh = box
	add_child(mesh)

	var tag := Label3D.new()
	tag.text = Tools.name_of(tool_id)
	tag.font_size = 40
	tag.outline_size = 10
	tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	tag.position.y = 0.3
	add_child(tag)
