extends GutTest
## Knock-downs (#416): hard hits knock a conscious character flat for a moment.
## The pure rules: a fast heavy object, the thermal charge's blast, how long,
## immunity after getting up, and who can't fall.


func test_a_fast_heavy_object_knocks_down() -> void:
	assert_eq(KnockDowns.from_object(8.0, 6.0), KnockDowns.OBJECT)
	assert_eq(KnockDowns.from_object(5.9, 6.0), 0.0, "too slow")
	assert_eq(KnockDowns.from_object(8.0, 2.0), 0.0, "a thrown tool only bonks")


func test_a_thrown_body_knocks_down_slower() -> void:
	assert_eq(KnockDowns.from_body(4.5), KnockDowns.OBJECT, "heavy: a body at its throw speed does it")
	assert_eq(KnockDowns.from_body(3.0), 0.0, "a body dropped, rolled or shoved doesn't")


func test_the_blast_within_range() -> void:
	assert_eq(KnockDowns.from_blast(3.9, 4.0), KnockDowns.BLAST)
	assert_eq(KnockDowns.from_blast(4.1, 4.0), 0.0)


func test_sprint_collisions() -> void:
	assert_eq(KnockDowns.from_sprint(6.0, true, 0.7), KnockDowns.SHORT)
	assert_eq(KnockDowns.from_sprint(6.0, false, 0.7), 0.0, "nobody sprinting")
	assert_eq(KnockDowns.from_sprint(3.0, true, 0.7), 0.0, "too slow")
	assert_eq(KnockDowns.from_sprint(6.0, true, 0.9), 0.0, "not touching")


func test_a_second_bonk_in_three_seconds() -> void:
	assert_eq(KnockDowns.from_bonks(10.0, 12.5), KnockDowns.SHORT)
	assert_eq(KnockDowns.from_bonks(10.0, 13.5), 0.0)
	assert_eq(KnockDowns.from_bonks(-INF, 13.5), 0.0, "a first bonk only bonks")


func test_immunity_after_getting_up() -> void:
	assert_true(KnockDowns.immune(10.0, 13.9))
	assert_false(KnockDowns.immune(10.0, 14.1))
	assert_false(KnockDowns.immune(-INF, 0.0), "never knocked down: not immune")


func test_tied_cuffed_held_or_limp_never_fall() -> void:
	for k in ["tied", "cuffed", "held", "limp"]:
		assert_false(KnockDowns.can_fall({k: true}), k)
	assert_true(KnockDowns.can_fall({}))
	assert_true(KnockDowns.can_fall({"tied": false, "limp": false}))


# --- KnockDownWatch on a real heist (#416, Task 2: blasts and the rules around them) -----

const HeistScript := preload("res://scripts/gameplay/heist.gd")


class FakePlayer extends Node3D:
	func respawn(pos: Vector3, _yaw := 0.0) -> void:
		global_position = pos


var heist
var me: Node3D


func _setup() -> void:
	heist = HeistScript.new()
	add_child_autofree(heist)
	heist.players_root = Node3D.new()
	add_child_autofree(heist.players_root)
	me = FakePlayer.new()
	me.name = str(multiplayer.get_unique_id())
	heist.players_root.add_child(me)
	me.global_position = Vector3(30, 0.1, 30)
	heist.reset_state()
	heist.start_heist()
	heist.unmasked_ids = PackedInt32Array()
	for r in heist.level.find_children("*", "NavigationRegion3D", true, false):
		(r as NavigationRegion3D).navigation_mesh = null
	for g in heist.get_guards():
		g.process_mode = Node.PROCESS_MODE_DISABLED
		g.global_position = Vector3(-14, 0, -20)
	for c in heist.get_civilians():
		c.process_mode = Node.PROCESS_MODE_DISABLED
		c.global_position = Vector3(14, 0, -20)


func _kd() -> KnockDownWatch:
	return heist.get_knock_downs()


