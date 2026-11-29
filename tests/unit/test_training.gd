extends GutTest
## The practice warehouse (#151): the tutorial's target, hidden from the job board.

const HeistScript := preload("res://scripts/gameplay/heist.gd")

var heist


func before_each() -> void:
	heist = HeistScript.new()
	add_child_autofree(heist)
	heist.players_root = Node3D.new()
	add_child_autofree(heist.players_root)
	heist._swap_level("training")
	heist.reset_state()


func test_registered_but_not_on_the_job_board() -> void:
	assert_true(Levels.has("training"))
	assert_false("training" in Levels.ORDER)
	assert_eq(Levels.next_id("training"), Levels.ORDER[0], "the job board moves on to a real target")


func test_the_course() -> void:
	assert_eq(heist.level.display_name(), "Practice Warehouse")
	for id in ["office_door", "panel", "vault", "gate"]:
		assert_true(heist.level.obstacles.has(id), id)
	assert_eq(heist.level.cameras.size(), 1, "one camera on a pole")
	assert_eq(heist.level.guards.size(), 1, "the training guard")
	assert_eq(heist.level.bags.size(), 5, "2 in the mock vault + 3 on the pallet")
	assert_ne(heist.level.hostage_area().size, Vector3.ZERO)
	assert_gt(SabotageTasks.for_level("training").size(), 2)


func test_mannequin_never_reports() -> void:
	var m: Civilian = heist.get_civilians()[0]
	assert_true(m.inert)
	heist.start_heist()
	for i in 40:
		m._think(0.1, multiplayer.get_unique_id())
	assert_eq(m.cstate, Civilian.CState.IDLE)
	assert_eq(m.witness, 0.0)
	m.set_held(5)
	m.set_tied(true)
	assert_eq(m.cstate, Civilian.CState.TIED, "but it can be grabbed and tied")


func test_builds_mirrored_and_on_hard() -> void:
	heist.layout_seed = 3
	heist.difficulty = "hard"
	heist._swap_level("training")
	assert_true(heist.level.mirrored)
	assert_eq(heist.level.obstacles.vault.position.x, -2.0)
	for b in heist.level.bags:
		assert_between(b.position.y, 0.0, 1.0)
