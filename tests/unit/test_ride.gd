extends GutTest
## The ride (#400): STAGING happens in the moving van's cargo. Joiners spawn in
## it, nobody can walk off, the host's pick updates the synced level and brief
## with nobody moved, the radio brakes the van and the heist starts in CASING
## with the crew in the van at the target, Play again rides again, a mid-heist
## joiner still spectates, and the sway never moves a body.

const HeistScript := preload("res://scripts/gameplay/heist.gd")
const SessionScript := preload("res://scripts/gameplay/session.gd")

## A player stand-in: heist.gd and Ride only need a body and respawn().
class FakePlayer:
	extends CharacterBody3D
	var respawns := 0

	func respawn(pos: Vector3, yaw := 0.0) -> void:
		global_position = pos
		rotation = Vector3(0, yaw, 0)
		respawns += 1


var _saved_motion
var _saved_all := false


func before_each() -> void:
	_saved_motion = Settings.get_value("camera_motion")
	_saved_all = Levels.all_levels


func after_each() -> void:
	Settings.set_value("camera_motion", _saved_motion)
	Levels.all_levels = _saved_all


func _build(id := "bank") -> Node:
	var h: Node = HeistScript.new()
	add_child_autofree(h)
	h.players_root = Node3D.new()
	add_child_autofree(h.players_root)
	if id != h.level_id:
		h._swap_level(id)
	for g in h.get_guards():
		g.process_mode = Node.PROCESS_MODE_DISABLED
	for c in h.get_civilians():
		c.process_mode = Node.PROCESS_MODE_DISABLED
	# Physics only: no navmesh edge-merge chatter (CI's Linux warned on it, #398).
	for nav: NavigationRegion3D in h.level.find_children("*", "NavigationRegion3D", true, false):
		nav.enabled = false
	return h


func _player(h: Node, id: int, at: Vector3) -> FakePlayer:
	var p := FakePlayer.new()
	p.name = str(id)
	var col := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.4
	cap.height = 1.8
	col.shape = cap
	col.position.y = 0.9
	p.add_child(col)
	h.players_root.add_child(p)
	p.global_position = at
	return p


## Runs the ride by hand (its own _process paused) for `seconds`.
func _ride_for(ride: Ride, seconds: float, step := 1.0 / 60.0) -> void:
	var t := 0.0
	while t < seconds:
		ride.tick(step)
		t += step


func test_who_rides() -> void:
	assert_true(Ride.enabled_for("bank", false))
	assert_true(Ride.enabled_for("grand_bank", false))
	assert_false(Ride.enabled_for("training", false), "the tutorial keeps its own flow")
	assert_false(Ride.enabled_for("bank", true), "--one-more-thing starts in the hall")


func test_joiners_in_staging_spawn_in_the_cargo_facing_out() -> void:
	var h := _build()
	await wait_physics_frames(2)
	assert_true(h.ride_enabled())
	for i in 6:
		var sp: Vector3 = h.spawn_point(i)
		assert_true(Ride.in_cargo(sp), "spawn %d %s is in the cargo" % [i, sp])
		assert_true(HeistScript.VAN_CARGO.has_point(sp + Vector3(0, 0.5, 0)), "and counts as in the van")
		var yaw: float = h.spawn_facing(i)
		var fwd := Vector2(-sin(yaw), -cos(yaw))
		assert_lt(rad_to_deg(absf(fwd.angle_to(Vector2(0, -1)))), 10.0, "spawn %d looks out of the open back" % i)
	# Clear of every solid by a capsule and a hand: the rack, the radio, the walls.
	var shape := CapsuleShape3D.new()
	shape.radius = 0.5
	shape.height = 2.0
	var space: PhysicsDirectSpaceState3D = h.get_world_3d().direct_space_state
	for sp in Ride.SPAWNS:
		var q := PhysicsShapeQueryParameters3D.new()
		q.shape = shape
		q.collision_mask = 1 | Prop.LAYER
		q.transform = Transform3D(Basis.IDENTITY, Vector3(sp.x, 0.15 + 1.0, sp.z))
		assert_eq(space.intersect_shape(q, 4).size(), 0, "spawn %s is clear" % sp)


