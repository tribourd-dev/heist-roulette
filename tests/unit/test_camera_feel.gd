extends GutTest
## CameraFeel (Phase 5): head bob, landing dip, sprint FOV, and the
## "camera_motion" setting that scales (or switches off) all of it.

const PlayerScript := preload("res://scripts/gameplay/player.gd")

var _saved_motion: float
var _saved_fov: float


func before_each() -> void:
	_saved_motion = Settings.get_value("camera_motion")
	_saved_fov = Settings.get_value("fov")


func after_each() -> void:
	Settings.set_value("camera_motion", _saved_motion)
	Settings.set_value("fov", _saved_fov)


func _feel() -> CameraFeel:
	var f := CameraFeel.new()
	f.camera = Camera3D.new()
	add_child_autofree(f.camera)
	add_child_autofree(f)
	return f


func test_bob_amplitude_by_gait() -> void:
	assert_eq(CameraFeel.bob_amp_for(Footsteps.GAIT_STILL, false, false), 0.0)
	assert_eq(CameraFeel.bob_amp_for(Footsteps.GAIT_WALK, false, true), CameraFeel.BOB_WALK)
	assert_eq(CameraFeel.bob_amp_for(Footsteps.GAIT_SPRINT, false, true), CameraFeel.BOB_SPRINT)
	# A crouched walk is silent (gait STILL) but still bobs, a little.
	assert_eq(CameraFeel.bob_amp_for(Footsteps.GAIT_STILL, true, true), CameraFeel.BOB_CROUCH)
	assert_eq(CameraFeel.bob_amp_for(Footsteps.GAIT_STILL, true, false), 0.0)


func test_crouch_walking_bobs_a_little() -> void:
	Settings.set_value("camera_motion", 1.0)
	var f := _feel()
	var lowest := 0.0
	for i in 90:
		f.step(1.0 / 60.0, 2.2, 0.0, true, Footsteps.GAIT_STILL, true)
		lowest = minf(lowest, f.offset().y)
	assert_true(lowest < -0.005 and lowest > -CameraFeel.BOB_WALK, "a small crouched bob (%.3f)" % lowest)


func test_bob_dips_in_step_with_the_footsteps() -> void:
	# One dip per PI of phase: at walking speed that's 1 / WALK_INTERVAL per second.
	var dips_per_s := PlayerScript.WALK_SPEED * CameraFeel.BOB_FREQ / PI
	assert_almost_eq(dips_per_s, 1.0 / FootstepAudio.WALK_INTERVAL, 0.1)
	var sprint_dips := PlayerScript.SPRINT_SPEED * CameraFeel.BOB_FREQ / PI
	assert_almost_eq(sprint_dips, 1.0 / FootstepAudio.SPRINT_INTERVAL, 0.25)


func test_bob_offset_never_rises_above_eye_level() -> void:
	for i in 64:
		var o := CameraFeel.bob_offset(i * 0.2, 0.05)
		assert_true(o.y <= 0.0 and o.y >= -0.05, "phase %d: %s" % [i, o])
		assert_true(absf(o.x) <= 0.05 * CameraFeel.BOB_SIDE + 0.0001)


func test_landing_dip_grows_with_fall_speed_and_is_capped() -> void:
	assert_eq(CameraFeel.landing_dip(1.0), 0.0, "a step down doesn't dip")
	assert_true(CameraFeel.landing_dip(6.0) > 0.0)
	assert_true(CameraFeel.landing_dip(8.0) > CameraFeel.landing_dip(6.0))
	assert_eq(CameraFeel.landing_dip(100.0), CameraFeel.DIP_MAX)


func test_sprint_fov() -> void:
	assert_eq(CameraFeel.fov_target(80.0, false, 1.0), 80.0)
	assert_eq(CameraFeel.fov_target(80.0, true, 1.0), 80.0 + CameraFeel.SPRINT_FOV)
	assert_eq(CameraFeel.fov_target(80.0, true, 0.0), 80.0, "camera motion off: no FOV kick")


func test_walking_bobs_the_camera() -> void:
	Settings.set_value("camera_motion", 1.0)
	var f := _feel()
	var lowest := 0.0
	for i in 90:
		f.step(1.0 / 60.0, 4.5, 0.0, true, Footsteps.GAIT_WALK, false)
		lowest = minf(lowest, f.offset().y)
	assert_true(lowest < -0.01, "the camera dips while walking (lowest %.3f)" % lowest)


func test_camera_motion_off_keeps_the_camera_still() -> void:
	Settings.set_value("camera_motion", 0.0)
	var f := _feel()
	for i in 90:
		f.step(1.0 / 60.0, 7.0, 0.0, true, Footsteps.GAIT_SPRINT, false)
	f.step(1.0 / 60.0, 0.0, -9.0, false, Footsteps.GAIT_STILL, false)  # airborne
	f.step(1.0 / 60.0, 0.0, 0.0, true, Footsteps.GAIT_STILL, false)  # lands
	assert_eq(f.offset(), Vector3.ZERO)
	assert_almost_eq(f.camera.fov, float(Settings.get_value("fov")), 0.01)


func test_landing_dips_then_recovers() -> void:
	Settings.set_value("camera_motion", 1.0)
	var f := _feel()
	for i in 20:
		f.step(1.0 / 60.0, 0.0, -8.0, false, Footsteps.GAIT_STILL, false)
	f.step(1.0 / 60.0, 0.0, 0.0, true, Footsteps.GAIT_STILL, false)
	var dip := -f.offset().y
	assert_true(dip > 0.05, "dips on landing (%.3f m)" % dip)
	for i in 60:
		f.step(1.0 / 60.0, 0.0, 0.0, true, Footsteps.GAIT_STILL, false)
	assert_true(-f.offset().y < 0.005, "back to eye level within a second")


func test_sprinting_widens_the_view() -> void:
	Settings.set_value("camera_motion", 1.0)
	Settings.set_value("fov", 80.0)
	var f := _feel()
	for i in 60:
		f.step(1.0 / 60.0, 7.0, 0.0, true, Footsteps.GAIT_SPRINT, false)
	assert_almost_eq(f.camera.fov, 80.0 + CameraFeel.SPRINT_FOV, 0.3)
	for i in 60:
		f.step(1.0 / 60.0, 0.0, 0.0, true, Footsteps.GAIT_STILL, false)
	assert_almost_eq(f.camera.fov, 80.0, 0.3)
