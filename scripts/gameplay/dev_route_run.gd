extends Node
## --dev-route-run (#259): checks every way in of the current target in the
## running game (so it works on an exported build too). For each approach in
## Level.approaches() it opens the gates, sweeps a player capsule along the path
## (ApproachCheck) and prints "[route] <level>/<id> ok" or where it's blocked,
## then shuts the gates again. Ends "[dev-route] done: N/N ways in clear".
## First it checks the pay phone (#519, the Informant's call): a guard's path
## from the street to the phone's front, every leg swept by a player capsule:
## "[phone] <level> reachable (N legs, M m)" or where it's blocked.
## Host only; use --level=ID and --seed=N to pick the layout.

var _heist: Node


static func start(parent: Node, heist: Node) -> void:
	var run: Node = load("res://scripts/gameplay/dev_route_run.gd").new()
	run.name = "DevRouteRun"
	run._heist = heist
	parent.add_child(run)
	run._run()


func _run() -> void:
	for i in 30:
		await get_tree().physics_frame
	var lvl: Level = _heist.level
	await _phone_check(lvl)
	var ok := 0
	var aps := lvl.approaches()
	for a in aps:
		var missing := ApproachCheck.open_gates(lvl, a, true)
		for i in 2:
			await get_tree().physics_frame
		var leg := ApproachCheck.blocked_leg(lvl, a)
		if missing.is_empty() and leg < 0:
			ok += 1
			print("[route] %s/%s ok (%s, %d legs)" % [lvl.level_id(), a.id, a.kind, a.path.size() - 1])
		elif not missing.is_empty():
			print("[route] %s/%s missing gates %s" % [lvl.level_id(), a.id, missing])
		else:
			print("[route] %s/%s blocked on leg %d (%s -> %s)" % [lvl.level_id(), a.id, leg,
				ApproachCheck.point_of(a.path[leg - 1]), ApproachCheck.point_of(a.path[leg])])
		ApproachCheck.open_gates(lvl, a, false)
	# The layers' alternative answers (the Grand Bank, #352), swept the same way.
	var layers := lvl.layer_routes()
	var layers_ok := 0
	for r in layers:
		ApproachCheck.open_gates(lvl, r, true)
		for i in 2:
			await get_tree().physics_frame
		var leg := ApproachCheck.blocked_leg(lvl, r)
		if leg < 0:
			layers_ok += 1
			print("[route] %s/layer%d/%s ok (%s)" % [lvl.level_id(), r.layer, r.id, r.answer])
		else:
			print("[route] %s/layer%d/%s blocked on leg %d (%s -> %s)" % [lvl.level_id(), r.layer, r.id, leg,
				ApproachCheck.point_of(r.path[leg - 1]), ApproachCheck.point_of(r.path[leg])])
		ApproachCheck.open_gates(lvl, r, false)
	if not layers.is_empty():
		print("[dev-route] layers: %d/%d answers clear (layout %d)" % [layers_ok, layers.size(), lvl.built_seed])
	print("[dev-route] done: %d/%d ways in clear (layout %d)" % [ok, aps.size(), lvl.built_seed])


## The pay phone (#519): reachable from the street as it is, or else once one
## way in is open (a phone inside a fence, like the depot's guard booth).
func _phone_check(lvl: Level) -> void:
	var phone: Node3D = _heist.get_pay_phone()
	var line := phone_line(lvl, phone, _street())
	if " blocked " in line or " NO PATH " in line:
		for a in lvl.approaches():
			ApproachCheck.open_gates(lvl, a, true)
			for i in 2:
				await get_tree().physics_frame
			var through := phone_line(lvl, phone, _street())
			ApproachCheck.open_gates(lvl, a, false)
			if " reachable " in through:
				line = through + " once in by %s" % a.id
				break
	print(line)


## Where the crew starts: the host's player at the van, else the van's spot.
func _street() -> Vector3:
	var me: Node3D = _heist.get_player(1)
	return me.global_position if me != null else Vector3(0, 0.1, 5.5)


