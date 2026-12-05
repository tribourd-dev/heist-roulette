class_name HSDressing
extends RefCounted
## High Street's room dressing (#619): the Grand Bank polish pass's island and
## cabinet counts, room by room, in the Blender kit (assets/models/high_street/
## hs_dressing_kit.glb, built by tools/blender/build_hs_dressing_kit.py from
## GBPolishKit's pieces; GBPolishKit's own boxes stand in if the file is
## missing), plus a sign on every stair (WorldSign, on a wall or a post).
## The rules are GBPolishRooms': islands on a grid in a room's middle, a metre
## and more from every other solid and from every way in, clear of every stair,
## door and interactable; cabinets against the walls; a 4 m patch with nothing
## on it only in a walkway. The hall and its grand stair are #618's, the street
## front and lights are #620's: nothing here. Pure planning (plan) and the
## scene build (build); both in unmirrored plan coordinates, placed with _m.

## The walk-clearance an island keeps from every wall, way in and other solid (m).
const WALK := 1.2
## The gap between two islands or a cabinet and the next solid (m).
const CLEAR := 1.0
## The gap a filler (the small pieces tried last) keeps (m).
const FILL_CLEAR := 0.5
## Keep-clear around a door's centre and around a stair's footprint (m).
const DOOR_CLEAR := 1.6
const STAIR_CLEAR := 1.5
## Keep-clear around an interactable (its reach, GBPolishRooms.REACH plus a half metre).
const REACH := 1.6
## A cabinet's back off its wall (m).
const WALL_GAP := 0.05
## The grid pitch for island candidates (m) and the most fillers a room takes.
const PITCH := 2.0
const MAX_FILLERS := 8
## A stair's sign hangs this far outside its flight's side and beyond its ends (m).
const SIGN_SIDE := 0.3
const SIGN_END := 0.6
## The sign's board height above its floor (m, eye level).
const SIGN_HEIGHT := 1.9
## The kit: one mesh per kind and palette key, named kit__<kind>__<key>.
const KIT := "res://assets/models/high_street/hs_dressing_kit.glb"
## The upholstery accent the Grand Bank furniture kinds take here (the Branch Office's green).
const ACCENT := "green"
## The stair the hall keeps (#618): no sign from this module.
const HALL_STAIR := "GrandStair"
## High Street room code -> [the Grand Bank room whose islands and cabinets it
## takes (GBPolishRooms), its mood (GBPolishRooms.FILLER / MOOD_ISLANDS)]. Rooms
## not listed (the hall, the teller line, corridors, stair rooms, the vault and
## its approaches, the roof, outdoors) stay bare.
const ROOMS := {
	"CAF": ["CAF", "public"], "CAK": ["CAN", "service"], "LOA": ["LOA", "public"], "LOK": ["MAI", "service"],
	"BRK": ["BRK", "service"], "CSH": ["CSH", "office"], "REC": ["ARC", "archive"], "MGR": ["MGR", "exec"],
	"MTG": ["CTL", "office"], "SEC": ["SRV", "office"], "CNT1": ["CAN", "service"], "LNG": ["LNG", "exec"],
	"DEP": ["DIN", "public"], "ARC": ["ARC", "archive"], "CNT": ["CNT", "archive"], "CEL": ["CLD", "service"],
	"BOI": ["REN", "works"], "PLT": ["PMP", "plant"],
}

## The kit's meshes by kind -> {palette key: PackedVector3Array of triangle corners}, read once.
static var _kit: Dictionary = {}
static var _kit_read := false
## The kit's local meshes by "kind|mirrored", as GBPolishKit.local_mesh returns them.
static var _local_cache: Dictionary = {}


## Whether the Blender kit is in the build (else GBPolishKit's boxes stand in).
static func uses_kit() -> bool:
	return ResourceLoader.exists(KIT)


## The kinds the kit can place: the polish kit's and the stage 5 furniture's (the
## kit holds both, so every dressed piece is Blender-built).
static func kind_ok(kind: String) -> bool:
	return GBPolishKit.KINDS.has(kind) or GBFurniture.KINDS.has(kind)


## A kind's box size (its footprint's height and depth, unturned).
static func _size(kind: String) -> Vector3:
	return GBPolishKit.KINDS[kind].size if GBPolishKit.KINDS.has(kind) else GBFurniture.KINDS[kind].size


## A kind's footprint turned by `yaw` degrees (GBPolishKit's or GBFurniture's).
static func _footprint(kind: String, yaw: float) -> Vector3:
	return GBPolishKit.footprint(kind, yaw) if GBPolishKit.KINDS.has(kind) else GBFurniture.footprint(kind, yaw)