func _guard() -> Node3D:
	var g: Node3D = heist.level.find_child("GuardHall", true, false)
	g.global_position = Vector3(-2, 0, -5)
	g.process_mode = Node.PROCESS_MODE_INHERIT
	return g


func test_the_blast_knocks_down_everyone_within_four_metres() -> void:
	_setup()
	var g := _guard()
	var c: Civilian = heist.level.find_child("Customer1", true, false)
	var at := Vector3(-2, 0, -8)  # the guard 3 m off, me 3.5 m, the customer 5 m
	me.global_position = at + Vector3(3.5, 0.1, 0)
	c.global_position = at + Vector3(-5, 0, 0)
	_kd().blast(at, 4.0)
	var limp: LimpBodies = heist.get_limp_bodies()
	assert_not_null(limp.body_for(g), "the guard at 3 m goes down")
	assert_not_null(limp.body_for(me), "so do I at 3.5 m")
	assert_null(limp.body_for(c), "the customer at 5 m doesn't")
	assert_eq(g.down_left, 0.0, "a knock-down isn't a knock-out")
	assert_true(_kd().is_down(g))
	assert_false(g in heist.get_bodies(), "knocked flat for a moment: not a body to report")


func test_knock_downs_are_loud() -> void:
	_setup()
	var g := _guard()
	var noises: Array = []
	heist.noise_made.connect(func(p: Vector3, r: float, _w: bool) -> void: noises.append([p, r]))
	assert_true(_kd().knock_down(g, Vector3(3, 1, 0), KnockDowns.OBJECT, 0, Vector3(-6, 0, -5)))
	assert_eq(noises.size(), 1)
	if noises.size() == 1:
		assert_eq(noises[0][1], KnockDowns.NOISE)
		assert_lt((noises[0][0] as Vector3).distance_to(Vector3(-2, 0, -5)), 0.5, "at the victim")


func test_he_gets_up_investigating_where_it_came_from() -> void:
	_setup()
	var g := _guard()
	var from := Vector3(-8, 0, -5)
	_kd().knock_down(g, Vector3(3, 1, 0), 1.0, 0, from)
	await wait_seconds(4.5)
	assert_false(g.is_limp(), "up again")
	assert_false(_kd().is_down(g))
	assert_eq(g.down_left, 0.0)
	assert_true(g.curious or g.is_investigating(), "he goes to look where it came from")


func test_an_alarmed_guard_gets_up_still_alarmed() -> void:
	_setup()
	var g := _guard()
	heist.raise_alarm("test")
	_kd().knock_down(g, Vector3(3, 1, 0), 1.0)
	await wait_seconds(4.5)
	assert_false(g.is_limp())
	assert_true(heist.is_alarm(), "still the alarm")
	assert_true(g.alerted, "and he's still on it")


func test_immunity_and_who_cant_fall() -> void:
	_setup()
	var g := _guard()
	assert_true(_kd().knock_down(g, Vector3.ZERO, 0.5))
	assert_false(_kd().knock_down(g, Vector3.ZERO, 0.5), "already limp")
	await wait_seconds(4.0)
	assert_false(g.is_limp())
	assert_false(_kd().knock_down(g, Vector3.ZERO, 0.5), "immune just after getting up")
	var t: Node3D = heist.level.find_child("GuardVault", true, false)
	t.knock_out(30.0)
	t.set_tied(true)
	assert_false(_kd().knock_down(t, Vector3.ZERO, 1.0), "tied: never")


func test_a_knocked_down_player_drops_what_they_carry() -> void:
	_setup()
	var bag = heist.get_bags()[0]
	bag.carried_by = me.name.to_int()
	assert_true(_kd().knock_down(me, Vector3(0, 1, 2), KnockDowns.OBJECT))
	assert_null(heist.carried_item(me.name.to_int()), "dropped the bag")
	assert_not_null(heist.get_limp_bodies().body_for(me), "limp")
	assert_false(heist.get_punches().is_knocked_out(me.name.to_int()), "not a crew knock-out")


