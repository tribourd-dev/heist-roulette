extends GutTest
## Interactions with skill (#228, audit P6): drill jams (chance, re-engage
## window, late penalty) and lockpick pins (needle, sweet spot, miss cost).

const HeistScript := preload("res://scripts/gameplay/heist.gd")
const SC := preload("res://scripts/gameplay/skill_checks.gd")


class FakePlayer extends Node3D:
	func respawn(pos: Vector3, _yaw := 0.0) -> void:
		global_position = pos


var heist
var skill: SkillChecks


func before_each() -> void:
	heist = HeistScript.new()
	add_child_autofree(heist)
	heist.players_root = Node3D.new()
	add_child_autofree(heist.players_root)
	var me := FakePlayer.new()
	me.name = str(multiplayer.get_unique_id())
	heist.players_root.add_child(me)
	heist.reset_state()
	heist.start_heist()
	skill = heist.get_skill_checks()


# --- Pure rules ---

func test_jam_chance_and_point() -> void:
	assert_eq(SC.roll_jam(SC.JAM_CHANCE, 0.5), 0.0, "rolled over the chance: no jam")
	assert_eq(SC.roll_jam(0.99, 0.5), 0.0)
	assert_almost_eq(SC.roll_jam(0.0, 0.0), SC.JAM_MIN, 0.001, "jams partway, never at the very start")
	assert_almost_eq(SC.roll_jam(0.1, 1.0), SC.JAM_MAX, 0.001, "nor right at the end")


func test_jam_chance_is_about_a_third() -> void:
	var jams := 0
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for i in 2000:
		if SC.roll_jam(rng.randf(), rng.randf()) > 0.0:
			jams += 1
	assert_almost_eq(jams / 2000.0, SC.JAM_CHANCE, 0.04)


func test_re_engage_late_costs_time() -> void:
	assert_almost_eq(SC.resume_time(6.0, 0.5, false), 3.0, 0.001, "on time: just the rest")
	assert_almost_eq(SC.resume_time(6.0, 0.5, true), 3.0 + SC.LATE_PENALTY, 0.001, "late: plus the penalty")


func test_needle_sweeps_back_and_forth() -> void:
	assert_almost_eq(SC.needle_at(0.0), 0.0, 0.001)
	assert_almost_eq(SC.needle_at(1.0 / SC.NEEDLE_SPEED), 1.0, 0.001, "one sweep to the far end")
	assert_almost_eq(SC.needle_at(2.0 / SC.NEEDLE_SPEED), 0.0, 0.001, "and back")
	for i in 50:
		assert_between(SC.needle_at(i * 0.137), 0.0, 1.0)


func test_sweet_spot() -> void:
	for pin in SC.PINS:
		var c := SC.zone_centre("office_door", pin)
		assert_between(c - SC.ZONE / 2.0, 0.0, 1.0, "the whole spot is on the gauge")
		assert_between(c + SC.ZONE / 2.0, 0.0, 1.0)
		assert_eq(c, SC.zone_centre("office_door", pin), "the same for everyone")
		assert_true(SC.pin_hit(c, c))
		assert_true(SC.pin_hit(c + SC.ZONE / 2.0 - 0.01, c), "edge counts")
		assert_false(SC.pin_hit(c + SC.ZONE / 2.0 + 0.02, c), "just outside doesn't")


func test_pins_are_spread_through_the_pick() -> void:
	for i in SC.PINS:
		assert_between(SC.pin_point(i), 0.1, 0.9)
		if i > 0:
			assert_gt(SC.pin_point(i), SC.pin_point(i - 1))


func test_every_pin_is_reachable_in_one_sweep() -> void:
	# A patient player can always hit it: the needle crosses the spot every sweep.
	for pin in SC.PINS:
		var c := SC.zone_centre("office_door", pin)
		var hit := false
		var t := 0.0
		while t < 1.0 / SC.NEEDLE_SPEED:
			if SC.pin_hit(SC.needle_at(t), c):
				hit = true
				break
			t += 1.0 / 60.0
		assert_true(hit, "pin %d" % pin)


# --- Drill jams on the host ---

func _jam(target: String, at: float) -> void:
	skill.drills = {target: {"jam_at": at, "state": "fresh", "left": 0.0, "late": false}}


