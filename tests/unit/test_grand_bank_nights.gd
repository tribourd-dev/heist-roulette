extends GutTest
## The Grand Bank's eight bank nights (stage 6, #356; BankNights.GB_IDS,
## scripts/levels/grand_bank/nights/): the seeded pick, and each night built
## into a real heist.gd on the Head Office with its effect checked.

const HeistScript := preload("res://scripts/gameplay/heist.gd")


class FakePlayer extends Node3D:
	var crouching := false

	func respawn(pos: Vector3, _yaw := 0.0) -> void:
		global_position = pos


var heist: Node
var nights: BankNights
var lvl: GrandBankLevel
var me: Node3D
var my_id := 1


func after_each() -> void:
	Network.dev_night = ""
	if heist != null and is_instance_valid(heist):
		heist.get_parent().remove_child(heist)
		heist.free()
		heist = null
		await wait_physics_frames(2)


## A real heist on the Grand Bank with night `id` forced.
func _make(id: String, layout_seed := 0) -> void:
	Network.dev_night = id
	heist = HeistScript.new()
	heist.layout_seed = layout_seed
	add_child(heist)
	heist.players_root = Node3D.new()
	heist.add_child(heist.players_root)
	heist._swap_level("grand_bank")
	lvl = heist.level as GrandBankLevel
	my_id = multiplayer.get_unique_id()
	me = FakePlayer.new()
	me.name = str(my_id)
	heist.players_root.add_child(me)
	me.global_position = Vector3(0, 0, 3)
	nights = heist.get_nights()
	nights.process_mode = Node.PROCESS_MODE_DISABLED  # the tests step it
	for n in heist.get_guards() + heist.get_civilians() + heist._cameras:
		n.process_mode = Node.PROCESS_MODE_DISABLED
	heist.reset_state()


func _run_to_on() -> void:
	heist.heist_seconds = nights.night.fire_at
	nights.night.tick(0.1)
	nights.night.tick(nights.night.warn_time() + 0.1)
	if nights.stage == BankNights.Stage.WARN:
		nights.night.tick(0.1)


func _guard(n: String) -> Node3D:
	for g in lvl.guards:
		if str(g.name) == n:
			return g
	return null


# --- The pick ---------------------------------------------------------------------------

func test_the_pick_on_the_head_office() -> void:
	assert_eq(BankNights.pick("grand_bank", 0), "", "the original layout has none")
	assert_eq(BankNights.pick("grand_bank", 1), "")
	var seen := {}
	for s in range(2, 202):
		var id := BankNights.pick("grand_bank", s)
		assert_true(id in BankNights.GB_IDS, "seed %d has a Grand Bank night" % s)
		seen[id] = true
		assert_eq(BankNights.pick("grand_bank", s - s % 2), BankNights.pick("grand_bank", s - s % 2 + 1), "a mirror has its twin's night")
	assert_eq(seen.size(), BankNights.GB_IDS.size(), "all eight turn up")
	for id in BankNights.GB_IDS:
		assert_eq(BankNights.pick("grand_bank", 0, id), id, "--night=%s" % id)
		var n := BankNights.make(id, "grand_bank")
		assert_not_null(n, id)
		assert_eq(n.id(), id)
		assert_ne(n.brief(), "", "%s has a brief line" % id)
	assert_eq(BankNights.pick("grand_bank", 0, "party"), "", "the small bank's nights aren't the Head Office's")
	assert_true(BankNights.make("fire_drill", "grand_bank") is GBNightFireDrill)
	assert_true(BankNights.make("fire_drill") is NightFireDrill and not BankNights.make("fire_drill") is GBNightFireDrill, "the bank keeps its own")


# --- Each night -------------------------------------------------------------------------

