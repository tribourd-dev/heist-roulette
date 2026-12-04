extends GutTest
## Gag sounds that needed a place or a hook first (#444): the man-trap's
## buzzer, the hoist's bell and the time lock play where the machine is; loose
## things thud by what they are when they land hard; the statue's wobble, the
## gold cart's roll and a shoved thing's scrape loop. (The events' spots are
## checked where the machines are: test_grand_bank_layers.gd, _machines.gd.)

const SfxScript := preload("res://scripts/audio/sfx.gd")
const LoopsScript := preload("res://scripts/audio/loops.gd")
const CarryableScript := preload("res://scripts/gameplay/carryable.gd")
const HeistScript := preload("res://scripts/gameplay/heist.gd")


var _heist: Node


func after_each() -> void:
	Network._in_session = false
	if is_instance_valid(_heist):  # what _swap_level built goes with it (test_loops.gd's way)
		_heist.players_root.queue_free()
		_heist.queue_free()
	_heist = null
	await get_tree().process_frame


func test_the_machines_sound_where_they_are() -> void:
	var own := {"mantrap_squeezed": "mantrap_buzzer", "lift_arrived": "hoist_bell", "timelock_opened": "timelock_open"}
	for kind: String in own:
		assert_eq(SfxScript.entry_for(kind), {"sound": own[kind], "at": "spot"}, kind)
		assert_ne(SfxScript.file_for(own[kind]), "", "sfx_%s ships" % own[kind])
	var sfx = SfxScript.new()
	sfx._heist = Node.new()
	assert_eq(sfx._position("spot", {"spot": Vector3(1, 2, 3)}), Vector3(1, 2, 3), "a position plays where it is")
	assert_null(sfx._position("spot", {}), "no spot: flat")
	sfx._heist.free()
	sfx.free()


func test_every_impact_variant_ships() -> void:
	for kind: String in SfxScript.IMPACT_VARIANTS:
		for n in range(1, SfxScript.IMPACT_VARIANTS[kind] + 1):
			var s := SfxScript.impact_sound(kind, n)
			assert_eq(s, "impact_%s_%d" % [kind, n])
			var f := SfxScript.file_for(s)
			assert_ne(f, "", "sfx_%s.ogg" % s)
			if f != "":
				var stream: AudioStream = load(f)
				assert_between(stream.get_length(), 0.1, 0.55, "%s is a short thud" % s)
	assert_eq(SfxScript.impact_sound("", 1), "", "none")
	assert_eq(SfxScript.impact_sound("soft", 9), "impact_soft_3", "clamped to the variants there are")


func test_a_pile_knocked_over_is_a_clatter_not_a_wall() -> void:
	var times: Array[int] = []
	var played := 0
	for i in 10:  # ten thuds in the same frame
		if SfxScript.burst_ok(times, 1000, SfxScript.IMPACT_BURST, SfxScript.IMPACT_WINDOW):
			times.append(1000)
			played += 1
	assert_eq(played, SfxScript.IMPACT_BURST)
	assert_true(SfxScript.burst_ok(times, 1000 + int(SfxScript.IMPACT_WINDOW * 1000.0), SfxScript.IMPACT_BURST, SfxScript.IMPACT_WINDOW), "a moment later: room again")
	assert_eq(times.size(), 0, "old ones forgotten")


class FakeItem:
	extends Node
	var tool_id = null
	var prop = null
	var light := false


func test_what_thuds_how() -> void:
	var it := FakeItem.new()
	assert_eq(CarryableScript.impact_kind_for(it), "bag", "a loot bag (6 kg)")
	it.light = true
	assert_eq(CarryableScript.impact_kind_for(it), "soft", "a light bag")
	it.light = false
	it.tool_id = "drill"
	assert_eq(CarryableScript.impact_kind_for(it), "soft", "a tool")
	it.tool_id = null
	it.prop = Node3D.new()
	assert_eq(CarryableScript.impact_kind_for(it), "wood", "a knocked prop")
	it.prop.free()
	it.free()
	var chair: Node = load("res://scripts/gameplay/furniture_item.gd").new()
	for f in [["chair", "wood"], ["office_chair", "wood"], ["cone", "soft"], ["parcel", "bag"]]:
		chair.furniture = f[0]
		assert_eq(chair.impact_kind(), f[1], f[0])
	chair.free()
	for script in ["res://scripts/gameplay/gold_cart.gd", "res://scripts/gameplay/founder_statue.gd"]:
		var n: Node = load(script).new()
		assert_eq(n.impact_kind(), "", "%s has its own sounds" % script.get_file())
		n.free()


