extends GutTest
## Layout variants (#81): a seed the host shares picks each level's options and,
## when odd, mirrors the target left to right. Seed 0 is the original layout.

const HeistScript := preload("res://scripts/gameplay/heist.gd")

var heist


func before_each() -> void:
	heist = HeistScript.new()
	add_child_autofree(heist)
	heist.players_root = Node3D.new()
	add_child_autofree(heist.players_root)


func _build(level_id: String, s: int) -> void:
	heist.layout_seed = s
	heist._swap_level(level_id)


func _snapshot() -> Dictionary:
	var out := {}
	for n in heist.level.guards + heist.level.cameras + heist.level.bags + heist.level.civilians:
		out[str(n.name)] = n.position
	for id in heist.level.obstacles:
		out["obstacle:" + id] = heist.level.obstacles[id].position
	return out


## Every option (name, count) any level uses: add new ones here. A big map
## lists only its own (#259): requiring every level's options to match would
## build hundreds of its large layouts to find a matching odd seed.
const OWN_CHOICES := {"chemical": [["guards", 2], ["loot", 2], ["dock", 2]],
	"bank": [["guards", 2], ["loot", 2], ["upper", 2], ["skylight", 2]],
	"jewelry": [["guards", 2], ["cases", 3], ["star", 3], ["strongroom", 3], ["posts", 3], ["stair", 2]],
	"casino": [["guards", 2], ["cage", 2], ["skylight", 2], ["reserve", 3], ["posts", 3]],
	"museum": [["guards", 2], ["cases", 3], ["painting", 3], ["stairwell", 2], ["balcony", 2], ["upper", 2], ["crowd", 2]],
	"mansion": [["guards", 2], ["cases", 3], ["safe", 2], ["balcony", 3], ["party", 2], ["cellar", 2]],
	"marina": [["guards", 2], ["moored", 2], ["gangway", 2], ["safe", 3], ["deck", 2]],
	"depot": [["guards", 2], ["jackpot", 3], ["fence", 2], ["vault", 2], ["post", 3]],
	# The Head Office (stage 6): every choice() it makes (GBLayers, GBLoot, GBPopulation, GBVariants).
	"grand_bank": [["vault_lock", 3], ["timelock", 3], ["cash", 4], ["second_key", 3], ["lane_guard", 3], ["shift_change", 2],
		["president", 2], ["reno", 3], ["shortcuts", 20], ["tunnel", 2], ["tubes", 2], ["cams_down", 6], ["shift", 2]],
	# The High Street Branch (#624): its picks are HSRoomRoles.choices_for_seed's (see _choices).
	"high_street": []}


func _choices() -> Array:
	var out := []
	if heist.level_id == "high_street":
		var ch := HSRoomRoles.choices_for_seed(heist.level.built_seed)
		return [ch.digit_room, ch.cutters]
	for pair in OWN_CHOICES.get(heist.level_id, [["guards", 2], ["loot", 2], ["cases", 3], ["cage", 2], ["jackpot", 3]]):
		out.append(heist.level.choice(pair[0], pair[1]))
	return out


func test_seed_zero_is_the_original_layout() -> void:
	_build("bank", 0)
	assert_false(heist.level.mirrored)
	assert_eq(heist.level.choice("guards", 2), 0)
	assert_eq(heist.level.obstacles.vault.position.x, 8.0, "the vault where it always was")


func test_same_seed_same_layout() -> void:
	for id in Levels.ORDER:
		_build(id, 4821)
		var a := _snapshot()
		_build(id, 4821)
		assert_eq(_snapshot(), a, id)


func test_odd_seeds_mirror_everything() -> void:
	for id in Levels.ORDER:
		_build(id, 2)  # even: not mirrored
		var plain := _snapshot()
		var plain_choices := _choices()
		# Find an odd seed with the same option picks, so only the mirror differs.
		var odd := 3
		while true:
			_build(id, odd)
			if _choices() == plain_choices:
				break
			odd += 2
		assert_true(heist.level.mirrored, id)
		var flipped := _snapshot()
		for k in plain:
			if not flipped.has(k) or k == "JobItem":
				continue  # the job's item (#227) follows the seed's job, not its mirror
			assert_almost_eq(flipped[k].x, -plain[k].x, 0.001, "%s %s" % [id, k])
			assert_almost_eq(flipped[k].z, plain[k].z, 0.001, "%s %s" % [id, k])


func test_mirrored_hostage_area_and_cameras() -> void:
	_build("jewelry", 0)
	var area: AABB = heist.level.hostage_area()
	var yaw: float = heist.level.cameras[0].base_yaw
	_build("jewelry", 1)
	var m: AABB = heist.level.hostage_area()
	assert_almost_eq(m.get_center().x, -area.get_center().x, 0.001)
	assert_almost_eq(heist.level.cameras[0].base_yaw, -yaw, 0.001)


func test_options_change_something() -> void:
	# Across a handful of seeds the bank's routes and the store's jackpot both vary.
	var hall_starts := {}
	var jackpots := {}
	for s in [2, 4, 6, 8, 10, 12, 14, 16]:
		_build("bank", s)
		hall_starts[heist.level.get_node("GuardHall").position] = true
		_build("jewelry", s)
		for b in heist.level.bags:
			if b.value == 3000:
				jackpots[b.name] = true
	assert_gt(hall_starts.size(), 1, "two guard route sets in use")
	assert_gt(jackpots.size(), 1, "the jackpot case moves")


func test_every_variant_keeps_loot_inside_the_building() -> void:
	for id in Levels.ORDER:
		for s in range(0, 12):
			_build(id, s)
			# Inside the target, north of the street: the small maps' building, or a
			# big map's own ground (#259).
			var g: AABB = heist.level.ground()
			var big: bool = OWN_CHOICES.has(id)
			var half := maxf(-g.position.x, g.end.x) if big else 16.0
			var deep := g.position.z if big else -30.0
			for b in heist.level.bags:
				assert_between(absf(b.position.x), 0.0, half, "%s seed %d %s" % [id, s, b.name])
				assert_between(b.position.z, deep, 0.0, "%s seed %d %s" % [id, s, b.name])
				if b.position != Job.HIDDEN:  # a frisk job's item waits off the map until frisked
					assert_between(b.position.y, heist.level.lowest_floor(), Storey.y(3) + 2.0, "%s seed %d %s: in the building's height" % [id, s, b.name])


func test_restart_with_a_new_seed_rebuilds() -> void:
	heist.reset_state()
	var before: Level = heist.level
	heist.restart_heist(7)
	assert_eq(heist.layout_seed, 7)
	assert_ne(heist.level, before)
	assert_true(heist.level.mirrored)
	assert_eq(heist.level.built_seed, 7)


func test_layout_shown_at_the_end() -> void:
	_build("bank", 7)
	assert_eq(heist.layout_text(), "Layout 7 (mirrored)")


func test_hostage_zone_drawn_where_it_counts() -> void:
	for s in [0, 1]:
		_build("bank", s)
		var area: AABB = heist.level.hostage_area()
		var label: Label3D = heist.level.get_node("HostageLabel")
		assert_almost_eq(label.position.x, area.get_center().x, 0.01, "seed %d" % s)
