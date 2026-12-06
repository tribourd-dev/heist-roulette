extends GutTest
## Grand Bank stage 3 (#353): the people (GBPopulation). The budget on every
## seed 0-20, crew-size scaling, sleep on rails (a sleeping NPC wakes within a
## tick of a player entering the next district), network relevance, closing
## time, evacuation, the police entries, what's restricted, and each of stage
## 2's social answers with its real NPC.

const HeistScript := preload("res://scripts/gameplay/heist.gd")
const B1 := -3.7
const B2 := -7.4
const ONE := 3.7

var heist
var lvl: GrandBankLevel
var me: Node3D


func before_all() -> void:
	heist = HeistScript.new()
	add_child(heist)
	var players := Node3D.new()
	add_child(players)
	heist.players_root = players
	me = Node3D.new()
	me.name = str(multiplayer.get_unique_id())
	players.add_child(me)
	heist._swap_level("grand_bank")
	lvl = heist.level
	await wait_physics_frames(30)  # the navmesh, for the rails


func after_all() -> void:
	var players: Node = heist.players_root
	remove_child(heist)
	heist.free()
	players.free()
	await wait_physics_frames(2)


func before_each() -> void:
	heist.reset_state()
	me.global_position = Vector3(40, 0, 40)
	heist.start_heist()
	heist.unmasked_ids = PackedInt32Array()
	for t in heist.get_tools():
		t.carried_by = 0


func _id() -> int:
	return me.name.to_int()


func _guard(n: String) -> Node3D:
	for g in lvl.guards:
		if g.name == n:
			return g
	return null


func _civ(n: String) -> Civilian:
	for c in lvl.civilians:
		if c.name == n:
			return c
	return null


# --- The budget ------------------------------------------------------------------------------

func test_the_budget_holds_on_every_seed() -> void:
	var probe := GrandBankLevel.new()
	for s in range(0, 21):
		probe.built_seed = s
		for tier in ["easy", "normal", "hard"]:
			for crew in range(1, 5):
				for closed in [false, true]:
					var n := GBPopulation.planned_count(probe, tier, crew, closed)
					assert_true(n <= GBPopulation.budget(tier), "seed %d %s crew %d closed %s: %d on duty" % [s, tier, crew, closed, n])
	probe.free()


func test_the_built_level_matches_the_plan() -> void:
	var pop := lvl.population
	pop.apply_crew(4)
	assert_eq(pop.on_duty_count(), GBPopulation.planned_count(lvl, "normal", 4), "seed 0, Normal, four players")
	assert_eq(pop.on_duty_count(), 30, "the budget, exactly")
	assert_eq(lvl.cameras.size(), 15, "the spec's cameras, and the archives' (stage 6, K42)")


func test_fewer_players_fewer_guards() -> void:
	var pop := lvl.population
	pop.apply_crew(3)
	assert_true(_guard("GuardLane").off_duty, "three players: the lane guard stays home")
	assert_false(_guard("GuardBay").off_duty)
	heist.reset_state()
	heist.start_heist()
	pop.apply_crew(1)
	for n in ["GuardBay", "GuardExec", "GuardLane"]:
		assert_true(_guard(n).off_duty, "solo: %s stays home" % n)
	var on := 0
	for g in lvl.guards:
		if not g.off_duty:
			on += 1
	assert_eq(on, 10, "solo is ten guards")
	assert_true(_guard("GuardLane").is_out(), "off duty is out of every rule")
	pop.apply_crew(4)
	assert_false(_guard("GuardBay").off_duty, "a bigger crew next time: back at his post")
	assert_gt(_guard("GuardBay").global_position.y, -1.0)


func test_a_body_keeps_its_district_awake() -> void:
	var d := lvl.districts
	var g := _guard("GuardDeposit")  # B1's deposit hall
	var c := _civ("Archivist")  # B1's archives, next door
	me.global_position = Vector3(0, 0, -10)  # the hall: nowhere near
	d.step_host([me])
	assert_true(g.sleeping)
	c.knock_out(30.0)
	d.step_host([me])
	assert_false(g.sleeping, "someone out cold downstairs: the guards there stay on their rounds")
	c.reset()