func test_a_jam_stops_the_drill_partway() -> void:
	_jam("vault", 0.5)
	var base := {"prompt": "Crack the vault", "time": 6.0}
	var first := skill.drill_offer("vault", base)
	assert_almost_eq(first.time, 3.0, 0.001, "drills to the jam point")
	assert_eq(first.bar_to, 0.5, "the bar shows the whole job")
	watch_signals(heist)
	assert_false(skill.drill_use("vault", 1), "jammed, not open")
	assert_signal_emitted_with_parameters(heist, "heist_event", ["drill_jammed", {"by": 1, "target": "vault"}])
	assert_true(skill.is_jammed("vault"))
	var jammed := skill.drill_offer("vault", base)
	assert_eq(jammed.time, SC.RE_ENGAGE_TIME, "a quick re-engage")
	assert_string_contains(jammed.prompt, "jammed")


func test_re_engaging_in_time_finishes_the_rest() -> void:
	_jam("vault", 0.5)
	var base := {"prompt": "Crack the vault", "time": 6.0}
	skill.drill_use("vault", 1)  # jams
	assert_false(skill.drill_use("vault", 1), "re-engaged, still drilling")
	var rest := skill.drill_offer("vault", base)
	assert_almost_eq(rest.time, 3.0, 0.001, "just the second half")
	assert_eq(rest.bar_from, 0.5)
	assert_true(skill.drill_use("vault", 1), "done: open it")
	assert_true(skill.drill_use("vault", 1), "jams once per target per heist")


func test_re_engaging_late_costs_time() -> void:
	_jam("vault", 0.5)
	skill.drill_use("vault", 1)
	var t := 0.0
	while t < SC.JAM_WINDOW + SC.RE_ENGAGE_TIME + SC.WINDOW_GRACE + 0.2:
		skill._physics_process(0.1)
		t += 0.1
	assert_almost_eq(float(skill.drills.vault.left), -(SC.RE_ENGAGE_TIME + SC.WINDOW_GRACE), 0.001, "the window and its grace ran out")
	assert_string_contains(skill.drill_offer("vault", {"prompt": "x", "time": 6.0}).prompt, "cooled")
	skill.drill_use("vault", 1)
	assert_almost_eq(skill.drill_offer("vault", {"prompt": "x", "time": 6.0}).time, 3.0 + SC.LATE_PENALTY, 0.001)


func test_no_jam_opens_straight_away() -> void:
	_jam("vault", 0.0)
	assert_eq(skill.drill_offer("vault", {"prompt": "x", "time": 6.0}).time, 6.0)
	assert_true(skill.drill_use("vault", 1))


func test_the_vault_offer_and_request_follow_the_jam() -> void:
	_jam("vault", 0.5)
	for t in heist.get_tools():
		if t.tool_id == "drill":
			t.carried_by = multiplayer.get_unique_id()
	var offer: Dictionary = heist.get_interaction("vault", multiplayer.get_unique_id())
	assert_almost_eq(offer.time, HeistScript.VAULT_CRACK_TIME * 0.5, 0.001)


func test_no_jams_on_seed_zero_or_in_training() -> void:
	assert_eq(heist.layout_seed, 0)
	assert_eq(heist.drill_targets(), [] as Array[String], "seed 0: tests and dev runs stay deterministic")
	assert_true(skill.drills.is_empty())


func test_jams_follow_the_layout_seed() -> void:
	var targets: Array[String] = ["vault", "safe", "truck_a"]
	skill.reset(targets, 4821)
	var first: Dictionary = skill.drills.duplicate(true)
	skill.reset(targets, 4821)
	assert_eq(skill.drills, first, "the same layout jams the same way")
	var any_differs := false
	for s in [1, 2, 3, 4, 5, 6, 7, 8]:
		skill.reset(targets, s)
		if skill.drills != first:
			any_differs = true
	assert_true(any_differs, "other layouts differ")


func test_the_office_door_has_pins() -> void:
	for t in heist.get_tools():
		if t.tool_id == "lockpicks":
			t.carried_by = multiplayer.get_unique_id()
	var offer: Dictionary = heist.get_interaction("office_door", multiplayer.get_unique_id())
	assert_eq(offer.get("pins", 0), SC.PINS)


