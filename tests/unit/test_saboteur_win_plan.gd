extends GutTest
## The saboteur win plan: the score line (an empty-handed getaway is the
## saboteur's win), the van's quorum, the saboteur's levers once the alarm rings
## (stall the van, tip off the police), and the chance of no saboteur at all.
## Uses the real bank with stand-in Roles and Restraints, like test_end_conditions.

const HeistScript := preload("res://scripts/gameplay/heist.gd")
const S := HeistScript.State
const HOST := 1  # the test runner is the host (offline peer)
const A := 101
const B := 202
const IN_ZONE := Vector3(0, 0.1, 5.5)
const AT_HOOD := Vector3(0, 0.1, 16.3)  # in front of the dispatch van's bumper (#395)


class FakeRoles extends Node:
	var saboteur := -1

	func _ready() -> void:
		add_to_group("roles")

	func saboteur_id() -> int:
		return saboteur


class FakePlayer extends Node3D:
	func respawn(pos: Vector3, _yaw := 0.0) -> void:
		global_position = pos


class FakeRestraints extends Node:
	var held: Array[int] = []
	var tied: Array[int] = []

	func _ready() -> void:
		add_to_group("restraints")

	func clear_all() -> void:
		pass

	func is_held(id: int) -> bool:
		return id in held

	func is_tied(id: int) -> bool:
		return id in tied


var heist
var roles: FakeRoles
var restraints: FakeRestraints
var players: Node3D


func before_each() -> void:
	roles = FakeRoles.new()
	add_child_autofree(roles)
	restraints = FakeRestraints.new()
	add_child_autofree(restraints)
	heist = HeistScript.new()
	add_child_autofree(heist)
	players = Node3D.new()
	add_child_autofree(players)
	heist.players_root = players
	for id in [HOST, A, B]:
		var p := FakePlayer.new()
		p.name = str(id)
		players.add_child(p)
		p.position = Vector3(0, 0.1, 30)  # far from everything
	heist.reset_state()
	heist.start_heist()
	for g in heist._guards:
		g.process_mode = Node.PROCESS_MODE_DISABLED
	for c in heist.get_civilians():
		c.process_mode = Node.PROCESS_MODE_DISABLED


func _p(id: int) -> Node3D:
	return players.get_node(str(id))


func _to_assault() -> void:
	heist.raise_alarm("test")
	heist.time_left = 0.05
	heist._physics_process(0.1)
	assert_eq(heist.state, S.ASSAULT)


func _ended() -> Dictionary:
	return get_signal_parameters(heist, "heist_ended")[0]


# --- The score line ------------------------------------------------------------------

func test_score_line_is_a_quarter_of_the_loot_rounded() -> void:
	assert_eq(HeistScript.score_line_for([10000, 2500, 750]), 3000, "13,250 x 0.25 = 3,312 -> 3,000")
	assert_eq(HeistScript.score_line_for([]), 0)


func test_every_real_target_has_a_score_line_and_practice_has_none() -> void:
	for id in Levels.available():
		heist.reset_state()  # back to staging: only then can the target change
		heist.set_level(id)
		if id == "training":
			assert_eq(heist.score_line(), 0, "practice: any getaway counts")
		else:
			assert_gt(heist.score_line(), 0, "%s has a score line" % id)
			var total := 0
			for b in heist.get_bags():
				if not b.get("job"):
					total += b.value
			assert_lte(heist.score_line(), total / 3, "%s: reachable (%d of %d)" % [id, heist.score_line(), total])
			print("[score line] %s: $%d of $%d" % [id, heist.score_line(), total])


func test_score_line_is_in_the_brief() -> void:
	var lines: Array[String] = heist.brief()
	var found := false
	for l in lines:
		if I18n.show(l).contains("SCORE LINE"):
			found = true
	assert_true(found, "the crew is told the score line at the van")


