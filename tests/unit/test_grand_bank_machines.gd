extends GutTest
## Grand Bank stage 2 (#352): the bank-day clock and its time-lock schedules,
## the cash hoist and the dumbwaiter, the bullion cart, the crew's keyring,
## the loot's total and the level's pacing (the fixed score line, the longer
## police timer), and that the small maps' pacing hasn't changed.

const HeistScript := preload("res://scripts/gameplay/heist.gd")
const B1 := -3.7
const B2 := -7.4

var heist
var lvl: GrandBankLevel
var me: Node3D


func before_all() -> void:
	heist = HeistScript.new()
	add_child(heist)
	var players := Node3D.new()
	add_child(players)
	heist.players_root = players
	me = Node3D.new()
	me.name = str(multiplayer.get_unique_id())
	players.add_child(me)
	heist._swap_level("grand_bank")
	lvl = heist.level


func after_all() -> void:
	var players: Node = heist.players_root
	remove_child(heist)
	heist.free()
	players.free()
	await wait_physics_frames(2)


func before_each() -> void:
	heist.reset_state()
	heist.start_heist()
	heist.unmasked_ids = PackedInt32Array()
	me.global_position = Vector3(40, 0, 40)
	for t in heist.get_tools():
		t.carried_by = 0


func _id() -> int:
	return me.name.to_int()


# --- The clock -----------------------------------------------------------------------------

func test_clock_phases() -> void:
	assert_eq(BankClock.phase_at(0.0), BankClock.Phase.OPEN)
	assert_eq(BankClock.phase_at(BankClock.OPEN_END), BankClock.Phase.CLOSING, "5:00: closing")
	assert_eq(BankClock.phase_at(BankClock.NIGHT), BankClock.Phase.NIGHT, "5:04: night")
	assert_eq(BankClock.face(0.0), "4:45")
	assert_eq(BankClock.face(BankClock.OPEN_END), "5:00")
	assert_eq(BankClock.face(BankClock.NIGHT), "5:04")
	assert_eq(BankClock.face(360.0), "4:52", "the first twelve minutes are the bank's last fifteen")


func test_clock_schedules() -> void:
	# 0: 45 s every 4 min.
	assert_false(BankClock.scheduled_open(0, 239.0))
	assert_true(BankClock.scheduled_open(0, 240.0))
	assert_true(BankClock.scheduled_open(0, 284.0))
	assert_false(BankClock.scheduled_open(0, 286.0))
	assert_true(BankClock.scheduled_open(0, 480.0 + 10.0), "every four minutes")
	# 1: 30 s every 3 min.
	assert_true(BankClock.scheduled_open(1, 180.0 + 29.0))
	assert_false(BankClock.scheduled_open(1, 180.0 + 31.0))
	# 2: one 90 s window at minute 6.
	assert_true(BankClock.scheduled_open(2, 360.0 + 89.0))
	assert_false(BankClock.scheduled_open(2, 720.0 + 10.0), "only once")
	# Never at night: the time lock seals.
	for s in 3:
		assert_false(BankClock.scheduled_open(s, BankClock.NIGHT + 1.0), "schedule %d sealed at night" % s)
	assert_eq(BankClock.next_window(0, 100.0), 140.0)
	assert_eq(BankClock.next_window(2, 500.0), INF, "schedule 2's window has passed")


func test_clock_ticks_only_while_the_heist_runs_and_winds_once() -> void:
	var c := lvl.clock
	c._physics_process(1.0)
	assert_almost_eq(c.elapsed, 1.0, 0.001)
	assert_true(c.wind(_id()))
	assert_almost_eq(c.bank_time(), 1.0 + BankClock.WIND_JUMP, 0.001, "closing time comes sooner")
	assert_false(c.wind(_id()), "once a heist")
	# #429: the works catch up a minute later, then the wound window.
	if not BankClock.scheduled_open(c.schedule, c.bank_time()):
		assert_false(c.window_open(), "wound: not yet")
		assert_almost_eq(c.seconds_to_window(), minf(BankClock.WIND_DELAY, BankClock.next_window(c.schedule, c.bank_time())), 0.01)
	c.elapsed = 1.0 + BankClock.WIND_DELAY + 0.5
	assert_true(c.window_open(), "90 s on: the time lock opens")
	c.elapsed = 1.0 + BankClock.WIND_DELAY + BankClock.WIND_WINDOW + 1.0
	assert_eq(c.window_open(), BankClock.scheduled_open(c.schedule, c.bank_time()), "the wound window is over")
	heist.reset_state()
	assert_eq(c.elapsed, 0.0, "Play again: back to 4:45")
	assert_false(c.was_wound())
	c._physics_process(1.0)
	assert_eq(c.elapsed, 0.0, "staging: the clock doesn't run")


