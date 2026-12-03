extends GutTest
## Bonk and tumble (#335): anything thrown hits the first person it reaches.
## A guard staggers (short, not a takedown), a civilian falls over, a teammate
## drops their bag; once per Bonk.COOLDOWN per victim; your own throw never
## hits you. Knocked-over props can be picked up and thrown. The real bank,
## its guards and civilians driven only by the test.

const HeistScript := preload("res://scripts/gameplay/heist.gd")
const BlooperScript := preload("res://scripts/gameplay/blooper_reel.gd")
const MATE := 303
const SPOT := Vector3(-5, 0, -3)  # the open banking hall


class FakePlayer extends Node3D:
	var gait := 0
	var net_position := Vector3.ZERO
	func respawn(pos: Vector3, _yaw := 0.0) -> void:
		global_position = pos


var heist
var me: FakePlayer
var mate: FakePlayer
var g: Node3D
var civ: Node3D
var bag: Node3D
var _now := 1000.0
var _me_id := 0


func before_each() -> void:
	heist = HeistScript.new()
	add_child_autofree(heist)
	heist.players_root = Node3D.new()
	add_child_autofree(heist.players_root)
	_me_id = multiplayer.get_unique_id()
	me = FakePlayer.new()
	me.name = str(_me_id)
	heist.players_root.add_child(me)
	mate = FakePlayer.new()
	mate.name = str(MATE)
	heist.players_root.add_child(mate)
	heist.reset_state()
	heist.start_heist()
	heist.unmasked_ids = PackedInt32Array()
	for gg in heist._guards:
		gg.process_mode = Node.PROCESS_MODE_DISABLED
		gg.global_position = Vector3(14, 0, -20)
	for cc in heist.get_civilians():
		cc.process_mode = Node.PROCESS_MODE_DISABLED
		cc.global_position = Vector3(14, 0, -18)
	heist.get_guard_catch().process_mode = Node.PROCESS_MODE_DISABLED
	g = heist._guards[0]
	g.process_mode = Node.PROCESS_MODE_INHERIT  # in the physics space (the shove)...
	g.set_physics_process(false)  # ...but driven only by the test
	g.global_position = SPOT
	civ = heist.get_civilians()[0]
	civ.process_mode = Node.PROCESS_MODE_INHERIT  # in the physics space (she walks off after)...
	civ.set_physics_process(false)  # ...but driven only by the test
	civ.global_position = SPOT + Vector3(6, 0, 0)
	me.global_position = SPOT + Vector3(0, 0, 6)
	mate.global_position = SPOT + Vector3(-6, 0, 0)
	bag = heist.get_bags()[0]
	bag.process_mode = Node.PROCESS_MODE_DISABLED
	bag.carried_by = 0
	bag.thrown_by = _me_id
	bag.flying = true
	await wait_physics_frames(2)


## A throw by `by` from 2 m before `who`'s chest to right through it.
func _throw_at(who: Node3D, by := -1, dt := 0.0) -> bool:
	_now += dt
	bag.thrown_by = _me_id if by < 0 else by
	var chest := who.global_position + Vector3(0, Bonk.CHEST, 0)
	return heist._bonk.hit(bag, chest + Vector3(0, 0, 2.0), chest, _now)


# --- The rules ----------------------------------------------------------------------------

func test_within_a_metre_of_the_chest_is_a_hit() -> void:
	var chest := Vector3(0, 1, 0)
	assert_eq(Bonk.hits(Vector3(-3, 1, 0.95), Vector3(3, 1, 0.95), [chest]), [0] as Array[int], "0.95 m off: a hit")
	assert_eq(Bonk.hits(Vector3(-3, 1, 1.1), Vector3(3, 1, 1.1), [chest]), [] as Array[int], "1.1 m off: a miss")
	assert_eq(Bonk.hits(Vector3(-3, 1, 0), Vector3(-1.5, 1, 0), [chest]), [] as Array[int], "not there yet")


func test_the_first_person_reached_comes_first() -> void:
	var near := Vector3(-1, 1, 0)
	var far := Vector3(2, 1, 0)
	assert_eq(Bonk.hits(Vector3(-3, 1, 0), Vector3(3, 1, 0), [far, near]), [1, 0] as Array[int])


func test_the_flop_tips_over_and_back() -> void:
	assert_eq(Bonk.flop_roll(0.0), 0.0)
	assert_almost_eq(Bonk.flop_roll(Bonk.FLOP_TIME / 2.0), Bonk.FLOP_ANGLE, 0.001)
	assert_eq(Bonk.flop_roll(Bonk.FLOP_TIME), 0.0, "then the pose takes over")
	assert_eq(Bonk.flop_roll(INF), 0.0)


func test_cooldown_rule() -> void:
	assert_false(Bonk.ready_again(10.0, 11.9))
	assert_true(Bonk.ready_again(10.0, 10.0 + Bonk.COOLDOWN))
	assert_true(Bonk.ready_again(-INF, 0.0), "never bonked")


# --- Each kind of target -------------------------------------------------------------------

func test_a_guard_staggers_briefly_and_its_not_a_takedown() -> void:
	watch_signals(heist)
	assert_true(_throw_at(g))
	assert_true(g.dizzy, "seeing stars")
	assert_false(g.is_out(), "not a takedown")
	assert_signal_emitted_with_parameters(heist, "heist_event", ["guard_staggered", {"by": _me_id, "guard": str(g.name), "what": "bag"}])
	g._step_dizzy(Bonk.STAGGER_TIME - 0.1)
	assert_true(g.dizzy)
	g._step_dizzy(0.2)
	assert_false(g.dizzy, "about a second, then he's back")
	assert_true(g.is_investigating(), "and he comes to look who threw it")


