extends Area3D
## A bag of loot. The host decides who carries it (carried_by = peer id, 0 for
## nobody) and whether it's been secured in the van. While carried, every peer
## draws it on the carrier's back.

const NetUtil := preload("res://scripts/net_util.gd")

var heist   # heist.gd, set by the level builder
var value := 2500
## "vault" or "drawer" (office cash drawer), for objectives like drawer_thief.
var kind := "vault"
var home := Vector3.ZERO

# Synced
var carried_by := 0
var secured := false


func _ready() -> void:
	home = position
	collision_layer = 4  # "interactables": found by the player's interact ray
	collision_mask = 0
	monitoring = false
	set_meta("interact_id", "bag:" + name)

	var shape := CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = 0.4
	shape.shape = sphere
	add_child(shape)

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

	NetUtil.add_sync(self, [".:position", ".:carried_by", ".:secured"])


func reset() -> void:
	carried_by = 0
	secured = false
	position = home


func _process(_delta: float) -> void:
	if carried_by == 0 or heist == null:
		return
	var carrier: Node3D = heist.get_player(carried_by)
	if carrier:
		global_position = carrier.global_position + carrier.global_basis.z * 0.45 + Vector3.UP * 1.0
