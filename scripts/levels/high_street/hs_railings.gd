class_name HSRailings
extends RefCounted
## High Street's railings (#727) and plain stair flights (#751) at the art bar.
##
## Both were greybox drawn in code: Level._add_railing's steel slab round the
## atrium, the light-well, the shafts and every stair opening, and
## Level._add_stairs' bare ramp. Those builders are shared with every map, so
## nothing in them changes: after the level has built them, this takes the box
## MESH off each High Street railing and plain flight and lays the pieces of
## tools/blender/build_hs_railings.py (hs_railings.glb, read by HSArtProps on
## the props' painted sheet) in its place:
## - a railing: a newel post at each end and corner and every BAY along the
##   run, a kerb, bottom rail and brass handrail between them, a cast-iron
##   baluster every PITCH; it matches the grand stair's balustrade;
## - a flight: treads and risers, a stringer either side, and on the public
##   and vault stairs (GRAND) a jade runner; the staff stairs get the service
##   finish (steel treads, a rubber nosing).
## Visual only. Every collider (the railing's box, the flight's ramp) and the
## navmesh are exactly as the shared builders left them, so the flights stay
## open at the sides below the floor they climb to: they get no balustrade a
## player could walk through. The pieces are merged into one mesh per storey
## and CELL (railings) or per flight, one material: no shadows, as the rest of
## the dressing. Without the kit (a checkout without LFS) the boxes stay.

const SPAN := "rail_span"
const BALUSTER := "rail_baluster"
const POST := "rail_post"
## The longest bay between two posts, and the balusters' pitch (m).
const BAY := 2.2
const PITCH := 0.22
## Railings are merged per storey and per cell this wide, so a far wing's can be culled.
const CELL := 16.0
## The flights that are not plain: the grand stair has its own model (HSHall), the fire escape is its own prop.
const NOT_PLAIN: Array[String] = ["GrandStair", "FireEscape"]
## The flights in the grand finish (marble, a runner): the public stair and the vault's. The rest are service stairs.
const GRAND: Array[String] = ["DepositStair", "VaultStairG", "VaultStairB1"]
## The run and rise the kit's flight is modelled to (every plain flight on High Street).
const RUN := 8.0
const RISE := 3.7
## Half a stringer's thickness, by finish: it stands just outside the flight, inside its opening's margin.
const STRINGER_HALF := {"grand": 0.045, "service": 0.025}
## The runner's share of a flight's width.
const RUNNER := 0.62
## A post this near (m, on the flat) one of the grand stair's own head newels is left out.
const NEWEL_CLEAR := 0.35

static var last_counts := {}
## Tests: leave the greybox as the shared builders made it (to compare colliders with and without the art).
static var greybox_only := false


## Whether the pieces are in the build.
static func available() -> bool:
	for kind: String in [SPAN, BALUSTER, POST, "stair_grand", "stair_service", "stair_runner", "stringer_grand", "stringer_service"]:
		if not HSArtProps.has(kind):
			return false
	return true


## Whether flight `s` (an HSLinks.STAIRS row) is one this dresses: a plain flight of the kit's run and rise.
static func plain(s: Dictionary) -> bool:
	if String(s.id) in NOT_PLAIN:
		return false
	var low: Vector3 = s.low
	var high: Vector3 = s.high
	return is_equal_approx(Vector2(high.x - low.x, high.z - low.z).length(), RUN) and is_equal_approx(high.y - low.y, RISE)


## The finish of flight `id`: "grand" or "service". Pure.
static func finish(id: String) -> String:
	return "grand" if id in GRAND else "service"


## A run's bays: the points where posts stand, both ends included (n + 1 points for n bays no longer than BAY). Pure.
static func bay_points(from: Vector3, to: Vector3) -> PackedVector3Array:
	var out := PackedVector3Array()
	var n := maxi(1, ceili(from.distance_to(to) / BAY - 0.001))
	for i in n + 1:
		out.append(from.lerp(to, float(i) / n))
	return out


