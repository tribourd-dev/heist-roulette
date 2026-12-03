extends GutTest
## LimpBodies (#409): anyone knocked out goes limp. A guard or civilian out cold
## lies as a LimpBody where they fell; guards find the body where it lies;
## tied characters never go limp; a bonked civilian is limp for the tumble only;
## they get up where the body came to rest. Walking into a body shoves it, a
## punch sends it along the swing, a blast throws it, and waking snaps to the
## navmesh on the same storey.

const HeistScript := preload("res://scripts/gameplay/heist.gd")

class FakePlayer extends Node3D:
	func respawn(pos: Vector3, _yaw := 0.0) -> void:
		global_position = pos


var heist
var me: Node3D


func before_each() -> void:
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
	heist.unmasked_ids = PackedInt32Array()  # masked: punching needs a mask
	for r in heist.level.find_children("*", "NavigationRegion3D", true, false):
		(r as NavigationRegion3D).navigation_mesh = null  # nothing to wait for but physics
	for g in heist.get_guards():
		g.process_mode = Node.PROCESS_MODE_DISABLED
	for c in heist.get_civilians():
		c.process_mode = Node.PROCESS_MODE_DISABLED


func _limp() -> LimpBodies:
	return heist.get_limp_bodies()


## The hall guard, moved to an open spot of the hall.
func _guard() -> Node3D:
	var g: Node3D = heist.level.find_child("GuardHall", true, false)
	g.global_position = Vector3(-2, 0, -5)
	g.rotation = Vector3.ZERO
	return g


func _civ() -> Civilian:
	var c: Civilian = heist.level.find_child("Customer1", true, false)
	c.global_position = Vector3(3, 0, -5)
	return c


func test_a_knocked_out_guard_goes_limp_where_he_stood() -> void:
	var g := _guard()
	var at := g.global_position
	g.knock_out(45.0)
	var b: LimpBody = _limp().body_for(g)
	assert_not_null(b, "a limp body stands in for him")
	if b == null:
		return
	assert_almost_eq(b.global_position.distance_to(at + Vector3(0, LimpBody.HEIGHT / 2.0, 0)), 0.0, 0.3)
	assert_true(g.is_limp())
	assert_eq(g.npc_body.get_parent(), b, "his cartoon body lies on the sack")
	assert_eq(b.collision_mask & g.collision_layer, 0, "the body never bumps into him")
	assert_eq(_limp().character_for(b), g)
	assert_true(g in heist.get_bodies(), "still a body for the rules")


func test_he_wakes_where_the_body_came_to_rest() -> void:
	var g := _guard()
	var start := g.global_position
	g.knock_out(45.0)
	_limp().body_for(g).push(Vector3(5, 2, 0) * LimpBody.MASS)
	await wait_seconds(0.6)
	g.down_left = 0.0  # his knock-out ends (his own clock is parked in this test)
	await wait_seconds(4.0)
	assert_null(_limp().body_for(g), "the body is gone once he's up")
	assert_false(g.is_limp())
	assert_gt(g.global_position.distance_to(start), 1.0, "he got up where he landed")
	assert_eq(g.npc_body.get_parent(), g, "his cartoon body is his again")


func test_he_stays_down_while_still_out_cold() -> void:
	var g := _guard()
	g.knock_out(45.0)
	await wait_seconds(3.0)
	assert_not_null(_limp().body_for(g), "out cold: still limp, at rest")


func test_guards_find_the_body_where_it_lies() -> void:
	var g := _guard()
	g.knock_out(45.0)
	var b := _limp().body_for(g)
	b.global_position += Vector3(4, 0, 0)
	assert_almost_eq(heist.body_position(g), b.global_position, Vector3.ONE * 0.01)
	await wait_physics_frames(2)
	assert_almost_eq(Vector2(g.global_position.x, g.global_position.z), Vector2(b.global_position.x, b.global_position.z),
		Vector2.ONE * 0.1, "and the rules that ask where he is get the body's place")


func test_tied_characters_never_go_limp() -> void:
	var g := _guard()
	g.knock_out(45.0)
	g.set_tied(true)
	assert_null(_limp().body_for(g), "tied: back to the tied pose, dragged as today")
	assert_eq(g.npc_body.get_parent(), g)
	g.set_tied(false)
	var c := _civ()
	c.knock_out(45.0)
	c.set_tied(true)
	assert_null(_limp().body_for(c), "a tied customer neither")


func test_hands_up_is_not_limp() -> void:
	var g := _guard()
	g.surrender(10.0)
	assert_null(_limp().body_for(g), "held up: on his knees, hands up")
	var c := _civ()
	c.surrender(10.0)
	assert_null(_limp().body_for(c))


func test_a_bonked_civilian_is_limp_for_her_tumble_only() -> void:
	var c := _civ()
	c.tumble(2.0)
	assert_not_null(_limp().body_for(c))
	await wait_seconds(3.5)
	assert_null(_limp().body_for(c), "up again after the tumble")


func test_a_knocked_out_civilian_goes_limp() -> void:
	var c := _civ()
	c.knock_out(45.0)
	assert_not_null(_limp().body_for(c))
	assert_true(c in heist.get_bodies())


