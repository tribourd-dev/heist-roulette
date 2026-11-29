extends GutTest
## Unit tests for the Roulette objective pool and the weighted draw.

const DRAWS := 2000


func _rng(seed_value: int) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	return rng


func _crew(n: int) -> Array[int]:
	var ids: Array[int] = []
	for i in n:
		ids.append(1 if i == 0 else 1000 + i)
	return ids


func _count_type(result: Dictionary, type: int) -> int:
	var n := 0
	for id in result.values():
		if Objectives.get_def(id).type == type:
			n += 1
	return n


func test_pool_sizes_match_design() -> void:
	var loyal := Objectives.ids_of_type(Objectives.Type.LOYAL).size()
	var chaos := Objectives.ids_of_type(Objectives.Type.CHAOS).size()
	var sab := Objectives.ids_of_type(Objectives.Type.SABOTEUR).size()
	assert_between(loyal, 4, 6, "Loyal objectives")
	assert_between(chaos, 3, 4, "Chaos objectives")
	assert_between(sab, 2, 3, "Saboteur objectives")


func test_every_objective_has_text_and_payout() -> void:
	for id in Objectives.POOL:
		var def := Objectives.get_def(id)
		assert_true(def.text.length() > 0, "%s has text" % id)
		assert_gt(def.payout, 0, "%s has a payout" % id)


func test_get_def_unknown_id_is_empty() -> void:
	assert_eq(Objectives.get_def("no_such_objective"), {})


func test_empty_crew_gets_empty_draw() -> void:
	var empty: Array[int] = []
	assert_eq(Objectives.draw(empty, _rng(1)), {})


func test_each_player_gets_exactly_one_known_objective() -> void:
	for n in [1, 2, 3, 4]:
		var crew := _crew(n)
		var result := Objectives.draw(crew, _rng(n))
		assert_eq(result.size(), n, "%d players" % n)
		for peer in crew:
			assert_true(result.has(peer), "player %d drew" % peer)
			assert_true(Objectives.POOL.has(result[peer]), "known objective for %d" % peer)


func test_no_duplicate_objectives_in_one_draw() -> void:
	for s in 200:
		var result := Objectives.draw(_crew(4), _rng(s))
		var seen := {}
		for id in result.values():
			assert_false(seen.has(id), "seed %d drew %s twice" % [s, id])
			seen[id] = true


func test_never_more_than_one_saboteur() -> void:
	var worst := 0
	for s in DRAWS:
		worst = maxi(worst, _count_type(Objectives.draw(_crew(4), _rng(s)), Objectives.Type.SABOTEUR))
	assert_eq(worst, 1, "max saboteurs in any of %d games" % DRAWS)


func test_saboteur_rate_matches_chance() -> void:
	var games_with := 0
	for s in DRAWS:
		games_with += _count_type(Objectives.draw(_crew(4), _rng(s)), Objectives.Type.SABOTEUR)
	var rate := float(games_with) / DRAWS
	assert_almost_eq(rate, Objectives.SABOTEUR_CHANCE, 0.05, "share of games with a saboteur")


func test_loyal_to_chaos_ratio_is_two_to_one() -> void:
	var loyal := 0
	var chaos := 0
	for s in DRAWS:
		var result := Objectives.draw(_crew(4), _rng(s))
		loyal += _count_type(result, Objectives.Type.LOYAL)
		chaos += _count_type(result, Objectives.Type.CHAOS)
	assert_almost_eq(float(loyal) / (loyal + chaos), 2.0 / 3.0, 0.05, "loyal share of non-saboteurs")


func test_same_seed_gives_same_draw() -> void:
	assert_eq(Objectives.draw(_crew(4), _rng(42)), Objectives.draw(_crew(4), _rng(42)))


func test_solo_player_is_never_saboteur() -> void:
	# A saboteur needs a crew to betray.
	for s in 500:
		assert_eq(_count_type(Objectives.draw(_crew(1), _rng(s)), Objectives.Type.SABOTEUR), 0)
