extends GutTest
## The Grand Bank's set pieces and smaller gags (stage 4, #354; spec section 5):
## each one's rules (pure), that every piece is built on both layouts with its
## blooper events wired to a sound and a reel line, and that the solid ones
## stand in their rooms, clear of every door.

const HeistScript := preload("res://scripts/gameplay/heist.gd")
const BlooperScript := preload("res://scripts/gameplay/blooper_reel.gd")
## Every blooper event the set pieces emit.
const EVENTS: Array[String] = ["door_jammed", "door_flung", "tube_sent", "tube_wrong_room", "polisher_runaway", "slipped",
	"conveyor_rode", "conveyor_reversed", "conveyor_jammed", "door_bonk", "chandelier_fell", "box_opened", "ledger_read",
	"clock_wound", "wheel_solo", "mantrap_squeezed", "hoist_stolen", "freezer_friend", "freezer_guard", "sign_edited",
	"detector_beep", "atm_thumped", "piano_played", "stacks_cranked", "laundry_hid"]
const DOOR_CLEAR := 0.9


func _level(seed_value: int) -> GrandBankLevel:
	var h: Node = HeistScript.new()
	h.layout_seed = seed_value
	add_child_autofree(h)
	h.players_root = Node3D.new()
	add_child_autofree(h.players_root)
	h._swap_level("grand_bank")
	return h.level


# --- Built on both layouts ---------------------------------------------------------------

func test_every_piece_is_built_and_mirrors() -> void:
	for seed_value in [0, 1]:
		var lvl := _level(seed_value)
		var sp := lvl.set_pieces
		assert_not_null(sp, "the set pieces on seed %d" % seed_value)
		if sp == null:
			continue
		assert_eq(sp.pieces.filter(func(p: GBSetPiece) -> bool: return not p is GBLever).size(), 10, "(the vault routes' levers aside) door, tubes, polisher, conveyor, chandelier, roulette, freezer, sign, gags, the SELL! bell (#430)")
		for p in sp.pieces:
			assert_true(p.is_in_group("interaction_providers"), "%s offers E" % p.name)
		var sign := -1.0 if seed_value % 2 == 1 else 1.0
		var station := sp.tubes.targets["tube:TLR"] as Node3D
		assert_almost_eq(station.global_position.x, TubeNetwork.STATIONS.TLR[0].x * sign, 0.01, "the teller station mirrors")
		assert_eq(sp.roulette.targets.size(), DepositRoulette.BOXES + 1, "forty boxes and the ledger")
		assert_true(lvl.obstacles.has("mail_flap"), "the conveyor's flap is a gate the level knows")
		assert_eq(sp.chandelier.crystals.size(), Chandelier.CRYSTALS)
		for c in sp.chandelier.crystals:
			assert_true(c.locked, "a crystal is locked until it falls")


func test_no_more_deposit_banks_and_the_roulette_cash_is_loot() -> void:
	var lvl := _level(0)
	assert_false(lvl.obstacles.has("deposit_bank_1"), "the roulette replaced stage 2's four banks")
	var cash := 0
	for b in lvl.bags:
		if String(b.name).begins_with("DepositCash"):
			cash += 1
			assert_true(b.locked and b.light, "%s: light, locked in its box" % b.name)
	assert_eq(cash, DepositRoulette.MIX.cash)


func test_every_event_has_a_sound_and_counts_for_the_reel() -> void:
	for e in EVENTS:
		assert_true(Sfx.EVENTS.has(e), "%s has an Sfx entry" % e)
	for e in ["door_flung", "chandelier_fell", "tube_wrong_room", "slipped", "conveyor_rode", "freezer_friend", "sign_edited"]:
		assert_true(BlooperScript.COUNTS.has(e), "%s counts for the blooper reel" % e)


func test_the_reel_tells_the_chandelier_the_junk_and_the_sign() -> void:
	var f := BlooperScript.new_facts()
	BlooperScript.record(f, "chandelier_fell", {"by": 1}, 30.0)
	BlooperScript.record(f, "box_opened", {"by": 2, "what": "junk", "junk": "false teeth"}, 40.0)
	BlooperScript.record(f, "sign_edited", {"by": 1, "reads": "PROS ER US BANK"}, 50.0)
	var lines := BlooperScript.candidates(f, {"players": [{"id": 1, "name": "Ann"}, {"id": 2, "name": "Bo"}], "duration": 100.0})
	var texts := lines.map(func(l: Dictionary) -> String: return I18n.show(l.text))
	assert_has(texts, "Ann brought the chandelier down.")
	assert_has(texts, "Bo found false teeth in a deposit box.")
	assert_has(texts, "The sign now says: PROS ER US BANK")
	for t: String in texts:
		assert_true(t.length() <= BlooperScript.LINE_MAX, "short enough: %s" % t)


