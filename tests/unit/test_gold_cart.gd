extends GutTest
## The two-person gold cart (#339; spec docs/superpowers/specs/2026-12-01-gold-cart-design.md):
## vault loot that rolls in front of its pusher. Alone you crawl; with a
## helper on the other side you both walk; steer apart and it lurches, too far
## and the helper loses their grip; it won't take stairs.

const HeistScript := preload("res://scripts/gameplay/heist.gd")
const B := 4242


class FakePlayer extends Node3D:
	var net_position := Vector3.ZERO

	func respawn(pos: Vector3, _yaw := 0.0) -> void:
		global_position = pos


var heist
var me: FakePlayer
var other: FakePlayer
var cart: GoldCart


func before_each() -> void:
	heist = HeistScript.new()
	add_child_autofree(heist)
	heist.players_root = Node3D.new()
	add_child_autofree(heist.players_root)
	me = FakePlayer.new()
	me.name = str(multiplayer.get_unique_id())
	heist.players_root.add_child(me)
	other = FakePlayer.new()
	other.name = str(B)
	heist.players_root.add_child(other)
	heist.reset_state()
	heist.start_heist()
	for g in heist._guards:
		g.process_mode = Node.PROCESS_MODE_DISABLED
		g.global_position = Vector3(-30, 0, 30)
	for c in heist.get_civilians():
		c.process_mode = Node.PROCESS_MODE_DISABLED
	cart = GoldCart.of(heist)
	me.global_position = _floor_at(cart.global_position + Vector3(0, 0, 1.0))
	other.global_position = Vector3(30, 0.1, 30)


func _floor_at(p: Vector3) -> Vector3:
	return Vector3(p.x, cart.global_position.y - GoldCart.SIZE.y / 2.0 + 0.05, p.z)


func _id() -> int:
	return me.name.to_int()


func _target() -> String:
	return "item:" + GoldCart.NODE_NAME


func _push() -> void:
	heist.request_interact(_target())  # the host acts straight away (K15)


# --- Pure rules ---------------------------------------------------------------

func test_speeds() -> void:
	assert_eq(GoldCart.speed_for(false, false), GoldCart.CRAWL_SPEED, "alone: a crawl")
	assert_eq(GoldCart.speed_for(true, false), GoldCart.PAIR_SPEED, "two: about a walk")
	assert_eq(GoldCart.speed_for(true, true), GoldCart.LURCH_SPEED, "lurching")
	assert_lt(GoldCart.CRAWL_SPEED, 1.5)
	assert_gt(GoldCart.PAIR_SPEED, 3.0)


func test_the_lurch_and_the_break() -> void:
	assert_false(GoldCart.lurches(2.0))
	assert_true(GoldCart.lurches(GoldCart.LURCH_DIST + 0.1))
	assert_false(GoldCart.breaks(3.0))
	assert_true(GoldCart.breaks(GoldCart.BREAK_DIST + 0.1))


func test_it_rolls_in_front_and_between() -> void:
	var a := Vector3(0, 0, 0)
	var alone := GoldCart.place(a, 0.0, null)
	assert_lt(alone.z, -0.5, "ahead of the pusher (forward is -z)")
	var pair := GoldCart.place(a, 0.0, Vector3(2, 0, 0))
	assert_almost_eq(pair.x, 1.0, 0.01, "between the two")


# --- On the host -------------------------------------------------------------------

func test_the_bank_vault_has_it() -> void:
	assert_not_null(cart)
	assert_true(cart in heist.get_bags(), "loot")
	assert_eq(cart.value, GoldCart.CART_VALUE)
	var p := cart.global_position
	assert_true(p.x > 3.0 and p.x < 13.0 and p.z > -22.0 and p.z < -14.0, "in the vault room")
	assert_false(HeistScript.throwable(cart), "never thrown")


func test_alone_you_crawl() -> void:
	_push()
	assert_eq(cart.carried_by, _id())
	assert_eq(heist.carry_speed(_id(), 4.5), GoldCart.CRAWL_SPEED)
	assert_true(heist.carrying_heavy(_id()), "no sprint, no jump")


func test_a_helper_grabs_the_other_side() -> void:
	_push()
	other.global_position = me.global_position + Vector3(1.4, 0, 0)
	var offer: Dictionary = cart.get_interaction(_target(), B)
	assert_string_contains(str(offer.get("prompt", "")), "other side")
	assert_true(cart.join(B))
	assert_eq(cart.helper, B)
	assert_eq(heist.carry_speed(_id(), 4.5), GoldCart.PAIR_SPEED)
	assert_eq(heist.carry_speed(B, 4.5), GoldCart.PAIR_SPEED, "the helper too")
	assert_true(heist.carrying_heavy(B))
	assert_eq(cart.get_interaction(_target(), _id()), {}, "the carrier can't help themself")