func test_a_knock_down_shows_stars_for_its_length_only() -> void:
	_setup()
	var g := _guard()
	_kd().knock_down(g, Vector3(2, 1, 0), 0.5)
	await wait_frames(30)
	assert_eq(g.npc_body.get_pose(), "out", "the knocked-out pose, stars and all, while down")
	await wait_seconds(4.0)
	assert_false(g.is_limp())
	await wait_frames(3)
	assert_ne(g.npc_body.get_pose(), "out", "no stars once up")


# --- Objects (#416 with Part 2's physical items) -----------------------------------------

func test_a_thrown_chair_knocks_a_guard_down_and_he_gets_up_investigating() -> void:
	_setup()
	var g := _guard()
	var relay: Node = heist.get_tree().get_first_node_in_group("shoves")
	assert_not_null(relay, "Part 2's relay is there")
	await wait_frames(2)  # the watch hooks the relay a frame in
	var from := Vector3(-7, 1, -5)
	relay.item_struck.emit(null, g, 8.0, 6.0, me.name.to_int(), from)  # a 6 kg chair at 8 m/s
	assert_true(g.is_limp(), "he went down")
	assert_eq(g.down_left, 0.0, "not knocked out")
	await wait_seconds(4.5)
	assert_false(g.is_limp(), "up again")
	assert_true(g.curious or g.is_investigating(), "looking where it came from")


func test_a_light_or_slow_thing_only_bonks() -> void:
	_setup()
	var g := _guard()
	assert_false(_kd().object_hit(g, 8.0, 2.0, 1, Vector3(-6, 1, -5)), "a tool: too light")
	assert_false(_kd().object_hit(g, 5.0, 6.0, 1, Vector3(-6, 1, -5)), "a lob: too slow")
	assert_false(g.is_limp())


func test_a_thrown_body_counts_as_heavy() -> void:
	_setup()
	var g := _guard()
	assert_true(_kd().object_hit(g, 4.5, KnockDownWatch.BODY_MASS, 1, Vector3(-6, 1, -5)), "a body at its throw speed knocks him down")


func test_a_tumbling_customer_hit_hard_is_knocked_down() -> void:
	_setup()
	var c: Civilian = heist.level.find_child("Customer1", true, false)
	c.global_position = Vector3(2, 0, -5)
	c.tumble(2.0)  # the bonk's own tumble
	assert_true(_kd().object_hit(c, 8.0, 6.0, 1, Vector3(-2, 1, -5)), "the tumble becomes a knock-down")
	assert_true(_kd().is_down(c))


func test_a_guard_knocked_flat_lets_go_of_whoever_he_held() -> void:
	_setup()
	var g := _guard()
	var catch: GuardCatch = heist.get_guard_catch()
	me.global_position = g.global_position + Vector3(0, 0, 0.8)
	heist.raise_alarm("test")
	assert_true(heist.guard_grab(me.name.to_int(), g), "he grabbed me")
	assert_true(_kd().knock_down(g, Vector3(2, 1, 0), KnockDowns.BLAST, 0, g.global_position + Vector3(-3, 0, 0)))
	assert_eq(catch.holding(str(g.name)), 0, "knocked flat: he lets go")
	assert_false(heist.is_nabbed(me.name.to_int()))


# --- Sprint collisions and double bonks (#417) ---------------------------------------------

class FakeRunner extends Node3D:
	var gait := 0
	var net_position := Vector3.ZERO

	func respawn(pos: Vector3, _yaw := 0.0) -> void:
		global_position = pos


func _runner(id: int, at: Vector3, gait: int) -> FakeRunner:
	var r := FakeRunner.new()
	r.name = str(id)
	heist.players_root.add_child(r)
	r.global_position = at
	r.net_position = at
	r.gait = gait
	return r