func test_decide_winner_needs_the_haul() -> void:
	var w := func(haul: bool, saboteur: int) -> String:
		return HeistScript.decide_winner({"state": S.ESCAPED, "saboteur": saboteur, "escaped_ids": [HOST, A], "haul_ok": haul})
	assert_eq(w.call(true, B), "crew")
	assert_eq(w.call(false, B), "saboteur", "out, but short: the saboteur's win")
	assert_eq(w.call(false, -1), "none", "no saboteur: nobody to beat")


func test_waiting_at_the_van_and_leaving_with_nothing_is_a_saboteur_win() -> void:
	roles.saboteur = B
	_to_assault()
	_p(HOST).global_position = IN_ZONE
	_p(A).global_position = IN_ZONE + Vector3(1, 0, 0)
	_p(B).global_position = IN_ZONE + Vector3(-1, 0, 0)  # everyone waits at the van
	assert_eq(heist.cash, 0)
	watch_signals(heist)
	heist.request_interact("van")
	assert_eq(heist.state, S.ESCAPED, "they did get out...")
	assert_eq(_ended().winner, "saboteur", "...with nothing: the saboteur wins")
	assert_false(_ended().haul_ok)
	assert_string_contains(I18n.show(heist.result_text), "Got away short")


func test_leaving_with_the_job_done_is_a_crew_win() -> void:
	roles.saboteur = B
	_to_assault()
	heist.get_job().done = true
	_p(HOST).global_position = IN_ZONE
	_p(A).global_position = IN_ZONE + Vector3(1, 0, 0)
	watch_signals(heist)
	heist.request_interact("van")
	assert_eq(_ended().winner, "crew")


func test_leaving_with_the_score_line_in_cash_is_a_crew_win() -> void:
	roles.saboteur = B
	heist.raise_alarm("test")
	heist.engine_left = 0.0  # the flooded engine has caught (loud balance)
	heist.cash = heist.score_line()
	_p(HOST).global_position = IN_ZONE
	_p(A).global_position = IN_ZONE + Vector3(1, 0, 0)
	watch_signals(heist)
	heist.request_interact("van")
	assert_eq(_ended().winner, "crew")


func test_leaving_a_dollar_short_is_a_saboteur_win() -> void:
	roles.saboteur = B
	heist.cash = heist.score_line() - 500
	_p(HOST).global_position = IN_ZONE
	_p(A).global_position = IN_ZONE + Vector3(1, 0, 0)
	_p(B).global_position = IN_ZONE + Vector3(-1, 0, 0)
	watch_signals(heist)
	heist.request_interact("van")
	assert_eq(heist.state, S.ESCAPED)
	assert_eq(_ended().winner, "saboteur")


func test_short_getaway_pays_your_cut_but_is_no_win() -> void:
	var ctx := {"state": S.ESCAPED, "cash": 4000, "saboteur": B, "winner": "saboteur",
		"escaped_ids": [HOST], "crew_ids": [HOST, A], "haul_ok": false}
	var r := Progression.payout(HOST, ctx)
	assert_false(r.won, "short of the score: not a win")
	ctx.haul_ok = true
	ctx.winner = "crew"
	assert_true(Progression.payout(HOST, ctx).won)
	assert_true(Progression.payout(B, {"saboteur": B, "winner": "saboteur"}).won, "the saboteur's win pays")


# --- The van's quorum --------------------------------------------------------------------

func test_van_quorum_is_half_rounded_up() -> void:
	assert_eq(HeistScript.van_quorum(1), 1)
	assert_eq(HeistScript.van_quorum(2), 2, "a duo: both (#378)")
	assert_eq(HeistScript.van_quorum(3), 2)
	assert_eq(HeistScript.van_quorum(4), 2)


func test_one_player_cant_drive_off_alone_and_strand_the_crew() -> void:
	roles.saboteur = HOST
	heist.cash = heist.score_line()  # the score made: half the crew aboard will do
	_p(HOST).global_position = IN_ZONE
	var offer: Dictionary = heist.get_interaction("van", HOST)
	assert_true(offer.get("info_only", false), "1 of 3 aboard: the van waits")
	assert_string_contains(offer.prompt, "needs 2")
	heist.request_interact("van")
	assert_eq(heist.state, S.CASING, "nobody left")
	_p(A).global_position = IN_ZONE + Vector3(1, 0, 0)
	assert_false(heist.get_interaction("van", HOST).get("info_only", false), "2 of 3: off you go")