## Plans every dressed room. `keep`: storey -> Array[Rect2] nothing may stand in
## (doors, stairs, interactables); `segs`: storey -> Array of [Vector2, Vector2]
## walk segments (the ways in) nothing may stand within WALK of. Returns the
## placements in order: {k, room, kind, at (plan x, z), yaw (deg), fp (plan rect),
## y, wall (bool), filler (bool)}. Pure: no nodes, no randomness.
static func plan(keep: Dictionary, segs: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var solids: Dictionary = {}
	for code: String in ROOMS:
		var room: Dictionary = HSRooms.room(code)
		if room.is_empty():
			continue
		var k := int(room.k)
		var rects: Array[Rect2] = []
		rects.assign(room.rects)
		var gb: String = ROOMS[code][0]
		var mood: String = ROOMS[code][1]
		var interior := _interior(rects)
		var centre := _centre(rects)
		var cands := _candidates(interior, centre)
		var keeps: Array = keep.get(k, [])
		var walks: Array = segs.get(k, [])
		var taken: Array = solids.get(k, [])
		var islands: Array = GBPolishRooms.ROOM_ISLANDS.get(gb, GBPolishRooms.MOOD_ISLANDS.get(mood, []))
		for kind: String in islands:
			if not kind_ok(kind):
				continue
			var at := _fit_island(kind, interior, cands, CLEAR, keeps, walks, taken)
			if at.is_empty():
				continue
			taken.append(at.fp)
			at.merge({"k": k, "room": code, "wall": false, "filler": false, "y": Storey.y(k)})
			out.append(at)
		var fillers := 0
		for kind: String in GBPolishRooms.FILLER.get(mood, []):
			if fillers >= MAX_FILLERS:
				break
			if not kind_ok(kind):
				continue
			var at := _fit_island(kind, interior, cands, FILL_CLEAR, keeps, walks, taken)
			if at.is_empty():
				continue
			taken.append(at.fp)
			fillers += 1
			at.merge({"k": k, "room": code, "wall": false, "filler": true, "y": Storey.y(k)})
			out.append(at)
		for kind: String in GBPolishRooms.ROOM_WALL_SOLIDS.get(gb, []):
			if not kind_ok(kind):
				continue
			var at := _fit_cabinet(kind, rects, keeps, walks, taken)
			if at.is_empty():
				continue
			taken.append(at.fp)
			at.merge({"k": k, "room": code, "wall": true, "filler": false, "y": Storey.y(k)})
			out.append(at)
		solids[k] = taken
	return out


## The usable floor of a room: each rect inside its walls by WALK.
static func _interior(rects: Array[Rect2]) -> Array[Rect2]:
	var out: Array[Rect2] = []
	for r in rects:
		var ir := r.grow(-WALK)
		if ir.size.x > 0.0 and ir.size.y > 0.0:
			out.append(ir)
	return out


static func _centre(rects: Array[Rect2]) -> Vector2:
	var c := Vector2.ZERO
	for r in rects:
		c += r.get_center()
	return c / maxf(1.0, float(rects.size()))


## Grid candidates over the interior, the room's middle first (islands cluster in the middle).
static func _candidates(interior: Array[Rect2], centre: Vector2) -> Array[Vector2]:
	var out: Array[Vector2] = []
	for ir in interior:
		var x := ir.position.x + PITCH * 0.5
		while x <= ir.end.x:
			var z := ir.position.y + PITCH * 0.5
			while z <= ir.end.y:
				out.append(Vector2(x, z))
				z += PITCH
			x += PITCH
	out.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.distance_squared_to(centre) < b.distance_squared_to(centre))
	return out


## The first candidate and turn where island `kind` fits. Its yaw tries the
## footprint's long side along the room's long side first. {} if none fits.
static func _fit_island(kind: String, interior: Array[Rect2], cands: Array[Vector2], gap: float, keeps: Array, walks: Array,
		taken: Array) -> Dictionary:
	var yaws := [0.0, 90.0]
	if interior.size() > 0 and interior[0].size.x < interior[0].size.y:
		yaws = [90.0, 0.0]
	for yaw: float in yaws:
		var fp3 := _footprint(kind, yaw)
		for c in cands:
			var fp := Rect2(c.x - fp3.x / 2.0, c.y - fp3.z / 2.0, fp3.x, fp3.z)
			if not _inside_any(fp, interior) or not _free(fp, gap, keeps, walks, taken):
				continue
			return {"kind": kind, "at": c, "yaw": yaw, "fp": fp}
	return {}