func test_restart_forgets_jams() -> void:
	_jam("vault", 0.5)
	skill.drill_use("vault", 1)
	heist.reset_state()
	assert_true(skill.drills.is_empty())


func test_bar_and_gauge_sit_under_every_prompt_line() -> void:
	const HudScript := preload("res://scripts/ui/hud.gd")
	assert_gt(HudScript.bar_top(1), HudScript.PROMPT_TOP + HudScript.PROMPT_LINE * 0.9, "under a one-line prompt")
	assert_gt(HudScript.bar_top(2), HudScript.PROMPT_TOP + HudScript.PROMPT_LINE * 1.9, "under the pin line too")


# --- Review fixes ---

## Run pick_step until the pick stops at a pin (holding E), returning the state.
func _hold_to_pin(s: Dictionary, time := 3.0) -> Dictionary:
	for i in 400:
		s = SC.pick_step(s, true, false, 1.0 / 60.0, time, SC.PINS, "office_door", 7)
		if not s.gauge.is_empty():
			return s
	return s


## Wait at the pin until the needle is in the sweet spot, then press.
func _press_in_zone(s: Dictionary, down: bool, time := 3.0) -> Dictionary:
	for i in 400:
		var g: Dictionary = s.gauge
		if not g.is_empty() and g.needle >= g.lo + 0.01 and g.needle <= g.hi - 0.01:
			return SC.pick_step(s, down, true, 1.0 / 60.0, time, SC.PINS, "office_door", 7)
		s = SC.pick_step(s, down, false, 1.0 / 60.0, time, SC.PINS, "office_door", 7)
	return s


func test_tapping_at_a_pin_keeps_the_progress() -> void:
	var s := _hold_to_pin({})
	var at := float(s.hold)
	s = SC.pick_step(s, false, false, 1.0 / 60.0, 3.0, SC.PINS, "office_door", 7)  # let go to tap...
	s = _press_in_zone(s, false)  # ...and tap in the gold (E released again straight after)
	assert_eq(s.pins_set, 1, "pin set")
	s = SC.pick_step(s, false, false, 1.0 / 60.0, 3.0, SC.PINS, "office_door", 7)
	assert_almost_eq(float(s.hold), at, 0.05, "letting go after a pin pauses the pick, it doesn't start over")
	assert_eq(s.pins_set, 1)


func test_a_whole_pick_by_hold_and_tap() -> void:
	var s := {}
	var done := false
	for pin in SC.PINS:
		s = _hold_to_pin(s)
		s = _press_in_zone(s, false)
	for i in 400:
		s = SC.pick_step(s, true, false, 1.0 / 60.0, 3.0, SC.PINS, "office_door", 7)
		if s.done:
			done = true
			break
	assert_true(done, "the lock opens")
	assert_eq(s.pins_set, SC.PINS)


func test_a_miss_costs_a_little_not_everything() -> void:
	var s := _hold_to_pin({})
	var at := float(s.hold)
	# Press when the needle is clearly outside the spot.
	for i in 400:
		var g: Dictionary = s.gauge
		if g.needle < g.lo - 0.05 or g.needle > g.hi + 0.05:
			break
		s = SC.pick_step(s, true, false, 1.0 / 60.0, 3.0, SC.PINS, "office_door", 7)
	s = SC.pick_step(s, true, true, 1.0 / 60.0, 3.0, SC.PINS, "office_door", 7)
	assert_eq(s.pins_set, 0)
	assert_almost_eq(float(s.hold), at - SC.MISS_COST, 0.05, "lost MISS_COST seconds")


func test_letting_go_before_the_first_pin_starts_over() -> void:
	var s := SC.pick_step({}, true, false, 0.3, 3.0, SC.PINS, "office_door", 7)
	s = SC.pick_step(s, false, false, 1.0 / 60.0, 3.0, SC.PINS, "office_door", 7)
	assert_eq(s.hold, 0.0)