func test_practice_warehouse_keeps_the_old_rules() -> void:
	heist.reset_state()
	heist.set_level("training")
	heist.start_heist()
	heist.cash = 2500
	_p(HOST).global_position = IN_ZONE
	assert_false(heist.get_interaction("van", HOST).get("info_only", false), "no quorum in practice")
	assert_true(heist.haul_ok(), "no score line in practice")


# --- Lever: stall the van ------------------------------------------------------------------

func test_hood_offers_nothing_before_the_alarm() -> void:
	roles.saboteur = HOST
	assert_eq(heist.get_levers().get_interaction("van_hood", HOST), {})


func test_only_the_saboteur_can_stall_the_van() -> void:
	roles.saboteur = HOST
	heist.raise_alarm("test")
	var levers: SaboteurLevers = heist.get_levers()
	assert_string_contains(levers.get_interaction("van_hood", HOST).get("prompt", ""), "spark plug")
	assert_eq(levers.get_interaction("van_hood", A), {}, "crew see nothing to do at the hood")


func test_stall_blocks_the_van_then_wears_off() -> void:
	roles.saboteur = HOST
	_to_assault()
	heist.get_job().done = true  # the score is made: only the stall stops them
	var levers: SaboteurLevers = heist.get_levers()
	_p(HOST).global_position = AT_HOOD
	levers.request_interact("van_hood")
	assert_true(levers.stalled())
	assert_true(levers.stall_used)
	assert_gt(levers.banner_lines().size(), 0, "everyone sees the van stalled")
	_p(HOST).global_position = IN_ZONE
	_p(A).global_position = IN_ZONE + Vector3(1, 0, 0)
	assert_true(heist.get_interaction("van", A).get("info_only", false), "the van won't go")
	heist.request_interact("van")
	assert_eq(heist.state, S.ASSAULT, "still in the building")
	for i in int(SaboteurLevers.STALL_TIME / 0.5) + 1:
		levers._physics_process(0.5)
	assert_false(levers.stalled(), "it wears off")
	assert_false(heist.get_interaction("van", A).get("info_only", false))


func test_stall_works_once_and_crew_can_kick_it_back() -> void:
	roles.saboteur = HOST
	heist.raise_alarm("test")
	var levers: SaboteurLevers = heist.get_levers()
	levers.stall(HOST)
	assert_eq(levers.get_interaction("van_hood", A).get("prompt", ""), "Kick the engine back to life")
	levers.restart(A)
	assert_false(levers.stalled())
	assert_eq(levers.get_interaction("van_hood", HOST), {}, "one spark plug a heist")
	levers.stall(HOST)
	assert_false(levers.stalled())


func test_stall_from_too_far_does_nothing() -> void:
	roles.saboteur = HOST
	heist.raise_alarm("test")
	_p(HOST).global_position = Vector3(0, 0.1, 30)
	heist.get_levers().request_interact("van_hood")
	assert_false(heist.get_levers().stalled())


# --- Lever: call in a tip ---------------------------------------------------------------------

func test_tip_target_is_the_crew_member_furthest_from_the_van() -> void:
	var ps := [{"id": HOST, "pos": Vector3(0, 0, 5)}, {"id": A, "pos": Vector3(0, 0, -30)}, {"id": B, "pos": Vector3(0, 0, -50)}]
	assert_eq(SaboteurLevers.tip_target(ps, Vector3(0, 0, 12), B), A, "never the tipper")
	assert_eq(SaboteurLevers.tip_target([], Vector3.ZERO, B), 0)


func test_tip_during_the_alarm_speeds_up_the_police() -> void:
	roles.saboteur = HOST
	heist.raise_alarm("test")
	heist.time_left = 60.0
	heist.get_levers().tip(HOST)
	assert_eq(heist.time_left, 45.0)
	assert_eq(SaboteurLevers.cut_police_time(12.0), 5.0, "never below the floor")
	assert_eq(SaboteurLevers.cut_police_time(3.0), 3.0, "never adds time")