## A cabinet against the first wall (of the room's rects) with room to stand:
## its back on the wall, its middle along it, turned to face the room. {} if none.
static func _fit_cabinet(kind: String, rects: Array[Rect2], keeps: Array, walks: Array, taken: Array) -> Dictionary:
	for r in rects:
		for d: Vector2 in [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]:
			var yaw := rad_to_deg(atan2(d.x, d.y))
			var fp3 := _footprint(kind, yaw)
			var depth := fp3.x if absf(d.x) > 0.5 else fp3.z
			var along := fp3.z if absf(d.x) > 0.5 else fp3.x
			# The wall's line: x for a wall facing along x, z for one facing along z.
			var base := Vector2(r.position.x if d.x > 0.0 else r.end.x, 0.0) if absf(d.x) > 0.5 \
				else Vector2(0.0, r.position.y if d.y > 0.0 else r.end.y)
			var span_lo := (r.position.y if absf(d.x) > 0.5 else r.position.x) + along / 2.0 + WALL_GAP
			var span_hi := (r.end.y if absf(d.x) > 0.5 else r.end.x) - along / 2.0 - WALL_GAP
			if span_hi < span_lo:
				continue
			var mid := (span_lo + span_hi) / 2.0
			for step: float in [0.0, 0.5, -0.5, 1.0, -1.0, 1.5, -1.5, 2.0, -2.0, 2.5, -2.5, 3.0, -3.0]:
				var t := clampf(mid + step, span_lo, span_hi)
				var c: Vector2
				if absf(d.x) > 0.5:
					c = Vector2(base.x + d.x * (depth / 2.0 + WALL_GAP), t)
				else:
					c = Vector2(t, base.y + d.y * (depth / 2.0 + WALL_GAP))
				var fp := Rect2(c.x - fp3.x / 2.0, c.y - fp3.z / 2.0, fp3.x, fp3.z)
				if not r.encloses(fp) or not _free(fp, CLEAR * 0.5, keeps, walks, taken):
					continue
				return {"kind": kind, "at": c, "yaw": yaw, "fp": fp}
	return {}


static func _inside_any(fp: Rect2, rects: Array[Rect2]) -> bool:
	for r in rects:
		if r.encloses(fp):
			return true
	return false


## Whether footprint `fp` keeps `gap` from every taken solid and keep-clear
## rect, and `WALK` from every walk segment.
static func _free(fp: Rect2, gap: float, keeps: Array, walks: Array, taken: Array) -> bool:
	var grown := fp.grow(gap)
	for t: Rect2 in taken:
		if grown.intersects(t):
			return false
	for kr: Rect2 in keeps:
		if fp.intersects(kr):
			return false
	var walk := fp.grow(WALK)
	for seg: Array in walks:
		var a: Vector2 = seg[0]
		var b: Vector2 = seg[1]
		var steps := maxi(1, ceili(a.distance_to(b) / 0.25))
		for i in range(steps + 1):
			if walk.has_point(a.lerp(b, float(i) / steps)):
				return false
	return true


## Builds the dressing on `lvl` (a HighStreetLevel, before the navmesh bake).
## Returns the stats: {rooms: {code: {target, islands, cabinets}}, signs, solids}.
static func build(lvl: HighStreetLevel) -> Dictionary:
	var keep := _keep(lvl)
	var placed := plan(keep, _segments())
	var parts := {}
	var bodies := {}
	var stats := {"rooms": {}, "signs": 0, "solids": 0, "placed": placed, "keep": keep}
	for code: String in ROOMS:
		var gb: String = ROOMS[code][0]
		var mood: String = ROOMS[code][1]
		var target := 0
		for kind: String in GBPolishRooms.ROOM_ISLANDS.get(gb, GBPolishRooms.MOOD_ISLANDS.get(mood, [])):
			if kind_ok(kind):
				target += 1
		stats.rooms[code] = {"target": target, "islands": 0, "cabinets": 0}
	for row: Dictionary in placed:
		_place(lvl, parts, row)
		_collide(lvl, bodies, row)
		var room_stats: Dictionary = stats.rooms[row.room]
		if row.wall:
			room_stats["cabinets"] = int(room_stats.cabinets) + 1
		else:
			room_stats["islands"] = int(room_stats.islands) + 1
		stats.solids += 1
	for area: String in parts:
		var k := int(area.get_slice(":", 0))
		for mi in Arch.emit(lvl, "Dressing", parts[area], false):  # i18n-ignore (node names)
			mi.set_meta("storey", k)
	stats.signs = _signs(lvl)
	return stats