func test_the_tutorial_still_spawns_on_the_pavement() -> void:
	var h := _build("training")
	assert_false(h.ride_enabled())
	assert_eq(h.spawn_point(0), HeistScript.SPAWN_POINTS[0])
	assert_eq(h.spawn_facing(0), HeistScript.spawn_yaw(0))


func test_riding_hides_the_target_and_shows_the_street() -> void:
	var h := _build()
	var ride: Ride = h.get_ride()
	ride.set_process(false)
	_ride_for(ride, 0.5)
	assert_true(h.riding())
	assert_eq(h.ride_phase(), "riding")
	assert_false(h.level.visible, "the target is hidden while riding")
	assert_true(ride.get_node("RoadSet").visible)
	assert_gt(ride.speed(), 5.0, "the street slides by")
	var before := ride.slid()
	_ride_for(ride, 0.5)
	assert_ne(ride.slid(), before, "and keeps sliding")


func test_nobody_can_leave_the_van_during_the_ride() -> void:
	var h := _build()
	var ride: Ride = h.get_ride()
	ride.set_process(false)
	_ride_for(ride, 0.1)
	var p := _player(h, 1, Ride.spawn_point(0))
	await wait_physics_frames(2)
	# Sprint (and jump) at the open back for three seconds.
	for i in 180:
		p.velocity = Vector3(0, -9.8 if p.is_on_floor() else p.velocity.y - 9.8 / 60.0, -7.0)
		if p.is_on_floor() and i % 40 == 0:
			p.velocity.y = 6.0
		p.move_and_slide()
		await wait_physics_frames(1)
	assert_true(Ride.in_cargo(p.global_position), "still in the cargo at %s" % p.global_position)
	assert_gt(p.global_position.z, DispatchVan.REAR_Z, "behind the tailgate")
	# At the target the back is open again.
	h.start_heist()
	_ride_for(ride, 0.1)
	for i in 120:
		p.velocity = Vector3(0, -9.8, -7.0)
		p.move_and_slide()
		await wait_physics_frames(1)
	assert_lt(p.global_position.z, DispatchVan.REAR_Z - 1.0, "out of the back once the heist runs")


func test_the_hosts_pick_updates_the_level_and_the_brief_and_nobody_moves() -> void:
	Levels.all_levels = true
	var h := _build()
	var ride: Ride = h.get_ride()
	ride.set_process(false)
	var p := _player(h, 1, Ride.spawn_point(2) + Vector3(0.2, 0, -0.3))
	_ride_for(ride, 0.1)
	var at := p.global_position
	var brief_before: PackedStringArray = h.brief_panel_lines()
	h.request_job("jewelry")
	assert_eq(h.level_id, "jewelry", "the synced level_id changed")
	assert_ne(h.brief_panel_lines(), brief_before, "the brief changed")
	assert_string_contains(h.get_node("JobLabel").text, tr(h.level.display_name()), "the job board names it")
	assert_eq(p.respawns, 0, "the van drove on: nobody was moved")
	assert_eq(p.global_position, at)
	_ride_for(ride, 0.1)
	assert_false(h.level.visible, "the new target is hidden too")
	assert_true(h.riding())
	h.set_difficulty("hard")
	assert_string_contains(h.get_node("TierLabel").text, tr(Difficulty.get_tier("hard").name), "the tier sign updates")
	assert_eq(p.respawns, 0)


