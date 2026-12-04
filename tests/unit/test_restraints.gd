extends GutTest
## Unit tests for restraints.gd: the pure rule table (can_act, struggle_step) and
## the host-side flow (grab -> tie -> untie, struggle, releases) against a tiny
## stand-in heist with fake players.

const RestraintsScript := preload("res://scripts/gameplay/restraints.gd")


## Minimal stand-in for heist.gd: just what Restraints asks of the level.
class FakeHeist extends Node:
	var active := true
	var cuffed_ids := PackedInt32Array()
	var players := {}  # id -> Node3D
	var dropped: Array[int] = []

	func is_active() -> bool:
		return active

	func is_cuffed(id: int) -> bool:
		return id in cuffed_ids

	func get_player(id: int) -> Node3D:
		return players.get(id)

	func drop_bag_of(id: int) -> void:
		dropped.append(id)


var r
var fake: FakeHeist


func before_each() -> void:
	fake = FakeHeist.new()
	add_child_autofree(fake)
	for id in [2, 3, 4]:
		var p := Node3D.new()
		p.name = str(id)
		fake.add_child(p)
		fake.players[id] = p
	r = RestraintsScript.new()
	r.heist = fake
	add_child_autofree(r)


func _state(over := {}) -> Dictionary:
	var s := {"held_by": {}, "tied_ids": PackedInt32Array(), "caught_ids": PackedInt32Array(),
		"cooldown_ids": PackedInt32Array(), "active": true}
	s.merge(over, true)
	return s


func _tick(seconds: float) -> void:
	var step := 0.05
	var t := 0.0
	while t < seconds:
		r._host_step(step)
		t += step


# --- Rule table (pure) ----------------------------------------------------------

func test_anyone_can_grab_a_free_player() -> void:
	assert_true(RestraintsScript.can_act("grab", 2, 3, _state()))


func test_cannot_act_on_yourself() -> void:
	assert_false(RestraintsScript.can_act("grab", 2, 2, _state()))


func test_cannot_grab_tied_caught_held_or_cooling_down() -> void:
	assert_false(RestraintsScript.can_act("grab", 2, 3, _state({"tied_ids": PackedInt32Array([3])})), "tied")
	assert_false(RestraintsScript.can_act("grab", 2, 3, _state({"caught_ids": PackedInt32Array([3])})), "caught")
	assert_false(RestraintsScript.can_act("grab", 2, 3, _state({"held_by": {3: 4}})), "held")
	assert_false(RestraintsScript.can_act("grab", 2, 3, _state({"cooldown_ids": PackedInt32Array([3])})), "cooldown")


func test_restrained_or_busy_actor_cannot_act() -> void:
	assert_false(RestraintsScript.can_act("grab", 2, 3, _state({"held_by": {2: 4}})), "actor is held")
	assert_false(RestraintsScript.can_act("grab", 2, 3, _state({"tied_ids": PackedInt32Array([2])})), "actor is tied")
	assert_false(RestraintsScript.can_act("grab", 2, 3, _state({"caught_ids": PackedInt32Array([2])})), "actor is caught")
	assert_false(RestraintsScript.can_act("grab", 2, 3, _state({"held_by": {4: 2}})), "actor is busy holding 4")


func test_tie_requires_target_held_by_someone_else() -> void:
	assert_false(RestraintsScript.can_act("tie", 2, 3, _state()), "not held")
	assert_false(RestraintsScript.can_act("tie", 2, 3, _state({"held_by": {3: 2}})), "can't tie your own grab")
	assert_true(RestraintsScript.can_act("tie", 4, 3, _state({"held_by": {3: 2}})), "second person ties")


func test_one_person_can_untie() -> void:
	assert_true(RestraintsScript.can_act("untie", 2, 3, _state({"tied_ids": PackedInt32Array([3])})))
	assert_false(RestraintsScript.can_act("untie", 2, 3, _state()), "nothing to untie")


func test_nothing_allowed_while_not_active() -> void:
	var s := _state({"active": false, "held_by": {3: 2}, "tied_ids": PackedInt32Array([4])})
	for action in ["grab", "tie", "untie"]:
		assert_false(RestraintsScript.can_act(action, 4, 3, s), action)
	assert_false(RestraintsScript.can_act("untie", 2, 4, s))


func test_struggle_does_not_fill_while_tie_in_progress() -> void:
	var one_tap := 1.0 / RestraintsScript.STRUGGLE_TAPS
	assert_almost_eq(RestraintsScript.struggle_step(0.0, false, true, 0.0), one_tap, 0.0001, "tap fills")
	assert_eq(RestraintsScript.struggle_step(0.5, true, true, 0.0), 0.5, "tie in progress: tap does nothing")
	assert_lt(RestraintsScript.struggle_step(0.5, false, false, 1.0), 0.5, "decays when idle")
	assert_eq(RestraintsScript.struggle_step(0.0, false, false, 1.0), 0.0, "never below 0")


# --- Host flow --------------------------------------------------------------------

