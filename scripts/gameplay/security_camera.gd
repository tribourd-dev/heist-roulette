extends Node3D
## A wall-mounted security camera that sweeps side to side. Simulated on the
## host. Seeing a player for long enough raises the alarm. Turned off from the
## security panel in the office, or blinded for a while by the signal jammer
## (jam(), #45). Joins group "security_cameras".

const NetUtil := preload("res://scripts/net_util.gd")

const RANGE := 13.0
const HALF_ANGLE := 26.0
const SWEEP := 40.0        # degrees either side of base_yaw
const SWEEP_SPEED := 0.45
const PITCH := -25.0

var heist   # heist.gd, set by the level builder
var base_yaw := 0.0

# Synced
var suspicion := 0.0
## Playtest 2026-11-29: a camera spots you over ~1.7 s (NOTICE), then WARNS
## (red light, a beep): the alarm goes off only if you stay in view for
## CONFIRM_TIME more. Synced: 0..1 of the warning.
var warning := 0.0
const NOTICE := 0.6
const CONFIRM_TIME := 3.0
const CONFIRM_DECAY := 0.5
const WARN_HOLD := 0.5  # like the guards': no fading, no re-beep while still on edge
var _warned := false
## Seconds left blinded by the jammer (0 = working).
var jammed_left := 0.0
## Host (the Grand Bank's GBDistricts, #353): no player is anywhere it could
## see, so it only sweeps: no checks, no recording. Always false elsewhere.
var dormant := false
## Out of order for the whole heist (the Grand Bank's `cams_down` variant, #356):
## dark, it sees and records nobody. Set by the level when it builds.
var broken := false

var _t := 0.0
var _rec_t := 0.0  # host: time since the last face check (#203)
const RECORD_EVERY := 0.25
var _head: Node3D
var _light: SpotLight3D
var _led: MeshInstance3D
var _led_mat: StandardMaterial3D


func _ready() -> void:
	add_to_group("security_cameras")
	rotation.y = base_yaw

	var mount := MeshInstance3D.new()
	var mount_mesh := BoxMesh.new()
	mount_mesh.size = Vector3(0.15, 0.4, 0.15)
	mount.mesh = mount_mesh
	mount.position.y = 0.2
	add_child(mount)

	_head = Node3D.new()
	_head.name = "Head"
	_head.rotation.x = deg_to_rad(PITCH)
	add_child(_head)

	var body := MeshInstance3D.new()
	var body_mesh := BoxMesh.new()
	body_mesh.size = Vector3(0.3, 0.25, 0.55)
	var body_mat := StandardMaterial3D.new()
	body_mat.albedo_color = Color(0.85, 0.85, 0.82)
	body_mesh.material = body_mat
	body.mesh = body_mesh
	_head.add_child(body)

	_led = MeshInstance3D.new()
	var led_mesh := SphereMesh.new()
	led_mesh.radius = 0.05
	led_mesh.height = 0.1
	_led_mat = StandardMaterial3D.new()
	_led_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	led_mesh.material = _led_mat
	_led.mesh = led_mesh
	_led.position = Vector3(0.1, 0.08, -0.28)
	_head.add_child(_led)

	_light = SpotLight3D.new()
	_light.position.z = -0.3
	_light.spot_angle = HALF_ANGLE
	_light.spot_range = RANGE
	_light.light_energy = 2.0
	_head.add_child(_light)

	NetUtil.add_sync(self, [".:rotation", ".:suspicion", ".:jammed_left", ".:warning"], NetUtil.SMOOTH_EVERY)


func reset() -> void:
	_t = 0.0
	_rec_t = 0.0
	suspicion = 0.0
	warning = 0.0
	_warned = false
	jammed_left = 0.0
	rotation.y = base_yaw


## Host: blind this camera for `seconds` (light off, can't spot anyone).
func jam(seconds: float) -> void:
	jammed_left = maxf(jammed_left, seconds)
	suspicion = 0.0
	warning = 0.0
	_warned = false


func is_jammed() -> bool:
	return broken or jammed_left > 0.0


