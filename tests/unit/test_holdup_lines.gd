extends GutTest
## Hold-up lines and aiming down sights (#267): which lines are offered, what
## people do (by temperament, staff role, guard state), host validation, the
## crowd, walks, counting once, the keyholder; and the aim maths (HeldView,
## CameraFeel, player look and picking, the HUD list, the third-person hold).

const HeistScript := preload("res://scripts/gameplay/heist.gd")
const PlayerScript := preload("res://scripts/gameplay/player.gd")
const ToolItemScript := preload("res://scripts/gameplay/tool_item.gd")


class FakePlayer extends Node3D:
	var aiming := false

	func respawn(pos: Vector3, _yaw := 0.0) -> void:
		global_position = pos


var heist
var me: Node3D
var hl: HoldupLines
var civ: Civilian


func before_each() -> void:
	heist = HeistScript.new()
	add_child_autofree(heist)
	heist.players_root = Node3D.new()
	add_child_autofree(heist.players_root)
	me = FakePlayer.new()
	me.name = str(multiplayer.get_unique_id())
	heist.players_root.add_child(me)
	heist.reset_state()
	heist.start_heist()
	hl = heist.get_holdup_lines()
	for g in heist._guards:
		g.process_mode = Node.PROCESS_MODE_DISABLED
		g.global_position = Vector3(14, 0, -20)
	for c in heist.get_civilians():
		c.process_mode = Node.PROCESS_MODE_DISABLED
		c.global_position = Vector3(14, 0, -18)
	civ = heist.get_civilians()[0]
	civ.global_position = Vector3(-3, 0, -3)
	me.global_position = Vector3(2, 0, -3)
	me.rotation.y = PI / 2.0  # facing -X: civ is 5 m straight ahead
	me.aiming = true
	await wait_physics_frames(2)


func _id() -> int:
	return me.name.to_int()


func _hold(tool: String) -> Node:
	for t in heist.get_tools():
		if t.tool_id == tool:
			t.carried_by = _id()
			return t
	return null


func _say(line: String, target := "") -> bool:
	return hl.say_line(_id(), line, target)


func _cool() -> void:
	hl.host_step(HoldupLines.CROWD_COOLDOWN + 0.1)


# --- Pure: what's offered --------------------------------------------------------

func test_single_lines_by_state() -> void:
	assert_eq(HoldupLines.single_lines({}), [] as Array[String])
	assert_eq(HoldupLines.single_lines({"who": "calm", "free": true}), ["hands_up", "phone"] as Array[String])
	assert_eq(HoldupLines.single_lines({"who": "calm", "free": true, "near": false}), ["hands_up"] as Array[String],
		"the phone line is for arm's length")
	assert_false("phone" in HoldupLines.single_lines({"who": "calm", "tied": true, "restrained": true}),
		"tied people are searched by hand")
	assert_eq(HoldupLines.single_lines({"who": "calm", "surrendered": true}), ["phone", "walk", "count"] as Array[String])
	assert_eq(HoldupLines.single_lines({"who": "calm", "surrendered": true, "frisked": true, "counted": true}),
		["walk"] as Array[String])
	assert_eq(HoldupLines.single_lines({"who": "calm", "surrendered": true, "walking": true}),
		["phone", "stay", "count"] as Array[String], "your walker: stay instead of walk")
	assert_false("walk" in HoldupLines.single_lines({"who": "calm", "surrendered": true, "has_walker": true}),
		"one walker each")
	assert_false("walk" in HoldupLines.single_lines({"who": "calm", "surrendered": true, "walker": true}),
		"not someone else's walker")
	assert_eq(HoldupLines.single_lines({"who": "guard", "free": true}), ["hands_up"] as Array[String])
	assert_eq(HoldupLines.single_lines({"who": "guard", "surrendered": true}), ["count"] as Array[String])
	assert_eq(HoldupLines.single_lines({"who": "keyholder", "keyholder_free": true}), ["open_vault"] as Array[String])
	assert_eq(HoldupLines.single_lines({"who": "keyholder", "keyholder_free": true, "opens_safe": true}),
		["open_safe"] as Array[String])
	assert_eq(HoldupLines.single_lines({"who": "keyholder"}), [] as Array[String], "already escorted")


