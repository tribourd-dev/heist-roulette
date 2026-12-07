extends GutTest
## Loud balance (docs/DECISIONS.md 2026-11-30): chases that can catch a walker
## but not a sprinter, a van whose engine floods when the alarm rings, and
## payouts that favour quiet, full-length heists over a 25 s smash-and-grab.
## Uses the real bank with stand-in Roles and Restraints, like
## test_saboteur_win_plan.

const HeistScript := preload("res://scripts/gameplay/heist.gd")
const GuardScript := preload("res://scripts/gameplay/guard.gd")
const PlayerScript := preload("res://scripts/gameplay/player.gd")
const S := HeistScript.State
const HOST := 1
const IN_ZONE := Vector3(0, 0.1, 5.5)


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
	func _ready() -> void:
		add_to_group("restraints")

	func clear_all() -> void:
		pass

	func is_held(_id: int) -> bool:
		return false

	func is_tied(_id: int) -> bool:
		return false


var heist
var roles: FakeRoles
var players: Node3D


func before_each() -> void:
	roles = FakeRoles.new()
	add_child_autofree(roles)
	add_child_autofree(FakeRestraints.new())
	heist = HeistScript.new()
	add_child_autofree(heist)
	players = Node3D.new()
	add_child_autofree(players)
	heist.players_root = players
	var p := FakePlayer.new()
	p.name = str(HOST)
	players.add_child(p)
	p.position = IN_ZONE
	heist.reset_state()
	heist.start_heist()
	heist.crew_size = 4  # the base tuning: a full crew (CrewScale, #377)
	for g in heist._guards:
		g.process_mode = Node.PROCESS_MODE_DISABLED
	for c in heist.get_civilians():
		c.process_mode = Node.PROCESS_MODE_DISABLED


func _tick(seconds: float) -> void:
	var left := seconds
	while left > 0.0:
		heist._physics_process(minf(0.1, left))
		left -= 0.1


# --- Chase speeds ---------------------------------------------------------------------

func test_an_unreachable_goal_gets_a_reachable_stand_in() -> void:
	# gb-grand's full test: a player on the roof sign's ledge made every chasing
	# guard ask for an unreachable path every frame (an engine error each).
	var path := PackedVector3Array([Vector3.ZERO, Vector3(5, 0, 0)])
	var goal := Vector3(5, 11, 3)
	var here := Vector3(1, 0, 1)
	assert_eq(GuardScript.reach_proxy(path, false, Vector3(5, 0, 0), goal, here, true), Vector3(5, 0, 0), "the path's end, for a while")
	assert_eq(GuardScript.reach_proxy(path, true, Vector3(5, 0, 0), goal, here, true), Vector3.INF, "reachable: the goal itself")
	assert_eq(GuardScript.reach_proxy(path, false, Vector3(5, 0.4, 0), Vector3(5, 0, 0.3), here, true), Vector3.INF, "a few decimetres off counts as there")
	assert_eq(GuardScript.reach_proxy(PackedVector3Array(), false, Vector3.ZERO, goal, here, true), here, "no way at all: stop asking, never the origin")
	assert_eq(GuardScript.reach_proxy(PackedVector3Array(), false, Vector3.ZERO, goal, here, false), Vector3.INF, "a map still syncing: nothing")


func test_chase_speeds_are_pinned() -> void:
	assert_eq(GuardScript.CHASE_SPEED, 5.4, "a jog: 1.2x a walk")
	assert_eq(GuardScript.HUNT_SPEED, 4.0, "the old chase speed, now only out of sight")


func test_a_chase_in_sight_catches_a_walker_and_a_carrier_but_not_a_sprinter() -> void:
	var jog := GuardScript.chase_speed(true)
	assert_gt(jog, PlayerScript.WALK_SPEED, "a walking player gets caught")
	assert_gt(jog, PlayerScript.CARRY_SPEED, "so does one carrying a heavy bag")
	assert_gt(jog, Perks.PACK_MULE_SPEED, "Pack mule doesn't outrun it either")
	assert_lt(jog, PlayerScript.SPRINT_SPEED - 1.0, "a sprint pulls away by over 1 m/s")