func test_sliding_is_along_the_floor() -> void:
	assert_true(CarryableScript.is_sliding(Vector3(1.5, 0.0, 0.0), true), "shoved along")
	assert_false(CarryableScript.is_sliding(Vector3(1.5, 0.0, 0.0), false), "in the air")
	assert_false(CarryableScript.is_sliding(Vector3(0.3, 0.0, 0.2), true), "barely creeping")
	assert_false(CarryableScript.is_sliding(Vector3(1.0, -3.0, 0.0), true), "bouncing down")


func test_loop_volumes() -> void:
	assert_eq(LoopsScript.wobble_db(0.0), LoopsScript.WOBBLE_START_DB, "the wobble starts low")
	assert_eq(LoopsScript.wobble_db(LoopsScript.WOBBLE_RISE + 1.0), 0.0, "and rises to full")
	assert_eq(LoopsScript.roll_db(0.1), -80.0, "a cart standing still is silent")
	assert_eq(LoopsScript.roll_db(LoopsScript.ROLL_MIN), LoopsScript.ROLL_QUIET_DB, "a crawl rolls quietly")
	assert_eq(LoopsScript.roll_db(3.6), 0.0, "the pair's pace: full")
	for s in ["statue_wobble", "cart_roll", "scrape"]:
		assert_true(LoopsScript.SOUNDS.has(s), s)
		var f := LoopsScript.file_for(s)
		assert_ne(f, "", "loop_%s.ogg" % s)
		if f != "":
			assert_true((load(f) as AudioStreamOggVorbis).loop, "%s loops" % s)