func test_armoured_car_opens_the_bay_at_minute_three() -> void:
	await _make("armoured_car")
	assert_not_null(lvl._nav.get_node_or_null("ArmouredCar"))
	var bonus := lvl.bags.filter(func(b: Node3D) -> bool: return b.get_meta("bonus", false))
	assert_eq(bonus.size(), GBNightArmouredCar.BAGS, "the car's bags (the take, not the line)")
	heist.state = heist.State.CASING
	nights.night.start(RandomNumberGenerator.new())
	assert_eq(nights.night.fire_at, GBNightArmouredCar.ROLLER_AT)
	_run_to_on()
	assert_true(lvl.obstacles["roller_door"].open, "the roller door is up")
	var delivery := nights.night as GBNightArmouredCar
	delivery.show(3.0)
	assert_gt(absf(delivery._latches[0].rotation.z), 1.0, "cargo latch releases")
	assert_gt(absf(delivery._cargo_doors[0].rotation.y), 1.4, "rear doors swing open")
	assert_gt(delivery._ramp.rotation.x, 0.0, "ramp lowers after the doors")
	heist.heist_seconds += GBNightArmouredCar.ROLLER_OPEN + 1.0
	nights.night.tick(GBNightArmouredCar.ROLLER_OPEN + 1.0)
	nights.night.tick(0.1)
	assert_false(lvl.obstacles["roller_door"].open, "and down again")
	delivery.show(3.0)
	assert_almost_eq(delivery._cargo_doors[0].rotation.y, 0.0, 0.001)
	assert_almost_eq(delivery._ramp.rotation.x, -PI / 2.0, 0.001)


func test_fire_drill_at_minute_five_for_ninety_seconds() -> void:
	await _make("fire_drill")
	assert_true(nights.night is GBNightFireDrill)
	nights.night.start(RandomNumberGenerator.new())
	assert_almost_eq(nights.night.fire_at, GBNightFireDrill.FIRE_AT, GBNightFireDrill.JITTER)
	assert_eq(nights.night.duration(), GBNightFireDrill.DURATION_GB)


func test_founders_day_moves_the_top_floor_to_the_statue() -> void:
	await _make("founders_day")
	assert_not_null(lvl.get_node_or_null("ChampagneTower"), "a champagne tower to knock over")
	var g := _guard("GuardExec")
	assert_lt(absf(g.global_position.y), 0.5, "the executive floor's guard is in the hall")


func test_night_shift_covers_noise_in_the_wing() -> void:
	await _make("night_shift")
	var shift := nights.night as GBNightNightShift
	var inside := shift.zone().get_center()
	inside.y = shift.zone().position.y + 0.2
	assert_true(lvl.masks_noise(inside, 9.0), "a 9 m noise in the wing is covered")
	assert_false(lvl.masks_noise(inside, 12.0), "a 12 m one isn't")
	assert_false(lvl.masks_noise(Vector3(0, 0.2, -10), 9.0), "nor anything in the hall")


func test_audit_opens_the_vault_and_shuts_it_when_clear() -> void:
	await _make("audit")
	heist.state = heist.State.CASING
	nights.night.start(RandomNumberGenerator.new())
	_run_to_on()
	assert_true(lvl.vault_door.open, "minute 4: the door stands open")
	me.global_position = Vector3(0, -7.4, -15)  # in the vault
	heist.heist_seconds += GBNightAudit.OPEN_FOR + 1.0
	nights.night.tick(GBNightAudit.OPEN_FOR + 1.0)
	if heist.get_free_players().has(me):
		assert_true(lvl.vault_door.open, "not shut on someone inside")
	me.global_position = Vector3(0, 0, 3)
	nights.night.tick(0.1)
	assert_false(lvl.vault_door.open, "shut once the vault's clear")


func test_mail_day_returns_to_sender_and_has_a_key_card() -> void:
	await _make("mail_day")
	var bag: Node3D = lvl.bags.filter(func(b: Node3D) -> bool: return String(b.name).begins_with("TellerDrawer"))[0]
	bag.position = lvl._m(Vector3(-28.95, 0.25, -34.0))  # in the mail cage
	var n := (nights.night as GBNightMailDay).empty_cage()
	assert_eq(n, 1)
	assert_eq(bag.position, bag.home, "returned to sender")
	assert_false(nights.night.offer(GBNightMailDay.TARGET, my_id).is_empty())
	nights.night.use(GBNightMailDay.TARGET, my_id)
	assert_true(lvl.keyring.has_key("badge"), "the driver's card: a staff badge")
	assert_true(nights.night.offer(GBNightMailDay.TARGET, my_id).is_empty(), "once")


