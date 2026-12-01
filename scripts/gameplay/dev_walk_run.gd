extends Node
## --dev-walk-run (Grand Bank stage 0, spec 2026-12-01 section 9): measures the
## current target's shell in the running game and prints it.
##   [walk] build: build and navmesh bake times, regions, nodes, memory
##   [walk] path <k>-><k>: a guard's path query between every pair of storeys
##   [walk] van->vault / roof->lower lobby: the navmesh path's metres, its
##          seconds at a walk (Player.WALK_SPEED), and a player-sized capsule
##          actually walking it (stairs included) with the seconds it took
##   [walk] way in <id>: each way in's path, street to vault, metres and seconds
## Ends "[dev-walk] done: ...". Host only; for --level=grand_bank (other targets
## have no measuring points).

const PlayerScript := preload("res://scripts/gameplay/player.gd")
## A capsule that makes no progress towards its next corner for this long is stuck.
const STUCK_S := 3.0

var _heist: Node


static func start(parent: Node, heist: Node) -> void:
	var run: Node = load("res://scripts/gameplay/dev_walk_run.gd").new()
	run.name = "DevWalkRun"
	run._heist = heist
	parent.add_child(run)
	run._run()


func _run() -> void:
	for i in 30:  # the navigation map syncs on a physics frame
		await get_tree().physics_frame
	var lvl: Level = _heist.level
	if not lvl is GrandBankLevel:
		print("[dev-walk] done: %s has no measuring points (use --level=grand_bank)" % lvl.level_id())
		return
	var gb := lvl as GrandBankLevel
	_print_build(gb)
	var map := gb.get_world_3d().navigation_map
	var joined := 0
	var pairs := 0
	var keys: Array = GrandBankRooms.STOREY_POINTS.keys()
	keys.sort()
	for i in keys.size():
		for j in range(i + 1, keys.size()):
			pairs += 1
			var r := path_between(map, gb._m(GrandBankRooms.STOREY_POINTS[keys[i]]), gb._m(GrandBankRooms.STOREY_POINTS[keys[j]]))
			if r.ok:
				joined += 1
			print("[walk] path %s->%s %s %.1f m" % [_storey_name(keys[i]), _storey_name(keys[j]), "ok" if r.ok else "NO PATH (ends %s)" % r.end, r.metres])
	# The spec's main route (the teller line, the cash office, the core), for
	# comparison with the shortest path, which may cut through other doors.
	var via := 0.0
	var stops: Array[Vector3] = [GrandBankRooms.VAN_POINT]
	stops.append_array(GrandBankRooms.MAIN_ROUTE_VIA)
	stops.append(GrandBankRooms.VAULT_POINT)
	var legs := PackedStringArray()
	var all_ok := true
	for i in range(1, stops.size()):
		var leg := path_between(map, gb._m(stops[i - 1]), gb._m(stops[i]))
		all_ok = all_ok and leg.ok
		via += leg.metres
		legs.append("%.0f/%.0f" % [leg.metres, stops[i - 1].distance_to(stops[i])])
	if all_ok:
		print("[walk] van->vault by the main route (teller gate, cash office, core): %.1f m, %.1f s at a walk (legs m path/straight: %s)" % [
			via, via / PlayerScript.WALK_SPEED, " ".join(legs)])
	else:
		print("[walk] van->vault by the main route: NO PATH on a leg (%s)" % " ".join(legs))
	# Doors and gates aren't in the navmesh (a guard's path goes through a door,
	# and the door decides), so open them all before the capsule walks.
	ApproachCheck.open_gates(gb, {"gates": gb.obstacles.keys()}, true)
	for i in 2:
		await get_tree().physics_frame
	var van := await _walk_leg(gb, map, "van->vault", GrandBankRooms.VAN_POINT, GrandBankRooms.VAULT_POINT)
	var roof := await _walk_leg(gb, map, "roof->lower lobby", GrandBankRooms.ROOF_POINT, GrandBankRooms.LOWER_LOBBY_POINT)
	# Every way in (stage 1): its declared path, street to vault, at a player's speeds.
	var shortest := INF
	for a in gb.approaches():
		var t := approach_time(a.path)
		shortest = minf(shortest, t.metres)
		print("[walk] way in %s (%s, storey %d): %.1f m, %.1f s (%.0f m climbed, %d drops, %.0f m crawled)" % [
			a.id, a.kind, a.enters, t.metres, t.seconds, t.climbed, t.drops, t.crawled])
	var in_range: bool = van.metres >= VAN_VAULT_MIN and van.metres <= VAN_VAULT_MAX
	print("[dev-walk] done: storeys joined %d/%d, van->vault %.1f m %.1f s walked %s (%s %.0f-%.0f m), roof->lower lobby %.1f m walked %s, shortest way in %.1f m (layout %d)" % [
		joined, pairs, van.metres, van.metres / PlayerScript.WALK_SPEED, van.walked, "in" if in_range else "OUT OF", VAN_VAULT_MIN,
		VAN_VAULT_MAX, roof.metres, roof.walked, shortest, gb.built_seed])