func test_grab_then_second_player_ties() -> void:
	r._start_action(2, "grab", 3)
	_tick(RestraintsScript.GRAB_TIME + 0.1)
	assert_true(r.is_held(3))
	assert_eq(r.grabber_of(3), 2)
	r._start_action(4, "tie", 3)
	_tick(RestraintsScript.TIE_TIME + 0.1)
	assert_true(r.is_tied(3))
	assert_false(r.is_held(3), "tying ends the grab")
	assert_eq(fake.dropped, [3] as Array[int], "being tied drops your bag")


func test_releasing_e_ends_the_grab() -> void:
	r._start_action(2, "grab", 3)
	_tick(RestraintsScript.GRAB_TIME + 0.1)
	r._end_action(2)
	assert_false(r.is_held(3))


func test_grab_ends_when_grabber_walks_away() -> void:
	r._start_action(2, "grab", 3)
	_tick(RestraintsScript.GRAB_TIME + 0.1)
	fake.players[2].position = Vector3(RestraintsScript.HOLD_BREAK_RANGE + 1.0, 0, 0)
	_tick(0.1)
	assert_false(r.is_held(3))


func test_grab_ends_when_grabber_leaves() -> void:
	r._start_action(2, "grab", 3)
	_tick(RestraintsScript.GRAB_TIME + 0.1)
	r._on_peer_disconnected(2)
	assert_false(r.is_held(3))


func test_grab_out_of_range_is_refused() -> void:
	fake.players[3].position = Vector3(RestraintsScript.GRAB_RANGE + 1.0, 0, 0)
	r._start_action(2, "grab", 3)
	_tick(RestraintsScript.GRAB_TIME + 0.1)
	assert_false(r.is_held(3))


func test_struggle_breaks_free_then_cooldown_blocks_regrab() -> void:
	r._start_action(2, "grab", 3)
	_tick(RestraintsScript.GRAB_TIME + 0.1)
	for i in RestraintsScript.STRUGGLE_TAPS:
		r._struggle_tap(3, 100.0 + i * 0.1)  # a human pace: taps faster than 15/s don't count (K15)
	_tick(0.05)
	assert_false(r.is_held(3), "broke free")
	r._end_action(2)
	r._start_action(4, "grab", 3)
	_tick(RestraintsScript.GRAB_TIME + 0.1)
	assert_false(r.is_held(3), "can't be re-grabbed during cooldown")
	_tick(RestraintsScript.REGRAB_COOLDOWN)
	r._end_action(4)
	r._start_action(4, "grab", 3)
	_tick(RestraintsScript.GRAB_TIME + 0.1)
	assert_true(r.is_held(3), "grabbable again after cooldown")


func test_struggle_does_nothing_while_being_tied() -> void:
	r._start_action(2, "grab", 3)
	_tick(RestraintsScript.GRAB_TIME + 0.1)
	r._start_action(4, "tie", 3)
	_tick(0.1)
	for i in RestraintsScript.STRUGGLE_TAPS:
		r._struggle_tap(3)
	_tick(RestraintsScript.TIE_TIME)
	assert_true(r.is_tied(3), "the two-person team beats the struggle")


func test_one_person_unties() -> void:
	r._start_action(2, "grab", 3)
	_tick(RestraintsScript.GRAB_TIME + 0.1)
	r._start_action(4, "tie", 3)
	_tick(RestraintsScript.TIE_TIME + 0.1)
	r._end_action(2)
	r._start_action(2, "untie", 3)
	_tick(RestraintsScript.UNTIE_TIME + 0.1)
	assert_false(r.is_tied(3))


func test_interaction_prompts_follow_the_rules() -> void:
	assert_eq(r.get_interaction("player:3", 2).get("hold_action"), "grab")
	r._start_action(2, "grab", 3)
	_tick(RestraintsScript.GRAB_TIME + 0.1)
	assert_true(r.get_interaction("player:3", 2).is_empty(), "the grabber can't do more to their own grab")
	assert_eq(r.get_interaction("player:3", 4).get("hold_action"), "tie")
	assert_true(r.get_interaction("vault", 4).is_empty(), "not a player target")


func test_everything_clears_when_heist_is_not_running() -> void:
	r._start_action(2, "grab", 3)
	_tick(RestraintsScript.GRAB_TIME + 0.1)
	fake.active = false
	_tick(0.05)
	assert_false(r.is_held(3))


## A player lying limp (knocked out, knocked down, slipped) isn't grabbed: E ties
## them from the floor (anyone, quicker), T picks them up (LimpBodies).
func test_a_limp_player_is_tied_not_grabbed() -> void:
	var limp := _state({"limp_ids": [3]})
	assert_false(RestraintsScript.can_act("grab", 2, 3, limp), "limp: no grab")
	assert_true(RestraintsScript.can_act("grab", 2, 3, _state({"limp_ids": [4]})), "someone else limp")
	assert_true(RestraintsScript.can_act("tie", 2, 3, limp), "tied from the floor, no grab first")
	assert_false(RestraintsScript.can_act("tie", 2, 3, _state()), "on their feet: grab first")
	assert_eq(RestraintsScript.tie_time(3, limp), RestraintsScript.LIMP_TIE_TIME)
	assert_eq(RestraintsScript.tie_time(3, _state()), RestraintsScript.TIE_TIME)
	assert_false(RestraintsScript.can_act("grab", 3, 2, limp), "nor do they act from the floor")
