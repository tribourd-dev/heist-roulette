extends CharacterBody3D
## A first-person crew member. Each player's own machine controls its movement
## and view (it is the node's multiplayer authority); MultiplayerSynchronizer
## sends position, body yaw and head pitch to everyone else.
## Heist state (loot, being caught, the vault...) is host-authoritative in heist.gd:
## this script only *asks* the host to do things.

const WALK_SPEED := 4.5
const SPRINT_SPEED := 7.0
const CARRY_SPEED := 3.4
const ACCEL := 40.0
const GRAVITY := 20.0
const JUMP_VELOCITY := 6.0
const MOUSE_SENSITIVITY := 0.0025
const MAX_PITCH := deg_to_rad(85.0)
const INTERACT_REACH := 2.6

@onready var _body: MeshInstance3D = $Body
@onready var _head: Node3D = $Head
@onready var _mask: MeshInstance3D = $Head/Mask
@onready var _camera: Camera3D = $Head/Camera3D
@onready var _label: Label3D = $NameLabel

## For the HUD (local player only).
var interact_prompt := ""
var interact_progress := 0.0

var _heist
var _bot_time := 0.0
var _hold := 0.0
var _hold_target := ""
var _need_release := false


func _enter_tree() -> void:
	# The node is named after the owning peer id (set by the host when spawning).
	set_multiplayer_authority(name.to_int())


func _ready() -> void:
	collision_layer = 2  # "players"
	collision_mask = 1   # world
	set_meta("interact_id", "player:" + name)
	_heist = get_tree().get_first_node_in_group("heist")

	var mat := StandardMaterial3D.new()
	mat.albedo_color = color_for_peer(name.to_int())
	_body.material_override = mat
	_label.text = display_name()

	if is_multiplayer_authority():
		# Our own body: invisible to us but still casts a shadow; we look through the head camera.
		_body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		_mask.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		_label.hide()
		_camera.make_current()
		if Network.dev_start_at != null:
			global_position = Network.dev_start_at
	else:
		_camera.current = false


func display_name() -> String:
	var id := name.to_int()
	return "Host" if id == 1 else "Crew %d" % (id % 1000)


static func color_for_peer(id: int) -> Color:
	# Golden-ratio hue spacing gives distinct colours without a lookup table.
	return Color.from_hsv(fmod(id * 0.618034, 1.0), 0.65, 0.95)


## Called on the owning machine when the host restarts the heist.
func respawn(pos: Vector3) -> void:
	global_position = pos
	rotation = Vector3.ZERO
	_head.rotation = Vector3.ZERO
	velocity = Vector3.ZERO


func _process(_delta: float) -> void:
	if _heist and not is_multiplayer_authority():
		var caught: bool = _heist.is_cuffed(name.to_int())
		_label.text = "CAUGHT — hold E to free" if caught else display_name()
		_label.modulate = Color(1, 0.3, 0.3) if caught else Color.WHITE


func _unhandled_input(event: InputEvent) -> void:
	if not is_multiplayer_authority():
		return
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		rotate_y(-event.relative.x * MOUSE_SENSITIVITY)
		_head.rotation.x = clampf(_head.rotation.x - event.relative.y * MOUSE_SENSITIVITY, -MAX_PITCH, MAX_PITCH)


func _physics_process(delta: float) -> void:
	if not is_multiplayer_authority():
		return

	var id := name.to_int()
	# Moving is allowed in staging (walk around the van) and during the heist.
	var may_move: bool = _heist == null or _heist.can_move()
	var caught: bool = _heist != null and _heist.is_cuffed(id)
	var carrying: bool = _heist != null and _heist.carried_bag(id) != null
	var controls_active := Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and may_move and not caught

	var input := Vector2.ZERO
	if controls_active:
		input = Input.get_vector("move_left", "move_right", "move_up", "move_down")
	if Network.dev_bot and may_move and not caught:
		_bot_time += delta
		rotation.y = _bot_time * 0.8  # turn slowly while walking forward
		input = Vector2(0, -1)

	var speed := WALK_SPEED
	if carrying:
		speed = CARRY_SPEED
	elif controls_active and Input.is_action_pressed("sprint"):
		speed = SPRINT_SPEED
	var dir := transform.basis * Vector3(input.x, 0.0, input.y)
	velocity.x = move_toward(velocity.x, dir.x * speed, ACCEL * delta)
	velocity.z = move_toward(velocity.z, dir.z * speed, ACCEL * delta)

	if is_on_floor():
		var jump := controls_active and not carrying and Input.is_action_just_pressed("jump")
		velocity.y = JUMP_VELOCITY if jump else 0.0
	else:
		velocity.y -= GRAVITY * delta
	move_and_slide()

	if global_position.y < -10.0:
		global_position = Vector3(0, 1, 2)
		velocity = Vector3.ZERO

	_update_interaction(delta, controls_active)
	if controls_active and carrying and Input.is_action_just_pressed("drop"):
		_heist.request_drop.rpc_id(1)


## Looks at whatever is under the crosshair and handles "hold E".
func _update_interaction(delta: float, controls_active: bool) -> void:
	interact_prompt = ""
	interact_progress = 0.0
	if _heist == null or not controls_active:
		_hold = 0.0
		return

	var from := _camera.global_position
	var to := from - _camera.global_basis.z * INTERACT_REACH
	var query := PhysicsRayQueryParameters3D.create(from, to, 1 | 2 | 4)
	query.collide_with_areas = true
	query.exclude = [get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	var target := ""
	if hit and hit.collider.has_meta("interact_id"):
		target = hit.collider.get_meta("interact_id")

	var info: Dictionary = _heist.get_interaction(target, name.to_int())
	if info.is_empty():
		_hold = 0.0
		_hold_target = ""
		return
	if target != _hold_target:
		_hold = 0.0
		_hold_target = target

	if not Input.is_action_pressed("interact"):
		_need_release = false
		_hold = 0.0
	elif not _need_release:
		_hold += delta

	interact_prompt = "Hold E — " + info.prompt
	interact_progress = clampf(_hold / info.time, 0.0, 1.0)
	if _hold >= info.time:
		_heist.request_interact.rpc_id(1, target)
		_hold = 0.0
		_need_release = true