func test_breaking_line_of_sight_lets_even_a_walker_pull_away() -> void:
	assert_lt(GuardScript.chase_speed(false), PlayerScript.WALK_SPEED)


func test_patrol_and_search_speeds_are_unchanged() -> void:
	assert_eq(GuardScript.WALK_SPEED, 2.2)
	assert_eq(GuardScript.INVESTIGATE_SPEED, 3.0)


## The decoy trick (qa review): a crewmate nearer the guard but behind the
## closed office door must not pull him off the looter in plain view, and the
## looter in view gets the jog.
func test_the_chase_jogs_after_who_he_can_see_not_who_is_nearest() -> void:
	var looter := FakePlayer.new()
	looter.name = "202"
	players.add_child(looter)
	var g: Node3D = null
	for gg in heist.get_guards():
		if gg.name == "GuardHall":
			g = gg
	g.process_mode = Node.PROCESS_MODE_INHERIT  # back in the physics space for move_and_slide...
	g.set_physics_process(false)  # ...but driven only by this test
	g.global_position = Vector3(-8, 0, -7.5)
	_p(HOST).global_position = Vector3(-8, 0.1, -12.5)  # 5 m, behind the shut office door
	looter.global_position = Vector3(-8, 0.1, -0.5)  # 7 m, across the open hall
	await wait_physics_frames(2)
	assert_false(g._can_track(_p(HOST)), "the door hides the nearer one")
	assert_true(g._can_track(looter), "the looter is in plain view")
	heist.raise_alarm("test")
	g._chase(0.02, heist.get_catchable_players())
	assert_eq(g._sight_target, looter, "after the one he can see")
	assert_almost_eq(Vector2(g.velocity.x, g.velocity.z).length(), GuardScript.CHASE_SPEED, 0.05, "at a jog")
	looter.global_position = Vector3(-30, 0.1, 40)  # gone round the corner, far off
	g._sight_left = 0.0
	g._chase(0.02, heist.get_catchable_players())
	assert_null(g._sight_target, "nobody in sight")
	assert_almost_eq(Vector2(g.velocity.x, g.velocity.z).length(), GuardScript.HUNT_SPEED, 0.05, "a hunting walk")


## An easier bank (K5, #874): the alarm's reaction delay grows with distance,
## is short up close and capped far away.
func test_alarm_delay_grows_with_distance() -> void:
	assert_eq(GuardScript.alarm_delay(0.0), GuardScript.ALARM_DELAY_BASE)
	assert_almost_eq(GuardScript.alarm_delay(10.0), 2.5, 0.001)
	assert_lt(GuardScript.alarm_delay(5.0), GuardScript.alarm_delay(15.0), "the nearer guard comes first")
	assert_eq(GuardScript.alarm_delay(100.0), GuardScript.ALARM_DELAY_MAX, "capped")
	assert_eq(GuardScript.alarm_delay(INF), GuardScript.ALARM_DELAY_MAX, "nobody to go for")


## A guard who can't see anyone stands and takes the alarm in, then hunts; one
## who sees someone jogs after them at once.
func test_a_guard_waits_out_of_sight_but_not_in_sight() -> void:
	var g: Node3D = null
	for gg in heist.get_guards():
		if gg.name == "GuardHall":
			g = gg
	g.process_mode = Node.PROCESS_MODE_INHERIT
	g.set_physics_process(false)
	g.global_position = Vector3(-8, 0, -7.5)
	_p(HOST).global_position = Vector3(-8, 0.1, -12.5)  # 5 m, behind the shut office door
	await wait_physics_frames(2)
	assert_false(g._can_track(_p(HOST)))
	heist.raise_alarm("test")
	g._physics_process(0.02)  # the alarm's first step sets the wait
	assert_true(g.alerted)
	assert_almost_eq(g.alarm_wait, GuardScript.alarm_delay(5.0) - 0.02, 0.05, "about 1.5 s for 5 m")
	g._chase(0.5, heist.get_catchable_players())
	assert_eq(Vector2(g.velocity.x, g.velocity.z).length(), 0.0, "standing while he takes it in")
	g._hear_alarm(2.0)  # counted down every step of the alarm, whatever he's doing
	assert_eq(g.alarm_wait, 0.0)
	g._chase(0.02, heist.get_catchable_players())
	assert_almost_eq(Vector2(g.velocity.x, g.velocity.z).length(), GuardScript.HUNT_SPEED, 0.05, "then hunts")
	# In sight: no wait at all.
	g.alarm_wait = 3.0
	_p(HOST).global_position = Vector3(-8, 0.1, -0.5)  # across the open hall
	g._sight_left = 0.0
	await wait_physics_frames(2)
	g._chase(0.02, heist.get_catchable_players())
	assert_eq(g.alarm_wait, 0.0, "seeing someone ends the wait")
	assert_almost_eq(Vector2(g.velocity.x, g.velocity.z).length(), GuardScript.CHASE_SPEED, 0.05, "at a jog")
	g.reset()
	assert_eq(g.alarm_wait, 0.0, "reset clears it")