## The pay phone's reachability line (#519, spec criterion 8). The stand point
## is in front of the phone (its sign faces the room); the route is the navmesh's,
## each leg swept by a standing player's capsule, so a wall or a shut door
## between the street and the phone shows up.
static func phone_line(lvl: Level, phone: Node3D, street: Vector3) -> String:
	if phone == null:
		return "[phone] %s has no pay phone" % lvl.level_id()
	var stand := phone_stand(phone)
	var map := lvl.get_world_3d().navigation_map
	if NavigationServer3D.map_get_iteration_id(map) == 0:
		return "[phone] %s no navmesh yet" % lvl.level_id()
	var r: Dictionary = load("res://scripts/gameplay/dev_walk_run.gd").path_between(map, street, stand)
	if not r.ok:
		return "[phone] %s NO PATH from %s to %s (ends %s)" % [lvl.level_id(), street, stand, r.end]
	var space := lvl.get_world_3d().direct_space_state
	var path := PackedVector3Array()
	for v in r.path:  # the navmesh floats a little over the floor: the player stands on it
		path.append(_floor_at(space, v))
	for i in range(1, path.size()):
		if not _leg_ok(space, path[i - 1], path[i]):
			return "[phone] %s blocked on leg %d (%s -> %s) by %s" % [lvl.level_id(), i, path[i - 1], path[i],
				_blocker(space, path[i - 1], path[i])]
	return "[phone] %s reachable (%d legs, %.0f m)" % [lvl.level_id(), path.size() - 1, r.metres]


## Is the leg `a` -> `b` clear for a standing player who steers up to 0.3 m to
## one side? The navmesh's corners sit on 0.25 m voxels, so a path can graze a
## door frame a player simply walks past.
static func _leg_ok(space: PhysicsDirectSpaceState3D, a: Vector3, b: Vector3) -> bool:
	var side := (b - a).cross(Vector3.UP) * Vector3(1, 0, 1)
	side = side.normalized() if side.length() > 0.001 else Vector3.RIGHT
	for off: float in [0.0, 0.15, -0.15, 0.3, -0.3]:
		if ApproachCheck.leg_clear(space, a + side * off, b + side * off, false):
			return true
	return false


## The floor under (or just over) navmesh point `v`.
static func _floor_at(space: PhysicsDirectSpaceState3D, v: Vector3) -> Vector3:
	var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(v + Vector3(0, 0.4, 0), v - Vector3(0, 1.0, 0), 1))
	return hit.position if not hit.is_empty() else v


## Floor point 0.9 m in front of the phone: the side its sign is on.
static func phone_stand(phone: Node3D) -> Vector3:
	var out := Vector3.FORWARD * -1.0
	if phone.has_method("label") and phone.label() != null:
		var off: Vector3 = phone.label().position - Vector3(0, 0.65, 0)
		if off.length() > 0.01:
			out = off.normalized()
	var dir := (phone.global_basis * out) * Vector3(1, 0, 1)
	dir = dir.normalized() if dir.length() > 0.01 else Vector3(0, 0, 1)
	var p := phone.global_position + dir * 0.9
	var space := phone.get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(p + Vector3(0, 0.5, 0), p - Vector3(0, 3.0, 0), 1)
	var hit := space.intersect_ray(q)
	return hit.position if not hit.is_empty() else Vector3(p.x, p.y - 1.0, p.z)


## What a standing capsule swept from `a` to `b` hits first (its node's name), for the report.
static func _blocker(space: PhysicsDirectSpaceState3D, a: Vector3, b: Vector3) -> String:
	var shape := CapsuleShape3D.new()
	shape.radius = ApproachCheck.RADIUS
	shape.height = ApproachCheck.STAND
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = shape
	q.collision_mask = 1
	q.transform = Transform3D(Basis.IDENTITY, a + Vector3(0, shape.height / 2.0 + ApproachCheck.LIFT, 0))
	var hits := space.intersect_shape(q, 4)
	if hits.is_empty():
		q.motion = b - a
		var frac := space.cast_motion(q)
		q.motion = Vector3.ZERO
		q.transform.origin += (b - a) * (frac[1] if frac.size() == 2 else 1.0)  # where it first touches
		hits = space.intersect_shape(q, 4)
	var names := PackedStringArray()
	for h in hits:
		var c: Object = h.get("collider")
		names.append(str(c.get("name")) if c != null else "?")
	return ", ".join(names) if not names.is_empty() else "something on the way"
