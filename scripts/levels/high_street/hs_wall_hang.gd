class_name HSWallHang
extends RefCounted
## Where High Street's wall pieces really hang (#785-#789, #791, #792, #794).
##
## HSDressing plans a wall piece (a poster, a picture, a switch box) on its
## room's grid line. The wall there is 0.3 m thick and centred on that line, so
## the old flat stand-ins sat INSIDE it: of some two hundred wall pieces only an
## extinguisher's edge ever showed. This finds the wall's face for a planned
## piece and says how far to bring it out, or that it should not be drawn:
##
## - no wall behind it (a room's open side): a picture does not hang in the air;
## - a pilaster or a lamp of the wall kit (HSWalls, #684) where it would hang;
## - the dressing's own sconce in a room whose walls already carry the kit's lamps;
## - a tall piece of furniture standing in front of it.
##
## Visual only, as the pieces are: the plan, its counts and every collider are
## untouched. begin() reads the level once a build; offset() is then cheap.

## Off the wall's collider face: the wall kit's painted skin stands 12 mm proud of it (HSWalls), and a hair more
## so a flat back never fights the paint.
const SKIN := 0.016
## How far behind the planned line a wall may stand and still be the piece's wall (m).
const REACH := 0.6
## Along the wall, the room a piece keeps from a pilaster or a kit lamp, past its own half width (m).
const CLEAR := 0.28
## The height a piece's wall is looked for at, above its floor (m).
const EYE := 1.6
## The lowest point of each wall kind (m above the floor); DEFAULT_FOOT for the rest.
const FOOT := {"extinguisher": 0.45, "sconce": 2.04, "conduit": 3.07, "notice_board": 1.16}
const DEFAULT_FOOT := 1.1
## The wall kit's pieces a wall piece must not cross.
const KIT_PIECES: Array[String] = ["pilaster", "sconce_body"]

static var _boxes: Array[AABB] = []
## [Vector3 at, bool lamp] of the wall kit's pilasters and lamps (plan space).
static var _trim: Array = []
## [Rect2 footprint, float floor y, float top y] of the dressing's floor pieces.
static var _tall: Array = []
## [Rect2 footprint, float floor y] of the dressing's own wall pieces under a name plate's height.
static var _hung: Array = []
## "k:room" -> whether the wall kit hangs lamps in it.
static var _lit: Dictionary = {}


## Reads what offset() needs from `lvl` (during the build, after the walls) and the dressing's plan.
static func begin(lvl: Level, placed: Array[Dictionary], kit_plan: Array) -> void:
	_boxes = Arch.wall_boxes(lvl, 0.0, true)
	_trim = []
	_tall = []
	_hung = []
	_lit = {}
	for piece: Dictionary in kit_plan:
		if piece.get("piece", "") in KIT_PIECES:
			_trim.append([(piece.xf as Transform3D).origin, piece.piece == "sconce_body"])
	for row: Dictionary in placed:
		if not row.get("decor", false) and row.has("fp"):
			_tall.append([row.fp, float(row.y), float(row.y) + HSDressing._size(row.kind).y])
		elif row.has("fp") and row.kind != "conduit":  # (a conduit runs over a plate's head)
			_hung.append([row.fp, float(row.y)])
	# The security room's camera panel (HSPopulation, built after the dressing) hangs on its wall: nothing behind it.
	var panel := HSPopulation.PANEL_AT
	_tall.append([Rect2(panel.x - 0.75, panel.z - 0.3, 1.5, 0.6), Storey.y(Storey.of(panel.y)), panel.y + 0.45])


## How far along its facing a planned wall piece moves to sit on its wall's face (m; negative: the wall
## stands behind the line). NAN: do not draw it.
static func offset(row: Dictionary) -> float:
	var yaw := deg_to_rad(float(row.yaw))
	var d := Vector2(sin(yaw), cos(yaw))  # into the room
	var at: Vector2 = row.at
	var kind: String = row.kind
	var half := HSDressing._size(kind).x / 2.0
	var along := Vector2(d.y, -d.x)
	var foot := float(row.y) + float(FOOT.get(kind, DEFAULT_FOOT))
	for t: Array in _trim:
		var p: Vector3 = t[0]
		if p.y < float(row.y) - 0.5 or p.y > float(row.y) + Level.WALL_H or (t[1] and kind == "conduit"):
			continue
		var rel := Vector2(p.x, p.z) - at
		if absf(rel.dot(d)) < 0.5 and absf(rel.dot(along)) < half + CLEAR:
			return NAN
	if kind == "sconce" and _kit_lit(row):
		return NAN
	var mine: Rect2 = (row.fp as Rect2).grow(0.2)
	for t: Array in _tall:
		if absf(float(t[1]) - float(row.y)) < 0.5 and float(t[2]) > foot + 0.05 and mine.intersects(t[0]):
			return NAN
	var face := _face(Vector3(at.x, float(row.y) + EYE, at.y), d)
	return NAN if is_nan(face) else face + SKIN


## Whether one of the wall kit's pilasters or lamps stands within `half` m (on the flat) of wall point `at`
## on the storey whose floor is `floor_y`. With `side` (the wall's normal into the room), only those on that
## side of the wall's line: the next room's lamps hang on the wall's other face. After begin().
static func trim_at(at: Vector2, floor_y: float, half: float, side := Vector2.ZERO) -> bool:
	for t: Array in _trim:
		var p: Vector3 = t[0]
		var rel := Vector2(p.x, p.z) - at
		if p.y >= floor_y - 0.5 and p.y <= floor_y + Level.WALL_H and rel.length() < half and rel.dot(side) >= 0.0:
			return true
	return false


## Whether one of the dressing's own wall pieces (a switch box, a poster) hangs within `half` m of wall point
## `at` on the storey whose floor is `floor_y`. After begin().
static func hung_at(at: Vector2, floor_y: float, half: float) -> bool:
	var mine := Rect2(at - Vector2.ONE * half, Vector2.ONE * half * 2.0)
	for h: Array in _hung:
		if absf(float(h[1]) - floor_y) < 0.5 and mine.intersects(h[0]):
			return true
	return false


## Whether the wall kit hangs lamps in the row's room.
static func _kit_lit(row: Dictionary) -> bool:
	var key := "%d:%s" % [row.k, row.room]
	if _lit.has(key):
		return _lit[key]
	var lit := false
	var room: Dictionary = HSRooms.room(row.room)
	for t: Array in _trim:
		var p: Vector3 = t[0]
		if not t[1] or p.y < float(row.y) - 0.5 or p.y > float(row.y) + Level.WALL_H:
			continue
		for r: Rect2 in room.get("rects", []):
			if r.grow(0.4).has_point(Vector2(p.x, p.z)):
				lit = true
	_lit[key] = lit
	return lit


## The wall's face along `d` from `p` (m from p, signed), looking from the line back REACH. NAN: no wall.
static func _face(p: Vector3, d: Vector2) -> float:
	var steps := 5
	for i in steps:
		var back := REACH * i / (steps - 1.0)
		var q := p - Vector3(d.x, 0.0, d.y) * back
		var best := NAN
		for box: AABB in _boxes:
			if not box.grow(0.02).has_point(q):
				continue
			var f: float
			if absf(d.x) > 0.5:
				f = (box.end.x - p.x) if d.x > 0.0 else (p.x - box.position.x)
			else:
				f = (box.end.z - p.z) if d.y > 0.0 else (p.z - box.position.z)
			if f <= REACH and (is_nan(best) or f > best):
				best = f
		if not is_nan(best):
			return best
	return NAN
