extends GutTest
## Storeys (big maps revision 2, #259): the floor rules (Storey) and the level
## builders for upper floors, basements and atriums, plus the gameplay checks
## that used to ignore height (catching, hearing, areas, drops).

const HeistScript := preload("res://scripts/gameplay/heist.gd")
const GuardScript := preload("res://scripts/gameplay/guard.gd")


## A tiny two-storey building over a basement, built the way levels build.
class TwoStorey extends Level:
	func level_id() -> String:
		return "test_storeys"

	func ground_holes() -> Array[Rect2]:
		return [Rect2(4, -6, 2, 4)]  # the stairs down

	func build_target() -> void:
		var up := Storey.y(1)
		var down := Storey.y(-1)
		for b in [0.0, up]:
			_wall_x(-10, -6, 6, true, b)
			_wall_z(-6, -10, 0, true, b)
			_wall_z(6, -10, 0, true, b)
		_floor(Vector3(0, 0.01, -5), Vector3(12, 0.02, 10), C_FLOOR, "tile")
		_floor(Vector3(0, up + 0.01, -5), Vector3(12, 0.02, 10), C_FLOOR, "carpet")
		# The upper floor, with an atrium hole and a stair opening.
		_slab("Upper", AABB(Vector3(-6, up, -10), Vector3(12, 1, 10)), [AABB(Vector3(-3, up, -7), Vector3(4, 1, 4)), AABB(Vector3(-6, up, -3), Vector3(2, 1, 3))])
		_add_railing(Vector3(-3, up, -7), Vector3(1, up, -7))
		_add_stairs("StairsUp", Vector3(-5, 0, 2), Vector3(-5, up, -3))
		# The basement.
		_slab("Basement", AABB(Vector3(-6, down, -10), Vector3(12, 1, 10)))
		_add_stairs("StairsDown", Vector3(5, 0, -2), Vector3(5, down, -6))
		_add_roof("Roof", AABB(Vector3(-6, up, -10), Vector3(12, 1, 10)))
		# A one-storey wing on the east side: its ceiling stays at one storey.
		_wall_z(12, -10, 0)
		_wall_x(-10, 6, 12)


var lvl: Level


func before_each() -> void:
	lvl = TwoStorey.new()
	add_child_autofree(lvl)
	lvl.build()
	await wait_physics_frames(2)


func _floor_under(p: Vector3) -> float:
	var q := PhysicsRayQueryParameters3D.create(p + Vector3(0, 0.5, 0), p - Vector3(0, 3.0, 0), 1)
	var hit := lvl.get_world_3d().direct_space_state.intersect_ray(q)
	return hit.position.y if not hit.is_empty() else -INF


# --- The rules -------------------------------------------------------------------------

func test_floor_rules() -> void:
	assert_almost_eq(Storey.y(2), 7.4, 0.001)
	assert_eq(Storey.of(7.3), 2)
	assert_eq(Storey.of(-3.6), -1)
	assert_true(Storey.same(Vector3(0, 0, 0), Vector3(0, 1.2, 0)), "a jump or a stair step is the same floor")
	assert_false(Storey.same(Vector3(0, 0, 0), Vector3(0, Storey.HEIGHT, 0)))
	assert_true(Storey.near(Vector3(0, 0, 0), Vector3(1, 0, 0), 1.2))
	assert_false(Storey.near(Vector3(0, 0, 0), Vector3(0.5, Storey.HEIGHT, 0), 1.2), "right above is not in reach")


func test_vertical_view() -> void:
	var eye := Vector3(0, 1.6, 0)
	assert_true(Storey.in_vertical_view(eye, Vector3(0.3, 0.7, 0)), "someone crouched at your feet")
	assert_true(Storey.in_vertical_view(eye, Vector3(10, Storey.HEIGHT + 1.2, 0)), "a balcony across the hall")
	assert_false(Storey.in_vertical_view(eye, Vector3(1, Storey.HEIGHT + 1.2, 0)), "straight up the atrium")


func test_areas_respect_floors() -> void:
	var flat := AABB(Vector3(0, 0, 0), Vector3(4, 0, 4))
	assert_true(Storey.in_area(flat, Vector3(1, 0, 1)))
	assert_false(Storey.in_area(flat, Vector3(1, Storey.HEIGHT, 1)), "the floor above isn't in it")
	var tall := AABB(Vector3(0, -1, 0), Vector3(4, 9, 4))
	assert_true(Storey.in_area(tall, Vector3(1, Storey.HEIGHT, 1)), "a box spanning storeys covers them")


func test_noise_through_floors() -> void:
	assert_eq(Storey.heard_radius(Vector3.ZERO, Vector3(5, 0, 0), 10.0), 10.0)
	assert_almost_eq(Storey.heard_radius(Vector3.ZERO, Vector3(0, Storey.HEIGHT, 0), 10.0), 10.0 * Storey.THROUGH_FLOOR, 0.001)


# --- The builders ----------------------------------------------------------------------

func test_upper_floor_is_solid_with_its_holes() -> void:
	assert_almost_eq(_floor_under(Vector3(3, Storey.y(1), -8)), Storey.y(1), 0.01, "upstairs has a floor")
	assert_lt(_floor_under(Vector3(-1, Storey.y(1), -5)), Storey.y(1) - 1.0, "the atrium is open")


func test_basement_and_ground_hole() -> void:
	assert_almost_eq(_floor_under(Vector3(0, Storey.y(-1), -5)), Storey.y(-1), 0.01, "the basement has a floor")
	assert_almost_eq(_floor_under(Vector3(0, 0, -8)), 0.0, 0.01, "the ground floor is the ground")
	assert_lt(_floor_under(Vector3(5, 0.0, -4.5)), -0.5, "a hole in the ground over the stairs down")
	assert_almost_eq(lvl.lowest_floor(), Storey.y(-1), 0.01)


