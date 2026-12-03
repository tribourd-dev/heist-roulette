extends GutTest
## Payouts, XP and rank (#77), against the progression spec.

const ESCAPED := 3
const FAILED := 4
const A := 11
const B := 22
const C := 33
const S := 44  # saboteur


func _ctx(over := {}) -> Dictionary:
	var c := {"state": ESCAPED, "cash": 12000, "saboteur": S, "winner": "crew",
		"escaped_ids": [A, B, C, S], "crew_ids": [A, B, C], "objective_id": "", "objective_done": false}
	c.merge(over, true)
	return c


func _line(result: Dictionary, prefix: String) -> int:
	for l in result.lines:
		if String(l[0]).begins_with(prefix):
			return l[1]
	return 0


func test_a_bust_pays_a_consolation_not_a_job_done() -> void:
	var r := Progression.payout(A, _ctx({"state": 4}))  # heist.gd State.FAILED
	assert_eq(_line(r, "Consolation"), 500)
	assert_eq(_line(r, "Heist finished"), 0, "no 'heist finished' after a bust")


func test_crew_split_the_take() -> void:
	var r := Progression.payout(A, _ctx())
	assert_eq(_line(r, "Your cut"), 4000)
	assert_eq(_line(r, "Heist finished"), 500)
	assert_eq(r.total, 4500)
	assert_true(r.won)


func test_left_behind_gets_half() -> void:
	var r := Progression.payout(B, _ctx({"escaped_ids": [A, S]}))
	assert_eq(_line(r, "Your cut (left behind"), 2000)
	assert_false(r.won)


func test_rounds_down_to_ten() -> void:
	var r := Progression.payout(A, _ctx({"cash": 10001}))
	assert_eq(_line(r, "Your cut"), 3330)


func test_failed_heist_pays_no_take() -> void:
	var r := Progression.payout(A, _ctx({"state": FAILED, "winner": "saboteur", "escaped_ids": []}))
	assert_eq(_line(r, "Your cut"), 0)
	assert_eq(r.total, Progression.JOB_DONE)


func test_objective_pays_whatever_the_outcome() -> void:
	var r := Progression.payout(A, _ctx({"state": FAILED, "objective_id": "ghost", "objective_done": true}))
	assert_eq(_line(r, "Objective"), Objectives.get_def("ghost").payout)
	r = Progression.payout(A, _ctx({"objective_id": "ghost", "objective_done": false}))
	assert_eq(_line(r, "Objective"), 0)


func test_saboteur_fixed_pay() -> void:
	var win := Progression.payout(S, _ctx({"state": FAILED, "winner": "saboteur"}))
	assert_eq(_line(win, "Saboteur win"), Progression.SABOTEUR_WIN)
	assert_true(win.won)
	var loss := Progression.payout(S, _ctx())
	assert_eq(_line(loss, "Saboteur loss"), Progression.SABOTEUR_LOSS)
	assert_eq(_line(loss, "Your cut"), 0, "the saboteur never gets the crew's take")
	assert_false(loss.won)


func test_solo_heist_without_saboteur() -> void:
	var r := Progression.payout(A, _ctx({"saboteur": -1, "winner": "none", "crew_ids": [A], "escaped_ids": [A], "cash": 7500}))
	assert_eq(_line(r, "Your cut"), 7500)
	assert_eq(r.total, 8000)


func test_cap() -> void:
	var r := Progression.payout(A, _ctx({"cash": 200000, "crew_ids": [A]}))
	assert_eq(r.total, Progression.MAX_PAYOUT)


func test_xp() -> void:
	assert_eq(Progression.xp_for(4500, true), 450 + 100 + 150)
	assert_eq(Progression.xp_for(500, false), 50 + 100)


