extends "res://tests/unit/gb_room_case.gd"
## PLS, the pallet jack, and the heavy bullion cart (#506): loaded, the cart
## slows a lone pusher to a crawl; a second pair of hands brings back the full
## pace; the pallet jack holds a lone pusher at half the pair's pace, with a
## 6 m clatter every 2 s while it rolls. The jack costs the hand and goes back
## to the pallet store on Play again.

const HELPER := 77
const TICK := 1.0 / 60.0

var noises: Array = []
var mate: Node3D


func before_all() -> void:
	super()
	mate = Node3D.new()
	mate.name = str(HELPER)
	heist.players_root.add_child(mate)


func before_each() -> void:
	super()
	noises.clear()
	if not heist.noise_made.is_connected(_on_noise):
		heist.noise_made.connect(_on_noise)
	mate.global_position = Vector3(44, 0, 40)


func after_each() -> void:
	var cart: BullionCart = lvl.cart
	for b in cart.loaded():
		b.reset()
	cart.reset()
	_jack().reset()


func _on_noise(point: Vector3, radius: float, _through: bool) -> void:
	noises.append([point, radius])


func _jack() -> GBSiteTool:
	return lvl.find_child(GBPlsJack.NODE_NAME, true, false) as GBSiteTool


## The cart with `n` gold bars on its bed, and me beside it.
func _loaded(n: int) -> BullionCart:
	var cart: BullionCart = lvl.cart
	for i in n:
		var bar = lvl.find_child("GoldBar%d" % (i + 1), true, false)
		bar.locked = false
		assert_true(cart.load_bag(bar, id()), "bar %d on the cart" % (i + 1))
	me.global_position = cart.global_position + Vector3(0.8, 0, 0)
	return cart


## Walk me (the pusher) `secs` along +x at 3 m/s, the cart's host step every tick.
func _roll(cart: BullionCart, secs: float) -> void:
	for i in int(round(secs / TICK)):
		me.global_position += Vector3(3.0 * TICK, 0, 0)
		cart._physics_process(TICK)


func test_pace_rules() -> void:
	var full := BullionCart.CAPACITY
	assert_eq(BullionCart.pace(0, false, false), HandTruck.SPEED, "empty: it rolls as before")
	assert_almost_eq(BullionCart.pace(full, false, false), BullionCart.CRAWL, 0.001, "a full bed alone: a crawl")
	assert_lt(BullionCart.pace(3, false, false), HandTruck.SPEED, "half a load: slower")
	assert_gt(BullionCart.pace(3, false, false), BullionCart.CRAWL)
	assert_eq(BullionCart.pace(full, true, false), HandTruck.SPEED, "two of you: full pace")
	assert_almost_eq(BullionCart.pace(full, false, true), HandTruck.SPEED * 0.5, 0.001, "the jack: half the pair's pace")
	assert_eq(BullionCart.pace(0, false, true), HandTruck.SPEED, "the jack never slows an empty cart")
	assert_gt(BullionCart.pace(full, false, true), BullionCart.CRAWL, "the jack beats pushing a full bed alone")


func test_solo_push() -> void:
	var cart := _loaded(BullionCart.CAPACITY)
	var jack := _jack()
	var bar := "item:" + cart.cargo[0]
	assert_true(cart.get_interaction(bar, id()).is_empty(), "empty-handed, E on a bar on the bed is the bar's")
	jack.carried_by = id()
	assert_false(cart.get_interaction(bar, id()).is_empty(), "jack in hand: E on the loaded bed means the cart")
	cart.request_interact(bar)
	assert_eq(cart.pushed_by, id(), "with the jack in hand, one player wheels the loaded cart")
	assert_almost_eq(heist.carry_speed(id(), 3.4), HandTruck.SPEED * BullionCart.JACK_SHARE, 0.001,
		"50% of the pair's pace")
	jack.carried_by = 0
	assert_almost_eq(heist.carry_speed(id(), 3.4), BullionCart.CRAWL, 0.001, "without it, a crawl")
	var bag = cart.loaded()[0]
	bag.carried_by = id()  # took a bar off the bed (or was handed a bag) while wheeling
	assert_lte(heist.carry_speed(id(), 3.4), BullionCart.pace(cart.cargo.size(), false, false) + 0.001,
		"loot in hand doesn't lighten the cart")
	bag.carried_by = 0