func test_crowd_lines_need_a_crowd_and_the_shot_is_always_last() -> void:
	assert_eq(HoldupLines.lines_for({}, 0, 0), ["shot"] as Array[String])
	assert_eq(HoldupLines.lines_for({}, 2, 0), ["crowd_floor", "crowd_freeze", "shot"] as Array[String])
	var all := HoldupLines.lines_for({"who": "calm", "free": true}, 2, 1)
	assert_eq(all, ["hands_up", "phone", "crowd_floor", "crowd_freeze", "crowd_phones", "shot"] as Array[String])


# --- Pure: what people do -----------------------------------------------------------

func test_hands_up_varies_by_who() -> void:
	var free := {"free": true}
	assert_eq(HoldupLines.reaction("hands_up", "calm", free, false), {"do": "surrender", "time": 20.0, "reply": "calm"})
	assert_eq(HoldupLines.reaction("hands_up", "nervous", free, false).time, 30.0)
	assert_eq(HoldupLines.reaction("hands_up", "bold", free, false).time, 10.0)
	assert_eq(HoldupLines.reaction("hands_up", "guard", free, false).time, 20.0)
	assert_eq(HoldupLines.reaction("hands_up", "calm", {}, false).do, "", "not free: nothing")


func test_phone_bold_refuses_unless_already_surrendered() -> void:
	assert_eq(HoldupLines.reaction("phone", "bold", {"free": true}, false).do, "refuse")
	assert_eq(HoldupLines.reaction("phone", "bold", {"surrendered": true}, false), {"do": "phone", "time": 0.0, "reply": "*"})
	assert_eq(HoldupLines.reaction("phone", "calm", {"restrained": true}, false).do, "", "tied: by hand")
	assert_eq(HoldupLines.reaction("phone", "calm", {"free": true}, false).time, HoldupLines.PHONE_SURRENDER)
	assert_eq(HoldupLines.reaction("phone", "guard", {"free": true}, false).do, "")
	assert_eq(HoldupLines.reaction("phone", "calm", {"free": true, "frisked": true}, false).do, "")


func test_crowd_floor_bold_runs_unless_a_shot_went_off() -> void:
	var free := {"free": true}
	assert_eq(HoldupLines.reaction("crowd_floor", "bold", free, false).do, "run")
	assert_eq(HoldupLines.reaction("crowd_floor", "bold", free, true), {"do": "floor", "time": 15.0, "reply": "bold"})
	assert_eq(HoldupLines.reaction("crowd_floor", "nervous", free, false).do, "floor")
	assert_eq(HoldupLines.reaction("crowd_floor", "guard", free, false).do, "", "guards need their own Hands up!")
	assert_eq(HoldupLines.reaction("crowd_floor", "calm", {}, false).do, "", "out cold or tied: nothing")
	assert_eq(HoldupLines.reaction("crowd_floor", "calm", {"surrendered": true}, false).do, "",
		"already down: shouting again doesn't top them up")


func test_crowd_freeze_works_on_bold_but_not_guards() -> void:
	assert_eq(HoldupLines.reaction("crowd_freeze", "bold", {"free": true}, false).time, HoldupLines.FREEZE_TIME)
	assert_eq(HoldupLines.reaction("crowd_freeze", "guard", {"free": true}, false).do, "")


func test_count_varies_and_works_once() -> void:
	assert_eq(HoldupLines.reaction("count", "calm", {"surrendered": true}, false).time, 45.0)
	assert_eq(HoldupLines.reaction("count", "nervous", {"surrendered": true}, false).time, 35.0)
	assert_eq(HoldupLines.reaction("count", "bold", {"surrendered": true}, false).time, 20.0)
	assert_eq(HoldupLines.reaction("count", "guard", {"surrendered": true}, false).time, 30.0)
	assert_eq(HoldupLines.reaction("count", "calm", {"surrendered": true, "counted": true}, false).do, "refuse")