func test_rank_curve_matches_spec() -> void:
	assert_eq(Progression.xp_for_rank(1), 0)
	assert_eq(Progression.xp_for_rank(2), 1500)
	assert_almost_eq(Progression.xp_for_rank(10), 19900, 100)
	assert_almost_eq(Progression.xp_for_rank(25), 86250, 100)
	assert_almost_eq(Progression.xp_for_rank(50), 261600, 300)
	assert_eq(Progression.rank_for(0), 1)
	assert_eq(Progression.rank_for(1499), 1)
	assert_eq(Progression.rank_for(1500), 2)
	assert_eq(Progression.rank_for(10_000_000), Progression.MAX_RANK)
	assert_between(Progression.rank_progress(750), 0.49, 0.51)


func test_economy_sheet_hours() -> void:
	# A player on the spec's assumptions: 5 heists an hour, ~$5k payout, wins half.
	var xp := 0
	var hours_to := {}
	var heists := 0
	while Progression.rank_for(xp) < Progression.MAX_RANK and heists < 2000:
		heists += 1
		xp += Progression.xp_for(5000, heists % 2 == 0)
		var r := Progression.rank_for(xp)
		if r in [10, 25, 50] and not hours_to.has(r):
			hours_to[r] = heists / 5.0
	# Spec targets (±30%): rank 10 ~6 h, rank 25 ~25 h, rank 50 ~75 h.
	assert_between(hours_to[10], 6 * 0.7, 6 * 1.3)
	assert_between(hours_to[25], 25 * 0.7, 25 * 1.3)
	assert_between(hours_to[50], 75 * 0.7, 75 * 1.3)


# --- Profile and the summary -------------------------------------------------------------

func test_profile_applies_a_heist() -> void:
	var P = preload("res://scripts/autoload/profile.gd")
	var prof = P.new()
	prof.path = "user://test_payout_profile_%d.json" % randi()
	add_child_autofree(prof)
	prof.data = P.fresh()
	prof.data.xp = 1400
	var result := Progression.payout(A, _ctx({"objective_id": "ghost", "objective_done": true}))
	var s: Dictionary = prof.apply_heist(result)
	assert_eq(prof.data.cash, result.total)
	assert_eq(prof.data.xp, 1400 + result.xp)
	assert_eq(prof.data.stats.heists, 1)
	assert_eq(prof.data.stats.escapes, 1)
	assert_eq(prof.data.stats.objectives_done, 1)
	assert_eq(s.rank_before, 1)
	assert_eq(s.rank_after, Progression.rank_for(prof.data.xp))
	DirAccess.remove_absolute(prof.path)


func test_profile_rejects_absurd_payouts() -> void:
	var P = preload("res://scripts/autoload/profile.gd")
	var prof = P.new()
	prof.path = "user://test_payout_profile_%d.json" % randi()
	add_child_autofree(prof)
	prof.data = P.fresh()
	prof.apply_heist({"total": 99999999, "xp": 99999999, "lines": []})
	assert_eq(prof.data.cash, Progression.MAX_ANY_PAYOUT, "a bad host can't hand out more than the highest cap any level has")
	prof.apply_heist({"total": 99999999, "xp": 99999999, "lines": []}, Progression.MAX_PAYOUT)
	assert_eq(prof.data.cash, Progression.MAX_ANY_PAYOUT + Progression.MAX_PAYOUT, "on a small map, its own cap (QA, gb-grand)")
	DirAccess.remove_absolute(prof.path)


func test_summary_lines() -> void:
	var RS = preload("res://scripts/ui/results_screen.gd")
	var lines: PackedStringArray = RS.format_payout({"lines": [["Your cut of the take", 4000], ["Job done", 500]],
		"total": 4500, "xp": 700, "rank_before": 1, "rank_after": 2, "xp_total": 2100, "cash_total": 9000})
	assert_eq(lines[0], "YOUR PAYOUT")
	assert_eq(lines[1], "Your cut of the take   +$4,000")
	assert_string_contains("\n".join(lines), "Total: $4,500")
	assert_string_contains("\n".join(lines), "RANK UP → 2!")
	assert_string_contains("\n".join(lines), "Bank: $9,000")


