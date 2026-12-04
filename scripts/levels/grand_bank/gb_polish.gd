class_name GBPolish
extends RefCounted
## The Grand Bank's polish pass (owner, 2026-12-02: "No limits are needed, build
## it as grand as you'd like"; "Polish what you've already built"). Stage 5's
## rooms had their furniture but bare walls and ceilings: this dresses every
## room of every district but the vault level's (D12, stage 6's), from the room
## table, so a new room is dressed too:
## - **light fittings** on every ceiling, in the district's mood (MOODS): brass
##   pendants and lanterns where the public and the directors go, fluorescent
##   troffers in the back offices, caged bulkheads below ground, with a few
##   shadowless lights each (lights: hidden with their district, GBDistricts);
## - **wall dressing** along every stretch of real wall (doorways stay clear):
##   pictures and sconces, notices, charts and fire extinguishers, conduit and
##   switch boxes, and a radiator under every window and along outer walls;
## - **rugs** in the public and executive rooms;
## - the **curved and angled walls** the same way (GBCurvedWalls, #431);
## - **corner clutter**: a solid piece in each free corner (a palm, a coat
##   stand, a water cooler, archive boxes, a tool chest...), each a box collider
##   in a body per district and storey under the navmesh region (#432: guards
##   path round them, like stage 5's furniture; they used to brush them). Every corner piece keeps clear of
##   every door, way in, layer answer, patrol, person, stair and spawn
##   (clutter_rows() filters by the same rules test_grand_bank_dressing.gd
##   checks), and of every other visual already built there.
## Visual pieces batch per district (no node each, no shadow indoors). Every
## point is unmirrored and goes through Level._m() or Arch.Buf's mirror.

## The district moods: fitting kind, spacing (m), light colour, energy, range,
## the wall dressing's kinds (in turn along each wall), and the corner pieces.
const MOODS := {
	"public": {"fit": "pendant", "every": 4.0, "light": Color(1.0, 0.82, 0.58), "energy": 1.1, "range": 5.0,
		"wall": ["picture", "sconce", "picture_tall", "sconce"], "corner": ["plant_tall", "umbrella_stand", "plant_tall", "bust"]},
	"exec": {"fit": "lantern", "every": 4.5, "light": Color(1.0, 0.81, 0.62), "energy": 1.06, "range": 5.2,
		"wall": ["picture_tall", "sconce", "picture", "sconce"], "corner": ["plant_tall", "floor_lamp", "bust", "plant_tall"]},
	"office": {"fit": "troffer", "every": 3.2, "light": Color(0.88, 0.95, 1.0), "energy": 1.0, "range": 5.0,
		"wall": ["poster", "chart", "extinguisher", "poster", "hooks"], "corner": ["plant_tall", "water_cooler", "coat_stand", "box_stack", "photocopier"]},
	"service": {"fit": "strip", "every": 3.6, "light": Color(0.9, 0.95, 0.92), "energy": 0.9, "range": 5.0,
		"wall": ["switch_box", "poster", "extinguisher", "conduit"], "corner": ["box_stack", "drum", "tool_chest", "box_stack"]},
	"archive": {"fit": "bulkhead", "every": 4.0, "light": Color(1.0, 0.7, 0.4), "energy": 1.0, "range": 5.0,
		"wall": ["poster", "extinguisher", "switch_box"], "corner": ["box_stack", "safe_box", "box_stack"]},
	"plant": {"fit": "bulkhead", "every": 4.0, "light": Color(0.68, 0.85, 0.95), "energy": 0.92, "range": 5.0,
		"wall": ["conduit", "switch_box", "extinguisher", "conduit"], "corner": ["drum", "tool_chest", "drum"]},
	"works": {"fit": "bulkhead", "every": 4.0, "light": Color(1.0, 0.9, 0.7), "energy": 1.0, "range": 5.0,
		"wall": ["poster", "switch_box"], "corner": ["drum", "box_stack", "tool_chest"]},
}
## Mood by district, then by room where a room differs from its district.
const DISTRICT_MOOD := {"D2": "public", "D3": "public", "D4": "service", "D5": "office", "D6": "office",
	"D7": "office", "D8": "office", "D9": "exec", "D11": "archive", "D13": "plant"}
const ROOM_MOOD := {"SDR": "public", "SDH": "public", "PVT": "exec", "MGR": "exec", "PST": "exec",
	"REN": "works", "COR": "service", "WCO": "service", "ECO": "service", "BAY": "service", "PLS": "service",
	"MAI": "service", "CAN": "office", "LAU": "service", "STR": "service", "CLD": "plant", "TSH": "plant",
	"CEL": "archive", "COI": "archive", "CNT": "office", "RDG": "archive", "SRV": "service"}