func test_the_solids_stand_in_their_rooms_clear_of_every_door() -> void:
	var solids := [  # [centre (unmirrored), size, room]
		[GBGags.ATM + Vector3(0, 0.8, 0), Vector3(0.6, 1.6, 0.8), "ATM"],
		[GBGags.PIANO + Vector3(0, 0.5, 0), Vector3(1.5, 1.0, 1.9), "LNG"],
		[GBGags.TABLE[0], GBGags.TABLE[1], "BRD"],
		[Vector3(5, GBGags.B1, GBGags.STACK_FIXED_Z), Vector3(6, 2.2, 0.8), "ARC"],
		[Vector3(5, GBGags.B1, GBGags.STACK_OPEN_Z), Vector3(6, 2.2, 0.8), "ARC"],
	]
	for z in DepositRoulette.BANK_Z:
		solids.append([Vector3(DepositRoulette.BANK_X, DepositRoulette.B1, z), DepositRoulette.CABINET, "SDH"])
	for id: String in TubeNetwork.STATIONS:
		var room := {"TLR": "TLR", "CSH": "CSH", "MAI": "MAI", "TRD": "TRD", "PRS": "PRS", "CNT": "CNT", "VLB": "VLB"}[id] as String
		solids.append([TubeNetwork.STATIONS[id][0], TubeNetwork.STATION_SIZE, room])
	for s: Array in solids:
		var at: Vector3 = s[0]
		var size: Vector3 = s[1]
		var k := Storey.of(at.y + 0.1)
		var foot := Rect2(at.x - size.x / 2.0, at.z - size.z / 2.0, size.x, size.z)
		var g := GrandBankRooms.grid(k)
		for c: Vector2 in [foot.position + Vector2(0.01, 0.01), foot.end - Vector2(0.01, 0.01)]:
			var i: int = g.get(Vector2i(floori(c.x), floori(c.y)), -1)
			assert_true(i >= 0 and GrandBankRooms.rooms()[i].code == s[2], "%s's corner %s is in its room" % [s[2], c])
		for d: Array in GrandBankRooms.DOORS:
			if int(d[0]) != k:
				continue
			var w := float(d[3])
			var gap := Rect2(float(d[1]) - w / 2.0, float(d[2]) - DOOR_CLEAR, w, DOOR_CLEAR * 2.0) if d[4] == "x" \
				else Rect2(float(d[1]) - DOOR_CLEAR, float(d[2]) - w / 2.0, DOOR_CLEAR * 2.0, w)
			assert_false(foot.intersects(gap), "%s at %s clear of the door at (%s, %s)" % [s[2], at, d[1], d[2]])


# --- 1. The revolving door ----------------------------------------------------------------------

func test_revolving_door_quarters_and_jams() -> void:
	assert_eq(RevolvingDoor.quarter(Vector2(0.5, 0.5), 0.0), 0)
	assert_eq(RevolvingDoor.quarter(Vector2(0.5, -0.5), 0.0), 1)
	assert_eq(RevolvingDoor.quarter(Vector2(0.5, 0.5), PI / 2.0), 3, "turned a quarter, the same spot is another quarter")
	assert_false(RevolvingDoor.jams([0, 2], false), "one per quarter")
	assert_true(RevolvingDoor.jams([1, 1], false), "two in one quarter")
	assert_true(RevolvingDoor.jams([0], true), "anything wide")
	assert_true(RevolvingDoor.inside(Vector2(1.0, 1.0)))
	assert_false(RevolvingDoor.inside(Vector2(1.2, 1.2)))


func test_revolving_door_flings_out_the_far_side() -> void:
	var out := Vector3(0, 0, 1)
	assert_eq(RevolvingDoor.fling_dir(Vector3(0, 0, 0.8), out), Vector3(0, 0, -1), "came from the street: flung into the hall")
	assert_eq(RevolvingDoor.fling_dir(Vector3(0, 0, -0.8), out), Vector3(0, 0, 1), "came from the hall: flung into the street")
	assert_eq(RevolvingDoor.speed_for(true, true, true), 0.0, "jammed: it doesn't turn")
	assert_eq(RevolvingDoor.speed_for(false, true, false), RevolvingDoor.SPIN_SPEED)
	assert_eq(RevolvingDoor.speed_for(false, false, false), 0.0, "nobody near: still")