func test_wall_clocks_show_the_time_lock() -> void:
	assert_gte(lvl.clock.faces.size(), 8, "a clock in every district the crew passes")
	assert_string_contains(lvl.clock.wall_text(), "4:45")


# --- The lifts -----------------------------------------------------------------------------

func _run_lift(l: LootLift, seconds: float) -> void:
	var t := 0.0
	while t < seconds and l.moving:
		l._physics_process(0.1)
		t += 0.1


func test_lift_rules() -> void:
	var ys: Array[float] = [B2, B1, 0.0]
	assert_almost_eq(LootLift.travel_time(ys, 0, 2, 12.0), 24.0, 0.01, "12 s a storey")
	assert_eq(LootLift.send_to(0, 3), 2, "send: up to the street's side")
	assert_eq(LootLift.send_to(2, 3), 0, "from the top: back down")
	assert_eq(LootLift.send_to(3, 4, 1), 1, "the dumbwaiter's top sends to its home stop")


func test_hoist_carries_loot_not_people() -> void:
	var h := lvl.hoist
	assert_eq(h.at_stop(), 0, "it waits at the vault level")
	var bag = lvl.find_child("VaultCash1", true, false)
	bag.global_position = Vector3(h.center.x, B2 + 0.25, h.center.z)
	me.global_position = Vector3(h.center.x, B2, h.center.z)
	assert_eq(h.go(2), "aboard", "it won't leave with someone on it")
	me.global_position = Vector3(14, B2, -39)
	assert_eq(h.go(2), "")
	var spots := []
	var on_event := func(kind: String, d: Dictionary) -> void:
		if kind == "lift_arrived":
			spots.append(d.get("spot"))
	lvl.heist.heist_event.connect(on_event)
	_run_lift(h, 30.0)
	lvl.heist.heist_event.disconnect(on_event)
	assert_eq(h.at_stop(), 2, "it arrived at the car bay")
	assert_eq(spots.size(), 1, "one ding")
	if spots.size() == 1:  # #444: the bell rings at the car, so Sfx plays it there
		assert_eq(typeof(spots[0]), TYPE_VECTOR3)
		assert_almost_eq(Vector2(spots[0].x, spots[0].z).distance_to(Vector2(h.center.x, h.center.z)), 0.0, 0.01, "at the car")
		assert_almost_eq(float(spots[0].y), 1.0, 0.05, "a metre above the car bay's floor")
	assert_almost_eq(bag.global_position.y, 0.25, 0.05, "the bag rode up")
	bag.reset()


func test_hoist_panel_calls_and_sends() -> void:
	var p: LiftPanel = lvl.obstacles["hoist_panel_g"]
	me.global_position = Vector3(17, 0, -36.8)
	assert_string_contains(p.get_interaction("hoist_panel_g", _id()).prompt, "Call the hoist")
	p.request_interact("hoist_panel_g")
	assert_true(lvl.hoist.moving)
	_run_lift(lvl.hoist, 30.0)
	assert_eq(lvl.hoist.at_stop(), 2)
	assert_string_contains(p.get_interaction("hoist_panel_g", _id()).prompt, "Send the hoist")


func test_dumbwaiter_one_bag_at_a_time() -> void:
	var dw := lvl.dumbwaiter
	var bag = lvl.find_child("TellerDrawer1", true, false)
	bag.carried_by = _id()
	me.global_position = Vector3(-18.3, 0, -43.5)
	var p: LiftPanel = lvl.obstacles["dumbwaiter_1"]
	assert_string_contains(p.get_interaction("dumbwaiter_1", _id()).prompt, "Put it in the dumbwaiter")
	p.request_interact("dumbwaiter_1")
	assert_eq(bag.carried_by, 0)
	assert_false(dw.has_room(), "one bag at a time")
	assert_eq(dw.go(3), "")
	_run_lift(dw, 30.0)
	assert_eq(dw.at_stop(), 3)
	assert_almost_eq(bag.global_position.y, 7.4 + 0.25, 0.05, "out at executive dining")
	assert_true(dw.has_room())
	bag.reset()


