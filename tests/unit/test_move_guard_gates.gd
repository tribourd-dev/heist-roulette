extends GutTest
## Movement guard gates (#255): a paused player can't act, secure loot or
## count at the getaway until the pause ends.

const HeistScript := preload("res://scripts/gameplay/heist.gd")
const CLIENT := 777

var heist
var me: Node3D
var them: Node3D


func before_each() -> void:
	heist = HeistScript.new()
	add_child_autofree(heist)
	heist._move_watch.reset()
	var players := Node3D.new()
	add_child_autofree(players)
	heist.players_root = players
	me = Node3D.new()
	me.name = str(multiplayer.get_unique_id())
	players.add_child(me)
	them = Node3D.new()
	them.name = str(CLIENT)
	players.add_child(them)
	me.global_position = Vector3(1, 0.1, 5.5)    # both in the van's green zone
	them.global_position = Vector3(-1, 0.1, 5.5)
	heist.start_heist()


func _now() -> float:
	return Time.get_ticks_msec() / 1000.0


func _pause_client() -> void:
	var t := _now()
	heist._move_watch.observe(CLIENT, Vector3(30, 0, 30), t - 0.1)
	heist._move_watch.observe(CLIENT, Vector3(-1, 0, 5.5), t - 0.067)  # a teleport into the van
	assert_false(heist.move_ok(CLIENT), "paused")


func _end_pause() -> void:
	heist._move_watch._states[CLIENT].paused_until = _now() - 0.01


func test_paused_client_fails_hold_ok_even_for_instant_actions() -> void:
	_pause_client()
	assert_false(heist.hold_ok(CLIENT, "anything", 0.0))
	_end_pause()
	assert_true(heist.hold_ok(CLIENT, "anything", 0.0))


func test_paused_carrier_secures_after_the_pause() -> void:
	_pause_client()
	var bag = heist._bags[2]
	bag.carried_by = CLIENT
	heist._physics_process(0.016)
	assert_false(bag.secured, "a teleport into the van secures nothing")
	_end_pause()
	heist._physics_process(0.016)
	assert_true(bag.secured, "still in the van once the pause ends: secured")


func test_paused_player_misses_the_getaway() -> void:
	heist.cash = 1000
	_pause_client()
	heist._escape()
	assert_eq(Array(heist.escaped_ids), [me.name.to_int()])


func test_every_action_entry_checks_move_ok() -> void:
	var heist_src: String = (HeistScript as Script).source_code
	for fn in ["func hold_ok(", "func _record_start(", "func _escape("]:
		var at := heist_src.find(fn)
		assert_gt(at, -1, fn)
		assert_string_contains(heist_src.substr(at, 700), "move_ok(", fn)
	var loop := heist_src.find("_secure(item)  # only loot is secured")
	assert_string_contains(heist_src.substr(loop - 120, 120), "move_ok(", "van securing")
	for f in ["hostages", "restraints", "takedowns", "teller", "weapons"]:
		var src: String = load("res://scripts/gameplay/%s.gd" % f).source_code
		var at := src.find("func request_action_start(")
		assert_gt(at, -1, f)
		assert_string_contains(src.substr(at, 400), "move_ok(", "%s request_action_start" % f)


func test_teleporting_with_loot_drops_it_where_they_were() -> void:
	var bag = heist._bags[2]
	bag.carried_by = CLIENT
	_pause_client()  # from (30, 0, 30) into the van
	assert_eq(bag.carried_by, 0, "dropped")
	assert_almost_eq(bag.global_position.x, 30.0, 0.5)
	assert_almost_eq(bag.global_position.z, 30.0, 0.5)
	assert_false(bag.secured)


func test_restraints_start_without_a_level_reference_is_safe() -> void:
	var r = preload("res://scripts/gameplay/restraints.gd").new()
	add_child_autofree(r)
	r.heist = null
	r.request_action_start("grab", CLIENT)  # the host's first tick hasn't run yet
	assert_true(true, "no null call")
