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
	assert_eq(heist.crew(), 1, "counted live: the bodies in the heist")
	for g in heist._guards:
		g.process_mode = Node.PROCESS_MODE_DISABLED
	heist.raise_alarm("test")
	assert_almost_eq(heist.engine_left, CrewScale.engine_warmup(1), 0.01, "a solo crew's engine floods for less")
	assert_string_contains(FileAccess.get_file_as_string("res://scripts/gameplay/guard_catch.gd"), "CrewScale.")


## Review (#377): counted live, so a crew that shrinks gets the break; an
## override pins it (tests of the base tuning).
func test_counted_live_and_overridable() -> void:
	var heist = HeistScript.new()
	add_child_autofree(heist)
	heist.players_root = Node3D.new()
	add_child_autofree(heist.players_root)
	for id in [multiplayer.get_unique_id(), 4242, 4243]:
		var p := FakePlayer.new()
		p.name = str(id)
		heist.players_root.add_child(p)
	heist.reset_state()
	heist.start_heist()
	assert_eq(heist.crew(), 3)
	heist.players_root.get_node("4242").free()
	heist.players_root.get_node("4243").free()
	assert_eq(heist.crew(), 1, "two left: the last one plays solo")
	heist.crew_size = 4
	assert_eq(heist.crew(), 4, "an override wins")


## Review (#377): a guard's grab really uses it.
func test_a_grab_uses_the_crew_size() -> void:
	var heist = HeistScript.new()
	add_child_autofree(heist)
	heist.players_root = Node3D.new()
	add_child_autofree(heist.players_root)
	var me := FakePlayer.new()
	me.name = str(multiplayer.get_unique_id())
	heist.players_root.add_child(me)
	heist.reset_state()
	heist.start_heist()
	var c: GuardCatch = heist.get_guard_catch()
	var g = heist._guards[0]
	for o in heist._guards:
		o.process_mode = Node.PROCESS_MODE_DISABLED
	g.global_position = me.global_position + Vector3(0, 0, -1)
	heist.raise_alarm("test")
	var id := me.name.to_int()
	for crew in [1, 2]:
		heist.crew_size = crew
		c.reset()  # a fresh grab, no heat
		c.grab(g, id)
		assert_eq(int(c._taps.get(id, -1)), CrewScale.taps(crew, GuardCatch.taps_needed(0)), "crew %d taps" % crew)
		assert_almost_eq(float(c._cuff_time.get(id, -1.0)), CrewScale.cuff_time(crew, GuardCatch.cuff_seconds(0, false)), 0.01, "crew %d cuff" % crew)
