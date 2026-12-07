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
## A wide flight's keep-clear reaches this far past its sides (m): its opening's railing and a hand's room.
const STAIR_SIDE := 0.6
## Keep-clear around an interactable (its reach, GBPolishRooms.REACH plus a half metre).
const REACH := 1.6
## A cabinet's back off its wall's line (m): the wall is centred on the room's line, so half its thickness,
## and a hair for its painted skin. (At 0.05 every cabinet stood 0.1 m inside its wall.)
const WALL_GAP := Level.WALL_T / 2.0 + 0.03
## The gap a cabinet's spot is still chosen with (the old one), so the clip fix moves each cabinet 0.13 m out
## of its wall and no room's layout changes: the room it needs is looked for first, then it steps out.
const FIT_GAP := 0.05
## The grid pitch for island candidates (m) and the most fillers a room takes.
const PITCH := 2.0
const MAX_FILLERS := 8
## A stair's sign hangs this far outside its flight's side and beyond its ends (m).
const SIGN_SIDE := 0.3
## Flights whose signs hang another way: the fire escape runs along the building's wall, 0.3 m outside its
## side is that wall's middle (the sign was buried in it, and its head's post stood in the roof's gap).
const SIGN_SIDES := {"FireEscape": 0.0}
## A flight whose head's sign stands somewhere of its own (plan x, z): the fire escape's, on the roof beside
## the parapet's gap and not in it.
const SIGN_HEADS := {"FireEscape": Vector2(21.5, -18.5)}
const SIGN_END := 0.6
## The sign's board height above its floor (m, eye level).
const SIGN_HEIGHT := 1.9
## Two stair signs planned closer than this share a post (m), one board this far above or below the other.
const SIGN_SHARE := 0.9
const SIGN_STACK := 0.46
## A room name plate's height above its floor (m).
const PLATE_HEIGHT := 2.42
## How far from a wall's middle a plate may hang when a lamp of the wall kit has the middle (m, in turn).
const PLATE_SLIDES: Array[float] = [0.0, 0.6, -0.6, 1.2, -1.2, 1.8, -1.8, 2.4, -2.4, 3.0, -3.0]
## The kit: one mesh per kind and palette key, named kit__<kind>__<key>.
const KIT := "res://assets/models/high_street/hs_dressing_kit.glb"
## The upholstery accent the Grand Bank furniture kinds take here (the Branch Office's green).
const ACCENT := "green"
## The room props kit (tools/blender/build_hs_room_props.py, #619's density pass):
## the bigger pieces the rooms are dressed with. Size: the placement footprint
## (x along, height, depth); solid: a collider.
const PROPS_KIT := "res://assets/models/high_street/hs_room_props.glb"
const PROPS := {
	"records_shelf": {"size": Vector3(1.2, 2.3, 0.4), "solid": true},
	"desk_drawers": {"size": Vector3(1.6, 0.78, 0.8), "solid": true},
	"filing_cabinet": {"size": Vector3(0.5, 1.3, 0.6), "solid": true},
	"plant_fern": {"size": Vector3(0.6, 1.4, 0.6), "solid": true},
	"notice_board": {"size": Vector3(1.2, 1.0, 0.06), "solid": false},
}
## Props put in a room before the Grand Bank's list (the room's use, not the GB's room).
## (The ten rooms HSRoomLayouts places by hand take neither this nor the Grand Bank's lists, #855.)
const PROPS_IN := {
	"ARC": ["records_shelf", "records_shelf", "records_shelf"], "CNT": ["records_shelf", "filing_cabinet"],
	"LNG": ["plant_fern"], "DEP": ["plant_fern", "desk_drawers"], "BRK": ["plant_fern"],
}
## Props that belong against a wall, their backs to it and facing the room (a shelf or a cabinet standing
## in the middle of a floor shows its back): placed as the cabinets are, or as an island where no wall has room.
const PROPS_WALL := ["records_shelf", "filing_cabinet"]
## The wall props tall enough to hide a room's name plate (PLATE_HEIGHT, the middle of a wall): never under one.
const PROPS_TALL := ["records_shelf"]
## Props that belong in a corner (a potted fern in the middle of a floor is in the way): a corner first, else an island.
const PROPS_CORNER := ["plant_fern"]
## The notice board goes on the walls of the offices and back rooms.
const BOARD_ROOMS := ["REC", "CSH", "MGR", "MTG", "SEC", "LOA", "CNT", "BOI"]
## Stair signs' type size (the old 32 was too small to read on the stairs).
const STAIR_FONT := 54
## Room name plates' type size.
const PLATE_FONT := 40
## The stair the hall keeps (#618): no sign from this module.
const HALL_STAIR := "GrandStair"
## High Street room code -> [the Grand Bank room whose islands and cabinets it
## takes (GBPolishRooms), its mood (GBPolishRooms.FILLER / MOOD_ISLANDS)]. Rooms
## not listed (the hall, the teller line, corridors, stair rooms, the vault and
## its approaches, the roof, outdoors) stay bare.
const ROOMS := {
	"CAF": ["CAF", "public"], "LOA": ["LOA", "public"], "LOK": ["MAI", "service"],
	"BRK": ["BRK", "service"], "CSH": ["CSH", "office"], "REC": ["ARC", "archive"], "MGR": ["MGR", "exec"],
	"MTG": ["CTL", "office"], "SEC": ["SRV", "office"], "CNT1": ["CAN", "service"], "LNG": ["LNG", "exec"],
	"ARC": ["ARC", "archive"], "CNT": ["CNT", "archive"],  # the deposit hall is HSDepositHall's (#836)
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
## kit holds both, so every dressed piece is Blender-built), and the room props
## kit's (PROPS, when its file is in the build).
static func kind_ok(kind: String) -> bool:
	if PROPS.has(kind):
		return uses_props()
	return GBPolishKit.KINDS.has(kind) or GBFurniture.KINDS.has(kind)


## Whether the room props kit (PROPS) is in the build.
static func uses_props() -> bool:
	return ResourceLoader.exists(PROPS_KIT)


## A kind's box size (its footprint's height and depth, unturned).
static func _size(kind: String) -> Vector3:
	if PROPS.has(kind):
		return PROPS[kind].size
	return GBPolishKit.KINDS[kind].size if GBPolishKit.KINDS.has(kind) else GBFurniture.KINDS[kind].size


## A kind's footprint turned by `yaw` degrees (GBPolishKit's, GBFurniture's or the props').
static func _footprint(kind: String, yaw: float) -> Vector3:
	if PROPS.has(kind):
		var s: Vector3 = PROPS[kind].size
		return Vector3(s.z, s.y, s.x) if absi(roundi(yaw / 90.0)) % 2 == 1 else s
	return GBPolishKit.footprint(kind, yaw) if GBPolishKit.KINDS.has(kind) else GBFurniture.footprint(kind, yaw)


## Whether a kind is a solid (it gets a collider): floor pieces yes, wall pieces no.
static func _solid(kind: String) -> bool:
	if PROPS.has(kind):
		return PROPS[kind].solid
	if GBPolishKit.KINDS.has(kind):
		return GBPolishKit.KINDS[kind].get("solid", false)
	return GBFurniture.KINDS[kind].get("solid", false)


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
		if HSRoomLayouts.has(code):  # #855: the room's own layout, placed by hand, instead of the grid's islands
			for row: Dictionary in HSRoomLayouts.rows(code):
				if not kind_ok(row.kind):
					continue
				if _solid(row.kind):
					taken.append(row.fp)
				out.append(row)
			# Its wall pieces slide to where its tall pieces leave the wall bare; its own notice boards (HSRoomLayouts).
			var tall: Array = []
			for row: Dictionary in out:
				if row.room == code:  # (its own notice boards: as tall as the wall, nothing hangs on them)
					tall.append([row.fp, Level.WALL_H if row.get("decor", false) else height(row) + float(row.y) - Storey.y(k)])
			out.append_array(_wall_pieces(code, k, rects, _wall_kinds(code, mood).filter(func(w: String) -> bool:
				return w != "notice_board"), keeps, tall))
			solids[k] = taken
			continue
		var islands: Array = PROPS_IN.get(code, []).duplicate()
		islands.append_array(GBPolishRooms.ROOM_ISLANDS.get(gb, GBPolishRooms.MOOD_ISLANDS.get(mood, [])))
		for kind: String in islands:
			if not kind_ok(kind):
				continue
			var at := {}
			var on_wall := false
			if kind in PROPS_WALL:
				at = _fit_cabinet(kind, rects, keeps, walks, taken + _under_plates(rects) if kind in PROPS_TALL else taken)
				on_wall = not at.is_empty()
			elif kind in PROPS_CORNER:
				at = _fit_corner(kind, rects, keeps, walks, taken)
				if at.is_empty():
					at = _fit_island(kind, interior, _corner_points(interior), FILL_CLEAR, keeps, walks, taken)
			if at.is_empty():
				at = _fit_island(kind, interior, cands, CLEAR, keeps, walks, taken)
			if at.is_empty():
				continue
			taken.append(at.fp)
			at.merge({"k": k, "room": code, "wall": on_wall, "filler": false, "y": Storey.y(k)})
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
		# The mood's corner pieces in the room's corners (floor pieces, as the islands).
		var corners := _corner_points(interior)
		for kind: String in GBPolish.MOODS.get(mood, {}).get("corner", []):
			if not kind_ok(kind):
				continue
			var at := _fit_corner(kind, rects, keeps, walks, taken)
			if at.is_empty():
				at = _fit_island(kind, interior, corners, FILL_CLEAR, keeps, walks, taken)
			if at.is_empty():
				continue
			taken.append(at.fp)
			at.merge({"k": k, "room": code, "wall": false, "filler": false, "decor": false, "corner": true, "y": Storey.y(k)})
			out.append(at)
		out.append_array(_wall_pieces(code, k, rects, _wall_kinds(code, mood), keeps))
		solids[k] = taken
	return out


## The nearest point to `t` along wall `d` of rect `r` (lo..hi) where a wall piece of `kind` would show: no
## piece of `tall` ([plan rect, height]) taller than the piece's foot (HSWallHang.FOOT) within 0.2 m of it (they
## would hide it: HSWallHang). Tries every 0.25 m out to 2 m either side; NAN if none.
static func _bare_along(t: float, lo: float, hi: float, kind: String, yaw: float, r: Rect2, d: Vector2, tall: Array) -> float:
	var fp3 := _footprint(kind, yaw)
	var across_x := absf(d.x) > 0.5
	var along := fp3.z if across_x else fp3.x
	var depth := fp3.x if across_x else fp3.z
	var foot := float(HSWallHang.FOOT.get(kind, HSWallHang.DEFAULT_FOOT))
	var end := along / 2.0 + Level.WALL_T / 2.0 + 0.02
	var only: Array[Rect2] = [r]
	var plates := _under_plates(only)
	for step in 17:
		var u := t + 0.25 * ceili(step / 2.0) * (1.0 if step % 2 == 1 else -1.0)
		if u < lo + end or u > hi - end:
			continue
		var fp: Rect2
		if across_x:
			var wx := r.position.x if d.x > 0.0 else r.end.x
			fp = Rect2(wx if d.x > 0.0 else wx - depth, u - along / 2.0, depth, along)
		else:
			var wz := r.position.y if d.y > 0.0 else r.end.y
			fp = Rect2(u - along / 2.0, wz if d.y > 0.0 else wz - depth, along, depth)
		var hidden := step > 0 and plates.any(func(p: Rect2) -> bool: return p.intersects(fp))  # the room's plate
		for tp: Array in tall:
			if float(tp[1]) > foot + 0.05 and fp.grow(0.2).intersects(tp[0]):
				hidden = true
				break
		if not hidden:
			return u
	return NAN


## The mood's wall pieces along every wall (and a notice board in the offices), not solid.
static func _wall_kinds(code: String, mood: String) -> Array:
	var wall_kinds: Array = GBPolish.MOODS.get(mood, {}).get("wall", []).duplicate()
	if code in BOARD_ROOMS:
		wall_kinds.append("notice_board")
	return wall_kinds


## A placement's height (m): its kind's, times its scale (a hand-placed row may be scaled, HSRoomLayouts).
static func height(row: Dictionary) -> float:
	return _size(row.kind).y * float(row.get("scale", 1.0))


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
					c = Vector2(base.x + d.x * (depth / 2.0 + FIT_GAP), t)
				else:
					c = Vector2(t, base.y + d.y * (depth / 2.0 + FIT_GAP))
				var fp := Rect2(c.x - fp3.x / 2.0, c.y - fp3.z / 2.0, fp3.x, fp3.z)
				if not r.encloses(fp) or not _free(fp, CLEAR * 0.5, keeps, walks, taken):
					continue
				var step_out := d * (WALL_GAP - FIT_GAP)  # off the wall's face
				return {"kind": kind, "at": c + step_out, "yaw": yaw, "fp": Rect2(fp.position + step_out, fp.size)}
	return {}


## The floor under the middle of each wall of `rects`, where a room's name plate hangs (_plates).
static func _under_plates(rects: Array[Rect2]) -> Array:
	var out: Array = []
	for r in rects:
		var c := r.get_center()
		for mid: Vector2 in [Vector2(r.position.x, c.y), Vector2(r.end.x, c.y), Vector2(c.x, r.position.y), Vector2(c.x, r.end.y)]:
			out.append(Rect2(mid - Vector2.ONE * 0.7, Vector2.ONE * 1.4))
	return out


## Candidate centres for corner pieces: a little in from each interior corner.
## A corner piece's footprint off both walls past WALL_GAP (m): a fern's leaves spread past its footprint.
const CORNER_SKIN := 0.12
## A corner piece (a plant, a lamp, a bust) in a corner of the room's rects, its sides WALL_GAP off both walls,
## as a real one stands (#855: on the walk-inset corners they stood 1.4 m out, alone in the floor). {} if no
## corner is free; the caller then tries the inset corners.
static func _fit_corner(kind: String, rects: Array[Rect2], keeps: Array, walks: Array, taken: Array) -> Dictionary:
	var fp3 := _footprint(kind, 0.0)
	for r in rects:
		var inner := r.grow(-WALL_GAP - CORNER_SKIN)
		for p: Vector2 in [inner.position, Vector2(inner.end.x, inner.position.y), Vector2(inner.position.x, inner.end.y), inner.end]:
			var into := Vector2(signf(inner.get_center().x - p.x), signf(inner.get_center().y - p.y))
			var c := p + into * Vector2(fp3.x, fp3.z) / 2.0
			var fp := Rect2(c.x - fp3.x / 2.0, c.y - fp3.z / 2.0, fp3.x, fp3.z)
			if _free(fp, FILL_CLEAR, keeps, walks, taken):
				return {"kind": kind, "at": c, "yaw": 0.0, "fp": fp}
	return {}


static func _corner_points(interior: Array[Rect2]) -> Array[Vector2]:
	var out: Array[Vector2] = []
	for ir in interior:
		for p: Vector2 in [ir.position, Vector2(ir.end.x, ir.position.y), Vector2(ir.position.x, ir.end.y), ir.end]:
			out.append(p + Vector2(signf(ir.get_center().x - p.x), signf(ir.get_center().y - p.y)) * 0.5)
	return out


## Wall pieces (GBPolish's kinds for the mood, in turn) every WALL_EVERY metres
## along each wall of the room's rects, between the corners, clear of doors and
## stairs (keep). Each piece's origin is on its wall's face at the floor, turned
## to face the room. Not solid: no collider. Returns the placements.
static func _wall_pieces(code: String, k: int, rects: Array[Rect2], kinds: Array, keeps: Array, tall: Array = []) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if kinds.is_empty():
		return out
	var turn := 0
	for r in rects:
		for d: Vector2 in [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]:
			var across_x := absf(d.x) > 0.5  # the wall runs along z
			var lo := r.position.y if across_x else r.position.x
			var hi := r.end.y if across_x else r.end.x
			var length := hi - lo
			var n := floori((length - 2.0 * GBPolish.WALL_END) / GBPolish.WALL_EVERY) + 1
			var yaw := rad_to_deg(atan2(d.x, d.y))
			for i in maxi(0, n):
				var kind: String = kinds[(turn + i) % kinds.size()]
				if not kind_ok(kind):
					continue
				var t := lo + length * (i + 0.5) / maxf(1.0, float(n))
				if not tall.is_empty():  # #855: slid along to the nearest stretch of wall its room's tall pieces leave bare
					t = _bare_along(t, lo, hi, kind, yaw, r, d, tall)
					if is_nan(t):
						continue
				var fp3 := _footprint(kind, yaw)
				var along := fp3.z if across_x else fp3.x
				var depth := fp3.x if across_x else fp3.z
				var end := along / 2.0 + Level.WALL_T / 2.0 + 0.02  # its ends inside the room, not through a cross wall
				if length > 2.0 * end:
					t = clampf(t, lo + end, hi - end)
				var at: Vector2
				var fp: Rect2
				if across_x:
					var wx := r.position.x if d.x > 0.0 else r.end.x
					at = Vector2(wx, t)
					fp = Rect2(wx if d.x > 0.0 else wx - depth, t - along / 2.0, depth, along)
				else:
					var wz := r.position.y if d.y > 0.0 else r.end.y
					at = Vector2(t, wz)
					fp = Rect2(t - along / 2.0, wz if d.y > 0.0 else wz - depth, along, depth)
				if _blocked_by_keep(fp.grow(0.3), keeps):
					continue
				out.append({"kind": kind, "at": at, "yaw": yaw, "fp": fp, "k": k, "room": code, "wall": false,
					"filler": false, "decor": true, "y": Storey.y(k)})
		turn += 1
	return out


static func _blocked_by_keep(fp: Rect2, keeps: Array) -> bool:
	for kr: Rect2 in keeps:
		if fp.intersects(kr):
			return true
	return false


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
		stats.rooms[code] = {"target": target, "islands": 0, "cabinets": 0, "decor": 0}
	HSWallHang.begin(lvl, placed, lvl.walls.get("placed", []))  # the wall pieces' walls (they were planned inside them)
	for row: Dictionary in placed:
		_place(lvl, parts, row)
		_collide(lvl, bodies, row)
		var room_stats: Dictionary = stats.rooms[row.room]
		if row.wall:
			room_stats["cabinets"] = int(room_stats.cabinets) + 1
		elif row.get("decor", false):
			room_stats["decor"] = int(room_stats.decor) + 1
		else:
			room_stats["islands"] = int(room_stats.islands) + 1
		if _solid(row.kind):
			stats.solids += 1
	for area: String in parts:
		var k := int(area.get_slice(":", 0))
		for mi in Arch.emit(lvl, "Dressing", parts[area], false):  # i18n-ignore (node names)
			mi.set_meta("storey", k)
	HSArtProps.emit(lvl)
	stats.signs = _signs(lvl)
	stats.plates = _plates(lvl, keep)
	stats.wayfinding = HSWayfinding.build(lvl)  # #827: signs at the decision points, on the walls found above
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


## The keep-clear rects that are the building's own, per storey: every door's square, every stair's
## footprint (both ends) and the atrium's roof hole. Pure (HSRoomLayouts' rows are held to these, #855).
static func fixed_keep() -> Dictionary:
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
		var r := Rect2(Vector2(low.x, low.z), Vector2.ZERO).expand(Vector2(high.x, high.z)).grow(maxf(STAIR_CLEAR, float(s.w) / 2.0 + STAIR_SIDE))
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
	return out


## Keep-clear rects per storey: doors, stair footprints (both ends) and the
## interactables' reach (unmirrored, from the level's own nodes).
static func _keep(lvl: HighStreetLevel) -> Dictionary:
	var out := fixed_keep()
	# Where the people stand and turn (a guard's round point, a staff or customer's spot): nothing on it.
	for g: Dictionary in HSPopulation.GUARDS:
		for p: Variant in g.route:
			_keep_point(out, _point(p))
	for who: Dictionary in HSPopulation.STAFF + HSPopulation.CUSTOMERS:
		_keep_point(out, who.at)
	# The security room's camera panel hangs on its wall after the dressing (HSPopulation): standing room in
	# front of it, so no plant or cabinet stands between a player and the screens.
	var panel := HSPopulation.PANEL_AT
	var pk := Storey.of(panel.y)
	if not out.has(pk):
		out[pk] = []
	out[pk].append(Rect2(panel.x - 0.9, panel.z - 0.3, 1.8, 1.6))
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
	if row.get("decor", false):  # a wall piece: out to its wall's face, or not drawn (HSWallHang)
		var out := HSWallHang.offset(row)
		if is_nan(out):
			return
		origin += Vector3(sin(yaw), 0.0, cos(yaw)) * out
	var turn_b := Basis(Vector3.UP, -yaw if lvl.mirrored else yaw)
	var xf := Transform3D(turn_b.scaled(Vector3.ONE * float(row.get("scale", 1.0))), lvl._m(origin))
	if HSArtProps.has(row.kind):  # the painted public-room props (#707): their own kit, same place and collider
		HSArtProps.place(area, row.kind, xf, lvl.mirrored)
		return
	var turn := Transform3D(turn_b, Vector3.ZERO)
	var local := _local(row.kind, lvl.mirrored)
	var noted := PackedVector3Array()  # for the clip audit (tools/hs_clip_audit.gd)
	for mat: String in local:
		var b := Arch.part(lvl, parts[area], _material(row.kind, mat))
		b.verts.append_array(xf * (local[mat][0] as PackedVector3Array))
		b.norms.append_array(turn * (local[mat][1] as PackedVector3Array))
		if HSArtProps.audit != null:
			noted.append_array(xf * (local[mat][0] as PackedVector3Array))
	if HSArtProps.audit != null:
		(HSArtProps.audit as Array).append({"kind": row.kind, "area": area, "tris": noted})


## One box collider per placed piece, under the navmesh (guards path round it).
static func _collide(lvl: HighStreetLevel, bodies: Dictionary, row: Dictionary) -> void:
	if not _solid(row.kind):
		return  # a wall piece or a board: no collider
	var key := "%d%s" % [row.k, row.room]
	if not bodies.has(key):
		var body := StaticBody3D.new()
		body.name = "Dressing%s" % key.replace("-", "B")
		body.set_meta("no_paint", true)  # not a wall (Arch.wall_boxes)
		lvl._nav.add_child(body, true)
		bodies[key] = body
	var fp: Rect2 = row.fp
	var h := height(row)
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = Vector3(fp.size.x, h, fp.size.y)
	cs.shape = sh
	cs.position = lvl._m(Vector3(fp.get_center().x, row.y + h / 2.0, fp.get_center().y))
	(bodies[key] as StaticBody3D).add_child(cs)


## The room props' palette (the Blender colours of build_hs_room_props.py): the
## props take their own materials, not the Grand Bank's.
## Each key: [colour, roughness, metallic, emission (0 = none; a lit screen or bulb)]. The
## same keys and numbers as PALETTE in build_hs_room_props.py: change both together.
const PROPS_PALETTE := {
	"wood": [Color(0.66, 0.34, 0.14), 0.45, 0.0, 0.0], "wood_dark": [Color(0.36, 0.16, 0.07), 0.5, 0.0, 0.0],
	"steel": [Color(0.62, 0.66, 0.70), 0.35, 0.8, 0.0], "brass": [Color(0.92, 0.62, 0.14), 0.25, 0.9, 0.0],
	"teal": [Color(0.04, 0.58, 0.55), 0.45, 0.0, 0.0],
	"box_buff": [Color(0.93, 0.76, 0.42), 0.8, 0.0, 0.0], "box_red": [Color(0.86, 0.14, 0.09), 0.7, 0.0, 0.0],
	"box_blue": [Color(0.08, 0.30, 0.88), 0.7, 0.0, 0.0], "box_green": [Color(0.12, 0.70, 0.24), 0.7, 0.0, 0.0],
	"paper": [Color(0.98, 0.97, 0.90), 0.9, 0.0, 0.0], "ink": [Color(0.10, 0.14, 0.46), 0.9, 0.0, 0.0],
	"screen_frame": [Color(0.05, 0.05, 0.06), 0.3, 0.0, 0.0], "glow": [Color(0.35, 0.95, 1.0), 0.2, 0.0, 6.0],
	"lamp_shade": [Color(1.0, 0.50, 0.12), 0.6, 0.0, 0.0], "glow_warm": [Color(1.0, 0.85, 0.45), 0.2, 0.0, 8.0],
	"key": [Color(0.92, 0.92, 0.94), 0.4, 0.0, 0.0], "pot": [Color(0.90, 0.38, 0.18), 0.5, 0.0, 0.0],
	"soil": [Color(0.20, 0.12, 0.06), 0.95, 0.0, 0.0], "leaf": [Color(0.05, 0.64, 0.22), 0.5, 0.0, 0.0],
	"leaf_dark": [Color(0.02, 0.40, 0.14), 0.5, 0.0, 0.0], "cork": [Color(0.78, 0.56, 0.30), 0.9, 0.0, 0.0],
	"pin_red": [Color(0.95, 0.10, 0.10), 0.4, 0.0, 0.0], "pin_blue": [Color(0.10, 0.40, 1.00), 0.4, 0.0, 0.0],
}


## The material of palette key `mat` on a piece of `kind` (a props piece: PROPS_PALETTE).
static func _material(kind: String, mat: String) -> Material:
	if PROPS.has(kind):
		var p: Array = PROPS_PALETTE[mat]
		return Arch.mat(p[0], p[1], p[2], p[3])
	return GBPolishKit.material(mat)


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
	for path: String in [KIT, PROPS_KIT]:
		if ResourceLoader.exists(path):
			_read_file(path)


## Reads one kit file's triangles into _kit (kit__<kind>__<key> meshes).
static func _read_file(path: String) -> void:
	var root: Node = (load(path) as PackedScene).instantiate()
	for mi: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		var bits := mi.name.split("__")
		if bits.size() != 3 or not (bits[0] in ["kit", "prop"]) or mi.mesh == null:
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
## where that flight really comes out (stair_sign). Returns the number of signs.
static func _signs(lvl: HighStreetLevel) -> int:
	var n := 0
	var spots: Array[Vector3] = []
	for s: Dictionary in HSLinks.STAIRS:
		var id: String = s.id
		if id == HALL_STAIR:
			continue
		var low: Vector3 = s.low
		var high: Vector3 = s.high
		var run := Vector3(high.x - low.x, 0.0, high.z - low.z).normalized()
		var side := Vector3(-run.z, 0.0, run.x) * (float(s.w) / 2.0 + float(SIGN_SIDES.get(id, SIGN_SIDE)))
		var kl := Storey.of(low.y)
		var kh := Storey.of(high.y)
		var foot := Vector3(low.x, Storey.y(kl) + SIGN_HEIGHT, low.z) - run * SIGN_END + side
		var head := Vector3(high.x, Storey.y(kh) + SIGN_HEIGHT, high.z) + run * SIGN_END + side
		foot = _sign_spot(spots, foot, true)
		if SIGN_HEADS.has(id):
			head = Vector3(SIGN_HEADS[id].x, head.y, SIGN_HEADS[id].y)
		head = _sign_spot(spots, head, false)
		WorldSign.on_wall(lvl, "Sign%sFoot" % id, stair_sign(id, true), lvl._m(foot), Storey.y(kl), 1.2, STAIR_FONT)
		WorldSign.on_wall(lvl, "Sign%sHead" % id, stair_sign(id, false), lvl._m(head), Storey.y(kh), 1.2, STAIR_FONT)
		n += 2
	return n


## What flight `id`'s sign says at its foot (`up`) or its head: the storey and the room it comes out in
## (#827: every sign used to give the storey's name, so the fire escape's top said the hall, not the yard).
## One line each: a landing's two boards share a post SIGN_STACK apart. Translated; "" for no such flight.
static func stair_sign(id: String, up: bool) -> String:
	match id:
		"StaffStairB2":
			return I18n.t("UP TO B1  CASH SERVICES") if up else I18n.t("DOWN TO B2  VAULT LOBBY")
		"StaffStairB1":
			return I18n.t("UP TO G  LOADING DOCK") if up else I18n.t("DOWN TO B1  CASH SERVICES")
		"StaffStairG":
			return I18n.t("UP TO 01  OFFICES") if up else I18n.t("DOWN TO G  LOADING DOCK")
		"StaffStair1":
			return I18n.t("UP TO THE ROOF") if up else I18n.t("DOWN TO 01  OFFICES")
		"VaultStairG":
			return I18n.t("UP TO G  ANTECHAMBER") if up else I18n.t("DOWN TO B1  CHECKPOINT")
		"VaultStairB1":
			return I18n.t("UP TO B1  CHECKPOINT") if up else I18n.t("DOWN TO B2  THE VAULT")
		"DepositStair":
			return I18n.t("UP TO G  LOANS") if up else I18n.t("DOWN TO B1  DEPOSIT HALL")
		"FireEscape":
			return I18n.t("UP TO THE ROOF") if up else I18n.t("DOWN TO THE YARD")
	return ""


## Where a stair sign planned at `at` goes. A switchback's landing gets two signs within a hand of each other
## (the flight below's head, the flight above's foot): the second shares the first's spot, so they are one
## post with two boards, the way up over the way down, instead of two boards through each other.
static func _sign_spot(spots: Array[Vector3], at: Vector3, up: bool) -> Vector3:
	for other: Vector3 in spots:
		if absf(other.y - at.y) < 1.0 and Vector2(other.x - at.x, other.z - at.z).length() < SIGN_SHARE:
			return Vector3(other.x, other.y + (SIGN_STACK if up else -SIGN_STACK), other.z)
	spots.append(at)
	return at


## One name plate per dressed room, on the first wall of its first rect that has
## no door or stair by it (WorldSign on the wall, the room's name). Returns the count.
static func _plates(lvl: HighStreetLevel, keep: Dictionary) -> int:
	var n := 0
	for code: String in ROOMS:
		var room: Dictionary = HSRooms.room(code)
		if room.is_empty() or _plate_text(code) == "":
			continue
		var k := int(room.k)
		var keeps: Array = keep.get(k, [])
		var r := _plate_rect(room.rects, keeps)
		var fallback: Array = []
		var done := false
		for spot: Array in _plate_spots(r):
			var d: Vector2 = spot[0]
			var mid: Vector2 = spot[1]
			var at := mid + d * 0.05
			if _blocked_by_keep(Rect2(mid - Vector2.ONE * 0.6, Vector2.ONE * 1.2), keeps):
				continue
			if HSWallHang.trim_at(mid, Storey.y(k), 0.6, d) or (spot[2] and HSWallHang.hung_at(mid, Storey.y(k), 0.75)):
				continue  # a lamp or a pilaster of the wall kit stands where the plate would hang (or, off the middle, a wall piece)
			# Flat on this wall's face, facing the room. It used to look for the nearest collider from a point
			# inside the wall, and where two wall boxes met it found the joint: a plate edge-on to the room.
			var face := HSWallHang._face(Vector3(mid.x, Storey.y(k) + PLATE_HEIGHT, mid.y), d)
			if is_nan(face):
				if fallback.is_empty():
					fallback = [at]
				continue
			var on := mid + d * (face + HSWallHang.SKIN)
			var yaw := atan2(d.x, d.y)
			WorldSign.flat(lvl, "Plate_%s" % code, _plate_text(code), lvl._m(Vector3(on.x, Storey.y(k) + PLATE_HEIGHT, on.y)),
				-yaw if lvl.mirrored else yaw, PLATE_FONT)
			n += 1
			done = true
			break
		if not done and not fallback.is_empty():  # no wall on a free side (an open room): the old way, a post if need be
			var spot: Vector2 = fallback[0]
			WorldSign.on_wall(lvl, "Plate_%s" % code, _plate_text(code), lvl._m(Vector3(spot.x, Storey.y(k) + PLATE_HEIGHT, spot.y)),
				Storey.y(k), 1.2, PLATE_FONT)
			n += 1
	return n


## Where a room's plate may hang on rect `r`'s walls, in turn ([the wall's inward normal, the spot on its
## line, whether it is off the wall's middle]): each wall's middle first, then a step or two along a wall, clear of the wall kit's lamps.
static func _plate_spots(r: Rect2) -> Array:
	var out: Array = []
	for slide: float in PLATE_SLIDES:
		for d: Vector2 in [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]:
			var along := absf(d.x) > 0.5
			if absf(slide) > (r.size.y if along else r.size.x) / 2.0 - 0.9:
				continue  # past the wall's end
			if along:
				out.append([d, Vector2(r.position.x if d.x > 0.0 else r.end.x, r.get_center().y + slide), slide != 0.0])
			else:
				out.append([d, Vector2(r.get_center().x + slide, r.position.y if d.y > 0.0 else r.end.y), slide != 0.0])
	return out


## The first of the room's rects with a wall free of doors and stairs (else its first rect).
static func _plate_rect(rects: Array, keeps: Array) -> Rect2:
	for r: Rect2 in rects:
		for d: Vector2 in [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]:
			var wall_mid := Vector2(r.position.x if d.x > 0.0 else r.end.x, r.get_center().y) if absf(d.x) > 0.5 \
				else Vector2(r.get_center().x, r.position.y if d.y > 0.0 else r.end.y)
			if not _blocked_by_keep(Rect2(wall_mid - Vector2.ONE * 0.6, Vector2.ONE * 1.2), keeps):
				return r
	return rects[0]


## A dressed room's name on its plate (the translated strings are literals, for the extractor).
static func _plate_text(code: String) -> String:
	match code:
		"CAF": return I18n.t("Café")
		"LOA": return I18n.t("Loans")
		"LOK": return I18n.t("Staff lockers")
		"BRK": return I18n.t("Break room")
		"CSH": return I18n.t("Cash office")
		"REC": return I18n.t("Records")
		"MGR": return I18n.t("Manager's office")
		"MTG": return I18n.t("Meeting room")
		"SEC": return I18n.t("Security room")
		"CNT1": return I18n.t("Staff canteen")
		"LNG": return I18n.t("Executive lounge")
		"DEP": return I18n.t("Deposit hall")
		"ARC": return I18n.t("Archive")
		"CNT": return I18n.t("Counting room")
		"BOI": return I18n.t("Boiler room")
		"PLT": return I18n.t("Plant room")
	return ""
