extends GutTest
## The pay phone's label is a sign on the wall above it, facing the room. As a
## billboard it swung half into the wall when seen at an angle ("PAY PH").
## Single-sided now, so it must face away from the wall on every target and on
## mirrored seeds, or it would be invisible from the room.

const HeistScript := preload("res://scripts/gameplay/heist.gd")
const LEVELS: Array[String] = ["bank", "jewelry", "casino", "depot", "training", "chemical", "museum", "mansion", "marina"]

var _heist: Node
var _players: Node3D


func _build(id: String, layout_seed: int) -> Level:
	await _clear()
	var h: Node = HeistScript.new()
	h.layout_seed = layout_seed
	add_child(h)
	_heist = h
	h.players_root = Node3D.new()
	add_child(h.players_root)
	_players = h.players_root
	h._swap_level(id)
	for g in h.get_guards():
		g.process_mode = Node.PROCESS_MODE_DISABLED
	for c in h.get_civilians():
		c.process_mode = Node.PROCESS_MODE_DISABLED
	return h.level


func _clear() -> void:
	if is_instance_valid(_heist):
		_heist.queue_free()
	if is_instance_valid(_players):
		_players.queue_free()
	_heist = null
	_players = null
	await wait_physics_frames(2)


func after_each() -> void:
	await _clear()


## Distance from the phone to a static wall of `lvl` along `dir` (INF: none within 2 m).
func _wall(phone: PayPhone, lvl: Level, dir: Vector3) -> float:
	var from := phone.global_position
	var q := PhysicsRayQueryParameters3D.create(from, from + dir * 2.0)
	q.collision_mask = 1
	q.exclude = [phone.get_rid()]
	var hit := phone.get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty() or not hit.collider is StaticBody3D or not lvl.is_ancestor_of(hit.collider):
		return INF
	return from.distance_to(hit.position)


func test_the_sign_faces_away_from_its_wall_on_every_target() -> void:
	for level_id in LEVELS:
		for layout_seed in [0, 1]:  # 1 is mirrored
			var lvl: Level = await _build(level_id, layout_seed)
			await wait_physics_frames(4)
			var where := "%s seed %d" % [level_id, layout_seed]
			var phone: PayPhone = lvl.pay_phone
			if not assert_not_null(phone, where):
				continue
			var label: Label3D = phone.label()
			assert_eq(label.billboard, BaseMaterial3D.BILLBOARD_DISABLED, "%s: a sign, not a billboard" % where)
			var front: Vector3 = label.global_basis.z.normalized()
			# The nearest wall around the phone is the one it hangs on.
			var best := INF
			var wall_dir := Vector3.ZERO
			for d: Vector3 in [Vector3.RIGHT, Vector3.LEFT, Vector3.FORWARD, Vector3.BACK]:
				var dist := _wall(phone, lvl, d)
				if dist < best:
					best = dist
					wall_dir = d
			assert_lt(best, 1.0, "%s: the phone hangs on a wall" % where)
			assert_almost_eq(front.dot(-wall_dir), 1.0, 0.01, "%s: faces away from the wall (front %s, wall %s)" % [where, front, wall_dir])
			var off := (label.global_position - phone.global_position).dot(-wall_dir)
			assert_gt(off, 0.0, "%s: sits on the room side, clear of the wall" % where)
