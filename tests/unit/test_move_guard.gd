extends GutTest
## MoveGuard (#255): a movement allowance per player, so the host notices a
## client moving further than any honest player could.


## Feed `n` steps of `dt` seconds moving `dir` at `speed`; true if any flagged.
func _walk(s: Dictionary, from: Vector3, dir: Vector3, speed: float, dt: float, n: int, t0: float) -> bool:
	var flagged := false
	var pos := from
	var t := t0
	if s.is_empty():
		MoveGuard.step(s, pos, t)
	for i in n:
		pos += dir.normalized() * speed * dt
		t += dt
		flagged = MoveGuard.step(s, pos, t) or flagged
	return flagged


func test_first_update_is_a_baseline() -> void:
	assert_false(MoveGuard.step({}, Vector3(50, 0, 50), 10.0))


func test_teleport_flags_and_pauses() -> void:
	var s := {}
	MoveGuard.step(s, Vector3.ZERO, 10.0)
	assert_true(MoveGuard.step(s, Vector3(10, 0, 0), 10.033), "10 m in one update")
	assert_true(MoveGuard.paused(s, 11.9))
	assert_false(MoveGuard.paused(s, 12.1), "PAUSE is 2 s")


func test_one_teleport_one_pause() -> void:
	var s := {}
	MoveGuard.step(s, Vector3.ZERO, 10.0)
	MoveGuard.step(s, Vector3(10, 0, 0), 10.033)
	assert_false(MoveGuard.step(s, Vector3(10.2, 0, 0), 10.066), "the new spot is the new baseline")


func test_fast_run_flags_honest_sprint_doesnt() -> void:
	assert_true(_walk({}, Vector3.ZERO, Vector3.RIGHT, 15.0, 1.0 / 30.0, 30, 10.0), "15 m/s for 1 s")
	assert_false(_walk({}, Vector3.ZERO, Vector3.RIGHT, 8.5, 1.0 / 30.0, 300, 10.0), "8.5 m/s for 10 s")


func test_burst_fits_the_reserve() -> void:
	var s := {}
	MoveGuard.step(s, Vector3.ZERO, 10.0)
	assert_false(MoveGuard.step(s, Vector3(2.8, 0, 0), 10.0), "0.4 s of sprint arriving at once")


func test_long_gap_allows_its_distance() -> void:
	var s := {}
	MoveGuard.step(s, Vector3.ZERO, 10.0)
	assert_false(MoveGuard.step(s, Vector3(14, 0, 0), 12.0), "2 s of sprint after a 2 s gap")
	var u := {}
	MoveGuard.step(u, Vector3.ZERO, 10.0)
	assert_true(MoveGuard.step(u, Vector3(25, 0, 0), 12.0), "25 m in 2 s is no sprint")


func test_vertical_is_ignored() -> void:
	var s := {}
	MoveGuard.step(s, Vector3.ZERO, 10.0)
	assert_false(MoveGuard.step(s, Vector3(0, -30, 0), 10.033))


func test_fell_off_the_map_rebaselines() -> void:
	var s := {}
	MoveGuard.step(s, Vector3(30, -13, 30), 10.0)  # below FELL_BELOW (basements reach -11.1)
	assert_false(MoveGuard.step(s, Vector3(0, 1, 2), 10.033), "put back at spawn")


func test_grace_accepts_any_jump() -> void:
	var s := {}
	MoveGuard.step(s, Vector3.ZERO, 10.0)
	MoveGuard.grace(s, 10.0)
	assert_false(MoveGuard.step(s, Vector3(60, 0, 0), 11.0), "respawn jump")
	assert_true(MoveGuard.step(s, Vector3(0, 0, 0), 13.5), "grace over")


func test_grace_on_an_empty_state() -> void:
	var s := {}
	MoveGuard.grace(s, 10.0)
	assert_false(MoveGuard.step(s, Vector3(5, 0, 5), 10.1))
	assert_false(MoveGuard.step(s, Vector3(60, 0, 0), 11.0))


func test_drag_speed_is_honest() -> void:
	assert_false(_walk({}, Vector3.ZERO, Vector3.FORWARD, Hostages.DRAG_SPEED * 1.3, 1.0 / 30.0, 300, 10.0))


func test_burst_split_across_two_frames_is_honest() -> void:
	var s := {}
	MoveGuard.step(s, Vector3.ZERO, 10.0)
	# 1.5 s with no updates while sprinting (10.5 m), then half the queued
	# updates land in one host frame and the rest in the next.
	assert_false(MoveGuard.step(s, Vector3(5.25, 0, 0), 11.5), "first half")
	assert_false(MoveGuard.step(s, Vector3(10.5, 0, 0), 11.516), "second half")


func test_gap_credit_doesnt_last() -> void:
	var s := {}
	MoveGuard.step(s, Vector3.ZERO, 10.0)
	MoveGuard.step(s, Vector3(1, 0, 0), 11.5)  # a long gap, barely used
	assert_true(MoveGuard.step(s, Vector3(13, 0, 0), 12.2), "the leftover gap credit is gone a moment later")
