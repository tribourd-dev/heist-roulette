extends GutTest
## Three routes into the vault per seed (#465, vault-routes spec section 5 and
## A4): styles social, quiet and loud; 8 to 14 steps from a way in to the van;
## every layer 1-6 covered (or gone round); routes differ (Jaccard <= 0.4);
## prep steps on at least 3 storeys; every step's room available and every
## gate it names a real one; deterministic; short texts fit the HUD line.

const SEEDS := 20

var _gates := {}


func before_all() -> void:
	for r in GBRoutes.layer_routes():
		for g in r.gates:
			_gates[g] = true
	for a in GBWaysIn.approaches():
		for g in a.gates:
			_gates[g] = true


func _routes(s: int) -> Array[Dictionary]:
	return GBVaultRoutes.routes_for(GBRoomRoles.choices_for_seed(s))


func test_three_styles() -> void:
	for s in SEEDS:
		var rs := _routes(s)
		assert_eq(rs.map(func(r: Dictionary) -> String: return r.style), ["social", "quiet", "loud"])
		assert_eq(rs.map(func(r: Dictionary) -> String: return r.name), ["The Smooth Talk", "The Quiet Professional", "The Circus"])


func test_step_counts() -> void:
	for s in SEEDS:
		for r in _routes(s):
			var n: int = r.steps.size()
			assert_between(n, GBVaultRoutes.MIN_STEPS, GBVaultRoutes.MAX_STEPS, "seed %d %s: %d steps" % [s, r.id, n])
			assert_eq(r.steps[0].done.kind, "zone", "seed %d %s starts with a way in" % [s, r.id])
			assert_eq(r.steps[0].layer, 0)
			assert_eq(r.steps[-1].done.kind, "escaped", "and ends in the van")


func test_layers_covered() -> void:
	for s in SEEDS:
		for r in _routes(s):
			var covered := {}
			for st: Dictionary in r.steps:
				for l in GBVaultRoutes.layers_of(st):
					covered[l] = true
			for layer in range(1, 7):
				assert_true(covered.has(layer), "seed %d %s covers layer %d" % [s, r.id, layer])


func test_routes_differ() -> void:
	for s in SEEDS:
		var rs := _routes(s)
		for i in 3:
			for j in range(i + 1, 3):
				var jac := GBVaultRoutes.jaccard(GBVaultRoutes.ids(rs[i]), GBVaultRoutes.ids(rs[j]))
				assert_lte(jac, 0.4, "seed %d: %s vs %s" % [s, rs[i].id, rs[j].id])
	assert_eq(GBVaultRoutes.jaccard(["a", "b"], ["b", "c"]), 1.0 / 3.0)


func test_prep_spreads_out() -> void:
	for s in SEEDS:
		for r in _routes(s):
			var storeys := {}
			for st: Dictionary in r.steps:
				if st.get("prep", false):
					storeys[GBRoomRoles.ROWS[st.room].storey] = true
			assert_gte(storeys.size(), 3, "seed %d %s: prep on storeys %s" % [s, r.id, storeys.keys()])


func test_steps_available() -> void:
	for s in SEEDS:
		var ch := GBRoomRoles.choices_for_seed(s)
		for r in _routes(s):
			var seen := {}
			for st: Dictionary in r.steps:
				assert_true(GBRoomRoles.available_on(st.room, ch), "seed %d %s: %s's room %s" % [s, r.id, st.id, st.room])
				assert_false(seen.has(st.id), "a step once")
				seen[st.id] = true
				assert_false(st.has("when"), "no template plumbing in a step")
				if st.done.kind == "gate":
					assert_true(_gates.has(st.done.id), "seed %d %s: gate %s is a real way" % [s, r.id, st.done.id])
				if st.done.kind == "key":
					assert_true(GBKeyring.NAMES.has(st.done.id), st.done.id)
				if st.done.kind == "note":
					assert_true(GBKeyring.NOTES.has(st.done.id), st.done.id)
				if st.done.kind == "lever":
					assert_true(st.done.id in GBRoomRoles.LEVERS, st.done.id)
				if st.done.kind == "zone":
					assert_true(GBRoomRoles.ROWS.has(st.done.room), st.done.room)


func test_deterministic_and_short() -> void:
	for s in SEEDS:
		assert_eq(_routes(s), _routes(s), "seed %d" % s)
		for r in _routes(s):
			for st: Dictionary in r.steps:
				assert_lte(st.short.length(), GBVaultRoutes.SHORT_MAX, st.short)
				assert_gt(st.long.length(), st.short.length(), st.id)


func test_the_lock_decides_the_vault_steps() -> void:
	var dial := GBVaultRoutes.routes_for({"lock": "dial", "second_key": 0, "stores_cutters": 0, "inspection": 2})
	assert_true("st_manager" in GBVaultRoutes.ids(dial[0]))
	assert_true("st_swipe" in GBVaultRoutes.ids(dial[0]), "a late inspection: the badge")
	assert_true("qp_digits" in GBVaultRoutes.ids(dial[1]))
	assert_false("qp_cutters" in GBVaultRoutes.ids(dial[1]), "no cutters on the shelf tonight")
	var keys := GBVaultRoutes.routes_for({"lock": "keys", "second_key": 2, "stores_cutters": 1, "inspection": 0})
	assert_true("st_cabinet_brd" in GBVaultRoutes.ids(keys[0]), "the boardroom's box")
	assert_true("st_inspection" in GBVaultRoutes.ids(keys[0]), "an early inspection")
	assert_true("qp_spur" in GBVaultRoutes.ids(keys[1]))
	assert_true("qp_cutters" in GBVaultRoutes.ids(keys[1]))
	assert_true("ci_spur" in GBVaultRoutes.ids(keys[2]))


func test_on_the_level() -> void:
	var heist = preload("res://scripts/gameplay/heist.gd").new()
	add_child(heist)
	var players := Node3D.new()
	add_child(players)
	heist.players_root = players
	heist._swap_level("grand_bank")
	assert_eq(heist.level.vault_routes(), _routes(0), "the level's routes are its seed's")
	remove_child(heist)
	heist.free()
	var bank := BankLevel.new()
	assert_eq(bank.vault_routes(), [] as Array[Dictionary], "the Branch Office has none")
	bank.free()
	players.free()
	await wait_physics_frames(2)
