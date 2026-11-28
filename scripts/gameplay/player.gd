extends CharacterBody3D
## A crew member. Each player's own machine controls its movement (it is the
## node's multiplayer authority); MultiplayerSynchronizer sends position/rotation
## to everyone else. Game state like loot and alarms will stay host-authoritative.

const SPEED := 6.0
const ACCEL := 45.0
const GRAVITY := 20.0

@onready var _mesh: MeshInstance3D = $Mesh
@onready var _label: Label3D = $NameLabel

var _bot_time := 0.0


func _enter_tree() -> void:
	# The node is named after the owning peer id (set by the host when spawning).
	set_multiplayer_authority(name.to_int())


func _ready() -> void:
	var id := name.to_int()
	_label.text = "Host" if id == 1 else "Crew %d" % (id % 1000)
	if is_multiplayer_authority():
		_label.text += " (you)"
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color_for_peer(id)
	_mesh.material_override = mat


static func color_for_peer(id: int) -> Color:
	# Golden-ratio hue spacing gives distinct colours without a lookup table.
	return Color.from_hsv(fmod(id * 0.618034, 1.0), 0.65, 0.95)


func _physics_process(delta: float) -> void:
	if not is_multiplayer_authority():
		return

	var input := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	if Network.dev_bot:
		_bot_time += delta
		input = Vector2(cos(_bot_time), sin(_bot_time))  # walk in a circle for tests

	var dir := Vector3(input.x, 0.0, input.y)
	velocity.x = move_toward(velocity.x, dir.x * SPEED, ACCEL * delta)
	velocity.z = move_toward(velocity.z, dir.z * SPEED, ACCEL * delta)
	velocity.y = 0.0 if is_on_floor() else velocity.y - GRAVITY * delta
	move_and_slide()

	if dir.length_squared() > 0.01:
		rotation.y = lerp_angle(rotation.y, atan2(-dir.x, -dir.z), 1.0 - exp(-15.0 * delta))

	if global_position.y < -10.0:
		global_position = Vector3(0, 1, 0)
		velocity = Vector3.ZERO
