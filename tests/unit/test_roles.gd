extends GutTest
## Unit tests for Roles' pure helpers: what each peer is told, the forced
## saboteur (--saboteur), and the end-of-heist reveal.

const HOST := 1
const P2 := 1002
const P3 := 1003


func _deal(saboteur: int) -> Dictionary:
	var objectives := {HOST: "vault_cracker", P2: "alarm_raiser", P3: "ghost"}
	objectives.erase(saboteur)
	return {"saboteur": saboteur, "objectives": objectives}


func _rng(seed_value: int) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	return rng


# --- payload_for: what a single peer is told ---------------------------------

func test_payload_for_saboteur_has_tasks_and_no_objective() -> void:
	var p := Roles.payload_for(P3, _deal(P3), "bank")
	assert_eq(p.role, "saboteur")
	assert_eq(p.objective_id, "")
	assert_eq(p.task_lines.size(), SabotageTasks.SHOWN)
	for t in p.task_lines:
		assert_true(t in SabotageTasks.for_level("bank"), t)
	assert_eq(Roles.payload_for(P3, _deal(P3), "bank").task_lines, p.task_lines, "the same every call")


func test_payload_for_crew_has_objective_and_no_tasks() -> void:
	var p := Roles.payload_for(P2, _deal(P3), "bank")
	assert_eq(p.role, "crew")
	assert_eq(p.objective_id, "alarm_raiser")
	assert_eq(p.task_lines.size(), 0)


func test_host_ui_payload_is_only_hosts_own_role() -> void:
	# The host holds the whole deal, but its own payload must say nothing about others.
	var crew_host := Roles.payload_for(HOST, _deal(P3), "bank")
	assert_eq(crew_host.keys(), ["role", "objective_id", "task_lines"], "no extra keys leak the deal")
	assert_eq(crew_host.role, "crew")
	assert_eq(crew_host.objective_id, "vault_cracker")
	var sab_host := Roles.payload_for(HOST, _deal(HOST), "bank")
	assert_eq(sab_host.keys(), ["role", "objective_id", "task_lines"], "no extra keys leak the deal")
	assert_eq(sab_host.role, "saboteur")
	assert_eq(sab_host.objective_id, "")


func test_payload_for_unknown_peer_is_crew_without_objective() -> void:
	# A mid-heist joiner wasn't in the deal.
	var p := Roles.payload_for(4242, _deal(P3), "bank")
	assert_eq(p.role, "crew")
	assert_eq(p.objective_id, "")
	assert_eq(p.task_lines.size(), 0)


# --- deal_with: honouring --saboteur ------------------------------------------

func _check_crew_objectives(d: Dictionary, ids: Array[int]) -> void:
	var seen := {}
	for peer in ids:
		if peer == d.saboteur:
			assert_false(d.objectives.has(peer), "saboteur %d has no objective" % peer)
			continue
		assert_true(d.objectives.has(peer), "crew %d has an objective" % peer)
		assert_false(seen.has(d.objectives[peer]), "objective dealt twice")
		seen[d.objectives[peer]] = true


func test_deal_with_unforced_matches_objectives_deal() -> void:
	var ids: Array[int] = [HOST, P2, P3]
	assert_eq(Roles.deal_with(ids, Roles.NOT_FORCED, _rng(7)), Objectives.deal(ids, _rng(7)))


func test_deal_with_forced_saboteur() -> void:
	var ids: Array[int] = [HOST, P2, P3]
	for s in 50:
		var d := Roles.deal_with(ids, HOST, _rng(s))
		assert_eq(d.saboteur, HOST, "seed %d" % s)
		_check_crew_objectives(d, ids)


func test_deal_with_forced_none() -> void:
	var ids: Array[int] = [HOST, P2, P3]
	for s in 50:
		var d := Roles.deal_with(ids, -1, _rng(s))
		assert_eq(d.saboteur, -1, "seed %d" % s)
		assert_eq(d.objectives.size(), 3)
		_check_crew_objectives(d, ids)


func test_deal_with_forced_peer_not_in_game_means_none() -> void:
	var ids: Array[int] = [HOST, P2, P3]
	var d := Roles.deal_with(ids, 9999, _rng(1))
	assert_eq(d.saboteur, -1)
	_check_crew_objectives(d, ids)


# --- reveal_from: the end-of-heist broadcast -----------------------------------

func test_reveal_names_saboteur_and_objectives() -> void:
	var r := Roles.reveal_from(_deal(P3), [], "crew")
	assert_eq(r, {"saboteur": P3, "saboteur_left": false, "objectives": _deal(P3).objectives, "winner": "crew"})


func test_saboteur_left_is_flagged_in_reveal() -> void:
	var r := Roles.reveal_from(_deal(P3), [P3], "none")
	assert_eq(r.saboteur, P3)
	assert_true(r.saboteur_left)


func test_crew_leaving_does_not_flag_saboteur_left() -> void:
	assert_false(Roles.reveal_from(_deal(P3), [P2], "none").saboteur_left)


func test_reveal_with_no_deal_has_no_saboteur() -> void:
	assert_eq(Roles.reveal_from({}, [], "none"), {"saboteur": -1, "saboteur_left": false, "objectives": {}, "winner": "none"})


# --- sabotage tasks -------------------------------------------------------------

func test_bank_has_five_sabotage_tasks() -> void:
	assert_eq(SabotageTasks.for_level("bank").size(), 13)  # 5 of the bank's own + 8 on every target (the Informant's rewrite, #517)
	# Nothing that only helps the bank (the Informant's rewrite, #517 review): tripping the alarm, the police.
	var banned := ["alarm", "police", "it's loud", "Trip the", "lasers while", "camera can see", "straight for the phone",
		"guard will find", "cameras back on"]
	for id in SabotageTasks.BY_LEVEL:
		if id == "training":
			continue  # the practice warehouse keeps its old rules (task 7)
		for t in SabotageTasks.for_level(id):
			for b in banned:
				assert_false(b in t, "%s: %s" % [id, t])


func test_unknown_level_has_no_tasks() -> void:
	assert_eq(SabotageTasks.for_level("moon_base").size(), 0)


func test_a_forced_saboteur_ends_with_the_session() -> void:
	# #406 review: the tutorial forces the saboteur (the host in part 2) and the
	# roles node outlives a session, so every later game kept that saboteur.
	var roles: Roles = autofree(Roles.new())
	roles.forced_saboteur = 1
	roles._clear()  # what Network.session_ended runs
	assert_eq(roles.forced_saboteur, Roles.NOT_FORCED, "the next session deals its own saboteur")
