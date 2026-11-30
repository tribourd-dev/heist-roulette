extends GutTest
## The pay phone's label is a sign on the wall above it, facing the room. As a
## billboard it swung half into the wall when seen at an angle ("PAY PH").

const HeistScript := preload("res://scripts/gameplay/heist.gd")

var heist


func before_each() -> void:
	heist = HeistScript.new()
	add_child_autofree(heist)
	await wait_physics_frames(4)


func test_label_is_a_flat_sign_facing_away_from_the_wall() -> void:
	var phone: PayPhone = heist.get_pay_phone()
	var label: Label3D = phone.label()
	assert_eq(label.billboard, BaseMaterial3D.BILLBOARD_DISABLED, "a sign, not a billboard")
	# The bank's phone hangs on a wall on its +x side: the sign reads from -x.
	var front: Vector3 = label.global_basis.z
	assert_almost_eq(front.x, -1.0, 0.01, "faces into the room")
	assert_lt(label.global_position.x, phone.global_position.x, "sits on the room side, clear of the wall")


func test_wall_beside_the_phone_is_where_the_test_assumes() -> void:
	var phone: PayPhone = heist.get_pay_phone()
	var from: Vector3 = phone.global_position
	var q := PhysicsRayQueryParameters3D.create(from, from + Vector3(1.0, 0, 0))
	q.exclude = [phone.get_rid()]
	assert_false(phone.get_world_3d().direct_space_state.intersect_ray(q).is_empty(), "a wall within 1 m on +x")