## Moves both runners to `xa` and `xb` on x and has the watch look at `t`.
func _step(a: FakeRunner, b: FakeRunner, xa: float, xb: float, t: float) -> int:
	for p: Array in [[a, xa], [b, xb]]:
		var r: FakeRunner = p[0]
		r.net_position = Vector3(p[1], 0.1, 30)
		r.global_position = r.net_position
	return _kd().check_sprints(t)


## Two runners heading at each other along x, closing at `closing` m/s, sampled
## every 0.05 s from 3 m apart until they're 0.4 m apart; how many fell.
func _run_at_each_other(a: FakeRunner, b: FakeRunner, closing: float, t0 := 100.0) -> int:
	var fell := 0
	var gap := 3.0
	var t := t0
	while gap > 0.4:
		fell += _step(a, b, 40.0 - gap / 2.0, 40.0 + gap / 2.0, t)
		gap -= closing * 0.05
		t += 0.05
	return fell


func test_two_sprinters_collide_and_both_fall() -> void:
	_setup()
	var a := _runner(201, Vector3(38.5, 0.1, 30), Footsteps.GAIT_SPRINT)
	var b := _runner(202, Vector3(41.5, 0.1, 30), Footsteps.GAIT_SPRINT)
	assert_eq(_run_at_each_other(a, b, 12.0), 2, "both go down")
	assert_true(_kd().is_down(a))
	assert_true(_kd().is_down(b))
	assert_not_null(heist.get_limp_bodies().body_for(a), "limp")
	assert_false(heist.get_punches().is_knocked_out(201), "a knock-down, not a crew knock-out")


func test_one_sprinter_is_enough() -> void:
	_setup()
	var a := _runner(201, Vector3(38.5, 0.1, 30), Footsteps.GAIT_SPRINT)
	var b := _runner(202, Vector3(41.5, 0.1, 30), Footsteps.GAIT_WALK)
	assert_eq(_run_at_each_other(a, b, 7.0 + 4.5), 2, "a sprinter into a walker coming the other way: both")


func test_walking_into_someone_never_knocks_down() -> void:
	_setup()
	var a := _runner(201, Vector3(38.5, 0.1, 30), Footsteps.GAIT_WALK)
	var b := _runner(202, Vector3(41.5, 0.1, 30), Footsteps.GAIT_WALK)
	assert_eq(_run_at_each_other(a, b, 9.0), 0, "two walkers: nobody, however fast it looks")
	var c := _runner(203, Vector3(20, 0.1, 30), Footsteps.GAIT_SPRINT)
	var d := _runner(204, Vector3(23, 0.1, 30), Footsteps.GAIT_STILL)
	c.queue_free()
	d.queue_free()
	a.gait = Footsteps.GAIT_SPRINT
	assert_eq(_run_at_each_other(a, b, 3.0, 200.0), 0, "a sprinter brushing past slowly: nobody")


func test_no_chain_between_two_sprinters() -> void:
	_setup()
	var a := _runner(201, Vector3(38.5, 0.1, 30), Footsteps.GAIT_SPRINT)
	var b := _runner(202, Vector3(41.5, 0.1, 30), Footsteps.GAIT_SPRINT)
	var now := Time.get_ticks_msec() / 1000.0
	_kd()._up_at[a] = now - 2.0  # both got up 2 s ago
	_kd()._up_at[b] = now - 2.0
	assert_eq(_run_at_each_other(a, b, 12.0, now), 0, "immune: no pinball")


func test_a_teleport_is_not_a_sprint() -> void:
	_setup()
	var a := _runner(201, Vector3(10, 0.1, 30), Footsteps.GAIT_SPRINT)
	var b := _runner(202, Vector3(41, 0.1, 30), Footsteps.GAIT_SPRINT)
	_step(a, b, 10.0, 41.0, 100.0)
	assert_eq(_step(a, b, 39.8, 40.3, 100.2), 0, "Play again's respawn next to someone isn't a collision")