func test_dumbwaiter_refuses_gold() -> void:
	var bar = lvl.find_child("GoldBar1", true, false)
	bar.locked = false
	bar.carried_by = _id()
	me.global_position = Vector3(-18.3, 0, -43.5)
	var p: LiftPanel = lvl.obstacles["dumbwaiter_1"]
	assert_eq(p.get_interaction("dumbwaiter_1", _id()).prompt, "A gold bar is too heavy for the dumbwaiter")
	bar.reset()


# --- The cart and the gold -------------------------------------------------------------------

func test_gold_bar_is_a_crawl_and_cannot_be_thrown() -> void:
	var bar = lvl.find_child("GoldBar1", true, false)
	bar.locked = false
	bar.carried_by = _id()
	assert_eq(heist.carry_speed(_id(), 3.4), 1.7, "by hand: a crawl")
	assert_false(HeistScript.throwable(bar))
	bar.reset()


func test_cart_takes_six_bars_and_secures_them_in_the_van() -> void:
	var cart: BullionCart = lvl.cart
	me.global_position = cart.global_position + Vector3(1, 0, 0)
	var bars: Array = []
	for i in 7:
		var bar = lvl.find_child("GoldBar%d" % (i + 1), true, false) if i < 8 else null
		bar.locked = false
		bar.carried_by = _id()
		cart.request_interact("hand_truck")
		bars.append(bar)
		if i < BullionCart.CAPACITY:
			assert_eq(bar.carried_by, 0, "bar %d on the cart" % (i + 1))
	assert_eq(cart.cargo.size(), BullionCart.CAPACITY, "six bars")
	assert_eq(bars[6].carried_by, _id(), "the seventh stays in your hands")
	assert_true(cart.get_interaction("hand_truck", _id()).get("info_only", false), "the cart is full")
	bars[6].carried_by = 0
	# Wheel it into the green zone (the walk there is the dev run's): the lot is secured.
	# On the pavement short of it (z 9 was inside the old van; the dispatch van's cargo counts, #395).
	cart.global_position = Vector3(0, 0, 3.0)
	me.global_position = Vector3(0, 0, 2.5)
	cart.grab(_id())
	cart._physics_process(0.016)
	assert_eq(cart.cargo.size(), BullionCart.CAPACITY, "outside the zone: still on the cart")
	assert_almost_eq(heist.carry_speed(_id(), 3.4), BullionCart.CRAWL, 0.001, "six bars alone: a crawl (#506)")
	me.global_position = Vector3(0, 0, 5.5)
	var before: int = heist.cash
	cart._physics_process(0.016)
	assert_eq(heist.cash - before, BullionCart.CAPACITY * 5000, "six bars secured")
	assert_eq(cart.cargo.size(), 0)


func test_cart_refuses_the_statue_and_the_hoist_waits_for_riders() -> void:
	var statue = lvl.find_child(FounderStatue.NODE_NAME, true, false)
	assert_false(BullionCart.takes(statue), "the Founder's Statue is its own encounter")
	assert_true(BullionCart.takes(lvl.find_child("GoldBar1", true, false)))
	var h := lvl.hoist
	me.global_position = Vector3(12, B2, -39)
	assert_eq(h.go(2), "")
	h._physics_process(1.0)
	var y := h.car_y
	me.global_position = Vector3(h.center.x, y, h.center.z)  # hopped on as it left
	h._physics_process(1.0)
	assert_eq(h.car_y, y, "it waits: it carries loot, not people")
	me.global_position = Vector3(12, B2, -39)
	h._physics_process(1.0)
	assert_gt(h.car_y, y, "off again, it goes on")
	h.reset()