func test_every_reaction_has_an_answer() -> void:
	var whos := ["calm", "nervous", "bold", "nosy", "staff", "guard", "keyholder"]
	var states := [{"free": true}, {"surrendered": true}, {"surrendered": true, "counted": true}, {"restrained": true}]
	for line: String in HoldupLines.LINES:
		if line == "shot":
			continue
		for who: String in whos:
			for st: Dictionary in states:
				for shot in [false, true]:
					var r := HoldupLines.reaction(line, who, st, shot)
					if r.do != "" and r.get("reply", "") != "":
						assert_ne(HoldupLines.reply_text(line, r.reply, 0.99), "", "%s/%s/%s" % [line, who, r.reply])


func test_crowd_cone() -> void:
	var eye := Vector3(0, 1.5, 0)
	assert_true(HoldupLines.in_cone(eye, Vector3.FORWARD, Vector3(0, 1, -5)))
	assert_true(HoldupLines.in_cone(eye, Vector3.FORWARD, Vector3(4, 1, -5)), "39° off: in")
	assert_false(HoldupLines.in_cone(eye, Vector3.FORWARD, Vector3(6, 1, -2)), "72° off: out")
	assert_false(HoldupLines.in_cone(eye, Vector3.FORWARD, Vector3(0, 1, 5)), "behind")
	assert_false(HoldupLines.in_cone(eye, Vector3.FORWARD, Vector3(0, 1, -12)), "too far")


# --- Host: validation ---------------------------------------------------------------

func test_refused_without_a_pistol() -> void:
	assert_false(_say("hands_up", "civ:" + civ.name))
	_hold("taser")
	assert_false(_say("hands_up", "civ:" + civ.name), "the taser has no lines")
	assert_false(civ.surrendered)


func test_hands_up_a_calm_civilian_with_an_answer() -> void:
	_hold("pistol")
	assert_true(_say("hands_up", "civ:" + civ.name))
	assert_true(civ.surrendered)
	assert_almost_eq(civ.down_left, 20.0, 0.01)
	assert_not_null(civ.get_node_or_null("SpeechBubble"), "they answer")


func test_bold_surrenders_for_less() -> void:
	civ.temperament = "bold"
	_hold("pistol")
	assert_true(_say("hands_up", "civ:" + civ.name))
	assert_almost_eq(civ.down_left, 10.0, 0.01)


func test_refused_out_of_range_unlisted_or_too_soon() -> void:
	_hold("pistol")
	civ.global_position = Vector3(-10, 0, -3)  # 12 m off
	assert_false(_say("hands_up", "civ:" + civ.name), "out of range")
	civ.global_position = Vector3(-3, 0, -3)
	me.aiming = false
	assert_false(_say("hands_up", "civ:" + civ.name), "not aiming down sights")
	me.aiming = true
	me.rotation.y = 0.0  # looking away (-Z): the civ is 90° off
	assert_false(_say("hands_up", "civ:" + civ.name), "not where you aim")
	me.rotation.y = PI / 2.0
	assert_false(_say("walk", "civ:" + civ.name), "walk isn't listed for a free civilian")
	assert_false(_say("nonsense", "civ:" + civ.name))
	assert_true(_say("hands_up", "civ:" + civ.name))
	assert_false(_say("count", "civ:" + civ.name), "cooldown")
	hl.host_step(HoldupLines.LINE_COOLDOWN + 0.05)
	assert_true(_say("count", "civ:" + civ.name))


func test_aiming_adds_reach() -> void:
	var w: Weapons = heist.get_weapons()
	_hold("pistol")
	me.aiming = false
	assert_eq(w.reach_for(_id(), "pistol"), Weapons.PISTOL_RANGE)
	me.aiming = true
	assert_eq(w.reach_for(_id(), "pistol"), Weapons.PISTOL_RANGE + Weapons.ADS_REACH)
	me.global_position = Vector3(3, 0, -3)
	civ.global_position = Vector3(-6.3, 0, -3)  # 9.3 m: only while aiming
	assert_true(_say("hands_up", "civ:" + civ.name))