## The owner's range for the shortest van-to-vault walk (#351).
const VAN_VAULT_MIN := 115.0
const VAN_VAULT_MAX := 145.0
## Seconds a one-storey drop takes, landing included.
const DROP_S := 0.9


## An approach path's length and time at a player's speeds: walking, crawling
## (crouched) in vents, climbing ladders (Ladder.CLIMB_SPEED for the height),
## dropping. {metres, seconds, climbed, drops, crawled}. Pure.
static func approach_time(path: Array) -> Dictionary:
	var out := {"metres": 0.0, "seconds": 0.0, "climbed": 0.0, "drops": 0, "crawled": 0.0}
	for i in range(1, path.size()):
		var a := ApproachCheck.point_of(path[i - 1])
		var b := ApproachCheck.point_of(path[i])
		var d := a.distance_to(b)
		out.metres += d
		if ApproachCheck.is_climb(path[i]):
			var up := absf(b.y - a.y)
			out.climbed += up
			out.seconds += up / Ladder.CLIMB_SPEED + Vector2(b.x - a.x, b.z - a.z).length() / PlayerScript.WALK_SPEED
		elif ApproachCheck.is_drop(path[i]) and b.y < a.y - 1.0:
			out.drops += 1
			out.seconds += DROP_S
		elif ApproachCheck.is_crouch(path[i - 1]) or ApproachCheck.is_crouch(path[i]):
			out.crawled += d
			out.seconds += d / PlayerScript.CROUCH_SPEED
		else:
			out.seconds += d / PlayerScript.WALK_SPEED
	return out


func _print_build(gb: GrandBankLevel) -> void:
	var zone_total := 0.0
	var zone_max := 0.0
	for ms in gb.nav_zone_ms:
		zone_total += ms
		zone_max = maxf(zone_max, ms)
	print("[walk] build: level %.0f ms, navmesh %.0f ms (parse %.0f ms, %d zones %.0f ms, slowest %.0f ms), %d regions, %d polygons" % [
		gb.build_ms, gb.bake_ms, gb.nav_parse_ms, gb.nav_zone_ms.size(), zone_total, zone_max, gb.nav_regions.size(), gb.nav_polygons])
	print("[walk] build: the same colliders as one region bake in %.0f ms" % gb.bake_whole_ms())
	print("[walk] build: nodes %d (level %d), objects %d, static memory %.1f MB, shell boxes %s" % [
		int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)), _count(gb), int(Performance.get_monitor(Performance.OBJECT_COUNT)),
		Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0, GBShell.counts])


static func _count(n: Node) -> int:
	var total := 1
	for c in n.get_children():
		total += _count(c)
	return total


static func _storey_name(k: int) -> String:
	return {-2: "B2", -1: "B1", 0: "G", 1: "1", 2: "2", 3: "roof"}.get(k, str(k))