func test_night_guards_wait_for_closing_time() -> void:
	var a := _guard("NightGuardA")
	assert_true(a.off_duty, "not on shift yet")
	assert_lt(a.global_position.y, -20.0, "parked out of the way")
	lvl.population.closing_time()
	assert_false(a.off_duty, "on at closing time")
	assert_gt(a.global_position.y, -1.0)
	assert_true(_civ("Customer1").leaving, "customers walk out")
	assert_lte(lvl.population.on_duty_count() - 6, GBPopulation.BUDGET, "with the customers gone, within budget")
	for g in lvl.population.night_guards:
		g.retire()  # back off shift: their rounds (#429) cross the hall the later tests look across


func test_every_route_is_walkable() -> void:
	# Each leg of every patrol and wander: the navmesh reaches its end, it
	# passes no shut gate (the staff doors open for staff), and its points are
	# far enough apart to reach one at a time (two 1 m apart flip-flopped a
	# guard on the spot for ten minutes in the first soak).
	var map: RID = lvl.get_world_3d().navigation_map
	var staff_doors := ["teller_gate_w", "teller_gate_e", "staff_hall_sec", "staff_sdr_sec", "staff_mez_trd",
		"staff_mez_mgr", "staff_mez_brk", "staff_mez_eco"]
	var legs: Array = []
	for g in lvl.guards:
		legs.append([g.name, g.waypoints])
	for c in lvl.civilians:
		legs.append([c.name, c.wander])
	for e in legs:
		var w: Array = e[1]
		for i in w.size():
			var a: Vector3 = w[i]
			var b: Vector3 = w[(i + 1) % w.size()]
			if w.size() > 1:
				assert_true(Vector2(a.x - b.x, a.z - b.z).length() >= 1.5 or not Storey.same(a, b), "%s %d: points 1.5 m apart" % [e[0], i])
			var path := NavigationServer3D.map_get_path(map, a, b, true)
			assert_false(path.is_empty(), "%s %d: a path" % [e[0], i])
			if path.is_empty():
				continue
			assert_lt(path[path.size() - 1].distance_to(b), 1.0, "%s %d -> %d: reaches %s" % [e[0], i, (i + 1) % w.size(), b])
			for k: String in lvl.obstacles:
				var o: Node3D = lvl.obstacles[k]
				if k in staff_doors or o.get("open") == true or not o is StaticBody3D or (o as StaticBody3D).collision_layer & 1 == 0:
					continue
				for p in path:
					if p.distance_to(o.global_position) < 0.7 and absf(p.y - o.global_position.y) < 2.0:
						fail_test("%s %d: through %s" % [e[0], i, k])
						break


# --- Sleep and relevance -----------------------------------------------------------------

func test_a_sleeping_guard_wakes_within_a_tick() -> void:
	var d := lvl.districts
	var g := _guard("GuardDeposit")  # the safe-deposit hall, B1
	me.global_position = Vector3(0, 0, -10)  # the grand hall: nowhere near
	d.step_host([me])
	assert_true(g.sleeping, "far from everyone: asleep on his rail")
	var before: Vector3 = g.global_position
	for i in 8:
		g._physics_process(0.05)
	assert_gt(g.global_position.distance_to(before), 0.3, "asleep, he still walks his rounds")
	# Into the next district: the cellar stair's archives, next to the deposit hall.
	me.global_position = Vector3(0, B1, -10)
	d.step_host([me])
	assert_false(g.sleeping, "a player next door: awake in one tick")


func test_noise_wakes_a_sleeper() -> void:
	var d := lvl.districts
	var g := _guard("GuardDeposit")
	me.global_position = Vector3(0, 0, -10)
	d.step_host([me])
	assert_true(g.sleeping)
	g.investigate(g.global_position + Vector3(2, 0, 0))
	assert_false(g.sleeping, "a noise wakes him")


func test_a_suspicious_guard_never_sleeps() -> void:
	var g := _guard("GuardDeposit")
	g.suspicion = 0.4
	g.set_sleeping(true)
	assert_false(g.sleeping)
	g.suspicion = 0.0


func test_relevance_by_district() -> void:
	var d := lvl.districts
	me.global_position = Vector3(0, 0, -10)
	d.step_host([me])
	assert_true(d.relevant_to(_id(), _guard("GuardHall")), "the hall guard is news in the hall")
	assert_false(d.relevant_to(_id(), _guard("GuardBooth")), "the vault's booth guard isn't")
	assert_true(d.relevant_to(999, _guard("GuardBooth")), "a peer with no body hears everything")
	assert_true(_guard("GuardHall").get_node("Sync") != null)