# --- 2. The tubes ---------------------------------------------------------------------------------

func test_tubes_cross_the_atrium_and_go_where_the_dial_points() -> void:
	assert_eq(TubeNetwork.ORDER[TubeNetwork.DEFAULT_DIAL], "CSH", "the cash office by default")
	assert_eq(TubeNetwork.turned(TubeNetwork.ORDER.size() - 1), 0, "the dial wraps round")
	for from: String in TubeNetwork.STATIONS:
		var path := TubeNetwork.route(from, "CSH")
		var crosses := false
		for i in range(1, path.size()):
			if absf(path[i].z - TubeNetwork.PIPE_Z) < 0.01 and absf(path[i - 1].z - TubeNetwork.PIPE_Z) < 0.01 and signf(path[i].x) != signf(path[i - 1].x):
				crosses = true
		assert_true(crosses, "%s's capsule crosses the atrium in the glass pipe" % from)
	var end: Array = TubeNetwork.along(TubeNetwork.route("TLR", "CNT"), 10000.0)
	assert_true(end[1], "it arrives")
	assert_almost_eq((end[0] as Vector3).x, TubeNetwork.STATIONS.CNT[0].x, 0.01)
	assert_true(TubeNetwork.wrong_room(1, 3, false), "the dial turned in flight")
	assert_true(TubeNetwork.wrong_room(1, 1, true), "landed beside a guard")
	assert_false(TubeNetwork.wrong_room(1, 1, false))


# --- 3. The polisher ------------------------------------------------------------------------------

func test_polisher_steers_late_covers_noise_and_dries() -> void:
	var h := FloorPolisher.steer(0.0, PI / 2.0, 0.0, 0.1)
	assert_almost_eq(h, deg_to_rad(FloorPolisher.TURN_RATE) * 0.1, 0.0001, "turns at its rate, not at once")
	assert_true(FloorPolisher.covers(true, Vector3.ZERO, Vector3(5, 0, 0), 3.0), "footsteps by a running polisher")
	assert_false(FloorPolisher.covers(false, Vector3.ZERO, Vector3(5, 0, 0), 3.0), "switched off")
	assert_false(FloorPolisher.covers(true, Vector3.ZERO, Vector3(5, 0, 0), 12.0), "a bell is still a bell")
	assert_false(FloorPolisher.covers(true, Vector3.ZERO, Vector3(5, 3.7, 0), 3.0), "another storey")
	var d: Array = FloorPolisher.dry(PackedVector3Array([Vector3.ZERO, Vector3.ONE]), PackedFloat32Array([19.95, 1.0]), 0.1)
	assert_eq((d[0] as PackedVector3Array).size(), 1, "the oldest wet point dried")
	assert_true(FloorPolisher.guard_slips(5.4, 10.0), "a chasing guard slips")
	assert_false(FloorPolisher.guard_slips(1.5, 10.0), "a walking guard doesn't")


func test_the_wet_floor_trips_a_sprinter_only() -> void:
	assert_true(SlipTrip.trips(0.3, FloorPolisher.WET_R, Footsteps.GAIT_SPRINT, false, 10.0))
	assert_false(SlipTrip.trips(0.3, FloorPolisher.WET_R, Footsteps.GAIT_WALK, false, 10.0))


# --- 4. The conveyor ------------------------------------------------------------------------------

func test_conveyor_carries_out_reverses_and_piles_up() -> void:
	var mid := (MailConveyor.FROM + MailConveyor.TO) / 2.0
	assert_true(MailConveyor.on_belt(mid))
	assert_false(MailConveyor.on_belt(mid + Vector3(0, 0, 1.0)), "beside the belt")
	assert_lt(MailConveyor.carry(mid, MailConveyor.OUT, false).x, 0.0, "out: towards the flap (west)")
	assert_gt(MailConveyor.carry(mid, MailConveyor.IN, false).x, 0.0, "in: back to the chute")
	assert_eq(MailConveyor.carry(mid, MailConveyor.OUT, true), Vector3.ZERO, "jammed")
	assert_eq(MailConveyor.carry(MailConveyor.CAGE + Vector3(0.5, 0, 0), MailConveyor.IN, false), Vector3.ZERO, "the slide doesn't run back up")
	var arrivals: Array[float] = [1.0, 1.5, 2.0]
	assert_true(MailConveyor.piled(arrivals, 2.0))
	arrivals = [0.0, 1.5, 3.0]
	assert_false(MailConveyor.piled(arrivals, 3.0), "spread out: no pile-up")


