extends GutTest
## Interactions with skill (#228, audit P6): drill jams (chance, re-engage
## window, late penalty) and lockpick pins (needle, sweet spot, miss cost).

const HeistScript := preload("res://scripts/gameplay/heist.gd")
const SC := preload("res://scripts/gameplay/skill_checks.gd")


class FakePlayer extends Node3D:
	func respawn(pos: Vector3) -> void:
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
	while t < SC.JAM_WINDOW + 0.2:
		skill._physics_process(0.1)
		t += 0.1
	assert_eq(skill.drills.vault.left, 0.0, "the window ran out")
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
