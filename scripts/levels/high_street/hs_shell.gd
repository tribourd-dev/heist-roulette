class_name HSShell
extends RefCounted
## The High Street Branch's shell (#595): every wall, railing and parapet, read
## off the room table (HSRooms) on its 1 m grid. Along every cell edge of every
## storey:
## - two different rooms, or a room and the outside: a wall, except across a
##   door gap (HSRooms.DOORS: its width, centred on its point);
## - a room and a void (the atrium, the light-well): a railing;
## - the roof and the outside: a parapet;
## - outdoors and outdoors, or the outside: nothing.
## A sealed block (the café's shut upper storey) is walled like a room.
## Plus the old coal tunnel's low ceiling (crouch only) and the café's roof.
## Runs of edges merge into one wall each. Pure placement: HighStreetLevel calls
## build(); everything mirrors through the level's helpers.

## The narrowest door gap, in 1 m cells (#598): 2 m leaves a guard's 1 m path.
const MIN_DOOR_CELLS := 2
## A room beside a void that is walled off from it, not railed (#847: the security room is shut off from the light-well).
const WALLED_VOIDS := [["SEC", "LWL"]]

## The coal tunnel is a crawl: its ceiling this far over its floor (m).
const CRAWL_H := 1.3


static func build(lvl: Level) -> void:
	for k in range(HSRooms.LOWEST, HSRooms.HIGHEST + 1):
		var gaps := door_gaps(k)
		for e: Array in edges(k, gaps):
			_place(lvl, k, e, gaps)
	for r: Dictionary in HSRooms.rooms():
		if r.kind == HSRooms.CRAWL:
			for rect: Rect2 in r.rects:
				var c := rect.get_center()
				lvl._box(lvl._nav, "%sCeiling" % r.code, Vector3(c.x, Storey.y(int(r.k)) + CRAWL_H + 0.1, c.y),
					Vector3(rect.size.x, 0.2, rect.size.y), HSSurfaces.ceiling_color(r.code))
	ceilings(lvl)
	# The café's roof (it stands two storeys, like the bank, with no plant on it),
	# over its shut upper storey: the bin yard behind is open to the sky (#823).
	var cafe := cafe_roof()
	lvl._slab("CafeRoof", AABB(Vector3(cafe.position.x, Storey.y(2), cafe.position.y), Vector3(cafe.size.x, 0, cafe.size.y)))


## The café's roof: over its upper storey's footprint (the sealed block). Pure.
static func cafe_roof() -> Rect2:
	return (HSRooms.room("CFU").rects as Array)[0]


## A visual ceiling over every walled room (no collision: the storey above's
## slab is the solid one), cut round the voids over it, so the atrium and the
## light-well open the hall and the antechamber to the floor above.
static func ceilings(lvl: Level) -> void:
	for r: Dictionary in HSRooms.rooms():
		if not (r.kind == HSRooms.ROOM or r.kind == HSRooms.CRAWL):
			continue
		var k := int(r.k)
		var holes := voids_over(k)
		for rect: Rect2 in r.rects:
			for part in Level.cut_rects(rect, holes):
				var c := part.get_center()
				var m := lvl._visual_box(lvl, Vector3(c.x, Storey.y(k) + Level.WALL_H + 0.05, c.y), Vector3(part.size.x, 0.1, part.size.y), HSSurfaces.ceiling_color(r.code))  # the old rooms' own (#830)
				m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## The voids on the storey above k (the rects with no floor there: the atrium,
## the light-well, the stair openings and hatches). Pure.
static func voids_over(k: int) -> Array[Rect2]:
	var out: Array[Rect2] = HSLinks.holes_on(k + 1)
	for r: Dictionary in HSRooms.rooms_on(k + 1):
		if r.kind == HSRooms.VOID:
			for rect: Rect2 in r.rects:
				out.append(rect)
	return out


## What stands on an edge between rooms `a` and `b` (codes, "" outside) on
## storey k: "wall", "railing", "parapet" or "".
static func edge_kind(k: int, a: String, b: String) -> String:
	if a == b:
		return ""
	var ka := _kind(a)
	var kb := _kind(b)
	var solid_a := ka == HSRooms.ROOM or ka == HSRooms.CRAWL or ka == HSRooms.SEALED
	var solid_b := kb == HSRooms.ROOM or kb == HSRooms.CRAWL or kb == HSRooms.SEALED
	if [a, b] in WALLED_VOIDS or [b, a] in WALLED_VOIDS:
		return "wall"
	if (ka == HSRooms.VOID and solid_b) or (kb == HSRooms.VOID and solid_a):
		return "railing"
	if (ka == HSRooms.VOID or kb == HSRooms.VOID):
		return ""
	if solid_a or solid_b:
		return "wall"
	if k == HSRooms.HIGHEST and ((a == "" and kb == HSRooms.OUTDOOR) or (b == "" and ka == HSRooms.OUTDOOR)):
		return "parapet"
	return ""


static func _kind(code: String) -> String:
	return "" if code == "" else String(HSRooms.room(code).kind)