## QA (#874): one wait per alarm. Getting up during it (out cold, tied,
## tased) brings no new wait, and a new alarm brings a fresh one.
func test_one_wait_per_alarm() -> void:
	var g: Node3D = heist.get_guards()[0]
	_p(HOST).global_position = g.global_position + Vector3(20, 0, 0)
	heist.raise_alarm("test")
	g._hear_alarm(0.02)
	assert_almost_eq(g.alarm_wait, GuardScript.alarm_delay(20.0), 0.5, "set on the alarm's first step")
	g._hear_alarm(10.0)
	assert_eq(g.alarm_wait, 0.0, "waited out")
	g.alerted = false  # what being out cold does to him each step
	g._hear_alarm(0.02)
	assert_eq(g.alarm_wait, 0.0, "up again: no new wait")
	heist.cancel_alarm()
	g._hear_alarm(0.02)
	heist.raise_alarm("test")
	g._hear_alarm(0.02)
	assert_gt(g.alarm_wait, 0.0, "a new alarm: a new wait")


## QA (#874): Hard is unchanged, so no wait there.
func test_no_alarm_wait_on_hard() -> void:
	assert_eq(Difficulty.value("hard", "alarm_delay"), 0.0)
	assert_eq(Difficulty.value("normal", "alarm_delay"), 1.0)
	heist.difficulty = "hard"
	var g: Node3D = heist.get_guards()[0]
	_p(HOST).global_position = g.global_position + Vector3(20, 0, 0)
	heist.raise_alarm("test")
	g._hear_alarm(0.02)
	assert_eq(g.alarm_wait, 0.0)


func _p(id: int) -> Node3D:
	return players.get_node(str(id))


func test_a_sprinter_gets_out_of_tracking_range_in_seconds() -> void:
	# From catch range to TRACK_RANGE (where he drops to a hunt) in the open.
	var secs := (GuardScript.TRACK_RANGE - GuardScript.CATCH_RANGE) / (PlayerScript.SPRINT_SPEED - GuardScript.CHASE_SPEED)
	assert_lt(secs, 12.0, "about 10.5 s of open-ground sprinting, less round a corner")


# --- The flooded engine -----------------------------------------------------------------

func test_engine_warmup_is_pinned() -> void:
	assert_eq(HeistScript.ENGINE_WARMUP, 5.0)
	assert_eq(HeistScript.VAN_ALARM_TIME, 0.75, "K10: once it runs, the hold stays short")


func test_the_alarm_floods_the_engine_then_the_van_leaves_on_a_short_hold() -> void:
	heist.cash = 2000  # a smash-and-grab: short of the score
	heist.raise_alarm("test")
	assert_eq(heist.engine_left, HeistScript.ENGINE_WARMUP)
	var info: Dictionary = heist.get_interaction("van", HOST)
	assert_true(info.get("info_only", false), "can't leave yet")
	assert_string_contains(info.prompt, "flooded")
	var banner := "\n".join(heist.banner_extras(HOST))
	assert_string_contains(banner, "flooded the engine", "everyone is told why")
	_tick(HeistScript.ENGINE_WARMUP + 0.05)
	assert_eq(heist.engine_left, 0.0)
	info = heist.get_interaction("van", HOST)
	assert_false(info.get("info_only", false))
	assert_eq(info.time, HeistScript.VAN_ALARM_TIME)
	assert_false("\n".join(heist.banner_extras(HOST)).contains("flooded"), "the banner goes")