func test_payout_context_from_a_finished_heist() -> void:
	var heist = preload("res://scripts/gameplay/heist.gd").new()
	add_child_autofree(heist)
	var players := Node3D.new()
	add_child_autofree(players)
	heist.players_root = players
	for id in [A, B, S]:
		var n := Node3D.new()
		n.name = str(id)
		players.add_child(n)
	heist.cash = 9000
	heist.heist_seconds = 600.0  # a full-length heist: no pro rata (test_loud_balance.gd)
	var ctx := Roles.payout_context(A, {"state": ESCAPED, "escaped_ids": PackedInt32Array([A, S])},
		{"saboteur": S, "winner": "crew", "objectives": {A: "ghost"}, "completed": {A: true}}, heist)
	assert_eq(ctx.crew_ids, [A, B])
	assert_eq(ctx.cash, 9000)
	assert_eq(ctx.objective_id, "ghost")
	assert_true(ctx.objective_done)
	assert_true(ctx.job_exists, "the bank has a job (#227)")
	assert_false(ctx.job_done)
	# + the quiet job (no alarm rang): a quarter of the halved cut (loud balance)
	assert_eq(Progression.payout(A, ctx).total, 4500 / 2 + 560 + Objectives.get_def("ghost").payout + 500, "the job wasn't done: half the take")


# --- The job (#227) ---

func test_job_done_pays_bonus_to_escapees() -> void:
	var r := Progression.payout(A, _ctx({"job_exists": true, "job_done": true, "job_name": "The tiara"}))
	assert_eq(_line(r, "The job"), Progression.JOB_BONUS, "escaped: the bonus")
	assert_eq(_line(r, "Your cut"), 4000, "the full take")
	var hard := Progression.payout(A, _ctx({"job_exists": true, "job_done": true, "payout_mult": 1.5}))
	assert_eq(_line(hard, "The job"), int(Progression.JOB_BONUS * 1.5))
	var left := Progression.payout(A, _ctx({"job_exists": true, "job_done": true, "escaped_ids": [B, C]}))
	assert_eq(_line(left, "The job"), 0, "left behind: no bonus")


func test_job_missed_halves_the_take() -> void:
	var r := Progression.payout(A, _ctx({"cash": 10000, "crew_ids": [A, B], "escaped_ids": [A, B], "job_exists": true, "job_done": false}))
	assert_eq(_line(r, "Your cut (the job wasn't done: half)"), 2500)


func test_missed_and_left_behind_multiply() -> void:
	var r := Progression.payout(A, _ctx({"cash": 12000, "escaped_ids": [B, C], "job_exists": true, "job_done": false}))
	assert_eq(_line(r, "Your cut"), 1000, "a quarter of the 4000 share")


func test_no_job_no_change() -> void:
	var with := Progression.payout(A, _ctx({"job_exists": false}))
	var without := Progression.payout(A, _ctx())
	assert_eq(with.lines, without.lines)


func test_heist_finished_label() -> void:
	var r := Progression.payout(A, _ctx())
	assert_eq(_line(r, "Heist finished"), Progression.JOB_DONE)
	assert_eq(_line(r, "Job done"), 0, "renamed: not confused with the job (#227)")


func test_failed_heist_with_job_done_pays_like_failed() -> void:
	var failed := Progression.payout(A, _ctx({"state": FAILED}))
	var failed_job := Progression.payout(A, _ctx({"state": FAILED, "job_exists": true, "job_done": true}))
	assert_eq(failed_job.lines, failed.lines, "no take, no bonus")


func test_saboteur_payout_unchanged_by_the_job() -> void:
	assert_eq(Progression.payout(S, _ctx({"job_exists": true, "job_done": false})).lines, Progression.payout(S, _ctx()).lines)