## A guard's path query from `a` to `b` (level space): {ok, metres, path, end}.
## ok: the path ends within 1 m of `b`, so the regions between them join.
static func path_between(map: RID, a: Vector3, b: Vector3) -> Dictionary:
	var from := NavigationServer3D.map_get_closest_point(map, a)
	var to := NavigationServer3D.map_get_closest_point(map, b)
	var path := NavigationServer3D.map_get_path(map, from, to, true)
	var metres := 0.0
	for i in range(1, path.size()):
		metres += path[i - 1].distance_to(path[i])
	var end := path[path.size() - 1] if not path.is_empty() else from
	return {"ok": not path.is_empty() and end.distance_to(to) < 1.0 and from.distance_to(a) < 1.0 and to.distance_to(b) < 1.0,
		"metres": metres, "path": path, "end": end}


func _walk_leg(gb: GrandBankLevel, map: RID, label: String, a: Vector3, b: Vector3) -> Dictionary:
	var r := path_between(map, gb._m(a), gb._m(b))
	if not r.ok:
		print("[walk] %s NO PATH (ends %s)" % [label, r.end])
		return {"metres": r.metres, "walked": "no path"}
	var storeys := PackedStringArray()
	var path: PackedVector3Array = r.path
	var leg := 0.0
	for i in path.size():
		var s := _storey_name(Storey.of(path[i].y + 0.3))
		if i > 0:
			leg += path[i - 1].distance_to(path[i])
		if storeys.is_empty() or not storeys[-1].begins_with(s + " "):
			if not storeys.is_empty():
				storeys[-1] += " %.0f m" % leg
				leg = 0.0
			storeys.append(s + " ")
	storeys[-1] += " %.0f m" % leg
	print("[walk] %s path %.1f m, %d corners, through %s: %.1f s at a walk (%.1f m/s)" % [
		label, r.metres, r.path.size(), ", ".join(storeys), r.metres / PlayerScript.WALK_SPEED, PlayerScript.WALK_SPEED])
	var w: Dictionary = await walk(gb, r.path)
	var walked := "%.1f s" % w.seconds if w.ok else "STUCK at %s after %.1f s" % [w.at, w.seconds]
	print("[walk] %s walked by a player capsule: %s" % [label, walked])
	if OS.get_environment("WALK_DUMP") != "":  # i18n-ignore (dev output)
		print("[walk] %s corners %s" % [label, path])
	return {"metres": r.metres, "walked": walked}


## Walks a player-sized capsule along `path` at Player.WALK_SPEED with gravity
## (a CharacterBody3D, like the player): {ok, seconds, at}.
func walk(lvl: Level, path: PackedVector3Array) -> Dictionary:
	var body := CharacterBody3D.new()
	body.name = "Walker"
	body.collision_layer = 0
	body.collision_mask = 1
	# Floor snap and slope: CharacterBody3D's defaults, as the player has (player.tscn).
	var shape := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.4
	cap.height = PlayerScript.STAND_HEIGHT
	shape.shape = cap
	shape.position.y = PlayerScript.STAND_HEIGHT / 2.0
	body.add_child(shape)
	lvl.add_child(body)
	body.global_position = path[0] + Vector3(0, 0.05, 0)
	var i := 1
	var seconds := 0.0
	var best := INF
	var since := 0.0
	var ok := true
	while i < path.size():
		await get_tree().physics_frame
		var dt := get_physics_process_delta_time()
		seconds += dt
		var d := path[i] - body.global_position
		var flat := Vector2(d.x, d.z)
		while flat.length() < 0.35 and absf(d.y) < 1.2:  # reached: on to the next corner, this frame
			i += 1
			best = INF
			since = 0.0
			if i >= path.size():
				break
			d = path[i] - body.global_position
			flat = Vector2(d.x, d.z)
		if i >= path.size():
			break
		var v := flat.normalized() * PlayerScript.WALK_SPEED
		body.velocity = Vector3(v.x, 0.0 if body.is_on_floor() else body.velocity.y - 9.8 * dt, v.y)
		body.move_and_slide()
		if flat.length() < best - 0.05:
			best = flat.length()
			since = 0.0
		else:
			since += dt
			if since > STUCK_S:
				ok = false
				break
	var at := body.global_position
	body.queue_free()
	return {"ok": ok, "seconds": seconds, "at": at}