func test_phone_line_frisks_and_surrenders() -> void:
	civ.give_phone()
	civ.global_position = Vector3(-1, 0, -3)  # 3 m: arm's length
	_hold("pistol")
	watch_signals(heist)
	assert_true(_say("phone", "civ:" + civ.name))
	assert_true(civ.frisked and civ.phone_taken)
	assert_almost_eq(civ.down_left, HoldupLines.PHONE_SURRENDER, 0.01)
	assert_signal_emitted(heist, "heist_event")


func test_count_once_then_not_offered() -> void:
	_hold("pistol")
	assert_true(_say("hands_up", "civ:" + civ.name))
	_cool()
	assert_true(_say("count", "civ:" + civ.name))
	assert_almost_eq(civ.down_left, 45.0, 0.01)
	_cool()
	assert_false(_say("count", "civ:" + civ.name), "once per person")


func test_walk_follows_and_ends_without_the_pistol() -> void:
	var pistol := _hold("pistol")
	assert_true(_say("hands_up", "civ:" + civ.name))
	_cool()
	assert_true(_say("walk", "civ:" + civ.name))
	assert_eq(hl.walkers.get(_id(), ""), str(civ.name))
	var left := civ.down_left
	for i in 10:
		hl.host_step(0.1)
	assert_lt(civ.global_position.distance_to(me.global_position), 4.0, "they follow")
	assert_almost_eq(civ.down_left, left, 0.01, "the surrender timer waits")
	_cool()
	assert_true(_say("stay", "civ:" + civ.name))
	assert_false(hl.walkers.has(_id()))
	assert_almost_eq(civ.down_left, left, 0.01, "stay resumes the timer, no top-up")
	_cool()
	assert_true(_say("walk", "civ:" + civ.name))
	pistol.carried_by = 0
	hl.host_step(0.1)
	assert_false(hl.walkers.has(_id()), "no pistol, no walk")


func test_crowd_floor_by_temperament_then_after_a_shot() -> void:
	var civs: Array = heist.get_civilians().filter(func(x: Civilian) -> bool: return not x.staff)
	assert_gte(civs.size(), 3)
	var a: Civilian = civs[0]
	var b: Civilian = civs[1]
	var c: Civilian = civs[2]
	a.temperament = "calm"
	b.temperament = "nervous"
	c.temperament = "bold"
	a.global_position = Vector3(-3, 0, -3)
	b.global_position = Vector3(-3.5, 0, -4.5)
	c.global_position = Vector3(-3.5, 0, -1.5)
	_hold("pistol")
	assert_true(_say("crowd_floor"))
	assert_true(a.surrendered and a.floored, "calm: on the floor")
	assert_true(b.surrendered and b.floored, "nervous: on the floor")
	assert_false(c.surrendered, "bold: runs")
	assert_eq(c.cstate, Civilian.CState.RUN)
	hl.host_step(HoldupLines.CROWD_COOLDOWN + 0.1)
	c.cstate = Civilian.CState.IDLE
	heist.heist_event.emit("warning_shot", {"by": _id()})
	assert_true(_say("crowd_floor"))
	assert_true(c.surrendered and c.floored, "after a shot the bold one complies")
	assert_almost_eq(a.down_left, 25.0, 0.01, "already down: not topped up again")
	assert_almost_eq(c.down_left, 15.0, 0.01)


func test_crowd_freeze_is_short_and_quiet() -> void:
	civ.temperament = "bold"
	_hold("pistol")
	assert_true(_say("crowd_freeze"))
	assert_true(civ.surrendered and not civ.floored)
	assert_almost_eq(civ.down_left, HoldupLines.FREEZE_TIME, 0.01)
	assert_false(_say("crowd_freeze"), "crowd cooldown")


