extends GutTest
## First impression (spawn): on every target, layout seeds 0 and 1 (mirrored),
## each spawn point is clear of every solid by at least a capsule radius, and the
## player spawns facing the van: its centre lies within 30 degrees of the
## spawn's facing, and the tool rack is in view too.

const HeistScript := preload("res://scripts/gameplay/heist.gd")
const GameScript := preload("res://scripts/gameplay/game.gd")
## The player's capsule (scenes/player.tscn) and the required gap around it.
const PLAYER_R := 0.4
const PLAYER_H := 1.8
const GAP := 0.4
## The dispatch van's middle (#395: DispatchVan.world_footprint(), z 7.33..15.41).
const VAN_CENTRE := Vector3(0, 0, 11.37)
## The tool rack's middle (heist.gd rack_rect(): in the van, x -1.98..-1.52, z 7.88..13.27).
const RACK_MID := Vector3(-1.75, 0, 10.575)


func _build(id: String, layout_seed: int) -> Node:
	var h: Node = HeistScript.new()
	h.layout_seed = layout_seed
	add_child_autofree(h)
	h.players_root = Node3D.new()
	add_child_autofree(h.players_root)
	h._swap_level(id)
	for g in h.get_guards():
		g.process_mode = Node.PROCESS_MODE_DISABLED
	for c in h.get_civilians():
		c.process_mode = Node.PROCESS_MODE_DISABLED
	return h


## Degrees between the facing of `yaw` (Godot: forward is -Z) and the flat
## direction from `from` to `to`.
func _off_facing(yaw: float, from: Vector3, to: Vector3) -> float:
	var fwd := Vector2(-sin(yaw), -cos(yaw))
	var d := Vector2(to.x - from.x, to.z - from.z).normalized()
	return rad_to_deg(absf(fwd.angle_to(d)))


func test_spawns_face_the_van() -> void:
	for i in HeistScript.SPAWN_POINTS.size():
		var sp: Vector3 = HeistScript.SPAWN_POINTS[i]
		var yaw: float = HeistScript.spawn_yaw(i)
		assert_lt(_off_facing(yaw, sp, VAN_CENTRE), 30.0, "spawn %s faces the van" % sp)
		assert_lt(_off_facing(yaw, sp, RACK_MID), 50.0, "spawn %s has the tool rack in view" % sp)


func test_rack_mid_matches_the_rack() -> void:
	var r: Rect2 = HeistScript.rack_rect()
	assert_almost_eq(RACK_MID.x, r.get_center().x, 0.01)
	assert_almost_eq(RACK_MID.z, r.get_center().y, 0.01)
	var v: Rect2 = DispatchVan.world_footprint()
	assert_almost_eq(VAN_CENTRE.x, v.get_center().x, 0.01)
	assert_almost_eq(VAN_CENTRE.z, v.get_center().y, 0.01)


func test_spawns_clear_of_the_rack() -> void:
	var r: Rect2 = HeistScript.rack_rect().grow(PLAYER_R + GAP)
	for sp: Vector3 in HeistScript.SPAWN_POINTS:
		assert_false(r.has_point(Vector2(sp.x, sp.z)), "spawn %s is clear of the tool rack" % sp)


func test_spawn_data_carries_the_facing() -> void:
	var yaw: float = HeistScript.spawn_yaw(0)
	var p: Node3D = autofree(GameScript.build_player({"id": 7, "pos": HeistScript.SPAWN_POINTS[0], "yaw": yaw}))
	assert_almost_eq(p.rotation.y, yaw, 0.001)


func test_spawns_clear_of_solids_on_every_target() -> void:
	var shape := CapsuleShape3D.new()
	shape.radius = PLAYER_R + GAP
	shape.height = PLAYER_H + 2.0 * GAP
	for id in Levels.ORDER:
		for s in [0, 1]:
			var h := _build(id, s)
			await wait_physics_frames(2)
			var space: PhysicsDirectSpaceState3D = h.level.get_world_3d().direct_space_state
			for sp in HeistScript.SPAWN_POINTS:
				var q := PhysicsShapeQueryParameters3D.new()
				q.shape = shape
				q.collision_mask = 1 | Prop.LAYER
				# Lifted so the floor (and a kerb under 0.15 m) isn't a hit.
				q.transform = Transform3D(Basis.IDENTITY, Vector3(sp.x, 0.15 + shape.height / 2.0, sp.z))
				var hits := space.intersect_shape(q, 4)
				var names: Array[String] = []
				for hit in hits:
					names.append(str((hit.collider as Node).get_path()).get_file())
				assert_eq(hits.size(), 0, "%s seed %d: spawn %s is clear (hit %s)" % [id, s, sp, names])
			h.get_parent().remove_child(h)
			h.free()
			await wait_physics_frames(2)