## The balusters between two posts `a` and `b`: evenly spaced, about PITCH apart. Pure.
static func baluster_points(a: Vector3, b: Vector3) -> PackedVector3Array:
	var out := PackedVector3Array()
	var n := maxi(0, roundi(a.distance_to(b) / PITCH) - 1)
	for i in n:
		out.append(a.lerp(b, float(i + 1) / (n + 1)))
	return out


## Every railing the shared builder made, as [body, from, to]: floor points at the run's ends (level space, as built).
static func runs(lvl: Level) -> Array:
	var out: Array = []
	for body in lvl._nav.get_children():
		if not (body is StaticBody3D and str(body.name).begins_with("Railing")):  # i18n-ignore (node names)
			continue
		var size := _box_size(body)
		if size == Vector3.ZERO or not is_equal_approx(size.y, Level.EDGE_H):
			continue
		var at: Vector3 = (body as StaticBody3D).position - Vector3(0, size.y / 2.0, 0)
		var half := Vector3(size.x / 2.0, 0, 0) if size.x > size.z else Vector3(0, 0, size.z / 2.0)
		out.append([body, at - half, at + half])
	return out


## Dresses every railing and plain flight. Returns the counts (also in last_counts).
static func build(lvl: HighStreetLevel) -> Dictionary:
	var counts := {"runs": 0, "hidden": 0, "bays": 0, "posts": 0, "balusters": 0, "flights": 0, "meshes": 0, "triangles": 0}
	last_counts = counts
	if greybox_only or not available():
		return counts
	var posts := {}  # one post where runs meet
	var newels := _grand_newels(lvl)
	for r: Array in runs(lvl):
		var body: StaticBody3D = r[0]
		var from: Vector3 = r[1]
		var to: Vector3 = r[2]
		_drop_mesh(body)
		counts.runs += 1
		var k := Storey.of(from.y)
		if _inside_a_wall(lvl, k, from, to):
			counts.hidden += 1  # e.g. a stair opening's edge along the stair's own wall: nothing of it shows
			continue
		var along := (to - from).normalized()
		var across := Vector3.UP.cross(along)  # the piece's z, for its x along the run
		var points := bay_points(from, to)
		for i in points.size():
			var p := points[i]
			var key := "%d:%d:%d" % [roundi(p.x * 20.0), roundi(p.y * 20.0), roundi(p.z * 20.0)]
			if not posts.has(key) and not _near_any(p, newels):
				posts[key] = true
				HSArtProps.place(_area(k, p), POST, Transform3D(Basis.IDENTITY, p), false)
				counts.posts += 1
			if i == 0:
				continue
			var a := points[i - 1]
			var mid := (a + p) / 2.0
			HSArtProps.place(_area(k, mid), SPAN, Transform3D(Basis(along * a.distance_to(p), Vector3.UP, across), mid), false)
			counts.bays += 1
			for b: Vector3 in baluster_points(a, p):
				HSArtProps.place(_area(k, mid), BALUSTER, Transform3D(Basis(along, Vector3.UP, across), b), false)
				counts.balusters += 1
	for s: Dictionary in HSLinks.STAIRS:
		if plain(s) and _flight(lvl, s):
			counts.flights += 1
	for mi in HSArtProps.emit(lvl):
		mi.name = "RailingArt"  # i18n-ignore (node names)
		counts.meshes += 1
		counts.triangles += (mi.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() / 3
	return counts


## The treads, stringers and runner on flight `s`, its ramp's mesh gone (the ramp's collider stays). False without the ramp.
static func _flight(lvl: Level, s: Dictionary) -> bool:
	var ramp := lvl._nav.get_node_or_null(String(s.id)) as StaticBody3D
	if ramp == null:
		return false
	_drop_mesh(ramp)
	var low := lvl._m(s.low)
	var high := lvl._m(s.high)
	var w := float(s.w)
	var b := Basis.looking_at(Vector3(high.x - low.x, 0, high.z - low.z).normalized(), Vector3.UP)  # the kit's flight climbs toward -z
	var kind := finish(String(s.id))
	var area := "%d:%s" % [Storey.of(low.y), s.id]
	HSArtProps.place(area, "stair_" + kind, Transform3D(Basis(b.x * w, b.y, b.z), low), false)
	for side in [-1.0, 1.0]:
		var off: Vector3 = b.x * float(side) * (w / 2.0 + float(STRINGER_HALF[kind]))
		HSArtProps.place(area, "stringer_" + kind, Transform3D(b, low + off), false)
	if kind == "grand":
		HSArtProps.place(area, "stair_runner", Transform3D(Basis(b.x * w * RUNNER, b.y, b.z), low), false)
	return true


static func _area(k: int, p: Vector3) -> String:
	return "%d:rail:%d:%d" % [k, floori(p.x / CELL), floori(p.z / CELL)]


## Frees a body's box mesh (Level._box's, Level._add_stairs'); its collider is not touched.
static func _drop_mesh(body: Node) -> void:
	for c in body.get_children():
		if c is MeshInstance3D:
			body.remove_child(c)
			c.free()


static func _box_size(body: Node) -> Vector3:
	for c in body.get_children():
		if c is CollisionShape3D and (c as CollisionShape3D).shape is BoxShape3D:
			return ((c as CollisionShape3D).shape as BoxShape3D).size
	return Vector3.ZERO


## Whether the whole run lies along a wall of storey k (the shell's table: a wall stands on that grid line for
## every metre of it), where the railing's slab was already buried.
static func _inside_a_wall(lvl: Level, k: int, from: Vector3, to: Vector3) -> bool:
	var a := lvl._m(from)  # back to the table's unmirrored space
	var b := lvl._m(to)
	var along_x := absf(b.x - a.x) > absf(b.z - a.z)
	var line := a.z if along_x else a.x
	if absf(line - roundf(line)) > 0.01:
		return false
	var gaps := HSShell.door_gaps(k)
	var lo := minf(a.x, b.x) if along_x else minf(a.z, b.z)
	var hi := maxf(a.x, b.x) if along_x else maxf(a.z, b.z)
	var c := floori(lo + 0.01)
	while float(c) < hi - 0.01:
		var mid := float(c) + 0.5
		var kind := ""
		if along_x:
			if not gaps.has("h:%d:%d" % [c, roundi(line)]):
				kind = HSShell.edge_kind(k, HSRooms.room_at(k, mid, line - 0.5), HSRooms.room_at(k, mid, line + 0.5))
		elif not gaps.has("v:%d:%d" % [roundi(line), c]):
			kind = HSShell.edge_kind(k, HSRooms.room_at(k, line - 0.5, mid), HSRooms.room_at(k, line + 0.5, mid))
		if kind != "wall":
			return false
		c += 1
	return true


## The grand stair's head newels (its model's marble posts, where the atrium's railing opens for it), level space.
static func _grand_newels(lvl: Level) -> PackedVector3Array:
	var out := PackedVector3Array()
	if HSHall.scene(HSHall.STAIR) == null:
		return out
	for s: Dictionary in HSLinks.STAIRS:
		if s.id != "GrandStair":
			continue
		var low := lvl._m(s.low)
		var high := lvl._m(s.high)
		var flat := Vector3(high.x - low.x, 0, high.z - low.z).normalized()
		var side := flat.cross(Vector3.UP)
		for sgn in [-1.0, 1.0]:
			out.append(high + flat * 0.1 + side * HSHall.RAIL_OFF * float(sgn))
	return out


static func _near_any(p: Vector3, points: PackedVector3Array) -> bool:
	for q in points:
		if absf(p.y - q.y) < 0.5 and Vector2(p.x - q.x, p.z - q.z).length() < NEWEL_CLEAR:
			return true
	return false