## Functional wall props in the rooms where players can identify them.
const ROOM_WALLS := {
	"SEC": ["key_rack", "poster", "extinguisher"],
	"MAI": ["dispatch_board", "switch_box", "extinguisher"],
	"TUB": ["dispatch_board", "chart", "switch_box"],
	"CNT": ["dispatch_board", "chart", "extinguisher"],
	"PLT": ["pressure_manifold", "conduit", "switch_box"],
	"PMP": ["pressure_manifold", "switch_box", "extinguisher"],
	"LAU": ["pressure_manifold", "hooks", "poster"],
}
## Rooms left alone: the hall and the teller line (GBGrandHall dresses them),
## stairwells, shafts, the toilets and closets, and the vault level's D12 (stage 6).
const SKIP: Array[String] = ["HAL", "TLR", "STA", "STB", "CHU", "HST", "RIS", "LFT", "PIT", "JAN", "WC", "NPS", "STO", "CLK"]
const SKIP_DISTRICTS: Array[String] = ["D1", "D10", "D12", "D14"]
## Rooms that get a rug in their biggest rect's middle.
const RUG_ROOMS: Array[String] = ["CAF", "LOA", "SDR", "PVT", "MGR", "BRD", "PRS", "LNG", "SCY", "VPO", "DIN", "SDH", "RDG", "PAV"]

## Wall dressing: how far apart (m) along a wall, and how far from a run's end.
const WALL_EVERY := 3.2
const WALL_END := 0.6
## Radiators along outer walls (m apart).
const RADIATOR_EVERY := 4.5
## A rect side shorter than this gets no corner pieces (#432): the navmesh keeps
## an agent's radius (0.5 m) off a piece and off the far wall, so in a 2 m
## alcove a 0.6 m palm left guards no way past, and a nook behind it that
## players could reach and guards couldn't.
const CORNER_MIN_SIDE := 3.0
## How far a corner piece stands off each wall (m).
const CORNER_GAP := 0.08
## The clearances a solid keeps (test_grand_bank_dressing.gd's rules).
const SWEEP_CLEAR := ApproachCheck.RADIUS + 0.12
const GUARD_CLEAR := 0.9
const LEG_CLEAR := 0.55
const PERSON_CLEAR := 0.7
const DOOR_APRON := 1.2
const DOOR_SIDE := 0.3
const STAIR_CLEAR := 1.6
## Name prefix of the corner pieces' collider bodies.
const BODY := "PolishClutter"  # i18n-ignore (node names)

static var last_ms := 0.0
static var last_counts := {}
## The last build's taken boxes (diagnostics).
static var last_taken: Taken


static func build(lvl: GrandBankLevel) -> void:
	var t0 := Time.get_ticks_usec()
	_walls_of = 0
	_live = _live_points(lvl)
	var taken := _taken_boxes(lvl)
	last_taken = taken
	var runs := wall_runs(lvl)
	var t1 := Time.get_ticks_usec()
	var areas := {}
	var corners := _corners(lvl, areas, clutter_rows(runs, taken))
	var islands := GBPolishRooms.build(lvl, areas, runs, taken)
	var t2 := Time.get_ticks_usec()
	var fits := _fittings(lvl, areas, taken)
	var walls := _wall_dressing(lvl, areas, runs, taken)
	var curved := GBCurvedWalls.build(lvl, areas, taken)  # #431: the curved and angled walls, the same way
	var rugs := _rugs(lvl, areas)
	var t3 := Time.get_ticks_usec()
	GBGrandHall.build(lvl, taken)
	GBStreet.build(lvl)
	var t4 := Time.get_ticks_usec()
	for area: String in areas:
		for mi in Arch.emit(lvl, "Polish", areas[area], false):  # i18n-ignore (node names)
			mi.set_meta("storey", int(area.get_slice(":", 0)))
	last_counts = {"fittings": fits[0], "lights": fits[1], "wall": walls, "curved": curved, "rugs": rugs, "corners": corners, "islands": islands,
		"ms": [(t1 - t0) / 1000.0, (t2 - t1) / 1000.0, (t3 - t2) / 1000.0, (t4 - t3) / 1000.0]}
	last_ms = (Time.get_ticks_usec() - t0) / 1000.0


## The mood of room `room` (a GrandBankRooms room), or "" to leave it alone. Pure.
static func mood_of(room: Dictionary) -> String:
	if room.kind != GrandBankRooms.ROOM or room.code in SKIP or room.district in SKIP_DISTRICTS:
		return ""
	return ROOM_MOOD.get(room.code, DISTRICT_MOOD.get(room.district, ""))


## Adds `kind`'s pieces at unmirrored `origin` turned by `yaw` (radians) into
## its area's parts (the district on storey `k`).
static func place(lvl: Level, areas: Dictionary, k: int, district: String, kind: String, origin: Vector3, yaw: float, variant := 0) -> void:
	var area := "%d:%s" % [k, district]
	if not areas.has(area):
		areas[area] = {}
	var xf := Transform3D(Basis(Vector3.UP, -yaw if lvl.mirrored else yaw), lvl._m(origin))
	var turn := Transform3D(xf.basis, Vector3.ZERO)
	# The kit's own kinds, or stage 5's furniture (GBFurniture) in the district's accent.
	var own := GBPolishKit.KINDS.has(kind)
	var local := GBPolishKit.local_mesh(kind, variant, lvl.mirrored) if own \
		else GBFurniture.local_mesh(kind, GBFurniture.ACCENT.get(district, "blue"), lvl.mirrored)
	for mat: String in local:
		var b := Arch.part(lvl, areas[area], GBPolishKit.material(mat) if own else GBFurniture.material(mat))
		b.verts.append_array(xf * (local[mat][0] as PackedVector3Array))
		b.norms.append_array(turn * (local[mat][1] as PackedVector3Array))


