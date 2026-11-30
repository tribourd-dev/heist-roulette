extends GutTest
## Civilian temperaments (Phase 6): picked per layout seed, readable while
## casing, and each one plays differently.

const HeistScript := preload("res://scripts/gameplay/heist.gd")

var heist: Node
var me: Node3D


func before_each() -> void:
	heist = HeistScript.new()
	add_child_autofree(heist)
	heist.players_root = Node3D.new()
	add_child_autofree(heist.players_root)
	me = Node3D.new()
	me.name = str(multiplayer.get_unique_id())
	heist.players_root.add_child(me)
	me.global_position = Vector3(20, 0, 20)
	heist._swap_level("jewelry")  # 7 civilians
	heist.reset_state()
	heist.casing_enabled = true
	heist.start_heist()
	for g in heist.get_guards():
		g.process_mode = Node.PROCESS_MODE_DISABLED
	for c in heist.get_civilians():
		c.process_mode = Node.PROCESS_MODE_DISABLED


func _civ() -> Civilian:
	for c in heist.get_civilians():
		if not c.staff:
			return c
	return null


func test_temperament_is_stable_per_seed_and_varies() -> void:
	assert_eq(Civilian.temperament_for(4, "Customer1"), Civilian.temperament_for(4, "Customer1"))
	assert_eq(Civilian.temperament_for(0, "Customer1"), "calm", "seed 0 (tests, dev runs): everyone calm")
	var seen := {}
	for s in range(1, 41):
		seen[Civilian.temperament_for(s, "Customer1")] = true
	assert_eq(seen.size(), Civilian.TEMPERAMENTS.size(), "every temperament turns up over 40 layouts")


func test_every_civilian_gets_one_on_reset() -> void:
	for c in heist.get_civilians():
		if not c.staff:
			assert_eq(c.temperament, Civilian.temperament_for(heist.layout_seed, c.name), c.name)


func test_nervous_and_bold_notice_faster() -> void:
	assert_lt(Civilian.witness_factor("nervous"), 1.0)
	assert_lt(Civilian.witness_factor("bold"), 1.0)
	assert_eq(Civilian.witness_factor("calm"), 1.0)
	var c := _civ()
	c.temperament = "calm"
	var calm := c.witness_time()
	c.temperament = "nervous"
	assert_lt(c.witness_time(), calm)


func test_nervous_screams_cowers_and_guards_come() -> void:
	var c := _civ()
	c.temperament = "nervous"
	var g: Node3D = heist.get_guards()[0]
	g.global_position = c.global_position + Vector3(5, 0, 0)
	g.look_at(g.global_position + Vector3(5, 0, 0), Vector3.UP)  # facing away: hears, doesn't see
	c._meter_full()
	assert_eq(c.cstate, Civilian.CState.PANIC, "cowers instead of reporting")
	assert_true(g.is_investigating(), "a guard 5 m away comes to look")
	assert_false(heist.is_alarm())


func test_a_scream_a_guard_sees_raises_the_alarm() -> void:
	var c := _civ()
	c.temperament = "nervous"
	var g: Node3D = heist.get_guards()[0]
	g.global_position = c.global_position + Vector3(4, 0, 0)
	g.look_at(c.global_position, Vector3.UP)
	c._meter_full()
	assert_true(heist.is_alarm(), "a guard looking at them hears it for what it is")


func test_a_scream_calms_down() -> void:
	var c := _civ()
	c.temperament = "nervous"
	for g in heist.get_guards():
		g.global_position = Vector3(40, 0, 40)
	c._meter_full()
	c._think(Civilian.SCREAM_RECOVER + 0.5, 0)
	assert_eq(c.cstate, Civilian.CState.IDLE, "back to normal after cowering")


func test_a_far_guard_doesnt_hear_the_scream() -> void:
	var c := _civ()
	c.temperament = "nervous"
	var g: Node3D = heist.get_guards()[0]
	g.global_position = c.global_position + Vector3(Civilian.SCREAM_RADIUS + 3.0, 0, 0)
	c._meter_full()
	assert_false(g.is_investigating())


func test_calm_and_bold_report() -> void:
	var c := _civ()
	for t in ["calm", "bold"]:
		c.temperament = t
		c.cstate = Civilian.CState.WITNESS
		c._meter_full()
		assert_eq(c.cstate, Civilian.CState.RUN, t)
	c.temperament = "bold"
	assert_gt(c.run_speed(), Civilian.RUN_SPEED)


func test_nosy_comes_to_loud_noises_only() -> void:
	await get_tree().physics_frame
	var c := _civ()
	c.temperament = "nosy"
	c.cstate = Civilian.CState.IDLE
	var p := c.global_position + Vector3(3, 0, 0)
	heist.make_noise(p, 3.0)  # a walk: not interesting
	assert_null(c._curious_point)
	heist.make_noise(p, 9.0)  # a sprint
	assert_eq(c._curious_point, p)
	c._curious_point = null
	var wall := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.3, 3, 4)
	shape.shape = box
	wall.add_child(shape)
	add_child_autofree(wall)
	wall.global_position = c.global_position + Vector3(1.5, 1.5, 0)
	await get_tree().physics_frame
	heist.make_noise(p, 9.0, false)
	assert_null(c._curious_point, "a wall muffles a noise that isn't heard through walls")
	c._curious_point = null
	c.temperament = "calm"
	heist.make_noise(p, 9.0)
	assert_null(c._curious_point, "only nosy people come and look")


func test_crowd_read_only_while_casing_unmasked_and_close() -> void:
	var read: CrowdRead = heist.get_node("CrowdRead")
	var c := _civ()
	c.temperament = "nervous"
	var id := multiplayer.get_unique_id()
	var target := "civ:" + c.name
	me.global_position = c.global_position + Vector3(2, 0, 0)
	if not heist.is_unmasked(id):
		heist.unmasked_ids.append(id)
	var info := read.get_interaction(target, id)
	assert_false(info.get("info_only", false), "close enough to chat (NpcTalk)")
	assert_string_contains(info.prompt, "Nervous")
	assert_eq(info.time, NpcTalk.CHAT_TIME)
	me.global_position = c.global_position + Vector3(NpcTalk.CHAT_RANGE + 1.0, 0, 0)
	info = read.get_interaction(target, id)
	assert_true(info.get("info_only", false), "farther off: just the read")
	assert_string_contains(info.prompt, "Nervous")
	me.global_position = c.global_position + Vector3(CrowdRead.READ_RANGE + 2.0, 0, 0)
	assert_eq(read.get_interaction(target, id), {}, "too far to read")
	me.global_position = c.global_position + Vector3(2, 0, 0)
	heist.unmasked_ids.erase(id)
	assert_eq(read.get_interaction(target, id), {}, "masked: no time for people-watching")