func test_the_collision_is_loud_and_says_so() -> void:
	_setup()
	watch_signals(heist)
	var a := _runner(201, Vector3(38.5, 0.1, 30), Footsteps.GAIT_SPRINT)
	var b := _runner(202, Vector3(41.5, 0.1, 30), Footsteps.GAIT_SPRINT)
	_run_at_each_other(a, b, 12.0)
	var params = get_signal_parameters(heist, "heist_event")
	assert_eq(params[0], "knocked_down")
	assert_eq(params[1].cause, "sprint")
	assert_eq(params[1].seconds, KnockDowns.SHORT)


func test_a_second_bonk_knocks_down() -> void:
	_setup()
	var c: Civilian = heist.level.find_child("Customer1", true, false)
	c.global_position = Vector3(2, 0, -5)
	var bag = heist.get_bags()[0]
	var by := me.name.to_int()
	var bonk: Bonk = heist._bonk
	bonk._react(c, "civilian", bag, by, 50.0)
	assert_false(_kd().is_down(c), "a first bonk only tumbles her")
	watch_signals(heist)
	bonk._react(c, "civilian", bag, by, 52.0)  # past the 2 s cooldown, inside the 3 s window
	assert_true(_kd().is_down(c), "the second one knocks her flat")
	assert_signal_emitted_with_parameters(heist, "heist_event", ["civilian_flattened", {"by": by, "civilian": str(c.name), "what": Bonk.what_of(bag)}])


func test_a_bonk_after_the_window_only_bonks() -> void:
	_setup()
	var g := _guard()
	var bag = heist.get_bags()[0]
	var bonk: Bonk = heist._bonk
	bonk._react(g, "guard", bag, me.name.to_int(), 50.0)
	bonk._react(g, "guard", bag, me.name.to_int(), 53.5)
	assert_false(_kd().is_down(g), "3.5 s later: just another stagger")


func test_a_double_bonk_respects_immunity() -> void:
	_setup()
	var g := _guard()
	var bag = heist.get_bags()[0]
	var bonk: Bonk = heist._bonk
	_kd()._up_at[g] = Time.get_ticks_msec() / 1000.0 - 1.0  # just got up
	bonk._react(g, "guard", bag, me.name.to_int(), 50.0)
	bonk._react(g, "guard", bag, me.name.to_int(), 52.0)
	assert_false(_kd().is_down(g), "up 1 s ago: immune, a stagger instead")


func test_a_flattened_guard_barks_his_own_lines() -> void:
	assert_eq(Barks.event_bark("guard_flattened"), ["guard", "flattened"])
	assert_eq(Barks.LINES.guard.flattened.size(), 3)
	assert_eq(Barks.event_bark("civilian_flattened"), ["civilian", "scream"])


func test_the_reel_credits_sprint_crashes_and_double_bonks() -> void:
	var f := BlooperReel.new_facts()
	BlooperReel.record(f, "knocked_down", {"who": "202", "by": 201, "seconds": 1.5, "cause": "sprint"}, 30.0)
	BlooperReel.record(f, "knocked_down", {"who": "201", "by": 202, "seconds": 1.5, "cause": "sprint"}, 30.0)
	BlooperReel.record(f, "guard_flattened", {"by": 202, "guard": "GuardHall", "what": "bag"}, 40.0)
	var ctx := {"players": [{"id": 201, "name": "Rook"}, {"id": 202, "name": "Ace"}], "duration": 300.0}
	var texts: Array[String] = []
	for c: Dictionary in BlooperReel.candidates(f, ctx):
		texts.append(I18n.show(str(c.text)))
	var all := " | ".join(texts)
	assert_string_contains(all, "Rook and Ace ran into each other at full sprint.")
	assert_string_contains(all, "Ace bonked someone twice in a row and flattened them.")