# --- Light fittings and lights ----------------------------------------------------------------

## Fittings on a grid over every dressed room's rects, clear of the holes in the
## slab above; one light per fitting group (about every 8 m). Returns [fittings, lights].
static func _fittings(lvl: GrandBankLevel, areas: Dictionary, taken: Taken) -> Array:
	var fits := 0
	var lights := 0
	for room in GrandBankRooms.rooms():
		var mood := mood_of(room)
		if mood == "":
			continue
		var m: Dictionary = MOODS[mood]
		var k: int = room.k
		var top := Storey.y(k) + Level.WALL_H
		var room_grid := GrandBankRooms.grid(k)
		var holes := GrandBankRooms.holes_on(k + 1)
		for rect: Rect2 in room.rects:
			var every: float = m.every
			var nx := maxi(1, roundi(rect.size.x / every))
			var nz := maxi(1, roundi(rect.size.y / every))
			for i in nx:
				for j in nz:
					var p := Vector2(rect.position.x + rect.size.x * (i + 0.5) / nx, rect.position.y + rect.size.y * (j + 0.5) / nz)
					var turned := rect.size.x < rect.size.y
					var footprint: Vector3 = GBPolishKit.KINDS[m.fit].size
					var extent := Vector2(footprint.z, footprint.x) if turned else Vector2(footprint.x, footprint.z)
					var flat := Rect2(p - extent / 2.0, extent)
					if not room_covers(flat, room, room_grid, holes) or not reserve_overhead(taken, flat, top, footprint.y):
						continue
					var yaw := PI / 2.0 if turned else 0.0
					place(lvl, areas, k, room.district, m.fit, Vector3(p.x, top, p.y), yaw, i + j)
					fits += 1
			# Lights: one per 8 m cell of the rect, under the ceiling.
			var lx := maxi(1, roundi(rect.size.x / 8.0))
			var lz := maxi(1, roundi(rect.size.y / 8.0))
			for i in lx:
				for j in lz:
					var p := Vector2(rect.position.x + rect.size.x * (i + 0.5) / lx, rect.position.y + rect.size.y * (j + 0.5) / lz)
					if not room_covers(Rect2(p - Vector2.ONE * 0.15, Vector2.ONE * 0.3), room, room_grid, holes):
						continue
					var light := OmniLight3D.new()
					light.name = "MoodLight"
					light.position = lvl._m(Vector3(p.x, top - 0.6, p.y))
					light.light_color = m.light
					light.light_energy = m.energy
					light.light_specular = 0.22
					light.omni_range = m.range
					light.omni_attenuation = 1.4  # falls off before the floor under the slab
					light.shadow_enabled = false
					light.set_meta("storey", k)
					lvl.add_child(light, true)
					lights += 1
	return [fits, lights]


## Reserve the hanging volume before emitting a fitting, pipe or sign.
static func reserve_overhead(taken: Taken, plan: Rect2, top: float, height: float) -> bool:
	var box := AABB(Vector3(plan.position.x, top - height, plan.position.y), Vector3(plan.size.x, height, plan.size.y))
	if not taken.clear_of(box):
		return false
	taken.add(box)
	return true


## Check all corners against the room and keep the finish or fitting clear of cutouts.
static func room_covers(footprint: Rect2, room: Dictionary, grid: Dictionary, holes: Array[Rect2]) -> bool:
	var rooms := GrandBankRooms.rooms()
	for at in [footprint.position, footprint.position + Vector2(footprint.size.x, 0),
			footprint.position + Vector2(0, footprint.size.y), footprint.end]:
		var cell := Vector2i(floori(at.x), floori(at.y))
		var index: int = grid.get(cell, -1)
		if index < 0 or rooms[index].code != room.code:
			return false
	return not holes.any(func(hole: Rect2) -> bool: return hole.intersects(footprint.grow(0.08)))


# --- Walls --------------------------------------------------------------------------------------

## Every stretch of full-height wall on the room side of every dressed room:
## [{k, code, district, mood, start, dir, inward, t0, t1, outer}] (unmirrored;
## `start` + `dir` * t runs along the wall's face, `inward` into the room;
## `outer`: the far side is outdoors or a court). Built from the level's wall boxes.
## `only`: just these rooms (whatever their mood: "public"); `to_top`: any wall
## that reaches the ceiling, over doorways too (a cornice), not only full height.
static var _walls: Array[AABB] = []
static var _walls_of := 0


