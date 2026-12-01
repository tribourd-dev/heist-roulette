extends GutTest
## Crew-size scaling (#377): a solo heist was close to unwinnable (the loud
## grab caught on 5 of 5 layouts, the flooded engine a second or two from
## leaving). A smaller crew gets a shorter engine wait and an easier time
## wriggling out of a guard's grab; three or more play as before.

const HeistScript := preload("res://scripts/gameplay/heist.gd")


func test_three_or_more_unchanged() -> void:
	for n in [3, 4, 6]:
		assert_eq(CrewScale.engine_warmup(n), HeistScript.ENGINE_WARMUP)
		assert_eq(CrewScale.taps(n, 8), 8)
		assert_eq(CrewScale.cuff_time(n, 2.5), 2.5)


func test_solo_and_duo_get_a_break() -> void:
	assert_lt(CrewScale.engine_warmup(1), CrewScale.engine_warmup(2))
	assert_lt(CrewScale.engine_warmup(2), HeistScript.ENGINE_WARMUP)
	assert_lt(CrewScale.taps(1, 8), CrewScale.taps(2, 8))
	assert_lt(CrewScale.taps(2, 8), 8)
	assert_gt(CrewScale.cuff_time(1, 2.5), CrewScale.cuff_time(2, 2.5))
	assert_gt(CrewScale.cuff_time(2, 2.5), 2.5)
	assert_eq(CrewScale.engine_warmup(0), CrewScale.engine_warmup(1), "nobody counted: treated as solo")


func test_the_heat_still_adds_up() -> void:
	assert_gt(CrewScale.taps(1, GuardCatch.taps_needed(2)), CrewScale.taps(1, GuardCatch.taps_needed(0)),
		"a second grab is still harder, solo too")


class FakePlayer extends Node3D:
	func respawn(pos: Vector3, _yaw := 0.0) -> void:
		global_position = pos


func test_the_heist_counts_its_crew_and_uses_it() -> void:
	var heist = HeistScript.new()
	add_child_autofree(heist)
	heist.players_root = Node3D.new()
	add_child_autofree(heist.players_root)
	var me := FakePlayer.new()
	me.name = str(multiplayer.get_unique_id())
	heist.players_root.add_child(me)
	heist.reset_state()
	heist.start_heist()
	assert_eq(heist.crew_size, 1)
	for g in heist._guards:
		g.process_mode = Node.PROCESS_MODE_DISABLED
	heist.raise_alarm("test")
	assert_almost_eq(heist.engine_left, CrewScale.engine_warmup(1), 0.01, "a solo crew's engine floods for less")
	assert_string_contains(FileAccess.get_file_as_string("res://scripts/gameplay/guard_catch.gd"), "CrewScale.")