func test_the_radio_brakes_the_van_and_the_heist_starts_in_the_cargo_at_the_target() -> void:
	var h := _build()
	h.casing_enabled = true
	var ride: Ride = h.get_ride()
	ride.set_process(false)
	_ride_for(ride, 0.1)
	var host := _player(h, 1, Vector3(HeistScript.VAN_RADIO.x - 0.9, 0.1, HeistScript.VAN_RADIO.z))
	var outside := _player(h, 2, Vector3(6.0, 0.1, 3.0))  # (--start-at) off the van somehow
	assert_eq(h.get_interaction("van_radio", 1).get("prompt", ""), tr("Drive to the job"))
	assert_eq(h.get_interaction("van_radio", 2), {}, "only the host calls the driver")
	assert_eq(h.get_interaction("van", 1), {}, "the netted back starts nothing")
	watch_signals(h)
	h.request_interact("van_radio")
	assert_true(ride.braking(), "the van brakes")
	assert_eq(h.ride_phase(), "braking")
	assert_eq(h.state, HeistScript.State.STAGING, "still on the way")
	assert_eq(h.get_interaction("van_radio", 1), {}, "nothing more to press")
	Levels.all_levels = true
	h.request_job("jewelry")
	assert_eq(h.level_id, "bank", "no picking once braking")
	_ride_for(ride, Ride.BRAKE_TIME + Ride.FADE_OUT + 0.05)
	assert_eq(h.state, HeistScript.State.CASING, "arrived: casing")
	assert_signal_emit_count(h, "heist_started", 1, "roles and masks dealt as before")
	assert_true(h.is_unmasked(1), "casing: masks off")
	assert_true(Ride.in_cargo(host.global_position), "the host in the van")
	assert_almost_eq(host.rotation.y, Ride.yaw_from(host.global_position), 0.001, "facing out of the back")
	assert_eq(outside.respawns, 0, "a remote body is moved by its own peer, not the host")
	assert_true(h.level.visible, "the target shows")
	assert_false(h.riding())
	_ride_for(ride, Ride.FADE_IN + 0.1)
	assert_false(ride.braking(), "the fade is done")
	assert_eq((ride.get_node("Tailgate") as StaticBody3D).collision_layer, 0, "the back is open")


func test_arriving_puts_my_body_in_the_cargo_wherever_it_was() -> void:
	var h := _build()
	var ride: Ride = h.get_ride()
	ride.set_process(false)
	var me := _player(h, 1, Vector3(6.0, 0.1, 3.0))
	ride._arrive_crew()
	assert_true(Ride.in_cargo(me.global_position), "placed at a cargo spot")
	var aboard := Vector3(0.3, 0.1, 9.4)
	me.global_position = aboard
	ride._arrive_crew()
	assert_eq(me.global_position, aboard, "already aboard: kept")


func test_play_again_returns_everyone_to_the_ride() -> void:
	var h := _build()
	var ride: Ride = h.get_ride()
	ride.set_process(false)
	var p := _player(h, 1, Ride.spawn_point(0))
	_ride_for(ride, 0.1)
	h.start_heist()
	_ride_for(ride, 0.1)
	p.global_position = Vector3(8, 0.1, -19.5)  # deep in the bank
	assert_true(h.level.visible)
	h.restart_heist()
	assert_eq(h.state, HeistScript.State.STAGING)
	_ride_for(ride, 0.1)
	assert_true(h.riding(), "riding again")
	assert_true(Ride.in_cargo(p.global_position), "back in the cargo")
	assert_false(h.level.visible, "the old target hidden")
	assert_eq(h.cash, 0)
	assert_false(h.is_alarm())


func test_a_mid_heist_joiner_still_spectates() -> void:
	var h := _build()
	var s: Node = SessionScript.new()
	s.heist = h
	add_child_autofree(s)
	var ride: Ride = h.get_ride()
	ride.set_process(false)
	_player(h, 1, Ride.spawn_point(0))
	assert_false(s.admit(5), "a joiner on the ride gets a body")
	ride.depart()
	_ride_for(ride, Ride.BRAKE_TIME + Ride.FADE_OUT + 0.05)
	assert_eq(h.state, HeistScript.State.CASING)
	assert_true(s.admit(6), "a joiner after the arrival spectates")


