extends GutTest
## Unit tests for restraints.gd (the pick-up spec,
## docs/superpowers/specs/2026-12-06-pick-up-design.md): the pure rule table
## (can_act, loosen_step) and the host-side flow (tie from the floor, untie,
## self-untie, the carried mirror) against a tiny stand-in heist with fake
## players and fake limp bodies.

const RestraintsScript := preload("res://scripts/gameplay/restraints.gd")


## A stand-in LimpBody: who it's for and who carries it.
class FakeBody extends Node3D:
	var carried_by := 0
	var who: Node3D


## A stand-in LimpBodies: the bodies lying (or carried) now.
class FakeLimp extends Node:
	var bodies: Array = []

	func all() -> Array:
		return bodies

	func player_id(c: Node3D) -> int:
		return str(c.name).to_int() if c != null else 0

	func character_for(b: Node3D) -> Node3D:
		return b.who


## Minimal stand-in for heist.gd: just what Restraints asks of the level.
class FakeHeist extends Node:
	signal heist_event(kind: String, data: Dictionary)
	var active := true
	var cuffed_ids := PackedInt32Array()
	var players := {}  # id -> Node3D
	var dropped: Array[int] = []
	var limp := FakeLimp.new()

	func is_active() -> bool:
		return active

	func is_cuffed(id: int) -> bool:
		return id in cuffed_ids

	func get_player(id: int) -> Node3D:
		return players.get(id)

	func get_limp_bodies() -> FakeLimp:
		return limp

	func drop_bag_of(id: int) -> void:
		dropped.append(id)


var r
var fake: FakeHeist


func before_each() -> void:
	fake = FakeHeist.new()
	add_child_autofree(fake)
	fake.add_child(fake.limp)
	for id in [2, 3, 4]:
		var p := Node3D.new()
		p.name = str(id)
		fake.add_child(p)
		fake.players[id] = p
	r = RestraintsScript.new()
	r.heist = fake
	add_child_autofree(r)
	r._host_step(0.0)  # the heist has started (a start clears restraints), so the tests' setup sticks


## `id` lies limp (a body), carried by `carrier` (0: on the floor).
func _limp(id: int, carrier := 0) -> FakeBody:
	var b := FakeBody.new()
	b.who = fake.players[id]
	b.carried_by = carrier
	fake.add_child(b)
	fake.limp.bodies.append(b)
	return b


func _state(over := {}) -> Dictionary:
	var s := {"held_by": {}, "tied_ids": PackedInt32Array(), "caught_ids": PackedInt32Array(), "active": true}
	s.merge(over, true)
	return s


func _tick(seconds: float) -> void:
	var step := 0.05
	var t := 0.0
	while t < seconds:
		r._host_step(step)
		t += step


# --- Rule table (pure) ----------------------------------------------------------

func test_nobody_grabs_a_standing_player() -> void:
	assert_false(RestraintsScript.can_act("grab", 2, 3, _state()), "no grab of a standing player any more")
	assert_false(RestraintsScript.can_act("tie", 2, 3, _state()), "on their feet: down them first")


func test_a_limp_player_is_tied_from_the_floor() -> void:
	var limp := _state({"limp_ids": [3]})
	assert_true(RestraintsScript.can_act("tie", 2, 3, limp), "anyone, no grab first")
	assert_false(RestraintsScript.can_act("tie", 2, 3, _state({"limp_ids": [3], "held_by": {3: 4}})), "not in someone's arms")
	assert_false(RestraintsScript.can_act("tie", 2, 3, _state({"limp_ids": [3], "tied_ids": PackedInt32Array([3])})), "tied already")
	assert_false(RestraintsScript.can_act("tie", 3, 2, _state({"limp_ids": [3, 2]})), "nor do they act from the floor")


func test_cannot_act_on_yourself() -> void:
	assert_false(RestraintsScript.can_act("tie", 2, 2, _state({"limp_ids": [2]})))


func test_restrained_or_busy_actor_cannot_act() -> void:
	var limp := {"limp_ids": [3]}
	for over: Dictionary in [{"held_by": {2: 4}}, {"tied_ids": PackedInt32Array([2])},
			{"caught_ids": PackedInt32Array([2])}, {"carrying_ids": [2]}, {"nabbed_ids": [2]}]:
		var s := _state(limp)
		s.merge(over, true)
		assert_false(RestraintsScript.can_act("tie", 2, 3, s), str(over))


