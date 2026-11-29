extends "res://scripts/gameplay/carryable.gd"
## A bag of loot: the first kind of carryable. Adds its value, its kind
## ("vault" or "drawer") and whether it has been secured in the van. Carrying
## loot slows you down (player.gd); only loot can be secured (heist.gd).

var value := 2500
## "vault" or "drawer" (office cash drawer), for objectives like drawer_thief.
var kind := "vault"

# Synced
var secured := false


func reset() -> void:
	super.reset()
	secured = false


func is_pickable() -> bool:
	return super.is_pickable() and not secured


func pickup_prompt() -> String:
	return "Grab loot ($%s)" % heist.money(value)


func describe() -> String:
	return "loot ($%s)" % heist.money(value)


func extra_sync() -> Array[String]:
	return [".:secured"]


func _build_visual() -> void:
	var mesh := MeshInstance3D.new()
	var bag_mesh := BoxMesh.new()
	bag_mesh.size = Vector3(0.6, 0.45, 0.4)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.2, 0.32, 0.18)
	bag_mesh.material = mat
	mesh.mesh = bag_mesh
	add_child(mesh)

	var tag := Label3D.new()
	tag.text = "$"
	tag.font_size = 96
	tag.outline_size = 16
	tag.modulate = Color(1, 0.85, 0.2)
	tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	tag.position.y = 0.45
	add_child(tag)