func test_no_flood_for_a_crew_already_leaving_with_the_score() -> void:
	heist.cash = heist.score_line()  # and the host stands in the green zone (IN_ZONE)
	heist.raise_alarm("spotted as they climb in")
	assert_eq(heist.engine_left, 0.0, "an honest getaway isn't stranded")
	assert_eq(heist.get_interaction("van", HOST).time, HeistScript.VAN_ALARM_TIME)


func test_the_flood_still_hits_a_crew_with_the_score_away_from_the_van() -> void:
	heist.cash = heist.score_line()
	_p(HOST).global_position = Vector3(0, 0.1, -10)
	heist.raise_alarm("test")
	assert_eq(heist.engine_left, HeistScript.ENGINE_WARMUP)


func test_the_flood_hits_a_smash_and_grab_standing_at_the_van() -> void:
	heist.cash = 2000  # under every target's score line
	heist.raise_alarm("test")
	assert_eq(heist.engine_left, HeistScript.ENGINE_WARMUP, "short of the score: no way round it")


func test_an_alarm_called_off_still_counts_as_loud() -> void:
	heist.reset_state()
	heist.set_level("training")
	heist.start_heist()
	heist.crew_size = 4  # the base tuning: a full crew (CrewScale, #377)
	heist.raise_alarm("test")
	heist.cancel_alarm()
	assert_true(heist.alarm_rang, "no quiet bonus after a called-off alarm")


func test_no_flooded_engine_without_an_alarm() -> void:
	heist.cash = 1000
	assert_eq(heist.engine_left, 0.0)
	assert_eq(heist.get_interaction("van", HOST).time, HeistScript.VAN_TIME)


func test_the_practice_warehouse_has_no_flooded_engine() -> void:
	heist.reset_state()
	heist.set_level("training")
	heist.start_heist()
	heist.crew_size = 4  # the base tuning: a full crew (CrewScale, #377)
	heist.raise_alarm("test")
	assert_eq(heist.engine_left, 0.0, "the tutorial and practice keep the old van")


func test_the_assault_finds_the_engine_running() -> void:
	heist.raise_alarm("test")
	heist.time_left = 0.05
	heist._physics_process(0.1)
	assert_eq(heist.state, S.ASSAULT)
	assert_eq(heist.engine_left, 0.0)


func test_a_stall_and_the_flooded_engine_run_side_by_side() -> void:
	var crew := FakePlayer.new()  # someone who isn't the saboteur, so the heist goes on
	crew.name = "202"
	players.add_child(crew)
	crew.position = IN_ZONE + Vector3(1, 0, 0)
	roles.saboteur = HOST
	heist.cash = 2000
	heist.raise_alarm("test")
	var lev: SaboteurLevers = heist.get_levers()
	lev.stall_left = SaboteurLevers.STALL_TIME
	assert_string_contains(heist.get_interaction("van", HOST).prompt, "stalled", "the stall shows first")
	_tick(HeistScript.ENGINE_WARMUP + 0.05)
	assert_true(heist.get_interaction("van", HOST).get("info_only", false), "still stalled after the engine catches")
	lev.stall_left = 0.0
	assert_eq(heist.get_interaction("van", HOST).time, HeistScript.VAN_ALARM_TIME)


func test_play_again_clears_the_engine_and_the_loud_flag() -> void:
	heist.raise_alarm("test")
	assert_true(heist.alarm_rang)
	heist.reset_state()
	assert_eq(heist.engine_left, 0.0)
	assert_false(heist.alarm_rang)
	assert_eq(heist.heist_seconds, 0.0)


func test_heist_seconds_count_while_active() -> void:
	_tick(2.0)
	assert_almost_eq(heist.heist_seconds, 2.0, 0.01)


# --- Payouts ------------------------------------------------------------------------------

func _ctx(extra: Dictionary) -> Dictionary:
	var ctx := {"state": S.ESCAPED, "cash": 10000, "saboteur": -1, "winner": "none",
		"escaped_ids": [HOST], "crew_ids": [HOST], "job_exists": true, "job_done": true, "job_name": "x"}
	ctx.merge(extra, true)
	return ctx