func test_the_sway_is_visual_only() -> void:
	Settings.set_value("camera_motion", 1.0)
	var h := _build()
	var ride: Ride = h.get_ride()
	ride.set_process(false)
	var p := _player(h, 1, Ride.spawn_point(1))
	var head := Node3D.new()
	head.name = "Head"
	head.position.y = 1.6
	p.add_child(head)
	var cam := Camera3D.new()
	head.add_child(cam)
	var feel := CameraFeel.new()
	feel.name = "CameraFeel"
	feel.camera = cam
	p.add_child(feel)
	await wait_physics_frames(3)
	var start := p.global_position
	var moved := 0.0
	var rolled := 0.0
	for i in 240:  # four seconds: a bump comes along too
		ride.tick(1.0 / 60.0)
		feel.step(1.0 / 60.0, 0.0, 0.0, true, Footsteps.GAIT_STILL, false)
		p.velocity = Vector3.ZERO
		p.move_and_slide()
		moved = maxf(moved, cam.position.length())
		rolled = maxf(rolled, absf(cam.rotation.z))
	assert_gt(moved, 0.001, "the camera sways")
	assert_gt(rolled, 0.0005, "and rolls")
	assert_almost_eq(p.global_position.distance_to(start), 0.0, 0.001, "the body never drifts")
	assert_eq(head.position, Vector3(0, 1.6, 0), "nor does the head")
	# The braking lurch too: camera only.
	ride.depart()
	for i in 90:
		ride.tick(1.0 / 60.0)
		feel.step(1.0 / 60.0, 0.0, 0.0, true, 0, false)
		p.move_and_slide()
	assert_almost_eq(p.global_position.distance_to(start), 0.0, 0.001, "the lurch is visual too")


func test_camera_motion_off_turns_the_sway_off() -> void:
	Settings.set_value("camera_motion", 0.0)
	var feel := CameraFeel.new()
	var cam := Camera3D.new()
	feel.camera = cam
	add_child_autofree(feel)
	add_child_autofree(cam)
	var s := Ride.sway(2.0, 1.0)
	feel.ride_offset = Vector3(0, s.y, 0.1)
	feel.ride_roll = s.roll
	feel.ride_pitch = s.pitch
	feel.step(1.0 / 60.0, 0.0, 0.0, true, 0, false)
	assert_eq(cam.position, Vector3.ZERO)
	assert_eq(cam.rotation.z, 0.0)


func test_sway_is_small_and_slow() -> void:
	var worst_roll := 0.0
	var worst_y := 0.0
	for i in 600:
		var s := Ride.sway(i / 60.0, 0.0)
		worst_roll = maxf(worst_roll, absf(s.roll))
		worst_y = maxf(worst_y, absf(s.y))
	assert_lt(rad_to_deg(worst_roll), 0.6, "under a degree of roll on a smooth road")
	assert_lt(worst_y, 0.01, "a centimetre of bounce")
	var bump := Ride.sway(1.23, 1.0)
	assert_lt(rad_to_deg(absf(bump.roll)), 1.5, "a bump jolts, gently")


func test_the_street_wraps_and_the_brake_stops_it() -> void:
	assert_almost_eq(Ride.slide(Ride.LOOP - 1.0, 2.0, 1.0), 1.0, 0.001)
	assert_eq(Ride.brake_speed(0.0), Ride.CRUISE)
	assert_lt(Ride.brake_speed(Ride.BRAKE_TIME * 0.5), Ride.CRUISE)
	assert_eq(Ride.brake_speed(Ride.BRAKE_TIME), 0.0)
	assert_eq(Ride.lurch(-1.0), 0.0)
	assert_almost_eq(Ride.lurch(Ride.BRAKE_TIME), 1.0, 0.01, "leaning in as it stops")
	assert_lt(absf(Ride.lurch(Ride.BRAKE_TIME + 1.0)), 0.05, "settled a second later")