func test_steering_apart_lurches_then_breaks() -> void:
	_push()
	other.global_position = me.global_position + Vector3(1.4, 0, 0)
	cart.join(B)
	var events := []
	heist.heist_event.connect(func(k: String, _d: Dictionary) -> void: events.append(k))
	other.global_position = me.global_position + Vector3(GoldCart.LURCH_DIST + 0.2, 0, 0)
	cart.host_step(0.1)
	assert_true(cart.lurch_left > 0.0)
	assert_has(events, "cart_lurched")
	assert_eq(heist.carry_speed(_id(), 4.5), GoldCart.LURCH_SPEED)
	other.global_position = me.global_position + Vector3(GoldCart.BREAK_DIST + 0.3, 0, 0)
	cart.host_step(0.1)
	assert_eq(cart.helper, 0, "lost their grip")


func test_letting_go() -> void:
	_push()
	other.global_position = me.global_position + Vector3(1.4, 0, 0)
	cart.join(B)
	cart.release_helper(B)
	assert_eq(cart.helper, 0)
	cart.join(B)
	heist.drop_item_of(_id())
	cart.host_step(0.1)
	assert_eq(cart.carried_by, 0)
	assert_eq(cart.helper, 0, "parked: the helper lets go too")
	assert_string_contains(FileAccess.get_file_as_string("res://scripts/gameplay/heist.gd"), "GoldCart.helping(")


func test_it_wont_take_stairs() -> void:
	_push()
	me.global_position += Vector3(0, GoldCart.STAIRS_DROP + 0.2, 0)
	cart.host_step(0.1)
	assert_eq(cart.carried_by, 0, "parked at the stairs")


func test_secured_at_the_van() -> void:
	_push()
	var before: int = heist.cash
	me.global_position = Vector3(0, 0.1, 6.5)
	assert_true(heist.in_van_zone(me.global_position), "test setup: in the van's zone")
	await wait_physics_frames(3)
	assert_true(cart.secured)
	assert_eq(heist.cash, before + GoldCart.CART_VALUE)


func test_play_again_puts_it_back() -> void:
	var home := cart.position
	_push()
	other.global_position = me.global_position + Vector3(1.4, 0, 0)
	cart.join(B)
	heist.reset_state()
	assert_eq(cart.helper, 0)
	assert_eq(cart.carried_by, 0)
	assert_lt(cart.position.distance_to(home), 0.01)


func test_the_reel_tells_it() -> void:
	var f := BlooperReel.new_facts()
	BlooperReel.record(f, "cart_lurched", {"by": 1, "helper": 2}, 30.0)
	var texts := []
	for c: Dictionary in BlooperReel.candidates(f, {"players": [{"id": 1, "name": "Mo"}], "duration": 90.0}):
		texts.append(I18n.show(c.text))
	assert_has(texts, "Mo couldn't steer the gold cart.")


## Its money helps reach the score line, but it doesn't raise the line: the
## bank's target is the same as without it (a reward, not a new requirement).
func test_it_doesnt_raise_the_score_line() -> void:
	var values: Array = []
	for b in heist.get_bags():
		if b != cart and not b.get("job") and not b.get("bonus") and not b.has_meta("bonus"):
			values.append(b.value)
	assert_eq(heist.score_line(), HeistScript.score_line_for(values))


# --- Review fixes (#339) -------------------------------------------------------------

func test_the_last_pusher_can_grab_it_again() -> void:
	_push()
	await wait_process_frames(1)
	assert_eq(cart.collision_layer, 0, "your own aim passes through it while you push")
	heist.drop_item_of(_id())
	await wait_process_frames(1)
	assert_eq(cart.collision_layer, 4, "parked: you can aim at it again")
	_push()
	await wait_process_frames(1)
	heist.reset_state()
	assert_eq(cart.collision_layer, 4, "and after Play again")


func test_regrabbing_doesnt_beat_the_stairs() -> void:
	_push()
	me.global_position += Vector3(0, -(GoldCart.STAIRS_DROP + 0.2), 0)
	cart.host_step(0.1)
	assert_eq(cart.carried_by, 0, "parked at the stairs")
	_push()
	cart.host_step(0.1)
	assert_eq(cart.carried_by, 0, "grabbed again off its floor: it stays put")


