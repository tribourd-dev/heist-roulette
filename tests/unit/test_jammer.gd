extends GutTest
## The signal jammer (#45): blind one camera for 30 s, then 60 s recharge on the item.

const HeistScript := preload("res://scripts/gameplay/heist.gd")
const JammerScript := preload("res://scripts/gameplay/jammer.gd")

var heist
var jammer
var players: Node3D
var cam
var item
var events: Array = []


func before_each() -> void:
	heist = HeistScript.new()
	add_child_autofree(heist)
	players = Node3D.new()
	add_child_autofree(players)
	heist.players_root = players
	jammer = JammerScript.new()
	jammer.heist = heist
	add_child_autofree(jammer)
	heist.reset_state()
	heist.start_heist()
	cam = get_tree().get_nodes_in_group("security_cameras")[0]
	for t in heist.get_tools():
		if t.tool_id == "jammer":
			item = t
	events = []
	heist.heist_event.connect(func(kind: String, data: Dictionary) -> void: events.append([kind, data]))


func _player(id: int, pos: Vector3) -> Node3D:
	var p := Node3D.new()
	p.name = str(id)
	players.add_child(p)
	p.global_position = pos
	return p


## A player standing where `cam` is looking right now, 6 m out.
func _player_in_view(id: int) -> Node3D:
	var head: Node3D = cam.get_node("Head")
	var target: Vector3 = head.global_position - head.global_basis.z * 6.0
	return _player(id, target - Vector3(0, 1.2, 0))


func _step_cam(seconds: float, dt := 0.1) -> void:
	var t := 0.0
	while t < seconds - 0.0001:
		cam._physics_process(dt)
		t += dt


func _step_item(seconds: float, dt := 0.5) -> void:
	var t := 0.0
	while t < seconds - 0.0001:
		item._physics_process(dt)
		t += dt


func _target() -> String:
	return "camera:" + str(cam.name)


func test_unjammed_camera_spots_a_player_in_view() -> void:
	_player_in_view(1002)
	_step_cam(0.5)
	assert_gt(cam.suspicion, 0.0, "sanity: the camera sees the player")


func test_jammed_camera_cannot_spot() -> void:
	_player_in_view(1002)
	cam.jam(Jammer.JAM_TIME)
	_step_cam(2.0)
	assert_eq(cam.suspicion, 0.0)
	assert_eq(heist.state, HeistScript.State.CASING, "no alarm")


func test_jam_lasts_30s_then_recovers() -> void:
	cam.jam(Jammer.JAM_TIME)
	_step_cam(Jammer.JAM_TIME - 0.2)
	assert_true(cam.is_jammed(), "still jammed at 29.8 s")
	_step_cam(0.4)
	assert_false(cam.is_jammed(), "back after 30 s")
	_player_in_view(1002)
	_step_cam(0.5)
	assert_gt(cam.suspicion, 0.0, "and it can spot again")


func test_needs_the_jammer_in_hand() -> void:
	_player(1, Vector3.ZERO)
	assert_eq(jammer.get_interaction(_target(), 1), {}, "empty hands")
	item.carried_by = 1
	assert_eq(jammer.get_interaction(_target(), 1).get("prompt"), "Jam this camera")
	assert_eq(jammer.get_interaction(_target(), 1).get("time"), Jammer.USE_TIME)


func test_no_jamming_in_staging() -> void:
	heist.reset_state()
	item.carried_by = 1
	assert_eq(jammer.get_interaction(_target(), 1), {})


func test_jamming_blinds_the_camera_and_reports_it() -> void:
	item.carried_by = 1
	jammer._jam(1, str(cam.name))
	assert_true(cam.is_jammed())
	assert_eq(events.filter(func(e: Array) -> bool: return e[0] == "camera_jammed"),
		[["camera_jammed", {"by": 1, "camera": str(cam.name)}]])


func test_recharge_blocks_reuse_for_60s() -> void:
	item.carried_by = 1
	jammer._jam(1, str(cam.name))
	assert_eq(item.recharge_left, Jammer.RECHARGE)
	var info: Dictionary = jammer.get_interaction("camera:" + str(get_tree().get_nodes_in_group("security_cameras")[1].name), 1)
	assert_true(info.get("info_only", false), "recharging: a hint, not an action")
	assert_string_contains(info.get("prompt", ""), "recharging")
	_step_item(Jammer.RECHARGE - 1.0)
	assert_gt(item.recharge_left, 0.0, "still recharging at 59 s")
	_step_item(1.5)
	assert_eq(item.recharge_left, 0.0)
	_step_cam(Jammer.JAM_TIME + 1.0)  # the first camera recovers too
	assert_eq(jammer.get_interaction(_target(), 1).get("prompt"), "Jam this camera", "ready again")


