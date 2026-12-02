extends GutTest
## The van's tool rack: two rows, inside the dispatch van (#395), each reached
## square-on from the aisle. With three rows (#259) the middle row could only be
## aimed at past a full row's pick-up spheres.

const HeistScript := preload("res://scripts/gameplay/heist.gd")
const PlayerScript := preload("res://scripts/gameplay/player.gd")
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


## The rack is inside the dispatch van (#395), against its west wall: the aisle
## down the cargo's middle fits a player between the cabinet and the far wall.
func test_the_aisle_in_the_van_fits_a_player() -> void:
	var rack: Node3D = heist.get_node("ToolRack")
	var box: BoxShape3D = (rack.get_child(0) as CollisionShape3D).shape
	var east_edge: float = rack.global_position.x + box.size.x / 2.0
	var van: Node3D = heist.level.find_child("Van", true, false)
	assert_not_null(van)
	assert_almost_eq(van.global_position.x - DispatchVan.INNER_X, HeistScript.VAN_LEFT_X, 0.01, "VAN_LEFT_X matches the van's west wall")
	assert_almost_eq(rack.global_position.x - box.size.x / 2.0, HeistScript.VAN_LEFT_X, 0.01, "the cabinet stands against it")
	var aisle := HeistScript.rack_aisle_x()
	assert_gt(aisle - PLAYER_RADIUS, east_edge + 0.2, "standing in the aisle clears the cabinet")
	assert_lt(aisle + PLAYER_RADIUS, van.global_position.x + DispatchVan.INNER_X - 1.0, "with room to pass on the east side")
	var cargo := HeistScript.VAN_CARGO
	for t in heist.get_tools():
		assert_true(cargo.has_point(t.global_position), "%s is in the cargo" % t.tool_id)


## From the aisle at eye height, the aim reaches each tool first, within reach.
func test_every_tool_is_the_first_thing_aimed_at() -> void:
	for t in heist.get_tools():
		var p: Vector3 = t.global_position
		var eye := Vector3(HeistScript.rack_aisle_x(), 1.6, p.z)
		_assert_aim_reaches(t, eye)
		assert_lt(eye.distance_to(p), PlayerScript.INTERACT_REACH - 0.6, "%s is well within reach" % t.tool_id)


## The far row stands on a shelf: from the aisle a player aims over the near row.
func test_the_far_row_is_reachable_from_the_aisle_too() -> void:
	var far := 0
	for t in heist.get_tools():
		var p: Vector3 = t.global_position
		if p.x < HeistScript.RACK_X - HeistScript.RACK_ROW_GAP / 2.0:
			far += 1
			assert_gt(p.y, HeistScript.RACK_TOP + 0.2 + 0.3, "%s is on the shelf" % t.tool_id)
	assert_eq(far, HeistScript.VAN_TOOLS.size() - HeistScript.RACK_PER_ROW)


## Each tool sits under its own painted slot on the pegboard (DispatchVan's
## toolboard: seven columns RACK_STEP apart, the bottom row DRILL at the back).
func test_tools_line_up_with_the_pegboard() -> void:
	assert_eq(HeistScript.VAN_TOOLS[0], "drill", "the board's bottom row ends DRILL at the back")
	assert_eq(HeistScript.VAN_TOOLS[HeistScript.RACK_PER_ROW], "spreader", "the top row ends SPREADER at the back")
	assert_eq(HeistScript.VAN_TOOLS[HeistScript.VAN_TOOLS.size() - 1], "thermal_charge")
	assert_almost_eq(HeistScript.RACK_STEP, 5.39 / 7.0, 0.001, "a column of the 5.39 m board")
	assert_almost_eq(HeistScript.RACK_Z0, DispatchVan.REAR_Z + 3.12 - 5.39 / 2.0 + HeistScript.RACK_STEP / 2.0, 0.01, "the first column")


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
		assert_true(r.grow(-0.05).has_point(Vector2(p.x, p.z)), "%s sits over the cabinet" % t.tool_id)
	var van := DispatchVan.world_footprint()
	assert_true(van.encloses(r), "the cabinet is inside the van")
	# The van's own cabinet collider (baked into the navmesh) matches it.
	var cab := Rect2(DispatchVan.CABINET.position + Vector2(0, DispatchVan.REAR_Z), DispatchVan.CABINET.size)
	assert_almost_eq(cab.position, r.position, Vector2.ONE * 0.001, "the van's cabinet is where the rack is")
	assert_almost_eq(cab.size, r.size, Vector2.ONE * 0.001)
	assert_almost_eq(DispatchVan.CABINET_TOP, HeistScript.RACK_TOP, 0.001)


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