func test_one_person_can_untie() -> void:
	assert_true(RestraintsScript.can_act("untie", 2, 3, _state({"tied_ids": PackedInt32Array([3])})))
	assert_false(RestraintsScript.can_act("untie", 2, 3, _state()), "nothing to untie")


func test_nothing_allowed_while_not_active() -> void:
	var s := _state({"active": false, "limp_ids": [3], "tied_ids": PackedInt32Array([4])})
	for action in ["tie", "untie"]:
		assert_false(RestraintsScript.can_act(action, 2, 3, s), action)
	assert_false(RestraintsScript.can_act("untie", 2, 4, s))


func test_loosening_takes_a_while_and_keeps_its_progress() -> void:
	var half := RestraintsScript.loosen_step(0.0, true, RestraintsScript.SELF_UNTIE_TIME / 2.0)
	assert_almost_eq(half, 0.5, 0.001)
	assert_eq(RestraintsScript.loosen_step(half, false, 5.0), half, "let go: kept")
	assert_eq(RestraintsScript.loosen_step(0.9, true, 100.0), 1.0, "never past 1")


# --- Host flow --------------------------------------------------------------------

func test_tie_a_limp_player() -> void:
	_limp(3)
	r._start_action(2, "tie", 3)
	_tick(RestraintsScript.TIE_TIME + 0.1)
	assert_true(r.is_tied(3))
	assert_eq(fake.dropped, [3] as Array[int], "being tied drops your bag")


func test_a_standing_player_cant_be_tied() -> void:
	r._start_action(2, "tie", 3)
	_tick(RestraintsScript.TIE_TIME + 0.1)
	assert_false(r.is_tied(3))


func test_tie_out_of_range_is_refused() -> void:
	_limp(3)
	fake.players[3].position = Vector3(RestraintsScript.ACTION_RANGE + 1.0, 0, 0)
	r._start_action(2, "tie", 3)
	_tick(RestraintsScript.TIE_TIME + 0.1)
	assert_false(r.is_tied(3))


func test_one_person_unties() -> void:
	r.tied_ids = PackedInt32Array([3])
	r._start_action(2, "untie", 3)
	_tick(RestraintsScript.UNTIE_TIME + 0.1)
	assert_false(r.is_tied(3))


func test_a_tied_player_works_the_ropes_loose() -> void:
	r.tied_ids = PackedInt32Array([3])
	var events: Array = []
	fake.heist_event.connect(func(k: String, _d: Dictionary) -> void: events.append(k))
	r.set_loosening(3, true)
	_tick(RestraintsScript.SELF_UNTIE_TIME / 2.0)
	r.set_loosening(3, false)
	_tick(5.0)
	assert_almost_eq(r.loosened(3), 0.5, 0.01, "kept while they rest")
	assert_true(r.is_tied(3))
	r.set_loosening(3, true)
	_tick(RestraintsScript.SELF_UNTIE_TIME / 2.0 + 0.2)
	assert_false(r.is_tied(3), "free")
	assert_eq(r.loosened(3), 0.0, "progress cleared")
	assert_eq(events, ["untied_self"])


func test_loosening_needs_ropes() -> void:
	r.set_loosening(3, true)
	_tick(RestraintsScript.SELF_UNTIE_TIME + 1.0)
	assert_eq(r.loosened(3), 0.0)


func test_held_mirrors_who_is_carried() -> void:
	var b := _limp(3, 2)
	_tick(0.05)
	assert_true(r.is_held(3))
	assert_eq(r.grabber_of(3), 2)
	b.carried_by = 0
	_tick(0.05)
	assert_false(r.is_held(3), "put down")


func test_interaction_prompts_follow_the_rules() -> void:
	assert_true(r.get_interaction("player:3", 2).is_empty(), "nothing on a standing teammate")
	_limp(3)
	_tick(0.05)
	assert_eq(r.get_interaction("player:3", 2).get("hold_action"), "tie")
	r.tied_ids = PackedInt32Array([4])
	assert_eq(r.get_interaction("player:4", 2).get("hold_action"), "untie")
	assert_true(r.get_interaction("vault", 4).is_empty(), "not a player target")


func test_everything_clears_when_heist_is_not_running() -> void:
	_limp(3, 2)
	_tick(0.05)
	fake.active = false
	_tick(0.05)
	assert_false(r.is_held(3))