func test_a_limp_guard_is_out_until_he_is_up() -> void:
	var g := _guard()
	g.process_mode = Node.PROCESS_MODE_INHERIT  # his own clock and brain run
	g.knock_out(0.3)
	assert_true(g.is_out())
	await wait_physics_frames(30)  # his knock-out is over; the body may still be moving
	if g.is_limp():
		assert_true(g.is_out(), "still lying limp: out (nobody holds him up, he doesn't sleep on his rail)")
		assert_false(g.can_sleep())
	await wait_seconds(4.0)
	assert_false(g.is_limp(), "up within the 3 s wait")
	assert_true(heist.is_alarm(), "and he called it in, as before")


func test_tying_doesnt_move_him() -> void:
	var g := _guard()
	g.knock_out(45.0)
	await wait_seconds(2.0)
	var lay: Vector3 = _limp().body_for(g).rest_point()
	g.set_tied(true)
	assert_almost_eq(g.global_position, lay, Vector3.ONE * 0.05, "tied right where the body lay")


func test_play_again_stands_everyone_up() -> void:
	var g := _guard()
	g.knock_out(45.0)
	heist.reset_state()
	assert_null(_limp().body_for(g))
	assert_eq(_limp().all().size(), 0)
	assert_eq(g.npc_body.get_parent(), g)


# --- Shoves, punches, blasts, waking on reachable ground (Task 4) -----------------------------

func test_walking_into_a_body_shoves_it() -> void:
	var g := _guard()
	g.knock_out(45.0)
	var b := _limp().body_for(g)
	await wait_seconds(2.5)  # down and still
	var from := b.global_position
	me.global_position = Vector3(from.x - 1.2, 0.0, from.z)
	await wait_physics_frames(1)
	for i in 60:  # 1 s at 4 m/s along +x, straight through it
		me.global_position += Vector3(4.0 / 60.0, 0, 0)
		await wait_physics_frames(1)
	var moved := b.global_position - from
	assert_gt(moved.x, 0.3, "it moved the way the player walked (%s)" % moved)


func test_punching_a_body_sends_it_along_the_swing() -> void:
	var g := _guard()
	g.knock_out(45.0)
	var b := _limp().body_for(g)
	await wait_seconds(2.5)
	me.global_position = b.global_position + Vector3(0, -LimpBody.RADIUS, 1.1)
	var pn: Punches = heist.get_punches()
	assert_eq(pn.punch_target(me.name.to_int(), Vector3.FORWARD).get("kind", ""), "limp", "a body is a target")
	pn.punch(me.name.to_int(), Vector3.FORWARD)
	pn._host_step(Punches.WINDUP + 0.02)
	await wait_physics_frames(1)
	assert_gt(b.linear_velocity.dot(Vector3.FORWARD), 2.0, "it flies along the swing")
	assert_true(g.is_down(), "no more out than before")


func test_a_blast_throws_bodies_near_it() -> void:
	var g := _guard()
	g.knock_out(45.0)
	var b := _limp().body_for(g)
	await wait_seconds(2.5)
	_limp().blast(b.global_position + Vector3(-1, 0, 0), 4.0, 5.0, 4.0)
	await wait_physics_frames(1)
	assert_gt(b.linear_velocity.x, 2.0, "thrown away from the bang")
	var far := _civ()
	far.knock_out(45.0)
	var fb := _limp().body_for(far)
	_limp().blast(fb.global_position + Vector3(0, 0, 9), 4.0, 5.0, 4.0)
	assert_lt(fb.linear_velocity.length(), 4.0, "out of range: untouched")


func test_wakes_on_the_navmesh_near_where_it_lies() -> void:
	var region := NavigationRegion3D.new()
	var nm := NavigationMesh.new()
	nm.vertices = PackedVector3Array([Vector3(195, 0, 195), Vector3(205, 0, 195), Vector3(205, 0, 205), Vector3(195, 0, 205)])
	nm.add_polygon(PackedInt32Array([0, 1, 2, 3]))
	region.navigation_mesh = nm
	add_child_autofree(region)
	await wait_physics_frames(3)
	var in_wall := Vector3(206.5, 0, 200)  # inside a wall's thickness, past the walkable edge
	var p := LimpBodies.wake_point(heist.level, in_wall)
	assert_almost_eq(p.x, 205.0, 0.1, "on the walkable edge")
	assert_lt(Vector2(p.x - in_wall.x, p.z - in_wall.z).length(), 3.0, "within 3 m")
	assert_true(Storey.same(p, in_wall), "same storey")
	var wall := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.3, 3, 4)
	shape.shape = box
	wall.add_child(shape)
	add_child_autofree(wall)
	wall.global_position = Vector3(205.8, 1.5, 200)
	await wait_physics_frames(2)
	assert_eq(LimpBodies.wake_point(heist.level, in_wall + Vector3(0.6, 0, 0)), in_wall + Vector3(0.6, 0, 0),
		"a wall between: gets up where it lies, never in the next room")
	var upstairs := Vector3(200, Storey.HEIGHT, 200)  # nothing walkable on that floor here
	assert_eq(LimpBodies.wake_point(heist.level, upstairs), upstairs, "no other floor's navmesh: where it lies")
	assert_eq(LimpBodies.wake_point(null, in_wall), in_wall)
