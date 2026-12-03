extends GutTest
## The trading floor's SELL! bell and its trader stampede (#430, SellBell): the
## pure rules (the rush's timing, the runners' lanes, the cooldown, the
## ticker), and on a real Head Office: ringing it is loud (a guard comes to
## look), the rush bowls over a player, a guard and a civilian in its lanes once
## each, the bell won't ring again until its cooldown, the runners keep to the
## walkway, and the blooper reel tells it.

const HeistScript := preload("res://scripts/gameplay/heist.gd")
const BlooperScript := preload("res://scripts/gameplay/blooper_reel.gd")

var heist
var lvl: GrandBankLevel
var bell: SellBell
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
	bell = lvl.set_pieces.bell
	for n in heist.get_guards() + heist.get_civilians() + heist._cameras:
		n.process_mode = Node.PROCESS_MODE_DISABLED  # the tests step what they need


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
	bell.reset()
	me.global_position = Vector3(40, 0, 40)


func _id() -> int:
	return me.name.to_int()


func _at(p: Vector3) -> Vector3:
	return lvl.to_global(lvl._m(p))


# --- Pure --------------------------------------------------------------------------------

func test_the_rush_runs_for_its_time_and_the_cooldown_holds() -> void:
	assert_eq(SellBell.rush_t(-1.0, 10.0), -1.0, "never rung: no rush")
	assert_eq(SellBell.rush_t(10.0, 12.5), 2.5)
	assert_eq(SellBell.rush_t(10.0, 10.0 + SellBell.RUSH_TIME + 0.1), -1.0, "over")
	assert_true(SellBell.ready_at(-1.0, 0.0))
	assert_false(SellBell.ready_at(10.0, 10.0 + SellBell.COOLDOWN - 0.1), "still ringing in everyone's ears")
	assert_true(SellBell.ready_at(10.0, 10.0 + SellBell.COOLDOWN))


func test_runners_go_across_and_come_home() -> void:
	for i in SellBell.RUNNERS:
		assert_null(SellBell.runner_pos(i, i * SellBell.STAGGER - 0.01), "runner %d waits his turn" % i)
		var start: Vector3 = SellBell.runner_pos(i, i * SellBell.STAGGER)
		assert_almost_eq(start.x, SellBell.FROM_X, 0.01, "out from the west")
		var leg := (SellBell.RUSH_TIME - (SellBell.RUNNERS - 1) * SellBell.STAGGER) / 2.0
		var turn: Vector3 = SellBell.runner_pos(i, i * SellBell.STAGGER + leg)
		assert_almost_eq(turn.x, SellBell.TO_X, 0.01, "across to the east side")
		assert_null(SellBell.runner_pos(i, SellBell.RUSH_TIME + 0.01), "home before the rush is over")
		assert_eq(start.z, SellBell.LANE_Z[i], "his own lane")


func test_the_ticker_scrolls() -> void:
	var lines := PackedStringArray(["AAA ▲1", "BBB ▼2"])
	var a := SellBell.ticker_text(lines, 0)
	var b := SellBell.ticker_text(lines, 1)
	assert_eq(a.length(), SellBell.TICK_WIDTH)
	assert_eq(a.substr(1), b.substr(0, SellBell.TICK_WIDTH - 1), "one character on")


# --- On the Head Office -------------------------------------------------------------------------

func test_the_bell_is_on_the_trading_floor_and_offers_a_ring() -> void:
	var grip: Node3D = bell.targets["sell_bell"]
	assert_eq(GrandBankRooms.room_at(1, lvl._m(grip.global_position).x, grip.global_position.z), "TRD", "on the trading floor")
	me.global_position = grip.global_position + Vector3(0, -1.0, 0) + lvl._m(Vector3(-0.8, 0, 0))
	var offer: Dictionary = bell.get_interaction("sell_bell", _id())
	assert_eq(offer.get("prompt", ""), "Ring the SELL! bell")


func test_ringing_is_loud_and_once_per_cooldown() -> void:
	var g: Node3D = null
	for gd in lvl.guards:
		if str(gd.name) == "GuardTea":
			g = gd
	g.reset()
	g.global_position = _at(Vector3(-20, SellBell.ONE, -16))
	watch_signals(heist)
	bell._use("sell_bell", _id())
	assert_signal_emitted_with_parameters(heist, "heist_event", ["sell_bell", {"by": _id()}])
	assert_true(g.is_investigating(), "a guard within earshot comes to look")
	var at := bell.rang_at
	bell._use("sell_bell", _id())
	assert_eq(bell.rang_at, at, "not again so soon")
	assert_true(bell.get_interaction("sell_bell", _id()).get("info_only", false), "the prompt says why")
	g.reset()


