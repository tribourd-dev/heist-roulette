class_name DevTutorialRun
extends Node
## --dev-tutorial-run (#152): plays the human's side of both tutorial parts,
## headless, by teleporting the host's player and calling the same host requests
## as player.gd. The Tutorial prints each step as it completes; this prints what
## it does. Coordinates assume the practice warehouse as drawn (seed 0).
## With a window it also saves a screenshot of each new part 1 lesson to
## .smoke/tutorial/ (the prompt and the HUD's warnings).

## Outside, west of the roller door: the wall hides you (and a dragged body)
## from the training guard wherever he is on his rail.
const HIDE := Vector3(-9, 0.1, 2.0)

var _tut: Tutorial
var _heist: Node
var _me: Node3D


static func start(parent: Node, tut: Tutorial, me: Node3D) -> void:
	var run := DevTutorialRun.new()
	run.name = "DevTutorialRun"
	run._tut = tut
	run._heist = tut.heist
	run._me = me
	parent.add_child(run)
	run._run()


func _run() -> void:
	await _wait(1.0)
	if _tut.part == 3:
		await _run_advanced()
		return
	if _tut.part == 4:
		await _run_field()
		return
	# Part 1 -----------------------------------------------------------------------
	await _go(Vector3(0, 0.1, 5.4))
	await _until("start")
	_heist.request_interact("van")
	await _until("case")
	print("[dev-tutorial] casing: unmasked=%s score_line=%d" % [_heist.is_unmasked(_id()), _heist.score_line()])
	await _go(Vector3(1.5, 0.1, -1.5))  # walked in: the public floor
	_face(Vector3(7, 0, -5))
	await _photo("1_case")
	await _go(Vector3(6, 0.1, -3.0))  # into the STAFF ONLY bay, in the pole camera's view
	_face(Vector3(10, 0, -5.5))
	await _until("mask", 12.0)
	print("[dev-tutorial] noticed while trespassing: trespassing=%s" % _heist.trespassing(_id()))
	await _photo("2_trespass")
	await _go(HIDE)  # back outside, round the corner
	_heist.request_mask_up()
	await _until("lockpicks")
	await _use("lockpicks", "office_door", Vector3(-8, 0.1, -8.8))
	await _until("camera")
	await _use("laptop", "panel", Vector3(-8, 0.1, -18.5))
	await _until("sightline")
	_heist.request_drop()
	var guard: Node3D = _heist.get_guards()[0]
	await _go(_in_front_of(guard, 4.0))
	_face(guard.global_position)
	var warned := await _wait_for(func() -> bool: return guard.warning > 0.0, 10.0)
	print("[dev-tutorial] the guard warned=%s (suspicion %.2f)" % [warned, guard.suspicion])
	await _photo("3_sightline_warning")
	await _go(HIDE)  # out the roller door and round the corner
	await _until("vault", 15.0)
	await _use("drill", "vault", Vector3(2, 0.1, -13.6))
	await _until("bag")
	await _photo("4_score_line")
	_heist.request_drop()
	await _go(Vector3(1, 0.1, -17.8))
	_heist.request_interact("item:Vault0")
	await _go(Vector3(0, 0.1, 5.4))
	await _until("take")
	await _wait(0.5)
	var ace: Node3D = _heist.get_player(Tutorial.ACE)
	await _go(ace.global_position + Vector3(-1.0, 0, 0))
	_heist.request_take_target("player:%d" % Tutorial.ACE)
	await _go(Vector3(0, 0.1, 5.4))
	await _until("tie")
	var dummy: Civilian = _heist.get_civilians()[0]
	await _go(dummy.global_position + Vector3(1.0, 0.1, 0))
	_heist.get_hostages().request_action_start("grab_civ:" + dummy.name, 0)
	await _until("body", 12.0)
	_heist.get_hostages().request_action_end()
	# Mouse propped the tied mannequin up in front of the guard: wait for his
	# warning, then drag it out of his sight.
	var found := await _wait_for(func() -> bool: return guard.warning > 0.0, 12.0)
	print("[dev-tutorial] the guard found the body: warned=%s" % found)
	await _go(dummy.global_position + Vector3(-3.0, 0.1, 2.5))
	_face(dummy.global_position)
	await _photo("5_body")
	await _go(dummy.global_position + Vector3(0.8, 0.1, 0))
	_heist.request_take_target("civ:" + dummy.name)
	print("[dev-tutorial] dragging=%s" % _heist.get_hostages().dragging(_id()))
	await _drag_to(Vector3(-11, 0.1, -2.0), dummy)  # back to its corner, out of his range
	await _until("untie", 12.0)
	print("[dev-tutorial] body hidden at (%.1f, %.1f)" % [dummy.global_position.x, dummy.global_position.z])
	var r := get_tree().get_first_node_in_group("restraints")
	await _go(_heist.get_player(Tutorial.ACE).global_position + Vector3(1.0, 0, 0))
	r.request_action_start("untie", Tutorial.ACE)
	await _until("alarm", 8.0)
	r.request_action_end()
	await _go(Vector3(0, 0.1, 5.4))
	_heist.request_interact("van")
	await _until("reveal_1")
	# Part 2 (#518): the informant ---------------------------------------------------------
	var winner := ["?"]
	_heist.heist_ended.connect(func(o: Dictionary) -> void: winner[0] = o.get("winner", "?"))
	await _until("sab_start", 15.0)
	await _wait(1.0)
	await _go(Vector3(0, 0.1, 5.4))
	_heist.request_interact("van")
	await _until("sab_mission")
	await _wait(0.5)
	print("[dev-tutorial] informant missions=%s" % [_heist.get_informant().missions()])
	await _go(Tutorial.PARK + Vector3(-1.5, 0, 0.8))  # among the crew on the street: face time
	await _until("sab_phone", 8.0)
	var phone = _heist.get_pay_phone()
	print("[dev-tutorial] the phone: works=%s" % phone.works())
	for side: Vector3 in [Vector3(1.0, 0, 0), Vector3(-1.0, 0, 0), Vector3(0, 0, 1.0), Vector3(0, 0, -1.0)]:
		if phone.works():
			break
		await _go(Vector3(phone.global_position.x, 0.1, phone.global_position.z) + side)
		phone.request_interact(phone.interact_id)
	await _until("sab_call")
	phone.request_interact(phone.interact_id)
	await _until("sab_van")
	print("[dev-tutorial] called=%s" % _heist.get_sting().called())
	await _until("sab_ride", 8.0)
	print("[dev-tutorial] florist van parked=%s" % _heist.get_sting().shown)
	await _wait(0.5)
	await _go(Vector3(0, 0.1, 5.4))
	_heist.request_interact("van")
	await _until("reveal_2", 8.0)
	print("[dev-tutorial] part 2 ended: winner=%s" % winner[0])
	await _until("reveal_jobs", 14.0)
	await _wait_for(func() -> bool: return _tut.finished, 16.0)
	print("[dev-tutorial] done: finished=%s" % _tut.finished)
	# Straight on to Advanced training, as the end of the tutorial offers.
	print("[dev-tutorial] advanced training offered=%s" % _tut.offer_advanced)
	await _photo("6_advanced_offer")
	_tut.request_skip()
	await _run_advanced("advanced done")