## The cells a door opens along its edge: [first cell, count, along_z]. A door
## of width w opens w cells rounded up, and at least MIN_DOOR_CELLS (a guard's
## navmesh keeps 0.5 m off each jamb: a 1 m gap has no path through it),
## centred on its point as near as the 1 m grid allows. Pure.
static func door_span(d: Array) -> Array:
	var k := int(d[0])
	var at: Vector2 = d[3]
	var n := door_cells(float(d[4]))
	var on_z_line := absf(at.y - roundf(at.y)) < 0.01 and HSRooms.room_at(k, at.x, at.y - 0.5) != HSRooms.room_at(k, at.x, at.y + 0.5)
	var along := at.x if on_z_line else at.y
	return [roundi(along - n / 2.0), n, not on_z_line]


## How many 1 m cells a door `w` wide opens. Pure.
static func door_cells(w: float) -> int:
	return maxi(MIN_DOOR_CELLS, ceili(w - 0.05))


## The edge cells a door opens, as keys "h:x:z" (an edge along x at line z) or
## "v:x:z" (along z at line x), for storey k.
static func door_gaps(k: int) -> Dictionary:
	var out := {}
	for d: Array in HSRooms.DOORS:
		if int(d[0]) != k:
			continue
		var at: Vector2 = d[3]
		var span := door_span(d)
		for i in int(span[1]):
			var c := int(span[0]) + i
			if span[2]:
				out["v:%d:%d" % [roundi(at.x), c]] = true
			else:
				out["h:%d:%d" % [c, roundi(at.y)]] = true
	return out


## The middle of the gap a door opens (level space, unmirrored). Pure.
static func door_centre(d: Array) -> Vector2:
	var at: Vector2 = d[3]
	var span := door_span(d)
	var mid := float(span[0]) + float(span[1]) / 2.0
	return Vector2(at.x, mid) if span[2] else Vector2(mid, at.y)


## Every run of same-kind edges on storey k: [kind, "h" or "v", line, from, to].
static func edges(k: int, gaps: Dictionary) -> Array:
	var out: Array = []
	var p := HSRooms.PLAN
	var x0 := int(p.position.x) - 1
	var x1 := int(p.end.x) + 1
	var z0 := int(p.position.y) - 1
	var z1 := int(p.end.y) + 1
	for z in range(z0, z1 + 1):  # edges along x, between the rows either side of line z
		var run := ""
		var start := 0
		for x in range(x0, x1 + 1):
			var kind := ""
			if x < x1 and not gaps.has("h:%d:%d" % [x, z]):
				kind = edge_kind(k, HSRooms.room_at(k, x + 0.5, z - 0.5), HSRooms.room_at(k, x + 0.5, z + 0.5))
			if kind != run:
				if run != "":
					out.append([run, "h", z, start, x])
				run = kind
				start = x
	for x in range(x0, x1 + 1):  # edges along z, between the columns either side of line x
		var run := ""
		var start := 0
		for z in range(z0, z1 + 1):
			var kind := ""
			if z < z1 and not gaps.has("v:%d:%d" % [x, z]):
				kind = edge_kind(k, HSRooms.room_at(k, x - 0.5, z + 0.5), HSRooms.room_at(k, x + 0.5, z + 0.5))
			if kind != run:
				if run != "":
					out.append([run, "v", x, start, z])
				run = kind
				start = z
	return out


static func _place(lvl: Level, k: int, e: Array, gaps: Dictionary = {}) -> void:
	var y := Storey.y(k)
	var kind: String = e[0]
	var line := float(e[2])
	var a := float(e[3])
	var b := float(e[4])
	if kind == "wall":  # a wall box overhangs its run by half its thickness: not into a door's gap
		var t := Level.WALL_T / 2.0
		var key := "h:%d:%d" if e[1] == "h" else "v:%d:%d"
		var before := key % ([int(a) - 1, int(line)] if e[1] == "h" else [int(line), int(a) - 1])
		var after := key % ([int(b), int(line)] if e[1] == "h" else [int(line), int(b)])
		if gaps.has(before):
			a += t
		if gaps.has(after):
			b -= t
	var from := Vector3(a, y, line) if e[1] == "h" else Vector3(line, y, a)
	var to := Vector3(b, y, line) if e[1] == "h" else Vector3(line, y, b)
	match kind:
		"wall":
			if e[1] == "h":  # no automatic ceiling: ceilings() cuts round the atrium
				lvl._wall_x(line, a, b, false, y)
			else:
				lvl._wall_z(line, a, b, false, y)
		"railing":
			lvl._add_railing(from, to)
		"parapet":  # at the roof's own level (Level._add_parapet wants the floor below)
			var c := (from + to) / 2.0
			var size := Vector3(absf(b - a), Level.EDGE_H, 0.2) if e[1] == "h" else Vector3(0.2, Level.EDGE_H, absf(b - a))
			lvl._box(lvl._nav, "Parapet", Vector3(c.x, y + Level.EDGE_H / 2.0, c.z), size, Level.C_WALL)
