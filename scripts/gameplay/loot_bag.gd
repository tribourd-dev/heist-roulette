extends Area3D
## A bag of loot. The host decides who carries it (carried_by = peer id, 0 for
## nobody) and whether it's been secured in the van. While carried, every peer
## draws it on the carrier's back. When thrown (launch()), the host simulates
## its arc until it lands; its position is synced, so everyone sees the flight.

const NetUtil := preload("res://scripts/net_util.gd")

var heist   # heist.gd, set by the level builder
var value := 2500
## "vault" or "drawer" (office cash drawer), for objectives like drawer_thief.
var kind := "vault"
var home := Vector3.ZERO

const GRAVITY := 18.0
const REST_HEIGHT := 0.25  # centre height when lying on a surface

# Synced
var carried_by := 0
var secured := false
## In the air after a throw. Can't be grabbed until it lands.
var flying := false

var _velocity := Vector3.ZERO  # host only, while flying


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

	NetUtil.add_sync(self, [".:position", ".:carried_by", ".:secured", ".:flying"])


func reset() -> void:
	carried_by = 0
	secured = false
	flying = false
	_velocity = Vector3.ZERO
	position = home


## Host: throw the bag from `from` with `velocity`.
func launch(from: Vector3, velocity: Vector3) -> void:
	carried_by = 0
	global_position = from
	_velocity = velocity
	flying = true


## Host: simple ballistic flight against the world (collision layer 1). Rests on
## anything flat enough; a wall stops it sideways and it drops.
func _physics_process(delta: float) -> void:
	if not flying or not multiplayer.is_server():
		return
	_velocity.y -= GRAVITY * delta
	var from := global_position
	var to := from + _velocity * delta
	var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, 1))
	if hit.is_empty():
		global_position = to
	elif hit.normal.y > 0.6:
		_land(hit.position + Vector3.UP * (REST_HEIGHT - 0.03))
		return
	else:
		global_position = hit.position + hit.normal * 0.3
		_velocity.x = 0.0
		_velocity.z = 0.0
	if global_position.y < -5.0:  # fell out of the world somehow
		_land(home)


func _land(pos: Vector3) -> void:
	global_position = pos
	_velocity = Vector3.ZERO
	flying = false


func _process(_delta: float) -> void:
	if carried_by == 0 or heist == null:
		return
	var carrier: Node3D = heist.get_player(carried_by)
	if carrier:
		global_position = carrier.global_position + carrier.global_basis.z * 0.45 + Vector3.UP * 1.0
