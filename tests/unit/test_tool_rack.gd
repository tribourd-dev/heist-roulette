extends GutTest
## The van's tool rack: two rows, each reached square-on from its own side. With
## three rows (#259) the middle row could only be aimed at past a full row's
## pick-up spheres, and the scenarios' standing point ended up inside the table.

const HeistScript := preload("res://scripts/gameplay/heist.gd")
const PLAYER_RADIUS := 0.4  # scenes/player.tscn

var heist


## Stands in for the local player: just what's under the crosshair.
class AimStub extends Node3D:
	var aim_target := ""


func before_each() -> void:
	heist = HeistScript.new()
	add_child_autofree(heist)
	await wait_physics_frames(2)


func test_two_rows_at_most() -> void:
	for t in heist.get_tools():
		var x: float = t.global_position.x
		assert_true(is_equal_approx(x, HeistScript.RACK_X) or is_equal_approx(x, HeistScript.RACK_X - HeistScript.RACK_ROW_GAP),
				"%s is in the near or the far row (x %.2f)" % [t.tool_id, x])


func test_the_aisle_to_the_van_fits_a_player() -> void:
	var rack: Node3D = heist.get_node("ToolRack")
	var box: BoxShape3D = (rack.get_child(0) as CollisionShape3D).shape
	var east_edge: float = rack.global_position.x + box.size.x / 2.0
	var van: Node3D = heist.level.find_child("Van", true, false)
	assert_not_null(van)
	assert_almost_eq(van.global_position.x - 1.2, HeistScript.VAN_LEFT_X, 0.01, "VAN_LEFT_X matches the van")
	assert_gt(HeistScript.VAN_LEFT_X - east_edge, PLAYER_RADIUS * 2.0 + 0.2, "a player fits between the rack and the van")
	var aisle := HeistScript.rack_aisle_x()
	assert_true(aisle - PLAYER_RADIUS > east_edge and aisle + PLAYER_RADIUS < HeistScript.VAN_LEFT_X, "standing mid-aisle touches neither")


## From where a player stands for each tool (the aisle for the near row, 1 m
## west of the far row), at eye height, the aim reaches that tool first.
func test_every_tool_is_the_first_thing_aimed_at() -> void:
	for t in heist.get_tools():
		var p: Vector3 = t.global_position
		var near: bool = p.x > HeistScript.RACK_X - HeistScript.RACK_ROW_GAP / 2.0
		_assert_aim_reaches(t, Vector3(HeistScript.rack_aisle_x() if near else p.x - 1.0, 1.6, p.z))


## The far row stands on a step: from the aisle a player aims over the near row.
func test_the_far_row_is_reachable_from_the_aisle_too() -> void:
	var far := 0
	for t in heist.get_tools():
		var p: Vector3 = t.global_position
		if p.x < HeistScript.RACK_X - HeistScript.RACK_ROW_GAP / 2.0:
			far += 1
			assert_gt(p.y, HeistScript.RACK_TOP + 0.2 + 0.3, "%s is on the step" % t.tool_id)
			_assert_aim_reaches(t, Vector3(HeistScript.rack_aisle_x(), 1.6, p.z))
	assert_eq(far, HeistScript.VAN_TOOLS.size() - HeistScript.RACK_PER_ROW)


func test_the_rack_footprint_matches_rack_rect() -> void:
	var rack: Node3D = heist.get_node("ToolRack")
	var box: BoxShape3D = (rack.get_child(0) as CollisionShape3D).shape
	var r := HeistScript.rack_rect()
	assert_almost_eq(rack.global_position.x, r.get_center().x, 0.001)
	assert_almost_eq(rack.global_position.z, r.get_center().y, 0.001)
	assert_almost_eq(box.size.x, r.size.x, 0.001)
	assert_almost_eq(box.size.z, r.size.y, 0.001)
	for t in heist.get_tools():
		var p: Vector3 = t.global_position
		assert_true(r.grow(-0.05).has_point(Vector2(p.x, p.z)), "%s sits on the table" % t.tool_id)
	assert_gt(r.position.y, 5.0, "the south edge stays where it was (the chemical culvert route passes it)")


func _assert_aim_reaches(t: Node3D, eye: Vector3) -> void:
	var space: PhysicsDirectSpaceState3D = heist.get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(eye, t.global_position, 0xFFFFFFFF)
	q.collide_with_areas = true
	var hit: Dictionary = space.intersect_ray(q)
	assert_false(hit.is_empty(), t.tool_id)
	if not hit.is_empty():
		assert_eq(hit.collider, t, "%s: the aim from %s reaches it first" % [t.tool_id, eye])


## At spawn the rack's thirteen floating names piled into a jumble: a tool's
## label shows only while the local player aims at it.
func test_a_tool_label_shows_only_while_aimed_at() -> void:
	var me := AimStub.new()
	var drill = heist.get_tools()[0]
	var laptop = heist.get_tools()[1]
	assert_false(drill.is_aimed_at_by(null))
	me.aim_target = ""
	assert_false(drill.is_aimed_at_by(me), "looking at nothing: no labels")
	me.aim_target = "item:" + drill.name
	assert_true(drill.is_aimed_at_by(me), "the aimed tool shows its name")
	assert_false(laptop.is_aimed_at_by(me), "its neighbours don't")
	me.free()