func test_pick_timing_changes_with_the_layout() -> void:
	var same := true
	for s in [11, 12, 13, 14]:
		if SC.zone_centre("office_door", 0, s) != SC.zone_centre("office_door", 0, 10) \
				or SC.needle_start("office_door", 0, s) != SC.needle_start("office_door", 0, 10):
			same = false
	assert_false(same, "not the same three presses every heist")


func test_the_jam_window_allows_for_the_re_engage_hold() -> void:
	_jam("vault", 0.5)
	skill.drill_use("vault", 1, 6.0)
	var t := 0.0
	while t < SC.JAM_WINDOW + 0.5:  # the shown window just ran out...
		skill._physics_process(0.1)
		t += 0.1
	skill.drill_use("vault", 1, 6.0)
	assert_false(skill.drills.vault.late, "...but a re-engage started in time still counts")


func test_a_stale_re_engage_cant_skip_the_rest() -> void:
	_jam("vault", 0.5)
	skill.drill_use("vault", 1, 6.0)  # jams
	skill.drill_use("vault", 1, 6.0)  # re-engaged
	assert_false(skill.drill_use("vault", 1, 6.0), "a second 1 s request right away isn't 3 s of drilling")
	skill.drills.vault.since -= 3.0  # as if the rest had been drilled
	assert_true(skill.drill_use("vault", 1, 6.0))


func test_the_vault_request_jams_instead_of_opening() -> void:
	_jam("vault", 0.5)
	var me: Node3D = heist.get_player(multiplayer.get_unique_id())
	me.global_position = Vector3(8, 0.1, -12.8)
	for t in heist.get_tools():
		if t.tool_id == "drill":
			t.carried_by = multiplayer.get_unique_id()
	watch_signals(heist)
	heist.request_interact("vault")
	assert_false(heist.vault_open, "jammed, still shut")
	assert_true(skill.is_jammed("vault"))
	assert_signal_emitted_with_parameters(heist, "heist_event", ["drill_jammed", {"by": multiplayer.get_unique_id(), "target": "vault"}])


func test_seeded_levels_list_their_drill_targets() -> void:
	heist.reset_state()
	heist.layout_seed = 4821
	assert_true("vault" in heist.drill_targets(), "bank: the vault")
	heist.level_id = "training"
	assert_eq(heist.drill_targets(), [] as Array[String], "training: none")


# --- Skill beats for the most frequent holds (#279) ---

func test_easier_timing_widens_the_spot_and_slows_the_needle() -> void:
	assert_almost_eq(SC.zone_width(true), SC.ZONE * SC.EASY_ZONE, 0.001)
	assert_almost_eq(SC.needle_at(0.5 / SC.NEEDLE_SPEED, true), 0.5 * SC.EASY_SPEED, 0.001, "slower")
	var c := 0.5
	var just_out := c + SC.ZONE / 2.0 + 0.05
	assert_false(SC.pin_hit(just_out, c), "a near miss misses...")
	assert_true(SC.pin_hit(just_out, c, true), "...but sets the pin with Easier timing")
	var g := SC.gauge(0.3, 0.1, true)
	assert_eq(g.lo, 0.0, "the spot stays on the gauge")
	assert_almost_eq(g.hi, 0.1 + SC.ZONE * SC.EASY_ZONE / 2.0, 0.001)


func test_easier_timing_reaches_pick_step() -> void:
	var s := _hold_to_pin({})
	var normal := SC.pick_step(s, true, false, 1.0 / 60.0, 3.0, SC.PINS, "office_door", 7)
	var easy := SC.pick_step(s, true, false, 1.0 / 60.0, 3.0, SC.PINS, "office_door", 7, true)
	assert_gt(easy.gauge.hi - easy.gauge.lo, normal.gauge.hi - normal.gauge.lo, "a wider gold zone")


func test_the_panel_hack_has_handshakes() -> void:
	for t in heist.get_tools():
		if t.tool_id == "laptop":
			t.carried_by = multiplayer.get_unique_id()
	var offer: Dictionary = heist.get_interaction("panel", multiplayer.get_unique_id())
	assert_eq(offer.get("pins", 0), SC.HACK_STOPS)
	assert_eq(offer.get("beat", ""), "hack")