# --- 5. The vault door's sweep -----------------------------------------------------------------------

func test_vault_door_sweeps_its_arc_only() -> void:
	var hinge := Vector3(-1.5, -7.4, -24)
	var inside := Vector3(0, 0, 1)
	assert_true(GBShove.in_sweep(Vector3(-0.5, -7.4, -22.5), hinge, inside, GBVaultDoor.SWEEP))
	assert_false(GBShove.in_sweep(Vector3(-0.5, -7.4, -25.5), hinge, inside, GBVaultDoor.SWEEP), "the rotunda side")
	assert_false(GBShove.in_sweep(Vector3(-0.5, -7.4, -18.0), hinge, inside, GBVaultDoor.SWEEP), "out of reach")
	var s: Array = GBShove.push_step(Vector3(6, 0, 0), 0.4, 0.4, 0.1)
	assert_almost_eq((s[0] as Vector3).x, 0.6, 0.001)
	assert_almost_eq(float(s[1]), 0.3, 0.001)
	assert_null(GBShove.drag_goal(Vector3.ZERO, Vector3(3, 0, 0)), "too far: let go, don't teleport")


# --- 6. The chandelier -------------------------------------------------------------------------------

func test_chandelier_snaps_for_two_or_after_three_seconds() -> void:
	assert_false(Chandelier.snaps(1, 2.0))
	assert_true(Chandelier.snaps(1, Chandelier.HOLD_TIME + 0.1))
	assert_true(Chandelier.snaps(2, 0.1), "a second person")
	assert_true(Chandelier.riding(Chandelier.AT + Vector3(0.5, 0.05, 0)))
	assert_false(Chandelier.riding(Chandelier.AT + Vector3(0, -3, 0)), "under it")
	assert_almost_eq(Chandelier.fall_y(0.0), Chandelier.AT.y, 0.001)
	assert_almost_eq(Chandelier.fall_y(Chandelier.FALL_TIME), Chandelier.FLOOR_Y, 0.001)


func test_chandelier_is_solid_again_after_play_again() -> void:
	# QA (gb-grand): the crash cleared the platform's layer and reset() never set it back.
	var ch := _level(0).set_pieces.chandelier
	ch.fallen = true
	for i in 120:
		ch._step_fall(0.05)
	assert_eq(ch._platform.collision_layer, 0, "a wreck to step over")
	ch.reset()
	assert_eq(ch._platform.collision_layer, 1, "back up and solid to leap onto")
	assert_almost_eq(ch._rig.position.y, Chandelier.AT.y, 0.01)


# --- 7. Deposit-box roulette ------------------------------------------------------------------------

func test_roulette_rolls_from_the_seed() -> void:
	var a := DepositRoulette.roll_all(4)
	var b := DepositRoulette.roll_all(4)
	assert_eq(a, b, "the same seed, the same boxes, on every peer")
	assert_ne(a, DepositRoulette.roll_all(6), "another layout, other boxes")
	var n := {}
	for r: Dictionary in a:
		n[r.what] = int(n.get(r.what, 0)) + 1
		if r.what == "cash":
			assert_between(int(r.value), 500, 4000)
		if r.what == "junk":
			assert_true(DepositRoulette.JUNK.any(func(j: Dictionary) -> bool: return j.name == r.junk))
	assert_eq(n, DepositRoulette.MIX)
	var stars := DepositRoulette.best(a)
	assert_eq(stars.size(), DepositRoulette.STARS)
	for i in range(1, stars.size()):
		assert_true(int(a[stars[i - 1]].value) >= int(a[stars[i]].value), "the richest first")
	assert_ne(DepositRoulette.face(0), DepositRoulette.face(39))


# --- 8. The master clock's minute ----------------------------------------------------------------------

func test_master_clock_sharpens_the_guards_for_a_minute() -> void:
	assert_eq(MasterClock.focus_at(-INF, 10.0), 1.0, "never wound")
	assert_eq(MasterClock.focus_at(100.0, 130.0), MasterClock.WATCH_FOCUS)
	assert_eq(MasterClock.focus_at(100.0, 161.0), 1.0, "a minute later")


# --- 10. The hoist stolen -------------------------------------------------------------------------------

func test_hoist_is_stolen_when_called_loaded_from_another_storey() -> void:
	assert_true(LootLift.stolen(2, 3.7, -3.7))
	assert_false(LootLift.stolen(2, -3.7, -3.7), "sent from where it stood")
	assert_false(LootLift.stolen(0, 3.7, -3.7), "empty")