static func wall_runs(lvl: Level, only: Array[String] = [], to_top := false) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if _walls_of != lvl.get_instance_id():
		_walls = Arch.wall_boxes(lvl, 0.0, true)  # once per build: three passes read them
		_walls_of = lvl.get_instance_id()
	var all := _walls
	for k in range(GrandBankRooms.LOWEST, GrandBankRooms.HIGHEST + 1):
		var base := Storey.y(k)
		var lines := [{}, {}]
		for box in all:
			# Full height only: a rail or a counter isn't somewhere to hang a picture.
			if (box.position.y > base + 0.3 and not to_top) or box.end.y < base + Level.WALL_H - 0.3 or box.position.y > base + Level.WALL_H - 0.5:
				continue
			for i in 2:
				var across := box.size.z if i == 0 else box.size.x
				if across <= 0.7:
					var key := floori(box.get_center().z if i == 0 else box.get_center().x)
					if not lines[i].has(key):
						lines[i][key] = []
					lines[i][key].append(box)
		for room in GrandBankRooms.rooms_on(k):
			var mood := mood_of(room)
			if not only.is_empty():
				mood = "public" if room.code in only else ""
			if mood == "":
				continue
			for ri in room.rects.size():
				var rect: Rect2 = room.rects[ri]
				var side := 0
				for s: Array in [
					[Vector3(rect.position.x, base, rect.position.y), Vector3.RIGHT, rect.size.x, Vector3.BACK],
					[Vector3(rect.position.x, base, rect.end.y), Vector3.RIGHT, rect.size.x, Vector3.FORWARD],
					[Vector3(rect.position.x, base, rect.position.y), Vector3.BACK, rect.size.y, Vector3.RIGHT],
					[Vector3(rect.end.x, base, rect.position.y), Vector3.BACK, rect.size.y, Vector3.LEFT],
				]:
					for run in _side_runs(k, room, mood, lines, s):
						run["rect"] = ri
						run["side"] = side
						run["length"] = float(s[2])
						out.append(run)
					side += 1
	return out


static func _side_runs(k: int, room: Dictionary, mood: String, lines: Array, s: Array) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var start: Vector3 = s[0]
	var dir: Vector3 = s[1]
	var length: float = s[2]
	var inward: Vector3 = s[3]
	var along_x := absf(dir.x) > 0.5
	var line := start.z if along_x else start.x
	var spans: Array[Vector2] = []
	var faces := {}
	for key in [floori(line) - 1, floori(line), floori(line) + 1]:
		for b: AABB in lines[0 if along_x else 1].get(key, []):
			var across := b.size.z if along_x else b.size.x
			var lo := b.position.z if along_x else b.position.x
			if line < lo - 0.001 or line > lo + across + 0.001:
				continue
			var t0 := maxf(0.0, (b.position.x - start.x) if along_x else (b.position.z - start.z))
			var t1 := minf(length, (b.end.x - start.x) if along_x else (b.end.z - start.z))
			if t1 - t0 > 0.05:
				spans.append(Vector2(t0, t1))
				faces[spans.size() - 1] = lo + across if inward.x + inward.z > 0.0 else lo
	spans.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.x < b.x)
	# Merge touching spans (a wall is several boxes along its line).
	var merged: Array[Vector2] = []
	for sp in spans:
		if not merged.is_empty() and sp.x <= merged[-1].y + 0.02:
			merged[-1].y = maxf(merged[-1].y, sp.y)
		else:
			merged.append(sp)
	var face := line + (Level.WALL_T / 2.0) * (inward.x + inward.z)
	for v in faces.values():
		face = v  # every box on a line has the same face (the shell's walls are one thickness)
		break
	for sp in merged:
		var mid := start + dir * ((sp.x + sp.y) / 2.0)
		var probe := mid - inward * 0.8
		var other := GrandBankRooms.room_at(k, probe.x, probe.z)
		var outer := other == "OUT" or other == "" or other in ["PGC", "STC"]
		var origin := start
		if along_x:
			origin.z = face
		else:
			origin.x = face
		out.append({"k": k, "code": room.code, "district": room.district, "mood": mood, "start": origin, "dir": dir,
			"inward": inward, "t0": sp.x, "t1": sp.y, "outer": outer})
	return out


## The boxes (unmirrored, level space) of everything small already built: doors,
## panels, clocks, signs, machines, loot, the dressing's wall kinds (and every
## furniture footprint), so the polish never hangs a picture over a keypad.
static func _taken_boxes(lvl: GrandBankLevel) -> Taken:
	var out := Taken.new()
	var inv := lvl.global_transform.affine_inverse()
	for v in lvl.find_children("*", "VisualInstance3D", true, false):
		if v is Light3D or not v.is_inside_tree():
			continue
		if v.has_meta("deco") and v is MeshInstance3D:
			for qb in _quad_boxes(lvl, v as MeshInstance3D):
				out.add(qb)  # each plaque of a merged picture
			continue
		var box: AABB = inv * (v as VisualInstance3D).global_transform * (v as VisualInstance3D).get_aabb()
		var sz := box.size
		var big := 0
		for i in 3:
			if sz[i] > 3.2:
				big += 1
		if big >= 1 and maxf(sz.x, sz.z) > 3.2:
			continue  # walls, slabs, batches: not "a thing on a wall"
		if lvl.mirrored:
			box.position.x = -box.end.x
		out.add(box)
	# Every small collider too: set pieces' stations, cabinets, doors' bodies.
	for cs in lvl.find_children("*", "CollisionShape3D", true, false):
		var shape := (cs as CollisionShape3D).shape
		var size := Vector3.ZERO
		if shape is BoxShape3D:
			size = (shape as BoxShape3D).size
		elif shape is CylinderShape3D:
			var cyl := shape as CylinderShape3D
			size = Vector3(cyl.radius * 2.0, cyl.height, cyl.radius * 2.0)
		if size == Vector3.ZERO or maxf(size.x, size.z) > 3.2 or not (cs as Node3D).is_inside_tree():
			continue
		if String(cs.get_parent().name).begins_with("Shell"):  # i18n-ignore (node names)
			continue  # the walls themselves: wall_runs() has them
		var box: AABB = inv * (cs as Node3D).global_transform * AABB(-size / 2.0, size)
		if lvl.mirrored:
			box.position.x = -box.end.x
		out.add(box)
	for row: Array in GBDressing.ITEMS:
		out.add(GBDressing.item_box(row))
	for bd: Dictionary in GBDressing.BOARDS:
		out.add(AABB(Vector3(float(bd.x) - 0.95, Storey.y(int(bd.k)) + 1.1, -32.4), Vector3(1.9, 1.3, 0.4)))
	for row: Array in GBDressing.PROPS:
		var size: Vector3 = GBDressing.PROP_KINDS[row[2]][0]
		var at := GBDressing.prop_at(row)
		out.add(AABB(at - Vector3(size.x, 0, size.z) / 2.0, size))
	return out


