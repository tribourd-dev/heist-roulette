extends GutTest
## The Golden Ace (#82): keycard doors, the count room lasers, the pit boss,
## a crowded floor. Rules: docs/superpowers/specs/2026-11-29-content-complete-design.md

const HeistScript := preload("res://scripts/gameplay/heist.gd")

var heist
var me: Node3D


func before_each() -> void:
	heist = HeistScript.new()
	add_child_autofree(heist)
	var players := Node3D.new()
	add_child_autofree(players)
	heist.players_root = players
	me = Node3D.new()
	me.name = str(multiplayer.get_unique_id())
	players.add_child(me)
	heist._swap_level("casino")
	heist.reset_state()
	heist.start_heist()
	for g in heist._guards:
		g.process_mode = Node.PROCESS_MODE_DISABLED
	for c in heist.get_civilians():
		c.process_mode = Node.PROCESS_MODE_DISABLED


func _id() -> int:
	return me.name.to_int()


func test_registered_third() -> void:
	assert_eq(Levels.ORDER[2], "casino")
	assert_eq(heist.level.display_name(), "The Golden Ace")
	assert_eq(heist.brief().slice(2, 2 + CasinoLevel.BRIEF.size()), CasinoLevel.BRIEF, "after the job's line (#227) and the score line")
	assert_eq(heist.brief().slice(2 + CasinoLevel.BRIEF.size()), heist.level.ways_in(), "then the ways in (#259)")


func test_layout_pieces() -> void:
	for id in ["cage_door", "count_door", "panel", "office_door"]:
		assert_true(heist.level.obstacles.has(id), id)
	assert_true(heist.level.obstacles.cage_door is KeycardDoor)
	assert_not_null(heist.level.get_node_or_null("CountLasers"))
	assert_eq(heist.get_civilians().size(), 7, "2 dealers, the valet, 3 gamblers on the floor and a high roller upstairs (#259)")
	var staff := 0
	for c in heist.get_civilians():
		if c.staff:
			staff += 1
	assert_eq(staff, 3, "the dealers and the valet carry keycards")
	assert_eq(heist.level.cameras.size(), 7, "the floor, cage and count room as ever; the balcony, lane, tunnel and garage (#259)")
	var bags: Array = heist.level.bags.filter(func(b): return b.name != "JobItem")
	assert_eq(bags.filter(func(b): return b.kind in ["cage", "count"]).size(), 6, "4 in the cage + 2 count carts, as ever")
	assert_eq(bags.size(), 13, "plus the reserve's 3, the salon's chips, the eye in the sky's and the suite's (#259)")


func test_count_room_lasers_and_the_panel() -> void:
	var lasers: LaserGrid = heist.level.get_node("CountLasers")
	assert_true(lasers.is_live())
	heist.cameras_on = false
	assert_false(lasers.is_live(), "the security panel kills the lasers here")
	heist.cameras_on = true
	me.global_position = Vector3(9, 0.1, -18.9)
	lasers._physics_process(0.1)
	assert_true(heist.is_alarm())
	assert_eq(HeistLog.alarm_source(heist.alarm_reason), "laser")


func test_pit_boss_opens_the_cage_in_12s() -> void:
	var boss = heist.get_teller()
	assert_eq(boss.interact_id, "pit_boss")
	var door: KeycardDoor = heist.level.obstacles.cage_door
	me.global_position = door.global_position + Vector3(-0.9, -1.4, 0)
	boss.global_position = door.global_position + Vector3(-2.0, -1.5, 0.4)
	boss.escorted_by = _id()
	for i in 115:
		boss._step_escort(0.1)
	assert_false(door.open, "not yet")
	for i in 10:
		boss._step_escort(0.1)
	assert_true(door.open)
	assert_eq(HeistLog.alarm_source("The pit boss hit the panic button!"), "pit_boss")


func test_hostage_area_is_the_staff_room() -> void:
	var area: AABB = heist.level.hostage_area()
	assert_true(area.has_point(Vector3(-2.5, 0, -19)))


func test_objectives_fit() -> void:
	var ids: Array[String] = heist.level.objective_ids()
	assert_false("vault_cracker" in ids)
	assert_false("case_smasher" in ids)
	assert_true("ghost" in ids)
	assert_gt(SabotageTasks.for_level("casino").size(), 5)
