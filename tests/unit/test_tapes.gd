extends GutTest
## Security tapes (#203): cameras record unmasked faces; taking the tapes
## clears them; a taped face loses half their cut.

const HeistScript := preload("res://scripts/gameplay/heist.gd")
const T := preload("res://scripts/gameplay/objective_tracker.gd")


class FakePlayer extends Node3D:
	func respawn(pos: Vector3, _yaw := 0.0) -> void:
		global_position = pos


var heist
var me: Node3D
var cam: Node3D


func before_each() -> void:
	heist = HeistScript.new()
	add_child_autofree(heist)
	heist.players_root = Node3D.new()
	add_child_autofree(heist.players_root)
	me = FakePlayer.new()
	me.name = str(multiplayer.get_unique_id())
	heist.players_root.add_child(me)
	heist.reset_state()
	heist.casing_enabled = true
	heist.start_heist()
	for g in heist._guards:
		g.process_mode = Node.PROCESS_MODE_DISABLED
		g.global_position = Vector3(14, 0, -20)
		g.waypoints.clear()
	for c in heist._cameras:
		c.process_mode = Node.PROCESS_MODE_DISABLED
	cam = heist._cameras[0]  # CamHall, (14.4, 3, -9.4), looking into the hall
	cam.rotation.y = cam.base_yaw
	await wait_physics_frames(2)


func _id() -> int:
	return me.name.to_int()


## Stand `me` straight down the camera's view, `dist` metres out.
func _in_front(dist: float) -> void:
	var head: Node3D = cam.get_node("Head")
	var fwd: Vector3 = -head.global_basis.z
	var flat := Vector3(fwd.x, 0, fwd.z).normalized()
	me.global_position = Vector3(cam.global_position.x, 0, cam.global_position.z) + flat * dist


func test_every_target_has_a_recorder() -> void:
	assert_not_null(heist.get_tape_recorder(), "bank")
	for id in ["jewelry", "casino", "depot", "chemical", "museum", "mansion", "marina"]:
		heist._swap_level(id)
		assert_not_null(heist.get_tape_recorder(), id)
		assert_true(heist.level.is_restricted(heist.get_tape_recorder().global_position), id + ": staff only")


func test_a_camera_records_an_unmasked_face() -> void:
	_in_front(6.0)
	assert_true(cam.in_view(me))
	cam._record_faces()
	assert_true(heist.is_taped(_id()))


func test_masks_hide_faces() -> void:
	heist.request_mask_up()
	_in_front(6.0)
	cam._record_faces()
	assert_false(heist.is_taped(_id()))


func test_taking_the_tapes_clears_them_and_stops_recording() -> void:
	_in_front(6.0)
	cam._record_faces()
	watch_signals(heist)
	heist.request_mask_up()  # can_act needs a mask
	var rec = heist.get_tape_recorder()
	me.global_position = rec.global_position + Vector3(0, 0, 1.2)
	assert_eq(rec.get_interaction("tapes", _id()).get("prompt", ""), "Take the security tapes")
	rec.request_interact("tapes")
	assert_false(heist.is_taped(_id()))
	assert_true(rec.open)
	assert_signal_emitted_with_parameters(heist, "heist_event", ["tapes_taken", {"by": _id()}])
	heist.unmasked_ids.append(_id())  # even unmasked again, nothing is recorded now
	_in_front(6.0)
	cam._record_faces()
	assert_false(heist.is_taped(_id()))


func test_unmasked_cant_take_the_tapes() -> void:
	var rec = heist.get_tape_recorder()
	me.global_position = rec.global_position + Vector3(0, 0, 1.2)
	assert_eq(rec.get_interaction("tapes", _id()), {})


func test_play_again_puts_new_tapes_in() -> void:
	_in_front(6.0)
	cam._record_faces()
	heist.get_tape_recorder().take_quietly()
	heist.restart_heist()
	assert_false(heist.is_taped(_id()))
	assert_true(heist.get_tape_recorder().recording())


func test_a_taped_face_loses_half_the_cut() -> void:
	var ctx := {"state": 3, "cash": 10000, "saboteur": -1, "escaped_ids": [2], "crew_ids": [2]}
	var clean := Progression.payout(2, ctx)
	ctx["taped"] = true
	var taped := Progression.payout(2, ctx)
	assert_eq(clean.total - taped.total, 5000)
	ctx["state"] = 4  # failed: nothing to lose
	ctx.erase("taped")
	var failed := Progression.payout(2, ctx)
	ctx["taped"] = true
	assert_eq(Progression.payout(2, ctx).total, failed.total)


func test_payout_context_reads_the_tapes() -> void:
	heist.taped_ids.append(_id())
	var ctx: Dictionary = Roles.payout_context(_id(), {"state": 3}, {}, heist)
	assert_true(ctx.taped)


func _ok(id: String, peer: int, events: Array) -> bool:
	var f := T.new_facts()
	for e in events:
		T.record(f, e[0], e[1])
	return T.evaluate(id, peer, f, {"state": T.STATE_ESCAPED, "escaped_ids": [peer]}, [peer])


func test_objectives() -> void:
	assert_true(_ok("tape_thief", 2, [["tapes_taken", {"by": 2}]]))
	assert_false(_ok("tape_thief", 2, [["tapes_taken", {"by": 3}]]))
	assert_true(_ok("movie_star", 2, [["face_taped", {"id": 2}]]))
	assert_false(_ok("movie_star", 2, [["face_taped", {"id": 2}], ["tapes_taken", {"by": 3}]]), "the tapes left with the crew")
	assert_eq(Objectives.get_def("movie_star").type, Objectives.Type.CHAOS)