## The boxes (unmirrored) of each quad (six vertices) of merged plaque mesh `mi`.
static func _quad_boxes(lvl: Level, mi: MeshInstance3D) -> Array[AABB]:
	var out: Array[AABB] = []
	var xf := lvl.global_transform.affine_inverse() * mi.global_transform
	var v: PackedVector3Array = mi.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	for i in range(0, v.size() - 5, 6):
		var box := AABB(xf * v[i], Vector3.ZERO)
		for j in range(1, 6):
			box = box.expand(xf * v[i + j])
		if lvl.mirrored:
			box.position.x = -box.end.x
		out.append(box.grow(0.03))
	return out


## The box (unmirrored) a wall kind at `at` (on the wall's face, floor height)
## facing `inward` takes, for its overlap check.
static func wall_box(kind: String, at: Vector3, inward: Vector3) -> AABB:
	var s: Vector3 = GBPolishKit.KINDS[kind].size
	var lo_y: float = {"radiator": 0.1, "extinguisher": 0.2, "conduit": 2.95, "exit_sign": 2.5, "sconce": 1.95, "hooks": 0.8}.get(kind, 1.15)
	var hi_y: float = {"radiator": 0.78, "extinguisher": 1.42, "conduit": 3.35, "exit_sign": 2.7, "sconce": 2.4, "hooks": 1.7,
		"picture_tall": 2.25, "switch_box": 2.6}.get(kind, 1.98)
	var w := s.x
	var d := GBPolishKit.WALL_PROUD
	var half := Vector3(w / 2.0, 0, d / 2.0) if absf(inward.z) > 0.5 else Vector3(d / 2.0, 0, w / 2.0)
	var c := at + inward * d / 2.0
	return AABB(Vector3(c.x - half.x, at.y + lo_y, c.z - half.z), Vector3(half.x * 2.0, hi_y - lo_y, half.z * 2.0))


## What's already on the walls and floors: boxes in a 2 m grid, so a check
## looks at a few neighbours, not every box in the bank.
class Taken:
	const CELL := 2.0
	var cells := {}

	func add(box: AABB) -> void:
		for c in _cells(box):
			if not cells.has(c):
				cells[c] = []
			cells[c].append(box)

	## Is `box` (grown 5 cm) clear of everything added?
	func clear_of(box: AABB) -> bool:
		var g := box.grow(0.05)
		for c in _cells(g):
			for t: AABB in cells.get(c, []):
				if g.intersects(t):
					return false
		return true

	## The first box added that `box` (grown 5 cm) meets, or an empty AABB (diagnostics).
	func hit(box: AABB) -> AABB:
		var g := box.grow(0.05)
		for c in _cells(g):
			for t: AABB in cells.get(c, []):
				if g.intersects(t):
					return t
		return AABB()

	func _cells(box: AABB) -> Array[Vector2i]:
		var out: Array[Vector2i] = []
		for x in range(floori(box.position.x / CELL), floori(box.end.x / CELL) + 1):
			for z in range(floori(box.position.z / CELL), floori(box.end.z / CELL) + 1):
				out.append(Vector2i(x, z))
		return out


static func _wall_dressing(lvl: GrandBankLevel, areas: Dictionary, runs: Array[Dictionary], taken: GBPolish.Taken) -> int:
	var count := 0
	var turn := 0
	for r in runs:
		var inward: Vector3 = r.inward
		var yaw := atan2(inward.x, inward.z)
		var length: float = float(r.t1) - float(r.t0)
		var kinds: Array = ROOM_WALLS.get(r.code, MOODS[r.mood].wall)
		# Radiators on outer walls, low; then the mood's kinds at eye height.
		if r.outer and not r.mood in ["plant"]:
			var n := floori((length - WALL_END * 2.0) / RADIATOR_EVERY) + 1
			for i in maxi(0, n):
				var t: float = float(r.t0) + length * (i + 0.5) / maxf(n, 1)
				count += _hang(lvl, areas, r, "radiator", t, yaw, taken, i)
		var m := floori((length - WALL_END * 2.0) / WALL_EVERY) + 1
		for i in maxi(0, m):
			var t: float = float(r.t0) + length * (i + 0.5) / maxf(m, 1)
			var kind: String = kinds[(turn + i) % kinds.size()]
			if r.outer and kind == "conduit":
				kind = "switch_box"
			count += _hang(lvl, areas, r, kind, t, yaw, taken, turn + i)
		turn += 1
	return count


