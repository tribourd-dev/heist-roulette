extends GutTest
## A saboteur for duos (#378): the rules that assumed three or more players.
## The van needs both aboard; one cuff on the lone crew member doesn't end it
## at once (the saboteur may free them, to keep cover); a crew that walks out
## isn't a saboteur win; tying tasks aren't offered to a duo saboteur.

const HeistScript := preload("res://scripts/gameplay/heist.gd")
const B := 4242


class FakePlayer extends Node3D:
	func respawn(pos: Vector3, _yaw := 0.0) -> void:
		global_position = pos


class FakeRoles extends Node:
	var sab := 0

	func _ready() -> void:
		add_to_group("roles")

	func saboteur_id() -> int:
		return sab


var heist
var me: FakePlayer
var other: FakePlayer
var roles: FakeRoles
var ended := []


func before_each() -> void:
	roles = FakeRoles.new()
	add_child_autofree(roles)
	heist = HeistScript.new()
	add_child_autofree(heist)
	heist.players_root = Node3D.new()
	add_child_autofree(heist.players_root)
	me = FakePlayer.new()
	me.name = str(multiplayer.get_unique_id())
	heist.players_root.add_child(me)
	other = FakePlayer.new()
	other.name = str(B)
	heist.players_root.add_child(other)
	roles.sab = me.name.to_int()  # I'm the saboteur; B is the crew
	heist.reset_state()
	heist.start_heist()
	for g in heist._guards:
		g.process_mode = Node.PROCESS_MODE_DISABLED
		g.global_position = Vector3(-30, 0, 30)
	for c in heist.get_civilians():
		c.process_mode = Node.PROCESS_MODE_DISABLED
	ended = []
	heist.heist_ended.connect(func(o: Dictionary) -> void: ended.append(o))
	me.global_position = Vector3(20, 0.1, 20)
	other.global_position = Vector3(22, 0.1, 20)


func test_the_van_needs_both_in_a_duo() -> void:
	assert_eq(HeistScript.van_quorum(2), 2, "a saboteur can't drive off alone")
	assert_eq(HeistScript.van_need(2, true), 2)
	assert_eq(HeistScript.van_quorum(1), 1)
	assert_eq(HeistScript.van_quorum(3), 2, "three or more: half, as before")
	assert_eq(HeistScript.van_quorum(4), 2)


func test_one_cuff_doesnt_end_a_duo_at_once() -> void:
	heist.cuff(B)
	await wait_physics_frames(5)
	assert_true(ended.is_empty(), "the saboteur could still free them")
	heist.cuffed_ids.erase(B)  # freed
	await wait_physics_frames(2)
	heist.cuff(B)
	await wait_seconds(HeistScript.CREW_CAUGHT_GRACE + 0.5)
	assert_eq(ended.size(), 1, "left in cuffs: the heist is lost")
	assert_eq(ended[0].winner, "none", "the bank wins, not the saboteur (#516)")


func test_a_crew_that_walked_out_isnt_a_saboteur_win() -> void:
	other.free()
	await wait_physics_frames(3)
	assert_eq(ended.size(), 1)
	assert_eq(ended[0].winner, "none", "nobody beat anybody: no saboteur win to farm")


func test_three_or_more_still_end_at_once_when_all_crew_are_caught() -> void:
	var third := FakePlayer.new()
	third.name = "4243"
	heist.players_root.add_child(third)
	third.global_position = Vector3(24, 0.1, 20)
	heist.cuff(B)
	heist.cuff(4243)
	await wait_physics_frames(3)
	assert_eq(ended.size(), 1)


func test_duo_saboteur_tasks_leave_out_tying() -> void:
	var lines := SabotageTasks.pick("bank", 7, 50, 2)
	for l in lines:
		assert_false("tied up" in l, l)
	assert_gt(SabotageTasks.pick("bank", 7, 50, 3).size(), lines.size())


func test_coop_tutorial_part_one_has_no_saboteur() -> void:
	assert_string_contains(FileAccess.get_file_as_string("res://scripts/gameplay/tutorial.gd"), "_coop_saboteur(")
	assert_eq(Tutorial._coop_saboteur(2), -1, "two humans training: nobody")
	assert_eq(Tutorial._coop_saboteur(3), Network.NOT_FORCED, "three or more: the usual deal")


## A bigger crew down to two free keeps the half (the saboteur holding someone
## can't veto the van by staying away).
func test_a_bigger_crew_down_to_two_keeps_the_half() -> void:
	assert_eq(HeistScript.van_quorum(2, 3), 1)
	assert_eq(HeistScript.van_quorum(2, 2), 2)