func _process(_delta: float) -> void:
	var on: bool = heist != null and heist.cameras_on and not is_jammed()
	_light.visible = on
	var alert: bool = heist != null and (heist.is_alarm() or suspicion > 0.3 or warning > 0.0)
	var light_c := Palette.danger(Palette.enabled()) if alert else Color(0.75, 0.85, 1.0)
	if _light.light_color != light_c:
		_light.light_color = light_c  # only on a change: fourteen cameras on the Grand Bank (#353)
	var led_c := (Color(1, 0.1, 0.1) if alert else Color(0.2, 1, 0.3)) if on else Color(0.1, 0.1, 0.1)
	if _led_mat.albedo_color != led_c:
		_led_mat.albedo_color = led_c


func _physics_process(delta: float) -> void:
	if heist == null or not multiplayer.is_server() or not heist.is_active():
		return
	_t += delta
	rotation.y = base_yaw + deg_to_rad(SWEEP) * sin(_t * SWEEP_SPEED)
	if jammed_left > 0.0:
		jammed_left = maxf(0.0, jammed_left - delta)
	if dormant:
		suspicion = maxf(0.0, suspicion - delta * 0.5)  # nobody in view: it calms, and only sweeps
		warning = maxf(0.0, warning - delta * CONFIRM_DECAY)
		return

	if heist.cameras_on and not is_jammed():
		_rec_t += delta
		if _rec_t >= RECORD_EVERY:
			_rec_t = 0.0
			_record_faces()
	if not heist.cameras_on or heist.is_alarm() or is_jammed():
		suspicion = 0.0
		warning = 0.0
		return
	var seen := _seen_player()
	if seen != 0:
		var factor: float = heist.spot_factor(heist.get_player(seen))  # casing: half for trespassers
		var detect := float(Difficulty.value(Difficulty.of(heist), "detect"))
		suspicion = minf(1.0, suspicion + delta * NOTICE * detect * factor)
		if suspicion >= 1.0:
			if not _warned:
				_warned = true
				heist.heist_event.emit("camera_warning", {"camera": str(name), "on": seen})
			warning = minf(1.0, warning + delta * detect / CONFIRM_TIME)
			# Nobody at the monitors (the Grand Bank's operator out, #353): it
			# beeps and records, but nobody calls it in.
			var lvl = heist.get("level")
			var watched: bool = lvl == null or not lvl.has_method("cameras_watched") or lvl.cameras_watched()
			if warning >= 1.0 and watched:
				heist.raise_alarm("A security camera spotted the crew!" if factor >= 1.0 else heist.SNOOPING_ALARM_TEXT, seen)
	else:
		suspicion = maxf(0.0, suspicion - delta * 0.5)
		if suspicion < WARN_HOLD:
			warning = maxf(0.0, warning - delta * CONFIRM_DECAY)
			_warned = false


## Peer id of a player in view, or 0.
func _seen_player() -> int:
	for p: Node3D in heist.get_visible_players():  # tied/held players can be seen too
		if heist.spot_factor(p) <= 0.0:
			continue  # casing: an unmasked customer in public
		if in_view(p):
			return p.name.to_int()
	return 0


## Security tapes (#203): every unmasked face in view goes on the tapes.
func _record_faces() -> void:
	for p: Node3D in heist.get_visible_players():
		var id := p.name.to_int()
		if heist.is_unmasked(id) and not heist.is_taped(id) and in_view(p):
			heist.record_face(id)


## Is player `p` in the cone, in range, and not behind a wall or smoke?
func in_view(p: Node3D) -> bool:
	return sees_point(p.global_position + Vector3(0, 0.7 if p.get("crouching") == true else 1.2, 0))


## Is `target` in the cone, in range, and not behind a wall or smoke? (A
## burning thermal charge's glow, RollUpDoor, as well as players.)
func sees_point(target: Vector3) -> bool:
	var eye := _head.global_position
	var to := target - eye
	if to.length() > RANGE or rad_to_deg((-_head.global_basis.z).angle_to(to)) > HALF_ANGLE:
		return false
	if heist.smoke_blocks(eye, target):
		return false
	return get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(eye, target, DoorSwing.SIGHT_MASK)).is_empty()