## Hangs `kind` at `t` along run `r` if it fits there; returns 1 if it did.
static func _hang(lvl: GrandBankLevel, areas: Dictionary, r: Dictionary, kind: String, t: float, yaw: float, taken: GBPolish.Taken, variant: int) -> int:
	var half := float(GBPolishKit.KINDS[kind].size.x) / 2.0
	if t - half < float(r.t0) + WALL_END or t + half > float(r.t1) - WALL_END:
		return 0
	var at: Vector3 = (r.start as Vector3) + (r.dir as Vector3) * t
	var box := wall_box(kind, at, r.inward)
	if not taken.clear_of(box):
		return 0
	taken.add(box)
	place(lvl, areas, int(r.k), r.district, kind, at + (r.inward as Vector3) * 0.002, yaw, variant)
	return 1


# --- Rugs ---------------------------------------------------------------------------------------

static func _rugs(lvl: GrandBankLevel, areas: Dictionary) -> int:
	var count := 0
	for room in GrandBankRooms.rooms():
		if not room.code in RUG_ROOMS or mood_of(room) == "":
			continue
		var best: Rect2 = room.rects[0]
		for rect: Rect2 in room.rects:
			if rect.get_area() > best.get_area():
				best = rect
		var c := best.get_center()
		var size := Vector2(minf(best.size.x - 2.4, 6.0), minf(best.size.y - 2.4, 4.5))
		if size.x < 1.5 or size.y < 1.2:
			continue
		var rect := Rect2(c - size / 2.0, size)
		if not room_covers(rect, room, GrandBankRooms.grid(room.k), GrandBankRooms.holes_on(room.k)):
			continue
		var accent: String = GBFurniture.ACCENT.get(room.district, "red")
		var y := Storey.y(room.k) + GBShell.FLOOR_FINISH_H + 0.004
		var parts: Dictionary = areas.get_or_add("%d:%s" % [room.k, room.district], {})
		var cloth := Arch.part(lvl, parts, Arch.mat(GBFurniture.material(accent).albedo_color.darkened(0.14), 0.96))
		var braid := Arch.part(lvl, parts, Arch.mat(Color("#cba665"), 0.88))
		var field := rect.grow(-0.16)
		floor_strip(cloth, rect, rect.grow(-0.045), y)
		floor_strip(braid, rect.grow(-0.045), field, y)
		floor_quad(cloth, field, y)
		count += 1
	return count


## Adjacent quads instead of stacked boxes keep the border free of depth fights.
static func floor_strip(buf: Arch.Buf, outer: Rect2, inner: Rect2, y: float) -> void:
	for piece in Level.cut_rects(outer, [inner]):
		floor_quad(buf, piece, y)


static func floor_quad(buf: Arch.Buf, rect: Rect2, y: float) -> void:
	var lo := rect.position
	var hi := rect.end
	buf.quad(Vector3(lo.x, y, lo.y), Vector3(hi.x, y, lo.y),
		Vector3(hi.x, y, hi.y), Vector3(lo.x, y, hi.y), Vector3.UP)


# --- Corner clutter -------------------------------------------------------------------------------

## The corner pieces: [k, code, kind, x, z, yaw (degrees), district] (unmirrored),
## one per free room corner where two full walls meet, clear of everything
## test_grand_bank_dressing.gd checks and of `taken`. Deterministic.
static func clutter_rows(runs: Array[Dictionary], taken: GBPolish.Taken) -> Array:
	var out: Array = []
	var sides := {}  # "k|code|rect|side" -> runs
	var keys: Array[String] = []
	for r in runs:
		var key := "%d|%s|%d" % [r.k, r.code, r.rect]
		if not sides.has(key):
			sides[key] = {}
			keys.append(key)
		var by_side: Dictionary = sides[key]
		if not by_side.has(r.side):
			by_side[r.side] = []
		by_side[r.side].append(r)
	var turn := 0
	# A rect's corners: [side along x, its end (0 start, 1 end), side along z, its end].
	var corners := [[0, 0, 2, 0], [0, 1, 3, 0], [1, 0, 2, 1], [1, 1, 3, 1]]
	for key in keys:
		var by_side: Dictionary = sides[key]
		for c: Array in corners:
			var a := _covering(by_side.get(c[0], []), c[1])
			var b := _covering(by_side.get(c[2], []), c[3])
			if a.is_empty() or b.is_empty():
				continue
			if minf(float(a.length), float(b.length)) < CORNER_MIN_SIDE:
				continue  # #432: in a strip this narrow a piece the guards path round pinches it shut
			var kinds: Array = MOODS[a.mood].corner
			var kind: String = kinds[turn % kinds.size()]
			turn += 1
			var size: Vector3 = GBPolishKit.KINDS[kind].size
			# The inner corner: where the two walls' faces meet.
			var inner := Vector3((b.start as Vector3).x, (a.start as Vector3).y, (a.start as Vector3).z)
			var into := (a.inward as Vector3) + (b.inward as Vector3)
			# Back against the longer wall (a's if it is), along it.
			var back: Dictionary = a if float(a.length) >= float(b.length) else b
			var yaw := rad_to_deg(atan2((back.inward as Vector3).x, (back.inward as Vector3).z))
			var fp := GBPolishKit.footprint(kind, yaw)
			var centre := inner + Vector3(into.x * (CORNER_GAP + fp.x / 2.0), 0, into.z * (CORNER_GAP + fp.z / 2.0))
			var row := [int(a.k), a.code, kind, snappedf(centre.x, 0.01), snappedf(centre.z, 0.01), roundf(yaw), a.district]
			var box := clutter_box(row)
			if taken.clear_of(box) and clear(row, box):
				taken.add(box)
				out.append(row)
	return out