func test_cart_rides_the_hoist() -> void:
	var cart: BullionCart = lvl.cart
	var h := lvl.hoist
	cart.global_position = Vector3(h.center.x, B2, h.center.z)
	me.global_position = Vector3(12, B2, -39)
	assert_eq(h.go(2), "")
	_run_lift(h, 30.0)
	assert_almost_eq(cart.global_position.y, 0.0, 0.05, "the cart came up to the car bay")
	cart.reset()


# --- Drawing ---------------------------------------------------------------------------------

func test_district_storeys() -> void:
	assert_eq(GBDistricts.camera_storey(-3.7 + 1.6), -1, "standing on B1")
	assert_eq(GBDistricts.camera_storey(-1.0 + 1.6), 0, "near the top of the stair down: still G")
	assert_eq(GBDistricts.storey_of(B1 + 2.6), -1, "a wall clock high on B1's wall is on B1")
	assert_eq(GBDistricts.storey_of(B2 - 0.075), -2, "the hoist's platform at B2")
	assert_eq(GBDistricts.storey_of(3.7 + 1.7), 1, "the master clock")


# --- Keys, loot, pacing ---------------------------------------------------------------------

func test_keyring() -> void:
	assert_false(lvl.keyring.has_key("badge"))
	assert_true(lvl.keyring.give("badge", _id()))
	assert_false(lvl.keyring.give("badge", _id()), "once")
	heist.reset_state()
	assert_false(lvl.keyring.has_key("badge"), "Play again: no keys")


func test_loot_is_about_156k() -> void:
	var total := GBLoot.total(lvl.bags)
	# Stage 4 (#354): the forty deposit boxes' cash (by seed) replaced stage 2's
	# twelve $1,000 boxes; the chandelier's crystals and the ATM's payouts are new.
	var boxes := 0
	for r: Dictionary in lvl.set_pieces.roulette.rolls:
		boxes += int(r.value)
	var extra := Chandelier.CRYSTALS * Chandelier.CRYSTAL_VALUE + GBGags.ATM_PAYOUTS * GBGags.ATM_VALUE
	assert_eq(total, 156000 - 12000 + boxes + extra, "the spec's loot table, all of it, with stage 4's set pieces")
	assert_between(total, 145000, 180000, "still about the spec's $156,000")
	assert_eq(lvl.bags.filter(func(b) -> bool: return b.get("kind") == "gold").size(), 8)


func test_pacing_and_the_fixed_score_line() -> void:
	assert_eq(heist.police_time(), 180.0, "Normal: the Head Office's own, longer timer")
	heist.difficulty = "hard"
	assert_eq(heist.police_time(), 140.0)
	heist.difficulty = "normal"
	assert_eq(heist.score_line(), 15000, "solo: $15,000")
	assert_eq(Pacing.score_line(GrandBankLevel.PACING, 2), 20000)
	assert_eq(Pacing.score_line(GrandBankLevel.PACING, 3), 25000)
	assert_eq(Pacing.score_line(GrandBankLevel.PACING, 4), 25000, "four: the three-player line")
	assert_eq(Pacing.score_line({}, 3), -1, "no table: the usual share of the loot")


func test_small_maps_pacing_unchanged() -> void:
	for tier in ["easy", "normal", "hard"]:
		assert_eq(Pacing.tier_value({}, "police", tier), float(Difficulty.value(tier, "police")))
		assert_eq(Pacing.tier_value({}, "assault", tier), float(Difficulty.value(tier, "assault")))
	assert_eq(Pacing.value({}, "wave_interval", Police.WAVE_INTERVAL), Police.WAVE_INTERVAL)
	var bank := Levels.create("bank")
	assert_eq(bank.pacing(), {}, "the bank overrides nothing")
	assert_eq(bank.layer_routes(), [] as Array[Dictionary])
	bank.free()
	var ctx := {"state": Progression.STATE_ESCAPED, "cash": 10000, "crew_ids": [1], "escaped_ids": [1],
		"job_exists": true, "job_done": true, "job_name": "x", "heist_seconds": 200.0}
	var small := Progression.payout(1, ctx)
	ctx["job_bonus"] = 4000.0
	ctx["full_pay_time"] = 360.0
	var grand := Progression.payout(1, ctx)
	assert_gt(small.total, 0)
	assert_ne(small.total, grand.total, "the Grand Bank's job bonus and full-pay length apply only through ctx")