func test_tip_during_the_assault_sends_the_police_after_someone() -> void:
	roles.saboteur = HOST
	_to_assault()
	_p(A).global_position = Vector3(8, 0.1, -12)
	_p(B).global_position = IN_ZONE
	watch_signals(heist)
	heist.get_levers().tip(HOST)
	assert_eq(heist.get_levers().tipped_id, A, "the one deepest inside")
	assert_eq(heist.get_police().recent_sighting(), _p(A).global_position, "officers head there")
	assert_signal_emitted_with_parameters(heist, "heist_event", ["tip_off", {"by": HOST, "on": A}])
	assert_gt(heist.get_levers().banner_lines().size(), 0, "the crew hears about it")


func test_tips_are_limited_and_saboteur_only() -> void:
	roles.saboteur = HOST
	heist.raise_alarm("test")
	var levers: SaboteurLevers = heist.get_levers()
	assert_false(levers.can_tip(A), "crew can't")
	assert_true(levers.can_tip(HOST))
	levers.tip(HOST)
	assert_false(levers.can_tip(HOST), "cooldown")
	levers._physics_process(SaboteurLevers.TIP_COOLDOWN + 0.1)
	levers.tip(HOST)
	assert_eq(levers.tips_used, SaboteurLevers.TIPS_MAX)
	levers._physics_process(SaboteurLevers.TIP_COOLDOWN + 0.1)
	assert_false(levers.can_tip(HOST), "out of tips")


func test_no_tip_before_the_alarm() -> void:
	roles.saboteur = HOST
	assert_false(heist.get_levers().can_tip(HOST))


func test_pay_phone_offers_the_tip_only_to_the_saboteur_and_a_cut_line_kills_it() -> void:
	roles.saboteur = HOST
	heist.raise_alarm("test")
	var phone = heist.get_pay_phone()
	assert_not_null(phone, "the bank has a pay phone")
	assert_eq(phone.get_interaction(phone.interact_id, HOST).get("prompt", ""), "Call in a tip on the crew")
	assert_ne(phone.get_interaction(phone.interact_id, A).get("prompt", ""), "Call in a tip on the crew")
	heist.time_left = 60.0
	phone._use(HOST)
	assert_eq(heist.time_left, 45.0, "the call went through")
	assert_false(phone.open, "the line stays connected")
	phone.open = true  # someone cut the line
	phone.how = "cut"
	assert_eq(phone.get_interaction(phone.interact_id, HOST).get("prompt", ""), "Splice the line",
		"a cut line: no more tips, only the repair anyone can do (#512)")


func test_play_again_resets_the_levers() -> void:
	roles.saboteur = HOST
	heist.raise_alarm("test")
	heist.get_levers().stall(HOST)
	heist.get_levers().tip(HOST)
	heist.reset_state()
	var levers: SaboteurLevers = heist.get_levers()
	assert_false(levers.stalled())
	assert_false(levers.stall_used)
	assert_eq(levers.tips_used, 0)


# --- Doubt: maybe no saboteur -------------------------------------------------------------------

func _rng(seed_value: int) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	return rng


func test_three_plus_players_sometimes_have_no_saboteur() -> void:
	var crew: Array[int] = [1, 1001, 1002, 1003]
	var none := 0
	for s in 2000:
		if Objectives.deal(crew, _rng(s)).saboteur == -1:
			none += 1
	assert_almost_eq(none / 2000.0, Objectives.NO_SABOTEUR_CHANCE, 0.03, "about one heist in five")


func test_no_saboteur_deal_gives_everyone_an_objective() -> void:
	var crew: Array[int] = [1, 1001, 1002]
	var d := Objectives.deal(crew, _rng(7), [], 1.0)
	assert_eq(d.saboteur, -1)
	assert_eq(d.objectives.size(), 3)


