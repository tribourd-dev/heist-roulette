extends GutTest
## Snapshot interpolation for remote players and guards (#60).

const PLAYER_SCENE := preload("res://scenes/player.tscn")

var it: NetInterp


func before_each() -> void:
	it = NetInterp.new()


func test_empty_buffer_samples_nothing() -> void:
	assert_true(it.sample(1000.0).is_empty())


func test_renders_delay_behind_and_lerps_between_snapshots() -> void:
	it.push(1000.0, Vector3(0, 0, 0), 0.0)
	it.push(1100.0, Vector3(3, 0, 0), 0.0)  # under SNAP_DISTANCE: a normal move
	# now = 1150 -> render time 1050 (100 ms behind): halfway between the two
	var s := it.sample(1150.0)
	assert_almost_eq(s.pos.x, 1.5, 0.001)


func test_holds_first_before_buffer_and_last_after() -> void:
	it.push(1000.0, Vector3(1, 0, 0), 0.0)
	it.push(1100.0, Vector3(2, 0, 0), 0.0)
	assert_eq(it.sample(1000.0).pos, Vector3(1, 0, 0), "render time before the first snapshot")
	assert_eq(it.sample(5000.0).pos, Vector3(2, 0, 0), "no extrapolation past the last")


func test_yaw_takes_the_short_way_round() -> void:
	it.push(1000.0, Vector3.ZERO, deg_to_rad(350.0))
	it.push(1100.0, Vector3.ZERO, deg_to_rad(10.0))
	var yaw := wrapf(rad_to_deg(it.sample(1150.0).yaw), 0.0, 360.0)
	assert_true(yaw > 355.0 or yaw < 5.0, "went through 0, not through 180 (got %.1f)" % yaw)


func test_pitch_lerps() -> void:
	it.push(1000.0, Vector3.ZERO, 0.0, 0.0)
	it.push(1100.0, Vector3.ZERO, 0.0, 1.0)
	assert_almost_eq(it.sample(1150.0).pitch, 0.5, 0.001)


func test_teleport_snaps_instead_of_sliding() -> void:
	it.push(1000.0, Vector3(0, 0, 0), 0.0)
	it.push(1050.0, Vector3(30, 0, 0), 0.0)  # respawn: far away
	assert_eq(it.sample(1060.0).pos, Vector3(30, 0, 0))


func test_buffer_is_capped() -> void:
	for i in 100:
		it.push(1000.0 + i * 16.0, Vector3(i * 0.1, 0, 0), 0.0)
	assert_lte(it.size(), NetInterp.MAX_SNAPSHOTS)


func test_remote_player_renders_interpolated() -> void:
	var p: CharacterBody3D = PLAYER_SCENE.instantiate()
	p.name = "999"  # not us: a remote player
	add_child_autofree(p)
	p.net_position = Vector3(0, 0.1, 0)
	p._on_synchronized_at(1000.0)
	p.net_position = Vector3(4, 0.1, 0)
	p._on_synchronized_at(1100.0)
	p._render_remote(1150.0)
	assert_almost_eq(p.position.x, 2.0, 0.001)


func test_own_player_is_not_interpolated() -> void:
	var p: CharacterBody3D = PLAYER_SCENE.instantiate()
	p.name = str(multiplayer.get_unique_id())  # us
	add_child_autofree(p)
	p.position = Vector3(3, 0.1, 0)
	p._physics_process(1.0 / 60.0)
	assert_almost_eq(p.net_position.x, 3.0, 0.01, "the owner publishes its own position")