## Every way in's walk segments per storey, from HSWaysIn (unmirrored). A path
## point may carry a mode ([point, "crouch"]): only the point matters here.
## The guards' rounds and the staff's and customers' walks (HSPopulation) are
## walk segments too: their legs stay clear, so every round is still on the navmesh.
static func _segments() -> Dictionary:
	var out := {}
	for a: Dictionary in HSWaysIn.approaches():
		_walk(out, a.path)
	for g: Dictionary in HSPopulation.GUARDS:
		_walk(out, g.route)
	for who: Dictionary in HSPopulation.STAFF + HSPopulation.CUSTOMERS:
		_walk(out, [who.at] + who.wander)
	return out


## Adds the legs of path `pts` (same-storey pairs) to `out` (storey -> segments).
static func _walk(out: Dictionary, pts: Array) -> void:
	for i in range(pts.size() - 1):
		var p := _point(pts[i])
		var q := _point(pts[i + 1])
		var k := Storey.of(p.y)
		if Storey.of(q.y) != k:
			continue
		if not out.has(k):
			out[k] = []
		out[k].append([Vector2(p.x, p.z), Vector2(q.x, q.z)])


## A keep-clear square (a metre and a half a side) round a point on storey Storey.of(p.y).
static func _keep_point(out: Dictionary, p: Vector3) -> void:
	var k := Storey.of(p.y)
	if not out.has(k):
		out[k] = []
	out[k].append(Rect2(Vector2(p.x, p.z) - Vector2.ONE * REACH, Vector2.ONE * REACH * 2.0))


## A path point: a Vector3, or [Vector3, mode] (HSWaysIn's crouch and climb marks).
static func _point(p: Variant) -> Vector3:
	return (p as Array)[0] if p is Array else p


## Keep-clear rects per storey: doors, stair footprints (both ends) and the
## interactables' reach (unmirrored, from the level's own nodes).
static func _keep(lvl: HighStreetLevel) -> Dictionary:
	var out := {}
	for d: Array in HSRooms.DOORS:
		var k := int(d[0])
		if not out.has(k):
			out[k] = []
		var c := HSShell.door_centre(d)
		out[k].append(Rect2(c - Vector2.ONE * DOOR_CLEAR, Vector2.ONE * DOOR_CLEAR * 2.0))
	for s: Dictionary in HSLinks.STAIRS:
		var low: Vector3 = s.low
		var high: Vector3 = s.high
		var r := Rect2(Vector2(low.x, low.z), Vector2.ZERO).expand(Vector2(high.x, high.z)).grow(STAIR_CLEAR)
		for k in [Storey.of(low.y), Storey.of(high.y)]:
			if not out.has(k):
				out[k] = []
			out[k].append(r)
	# The atrium's roof hole and its lantern box (HSHall, #618): nothing on the slab round it.
	for hole: Rect2 in HSHall.roof_holes():
		for k in [1, 2]:
			if not out.has(k):
				out[k] = []
			out[k].append(hole.grow(HSHall.LANTERN_CURB))
	# Where the people stand and turn (a guard's round point, a staff or customer's spot): nothing on it.
	for g: Dictionary in HSPopulation.GUARDS:
		for p: Variant in g.route:
			_keep_point(out, _point(p))
	for who: Dictionary in HSPopulation.STAFF + HSPopulation.CUSTOMERS:
		_keep_point(out, who.at)
	var inv := lvl.global_transform.affine_inverse()
	for n in lvl.find_children("*", "Node3D", true, false):
		if not n.has_meta("interact_id"):
			continue
		var at = n.call("reach_point") if n.has_method("reach_point") else (n as Node3D).global_position
		var p: Vector3 = inv * (at as Vector3)
		if lvl.mirrored:
			p.x = -p.x
		var k := Storey.of(p.y)
		if not out.has(k):
			out[k] = []
		out[k].append(Rect2(Vector2(p.x, p.z) - Vector2.ONE * REACH, Vector2.ONE * REACH * 2.0))
	return out


## Adds one placement's pieces to the parts of its room (the kit's, else GBPolishKit's).
static func _place(lvl: HighStreetLevel, parts: Dictionary, row: Dictionary) -> void:
	var area := "%d:%s" % [row.k, row.room]
	if not parts.has(area):
		parts[area] = {}
	var yaw := deg_to_rad(row.yaw)
	var origin := Vector3(row.at.x, row.y, row.at.y)
	var xf := Transform3D(Basis(Vector3.UP, -yaw if lvl.mirrored else yaw), lvl._m(origin))
	var turn := Transform3D(xf.basis, Vector3.ZERO)
	var local := _local(row.kind, lvl.mirrored)
	for mat: String in local:
		var b := Arch.part(lvl, parts[area], GBPolishKit.material(mat))
		b.verts.append_array(xf * (local[mat][0] as PackedVector3Array))
		b.norms.append_array(turn * (local[mat][1] as PackedVector3Array))


