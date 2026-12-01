extends GutTest
## Unit tests for the crew objective pool and the deal (saboteur + crew objectives).

const DEALS := 2000


func _rng(seed_value: int) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	return rng


func _crew(n: int) -> Array[int]:
	var ids: Array[int] = []
	for i in n:
		ids.append(1 if i == 0 else 1000 + i)
	return ids


func test_pool_sizes_match_design() -> void:
	assert_between(Objectives.ids_of_type(Objectives.Type.LOYAL).size(), 12, 24, "Loyal objectives")
	assert_between(Objectives.ids_of_type(Objectives.Type.CHAOS).size(), 12, 20, "Chaos objectives")
	assert_between(Objectives.POOL.size(), 28, 44, "about 30 in all (M9 spec, plus #193 and #203-#207)")


func test_pool_has_only_loyal_and_chaos() -> void:
	for id in Objectives.POOL:
		var type: int = Objectives.get_def(id).type
		assert_true(type == Objectives.Type.LOYAL or type == Objectives.Type.CHAOS, "%s is crew-only" % id)


func test_every_objective_has_text_and_payout() -> void:
	for id in Objectives.POOL:
		var def := Objectives.get_def(id)
		assert_true(def.text.length() > 0, "%s has text" % id)
		assert_gt(def.payout, 0, "%s has a payout" % id)


func test_get_def_unknown_id_is_empty() -> void:
	assert_eq(Objectives.get_def("no_such_objective"), {})


func test_empty_crew_gets_empty_deal() -> void:
	var empty: Array[int] = []
	assert_eq(Objectives.deal(empty, _rng(1)), {"saboteur": -1, "objectives": {}})


func test_three_or_more_players_have_exactly_one_saboteur() -> void:
	# With the no-saboteur chance off (the chance itself: test_saboteur_win_plan.gd).
	for n in [3, 4]:
		var crew := _crew(n)
		for s in 200:
			var d := Objectives.deal(crew, _rng(s), [], 0.0)
			assert_true(d.saboteur in crew, "%d players, seed %d: saboteur is a player" % [n, s])


func test_solo_has_no_saboteur() -> void:
	for s in 200:
		assert_eq(Objectives.deal(_crew(1), _rng(s)).saboteur, -1, "seed %d" % s)


## #378: a duo has a saboteur half the time ("was that an accident?").
func test_a_duo_has_a_saboteur_half_the_time() -> void:
	var some := 0
	var crew := _crew(2)
	for s in 2000:
		var d := Objectives.deal(crew, _rng(s))
		if d.saboteur != -1:
			some += 1
			assert_true(d.saboteur in crew)
			assert_eq(d.objectives.size(), 1, "the other one has an objective")
	assert_almost_eq(some / 2000.0, 1.0 - Objectives.DUO_NO_SABOTEUR_CHANCE, 0.04)
	assert_eq(Objectives.DUO_NO_SABOTEUR_CHANCE, 0.5)


func test_saboteur_is_picked_fairly() -> void:
	var counts := {}
	var crew := _crew(4)
	for s in DEALS:
		var sab: int = Objectives.deal(crew, _rng(s), [], 0.0).saboteur
		counts[sab] = counts.get(sab, 0) + 1
	for peer in crew:
		assert_almost_eq(float(counts.get(peer, 0)) / DEALS, 0.25, 0.05, "player %d saboteur share" % peer)


func test_saboteur_gets_no_objective() -> void:
	for s in 200:
		var d := Objectives.deal(_crew(4), _rng(s))
		assert_false(d.objectives.has(d.saboteur), "seed %d" % s)


func test_every_crew_member_gets_one_unique_objective() -> void:
	for n in [1, 2, 3, 4]:
		var crew := _crew(n)
		for s in 200:
			var d := Objectives.deal(crew, _rng(s))
			var seen := {}
			for peer in crew:
				if peer == d.saboteur:
					continue
				assert_true(d.objectives.has(peer), "%d players, seed %d: %d has an objective" % [n, s, peer])
				var id: String = d.objectives[peer]
				assert_true(Objectives.POOL.has(id), "known objective %s" % id)
				assert_false(seen.has(id), "%d players, seed %d: %s dealt twice" % [n, s, id])
				seen[id] = true
			var expected: int = n - (1 if d.saboteur != -1 else 0)
			assert_eq(d.objectives.size(), expected, "%d players, seed %d: objective count" % [n, s])


func test_loyal_to_chaos_ratio_is_two_to_one() -> void:
	var loyal := 0
	var chaos := 0
	for s in DEALS:
		for id in Objectives.deal(_crew(4), _rng(s)).objectives.values():
			if Objectives.get_def(id).type == Objectives.Type.LOYAL:
				loyal += 1
			else:
				chaos += 1
	assert_almost_eq(float(loyal) / (loyal + chaos), 2.0 / 3.0, 0.05, "loyal share of crew objectives")


func test_same_seed_gives_same_deal() -> void:
	assert_eq(Objectives.deal(_crew(4), _rng(42)), Objectives.deal(_crew(4), _rng(42)))


func test_deal_only_uses_the_levels_objectives() -> void:
	var allowed: Array[String] = ["ghost", "panel_pro", "alarm_raiser", "jailbreak"]
	for s in 30:
		var deal := Objectives.deal(_crew(4), _rng(s), allowed)
		for peer in deal.objectives:
			assert_true(deal.objectives[peer] in allowed, deal.objectives[peer])
