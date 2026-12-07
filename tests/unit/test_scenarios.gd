extends GutTest
## The Phase 3 test harness: scenario list, report helpers, debug overlay state.

const HeistScript := preload("res://scripts/gameplay/heist.gd")


func test_scenarios_are_listed_with_timeouts() -> void:
	for n in ["new_game", "movement", "pause_settings", "crowd_read", "npc_life", "bank_stealth", "jewelry_heist", "loud_fail", "random_input", "level_soak"]:
		assert_true(Scenarios.has(n), n)
		assert_gt(Scenarios.timeout_of(n), 0.0, n)
	assert_false(Scenarios.has("nope"))


func test_every_scenario_has_a_body() -> void:
	var src: String = load("res://scripts/dev/scenarios.gd").source_code
	var grand: String = load("res://scripts/dev/grand_scenarios.gd").source_code  # the Head Office's (stage 6)
	for n in Scenarios.names():
		if GrandScenarios.DEFS.has(n):
			assert_string_contains(grand, '"%s":\n\t\t\tawait _' % n, "match arm for " + n)
			continue
		if HSScenarios.DEFS.has(n):  # the High Street Branch's (#863)
			var hs: String = load("res://scripts/dev/hs_scenarios.gd").source_code
			assert_string_contains(hs, '"%s":\n\t\t\tawait _' % n, "match arm for " + n)
			continue
		assert_string_contains(src,'"%s":\n\t\t\tawait _' % n, "match arm for " + n)


func test_the_head_office_scenarios_are_listed() -> void:
	for n in ["grand_quiet", "grand_loud", "grand_solo"]:
		assert_true(Scenarios.has(n), n)
		assert_gt(Scenarios.timeout_of(n), 0.0, n)
		assert_has(Scenarios.names(), n)


func test_status_of() -> void:
	var ok := {"pass": true}
	var bad := {"pass": false}
	assert_eq(ScenarioRunner.status_of([], []), "unverified")
	assert_eq(ScenarioRunner.status_of([ok], []), "pass")
	assert_eq(ScenarioRunner.status_of([ok, bad], []), "fail")
	assert_eq(ScenarioRunner.status_of([ok], ["boom"]), "fail", "an engine error fails a passing run")


func test_look_inverts_settings_look_delta() -> void:
	# look() turns (yaw, pitch) into mouse counts; look_delta must turn them back.
	for invert in [false, true]:
		var yaw := 0.3
		var pitch := -0.2
		var sens := 1.7
		var scale := Settings.BASE_MOUSE * sens
		var rel := Vector2(-yaw / scale, -pitch / scale)
		if invert:
			rel.y = -rel.y
		var back := Settings.look_delta(rel, sens, invert)
		assert_almost_eq(back.x, yaw, 0.0001)
		assert_almost_eq(back.y, pitch, 0.0001)


func test_perf_summary() -> void:
	assert_eq(ScenarioRunner.perf_summary([]), {"frames": 0})
	var s := ScenarioRunner.perf_summary([10.0, 20.0, 30.0, 40.0])
	assert_eq(s.frames, 4)
	assert_almost_eq(s.avg_ms, 25.0, 0.01)
	assert_almost_eq(s.worst_ms, 40.0, 0.01)
	assert_true(s.p95_ms >= 30.0 and s.p95_ms <= 40.0)


func test_commit_id_is_hex_or_empty() -> void:
	var c := ScenarioRunner.commit_id()
	assert_true(c == "" or c.is_valid_hex_number(), "got '%s'" % c)


func _bank_guard() -> Node3D:
	var h: Node = HeistScript.new()
	add_child_autofree(h)
	h.players_root = Node3D.new()
	add_child_autofree(h.players_root)
	h.reset_state()
	for g in h.get_guards():
		g.process_mode = Node.PROCESS_MODE_DISABLED
	return h.get_guards()[0]


func test_overlay_state_names() -> void:
	var g := _bank_guard()
	assert_eq(DebugOverlay.state_of(g), "PATROL")
	g.suspicion = 0.4
	assert_eq(DebugOverlay.state_of(g), "SUSPICIOUS")
	g.alerted = true
	assert_eq(DebugOverlay.state_of(g), "CHASE")
	g.tied = true
	assert_eq(DebugOverlay.state_of(g), "TIED")


func test_overlay_lines_without_and_with_a_heist() -> void:
	var o := DebugOverlay.install(self, null, false)
	assert_true(o.lines().size() >= 2, "engine lines without a heist")
	var h: Node = HeistScript.new()
	add_child_autofree(h)
	o.heist = h
	var text := "\n".join(o.lines())
	assert_string_contains(text, "heist STAGING")
	assert_string_contains(text, "NPCs")
	o.queue_free()


func test_overlay_flags_a_stuck_npc() -> void:
	var o := DebugOverlay.install(self, null, false)
	var g := _bank_guard()
	o._last_pos[g] = [g.global_position, DebugOverlay.STUCK_TIME + 0.1]
	assert_true(o.is_stuck(g))
	o._last_pos[g] = [g.global_position, 0.5]
	assert_false(o.is_stuck(g))
	o.queue_free()


## #344: the jewellers' "pocket money" check is the payout rule, not a fixed $1,000
## that a slow run or another layout's longer heist went past.
func test_pocket_money_cap_bounds_a_lone_short_escape() -> void:
	var scen = Scenarios
	for cash: int in [370, 2480, 5900]:
		for secs: float in [21.3, 60.0, 111.2, 300.0]:
			for mult: float in [0.75, 1.0, 1.5]:  # the difficulty tiers' payout
				for missed: bool in [true, false]:  # the job missed, or no job at all
					var ctx := {"state": Progression.STATE_ESCAPED, "cash": cash, "escaped_ids": [1],
						"crew_ids": [1], "job_exists": missed, "job_done": false, "haul_ok": false,
						"heist_seconds": secs, "payout_mult": mult}
					var got: int = scen.cut_and_finish(Progression.payout(1, ctx).lines)
					var most: int = scen.pocket_money_cap(cash, secs, mult, missed)
					var why := "$%d, %.0f s, x%.2f, missed %s" % [cash, secs, mult, missed]
					assert_lte(got, most, why)
					assert_gt(got, most - 2 * Progression.ROUND_TO, "tight: only rounding apart (%s)" % why)
	assert_eq(scen.pocket_money_cap(4000, 21.3), 1000 + 88, "a quarter of the cash plus the pro-rated finish")
	assert_gt(scen.pocket_money_cap(4000, 111.2), 1000, "a long run may pass $1,000 and still be pocket money")


## The secret objective's line is a bonus of its own, not the cut (review of #344).
func test_cut_and_finish_leaves_the_objective_out() -> void:
	var ctx := {"state": Progression.STATE_ESCAPED, "cash": 2000, "escaped_ids": [1], "crew_ids": [1],
		"job_exists": true, "job_done": false, "haul_ok": false, "heist_seconds": 110.0,
		"objective_id": "case_smasher", "objective_done": true}
	var p := Progression.payout(1, ctx)
	assert_gt(p.total, Scenarios.cut_and_finish(p.lines), "the objective paid on top")
	assert_lte(Scenarios.cut_and_finish(p.lines), Scenarios.pocket_money_cap(2000, 110.0))