## Advanced training (#232): start unmasked, mask up, take the tapes, a takedown.
func _run_advanced(label := "done") -> void:
	await _go(Vector3(0, 0.1, 5.4))
	await _until("adv_start")
	_heist.request_interact("van")
	await _until("adv_tapes")
	print("[dev-tutorial] unmasked=%s taped=%s" % [_heist.is_unmasked(1), _heist.is_taped(1)])
	_heist.request_mask_up()
	var rec: Node3D = _heist.level.obstacles.tapes
	await _go(Vector3(rec.global_position.x, 0.1, rec.global_position.z + 1.2))
	rec.request_interact("tapes")
	await _until("adv_takedown")
	var guard: Node3D = _heist.get_guards()[0]
	await _go(guard.global_position - guard.global_basis.z * -1.0 + Vector3(0, 0.1, 0))
	_heist.get_takedowns().take_down(1, "guard:" + guard.name, true)
	await _until("adv_done")
	await _wait_for(func() -> bool: return _tut.finished, 15.0)
	print("[dev-tutorial] %s: finished=%s" % [label, _tut.finished])


## Field training (#280): punch, frisk, tie, hold up (said out loud, #831),
## release a hostage, then the assault and the van. A step that doesn't come
## prints STUCK and the run ends "finished=false".
func _run_field() -> void:
	await _until("f4_start")
	await _go(Vector3(0, 0.1, 5.4))
	_heist.request_interact("van")
	await _until("f4_punch")
	var m: Civilian = _tut._mannequin()
	await _go(m.global_position + Vector3(0, 0.1, 1.1))
	_face(m.global_position)
	_heist.get_punches().punch(_id(), m.global_position - _me.global_position)
	await _until("f4_frisk")
	print("[dev-tutorial] mannequin out=%s phone=%s" % [m.is_out(), m.has_phone])
	await _wait(1.0)  # the punch knocks it limp (#409): let it land, then step up to it
	await _go(m.global_position + Vector3(0, 0.1, 0.9))
	_face(m.global_position)
	var tds: Takedowns = _heist.get_takedowns()
	tds.request_action_start("civ:" + m.name)
	await _until("f4_tie", 4.0)
	tds.request_action_end()
	_heist.get_hostages()._start(_id(), "tie_civ:" + m.name, true)  # no screen to press the knot on
	await _until("f4_weapons", 6.0)
	var pistol: Node3D = null
	for t in _heist.get_tools():
		if t.tool_id == "pistol":
			pistol = t
	await _go(_beside(pistol))
	_heist.request_interact("item:" + pistol.name)
	var guard: Node3D = _heist.get_guards()[0]
	await _go(_in_front_of(guard, 4.0))
	_face(guard.global_position)
	# The hold-up said out loud (#383, #831): aiming down the sights, typed, as TalkInput sends it.
	_me.set("aiming", true)
	var talk: TalkNet = _heist.get_node("TalkNet")
	talk.say("hands up!", guard.get_path(), TalkNet.MODE_DIRECT)
	await _until("f4_hostage", 4.0)
	_me.set("aiming", false)
	_heist.request_drop()  # the pistol: one free hand for the drag
	await _go(m.global_position + Vector3(0.8, 0.1, 0))
	_heist.request_take_target("civ:" + m.name)
	print("[dev-tutorial] dragging=%s" % _heist.get_hostages().dragging(_id()))
	for p in [Vector3(-4, 0.1, -2.0), Vector3(0, 0.1, -1.0), Vector3(0, 0.1, 3.0)]:
		await _drag_to(p, m)
	_heist.request_drop()  # let go out on the street
	await _until("f4_assault", 6.0)
	await _wait_for(func() -> bool: return _heist.is_assault(), 8.0)
	print("[dev-tutorial] assault=%s officers=%d" % [_heist.is_assault(), _heist.get_guards().size() - 1])
	await _go(Vector3(0, 0.1, 5.4))
	_heist.request_interact("van")
	await _until("f4_done", 6.0)
	await _wait_for(func() -> bool: return _tut.finished, 15.0)
	print("[dev-tutorial] field training done: finished=%s" % _tut.finished)


