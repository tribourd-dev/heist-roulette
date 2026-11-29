extends "res://scripts/gameplay/carryable.gd"
## A tool from the van (M4): the second kind of carryable after loot. It shares
## the one hand slot with loot, never slows you and is never secured. Which tool
## it is: `tool_id`, a key of Tools.DEFS.

var tool_id := "drill"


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