## One box collider per placed piece, under the navmesh (guards path round it).
static func _collide(lvl: HighStreetLevel, bodies: Dictionary, row: Dictionary) -> void:
	var key := "%d%s" % [row.k, row.room]
	if not bodies.has(key):
		var body := StaticBody3D.new()
		body.name = "Dressing%s" % key.replace("-", "B")
		body.set_meta("no_paint", true)  # not a wall (Arch.wall_boxes)
		lvl._nav.add_child(body, true)
		bodies[key] = body
	var fp: Rect2 = row.fp
	var h: float = _size(row.kind).y
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = Vector3(fp.size.x, h, fp.size.y)
	cs.shape = sh
	cs.position = lvl._m(Vector3(fp.get_center().x, row.y + h / 2.0, fp.get_center().y))
	(bodies[key] as StaticBody3D).add_child(cs)


## The kit's local meshes for `kind` by palette key ({key: [verts, normals]}),
## from the Blender kit when it is in the build, else GBPolishKit's boxes.
static func _local(kind: String, mirrored: bool) -> Dictionary:
	var key := "%s|%s" % [kind, mirrored]
	if _local_cache.has(key):
		return _local_cache[key]
	_read_kit()
	var out := {}
	if _kit.has(kind):
		for mat: String in _kit[kind]:
			var b := Arch.Buf.new(mirrored)
			var tri: PackedVector3Array = _kit[kind][mat]
			for i in range(0, tri.size(), 3):
				var a := tri[i]
				var c := tri[i + 1]
				var d := tri[i + 2]
				b.tri(a, c, d, (c - a).cross(d - a))
			out[mat] = [b.verts, b.norms]
	else:
		out = GBPolishKit.local_mesh(kind, 0, mirrored) if GBPolishKit.KINDS.has(kind) else GBFurniture.local_mesh(kind, ACCENT, mirrored)
	_local_cache[key] = out
	return out


## Reads the kit's triangles once (kit__<kind>__<key> meshes, as imported).
static func _read_kit() -> void:
	if _kit_read:
		return
	_kit_read = true
	if not uses_kit():
		return
	var root: Node = (load(KIT) as PackedScene).instantiate()
	for mi: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		var bits := mi.name.split("__")
		if bits.size() != 3 or bits[0] != "kit" or mi.mesh == null:
			continue
		var tris := PackedVector3Array()
		for s in mi.mesh.get_surface_count():
			var arrays: Array = mi.mesh.surface_get_arrays(s)
			var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var index = arrays[Mesh.ARRAY_INDEX]
			if index == null:
				tris.append_array(verts)
			else:
				for i in index.size():
					tris.append(verts[index[i]])
		if not _kit.has(bits[1]):
			_kit[bits[1]] = {}
		_kit[bits[1]][bits[2]] = tris
	root.free()


## A sign at the foot and the head of every stair (but the hall's grand stair):
## the flight's way out, by floor name. Returns the number of signs.
static func _signs(lvl: HighStreetLevel) -> int:
	var n := 0
	for s: Dictionary in HSLinks.STAIRS:
		var id: String = s.id
		if id == HALL_STAIR:
			continue
		var low: Vector3 = s.low
		var high: Vector3 = s.high
		var run := Vector3(high.x - low.x, 0.0, high.z - low.z).normalized()
		var side := Vector3(-run.z, 0.0, run.x) * (float(s.w) / 2.0 + SIGN_SIDE)
		var kl := Storey.of(low.y)
		var kh := Storey.of(high.y)
		var foot := Vector3(low.x, Storey.y(kl) + SIGN_HEIGHT, low.z) - run * SIGN_END + side
		var head := Vector3(high.x, Storey.y(kh) + SIGN_HEIGHT, high.z) + run * SIGN_END + side
		WorldSign.on_wall(lvl, "Sign%sFoot" % id, I18n.t("UP TO %s") % lvl.floor_name(kh), lvl._m(foot), Storey.y(kl))
		WorldSign.on_wall(lvl, "Sign%sHead" % id, I18n.t("DOWN TO %s") % lvl.floor_name(kl), lvl._m(head), Storey.y(kh))
		n += 2
	return n
