class_name CameraFeel
extends Node
## First-person camera feel (Phase 5): a light head bob while walking, a dip on
## landing, and a few degrees of extra field of view while sprinting. Purely
## local and cosmetic: it moves the owner's Camera3D inside the head, never the
## body, and nothing is synced. Everything scales with the "camera_motion"
## setting (0 = off, for motion sickness; Settings > Accessibility).
##
## The maths is in static functions so tests can check it without a scene.

## Radians of bob phase per metre walked. One dip per PI, so at walking speed
## (4.5 m/s) that's 2 dips a second and at a sprint (7 m/s) 3.1: the same rate
## as the footstep sounds (footstep_audio.gd WALK_INTERVAL / SPRINT_INTERVAL).
const BOB_FREQ := 1.4
const BOB_WALK := 0.035  # metres of vertical bob at walking speed
const BOB_SPRINT := 0.055
const BOB_CROUCH := 0.018
const BOB_SIDE := 0.5  # side sway as a fraction of the vertical bob
const DIP_PER_SPEED := 0.014  # metres of landing dip per m/s of fall speed
const DIP_MAX := 0.14
const DIP_RECOVER := 9.0  # how fast the dip springs back (per second)
const SPRINT_FOV := 6.0  # degrees added at full sprint
const FOV_LERP := 8.0
## Aiming down sights (#267): the field of view narrows to this fraction. A
## functional zoom, so it doesn't scale with camera_motion.
const ADS_FOV := 0.7
## Seconds to zoom in or out.
const ADS_TIME := 0.12
## A shot kicks the view up this many degrees (scaled by camera_motion), then recovers.
const KICK_DEG := 1.5
const KICK_RECOVER := 12.0
## A shake (a guard's grab, a wriggle): the view wobbles up to this many
## degrees of roll (scaled by camera_motion) and settles.
const SHAKE_DEG := 6.0
const SHAKE_RECOVER := 5.0
const SHAKE_FREQ := 31.0

var camera: Camera3D
var _phase := 0.0
var _bob_amp := 0.0
var _dip := 0.0
var _fov_extra := 0.0
var _was_on_floor := true
var _fall_speed := 0.0
## Set by the player: aiming down sights.
var aiming := false
var _ads := 0.0
var _kick := 0.0
var _shake := 0.0
var _shake_t := 0.0
## A shaking view (a bucking drill, a bang): set it to 0..1 (more lasts
## longer); it dies away by itself. Scaled by camera_motion like the rest.
var drill_shake := 0.0
const SHAKE_POS := 0.02  # metres
const DRILL_SHAKE_DEG := 1.2
const SHAKE_FADE := 4.0  # per second
## The ride (#400): the moving van's sway, bumps and the brake's lurch, set by
## Ride every frame while it runs (zero otherwise). Camera only, never the
## body: an offset in the head's space (m) and extra pitch and roll (radians),
## scaled by camera_motion like the rest.
var ride_offset := Vector3.ZERO
var ride_pitch := 0.0
var ride_roll := 0.0


## Pure: (side, up) camera offset for a bob `phase` (radians) and amplitude.
static func bob_offset(phase: float, amp: float) -> Vector2:
	return Vector2(cos(phase * 0.5) * amp * BOB_SIDE, -absf(sin(phase)) * amp)


## Pure: bob amplitude for a gait (Footsteps.GAIT_*), stance and whether we're
## moving at all (a crouched walk is silent, so its gait reads "still").
static func bob_amp_for(gait: int, crouching: bool, moving: bool) -> float:
	if not moving:
		return 0.0
	if crouching:
		return BOB_CROUCH
	return BOB_SPRINT if gait == Footsteps.GAIT_SPRINT else BOB_WALK


## Pure: how far the camera dips when landing at `fall_speed` m/s (downwards, positive).
static func landing_dip(fall_speed: float) -> float:
	return clampf((fall_speed - 2.0) * DIP_PER_SPEED, 0.0, DIP_MAX)


## Pure: the field of view to aim for.
static func fov_target(base_fov: float, sprinting: bool, motion: float) -> float:
	return base_fov + (SPRINT_FOV * motion if sprinting else 0.0)