func _line(r: Dictionary, label: String) -> int:
	for l in r.lines:
		if I18n.show(str(l[0])).begins_with(label):
			return int(l[1])
	return 0


func test_payout_constants_are_pinned() -> void:
	assert_eq(Progression.QUIET_BONUS, 0.25)
	assert_eq(Progression.SHORT_SHARE, 0.5)
	assert_eq(Progression.FULL_PAY_TIME, 120.0)


func test_a_quiet_win_pays_a_quarter_more_of_the_cut() -> void:
	var r := Progression.payout(HOST, _ctx({"alarm_rang": false, "heist_seconds": 400.0}))
	assert_eq(_line(r, "Your cut of the take"), 10000)
	assert_eq(_line(r, "Quiet job"), 2500)
	var loud := Progression.payout(HOST, _ctx({"alarm_rang": true, "heist_seconds": 400.0}))
	assert_eq(_line(loud, "Quiet job"), 0, "no bonus once the alarm rang")
	assert_eq(r.total - loud.total, 2500)


func test_no_quiet_bonus_without_the_facts() -> void:
	assert_eq(_line(Progression.payout(HOST, _ctx({})), "Quiet job"), 0, "old callers: no bonus")


func test_no_quiet_bonus_left_behind_or_short() -> void:
	var behind := Progression.payout(HOST, _ctx({"alarm_rang": false, "escaped_ids": []}))
	assert_eq(_line(behind, "Quiet job"), 0, "left behind: no bonus")
	var short := Progression.payout(HOST, _ctx({"alarm_rang": false, "haul_ok": false, "job_done": false}))
	assert_eq(_line(short, "Quiet job"), 0, "short of the score: no bonus")
	var taped := Progression.payout(HOST, _ctx({"alarm_rang": false, "taped": true}))
	assert_eq(_line(taped, "Quiet job"), 0, "your face on the tapes isn't quiet")


func test_the_short_label_says_the_share_it_pays() -> void:
	var r := Progression.payout(HOST, _ctx({"cash": 4000, "haul_ok": false, "job_done": false, "escaped_ids": []}))
	assert_eq(_line(r, "Your cut (short of the score)"), 500, "left behind: an eighth, so no 'a quarter'")
	r = Progression.payout(HOST, _ctx({"cash": 4000, "haul_ok": false, "job_exists": false, "job_done": false}))
	assert_eq(_line(r, "Your cut (short of the score)"), 2000, "no job on the target: a half")


func test_a_short_getaway_pays_a_quarter_of_the_cut() -> void:
	var r := Progression.payout(HOST, _ctx({"cash": 2000, "haul_ok": false, "job_done": false}))
	assert_eq(_line(r, "Your cut (short of the score"), 500, "2,000 x half (no job) x half (short)")
	assert_false(r.won)


func test_quick_heists_earn_the_flat_rewards_pro_rata() -> void:
	var quick := Progression.payout(HOST, _ctx({"cash": 0, "state": S.FAILED, "heist_seconds": 30.0}))
	assert_eq(quick.total, 120, "a 30 s bust: a quarter of the $500 consolation, to $10")
	assert_eq(quick.xp, 12 + 25, "and a quarter of the finishing XP")
	var full := Progression.payout(HOST, _ctx({"cash": 0, "state": S.FAILED, "heist_seconds": 200.0}))
	assert_eq(full.total, Progression.JOB_DONE)
	assert_eq(full.xp, 50 + Progression.XP_FINISHED)
	assert_eq(Progression.payout(HOST, _ctx({"cash": 0, "state": S.FAILED})).total, Progression.JOB_DONE,
		"old callers (no heist_seconds): full")


func test_a_quick_objective_then_a_bust_cant_be_farmed() -> void:
	var obj := "quiet_entry"
	assert_false(Objectives.get_def(obj).is_empty(), "the objective a 12 s gate cut completes")
	var full: int = Objectives.get_def(obj).payout
	var r := Progression.payout(HOST, _ctx({"cash": 0, "state": S.FAILED, "heist_seconds": 20.0,
		"objective_id": obj, "objective_done": true}))
	assert_eq(_line(r, "Objective"), int(full * 20.0 / 120.0) / 10 * 10, "a sixth of it after 20 s")
	r = Progression.payout(HOST, _ctx({"cash": 0, "state": S.FAILED, "heist_seconds": 300.0,
		"objective_id": obj, "objective_done": true}))
	assert_eq(_line(r, "Objective"), full, "in full in a real heist, whatever the outcome (as before)")