func _id() -> int:
	return _me.name.to_int()


## A spot `dist` m in front of guard `g` (in his view), on the floor.
func _in_front_of(g: Node3D, dist: float) -> Vector3:
	var f := -g.global_basis.z
	f.y = 0.0
	var p := g.global_position + f.normalized() * dist
	return Vector3(p.x, 0.1, p.z)


## Drag `body` to `to` in short steps, letting it catch up (the drag breaks if
## you get more than a few metres ahead).
func _drag_to(to: Vector3, body: Node3D) -> void:
	while _me.global_position.distance_to(to) > 0.3:
		var step := (to - _me.global_position).limit_length(0.6)
		await _go(_me.global_position + step)
		await _wait_for(func() -> bool: return Vector2(body.global_position.x - _me.global_position.x,
			body.global_position.z - _me.global_position.z).length() < 1.6, 1.0)


## Turn the player to look at `point`.
func _face(point: Vector3) -> void:
	var to := point - _me.global_position
	_me.rotation.y = atan2(-to.x, -to.z)


## With a window: save what's on screen to .smoke/tutorial/LABEL.png. Headless: nothing.
func _photo(label: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	await _wait(1.2)  # let the HUD catch up (arcs gather at 10 Hz) and the body settle
	await RenderingServer.frame_post_draw
	var dir := ProjectSettings.globalize_path("res://.smoke/tutorial")
	DirAccess.make_dir_recursive_absolute(dir)
	var path := "%s/%s.png" % [dir, label]
	get_viewport().get_texture().get_image().save_png(path)
	print("[dev-tutorial] screenshot %s" % path)


func _use(tool_id: String, target: String, stand: Vector3) -> void:
	if _heist.carried_item(_me.name.to_int()) != null:
		_heist.request_drop()
	for t in _heist.get_tools():
		if t.tool_id == tool_id:
			await _go(_beside(t))
			_heist.request_interact("item:" + t.name)
	await _go(stand)
	_heist.request_interact(target)


## Wait until the tutorial is on step `id` (or give up after `limit` s, saying so).
func _until(id: String, limit := 6.0) -> void:
	var ok := await _wait_for(func() -> bool: return _tut.current().get("id", "") == id, limit)
	if not ok:
		print("[dev-tutorial] STUCK waiting for %s (on %s)" % [id, _tut.current().get("id", "?")])


func _wait_for(cond: Callable, limit: float) -> bool:
	var t := 0.0
	while not cond.call():
		if t >= limit:
			return false
		await get_tree().create_timer(0.1).timeout
		t += 0.1
	return true


func _go(pos: Vector3) -> void:
	_me.global_position = pos
	await get_tree().physics_frame
	await get_tree().physics_frame


func _wait(s: float) -> void:
	await get_tree().create_timer(s).timeout


## Where to stand to take tool `t`: the aisle in the dispatch van (#395) while
## it's on the rack, else 1 m west of it.
func _beside(t: Node3D) -> Vector3:
	var p := t.global_position
	if _heist.in_van_zone(Vector3(p.x, 0.1, p.z)):
		return Vector3(_heist.rack_aisle_x(), 0.1, p.z)
	return Vector3(p.x - 1.0, 0.1, p.z)