## Pure: the FOV with `extra` (sprint) degrees and an aim blend `ads` (0..1).
static func fov_with_aim(base_fov: float, extra: float, ads: float) -> float:
	return (base_fov + extra) * lerpf(1.0, ADS_FOV, clampf(ads, 0.0, 1.0))


## How far into the zoom we are (0..1), for look sensitivity and tests.
func ads_amount() -> float:
	return _ads


## A shot: the view kicks up a little.
func kick() -> void:
	_kick = 1.0


## A jolt of `amount` (0..1): the view wobbles, then settles.
func shake(amount: float) -> void:
	_shake = maxf(_shake, clampf(amount, 0.0, 1.0))


## Pure: the roll (degrees) of a shake of `amount` at time `t`.
static func shake_roll(amount: float, t: float) -> float:
	return sin(t * SHAKE_FREQ) * SHAKE_DEG * amount


## Called by the owner's player every physics tick, after moving.
func step(delta: float, horizontal_speed: float, vertical_speed: float, on_floor: bool,
		gait: int, crouching: bool) -> void:
	if camera == null:
		return
	var motion: float = clampf(float(Settings.get_value("camera_motion")), 0.0, 1.0)
	# Bob: the phase follows distance walked, so faster steps bob faster.
	var amp := bob_amp_for(gait, crouching, horizontal_speed > 1.0) if on_floor else 0.0
	_bob_amp = lerpf(_bob_amp, amp, clampf(10.0 * delta, 0.0, 1.0))
	_phase = fmod(_phase + horizontal_speed * BOB_FREQ * delta, TAU * 2.0)
	if _bob_amp < 0.001:
		_phase = lerpf(_phase, 0.0, clampf(4.0 * delta, 0.0, 1.0))
	# Landing: remember the fall speed while airborne, dip on touchdown.
	if not on_floor:
		_fall_speed = maxf(_fall_speed, -vertical_speed)
	elif not _was_on_floor:
		_dip = maxf(_dip, landing_dip(_fall_speed))
		_fall_speed = 0.0
	_was_on_floor = on_floor
	_dip = move_toward(_dip, 0.0, DIP_RECOVER * _dip * delta + 0.02 * delta)
	var bob := bob_offset(_phase, _bob_amp)
	camera.position = Vector3(bob.x, bob.y - _dip, 0.0) * motion
	# FOV: a few degrees wider at a sprint.
	var base: float = Settings.get_value("fov")
	var want := fov_target(base, gait == Footsteps.GAIT_SPRINT and on_floor, motion) - base
	_fov_extra = lerpf(_fov_extra, want, clampf(FOV_LERP * delta, 0.0, 1.0)) if motion > 0.0 else 0.0
	_ads = move_toward(_ads, 1.0 if aiming else 0.0, delta / ADS_TIME)
	camera.fov = fov_with_aim(base, _fov_extra, _ads * _ads * (3.0 - 2.0 * _ads))
	_kick = _kick * exp(-KICK_RECOVER * delta) if _kick > 0.002 else 0.0
	camera.rotation.x = deg_to_rad(KICK_DEG * _kick * motion)
	_shake = _shake * exp(-SHAKE_RECOVER * delta) if _shake > 0.002 else 0.0
	_shake_t = fmod(_shake_t + delta, TAU)
	camera.rotation.z = deg_to_rad(shake_roll(_shake, _shake_t) * motion)
	var s := minf(drill_shake, 1.0) * motion  # tools with personality: a bucking drill, a bang
	camera.rotation.z += deg_to_rad(DRILL_SHAKE_DEG * s * randf_range(-1.0, 1.0))
	camera.position += Vector3(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0), 0.0) * SHAKE_POS * s
	drill_shake = move_toward(drill_shake, 0.0, SHAKE_FADE * delta)
	camera.position += ride_offset * motion  # the ride (#400)
	camera.rotation.x += ride_pitch * motion
	camera.rotation.z += ride_roll * motion


## The current camera offset (tests and the overlay).
func offset() -> Vector3:
	return camera.position if camera != null else Vector3.ZERO
