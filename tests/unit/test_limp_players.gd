extends GutTest
## Knocked-out players go limp (#411): a crew KO lies as a LimpBody; carried, the
## knock-out holds up to 10 s in all; 8 Jump taps wriggle free; a limp player
## doesn't move themselves (the view rides the body); waking is a respawn the
## host takes for one (MoveGuard grace); a knocked-out crewmate carried into the
## van counts as aboard.

const HeistScript := preload("res://scripts/gameplay/heist.gd")
const PLAYER_SCENE := preload("res://scenes/player.tscn")
const B := 4242


class FakePlayer extends Node3D:
	func respawn(pos: Vector3, _yaw := 0.0) -> void:
		global_position = pos


var heist
var me: CharacterBody3D
var other: Node3D
var pn: Punches


func before_each() -> void:
	heist = HeistScript.new()
	add_child_autofree(heist)
	heist.players_root = Node3D.new()
	add_child_autofree(heist.players_root)
	me = PLAYER_SCENE.instantiate()
	me.name = str(multiplayer.get_unique_id())  # we are its authority
	heist.players_root.add_child(me)
	other = FakePlayer.new()
	other.name = str(B)
	heist.players_root.add_child(other)
	heist.reset_state()
	heist.start_heist()
	heist.unmasked_ids = PackedInt32Array()
	for r in heist.level.find_children("*", "NavigationRegion3D", true, false):
		(r as NavigationRegion3D).navigation_mesh = null
	for g in heist.get_guards():
		g.process_mode = Node.PROCESS_MODE_DISABLED
	for c in heist.get_civilians():
		c.process_mode = Node.PROCESS_MODE_DISABLED
	pn = heist.get_punches()
	me.global_position = Vector3(-2, 0.05, -5)
	other.global_position = Vector3(2, 0.0, -5)


func after_each() -> void:
	Network.dev_bot = false


func _id() -> int:
	return me.name.to_int()


func _limp() -> LimpBodies:
	return heist.get_limp_bodies()


## `who` takes a second punch: knocked out, limp.
func _ko(who: int) -> void:
	var r := Punches.resolve("crew", false, false, 1, false)
	pn._hit_crew(_id() if who != _id() else B, who, r, Vector3.FORWARD)


func test_a_carried_crewmate_stays_out_up_to_ten_seconds() -> void:
	assert_eq(Punches.ko_left(1.0, true, 4.0, 0.5), 1.0, "held while carried")
	assert_almost_eq(Punches.ko_left(1.0, true, 10.0, 0.5), 0.5, 0.001, "not past 10 s out")
	assert_almost_eq(Punches.ko_left(1.0, false, 2.0, 0.5), 0.5, 0.001, "on the floor it counts down")


func test_a_crew_knock_out_goes_limp() -> void:
	_ko(B)
	assert_true(pn.is_knocked_out(B))
	assert_not_null(_limp().body_for(other), "a limp body for the crewmate")
	assert_eq(_limp().player_id(other), B)


func test_carried_the_knock_out_holds() -> void:
	_ko(B)
	_limp().pick_up(_id(), _limp().body_for(other))
	var left: float = pn.knocked_out[B]
	pn._host_step(1.0)
	assert_eq(pn.knocked_out[B], left, "carried: still out")
	_limp().drop(_id())
	pn._host_step(1.0)
	assert_lt(pn.knocked_out.get(B, 0.0), left, "put down: the clock runs again")


func test_eight_taps_wriggle_free() -> void:
	_ko(B)
	var b := _limp().body_for(other)
	_limp().pick_up(_id(), b)
	for i in Punches.WRIGGLE_TAPS - 1:
		pn.wriggle(B, 100.0 + i * 0.1)
	assert_true(pn.is_knocked_out(B), "not yet")
	pn.wriggle(B, 100.0 + Punches.WRIGGLE_TAPS * 0.1)
	assert_false(pn.is_knocked_out(B), "wriggled free")
	assert_eq(b.carried_by, 0, "dropped by the carrier")
	assert_false(heist.hands_full(_id()))
	var again := Punches.resolve("crew", false, false, 1, pn._immune.has(B))
	assert_eq(again.result, "none", "KO immunity applies")


func test_wriggles_faster_than_a_human_dont_count() -> void:
	_ko(B)
	_limp().pick_up(_id(), _limp().body_for(other))
	for i in 20:
		pn.wriggle(B, 50.0)  # all at once: a script
	assert_true(pn.is_knocked_out(B))


func _tie(who: int) -> Node:
	var r = preload("res://scripts/gameplay/restraints.gd").new()
	r.heist = heist
	add_child_autofree(r)
	r.tied_ids = PackedInt32Array([who])
	return r