# --- 11. The freezer ----------------------------------------------------------------------------------

func test_freezer_rules() -> void:
	assert_true(WalkInFreezer.inside(Vector3(-20, -3.7, -42)))
	assert_false(WalkInFreezer.inside(Vector3(-20, -3.7, -30)), "the stores")
	assert_false(WalkInFreezer.inside(Vector3(-20, 0, -42)), "the floor above")
	assert_true(WalkInFreezer.rattles_loose(true, WalkInFreezer.ESCAPE_TIME), "nobody is shut in for good")
	assert_false(WalkInFreezer.rattles_loose(false, 100.0), "a guard stays in")
	assert_true(WalkInFreezer.in_doorway(WalkInFreezer.DOOR_AT + Vector3(0.5, 0, 0.3)), "in the leaf's swing")
	assert_false(WalkInFreezer.in_doorway(Vector3(-20, -3.7, -42)), "deep inside: shut in, not crushed")


func test_a_frozen_guard_comes_round_when_the_door_opens() -> void:
	# QA 2 (gb-grand): latch and unlatch took a guard out for the rest of the heist.
	var lvl := _level(0)
	var fz := lvl.set_pieces.freezer
	var g: Node3D = lvl.guards[0]
	lvl.heist.state = lvl.heist.State.CASING
	g.global_position = lvl.to_global(lvl._m(Vector3(-20, -3.7, -42)))
	fz._use("freezer_latch", 1)
	assert_true(fz.latched)
	assert_gt(g.down_left, 1000.0, "out of the run while it's latched")
	fz._use("freezer_latch", 1)
	assert_false(fz.latched)
	assert_almost_eq(g.down_left, WalkInFreezer.THAW_TIME, 0.001, "he comes round once it's open")


# --- 12. The sign -------------------------------------------------------------------------------------

func test_a_client_puts_the_letters_and_the_chandelier_back_from_the_synced_state() -> void:
	# QA 2 (gb-grand): reset() runs on the host only; a client saw `gone` and
	# `fallen` cleared but kept its own fallen letters and wreck.
	var sp := _level(0).set_pieces
	var s := sp.sign
	s.gone[4] = 1
	s._process(RoofSign.FALL_TIME + 0.1)
	var down: Vector3 = s._letters[4].position
	assert_lt(down.y, 1.0, "the letter fell")
	s.gone[4] = 0  # what the host's Play again syncs
	s._process(0.016)
	assert_almost_eq(s._letters[4].position.y, s.m(s._home(4)).y, 0.01, "back up on the roof")
	var ch := sp.chandelier
	ch.fallen = true
	for i in 120:
		ch._step_fall(0.05)
	ch.fallen = false
	ch._hang_again()
	assert_eq(ch._platform.collision_layer, 1)
	assert_almost_eq(ch._rig.position.y, Chandelier.AT.y, 0.01)


func test_the_sign_stands_in_front_of_the_pavilion_drum() -> void:
	# The owner's review of the final shots: the drum hid "ROU" from the street.
	var front := GBSilhouette.PAV_C.y + GBSilhouette.PAV_R + 0.35  # its ring and colonnettes
	assert_gt(RoofSign.Z, front, "every letter is proud of the drum, so the street reads the whole name")


func test_sign_reads_what_is_left() -> void:
	var g := PackedInt32Array()
	g.resize(RoofSign.TEXT.length())
	assert_eq(RoofSign.reads(g), RoofSign.TEXT)
	g[1] = 1
	g[6] = 1
	assert_eq(RoofSign.reads(g), "P OSPE OUS BANK")


# --- The smaller gags -----------------------------------------------------------------------------------

func test_gags_rules() -> void:
	assert_true(GBGags.in_arch(GBGags.DETECTOR))
	assert_false(GBGags.in_arch(GBGags.DETECTOR + Vector3(2, 0, 0)), "round the arch")
	assert_true(GBGags.atm_pays(0.1, 0))
	assert_false(GBGags.atm_pays(0.9, 0), "two times in three it chirps")
	assert_false(GBGags.atm_pays(0.1, GBGags.ATM_PAYOUTS), "it runs out")
	var aisle := Vector3(5, GBGags.B1, (GBGags.STACK_FIXED_Z + GBGags.STACK_SHUT_Z) / 2.0)
	assert_true(GBGags.in_aisle(aisle, true))
	assert_false(GBGags.in_aisle(aisle, false), "open: in plain view")
	assert_true(GBGags.in_stack_path(Vector3(5, GBGags.B1, -12.0)), "it won't close on someone")