func test_no_join_from_too_far_from_the_carrier() -> void:
	_push()
	await wait_process_frames(1)
	other.global_position = cart.global_position + Vector3(0, 0, -2.4)  # in front of the cart, 3.3 m from the carrier
	other.global_position.y = me.global_position.y
	assert_false(cart.join(B), "would lurch or break at once")


func test_both_hands_on_the_cart() -> void:
	_push()
	other.global_position = me.global_position + Vector3(1.4, 0, 0)
	assert_true(cart.join(B))
	assert_true(heist.hands_full(B))
	assert_false(heist.get_punches().can_punch(B), "no punching")
	assert_eq(heist.get_takedowns().get_takedown("civ:" + str(heist.get_civilians()[0].name), B), {}, "no takedowns")
	heist.get_civilians()[0].set_tied(true)
	assert_eq(heist.get_take("civ:" + str(heist.get_civilians()[0].name), B), {}, "no picking anyone up")


func test_one_lurch_per_steering_apart() -> void:
	_push()
	other.global_position = me.global_position + Vector3(1.4, 0, 0)
	cart.join(B)
	var lurches := [0]
	heist.heist_event.connect(func(k: String, _d: Dictionary) -> void:
		if k == "cart_lurched":
			lurches[0] += 1)
	other.global_position = me.global_position + Vector3(GoldCart.LURCH_DIST + 0.3, 0, 0)
	for i in 30:
		cart.host_step(0.1)
	assert_eq(lurches[0], 1, "staying apart is one lurch, not one every 0.8 s")
	other.global_position = me.global_position + Vector3(1.4, 0, 0)
	cart.host_step(0.1)
	other.global_position = me.global_position + Vector3(GoldCart.LURCH_DIST + 0.3, 0, 0)
	cart.host_step(0.1)
	assert_eq(lurches[0], 2, "back together, then apart again: another")


func test_the_helpers_aim_passes_through_it() -> void:
	cart.carried_by = B
	other.global_position = cart.global_position + Vector3(0, 0, 1.0)
	other.global_position.y = me.global_position.y
	me.global_position = other.global_position + Vector3(1.4, 0, 0)
	assert_true(cart.join(_id()))
	await wait_process_frames(1)
	assert_eq(cart.collision_layer, 0)


# --- It rolls (#415) -----------------------------------------------------------------

## Walk `p` (and `q`, side by side) north at `speed` m/s for `seconds`, a tick at a time.
func _walk(p: Node3D, q: Node3D, speed: float, seconds: float) -> void:
	var t := 0.0
	while t < seconds:
		await wait_physics_frames(1)
		var step := Vector3(0, 0, -speed / float(Engine.physics_ticks_per_second))
		p.global_position += step
		if q != null:
			q.global_position += step
		t += 1.0 / float(Engine.physics_ticks_per_second)


func test_the_cart_rolls_at_the_pairs_pace_and_no_faster() -> void:
	me.global_position = _floor_at(cart.global_position + Vector3(-0.6, 0, 1.0))
	_push()
	other.global_position = me.global_position + Vector3(1.2, 0, 0)
	assert_true(cart.join(B))
	await wait_physics_frames(2)
	var fastest := 0.0
	var t := 0.0
	while t < 3.0:
		await _walk(me, other, 5.0, 0.1)
		t += 0.1
		var v: Vector3 = cart.body.linear_velocity
		fastest = maxf(fastest, Vector2(v.x, v.z).length())
	assert_gt(fastest, 2.0, "it rolls along with them")
	assert_lt(fastest, GoldCart.PAIR_SPEED + 0.1, "never faster than the pair's pace (%.2f)" % fastest)


func test_let_go_it_rolls_on_and_stops() -> void:
	_push()
	await wait_physics_frames(2)
	cart.body.wake()
	heist.drop_item_of(_id())
	cart.body.linear_velocity = Vector3(0, 0, 3.0)  # rolling south at 3 m/s, towards the vault door
	var from: Vector3 = cart.global_position
	var t := 0.0
	while not cart.body.at_rest() and t < 4.0:
		await wait_physics_frames(6)
		t += 0.1
	assert_gt(cart.global_position.distance_to(from), 0.5, "it rolled on")
	assert_true(cart.body.at_rest(), "and stopped within 4 s (%.1f s)" % t)
	assert_eq(cart.carried_by, 0)


func test_walking_into_the_parked_cart_doesnt_move_it() -> void:
	assert_eq(Shoves.shove_impulse(Vector3(5, 0, 0), 0.3, GoldCart.MASS), Vector3.ZERO)