## The pick-up spec: tied, no wriggling (they work the ropes loose first, Restraints).
func test_a_tied_player_cant_wriggle() -> void:
	_ko(B)
	var r := _tie(B)
	var b := _limp().body_for(other)
	_limp().pick_up(_id(), b)
	for i in Punches.WRIGGLE_TAPS * 2:
		pn.wriggle(B, 200.0 + i * 0.2)
	assert_eq(b.carried_by, _id(), "taps ignored while tied")
	assert_eq(pn.wriggles_of(B), 0)
	r.tied_ids = PackedInt32Array()
	for i in Punches.WRIGGLE_TAPS:
		pn.wriggle(B, 300.0 + i * 0.2)
	assert_eq(b.carried_by, 0, "untied: 8 taps drop them")


## The pick-up spec: awake in someone's arms (knock-out over), 8 taps and they're
## out of your arms and on their feet.
func test_awake_in_your_arms_wriggles_free_and_stands() -> void:
	_ko(B)
	_limp().pick_up(_id(), _limp().body_for(other))
	pn.knocked_out = {}
	var events: Array = []
	heist.heist_event.connect(func(k: String, _d: Dictionary) -> void: events.append(k))
	for i in Punches.WRIGGLE_TAPS:
		pn.wriggle(B, 400.0 + i * 0.2)
	assert_null(_limp().body_for(other), "on their feet")
	assert_false(heist.hands_full(_id()))
	assert_has(events, "wriggled_free")


## Wriggles count per carry: put down, the tally starts again.
func test_wriggles_start_again_after_being_put_down() -> void:
	_ko(B)
	var b := _limp().body_for(other)
	_limp().pick_up(_id(), b)
	for i in Punches.WRIGGLE_TAPS - 1:
		pn.wriggle(B, 500.0 + i * 0.2)
	_limp().drop(_id())
	pn._host_step(0.01)
	assert_eq(pn.wriggles_of(B), 0, "forgotten once put down")
	_limp().pick_up(_id(), b)
	pn.wriggle(B, 510.0)
	assert_eq(b.carried_by, _id(), "one tap isn't an escape")


func test_no_wriggling_on_the_floor() -> void:
	_ko(B)
	for i in 12:
		pn.wriggle(B, 10.0 + i * 0.2)
	assert_true(pn.is_knocked_out(B), "only a carried crewmate wriggles")


func test_a_limp_player_does_not_move_himself() -> void:
	Network.dev_bot = true  # holds "walk forward"
	await wait_physics_frames(2)
	_ko(_id())
	var b := _limp().body_for(me)
	assert_not_null(b)
	assert_true(me.is_limp())
	await wait_seconds(1.5)
	b.global_position += Vector3(3, 0, 0)  # the host's physics moves the body
	await wait_physics_frames(3)
	var rest := b.rest_point()
	assert_almost_eq(Vector2(me.global_position.x, me.global_position.z), Vector2(rest.x, rest.z), Vector2.ONE * 0.1,
		"you lie where your body lies, walking or not")
	await wait_frames(2)
	var head: Node3D = me.get_node("Head")
	assert_lt(head.global_position.distance_to(b.head_point()), 0.05, "the view rides the body's head")


func test_waking_grants_move_grace() -> void:
	var mw = heist.get_node("MoveWatch")
	_ko(B)
	var b := _limp().body_for(other)
	var now := Time.get_ticks_msec() / 1000.0
	mw.observe(B, other.global_position, now)
	b.global_position += Vector3(6, 0, 0)
	await wait_physics_frames(2)  # the host graces a limp player each tick
	mw.observe(B, other.global_position + Vector3(6, 0, 0), now + 0.1)  # their synced position jumps with the body
	pn.knocked_out = {}
	await wait_seconds(3.5)
	assert_null(_limp().body_for(other), "up again")
	mw.observe(B, other.global_position, Time.get_ticks_msec() / 1000.0)
	assert_true(heist.move_ok(B), "no violation for the jump")


func test_a_knocked_out_crewmate_carried_into_the_van_is_aboard() -> void:
	_ko(B)
	var b := _limp().body_for(other)
	_limp().pick_up(_id(), b)
	var in_van: Vector3 = heist.VAN_ZONE.get_center() - Vector3(0, heist.VAN_ZONE.size.y / 2.0 - 0.05, 0)
	me.global_position = in_van
	await wait_physics_frames(3)
	# Their own machine keeps them at the body (player.gd); a stand-in does it here.
	other.global_position = b.rest_point()
	assert_true(heist.in_van_zone(me.global_position), "the carrier is in the van")
	assert_true(heist.in_van_zone(other.global_position), "so is the crewmate on their back")
	var aboard := 0
	for p in heist.get_free_players():
		if heist.in_van_zone(p.global_position):
			aboard += 1
	assert_eq(aboard, 2, "both count as aboard")