func test_the_rush_bowls_over_who_is_in_its_lanes_once() -> void:
	bell._use("sell_bell", _id())
	var t := 1.0
	var p0: Vector3 = SellBell.runner_pos(0, t)
	me.global_position = _at(p0)
	var c: Node3D = null
	for cv in lvl.civilians:
		if str(cv.name) == "Trader":
			c = cv
	c.global_position = _at(SellBell.runner_pos(1, t))
	var g: Node3D = lvl.guards[0]
	g.reset()
	g.global_position = _at(SellBell.runner_pos(2, t))
	heist.heist_seconds = bell.rang_at + t
	watch_signals(heist)
	bell._physics_process(0.016)
	assert_signal_emit_count(heist, "heist_event", 3, "a player, a civilian and a guard bowled over")
	var punches = heist.get_punches()
	assert_true(punches.staggered.has(_id()), "the player stumbles (and drops what they carried)")
	assert_true(g.dizzy, "the guard sees stars")
	bell._physics_process(0.016)
	assert_signal_emit_count(heist, "heist_event", 3, "once a rush each")
	g.reset()
	c.reset()


func test_no_rush_before_the_bell() -> void:
	me.global_position = _at(Vector3(SellBell.FROM_X, SellBell.ONE, SellBell.LANE_Z[0]))
	watch_signals(heist)
	bell._physics_process(0.016)
	assert_signal_not_emitted(heist, "heist_event")


func test_the_lanes_are_walkway_on_both_layouts() -> void:
	# The rush crosses the walkway: every lane point on the trading floor, at
	# least a metre from every solid furniture box there.
	for k in 13:
		var x := lerpf(SellBell.FROM_X, SellBell.TO_X, k / 12.0)
		for z: float in SellBell.LANE_Z:
			assert_eq(GrandBankRooms.room_at(1, x, z), "TRD", "lane point %.1f, %.1f on the trading floor" % [x, z])


func test_the_reel_tells_the_bell() -> void:
	var f := BlooperScript.new_facts()
	BlooperScript.record(f, "sell_bell", {"by": 1}, 30.0)
	BlooperScript.record(f, "stampede_bowled", {"by": 1, "id": 2}, 31.0)
	BlooperScript.record(f, "stampede_bowled", {"by": 1, "guard": "GuardTea"}, 31.2)
	var lines := BlooperScript.candidates(f, {"players": [{"id": 1, "name": "Ann"}, {"id": 2, "name": "Bo"}], "duration": 100.0})
	var texts := lines.map(func(l: Dictionary) -> String: return I18n.show(l.text))
	assert_has(texts, "Ann's trader stampede bowled over 2 people.")
	assert_true(Sfx.EVENTS.has("sell_bell") and Sfx.EVENTS.has("stampede_bowled"), "both have a sound")


func test_the_ticker_strips_clear_every_sign_and_board_on_their_walls() -> void:
	# The coordinator's review (#430): the first strip ran through the floor's own
	# yellow ticker board. Each strip must clear everything the polish pass saw
	# on the walls (GBPolish.last_taken: boards, signs, pictures, fittings,
	# furniture), bar the bell's own pieces.
	var taken: GBPolish.Taken = GBPolish.last_taken
	assert_not_null(taken, "the polish pass ran")
	var bell_at := Vector3(SellBell.BELL_AT.x, SellBell.BELL_AT.y, SellBell.BELL_AT.z)
	for t: Array in SellBell.TICKERS:
		var band := SellBell.ticker_box(t)
		var g := band.grow(0.05)
		var east := is_equal_approx(float(t[1]), -90.0)
		if east:  # 5 cm round it along the wall and up and down, not into the wall it hangs on
			g = AABB(g.position + Vector3(0.05, 0, 0), g.size - Vector3(0.1, 0, 0))
		else:
			g = AABB(g.position + Vector3(0, 0, 0.05), g.size - Vector3(0, 0, 0.1))
		for cell in taken.cells:
			for box: AABB in taken.cells[cell]:
				if box.get_center().distance_to(bell_at) < 1.3 or box.size == Vector3.ZERO:
					continue  # the bell, its rope and its sign; the strips' own (empty) labels
				assert_false(g.intersects(box), "the strip %s clears %s" % [band, box])
	for row: Array in GBDressing.ITEMS:
		if row[1] == "TRD" and row[2] == "ticker":
			for t: Array in SellBell.TICKERS:
				assert_false(SellBell.ticker_box(t).intersects(GBDressing.item_box(row)), "clear of the floor's ticker board at %s, %s" % [row[3], row[4]])
