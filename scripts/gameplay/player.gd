extends CharacterBody3D
## A first-person crew member. Each player's own machine controls its movement
## and view (it is the node's multiplayer authority); MultiplayerSynchronizer
## sends position, body yaw and head pitch to everyone else.
## Game state like loot and alarms will stay host-authoritative.

const WALK_SPEED := 4.5
const SPRINT_SPEED := 7.0
const ACCEL := 40.0
const GRAVITY := 20.0
const JUMP_VELOCITY := 6.0
const MOUSE_SENSITIVITY := 0.0025
const MAX_PITCH := deg_to_rad(85.0)

@onready var _body: MeshInstance3D = $Body
@onready var _head: Node3D = $Head
@onready var _mask: MeshInstance3D = $Head/Mask
@onready var _camera: Camera3D = $Head/Camera3D
@onready var _label: Label3D = $NameLabel

var _bot_time := 0.0


func _enter_tree() -> void:
	# The node is named after the owning peer id (set by the host when spawning).
	set_multiplayer_authority(name.to_int())


func _ready() -> void:
	var id := name.to_int()
	_label.text = "Host" if id == 1 else "Crew %d" % (id % 1000)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color_for_peer(id)
	_body.material_override = mat

	if is_multiplayer_authority():
		# Our own body: invisible to us but still casts a shadow; we look through the head camera.
		_body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		_mask.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		_label.hide()
		_camera.make_current()
	else:
		_camera.current = false


static func color_for_peer(id: int) -> Color:
	# Golden-ratio hue spacing gives distinct colours without a lookup table.
	return Color.from_hsv(fmod(id * 0.618034, 1.0), 0.65, 0.95)


func _unhandled_input(event: InputEvent) -> void:
	if not is_multiplayer_authority():
		return
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		rotate_y(-event.relative.x * MOUSE_SENSITIVITY)
		_head.rotation.x = clampf(_head.rotation.x - event.relative.y * MOUSE_SENSITIVITY, -MAX_PITCH, MAX_PITCH)


func _physics_process(delta: float) -> void:
	if not is_multiplayer_authority():
		return

	var controls_active := Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
	var input := Vector2.ZERO
	if controls_active:
		input = Input.get_vector("move_left", "move_right", "move_up", "move_down")
	if Network.dev_bot:
		_bot_time += delta
		rotation.y = _bot_time * 0.8  # turn slowly while walking forward
		input = Vector2(0, -1)

	var dir := transform.basis * Vector3(input.x, 0.0, input.y)
	var speed := SPRINT_SPEED if controls_active and Input.is_action_pressed("sprint") else WALK_SPEED
	velocity.x = move_toward(velocity.x, dir.x * speed, ACCEL * delta)
	velocity.z = move_toward(velocity.z, dir.z * speed, ACCEL * delta)

	if is_on_floor():
		velocity.y = JUMP_VELOCITY if controls_active and Input.is_action_just_pressed("jump") else 0.0
	else:
		velocity.y -= GRAVITY * delta
	move_and_slide()

	if global_position.y < -10.0:
		global_position = Vector3(0, 1, 0)
		velocity = Vector3.ZERO
