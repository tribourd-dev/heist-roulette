extends GutTest
## Difficulty tiers (#85): the table from the M9 spec, applied by the rules,
## guards, cameras, civilians and payouts. Staging only.

const HeistScript := preload("res://scripts/gameplay/heist.gd")

var heist


func before_each() -> void:
	heist = HeistScript.new()
	add_child_autofree(heist)
	heist.players_root = Node3D.new()
	add_child_autofree(heist.players_root)
	heist.reset_state()


func test_table_matches_spec() -> void:
	assert_eq(Difficulty.ORDER, ["easy", "normal", "hard"] as Array[String])
	assert_eq(Difficulty.value("easy", "police"), 140.0)
	assert_eq(Difficulty.value("normal", "police"), 110.0)
	assert_eq(Difficulty.value("hard", "police"), 70.0)
	assert_eq(Difficulty.value("hard", "detect"), 1.35)
	assert_eq(Difficulty.value("easy", "witness"), 2.5)
	assert_eq(Difficulty.value("hard", "payout"), 1.5)
	assert_eq(Difficulty.next_id("hard"), "easy")


## An easier bank (#874): Normal and Easy are gentler than before; Hard and
## every payout are as they were.
func test_easier_bank() -> void:
	assert_eq(Difficulty.value("normal", "detect"), 0.75)
	assert_eq(Difficulty.value("normal", "witness"), 2.0)
	assert_eq(Difficulty.value("easy", "detect"), 0.6)
	for key in ["detect", "police", "assault", "officers", "extra_guard", "witness", "payout"]:
		assert_eq(Difficulty.value("hard", key), {"detect": 1.35, "police": 70.0, "assault": 45.0, "officers": 3,
			"extra_guard": true, "witness": 1.0, "payout": 1.5}[key], "hard %s unchanged" % key)
	assert_eq(Difficulty.value("normal", "payout"), 1.0)
	assert_eq(Difficulty.value("easy", "payout"), 0.75)
	# Each tier is harder than the one before on every sight and timer value.
	for i in Difficulty.ORDER.size() - 1:
		var a: String = Difficulty.ORDER[i]
		var b: String = Difficulty.ORDER[i + 1]
		assert_lt(float(Difficulty.value(a, "detect")), float(Difficulty.value(b, "detect")))
		assert_gt(float(Difficulty.value(a, "witness")), float(Difficulty.value(b, "witness")))
		assert_gt(float(Difficulty.value(a, "police")), float(Difficulty.value(b, "police")))


func test_normal_is_the_default_and_unchanged() -> void:
	assert_eq(heist.difficulty, "normal")
	assert_eq(heist.police_time(), HeistScript.POLICE_TIME)
	assert_eq(heist.get_civilians()[0].witness_time(), Civilian.WITNESS_TIME)


func test_police_timer_per_tier() -> void:
	heist.set_difficulty("easy")
	heist.start_heist()
	heist.raise_alarm("test")
	assert_eq(heist.time_left, 140.0)


func test_hard_adds_a_guard() -> void:
	var before: int = heist._guards.size()
	heist.set_difficulty("hard")
	assert_eq(heist._guards.size(), before + 1)
	assert_not_null(heist.level.get_node_or_null("GuardExtra"))
	heist.set_difficulty("easy")
	assert_eq(heist._guards.size(), before)


func test_only_in_staging() -> void:
	heist.start_heist()
	heist.set_difficulty("hard")
	assert_eq(heist.difficulty, "normal")


func test_witness_meter_scales() -> void:
	heist.set_difficulty("hard")
	assert_eq(heist.get_civilians()[0].witness_time(), 1.0)


func test_payout_multiplier_on_take_and_job_done_only() -> void:
	var ctx := {"state": 3, "cash": 10000, "saboteur": -1, "winner": "none", "escaped_ids": [7],
		"crew_ids": [7], "objective_id": "ghost", "objective_done": true, "payout_mult": 1.5}
	var r := Progression.payout(7, ctx)
	var lines := {}
	for l in r.lines:
		lines[String(l[0]).get_slice(":", 0)] = l[1]
	assert_eq(lines["Your cut of the take"], 15000)
	assert_eq(lines["Heist finished"], 750)
	assert_eq(lines["Objective"], Objectives.get_def("ghost").payout, "objectives don't scale")


func test_tier_sign_prompt_for_host_only() -> void:
	assert_string_starts_with(heist.get_interaction("tier_sign", 1).prompt, "Difficulty: Normal → Hard")
	assert_eq(heist.get_interaction("tier_sign", 2), {})


func test_the_full_brief_shows_the_tier() -> void:
	# The banner is three short lines now; the tier heads the full brief by the van.
	assert_eq(heist.brief_panel_lines()[0], "THE JOB   ·   Normal")