func test_hip_fire_hold_up_answers_in_character() -> void:
	civ.temperament = "bold"
	_hold("pistol")
	var w: Weapons = heist.get_weapons()
	w.request_action_start("civ:" + civ.name)
	for i in 10:
		w._host_step(0.1)
	assert_true(civ.surrendered)
	assert_almost_eq(civ.down_left, 10.0, 0.01, "bold: 10 s, as with the line")


func test_keyholder_comes_along_at_gunpoint() -> void:
	var teller: Node3D = heist.get_teller()
	if teller == null:
		pass_test("no keyholder on this level")
		return
	teller.process_mode = Node.PROCESS_MODE_DISABLED
	var w: Weapons = heist.get_weapons()
	var chest: Vector3 = teller.global_position + Vector3(0, 1.0, 0)
	for off: Vector3 in [Vector3(0, 0, 3), Vector3(0, 0, -3), Vector3(3, 0, 0), Vector3(-3, 0, 0), Vector3(0, 0, 5), Vector3(0, 0, -5)]:
		me.global_position = teller.global_position + off
		if w._clear(me.global_position + Vector3(0, 1.5, 0), chest):
			break
	var pistol := _hold("pistol")
	var target: String = teller.interact_id
	assert_true("open_vault" in hl.available(_id(), target, me.global_position + Vector3(0, 1.5, 0),
		(teller.global_position - me.global_position).normalized()))
	assert_true(_say("open_vault", target))
	assert_eq(teller.escorted_by, _id())
	assert_true(heist.is_alarm(), "her panic button still goes off")
	pistol.carried_by = 0
	teller._host_step(0.1)
	assert_eq(teller.escorted_by, 0, "no pistol: she stops")


# --- Aim maths -----------------------------------------------------------------------

func test_aim_reaches_the_sights_in_time_and_back() -> void:
	var a := 0.0
	var t := 0.0
	while a < 1.0 and t < 1.0:
		a = HeldView.aim_step(a, true, 1.0 / 60.0)
		t += 1.0 / 60.0
	assert_lte(t, 0.15, "on the sights within 0.15 s")
	assert_eq(HeldView.weapon_position(HeldView.WEAPON_OFFSET, 1.0, Vector2.ZERO, Vector2.ZERO, 0.0), HeldView.AIM_OFFSET)
	assert_lt(HeldView.AIM_OFFSET.length(), 0.4, "inside the capsule")
	a = HeldView.aim_step(1.0, false, HeldView.AIM_TIME)
	assert_eq(a, 0.0)


func test_sway_is_capped_and_settles() -> void:
	var s := HeldView.sway_step(Vector2.ZERO, Vector2(2.0, 0.0), 0.0, 1.0)
	assert_almost_eq(s.length(), HeldView.SWAY_MAX, 0.0001)
	assert_lt(s.x, 0.0, "lags against the turn")
	for i in 30:
		s = HeldView.sway_step(s, Vector2.ZERO, 1.0 / 60.0, 1.0)
	assert_lt(s.length(), 0.001)
	assert_eq(HeldView.sway_step(Vector2.ZERO, Vector2(2.0, 0.0), 0.0, 0.0), Vector2.ZERO, "camera motion off: no sway")


func test_kick_recovers_within_a_third_of_a_second() -> void:
	var k := 1.0
	for i in 18:
		k = HeldView.kick_step(k, 1.0 / 60.0)
	assert_lt(k, 0.05)


func test_zoom_and_look() -> void:
	assert_almost_eq(CameraFeel.fov_with_aim(90.0, 0.0, 1.0), 63.0, 0.001)
	assert_eq(CameraFeel.fov_with_aim(90.0, 6.0, 0.0), 96.0)
	assert_almost_eq(PlayerScript.look_scale(1.0), 0.7, 0.001)
	assert_eq(PlayerScript.look_scale(0.0), 1.0)


