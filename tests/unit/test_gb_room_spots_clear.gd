extends "res://tests/unit/gb_room_harness.gd"
## Every room-script obstacle on the Grand Bank (vault routes: plaques, drawers,
## diaries, desks, levers' boxes) stands clear of the building: its box isn't
## buried in a wall, floor or ceiling, so players can see and reach it (#567:
## the Founder's plaque sat inside the pavilion's inner wall). Resting on
## furniture is fine: each box is shrunk by SHRINK a side before the check.

const SHRINK := 0.03


func after_all() -> void:
	await unmake()


## Room obstacles (built by a script under roles/) whose shrunk box overlaps
## something solid that isn't another obstacle or a person.
func _buried() -> Array[String]:
	var out: Array[String] = []
	var space := lvl.get_world_3d().direct_space_state
	for oid: String in lvl.obstacles:
		var o: Node = lvl.obstacles[oid]
		if not o is CollisionObject3D or not _from_room_script(o):
			continue
		for c in o.get_children():
			if not c is CollisionShape3D or not (c as CollisionShape3D).shape is BoxShape3D:
				continue
			var box := ((c as CollisionShape3D).shape as BoxShape3D).size - Vector3.ONE * SHRINK * 2.0
			if box.x <= 0.0 or box.y <= 0.0 or box.z <= 0.0:
				continue
			var q := PhysicsShapeQueryParameters3D.new()
			var b := BoxShape3D.new()
			b.size = box
			q.shape = b
			q.transform = (c as CollisionShape3D).global_transform
			q.exclude = [(o as CollisionObject3D).get_rid()]
			for hit: Dictionary in space.intersect_shape(q, 8):
				var other: Object = hit.get("collider")
				if other == null or other in lvl.obstacles.values() or other is CharacterBody3D or other is RigidBody3D:
					continue
				out.append("%s in %s" % [oid, (other as Node).name])
	return out


func _from_room_script(o: Node) -> bool:
	var s: Script = o.get_script()
	while s != null:
		if s.resource_path.contains("/grand_bank/roles/"):
			return true
		s = s.get_base_script()
	return false


func test_seed_0_spots_clear() -> void:
	await make(0)
	assert_eq(_buried(), [] as Array[String], "seed 0: room spots buried in the building")


func test_seed_1_spots_clear() -> void:
	await make(1)
	assert_eq(_buried(), [] as Array[String], "seed 1 (mirrored): room spots buried in the building")