# --- The social answers with their people ------------------------------------------------

func test_the_branch_manager_opens_the_day_gate() -> void:
	var m: Teller = lvl.population.manager
	assert_not_null(m)
	assert_gt(m.global_position.y, 3.0, "he starts in his office upstairs")
	var gate: Node3D = lvl.obstacles["day_gate"]
	m.escorted_by = _id()
	m.global_position = Vector3(4, B1, -38.5)
	me.global_position = Vector3(5, B1, -38.5)
	for i in 140:
		m._host_step(0.05)
	assert_true(gate.open, "walked to the day gate, he opens it")
	m.reset()


func test_the_manager_follows_round_a_corner() -> void:
	var m: Teller = lvl.population.manager
	var door: Node3D = lvl.obstacles["staff_mez_mgr"]
	door.open = true  # his office door, at (-6, -24)
	m.escorted_by = _id()
	m.global_position = Vector3(-6, ONE, -27)
	me.global_position = Vector3(-6, ONE, -25.8)
	# Out of his office and along the mezzanine, round the doorway's corner, at a walk.
	var path: Array[Vector3] = [Vector3(-6, ONE, -25.8), Vector3(-6, ONE, -22.5), Vector3(-1, ONE, -22.5)]
	for leg in path.size() - 1:
		var a := path[leg]
		var b := path[leg + 1]
		var n := int(a.distance_to(b) / 0.1)
		for i in n:
			me.global_position = a.lerp(b, float(i + 1) / n)
			m._host_step(0.05)
			await wait_physics_frames(1)
	for i in 20:
		m._host_step(0.05)
		await wait_physics_frames(1)
	assert_eq(m.escorted_by, _id(), "round a corner he's still with you")
	assert_gt(m.global_position.z, -24.0, "and out through the door after you")
	m.reset()
	door.reset()


func test_staff_swing_a_door_open_and_it_swings_shut() -> void:
	var door: Node3D = lvl.obstacles["staff_mez_brk"]
	var t := _civ("Teller")
	var was: Vector3 = t.global_position
	t.global_position = door.global_position + Vector3(0, -1.2, 0.8)
	lvl.population.step(0.2)
	assert_true(door.open, "a member of staff walks through: it opens")
	t.global_position = was
	for i in 80:
		door._physics_process(0.05)
	assert_false(door.open, "and swings shut behind them")


func test_badge_off_the_plant_engineer() -> void:
	var c := _civ("PlantEngineer")
	c.knock_out(10.0)
	heist.get_takedowns()._frisk(_id(), "civ:" + c.name)
	assert_true(lvl.keyring.has_key("badge"), "the man-trap's staff badge")
	c.reset()


func test_cage_key_off_the_vault_clerk() -> void:
	var c := _civ("VaultClerk")
	c.knock_out(10.0)
	heist.get_takedowns()._frisk(_id(), "civ:" + c.name)
	assert_true(lvl.keyring.has_key("clerk_key"))
	c.reset()


func test_frisk_the_checkpoint_guard_in_game() -> void:
	var g := _guard("CheckpointGuard")
	g.knock_out(20.0)
	me.global_position = g.global_position + Vector3(0.8, 0, 0)
	var offer: Dictionary = heist.get_takedowns().get_takedown("guard:" + g.name, _id())
	assert_eq(offer.get("kind", ""), "frisk_guard", "out cold: 'Frisk him' is offered")
	heist.get_takedowns()._frisk_guard(_id(), "guard:" + g.name)
	assert_true(lvl.keyring.has_key("day_gate_key"))
	assert_eq(heist.get_takedowns().get_takedown("guard:" + g.name, _id()).get("kind", ""), "", "once")
	g.reset()
	assert_false(g.key_taken, "reset: his key is back on him (Play again on the same layout)")


func test_the_held_up_booth_guard_holds_the_override() -> void:
	var g := _guard("GuardBooth")
	g.surrender(10.0)
	lvl.population.step(0.2)
	assert_true(lvl.man_trap.guard_override, "hands up, a hand on the override")
	g.reset()
	lvl.population.step(0.2)
	assert_false(lvl.man_trap.guard_override)