func test_picking_lines() -> void:
	var old: Array[String] = ["hands_up", "phone", "crowd_floor", "shot"]
	var now: Array[String] = ["phone", "crowd_floor", "shot"]
	assert_eq(PlayerScript.keep_pick(old, 2, now, 0), 1, "stays on crowd_floor")
	assert_eq(PlayerScript.keep_pick(old, 0, now, 0), 0, "hands_up gone: the first")
	assert_eq(PlayerScript.keep_pick(now, 2, now, 1), 0, "wraps")
	assert_eq(PlayerScript.keep_pick(now, 0, now, -1), 2)
	assert_eq(PlayerScript.keep_pick(now, 0, [] as Array[String], 1), 0)
	assert_eq(PlayerScript.line_key_index(KEY_1), 0)
	assert_eq(PlayerScript.line_key_index(KEY_6), 5)
	assert_eq(PlayerScript.line_key_index(KEY_0), -1)


func test_hud_list_text() -> void:
	var lines: Array[String] = ["hands_up", "crowd_floor", "shot"]
	var text := Hud.lines_text(lines, 1, "how")
	var rows := text.split("\n")
	assert_eq(rows.size(), 4)
	assert_eq(rows[0], "how")
	assert_true(rows[1].begins_with("   1  Hands up!"))
	assert_true(rows[2].begins_with("▶ 2  Everybody on the floor!"))
	assert_true(rows[3].ends_with("*Warning shot*"))


func test_third_person_hold_raises_the_gun_when_aiming() -> void:
	var body := Transform3D(Basis.IDENTITY, Vector3(0, 0, 0))
	var head := Transform3D(Basis(Vector3.RIGHT, deg_to_rad(20.0)), Vector3(0, 1.6, 0))
	var hip: Transform3D = ToolItemScript.hand_transform(body, head, false)
	var aimed: Transform3D = ToolItemScript.hand_transform(body, head, true)
	assert_gt(aimed.origin.y, hip.origin.y, "raised")
	assert_almost_eq((-aimed.basis.z).y, sin(deg_to_rad(20.0)), 0.001, "along the view pitch")
	assert_lt(hip.origin.z, 0.0, "in front of the body")


func test_weapon_models_exist_and_fit_the_budget() -> void:
	for id in ["pistol", "taser"]:
		assert_true(ItemModels.has_model(id), id)
		var m := ItemModels.make(id)
		assert_not_null(m)
		var box := ItemModels.bounds(m)
		var longest := maxf(box.size.x, maxf(box.size.y, box.size.z))
		assert_between(longest, 0.15, 0.35, "%s is hand-sized (%.2f m)" % [id, longest])
		assert_gt(box.size.z, box.size.x, "%s points along Z" % id)
		m.free()


func test_a_crowd_counts_as_one_hold_up() -> void:
	var civs: Array = heist.get_civilians().filter(func(x: Civilian) -> bool: return not x.staff)
	civs[0].global_position = Vector3(-3, 0, -3)
	civs[1].global_position = Vector3(-3.5, 0, -4.5)
	_hold("pistol")
	var seen := []
	heist.heist_event.connect(func(kind: String, data: Dictionary) -> void:
		if kind == "held_up":
			seen.append(data))
	assert_true(_say("crowd_freeze"))
	assert_eq(seen.size(), 1, "one held_up event for the whole crowd")
	assert_eq(seen[0].get("count", 0), 2)


func test_keyholder_too_far_to_come_along_is_not_offered() -> void:
	var teller: Node3D = heist.get_teller()
	if teller == null:
		pass_test("no keyholder on this level")
		return
	teller.process_mode = Node.PROCESS_MODE_DISABLED
	me.global_position = teller.global_position + Vector3(0, 0, 6)
	_hold("pistol")
	var st := hl.state_of(teller, _id())
	assert_false(st.keyholder_free, "6 m: she'd be let go at once")
	teller.escort_at_gunpoint(_id())
	assert_eq(teller.escorted_by, 0)
	assert_false(heist.is_alarm(), "no panic button for nothing")