func test_recharge_survives_handoff() -> void:
	_player(1, Vector3(0, 0, 2))
	item.carried_by = 1
	jammer._jam(1, str(cam.name))
	heist.drop_item_of(1)
	item.carried_by = 1002  # a teammate picks it up
	assert_eq(item.recharge_left, Jammer.RECHARGE, "the recharge belongs to the item")
	assert_true(jammer.get_interaction(_target(), 1002).get("info_only", false))


func test_cannot_jam_while_recharging_even_by_request() -> void:
	item.carried_by = 1
	jammer._jam(1, str(cam.name))
	var other = get_tree().get_nodes_in_group("security_cameras")[1]
	jammer._jam(1, str(other.name))
	assert_false(other.is_jammed(), "the host re-checks the recharge")


func test_play_again_clears_jam_and_recharge() -> void:
	item.carried_by = 1
	jammer._jam(1, str(cam.name))
	heist.reset_state()
	assert_false(cam.is_jammed())
	assert_eq(item.recharge_left, 0.0)


# --- Targeting (pure) -----------------------------------------------------------------

func _never_blocked(_a: Vector3, _b: Vector3) -> bool:
	return false


func test_targets_the_camera_you_look_at() -> void:
	var cams := [["CamA", Vector3(0, 3, -6)]]
	var eye := Vector3(0, 1.6, 0)
	var fwd := (Vector3(0, 3, -6) - eye).normalized()
	assert_eq(Jammer.pick_target(eye, fwd, cams, _never_blocked), "CamA")


func test_no_target_through_walls_or_beyond_8m() -> void:
	var eye := Vector3(0, 1.6, 0)
	var far := [["Far", Vector3(0, 3, -9)]]
	assert_eq(Jammer.pick_target(eye, (far[0][1] - eye).normalized(), far, _never_blocked), "", "beyond 8 m")
	var near := [["Near", Vector3(0, 3, -5)]]
	var fwd: Vector3 = (near[0][1] - eye).normalized()
	assert_eq(Jammer.pick_target(eye, fwd, near, func(_a: Vector3, _b: Vector3) -> bool: return true), "", "wall in between")


func test_must_look_within_15_degrees() -> void:
	var eye := Vector3(0, 1.6, 0)
	var cams := [["CamA", Vector3(0, 3, -6)]]
	var at: Vector3 = (cams[0][1] - eye).normalized()
	assert_eq(Jammer.pick_target(eye, at.rotated(Vector3.UP, deg_to_rad(10)), cams, _never_blocked), "CamA")
	assert_eq(Jammer.pick_target(eye, at.rotated(Vector3.UP, deg_to_rad(25)), cams, _never_blocked), "")


func test_nearest_camera_wins() -> void:
	var eye := Vector3(0, 1.6, 0)
	var cams := [["Far", Vector3(0, 3, -7)], ["Near", Vector3(0, 3, -4)]]
	var fwd := Vector3(0, 0.25, -1).normalized()
	assert_eq(Jammer.pick_target(eye, fwd, cams, _never_blocked), "Near")


# --- player.gd hook -----------------------------------------------------------------

func test_player_asks_providers_for_an_out_of_reach_target() -> void:
	const PlayerScript := preload("res://scripts/gameplay/player.gd")
	var head: Node3D = cam.get_node("Head")
	# Stand ~5 m from the camera, at its feet line, looking straight at it.
	var stand: Vector3 = head.global_position - head.global_basis.z * 5.0
	stand.y = 0.0
	_player(1, stand)
	item.carried_by = 1
	var eye := stand + Vector3(0, 1.6, 0)
	var fwd: Vector3 = (head.global_position - eye).normalized()
	assert_eq(PlayerScript.first_aim_target([jammer], 1, eye, fwd), "camera:" + str(cam.name))
	item.carried_by = 0
	assert_eq(PlayerScript.first_aim_target([jammer], 1, eye, fwd), "", "no jammer, no target")