func test_a_colluding_quick_saboteur_win_cant_be_farmed() -> void:
	var ctx := {"saboteur": HOST, "winner": "saboteur", "state": S.FAILED, "heist_seconds": 30.0}
	var r := Progression.payout(HOST, ctx)
	assert_eq(_line(r, "Saboteur win"), 1500, "a quarter of $6,000 after 30 s")
	assert_eq(r.xp, 162 + 62, "and a quarter of the finishing and win XP")
	ctx.heist_seconds = 600.0
	assert_eq(_line(Progression.payout(HOST, ctx), "Saboteur win"), Progression.SABOTEUR_WIN)


func test_a_quick_job_bonus_is_pro_rata_too() -> void:
	var r := Progression.payout(HOST, _ctx({"heist_seconds": 60.0}))
	assert_eq(_line(r, "The job"), Progression.JOB_BONUS / 2)
	assert_eq(_line(r, "Your cut of the take"), 10000, "the cut is real loot: never scaled")


func test_time_scale() -> void:
	assert_eq(Progression.time_scale(0.0), 0.0)
	assert_eq(Progression.time_scale(60.0), 0.5)
	assert_eq(Progression.time_scale(600.0), 1.0)


## The measured smash-and-grab (jewellers, solo, 25 s, $2,000 jewels, short)
## against a careful solo run (the score line made, the job, no alarm, 8 min).
func test_careful_beats_the_smash_and_grab_per_heist_and_per_hour() -> void:
	var smash := Progression.payout(HOST, _ctx({"cash": 2000, "haul_ok": false, "job_done": false,
		"alarm_rang": true, "heist_seconds": 25.0}))
	var careful := Progression.payout(HOST, _ctx({"cash": 9000, "alarm_rang": false, "heist_seconds": 480.0}))
	print("[loud balance] smash $%d +%d XP; careful $%d +%d XP" % [smash.total, smash.xp, careful.total, careful.xp])
	assert_eq(smash.total, 600, "500 cut + 100 (a 25 s heist's share of the $500)")
	assert_lt(smash.total, 1000)
	# Per hour: a smash cycle is ~45 s with the results and Play again; careful ~9 min.
	var smash_per_h: float = smash.total * 3600.0 / 45.0
	var careful_per_h: float = careful.total * 3600.0 / 540.0
	assert_gt(careful_per_h, smash_per_h, "careful pays more per hour")
	assert_gt(careful.xp * 3600.0 / 540.0, smash.xp * 3600.0 / 45.0, "and more XP per hour")
	# The best case for the smash: its 12 s gate cut also completes "quiet entry".
	var obj := {"objective_id": "quiet_entry", "objective_done": true}
	smash = Progression.payout(HOST, _ctx({"cash": 2000, "haul_ok": false, "job_done": false,
		"alarm_rang": true, "heist_seconds": 25.0}.merged(obj)))
	careful = Progression.payout(HOST, _ctx({"cash": 9000, "alarm_rang": false, "heist_seconds": 480.0}.merged(obj)))
	print("[loud balance] with the objective: smash $%d +%d XP; careful $%d +%d XP" % [smash.total, smash.xp, careful.total, careful.xp])
	assert_lt(smash.total, 1000)
	assert_gt(careful.total * 3600.0 / 540.0, smash.total * 3600.0 / 45.0)
	assert_gt(careful.xp * 3600.0 / 540.0, smash.xp * 3600.0 / 45.0)


func test_payout_context_carries_the_loud_facts() -> void:
	heist.raise_alarm("test")
	_tick(1.0)
	var ctx := Roles.payout_context(HOST, {"state": S.ESCAPED}, {}, heist)
	assert_true(ctx.alarm_rang)
	assert_almost_eq(float(ctx.heist_seconds), 1.0, 0.01)