func test_doubt_is_seeded() -> void:
	var crew: Array[int] = [1, 1001, 1002, 1003]
	for s in 50:
		assert_eq(Objectives.deal(crew, _rng(s)), Objectives.deal(crew, _rng(s)))


func test_forced_saboteur_overrides_the_doubt() -> void:
	var crew: Array[int] = [1, 1001, 1002, 1003]
	for s in 200:
		assert_eq(Roles.deal_with(crew, 1002, _rng(s)).saboteur, 1002, "--saboteur=1002, seed %d" % s)
		assert_eq(Roles.deal_with(crew, -1, _rng(s)).saboteur, -1, "--saboteur=none, seed %d" % s)
		var forced := Roles.deal_with(crew, 1002, _rng(s))
		assert_eq(forced.objectives.size(), 3, "everyone else has an objective, seed %d" % s)


func test_own_role_is_remembered_then_forgotten_at_the_reveal() -> void:
	var r := Roles.new()
	add_child_autofree(r)
	r._receive_role({"role": "saboteur", "objective_id": "", "task_lines": PackedStringArray()})
	assert_eq(r.my_role, "saboteur")
	r.reveal_received.emit({})
	assert_eq(r.my_role, "")


func test_saboteur_cant_drive_the_crew_off_short() -> void:
	# The reviewer's exploit: one crew member in the zone with the saboteur, the
	# haul short, the saboteur holds E. A short exit needs everyone aboard.
	roles.saboteur = HOST
	heist.cash = 2500
	_p(HOST).global_position = IN_ZONE
	_p(A).global_position = IN_ZONE + Vector3(1, 0, 0)
	var offer: Dictionary = heist.get_interaction("van", HOST)
	assert_true(offer.get("info_only", false), "2 of 3 aboard and short: the van waits")
	assert_string_contains(offer.prompt, "SHORT")
	heist.request_interact("van")
	assert_eq(heist.state, S.CASING, "nobody left")
	_to_assault()
	heist.request_interact("van")
	assert_eq(heist.state, S.ASSAULT, "not during the assault either")
	_p(B).global_position = IN_ZONE + Vector3(-1, 0, 0)
	assert_false(heist.get_interaction("van", HOST).get("info_only", false), "all aboard: they may cut their losses")


func test_a_held_player_cant_veto_the_van() -> void:
	roles.saboteur = B
	heist.cash = heist.score_line()
	_p(HOST).global_position = IN_ZONE
	restraints.held = [A]  # the saboteur grabbed A far from the van
	assert_false(heist.get_interaction("van", HOST).get("info_only", false), "1 of the 2 who can move is enough")


func test_tied_up_saboteur_cant_block_a_short_exit() -> void:
	roles.saboteur = B
	heist.cash = 2500
	restraints.tied = [B]
	_p(HOST).global_position = IN_ZONE
	_p(A).global_position = IN_ZONE + Vector3(1, 0, 0)
	assert_false(heist.get_interaction("van", HOST).get("info_only", false))


func test_van_need() -> void:
	assert_eq(HeistScript.van_need(3, true), 2)
	assert_eq(HeistScript.van_need(3, false), 3)
	assert_eq(HeistScript.van_need(1, false), 1)
	assert_eq(HeistScript.van_need(0, false), 1)


func test_saboteur_on_cooldown_never_cuts_the_line_by_mistake() -> void:
	roles.saboteur = HOST
	heist.raise_alarm("test")
	var phone = heist.get_pay_phone()
	heist.get_levers().tip(HOST)
	var offer: Dictionary = phone.get_interaction(phone.interact_id, HOST)
	assert_true(offer.get("info_only", false), "the next tip isn't ready: nothing to hold")
	phone._use(HOST)
	assert_false(phone.open, "the line wasn't ripped out")
	assert_eq(heist.get_levers().tips_used, 1)


func test_score_line_is_zero_outside_real_heists() -> void:
	var before: int = heist.score_line()
	assert_gt(before, 0)
	heist.level_id = "training"
	assert_eq(heist.score_line(), 0)
