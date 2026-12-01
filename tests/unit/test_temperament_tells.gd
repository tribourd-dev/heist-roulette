extends GutTest
## Temperament tells (#276): each temperament has tells no other has (idle
## poses and behaviour), so a casing crew can read the crowd without the read
## prompt; nervous people glance about, nosy ones watch unmasked crew, bold ones stride.

const HeistScript := preload("res://scripts/gameplay/heist.gd")

var heist
var me: Node3D
var civ: Civilian


func before_each() -> void:
	heist = HeistScript.new()
	add_child_autofree(heist)
	var players := Node3D.new()
	add_child_autofree(players)
	heist.players_root = players
	me = Node3D.new()
	me.name = str(multiplayer.get_unique_id())
	players.add_child(me)
	heist.reset_state()
	heist.start_heist()
	for g in heist._guards:
		g.process_mode = Node.PROCESS_MODE_DISABLED
	for c in heist.get_civilians():
		c.process_mode = Node.PROCESS_MODE_DISABLED  # stepped by hand
	civ = heist.get_civilians()[0]
	me.global_position = civ.global_position + Vector3(20, 0.1, 0)


func test_every_temperament_has_its_own_tells() -> void:
	var seen := {}
	for t: String in Civilian.TEMPERAMENTS:
		var tells := Civilian.tells(t)
		assert_false(tells.is_empty(), "%s has a tell" % t)
		for tell: String in tells:
			assert_false(seen.has(tell), "%s's tell %s is also %s's" % [t, tell, seen.get(tell, "")])
			seen[tell] = t


func test_idle_poses_come_from_the_temperament() -> void:
	for t: String in Civilian.TEMPERAMENTS:
		for roll in [0.0, 0.3, 0.6, 0.99]:
			assert_true(("pose:" + (Civilian.activity_for(t, roll) if Civilian.activity_for(t, roll) != "" else "stand")) in Civilian.tells(t))


func test_bold_people_stride() -> void:
	assert_gt(Civilian.walk_speed_for("bold"), Civilian.walk_speed_for("calm"))
	for t in ["calm", "nervous", "nosy"]:
		assert_eq(Civilian.walk_speed_for(t), Civilian.WALK_SPEED)


## Stand them still and step their idle (as the host does: _think) for
## `seconds`; returns the most the body model turned (look_yaw). Their real
## facing, which decides what they see, must not move.
func _idle_turn(seconds: float) -> float:
	civ._pause = 100.0
	var facing: float = civ.rotation.y
	var most := 0.0
	var t := 0.0
	while t < seconds:
		civ._think(0.05, 0)
		most = maxf(most, absf(civ.look_yaw))
		t += 0.05
	assert_almost_eq(civ.rotation.y, facing, 0.0001, "a tell never turns what they see")
	return most


func test_nervous_people_glance_over_their_shoulder() -> void:
	civ.temperament = "nervous"
	assert_gt(_idle_turn(Civilian.GLANCE_EVERY.y + Civilian.GLANCE_TIME + 0.5), 0.5, "a glance turns the body well round")


func test_a_glance_turns_back() -> void:
	civ.temperament = "nervous"
	civ._look_wait = 0.0
	_idle_turn(Civilian.GLANCE_TIME + 1.0)
	assert_almost_eq(civ.look_yaw, 0.0, 0.05, "back to facing ahead, no drift")


func test_calm_and_bold_people_stand_still() -> void:
	for t in ["calm", "bold"]:
		civ.temperament = t
		assert_almost_eq(_idle_turn(6.0), 0.0, 0.001, t)


func test_nosy_people_watch_unmasked_crew_nearby() -> void:
	civ.temperament = "nosy"
	heist.unmasked_ids = PackedInt32Array([me.name.to_int()])
	var side := civ.global_basis.x.normalized()  # to their right, not where they face
	me.global_position = civ.global_position + side * 3.0 + Vector3(0, 0.1, 0)
	await wait_physics_frames(2)
	civ._look_wait = 0.0
	_idle_turn(1.0)
	assert_almost_eq(civ.look_yaw, civ._yaw_to(me.global_position), 0.2, "the body turned to watch")


func test_nosy_people_ignore_masked_crew() -> void:
	civ.temperament = "nosy"
	heist.unmasked_ids = PackedInt32Array()
	me.global_position = civ.global_position + civ.global_basis.x.normalized() * 3.0
	civ._look_wait = 0.0
	assert_almost_eq(_idle_turn(3.0), 0.0, 0.001, "a masked crew member is the witness meter's business")


func test_a_look_ends_when_they_stop_standing_about() -> void:
	civ.temperament = "nervous"
	civ._look_wait = 0.0
	civ._pause = 100.0
	civ._think(0.05, 0)
	civ._think(0.05, 0)
	assert_gt(civ._look_left, 0.0)
	civ.cstate = Civilian.CState.HELD
	for i in 40:
		civ._think(0.05, 0)
	assert_almost_eq(civ.look_yaw, 0.0, 0.05, "held: facing ahead again")
	assert_eq(civ._look_left, 0.0, "the glance doesn't resume later")


func test_play_again_forgets_a_look() -> void:
	civ.look_yaw = 1.0
	civ._look_left = 0.5
	civ.reset()
	assert_eq(civ.look_yaw, 0.0)
	assert_eq(civ._look_left, 0.0)