func test_mail_day_warns_through_the_synced_timeline_and_keeps_locked_loot() -> void:
	# QA (gb-grand): the banner read the host-only heist_seconds, so clients never
	# saw it; and loot that starts locked away has no reachable home to go back to.
	await _make("mail_day")
	var md := nights.night as GBNightMailDay
	md.start(RandomNumberGenerator.new())
	assert_eq(md.banner(), "", "no warning before the last minute")
	nights.stage = BankNights.Stage.WARN  # what a client gets from the host's sync
	nights.left = 42.0
	assert_string_contains(md.banner(), "42", "every peer counts down from the synced stage")
	var bar: Node3D = lvl.bags.filter(func(b: Node3D) -> bool: return String(b.name).begins_with("GoldBar"))[0]
	bar.locked = false
	bar.position = lvl._m(Vector3(-28.95, 0.25, -34.0))  # passed out through the bars, stashed in the cage
	var at := bar.position
	nights.stage = BankNights.Stage.WAIT
	heist.heist_seconds = GBNightMailDay.EMPTY_AT
	for i in 3:
		md.tick(GBNightMailDay.WARN / 2.0 + 0.1)
	assert_eq(nights.stage, BankNights.Stage.OVER, "the van has gone")
	assert_eq(bar.position, at, "a bar's home is behind the bullion cage's bars: it stays in the mail cage")
	assert_eq(md.banner(), "")


func test_night_shift_posts_clear_of_the_polish_islands() -> void:
	# QA (gb-grand): with the renovation in the deposit hall (seed 4) the lane
	# guard was posted into a polish island. The polish now keeps clear of the
	# night's own posts.
	var Dressing := preload("res://tests/unit/test_grand_bank_dressing.gd")
	for layout_seed in [4, 5]:
		await _make("night_shift", layout_seed)
		var boxes := []
		for row: Array in GBPolishRooms.last_rows:
			boxes.append([GBPolishRooms.box_of(row), "%s %s" % [row[1], row[2]], int(row[0])])
		for row: Array in GBPolish.last_rows:
			boxes.append([GBPolish.clutter_box(row), "%s %s" % [row[1], row[2]], int(row[0])])
		for g in lvl.guards:
			for w: Vector3 in g.waypoints:
				var p := Vector3(-w.x, w.y, w.z) if lvl.mirrored else w
				for b: Array in boxes:
					if absf(p.y - Storey.y(b[2])) < 0.5:
						var box: AABB = b[0]
						var d := Dressing.seg_rect(p, p, Rect2(box.position.x, box.position.z, box.size.x, box.size.z))
						assert_gt(d, 0.9, "seed %d: %s's post %s clears %s" % [layout_seed, g.name, p, b[1]])
		await after_each()


func test_every_nights_rounds_are_walkable() -> void:
	# #429: the guards walk their rounds in --dev-grand-run and in play; each
	# night that reposts a guard (the audit, the bodyguard, the armoured car's
	# beat, the drill...) leaves every round with a navmesh path, once it's on.
	for id in BankNights.GB_IDS:
		await _make(id)
		await wait_physics_frames(30)  # the navmesh
		if nights.night.fire_at >= 0.0:
			_run_to_on()
		# The navmesh as this night left it, really in the map: 30 frames weren't
		# always enough on a busy CI runner (an audit leg ended 1.7 m short, #437).
		await NavSettle.settle(lvl)
		var map: RID = lvl.get_world_3d().navigation_map
		for g in lvl.guards:
			if g.off_duty:
				continue
			var w: Array = g.waypoints
			for i in w.size():
				var path := NavigationServer3D.map_get_path(map, w[i], w[(i + 1) % w.size()], true)
				assert_false(path.is_empty(), "%s: %s leg %d has a path" % [id, g.name, i])
				if not path.is_empty():
					assert_lt(path[path.size() - 1].distance_to(w[(i + 1) % w.size()]), 1.0, "%s: %s leg %d reaches its end" % [id, g.name, i])
		for r in lvl.find_children("*", "NavigationRegion3D", true, false):
			(r as NavigationRegion3D).navigation_mesh = null  # CI: nothing to wait for but physics
		await after_each()


func test_president_in_on_normal_within_the_budget() -> void:
	await _make("president_in")
	assert_not_null(lvl.population.president, "he's in, on Normal too")
	assert_null(lvl.get_node_or_null("Customer6"), "a customer stays home to make room")
	for crew in [1, 2, 3, 4]:
		assert_lte(GBPopulation.planned_count(lvl, "normal", crew), GBPopulation.budget("normal"))
	assert_eq(lvl.population.president.wander.size(), GBNightPresidentIn.WALK.size(), "he walks his round")


func test_pest_control_tents_the_east_wing() -> void:
	await _make("pest_control")
	var off := 0
	for c in lvl.cameras:
		if str(c.name) in GBNightPestControl.CAMERAS:
			assert_true(c.broken, "%s off" % c.name)
			off += 1
	assert_eq(off, 3)
	nights.night.tick(0.1)
	assert_true(_guard("GuardDesk").off_duty, "nobody at the desk")
	assert_true(_guard("GuardBay").off_duty, "nor in the bay")
