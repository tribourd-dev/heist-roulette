extends GutTest
## Looping sounds and ambience (#71, loops.gd): which loops play from synced
## state, the sirens' rise with the police timer, and the shipped loop files.

const LoopsScript := preload("res://scripts/audio/loops.gd")
const HeistScript := preload("res://scripts/gameplay/heist.gd")
const Levels := preload("res://scripts/levels/levels.gd")

var _heist: Node
var _players: Node3D


class FakePlayer:
	extends Node3D
	var using_tool := ""


func after_each() -> void:
	if is_instance_valid(_heist):
		_heist.queue_free()
	if is_instance_valid(_players):
		_players.queue_free()
	_heist = null
	_players = null
	await get_tree().process_frame


func _build(id: String) -> Node:
	var h: Node = HeistScript.new()
	h.layout_seed = 0
	add_child(h)
	_heist = h
	h.players_root = Node3D.new()
	add_child(h.players_root)
	_players = h.players_root
	h._swap_level(id)
	for g in h.get_guards():
		g.process_mode = Node.PROCESS_MODE_DISABLED
	for c in h.get_civilians():
		c.process_mode = Node.PROCESS_MODE_DISABLED
	return h


func test_sirens_close_in_as_the_timer_runs_out() -> void:
	var st := HeistScript.State
	assert_eq(LoopsScript.siren_db(st.CASING, 90.0, 90.0), -80.0, "no sirens while casing")
	assert_eq(LoopsScript.siren_db(st.ESCAPED, 0.0, 90.0), -80.0, "none after the getaway")
	var far: float = LoopsScript.siren_db(st.ALARM, 90.0, 90.0)
	var mid: float = LoopsScript.siren_db(st.ALARM, 45.0, 90.0)
	var near: float = LoopsScript.siren_db(st.ALARM, 0.0, 90.0)
	assert_almost_eq(far, LoopsScript.SIREN_FAR_DB, 0.01)
	assert_lt(far, mid)
	assert_lt(mid, near)
	assert_almost_eq(near, LoopsScript.SIREN_NEAR_DB, 0.01)
	assert_eq(LoopsScript.siren_db(st.ASSAULT, 0.0, 90.0), LoopsScript.SIREN_ASSAULT_DB)


func test_only_the_drill_and_laptop_loop() -> void:
	assert_eq(LoopsScript.tool_sound("drill"), "drill")
	assert_eq(LoopsScript.tool_sound("laptop"), "laptop")
	assert_eq(LoopsScript.tool_sound("lockpicks"), "", "lockpicks have their own clicks")
	assert_eq(LoopsScript.tool_sound(""), "")


func test_every_loop_and_every_target_ships_a_looping_file() -> void:
	for sound: String in LoopsScript.SOUNDS:
		if sound == "room":
			continue
		var f := LoopsScript.file_for(sound)
		assert_ne(f, "", "loop_%s.ogg" % sound)
		if f != "":
			assert_true((load(f) as AudioStreamOggVorbis).loop, "%s loops" % sound)
	for id: String in Levels.ALL:
		var f := LoopsScript.file_for("room", id)
		assert_ne(f, "", "amb_room_%s.ogg" % id)
		if f != "":
			assert_true((load(f) as AudioStreamOggVorbis).loop, "room tone %s loops" % id)


func test_what_plays_follows_the_heist() -> void:
	var h := _build("bank")
	var loops = LoopsScript.new()
	add_child_autofree(loops)
	h.state = HeistScript.State.STAGING
	var want: Dictionary = loops._wanted()
	assert_true(want.has("room:bank") and want.has("van"), "staging: the bank's room tone and the van idling")
	assert_false(want.has("sirens"))
	h.state = HeistScript.State.CASING
	h.cameras_on = true
	var p := Node3D.new()
	p.name = "7"
	_players.add_child(p)
	want = loops._wanted()
	assert_false(want.has("tool:7"), "a player not using a tool makes no loop")
	assert_true(want.keys().any(func(k: String) -> bool: return k.begins_with("cam:")), "active cameras whir")
	h.cameras_on = false
	want = loops._wanted()
	assert_false(want.keys().any(func(k: String) -> bool: return k.begins_with("cam:") or k.begins_with("laser:")), "cameras off: no servo, no lasers")
	h.state = HeistScript.State.ALARM
	h.time_left = 10.0
	want = loops._wanted()
	assert_true(want.has("sirens"), "alarm: sirens")
	h.state = HeistScript.State.ESCAPED
	want = loops._wanted()
	assert_true(want.is_empty(), "after the heist: silence (the stingers play)")


func test_a_player_using_the_drill_gets_a_drill_loop_at_them() -> void:
	var h := _build("bank")
	h.state = HeistScript.State.CASING
	var loops = LoopsScript.new()
	add_child_autofree(loops)
	var p := FakePlayer.new()  # player.gd syncs `using_tool`; its scene isn't needed here
	p.name = "5"
	_players.add_child(p)
	p.using_tool = "drill"
	var want: Dictionary = loops._wanted()
	assert_true(want.has("tool:5"))
	assert_eq(want["tool:5"].sound, "drill")
	assert_eq(want["tool:5"].node, p, "it follows the player")
	p.using_tool = "lockpicks"
	assert_false(loops._wanted().has("tool:5"))


func test_loops_fade_in_and_out_and_free_their_players() -> void:
	var loops = LoopsScript.new()
	add_child_autofree(loops)
	var src := Node3D.new()
	add_child_autofree(src)
	loops._t = -100.0  # no re-working-out during the test: only what we tell it
	loops._reconcile({"x": {"sound": "drill", "node": src, "db": 0.0}})
	assert_eq(loops.playing(), {"x": "drill"})
	assert_eq(loops.get_child_count(), 1)
	for i in 10:
		loops._process(0.1)
	assert_almost_eq(loops._loops["x"].db, 0.0, 0.01, "faded in")
	loops._reconcile({})
	assert_eq(loops.playing(), {}, "no longer wanted")
	for i in 10:
		loops._process(0.1)
	assert_false(loops._loops.has("x"), "faded out and freed")


func test_a_burning_charge_and_live_lasers_hum() -> void:
	var h := _build("chemical")
	h.state = HeistScript.State.CASING
	h.cameras_on = true
	var loops = LoopsScript.new()
	add_child_autofree(loops)
	var door: RollUpDoor = null
	for n in loops._scan(h):
		if n is RollUpDoor:
			door = n
	assert_not_null(door, "the chemical supply has a roll-up door")
	if door == null:
		return
	assert_false(loops._wanted().has("fuse:%d" % door.get_instance_id()), "not burning yet")
	door.burn_left = 5.0
	assert_true(loops._wanted().has("fuse:%d" % door.get_instance_id()), "burning: the fuse fizzes at the door")
	assert_eq(loops._wanted()["fuse:%d" % door.get_instance_id()].node, door)


func test_casino_lasers_hum_only_while_live() -> void:
	var h := _build("casino")
	h.state = HeistScript.State.CASING
	h.cameras_on = true
	var loops = LoopsScript.new()
	add_child_autofree(loops)
	var lasers: LaserGrid = h.level.get_node("CountLasers")
	var key := "laser:%d" % lasers.get_instance_id()
	assert_true(loops._wanted().has(key), "live lasers hum")
	h.cameras_on = false
	assert_false(loops._wanted().has(key), "panel off: lasers off, no hum")
