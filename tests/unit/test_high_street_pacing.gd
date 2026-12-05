extends GutTest
## The High Street Branch's economy and tiers (#622): its pacing sits between the
## Branch Office's (the defaults) and the Grand Bank's on every key, its score
## line per crew between theirs, and its take between their takes.

const HS := HighStreetLevel.PACING
const GB := GrandBankLevel.PACING


func test_police_and_assault_between_per_tier() -> void:
	for tier in ["easy", "normal", "hard"]:
		var bank_police: float = Difficulty.TABLE[tier].police
		var bank_assault: float = Difficulty.TABLE[tier].assault
		assert_between(Pacing.tier_value(HS, "police", tier), bank_police + 1.0, float(GB.police[tier]) - 1.0, "%s: police" % tier)
		assert_between(Pacing.tier_value(HS, "assault", tier), bank_assault + 1.0, float(GB.assault[tier]) - 1.0, "%s: assault" % tier)
	assert_gt(Pacing.tier_value(HS, "police", "easy"), Pacing.tier_value(HS, "police", "normal"), "easier: more time")
	assert_gt(Pacing.tier_value(HS, "police", "normal"), Pacing.tier_value(HS, "police", "hard"))


func test_waves_officers_and_pay_between() -> void:
	assert_between(float(HS.wave_interval), Police.WAVE_INTERVAL + 1.0, float(GB.wave_interval) - 1.0, "waves")
	assert_lt(int(HS.max_officers), int(GB.max_officers), "fewer officers than the Head Office")
	assert_between(int(HS.job_bonus), Progression.JOB_BONUS + 1, int(GB.job_bonus) - 1, "job bonus")
	assert_between(float(HS.full_pay_time), Progression.FULL_PAY_TIME + 1.0, float(GB.full_pay_time) - 1.0, "full pay")
	assert_between(int(HS.max_payout), Progression.MAX_PAYOUT + 1, int(GB.max_payout) - 1, "payout cap")
	assert_lte(int(HS.max_payout), Progression.MAX_ANY_PAYOUT, "a profile accepts it")


func test_score_line_per_crew() -> void:
	var bank_line := 12000  # a quarter of the Branch Office's $48,250, rounded (heist.score_line_for)
	for crew in [1, 2, 3, 4]:
		var line := Pacing.score_line(HS, crew)
		assert_gt(line, bank_line, "crew %d: over the Branch Office's" % crew)
		assert_lt(line, Pacing.score_line(GB, crew), "crew %d: under the Grand Bank's" % crew)
	assert_eq(Pacing.score_line(HS, 4), Pacing.score_line(HS, 3), "four play to the biggest line")
	assert_lt(Pacing.score_line(HS, 1), Pacing.score_line(HS, 3), "more crew, more to carry")


func test_take_between_and_the_line_reachable() -> void:
	var heist = preload("res://scripts/gameplay/heist.gd").new()
	add_child(heist)
	var players := Node3D.new()
	add_child(players)
	heist.players_root = players
	heist._swap_level("high_street")
	var total := 0
	var vault := 0
	for b in heist.level.bags:
		total += int(b.value)
		if not str(b.name).begins_with("DepositCash"):
			vault += int(b.value)
	assert_between(total, 48250 + 1, 156000 - 1, "the take between the Branch Office's and the Grand Bank's")
	assert_gte(vault, 2 * Pacing.score_line(HS, 3), "the vault alone holds twice the biggest line: greed has room")
	assert_eq(heist.level.pacing(), HS)
	remove_child(heist)
	heist.free()
	players.free()
	await wait_physics_frames(2)


func test_payout_capped() -> void:
	var ctx := {"state": 3, "cash": 400000, "saboteur": -1, "escaped_ids": [1], "crew_ids": [1], "heist_seconds": 900.0,
		"job_exists": false, "haul_ok": true, "max_payout": int(HS.max_payout), "full_pay_time": float(HS.full_pay_time),
		"job_bonus": int(HS.job_bonus)}
	var p := Progression.payout(1, ctx)
	assert_lte(int(p.total), int(HS.max_payout), "never over High Street's cap")