func test_ceilings_only_where_nothing_is_above() -> void:
	var ceilings := lvl.find_children("Ceiling", "MeshInstance3D", true, false)
	var low := 0
	for c in ceilings:
		if c.global_position.y < Storey.y(1):
			low += 1
			assert_gt(c.global_position.x, 6.0 - 0.2, "the only low ceiling is the wing's (not under the upper floor)")
			assert_almost_eq(c.global_position.y, Level.WALL_H + 0.1, 0.01, "at one storey")
	assert_eq(low, 1, "the one-storey wing has its own ceiling")


func test_footsteps_by_floor() -> void:
	assert_eq(lvl.surface_at(Vector3(0, 0, -5)), "tile")
	assert_eq(lvl.surface_at(Vector3(0, Storey.y(1), -5)), "carpet")


func test_railing_stands_on_its_floor() -> void:
	var r := lvl.find_child("Railing*", true, false) as Node3D
	assert_not_null(r)
	assert_almost_eq(r.global_position.y, Storey.y(1) + Level.EDGE_H / 2.0, 0.01, "its middle: 1.25 m tall, standing on the storey's floor")


# --- Gameplay across floors --------------------------------------------------------------

func test_a_guard_doesnt_catch_through_a_floor() -> void:
	var h: Node = HeistScript.new()
	add_child_autofree(h)
	h.players_root = Node3D.new()
	add_child_autofree(h.players_root)
	var me := Node3D.new()
	me.name = str(multiplayer.get_unique_id())
	h.players_root.add_child(me)
	h.reset_state()
	h.start_heist()
	h.raise_alarm("test")
	await wait_physics_frames(2)
	var g: Node3D = h.get_guards()[0]
	me.global_position = g.global_position + Vector3(0.3, Storey.HEIGHT, 0)  # right above him
	var players: Array[Node3D] = [me]
	g._chase(0.1, players)
	assert_false(h.is_cuffed(me.name.to_int()), "a floor between: no cuffs")


func test_dropped_items_stay_on_their_floor() -> void:
	var h: Node = HeistScript.new()
	add_child_autofree(h)
	h.players_root = Node3D.new()
	add_child_autofree(h.players_root)
	var me := Node3D.new()
	me.name = str(multiplayer.get_unique_id())
	h.players_root.add_child(me)
	h.reset_state()
	h.start_heist()
	await wait_physics_frames(2)
	var bag = h.get_bags()[0]
	me.global_position = Vector3(0, Level.ROOF_Y, -16)  # on the bank's roof
	h._drop_item(bag, me.global_position)
	assert_almost_eq(bag.global_position.y, Level.ROOF_Y + 0.25, 0.02, "on the roof, not teleported to the ground floor")


func test_fall_reset_keeps_a_margin() -> void:
	const PlayerScript := preload("res://scripts/gameplay/player.gd")
	assert_lte(PlayerScript.fall_reset_height(0.0), MoveGuard.FELL_BELOW - 5.0, "5 m below the host's rebaseline")
	assert_lte(PlayerScript.fall_reset_height(Storey.y(-3)), Storey.y(-3) - 10.0, "and 10 m under the deepest floor")
	assert_gt(Storey.y(-3), MoveGuard.FELL_BELOW, "a basement three storeys down still sits above the rebaseline")


func test_heard_through_a_floor_nearby_only() -> void:
	var src := Vector3(0, 0, 0)
	assert_true(Storey.hears(src, Vector3(6, Storey.HEIGHT, 0), 15.0), "a door slammed a floor down, 6 m away")
	assert_false(Storey.hears(src, Vector3(9, Storey.HEIGHT, 0), 15.0), "but not across the building")
	assert_true(Storey.hears(src, Vector3(12, 0.5, 0), 15.0), "on its floor: the full radius")


func test_npcs_settle_onto_the_floor() -> void:
	var body := CharacterBody3D.new()
	var shape := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.3
	cap.height = 1.6
	shape.shape = cap
	shape.position.y = 0.8
	body.add_child(shape)
	body.collision_mask = 1
	lvl.add_child(body)
	body.global_position = Vector3(3, Storey.y(1) + 2.0, -8)  # in the air over the upper floor
	for i in 30:
		await wait_physics_frames(1)
		Storey.settle(body, 1.0 / 60.0)
	assert_almost_eq(body.global_position.y, Storey.y(1), 0.15, "out cold in mid-air: down onto the floor, not through it")
	body.queue_free()


func test_existing_maps_areas_unchanged() -> void:
	var h: Node = HeistScript.new()
	add_child_autofree(h)
	h.players_root = Node3D.new()
	add_child_autofree(h.players_root)
	var bank: Level = h.level
	assert_true(bank.is_restricted(Vector3(0, 0, -16)), "the bank's back rooms, on the ground")
	assert_true(bank.is_restricted(Vector3(0, Level.ROOF_Y, -16)), "and its roof, as before")
	assert_false(bank.is_restricted(Vector3(0, 0, -3)), "the hall is public")


func test_drops_land_on_the_floor_below() -> void:
	var h: Node = HeistScript.new()
	add_child_autofree(h)
	h.players_root = Node3D.new()
	add_child_autofree(h.players_root)
	h.reset_state()
	h.start_heist()
	await wait_physics_frames(2)
	var bag = h.get_bags()[0]
	h._drop_item(bag, Vector3(2, 1.0, 3))  # carried at chest height (a disconnect, a jump)
	assert_almost_eq(bag.global_position.y, 0.25, 0.05, "on the street, not floating at 1.25 m")