func test_the_operator_is_the_cameras_brain() -> void:
	assert_true(lvl.cameras_watched())
	var op := _guard("GuardOperator")
	op.knock_out(10.0)
	assert_false(lvl.cameras_watched(), "nobody at the monitors")
	var cam = lvl.cameras[0]  # the teller line's, from (-11.5, 3, -1) at (0, 0, -18)
	me.global_position = Vector3(-7.1, 0, -7.5)  # 8 m along its look
	# Wake the camera for where I stand now: the last districts pass may have run
	# with me outside (before_each), leaving it dormant. That depended on whether
	# GUT let a frame pass between tests, so this flaked under load (#437).
	lvl.districts.step_host([me])
	assert_false(cam.dormant, "I'm in its district: it's awake")
	cam._t = 0.0
	cam.suspicion = 1.0
	cam.warning = 0.99
	cam._physics_process(0.2)
	assert_eq(cam.warning, 1.0, "it sees you: the warning is full")
	assert_false(heist.is_alarm(), "but nobody calls it in")
	op.reset()
	cam._t = 0.0
	cam._physics_process(0.2)
	assert_true(heist.is_alarm(), "with the operator awake, it's an alarm")


func test_guards_look_at_a_clock_after_winding() -> void:
	var g := _guard("GuardHall")
	var face: Node3D = lvl.clock.faces[0]  # over the hall
	g.global_position = Vector3(face.global_position.x, 0, face.global_position.z + 6)
	g.rotation = Vector3.ZERO  # facing north, at the clock
	heist.heist_event.emit("clock_wound", {"by": _id()})
	lvl.population.step(0.2)
	assert_true(g.is_investigating(), "is that the time?")
	g.reset()


func test_the_president_carries_his_key() -> void:
	var probe := GrandBankLevel.new()
	var s := -1
	for k in range(2, 200, 2):
		probe.built_seed = k
		if GBPopulation.president_in(probe, "hard") and GBLayers.LOCKS[probe.choice("vault_lock", GBLayers.LOCKS.size())] == "keys":
			s = k
			break
	probe.free()
	assert_gt(s, 0, "a Hard seed with the president in and a two-key night")
	# Build that layout on Hard, aside from seed 0's.
	var h = HeistScript.new()
	h.difficulty = "hard"
	h.layout_seed = s
	remove_child(heist)
	add_child(h)
	var players := Node3D.new()
	add_child(players)
	h.players_root = players
	var p := Node3D.new()
	p.name = str(multiplayer.get_unique_id())
	players.add_child(p)
	h._swap_level("grand_bank")
	var l: GrandBankLevel = h.level
	h.start_heist()
	assert_not_null(l.population.president, "the president is in")
	assert_false(l.obstacles.has("key_president"), "no spare in his desk tonight")
	l.population.president.knock_out(10.0)
	h.get_takedowns()._frisk(p.name.to_int(), "civ:President")
	assert_true(l.keyring.has_key("president_key"), "frisked: his vault key")
	assert_lte(l.population.on_duty_count(), GBPopulation.BUDGET_HARD)
	remove_child(h)
	h.free()
	players.free()
	add_child(heist)
	await wait_physics_frames(2)


func test_the_shift_change() -> void:
	var pop := lvl.population
	var desk := _guard("GuardDesk")
	var own: Array[Vector3] = desk.waypoints.duplicate()
	pop.step(pop.shift_at + 0.1)
	assert_ne(desk.waypoints, own, "off to the break room")
	assert_gt(desk.waypoints[0].y, 3.0, "upstairs")
	var map: RID = lvl.get_world_3d().navigation_map
	var path := NavigationServer3D.map_get_path(map, own[0], desk.waypoints[0], true)
	assert_lt(path[path.size() - 1].distance_to(desk.waypoints[0]), 1.0, "a walk the navmesh knows")
	pop.step(GBPopulation.SHIFT_TIME)
	assert_eq(desk.waypoints, own, "and back to his post")