func test_a_civilian_falls_over_then_gets_up() -> void:
	watch_signals(heist)
	assert_true(_throw_at(civ))
	assert_true(civ.tumbled, "flat on the floor")
	assert_false(civ.is_out(), "not out cold")
	assert_false(civ in heist.get_bodies(), "nothing for a guard to find")
	assert_signal_emitted_with_parameters(heist, "heist_event", ["civilian_bonked", {"by": _me_id, "civilian": str(civ.name), "what": "bag"}])
	civ._think(Bonk.TUMBLE_TIME - 0.1, 0)
	assert_true(civ.tumbled)
	civ._think(0.2, 0)
	assert_false(civ.tumbled, "back up")


func test_a_teammate_drops_their_bag() -> void:
	var theirs = heist.get_bags()[1]
	theirs.carried_by = MATE
	watch_signals(heist)
	assert_true(_throw_at(mate))
	assert_eq(theirs.carried_by, 0, "dropped at their feet")
	assert_signal_emitted_with_parameters(heist, "heist_event", ["teammate_bonked", {"by": _me_id, "id": MATE, "what": "bag", "dropped": true}])


func test_no_griefing_loop_once_per_two_seconds() -> void:
	var theirs = heist.get_bags()[1]
	theirs.carried_by = MATE
	_throw_at(mate)
	theirs.carried_by = MATE  # they picked it straight back up
	assert_true(_throw_at(mate, -1, 1.0), "it still hits them...")
	assert_eq(theirs.carried_by, MATE, "...but they keep their bag")
	_throw_at(mate, -1, Bonk.COOLDOWN)
	assert_eq(theirs.carried_by, 0, "two seconds on, it counts again")


func test_a_guard_cant_be_stun_locked() -> void:
	_throw_at(g)
	g._step_dizzy(Bonk.STAGGER_TIME + 0.1)
	_throw_at(g, -1, 1.2)
	assert_false(g.dizzy, "too soon: he shrugs it off")


func test_your_own_throw_never_hits_you() -> void:
	var mine = heist.get_bags()[1]
	mine.carried_by = _me_id
	assert_false(_throw_at(me), "nobody else there: a clean miss")
	assert_eq(mine.carried_by, _me_id)


func test_only_a_throw_bonks() -> void:
	assert_false(_throw_at(g, 0), "a bucking drill or a blast has no thrower")
	assert_false(g.dizzy)


func test_the_nearer_person_is_hit_not_both() -> void:
	civ.global_position = SPOT + Vector3(0, 0, 1.5)  # between the throw and the guard
	_throw_at(g)
	assert_true(civ.tumbled, "she was in the way")
	assert_false(g.dizzy)


func test_a_flying_bag_bonks_for_real_and_drops() -> void:
	bag.process_mode = Node.PROCESS_MODE_INHERIT
	var chest: Vector3 = g.global_position + Vector3(0, Bonk.CHEST, 0)
	var start := chest + Vector3(0, 0.2, 2.5)  # in the hall (3 m back is the front wall: a throw from inside it starts outside, #413)
	bag.launch(start, (chest - start) / 0.3 + Vector3.UP * 0.5 * 18.0 * 0.3, _me_id)
	var t := 0
	while not g.dizzy and t < 60:
		await wait_physics_frames(1)
		t += 1
	assert_true(g.dizzy, "the arc's hit test found him")
	assert_lt(Vector2(bag.global_position.x - g.global_position.x, bag.global_position.z - g.global_position.z).length(), 1.5,
		"it stopped on him and dropped")


# --- Props ------------------------------------------------------------------------------------

func test_a_knocked_over_prop_can_be_picked_up_and_thrown() -> void:
	var prop: Prop = heist.level.find_child("BinHall", true, false)
	var it = prop.item
	assert_not_null(it, "every prop has a carryable half")
	assert_true(it in heist.get_items())
	assert_false(it.is_pickable(), "standing: not yet")
	prop.knock(_me_id)
	assert_true(it.is_pickable(), "down: pick it up")
	var home: Vector3 = prop.position
	it.carried_by = _me_id
	it.global_position = me.global_position + Vector3(0, 1, 0)
	prop._process(0.016)
	assert_gt(prop.position.distance_to(home), 1.0, "the prop goes with it")
	assert_eq(Bonk.what_of(it), "prop")
	heist.reset_state()
	prop._process(0.016)
	assert_false(prop.knocked)
	assert_eq(prop.position, home, "Play again stands it back up where it was")
	assert_false(it.is_pickable())


# --- The reel ---------------------------------------------------------------------------------

func test_bonks_make_the_reel() -> void:
	var f := BlooperScript.new_facts()
	BlooperScript.record(f, "guard_staggered", {"by": 1, "guard": "G", "what": "bag"}, 10.0)
	BlooperScript.record(f, "teammate_bonked", {"by": 2, "id": 1, "what": "tool", "dropped": true}, 20.0)
	var lines := BlooperScript.candidates(f, {"players": [{"id": 1, "name": "Ace"}, {"id": 2, "name": "Rook"}], "duration": 60.0})
	var texts: Array[String] = []
	for l: Dictionary in lines:
		texts.append(I18n.show(l.text))
	assert_has(texts, "Ace bonked a guard with a loot bag.")
	assert_has(texts, "Rook bonked Ace, who dropped everything.")