## The run among `rs` that reaches its side's start (`end` 0) or end (1), or {}.
static func _covering(rs: Array, end: int) -> Dictionary:
	for r: Dictionary in rs:
		if (end == 0 and float(r.t0) < 0.2) or (end == 1 and float(r.t1) > float(r.length) - 0.2):
			return r
	return {}


## A corner row's box (unmirrored). Pure.
static func clutter_box(row: Array) -> AABB:
	var fp := GBPolishKit.footprint(row[2], float(row[5]))
	return AABB(Vector3(float(row[3]) - fp.x / 2.0, Storey.y(int(row[0])), float(row[4]) - fp.z / 2.0), fp)


static func _flat(box: AABB) -> Rect2:
	return Rect2(box.position.x, box.position.z, box.size.x, box.size.z)


static func _on(y: float, k: int) -> bool:
	return absf(y - Storey.y(k)) < 0.5


## Does a solid at `box` (storey row[0]) keep clear of every way in, layer
## answer, patrol, person, door, stair end, hole, spawn and the van? The same
## rules test_grand_bank_dressing.gd checks every solid against. Pure.
static func clear(row: Array, box: AABB) -> bool:
	var r := _flat(box)
	var c: Dictionary = _keep_clear(int(row[0]))
	for a: Rect2 in c.rects:
		if a.intersects(r):
			return false
	for sg: Array in c.segs:
		if (sg[3] as Rect2).intersects(r) and seg_rect(sg[0], sg[1], r) <= float(sg[2]):
			return false
	for sg: Array in _live.get(int(row[0]), []):
		if (sg[3] as Rect2).intersects(r) and seg_rect(sg[0], sg[1], r) <= float(sg[2]):
			return false
	return true


static var _clear_cache := {}
## This build's guards' waypoints and legs and civilians' spots as they stand
## after tonight's night and variants moved them (QA, gb-grand: the night
## shift's lane guard was posted into an island): storey -> segs, like
## _keep_clear's.
static var _live := {}


## Every guard's and civilian's current spots on `lvl` (unmirrored), by storey.
static func _live_points(lvl: GrandBankLevel) -> Dictionary:
	var out := {}
	var add := func(a: Vector3, b: Vector3, clearance: float) -> void:
		var k := Storey.of(a.y + 0.1)
		if not _on(b.y, k):
			return
		var box := Rect2(Vector2(minf(a.x, b.x), minf(a.z, b.z)), Vector2(absf(a.x - b.x), absf(a.z - b.z))).grow(clearance + 0.01)
		if not out.has(k):
			out[k] = []
		out[k].append([a, b, clearance, box])
	var flat := func(v: Vector3) -> Vector3:
		return Vector3(-v.x, v.y, v.z) if lvl.mirrored else v
	for g in lvl.guards:
		if not is_instance_valid(g) or not "waypoints" in g:
			continue
		var pts: Array = g.waypoints
		for i in pts.size():
			var p: Vector3 = flat.call(pts[i])
			add.call(p, p, GUARD_CLEAR + 0.05)
			if i > 0:
				var q: Vector3 = flat.call(pts[i - 1])
				if GrandBankRooms.room_at(Storey.of(p.y + 0.1), p.x, p.z) == GrandBankRooms.room_at(Storey.of(q.y + 0.1), q.x, q.z):
					add.call(q, p, LEG_CLEAR + 0.05)  # a leg across rooms follows the navmesh
	for c in lvl.civilians:
		if not is_instance_valid(c):
			continue
		var spots: Array = [c.position]
		if "wander" in c:
			spots.append_array(c.wander)
		for v: Vector3 in spots:
			var p: Vector3 = flat.call(v)
			add.call(p, p, PERSON_CLEAR + 0.05)
	return out