func test_the_operators_round() -> void:
	# #429 (spec section 6): every 3 minutes the operator leaves the monitors
	# for a round of the corridor; nobody watches the cameras meanwhile.
	var pop := lvl.population
	var op := _guard("GuardOperator")
	var post: Array[Vector3] = op.waypoints.duplicate()
	pop.step(GBPopulation.ROUND_EVERY - 1.0)
	assert_false(pop.on_round, "not yet")
	assert_true(lvl.cameras_watched())
	pop.step(1.1)
	assert_true(pop.on_round, "his round")
	assert_ne(op.waypoints, post, "off along the corridor")
	assert_false(lvl.cameras_watched(), "nobody at the monitors while he's away")
	var map: RID = lvl.get_world_3d().navigation_map
	var path := NavigationServer3D.map_get_path(map, post[0], op.waypoints[0], true)
	assert_lt(path[path.size() - 1].distance_to(op.waypoints[0]), 1.0, "a walk the navmesh knows")
	pop.step(GBPopulation.ROUND_TIME)
	assert_false(pop.on_round)
	assert_eq(op.waypoints, post, "back at the monitors")
	assert_true(lvl.cameras_watched())
	op.knock_out(5.0)
	pop.step(GBPopulation.ROUND_EVERY + 0.1)
	assert_false(pop.on_round, "out cold: no round")
	op.reset()


func test_patrols_are_rounds_that_cross_storeys() -> void:
	# #429: every walking guard's round covers ground (not a post's two steps),
	# and the spec's cross-storey patrols cross, the night guards' too.
	var crosses := {}
	for g: Dictionary in GBPopulation.GUARDS:
		var r: Array = g.route
		if g.get("stand", false) or g.get("lane", false):
			continue
		var span := 0.0
		for i in r.size():
			span += Vector2(r[i].x - r[(i + 1) % r.size()].x, r[i].z - r[(i + 1) % r.size()].z).length()
		assert_gt(span, 20.0, "%s walks a round" % g.name)
		var ys := {}
		for p: Vector3 in r:
			ys[Storey.of(p.y)] = true
		crosses[g.name] = ys.size() > 1
	for n in ["GuardTea", "GuardBay", "GuardRover", "NightGuardA", "NightGuardB"]:
		assert_true(crosses[n], "%s crosses storeys" % n)



# --- The alarm -------------------------------------------------------------------------------

func test_the_false_alarm_desk() -> void:
	var desk: FalseAlarmDesk = lvl.obstacles["false_alarm_desk"]
	me.global_position = desk.global_position + Vector3(0, 0, -1.2)
	me.global_position.y = ONE
	assert_eq(desk.get_interaction("false_alarm_desk", _id()), {}, "no alarm: nothing to call off")
	heist.raise_alarm("test")
	desk._physics_process(1.0)
	assert_eq(desk.get_interaction("false_alarm_desk", _id()).get("time", 0.0), FalseAlarmDesk.CALL_OFF_TIME)
	desk.request_interact("false_alarm_desk")
	assert_false(heist.is_alarm(), "sorry, wrong button")
	assert_gt(heist.guard_focus(), 1.0, "the guards are on edge")
	heist.raise_alarm("again")
	assert_eq(desk.get_interaction("false_alarm_desk", _id()), {}, "once a run")
	desk.reset()
	heist.reset_state()
	heist.start_heist()
	heist.raise_alarm("late")
	desk._physics_process(FalseAlarmDesk.CALL_OFF_WINDOW + 1.0)
	assert_true(desk.get_interaction("false_alarm_desk", _id()).get("info_only", false), "too late after 40 s")
	desk.reset()

func test_customers_evacuate_in_the_alarm() -> void:
	var c := _civ("Customer3")
	heist.raise_alarm("test")
	c.global_position = lvl.population.EXIT + Vector3(0.5, 0, -0.5)
	c._think(0.1, 0)
	assert_true(c.is_released(), "out on the steps: gone")
	var staff := _civ("VaultClerk")
	staff._think(0.1, 0)
	assert_eq(staff.cstate, Civilian.CState.PANIC, "staff below ground cower instead")


func test_a_call_off_brings_nobody_back() -> void:
	var c := _civ("Customer2")
	heist.raise_alarm("test")
	c.global_position = lvl.population.EXIT + Vector3(0.3, 0, -0.3)
	c._think(0.1, 0)
	assert_true(c.is_released(), "evacuated")
	heist.cancel_alarm()
	assert_true(c.is_released(), "the false alarm called off: still gone home")
	c.reset()