func test_staging_banner_on_the_ride() -> void:
	var riding := HeistScript.staging_banner(true, "", 6, false, "riding")
	assert_string_contains(riding, "radio")
	assert_eq(riding.split("\n").size(), 3, "three short lines")
	assert_string_ends_with(HeistScript.staging_banner(false, "", 6, true, "riding"), "the host picks it and calls the driver")
	assert_eq(HeistScript.staging_banner(true, "", 6, true, "braking").split("\n").size(), 2)
	assert_string_ends_with(HeistScript.staging_banner(false, "", 6), "Waiting for the host to start the heist", "a parked van as before")


func test_dusk_and_the_rumble() -> void:
	var p := Ride.dusk(Lighting.params(0.0, false, 0.0))
	assert_true(p.fog)
	assert_lt(p.sun_energy, Lighting.params(0.0, false, 0.0).sun_energy, "dusk is dimmer than day")
	assert_eq(Loops.file_for("van_ride"), Loops.SOUND_DIR + "loop_van_ride.ogg", "the rumble has its own loop (#444)")
	assert_eq(Loops.pitch_for("van_ride"), 1.0, "no longer the idle pitched down")
	assert_eq(Loops.pitch_for("drill"), 1.0)


## QA pass 1: an arrival left over (the session ended or Play again came inside
## the fade) never leaves the radio dead; reset_state clears the brake.
func test_a_stale_arrival_lets_go_and_reset_clears_the_brake() -> void:
	var h := _build()
	var ride: Ride = h.get_ride()
	ride.set_process(false)
	_player(h, 1, Ride.spawn_point(0))
	ride.depart()
	_ride_for(ride, Ride.BRAKE_TIME + Ride.FADE_OUT + 0.05)
	h.state = HeistScript.State.STAGING  # back before the client ever saw CASING
	_ride_for(ride, Ride.FADE_IN + 0.1)
	assert_false(h.riding(), "for a moment the arrival stands")
	_ride_for(ride, Ride.ARRIVAL_LATCH + 0.1)
	assert_true(h.riding(), "then it's dropped: riding again")
	assert_eq(h.get_interaction("van_radio", 1).get("prompt", ""), tr("Drive to the job"), "and the radio works")
	ride.depart()
	assert_true(ride.braking())
	h.reset_state()
	assert_false(ride.braking(), "reset_state clears a brake")
	_ride_for(ride, 0.1)
	assert_true(h.riding())


func test_hires_are_settled_once_the_van_brakes() -> void:
	var h := _build()
	var ride: Ride = h.get_ride()
	ride.set_process(false)
	_player(h, 1, Ride.spawn_point(0))
	var plan: Planning = h.get_node("Planning")
	assert_false(plan.get_interaction("plan:cleaner", 1).is_empty(), "hiring on the ride")
	ride.depart()
	assert_true(plan.get_interaction("plan:cleaner", 1).is_empty(), "not once it brakes")
	plan.toggle("cleaner")
	assert_false(plan.is_hired("cleaner"))


func test_a_joiner_takes_a_free_spot_in_the_cargo() -> void:
	var h := _build()
	_player(h, 1, Ride.spawn_point(0))
	_player(h, 3, Ride.spawn_point(2) + Vector3(0.1, 0, 0.1))  # where index 2 would go
	var at: Dictionary = h.join_spot(2)
	assert_true(Ride.in_cargo(at.pos), "in the cargo")
	assert_ne(at.pos, Ride.spawn_point(2), "not on top of player 3")
	assert_ne(at.pos, Ride.spawn_point(0), "nor on player 1")
	assert_almost_eq(at.yaw, Ride.yaw_from(at.pos), 0.001, "facing out of the back")