## QA (#417): both or neither. Someone in the get-up immunity, or lying limp,
## doesn't flatten the other one.
func test_an_immune_runner_flattens_nobody() -> void:
	_setup()
	var a := _runner(201, Vector3(38.5, 0.1, 30), Footsteps.GAIT_SPRINT)
	var b := _runner(202, Vector3(41.5, 0.1, 30), Footsteps.GAIT_SPRINT)
	var now := Time.get_ticks_msec() / 1000.0
	_kd()._up_at[a] = now - 1.0  # only a just got up
	assert_eq(_run_at_each_other(a, b, 12.0, now), 0, "a is immune, so b stays up too")
	assert_false(_kd().is_down(b))


func test_sprinting_into_someone_down_flattens_nobody() -> void:
	_setup()
	var a := _runner(201, Vector3(38.5, 0.1, 30), Footsteps.GAIT_SPRINT)
	var b := _runner(202, Vector3(41.5, 0.1, 30), Footsteps.GAIT_STILL)
	assert_true(_kd().knock_down(b, Vector3.ZERO, KnockDowns.OBJECT), "b is down already")
	assert_eq(_run_at_each_other(a, b, 7.0), 0, "running into a body on the floor: nobody")
	assert_false(_kd().is_down(a))


## QA (#417): a walk read through 30 Hz steps mustn't look like a run.
func test_a_stepped_walk_reads_as_a_walk() -> void:
	_setup()
	var a := _runner(201, Vector3(10, 0.1, 30), Footsteps.GAIT_WALK)
	var b := _runner(202, Vector3(41, 0.1, 30), Footsteps.GAIT_STILL)
	_kd().check_sprints(100.0)
	# 4.5 m/s in 1/30 s steps; the host looks at 0.21 s, having seen 7 steps.
	a.net_position = Vector3(10 + 4.5 * 7.0 / 30.0, 0.1, 30)
	_kd().check_sprints(100.2)  # one step bunched in: it reads 5.25 m/s
	assert_eq((_kd()._vel[a] as Vector3).length(), KnockDownWatch.gait_cap(Footsteps.GAIT_WALK), "capped at a walk")
	assert_lt((_kd()._vel[a] as Vector3).length(), KnockDowns.SPRINT_CLOSING, "under the closing threshold")
	assert_eq(KnockDownWatch.gait_cap(Footsteps.GAIT_SPRINT), 7.5)


## QA (#417): after a flatten, it takes two fresh bonks to flatten them again.
func test_a_flatten_needs_two_fresh_bonks() -> void:
	_setup()
	var g := _guard()
	var bag = heist.get_bags()[0]
	var bonk: Bonk = heist._bonk
	var by := me.name.to_int()
	bonk._react(g, "guard", bag, by, 50.0)
	bonk._react(g, "guard", bag, by, 52.0)
	assert_true(_kd().is_down(g), "flattened")
	heist.get_limp_bodies().wake(g, false)  # up again...
	_kd()._down.erase(g)
	_kd()._up_at.erase(g)  # ...long enough ago to be past immunity
	bonk._react(g, "guard", bag, by, 54.0)
	assert_false(_kd().is_down(g), "one bonk after a flatten only staggers")
	bonk._react(g, "guard", bag, by, 56.0)
	assert_true(_kd().is_down(g), "the second fresh one flattens again")


## QA (#417): an emptied guard name falls through to the next key.
func test_a_bark_skips_an_empty_guard() -> void:
	assert_eq(Barks.speaker_of({"guard": "", "id": 7}), 7, "wriggled free of a guard that's gone: the player")
	assert_eq(Barks.speaker_of({"by": 3, "guard": "GuardHall", "what": "bag"}), "GuardHall", "a flattened guard barks himself")
	assert_eq(Barks.speaker_of({"civilian": "Customer1", "by": 3}), "Customer1")
	assert_null(Barks.speaker_of({}))