## The loops follow synced state on any peer: the statue's `wobbling`, where
## the cart is drawn, an item's `sliding` (the bank: the statue and the cart).
func test_wobble_roll_and_scrape_follow_synced_state() -> void:
	Network._in_session = true
	var h: Node = HeistScript.new()
	h.layout_seed = 0
	add_child(h)
	_heist = h
	h.players_root = Node3D.new()
	add_child(h.players_root)
	h._swap_level("bank")
	for g in h.get_guards():
		g.process_mode = Node.PROCESS_MODE_DISABLED
	for c in h.get_civilians():
		c.process_mode = Node.PROCESS_MODE_DISABLED
	h.state = HeistScript.State.CASING
	var loops = LoopsScript.new()
	add_child_autofree(loops)
	var cart: GoldCart = null
	var bag: Node3D = null
	for n in get_tree().get_nodes_in_group("loose_items"):
		if n is GoldCart:
			cart = n
		elif bag == null and n.get("kind") == "vault":
			bag = n
	assert_not_null(cart, "the bank has its gold cart")
	assert_not_null(bag, "and a vault bag")
	if cart == null or bag == null:
		return
	var want: Dictionary = loops._wanted()
	for k in want:
		assert_false(str(k).begins_with("roll:") or str(k).begins_with("scrape:") or str(k).begins_with("wobble:"), "nothing moving: %s" % k)
	# The cart pushed along at the pair's pace for one tick.
	cart.global_position += Vector3(0.9, 0, 0)
	loops._last_flat[cart.get_instance_id()] = [cart.global_position - Vector3(0.9, 0, 0), Time.get_ticks_msec() - 250]
	want = loops._wanted()
	assert_true(want.has("roll:%d" % cart.get_instance_id()), "the cart rolls")
	# Put back by Play again: a jump, not a roll.
	loops._last_flat[cart.get_instance_id()] = [cart.global_position - Vector3(30, 0, 0), Time.get_ticks_msec() - 250]
	assert_false(loops._wanted().has("roll:%d" % cart.get_instance_id()), "a teleport doesn't roll")
	bag.sliding = true
	assert_true(loops._wanted().has("scrape:%d" % bag.get_instance_id()), "a shoved bag scrapes")
	bag.carried_by = 5
	assert_false(loops._wanted().has("scrape:%d" % bag.get_instance_id()), "not while someone carries it")
	bag.carried_by = 0
	bag.sliding = false
	var statue := FounderStatue.new()
	statue.name = "TestStatue"
	h.level.add_child(statue)
	statue.wobbling = true
	var key := "wobble:%d" % statue.get_instance_id()
	assert_true(loops._wanted().has(key), "a wobbling statue hums")
	assert_almost_eq(float(loops._wanted()[key].db), LoopsScript.WOBBLE_START_DB, 0.5, "starting low (a few ms may pass between the two reads)")
	statue.wobbling = false
	assert_false(loops._wanted().has(key), "steadied: quiet")
	# A heist over (Play again): no reading carries across, so the cart put back home doesn't roll (QA).
	loops._wanted()
	assert_true(loops._last_flat.has(cart.get_instance_id()), "tracked while the heist runs")
	h.state = HeistScript.State.STAGING
	loops._wanted()
	assert_true(loops._last_flat.is_empty(), "forgotten between heists")
	h.state = HeistScript.State.CASING
	loops._last_flat[cart.get_instance_id()] = [cart.global_position - Vector3(2, 0, 0), Time.get_ticks_msec() - 5000]
	assert_false(loops._wanted().has("roll:%d" % cart.get_instance_id()), "no reading over a long gap")
	# A pile shoved together: only the nearest few scrape.
	var bags: Array = get_tree().get_nodes_in_group("loose_items").filter(func(n: Node) -> bool: return n.get("kind") == "vault" or n.get("tool_id") != null)
	for b in bags:
		b.sliding = true
	var n_scrapes := loops._wanted().keys().filter(func(k: Variant) -> bool: return str(k).begins_with("scrape:")).size()
	assert_eq(n_scrapes, mini(bags.size(), LoopsScript.MAX_SCRAPES), "at most %d scrapes (%d sliding)" % [LoopsScript.MAX_SCRAPES, bags.size()])
	for b in bags:
		b.sliding = false


class FakeSfx:
	extends Node
	var calls := []
	func impact(kind: String, at: Vector3, soft: bool) -> void:
		calls.append([kind, at, soft])


## The thud goes to Sfx unless it was just let go of; a reset clears `sliding`.
func test_the_thud_and_its_hush() -> void:
	var sfx := FakeSfx.new()
	sfx.add_to_group("sfx")
	add_child_autofree(sfx)
	var bag: Node3D = load("res://scripts/gameplay/loot_bag.gd").new()
	add_child_autofree(bag)
	bag._thud(5.0, Vector3(1, 0, 2))
	assert_eq(sfx.calls, [["bag", Vector3(1, 0, 2), false]], "a hard landing: a bag thud")
	bag._thud(2.0, Vector3.ZERO)
	assert_eq(sfx.calls.back()[2], true, "under NOISE_SPEED: soft")
	bag._hush_until_ms = Time.get_ticks_msec() + CarryableScript.DROP_HUSH_MS
	bag._thud(5.0, Vector3.ZERO)
	assert_eq(sfx.calls.size(), 2, "just let go of: the drop has its own sound")
	bag.sliding = true
	bag._slide_left = 0.3
	bag.reset()
	assert_false(bag.sliding, "Play again: not sliding")
	assert_eq(bag._slide_left, 0.0)


## Sfx.impact only on the host (a client's call does nothing).
func test_impact_is_the_hosts() -> void:
	var sfx = SfxScript.new()
	add_child_autofree(sfx)
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()  # the default: we're the host
	assert_true(multiplayer.is_server())
	sfx.impact("bag", Vector3.ZERO, false)
	assert_eq(sfx._impact_times.size(), 1, "the host plays it")
	for i in 10:
		sfx.impact("bag", Vector3.ZERO, false)
	assert_eq(sfx._impact_times.size(), SfxScript.IMPACT_BURST, "capped")