## QA pass 2: the reveal hands the view back to the player's own camera, holds
## them still for it, and a reset mid-reveal never leaves its camera current.
func test_the_reveal_cuts_back_to_the_eyes() -> void:
	var h := _build()
	var ride: Ride = h.get_ride()
	ride.set_process(false)
	ride.reveal_headless = true
	var p := _player(h, 1, Ride.spawn_point(0))
	var head := Node3D.new()
	head.name = "Head"
	p.add_child(head)
	var eyes := Camera3D.new()
	eyes.name = "Camera3D"
	head.add_child(eyes)
	eyes.make_current()
	ride.depart()
	_ride_for(ride, Ride.BRAKE_TIME + Ride.FADE_OUT + 0.05)
	assert_true(ride.revealing(), "the reveal is up")
	assert_false(eyes.current, "on the establishing shot")
	assert_false(h.can_move(), "holding still for it")
	_ride_for(ride, Ride.REVEAL_TIME)
	assert_false(ride.revealing())
	assert_true(eyes.current, "cut back to the player's eyes")
	assert_true(h.can_move())
	# Play again in the middle of it: straight back to the eyes.
	h.restart_heist()
	_ride_for(ride, 0.1)
	ride.depart()
	_ride_for(ride, Ride.BRAKE_TIME + Ride.FADE_OUT + 0.3)
	assert_true(ride.revealing())
	h.reset_state()
	assert_false(ride.revealing())
	assert_true(eyes.current, "a reset mid-reveal gives the view back")


func test_on_the_ride_the_brief_shows_facing_the_bulkhead() -> void:
	assert_true(Ride.faces_bulkhead(Vector3(0, 0, 1)), "facing the boards")
	assert_false(Ride.faces_bulkhead(Vector3(0, 0, -1)), "looking out of the back")
	assert_false(Ride.faces_bulkhead(Vector3(1, 0, 0)), "at the side wall")
	var turned := Vector3(1, 0, 1.0).normalized()  # 45 degrees off the bulkhead
	assert_true(Ride.faces_bulkhead(turned, true), "once up, a little turn keeps it")
	assert_false(Ride.faces_bulkhead(Vector3(1, 0, 0.3).normalized(), true), "a bigger turn hides it")


func test_a_crowded_cargo_still_gives_the_roomiest_spot() -> void:
	var h := _build()
	for i in 4:
		_player(h, 10 + i, Ride.spawn_point(i) + Vector3(0.1, 0, 0))
	var at: Dictionary = h.join_spot(4)
	assert_true(Ride.in_cargo(at.pos))
	assert_true(at.pos in Ride.SPAWNS)


func test_no_dusk_behind_the_menu() -> void:
	var h := _build()
	assert_true(h.riding(), "the heist node rides offline")
	assert_false(Network.is_online(), "but the menu has no session, so Lighting leaves the day as it is")


## The hired-help signs sit on a board in the cargo and their text fits it
## (the bulkhead's rule), whatever the language does to its length.
func test_the_hired_help_board_fits_its_text() -> void:
	var h := _build()
	await wait_process_frames(2)
	var plan: Node = h.get_node("Planning")
	assert_true(plan.get_node("PlanBoard").visible, "the board shows on the ride")
	var labels: Array = plan._labels.values()
	labels.append(plan._header)
	for label: Label3D in labels:
		var size: Vector2 = Planning.HEADER_TEXT if label == plan._header else Planning.SIGN_TEXT
		assert_true(label.autowrap_mode != TextServer.AUTOWRAP_OFF, "it wraps")
		assert_lte(HeistScript.brief_board_height(label.text, label.font_size, label.pixel_size, size.x), size.y + 0.001,
			"'%s' fits its %.2f m" % [label.text.get_slice("\n", 0), size.y])
		assert_almost_eq(label.width * label.pixel_size, size.x, 0.01, "as wide as the board")
	# A long translation shrinks rather than spills.
	var sign: Label3D = labels[0]
	plan._fit(sign, "x".repeat(400), Planning.SIGN_TEXT)
	assert_lt(sign.pixel_size, HeistScript.BRIEF_PX, "shrunk")
	var board_top := Planning.BOARD_Y + Planning.BOARD_SIZE.x / 2.0
	assert_lt(plan._header.position.y + Planning.HEADER_TEXT.y / 2.0, board_top, "the header stays on the board")