## What storey `k` keeps clear, built once from the tables: {rects: [Rect2]
## (holes, door aprons), segs: [[a, b, clearance, a box round them]]: every
## way-in and layer-answer leg, patrol waypoint and leg, lane, person's spot,
## stair end and spawn}. Pure (given the tables).
static func _keep_clear(k: int) -> Dictionary:
	if _clear_cache.has(k):
		return _clear_cache[k]
	var rects: Array[Rect2] = []
	var segs: Array = []
	for h in GrandBankRooms.holes_on(k):
		rects.append(h.grow(0.3))
	for d: Array in GrandBankRooms.DOORS:
		if int(d[0]) != k:
			continue
		var w := float(d[3]) / 2.0 + DOOR_SIDE
		var apron := Rect2(d[1] - w, d[2] - DOOR_APRON, w * 2.0, DOOR_APRON * 2.0) if d[4] == "x" \
			else Rect2(d[1] - DOOR_APRON, d[2] - w, DOOR_APRON * 2.0, w * 2.0)
		rects.append(apron.grow(0.05))
	var add := func(a: Vector3, b: Vector3, clearance: float) -> void:
		var box := Rect2(Vector2(minf(a.x, b.x), minf(a.z, b.z)), Vector2(absf(a.x - b.x), absf(a.z - b.z))).grow(clearance + 0.01)
		segs.append([a, b, clearance, box])
	for path: Array in _paths():
		for i in range(1, path.size()):
			var p0 := ApproachCheck.point_of(path[i - 1])
			var p1 := ApproachCheck.point_of(path[i])
			if _on(p0.y, k) and _on(p1.y, k):
				add.call(p0, p1, SWEEP_CLEAR + 0.05)
	var routes: Array = []
	for g: Dictionary in GBPopulation.GUARDS:
		routes.append(g.route)
	routes.append_array(GBPopulation.LANES)
	for pts: Array in routes:
		for i in pts.size():
			var p: Vector3 = pts[i]
			if not _on(p.y, k):
				continue
			add.call(p, p, GUARD_CLEAR + 0.05)
			if i > 0 and _on((pts[i - 1] as Vector3).y, k):
				add.call(pts[i - 1], p, LEG_CLEAR + 0.05)
	var people: Array = GBPopulation.STAFF.duplicate()
	people.append_array(GBPopulation.CUSTOMERS)
	people.append(GBPopulation.PRESIDENT)
	for s: Dictionary in people:
		var spots: Array = [s.at]
		spots.append_array(s.wander)
		for p: Vector3 in spots:
			if _on(p.y, k):
				add.call(p, p, PERSON_CLEAR + 0.05)
	for s: Dictionary in GrandBankRooms.STAIRS:
		for end: Vector3 in [s.low, s.high]:
			if _on(end.y, k):
				add.call(end, end, STAIR_CLEAR + 0.05)
	if k == 0:
		for sp in [Vector3(-3, 0, 3.2), Vector3(3, 0, 3.2)]:
			add.call(sp, sp, 1.0)
	_clear_cache[k] = {"rects": rects, "segs": segs}
	return _clear_cache[k]


static var _path_cache: Array = []


static func _paths() -> Array:
	if _path_cache.is_empty():
		for a in GBWaysIn.approaches():
			_path_cache.append(a.path)
		for r in GBRoutes.layer_routes():
			_path_cache.append(r.path)
		for r in GBRoutes.job_routes():
			_path_cache.append(r.path)  # the six jobs' ways (test_grand_bank_layers.gd sweeps them)
	return _path_cache


## Flat distance from segment a-b to `r` (0 if it crosses it). Pure.
static func seg_rect(a: Vector3, b: Vector3, r: Rect2) -> float:
	var a2 := Vector2(a.x, a.z)
	var b2 := Vector2(b.x, b.z)
	if r.has_point(a2) or r.has_point(b2):
		return 0.0
	var corners := [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]
	for i in 4:
		if Geometry2D.segment_intersects_segment(a2, b2, corners[i], corners[(i + 1) % 4]) != null:
			return 0.0
	var d := INF
	for c: Vector2 in corners:
		d = minf(d, c.distance_to(Geometry2D.get_closest_point_to_segment(c, a2, b2)))
	for p: Vector2 in [a2, b2]:
		d = minf(d, p.distance_to(Vector2(clampf(p.x, r.position.x, r.end.x), clampf(p.y, r.position.y, r.end.y))))
	return d


## Places the corner pieces (visual into `areas`, a box collider each in a body
## per district and storey, under the navmesh region, #432). Returns how many.
static func _corners(lvl: GrandBankLevel, areas: Dictionary, rows: Array) -> int:
	var bodies := {}
	last_rows = rows
	for row: Array in rows:
		var k := int(row[0])
		place(lvl, areas, k, row[6], row[2], Vector3(float(row[3]), Storey.y(k), float(row[4])), deg_to_rad(float(row[5])), rows.find(row))
		var bkey := "%d%s" % [k, row[6]]
		if not bodies.has(bkey):
			var body := StaticBody3D.new()
			body.name = BODY + bkey.replace("-", "B")
			body.set_meta("no_paint", true)
			lvl._nav.add_child(body, true)  # #432: navmesh source, so guards path round it (the furniture's rule)
			bodies[bkey] = body
		var box := clutter_box(row)
		var cs := CollisionShape3D.new()
		var sh := BoxShape3D.new()
		sh.size = box.size
		cs.shape = sh
		cs.position = lvl._m(box.get_center())
		(bodies[bkey] as StaticBody3D).add_child(cs)
	return rows.size()


## The last build's corner rows (tests).
static var last_rows: Array = []