func test_second_pair_of_hands() -> void:
	var cart := _loaded(BullionCart.CAPACITY)
	cart.grab(id())
	mate.global_position = cart.global_position + Vector3(-0.8, 0, 0)
	assert_eq(cart.get_interaction("hand_truck", HELPER).get("prompt", ""), "Grab the other side")
	assert_true(cart.join(HELPER), "the mate takes the other side")
	assert_eq(heist.carry_speed(id(), 3.4), HandTruck.SPEED, "two of you: full pace")
	assert_eq(heist.carry_speed(HELPER, 3.4), HandTruck.SPEED, "the helper keeps the cart's pace")
	assert_true(heist.hands_full(HELPER), "both hands on the cart")
	assert_true(heist.carrying_heavy(HELPER), "no sprint on a cart")
	assert_true(cart.get_interaction("hand_truck", 99).is_empty(), "one helper only")
	mate.global_position = cart.global_position + Vector3(-BullionCart.LET_GO_DIST - 0.5, 0, 0)
	cart._physics_process(TICK)
	assert_eq(cart.helper, 0, "too far: they let go")
	assert_almost_eq(heist.carry_speed(id(), 3.4), BullionCart.CRAWL, 0.001, "alone again: a crawl")
	mate.global_position = cart.global_position + Vector3(-0.8, 0, 0)
	assert_true(cart.join(HELPER))
	cart.let_go("dev")
	cart._physics_process(TICK)
	assert_eq(cart.helper, 0, "the cart parked: the helper lets go too")
	assert_false(cart.join(HELPER), "nobody to help: nothing to grab")


func test_clatter() -> void:
	var cart := _loaded(BullionCart.CAPACITY)
	_jack().carried_by = id()
	cart.grab(id())
	_roll(cart, 4.4)
	var clatters := noises.filter(func(n: Array) -> bool: return is_equal_approx(n[1], BullionCart.CLATTER_RADIUS))
	assert_eq(clatters.size(), 3, "one as it starts (after a quarter second), then every 2 s over 4.4 s: %s" % [noises])
	noises.clear()
	for i in 180:
		cart._physics_process(TICK)  # standing still: quiet
	assert_eq(noises.size(), 0, "a parked jack doesn't clatter")
	_jack().carried_by = 0
	_roll(cart, 4.1)
	assert_eq(noises.size(), 0, "no jack: no clatter")


func test_takes_the_hand() -> void:
	var jack := _jack()
	assert_true(jack in heist.get_tools(), "the jack is one of the heist's tools: one hand, like any")
	jack.carried_by = id()
	assert_eq(heist.carried_item(id()), jack)
	assert_true(heist.hands_full(id()))
	var cart: BullionCart = lvl.cart
	me.global_position = cart.global_position + Vector3(0.8, 0, 0)
	assert_string_contains(cart.get_interaction("hand_truck", id()).get("prompt", ""), "pallet jack")
	assert_eq(jack.display_name(), "Pallet jack")
	jack.carried_by = 0
	var cutters := _other_tool()
	cutters.carried_by = id()
	assert_true(cart.get_interaction("hand_truck", id()).get("info_only", false), "any other tool: hands full")
	cutters.carried_by = 0


func test_placed_in_the_pallet_store() -> void:
	var jack := _jack()
	assert_not_null(jack, "the jack is built")
	assert_true(jack in lvl.site_tools)
	var spot: Vector3 = GBRoomRoles.spot(lvl, "PLS")
	assert_lt(Vector2(jack.global_position.x - spot.x, jack.global_position.z - spot.z).length(), 0.1, "at the store's spot")
	assert_eq(PrepBoard.answer_name(BullionCart.JACK_ID), "Pallet jack", "the route board names it")


func test_reset() -> void:
	var cart := _loaded(2)
	var jack := _jack()
	var home := jack.global_position
	jack.carried_by = id()
	jack.global_position = home + Vector3(5, 0, 5)
	cart.grab(id())
	mate.global_position = cart.global_position + Vector3(-0.8, 0, 0)
	assert_true(cart.join(HELPER))
	heist.reset_state()
	cart.reset()
	assert_eq(jack.carried_by, 0, "Play again: nobody holds it")
	assert_lt(jack.global_position.distance_to(home), 0.05, "back in the pallet store")
	assert_eq(cart.helper, 0)
	assert_eq(cart.pushed_by, 0)


func _other_tool() -> Node:
	for t in heist.get_tools():
		if t.get("tool_id") != BullionCart.JACK_ID:
			return t
	return null
