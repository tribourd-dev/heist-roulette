extends "res://tests/unit/gb_room_harness.gd"
## The president's diary and the vault inspection (vault routes #479): the
## diary gives `inspection_time` and the prep board shows when; at the seed's
## bank second the man-trap is held open 60 s and the booth guard goes to the
## vault door; once; an alarm first cancels it.

const ScyDiary := preload("res://scripts/levels/grand_bank/roles/scy_diary.gd")


func before_all() -> void:
	await make(0)


func after_all() -> void:
	await unmake()


func before_each() -> void:
	fresh()


func _insp() -> Node:
	return lvl.get_node("Inspection")


func _at(t: float) -> void:
	lvl.clock.elapsed = t
	lvl.clock.offset = 0.0


func test_diary() -> void:
	var at: float = ScyDiary.AT[lvl.choice("inspection", 3)]
	assert_eq(offer("scy_diary").prompt, "Read the president's diary")
	assert_eq(offer("scy_diary").time, 3.0)
	use("scy_diary")
	assert_true(lvl.keyring.has_note("inspection_time"))
	var rows := PrepBoard.rows(PrepBoard.state_of(heist))
	assert_has(rows[3].answers, "Inspection at %s" % BankClock.face(at), "the man-trap's row shows when")


func test_inspection_happens() -> void:
	var at: float = ScyDiary.AT[lvl.choice("inspection", 3)]
	assert_eq(_insp().at, at)
	assert_eq(ScyDiary.AT, [300.0, 420.0, 540.0] as Array[float])
	_at(at - 1.0)
	_insp().step()
	assert_false("inspection" in kinds(), "not yet")
	_at(at)
	_insp().step()
	assert_true("inspection" in kinds())
	assert_eq(events[kinds().find("inspection")][1], {"at": at})
	assert_true(lvl.man_trap.door_out.open and lvl.man_trap.door_in.open, "both doors held")
	assert_eq(lvl.man_trap.hold_left, 60.0)
	var guard: Node3D = lvl.population.booth_guard
	assert_eq(lvl.errands.errand_of(guard), "inspection", "the booth guard stands by at the vault door")


func test_once() -> void:
	_at(1000.0)
	_insp().step()
	_insp().step()
	assert_eq(kinds().count("inspection"), 1)
	fresh()
	_at(1000.0)
	_insp().step()
	assert_eq(kinds().count("inspection"), 1, "Play again: once more (events were cleared)")


func test_not_in_alarm() -> void:
	heist.raise_alarm("test")
	_at(1000.0)
	_insp().step()
	assert_false("inspection" in kinds(), "the alarm cancels it")


func test_scy_placed() -> void:
	assert_true(in_room("scy_diary", "SCY"), "seed 0")
	await make(1)
	assert_true(in_room("scy_diary", "SCY"), "seed 1")
