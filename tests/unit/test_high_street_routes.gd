extends GutTest
## High Street's room roles and its three routes (#607; spec sections 3-4,
## acceptance section 8): every room has a role; every vault layer has two
## answers on every seed 0-19; three routes per seed, 7-10 steps each, over at
## least three storeys, no two sharing more than 40 % of their steps; every
## step's room is a real room and its HUD line fits.


func test_every_room_has_a_row() -> void:
	for r: Dictionary in HSRooms.rooms():
		assert_true(HSRoomRoles.ROWS.has(r.code), "%s has a role" % r.code)
	for code: String in HSRoomRoles.ROWS:
		assert_false(HSRooms.room(code).is_empty(), "%s is a room of HSRooms" % code)
		for role: String in HSRoomRoles.ROWS[code].roles:
			assert_true(role in [HSRoomRoles.ROLE_KEY, HSRoomRoles.ROLE_CODE, HSRoomRoles.ROLE_POWER, HSRoomRoles.ROLE_LURE,
				HSRoomRoles.ROLE_ROUTE, HSRoomRoles.ROLE_TOOL, HSRoomRoles.ROLE_VAULT, HSRoomRoles.ROLE_NONE], "%s: %s" % [code, role])


func test_every_layer_has_two_answers_on_every_seed() -> void:
	for s in 20:
		var ch := HSRoomRoles.choices_for_seed(s)
		for layer in range(1, 6):
			var tools: Array = HSRoomRoles.LAYER_TOOLS.get(layer, [])
			var n := HSRoomRoles.rooms_for(layer, ch).size() + tools.size()
			assert_gte(n, 2, "seed %d layer %d: %d answers" % [s, layer, n])


func test_choices_are_deterministic_and_vary() -> void:
	assert_eq(HSRoomRoles.choices_for_seed(7), HSRoomRoles.choices_for_seed(7))
	var seen := {}
	for s in 20:
		seen[HSRoomRoles.choices_for_seed(s).digit_room] = true
	assert_eq(seen.size(), HSRoomRoles.DIGIT_ROOMS.size(), "every digit room comes up over 20 seeds")


func test_one_second_digit_and_one_pair_of_cutters_each_night() -> void:
	for s in 20:
		var ch := HSRoomRoles.choices_for_seed(s)
		var digit := 0
		for code in HSRoomRoles.DIGIT_ROOMS:
			if HSRoomRoles.available_on(code, ch):
				digit += 1
		assert_eq(digit, 1, "seed %d" % s)
		var cutters := 0
		for code in HSRoomRoles.CUTTER_ROOMS:
			if HSRoomRoles.available_on(code, ch):
				cutters += 1
		assert_eq(cutters, 1, "seed %d" % s)


func test_three_routes_per_seed() -> void:
	for s in 20:
		var routes := HSVaultRoutes.routes_for_seed(s)
		assert_eq(routes.size(), 3, "seed %d" % s)
		for r: Dictionary in routes:
			var n := (r.steps as Array).size()
			assert_between(n, HSVaultRoutes.MIN_STEPS, HSVaultRoutes.MAX_STEPS, "seed %d %s: %d steps" % [s, r.id, n])
			assert_gte(HSVaultRoutes.storeys_of(r).size(), 3, "seed %d %s: three storeys" % [s, r.id])
			assert_eq(int(r.steps[-1].layer), HSRoomRoles.LAYER_OUT, "%s ends on the way out" % r.id)
			assert_eq(r.steps[-1].done.kind, "escaped", "%s ends with the van leaving" % r.id)
			for st: Dictionary in r.steps:
				assert_false(HSRooms.room(st.room).is_empty(), "%s: room %s" % [st.id, st.room])
				assert_lte(st.short.length(), HSVaultRoutes.SHORT_MAX, "%s's HUD line fits" % st.id)
				assert_true(st.done.kind in ["key", "note", "event", "gate", "zone", "layer", "lever", "loot", "escaped"], st.id)
		for i in 3:
			for j in range(i + 1, 3):
				var jac := GBVaultRoutes.jaccard(GBVaultRoutes.ids(routes[i]), GBVaultRoutes.ids(routes[j]))
				assert_lte(jac, 0.4, "seed %d: %s vs %s share %.2f" % [s, routes[i].id, routes[j].id, jac])


func test_every_layer_is_covered_by_every_route() -> void:
	for s in 20:
		for r: Dictionary in HSVaultRoutes.routes_for_seed(s):
			var covered := {}
			for st: Dictionary in r.steps:
				for l in GBVaultRoutes.layers_of(st):
					covered[l] = true
			for layer in range(1, 6):
				assert_true(covered.has(layer), "seed %d %s covers layer %d" % [s, r.id, layer])


func test_the_tracker_reads_high_street_steps() -> void:
	var steps: Array = HSVaultRoutes.routes_for_seed(0)[0].steps
	var out := GBRouteTracker.evaluate(steps, {"crew_rooms": ["HAL"], "notes": ["staff_rota"]}, PackedInt32Array(), PackedInt32Array())
	assert_eq(Array(out.done), [0, 1], "in the hall, the rota read")
	assert_eq(out.current, 2, "next: the head teller")


func test_names() -> void:
	assert_eq(HSRoomRoles.name_of("staff_badge"), "a staff badge")
	assert_eq(HSRoomRoles.name_of("nope"), "")
	assert_eq(HSRoomRoles.answers_for(1).has("staff_badge"), true)
	assert_eq(HSRoomRoles.centre("HAL").y, 0.0)
	assert_almost_eq(HSRoomRoles.centre("VLT").y, Storey.y(-2), 0.001)


## --dev-vault-route-run (#610): a driver for every step of every route, on
## the seeds the bot runs use and a spread of others.
func test_the_route_run_drives_every_step() -> void:
	for layout_seed: int in [0, 1, 2, 7] + range(3, 40, 3):
		for route: Dictionary in HSVaultRoutes.routes_for_seed(layout_seed):
			for step: Dictionary in route.steps:
				if str(step.done.kind) == "escaped":
					continue
				assert_has(HSDevVaultRouteRun.DRIVEN, str(step.id), "seed %d %s: %s has a driver" % [layout_seed, route.id, step.id])
	# And DRIVEN is what _drive's match really has (a label per id).
	var src := FileAccess.get_file_as_string("res://scripts/levels/high_street/hs_dev_vault_route_run.gd")
	var drive := src.substr(src.find("static func _drive("))
	for id: String in HSDevVaultRouteRun.DRIVEN:
		assert_true(drive.contains('		"%s"' % id) or drive.contains(', "%s"' % id), "_drive has a branch for %s" % id)