func test_the_arrival_reveal_frames_the_target_from_over_the_van() -> void:
	var start := Ride.reveal_shot(0.0, 1.0)
	assert_eq(start.origin, Ride.REVEAL_FROM, "starts over the van")
	assert_gt(start.origin.y, 3.05, "above the van's roof (3.05 m)")
	assert_gt(start.origin.z, DispatchVan.world_footprint().end.y, "behind its cab")
	assert_lt((-start.basis.z).z, -0.9, "looking at the target's front")
	var end := Ride.reveal_shot(Ride.REVEAL_TIME, 1.0)
	assert_almost_eq(end.origin, Ride.REVEAL_FROM + Ride.REVEAL_PUSH, Vector3.ONE * 0.001, "a push in")
	assert_eq(Ride.reveal_shot(Ride.REVEAL_TIME, 0.0).origin, Ride.REVEAL_FROM, "camera motion off: no push")
	assert_gt(Ride.REVEAL_FROM.y + Ride.REVEAL_PUSH.y, 3.05, "never into the roof")
	assert_lt(Ride.BRAKE_TIME + Ride.FADE_OUT + Ride.REVEAL_TIME, 3.0, "radio to first person in under 3 s")


func test_the_street_behind_the_van_never_runs_out() -> void:
	# #408: the strip slid out of the back left the street behind the van bare
	# mid-lap (buildings ~30 m out at 50 m in), then snapped back at the wrap.
	# At every offset the copies cover the van's back down to the fog's end.
	var near := DispatchVan.REAR_Z + 2.0
	var far := DispatchVan.REAR_Z - Lighting.RIDE_FOG_END
	var bare: Array[String] = []
	var offset := 0.0
	while offset < Ride.LOOP:
		var z := near
		while z > far:
			var covered := false
			for k in Ride.COPIES:
				var top := Ride.copy_z(k) - offset
				if z <= top and z >= top - Ride.SEGMENT:
					covered = true
			if not covered:
				bare.append("z %.0f at %.0f m in" % [z, offset])
				break
			z -= 1.0
		offset += 4.0
	assert_eq(", ".join(bare), "", "buildings all the way down the street, the whole lap")


func test_the_street_ends_inside_the_fog_all_lap() -> void:
	# #408 review: the strip's far end (and the road's) never comes inside the
	# fog from the rearmost eye at the tailgate.
	var eye := DispatchVan.REAR_Z + 0.2
	var far_end := Ride.copy_z(Ride.COPIES - 1) - Ride.SEGMENT  # at slide 0, its nearest
	assert_gt(eye - far_end, Lighting.RIDE_FOG_END + 10.0, "the strip ends past the fog (%.0f m)" % (eye - far_end))
	assert_gt(eye - Ride.ROAD_FAR, Lighting.RIDE_FOG_END + 10.0, "the road ends past the fog")
	assert_eq(Ride.copy_z(0) - Ride.copy_z(Ride.COPIES - 1), Ride.SEGMENT * (Ride.COPIES - 1), "copies end to end, no overlap or gap")
	assert_eq(fmod(Ride.LOOP, Ride.SEGMENT * Ride.VARIANTS), 0.0, "a wrap lands each variant on itself")


func test_the_street_tiles_at_every_seam() -> void:
	# #408 review: the lane dashes stuttered (96 m isn't a multiple of 9 m) and
	# a row of buildings could stop up to 4 m short of a segment's end.
	assert_eq(fmod(Ride.SEGMENT, Ride.LANE_STEP), 0.0, "lane dashes repeat evenly across a seam")
	assert_eq(fmod(Ride.SEGMENT, Ride.LAMP_STEP), 0.0, "lamp posts too")
	var rng := RandomNumberGenerator.new()
	for s in 30:
		rng.seed = s
		var widths := Ride.row_widths(rng, Ride.SEGMENT)
		var total := 0.0
		for w: float in widths:
			total += w
			assert_gte(w, 7.0, "no sliver of a building (seed %d)" % s)
		assert_almost_eq(total, Ride.SEGMENT, 0.001, "a row of buildings fills its segment exactly (seed %d)" % s)