func test_a_calm_guard_at_ten_hertz_walks_as_far() -> void:
	var g := _guard("GuardHall")
	g.drawn = false
	me.global_position = Vector3(0, 0, 10)  # on the street, out of his sight
	g.global_position = Vector3(-9, 0, -4)
	g._wp = 1  # off along the hall's south side, 18 m of straight walk
	g._think_acc = 0.0
	var start: Vector3 = g.global_position
	var ticks := 0
	for i in 60:
		await get_tree().physics_frame
		ticks += 1
	var walked := Vector2(g.global_position.x - start.x, g.global_position.z - start.z).length()
	var secs := ticks / float(Engine.physics_ticks_per_second)
	assert_gt(walked, 2.2 * secs * 0.7, "a walk's worth of %.1f s, thinking ten times a second (%.2f m)" % [secs, walked])
	assert_lt(walked, 2.2 * secs * 1.3)
	g.reset()


func test_stale_only_where_relevance_filters() -> void:
	assert_true(_guard("GuardHall").relevance_managed, "the Grand Bank's NPCs")
	var plain = load("res://scripts/gameplay/guard.gd").new()
	assert_false(plain.relevance_managed, "a small map's guard never hides for silence")
	plain.free()


func test_police_entries() -> void:
	assert_eq(lvl.police_entries().size(), 5, "five on Normal")
	for e in lvl.police_entries():
		assert_gt(Vector2(e.x, e.z).distance_to(Vector2(0, 5.8)), 12.0, "well away from the van")


func test_what_is_restricted() -> void:
	assert_false(lvl.is_restricted(Vector3(0, 0, -10)), "the hall is public")
	assert_true(lvl.is_restricted(Vector3(0, B2, -16)), "the vault isn't")
	assert_true(lvl.is_restricted(Vector3(0, 0, -22)), "behind the counter isn't")
	assert_false(lvl.is_restricted(Vector3(0, 0, 10)), "the street is anyone's")
	lvl.clock.offset = BankClock.NIGHT
	assert_true(lvl.is_restricted(Vector3(0, 0, -10)), "at night even the hall")
	lvl.clock.reset()


# --- --dev-grand-run's careful eyes (#429) ------------------------------------------------------

## #621: a leg the body can't make headway on (a back-off left its straight
## line crossing a stair's edge) replans on the navmesh, MAX_REPLANS deep, then
## is given up, counted; nothing hangs.
func test_a_stuck_leg_replans_then_skips() -> void:
	var run := DevCarefulCrew.new()
	add_child(run)
	run.heist = heist
	run.lvl = lvl
	run.say = func(_id: int, _text: String) -> void: pass
	run.stall_steps = 5
	var body := CharacterBody3D.new()
	body.name = "77"
	heist.players_root.add_child(body)
	var from := Vector3(40, 0, 40)
	var to := Vector3(40, 0, 46)
	body.global_position = from
	var pin := func() -> void: body.global_position = from  # a wall it can't pass
	get_tree().physics_frame.connect(pin)
	await run.walk(77, [to], 2.0, false, true)
	get_tree().physics_frame.disconnect(pin)
	assert_gte(run.replans, DevCarefulCrew.MAX_REPLANS, "replanned, as deep as allowed (once per stuck point)")
	assert_gte(run.skipped, 1, "then the leg given up")
	assert_eq(run._replanning.get(77, 0), 0, "no replan left marked")
	heist.players_root.remove_child(body)
	body.free()
	run.free()


func test_the_grand_runs_careful_eyes() -> void:
	# The run waits for a guard who'd see the way on: his cone (widened a
	# little), his range, his storey and his line of sight, like Guard.can_spot.
	var run := DevCarefulCrew.new()  # the Grand Bank run's careful walker (shared since #621)
	run.heist = heist
	run.lvl = lvl
	var g := _guard("GuardHall")
	g.global_position = Vector3(0, 0, -10)
	g.rotation = Vector3.ZERO  # facing north (-z)
	me.global_position = Vector3(0, 0, -16)
	assert_eq(run._threat(_id(), Vector3(0, 0, -16)), g, "6 m in front of him")
	assert_ne(run._threat(_id(), Vector3(0, 0, -4.5)), g, "behind his back")
	assert_ne(run._threat(_id(), Vector3(0, ONE * 2.0, -16)), g, "two storeys up (one up, the atrium shows him)")
	assert_ne(run._threat(_id(), Vector3(0, 0, -30)), g, "out of his range")
	assert_true(run._sees(g, me), "the run's close-call eyes see what he sees")
	me.global_position = Vector3(0, 0, -4)
	assert_false(run._sees(g, me))
	run.free()
	g.reset()