func test_the_tapes_offer_an_eject() -> void:
	var rec: Node = heist.level.obstacles.get("tapes")
	assert_not_null(rec, "the bank has a tape recorder")
	var offer: Dictionary = rec.get_interaction("tapes", multiplayer.get_unique_id())
	assert_eq(offer.get("pins", 0), SC.TAPE_STOPS)
	assert_eq(offer.get("beat", ""), "tapes")


func test_each_stop_says_what_it_is() -> void:
	var P := preload("res://scripts/gameplay/player.gd")
	assert_string_contains(P.stop_prompt("hack", 0, 2), "Handshake 1/2")
	assert_string_contains(P.stop_prompt("tapes", 0, 1), "Eject")
	assert_string_contains(P.stop_prompt("pick", 2, 3), "Pin 3/3")


func test_a_whole_hack_by_hold_and_tap_takes_longer_than_a_plain_hold() -> void:
	var s := {}
	var t := 0.0
	var done := false
	for i in 2000:
		var g: Dictionary = s.get("gauge", {})
		var pressed: bool = not g.is_empty() and g.needle >= g.lo + 0.01 and g.needle <= g.hi - 0.01
		s = SC.pick_step(s, true, pressed, 1.0 / 60.0, 4.0, SC.HACK_STOPS, "panel", 3)
		t += 1.0 / 60.0
		if s.done:
			done = true
			break
	assert_true(done, "the cameras go off")
	assert_eq(s.pins_set, SC.HACK_STOPS)
	assert_gte(t, 4.0, "never quicker than the hold itself (the host's HoldGate)")


func test_the_tapes_have_one_eject() -> void:
	assert_eq(SC.TAPE_STOPS, 1)
	var s := {}
	for i in 600:
		s = SC.pick_step(s, true, false, 1.0 / 60.0, 2.5, SC.TAPE_STOPS, "tapes", 3)
		if not s.gauge.is_empty():
			break
	assert_false(s.gauge.is_empty(), "the take stops for the eject")
	assert_almost_eq(float(s.hold), 2.5 * SC.pin_point(0), 0.05, "halfway")


func test_knot_point_is_partway_and_varies() -> void:
	var seen := {}
	for who in ["Customer0", "Customer1", "GuardA", "GuardB", "Teller"]:
		var k := SC.knot_point(who, 5)
		assert_between(k, SC.KNOT_MIN, SC.KNOT_MAX)
		seen[snappedf(k, 0.001)] = true
	assert_gt(seen.size(), 1, "not the same moment for everyone")


func test_a_tie_pauses_at_the_knot() -> void:
	var r := {"t": 0.0, "knot": "", "knot_t": 0.0}
	for i in 200:  # 10 s of holding: past the knot's wait
		r = SC.tie_tick(r.t, r.knot, r.knot_t, 0.05, 3.0, 0.5)
		if r.knot == "done":
			break
	assert_eq(r.knot, "done", "waited too long: it slipped by itself")
	assert_true(r.slipped)
	assert_almost_eq(float(r.t), 1.5 - SC.KNOT_SLIP, 0.001, "lost KNOT_SLIP seconds, not the tie")


func test_a_knot_pulled_in_the_gold_carries_on() -> void:
	var r := SC.tie_tick(0.0, "", 0.0, 1.6, 3.0, 0.5)
	assert_eq(r.knot, "waiting")
	assert_almost_eq(float(r.t), 1.5, 0.001, "stopped at the knot")
	var p := SC.knot_press(r.t, r.knot, true)
	assert_eq(p.knot, "done")
	assert_false(p.slipped)
	var after := SC.tie_tick(p.t, p.knot, 0.0, 1.6, 3.0, 0.5)
	assert_gte(float(after.t), 3.0, "no second knot: the tie finishes")


func test_a_missed_knot_slips_and_never_soft_locks() -> void:
	var p := SC.knot_press(1.5, "waiting", false)
	assert_true(p.slipped, "a yelp")
	assert_eq(p.knot, "done")
	assert_almost_eq(float(p.t), 1.5 - SC.KNOT_SLIP, 0.001)
	assert_eq(SC.knot_press(1.0, "", false), {"t": 1.0, "knot": "", "slipped": false}, "a press before the knot changes nothing")
	assert_eq(SC.knot_press(2.0, "done", false).slipped, false, "nor one after it")
