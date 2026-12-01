class_name GBShell
extends RefCounted
## The Grand Bank's shell (spec section 8, "gb_shell.gd"): slabs, walls,
## railings, parapets and stairs, generated from GrandBankRooms' tables.
##
## Colliders are merged: every box on a storey is a CollisionShape3D on one
## StaticBody3D for that storey ("Shell<k>"), so a box costs two nodes (shape and
## mesh) instead of three, and the batcher merges the meshes on rendering peers.
## Walls come from the 1 m room grid: wherever two cells belong to different
## rooms there is a wall, a railing (the atrium), a parapet (open air at the
## block's edge) or the teller counter; door gaps are cut out of them.
##
## Stage 2b (#373): where the outline isn't axis-aligned (the round corner,
## the chamfers, the angled side), the stepped cell edges are dropped and a thick
## solid follows the outline instead (_bands): rotated boxes on Shell<k>, their
## faces in one mesh per storey. Inner walls that run into it stop at its centre
## line. The rotunda's void (2) and the drum ledge's (the roof) get a round railing.

const T := Level.WALL_T
const H := Storey.HEIGHT
const DOOR_H := 2.4
const RAIL_T := 0.12
const PARAPET_T := 0.2
const COUNTER_T := 0.5
const FLIGHT_W := 1.75
const C_SLAB := Level.C_CEILING
const C_WALL := Level.C_WALL
const C_RAIL := Level.C_STEEL

## What build() made, for the stage 0 measurements: box counts by kind.
static var counts := {}
## The storey being built: every mesh is tagged with it ("storey" meta), which
## Arch.batch_static(by_storey) batches by (a half landing or a lid sits higher
## than its storey's floor, but belongs to it).
static var _k := 0


static func build(lvl: Level) -> void:
	counts = {"wall": 0, "lintel": 0, "railing": 0, "parapet": 0, "counter": 0, "slab": 0, "lid": 0, "floor": 0, "flight": 0}
	for k in range(GrandBankRooms.LOWEST, GrandBankRooms.HIGHEST + 1):
		_k = k
		var body := StaticBody3D.new()
		body.name = "Shell%d" % k if k >= 0 else "ShellB%d" % -k
		lvl._nav.add_child(body, true)
		_storey_walls(lvl, body, k)
		_bands(lvl, body, k)
		_storey_slab(lvl, body, k)
		_storey_floors(lvl, k)
		lvl.roofs.append(AABB(Vector3(GrandBankRooms.BLOCK.position.x, Storey.y(k), GrandBankRooms.BLOCK.position.y),
			Vector3(GrandBankRooms.BLOCK.size.x, 0, GrandBankRooms.BLOCK.size.y)))
	var stairs := StaticBody3D.new()
	stairs.name = "ShellStairs"
	lvl._nav.add_child(stairs, true)
	for w: Dictionary in GrandBankRooms.STAIRWELLS:
		_stairwell(lvl, stairs, w)
	_vault_stair(lvl, stairs)


# --- Walls ------------------------------------------------------------------------------

## The edge between two cells (room indices, -1 = no room): "", "wall",
## "railing", "parapet" or "counter". Pure (given the room table).
static func edge_kind(k: int, a: int, b: int) -> String:
	if a == b:
		return ""
	var all := GrandBankRooms.rooms()
	if a < 0 or b < 0:
		var r: Dictionary = all[b if a < 0 else a]
		if r.kind == GrandBankRooms.WELL and k >= 2:
			return "parapet"  # a court's edge on the terraces' and the roof's level
		return {GrandBankRooms.ROOM: "wall", GrandBankRooms.SHAFT: "wall", GrandBankRooms.WELL: "wall",
			GrandBankRooms.OPEN: "parapet", GrandBankRooms.BALCONY: "parapet"}.get(r.kind, "")
	var ka: String = all[a].kind
	var kb: String = all[b].kind
	if ka == GrandBankRooms.VOID or kb == GrandBankRooms.VOID:
		if _round_pair(k, all[a].code, all[b].code):
			return ""  # the round railing (_bands) instead of a staircase of straight ones
		return "railing"
	if ka == GrandBankRooms.OPEN and kb == GrandBankRooms.OPEN:
		return ""
	if k == 2 and "BRG" in [all[a].code, all[b].code] and "GAL" in [all[a].code, all[b].code]:
		return "railing"  # the bridge meets the round gallery: its balustrade, not a wall
	if ka == GrandBankRooms.WELL or kb == GrandBankRooms.WELL:
		var other := kb if ka == GrandBankRooms.WELL else ka
		if other == GrandBankRooms.WELL:
			return ""
		return {GrandBankRooms.BALCONY: "railing", GrandBankRooms.OPEN: "parapet"}.get(other, "wall")
	for e: Array in GrandBankRooms.LOW_EDGES:
		if int(e[0]) == k and ((e[1] == all[a].code and e[2] == all[b].code) or (e[2] == all[a].code and e[1] == all[b].code)):
			return e[3]
	return "wall"


## The void edges a round railing replaces: the rotunda's (2), the drum ledge's (the roof).
static func _round_pair(k: int, a: String, b: String) -> bool:
	var pair := [a, b]
	return (k == 2 and "VD2" in pair and "GAL" in pair) or (k == 3 and "DOM" in pair and "RF" in pair)


## Every run of edge on storey `k`: [{kind, along ("x"/"z"), line, from, to,
## open_from, open_to}], merged along each grid line, door gaps not yet cut.
## Edges inside a thick outline wall are left out (stage 2b), and a run that
## ends in one stops on its centre line (`open_from`/`open_to`: no overlap at
## that end). Pure (given the table). Cached.
static func edge_runs(k: int) -> Array[Dictionary]:
	if _runs.has(k):
		return _runs[k]
	var out := _edge_runs(k)
	if k in GrandBankRooms.OUTLINE_KS:
		for run in out:
			_trim_end(run, true)
			_trim_end(run, false)
	_runs[k] = out
	return out


static var _runs := {}


## Does the thick outline wall replace an edge of `kind` on storey `k`? On 2
## it's only parapet height, so a room's full-height wall stays. Pure.
static func _drops(k: int, kind: String) -> bool:
	return k < 2 or kind != "wall"


## Is the unit edge from `p` to `q` inside a thick outline wall? Pure.
static func _in_band(p: Vector2, q: Vector2) -> bool:
	return not GrandBankRooms.band_at(p).is_empty() and not GrandBankRooms.band_at(q).is_empty()


## A run's end (`start`: its `from` end) that lies in a thick outline wall
## moves back to the wall's centre line, and loses its overlap there.
static func _trim_end(run: Dictionary, start: bool) -> void:
	var at: float = run.from if start else run.to
	var p := _pt(run, at)
	var s := GrandBankRooms.band_at(p)
	run["open_from" if start else "open_to"] = not s.is_empty()
	if s.is_empty() or GrandBankRooms.seg_frame(s, p).x <= 0.0:
		return
	var inward := 1.0 if start else -1.0
	var lo := 0.0
	var hi := minf(1.5, float(run.to) - float(run.from))
	for i in 24:  # bisect for the centre line
		var mid := (lo + hi) / 2.0
		if GrandBankRooms.seg_frame(s, _pt(run, at + inward * mid)).x > 0.0:
			lo = mid
		else:
			hi = mid
	if start:
		run.from = at + hi
	else:
		run.to = at - hi


static func _pt(run: Dictionary, at: float) -> Vector2:
	return Vector2(at, run.line) if run.along == "x" else Vector2(run.line, at)


static func _edge_runs(k: int) -> Array[Dictionary]:
	var clip := k in GrandBankRooms.OUTLINE_KS
	var g := GrandBankRooms.grid(k)
	var plan := GrandBankRooms.PLAN
	var x0 := int(plan.position.x)
	var x1 := int(plan.end.x)
	var z0 := int(plan.position.y)
	var z1 := int(plan.end.y)
	var units := {}  # "kind|along|line" -> Array[int] of unit starts
	for z in range(z0, z1 + 1):  # walls along x, on the line z
		for x in range(x0, x1):
			var kind := edge_kind(k, g.get(Vector2i(x, z - 1), -1), g.get(Vector2i(x, z), -1))
			if kind != "" and clip and _drops(k, kind) and _in_band(Vector2(x, z), Vector2(x + 1, z)):
				kind = ""
			if kind != "":
				var key := "%s|x|%d" % [kind, z]
				if not units.has(key):
					units[key] = []
				units[key].append(x)
	for x in range(x0, x1 + 1):  # walls along z, on the line x
		for z in range(z0, z1):
			var kind := edge_kind(k, g.get(Vector2i(x - 1, z), -1), g.get(Vector2i(x, z), -1))
			if kind != "" and clip and _drops(k, kind) and _in_band(Vector2(x, z), Vector2(x, z + 1)):
				kind = ""
			if kind != "":
				var key := "%s|z|%d" % [kind, x]
				if not units.has(key):
					units[key] = []
				units[key].append(z)
	var out: Array[Dictionary] = []
	for key: String in units:
		var parts := key.split("|")
		var starts: Array = units[key]
		starts.sort()
		var a: int = starts[0]
		var prev: int = a
		for i in range(1, starts.size() + 1):
			if i < starts.size() and int(starts[i]) == prev + 1:
				prev = starts[i]
				continue
			out.append({"kind": parts[0], "along": parts[1], "line": float(parts[2]), "from": float(a), "to": float(prev + 1),
				"open_from": false, "open_to": false})
			if i < starts.size():
				a = starts[i]
				prev = a
	return out


## The door gaps on storey `k`'s line: [[from, to], ...] along that line.
static func door_gaps(k: int, along: String, line: float) -> Array[Vector2]:
	var out: Array[Vector2] = []
	for d in doors_on(k, along, line):
		out.append(d.span)
	return out


## The doors on storey `k`'s line: [{span: Vector2 (from, to), opts}]. Pure.
static func doors_on(k: int, along: String, line: float) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for d: Array in GrandBankRooms.DOORS:
		if int(d[0]) != k or d[4] != along:
			continue
		var on_line: float = d[2] if along == "x" else d[1]
		var at: float = d[1] if along == "x" else d[2]
		if is_equal_approx(on_line, line):
			out.append({"span": Vector2(at - float(d[3]) / 2.0, at + float(d[3]) / 2.0), "opts": GrandBankRooms.door_options(d)})
	return out


## `span` minus every gap, as pieces. Pure.
static func cut_span(span: Vector2, gaps: Array[Vector2]) -> Array[Vector2]:
	var parts: Array[Vector2] = [span]
	for gp in gaps:
		var next: Array[Vector2] = []
		for p in parts:
			if gp.y <= p.x or gp.x >= p.y:
				next.append(p)
				continue
			if gp.x > p.x:
				next.append(Vector2(p.x, gp.x))
			if gp.y < p.y:
				next.append(Vector2(gp.y, p.y))
		parts = next
	var out: Array[Vector2] = []
	for p in parts:
		if p.y - p.x > 0.05:
			out.append(p)
	return out


static func _storey_walls(lvl: Level, body: StaticBody3D, k: int) -> void:
	var base := Storey.y(k)
	for run in edge_runs(k):
		var kind: String = run.kind
		var thick: float = {"wall": T, "railing": RAIL_T, "parapet": PARAPET_T, "counter": COUNTER_T}[kind]
		var height: float = {"wall": H, "railing": Level.EDGE_H, "parapet": Level.EDGE_H, "counter": GrandBankRooms.COUNTER_H}[kind]
		var color: Color = C_RAIL if kind == "railing" else C_WALL
		var half := T / 2.0 if kind != "railing" else 0.0
		var span := Vector2(run.from - (0.0 if run.open_from else half), run.to + (0.0 if run.open_to else half))
		var doors: Array[Dictionary] = []
		for d in doors_on(k, run.along, run.line):
			if d.span.y > span.x and d.span.x < span.y:
				doors.append(d)
		var gaps: Array[Vector2] = []
		for d in doors:
			gaps.append(d.span)
		for p in cut_span(span, gaps):
			if kind == "railing" and _bridge_rail(k, run):
				# The bridge's sides: a balustrade to look at (a solid rail to collide with).
				var a := _pt(run, p.x)
				var e := _pt(run, p.y)
				_slab_piece(lvl, body, null, {"a": a, "b": e, "y0": base, "y1": base + height, "ea": 0.0, "eb": 0.0, "thick": thick})
				_balustrade(_bal_buf(lvl), a, e, base, height)
			else:
				_edge_box(lvl, body, run.along, run.line, p, base, height, thick, color)
			counts[kind] += 1
		for d in doors:
			var opts: Dictionary = d.opts
			if kind == "wall":
				# A window's sill, and the wall over every gap (over a vent, over its lid).
				var sill: float = opts.get("sill", 0.0)
				var head: float = opts.get("head", Level.VENT_H + 0.1 if opts.get("vent", false) else DOOR_H)
				if sill > 0.0:
					_edge_box(lvl, body, run.along, run.line, d.span, base, sill, thick, C_WALL)
				_edge_box(lvl, body, run.along, run.line, d.span, base + head, H - head, thick, C_WALL)
				counts.lintel += 1
			elif kind in ["railing", "parapet"] and opts.get("low_rail", false):
				_edge_box(lvl, body, run.along, run.line, d.span, base, GrandBankRooms.LOW_RAIL_H, thick, C_RAIL)
				counts.railing += 1
	# A stairwell's top storey: its up flight's well is open beside the landing.
	for w: Dictionary in GrandBankRooms.STAIRWELLS:
		if int(w.to_k) == k:
			var r: Rect2 = w.rect
			_edge_box(lvl, body, "x", GrandBankRooms.LANDING_Z, Vector2(r.get_center().x, r.end.x), base, Level.EDGE_H, RAIL_T, C_RAIL)
			counts.railing += 1
	# Round the openings in this floor, on their railed sides.
	for o: Array in GrandBankRooms.OPENINGS:
		if int(o[0]) != k:
			continue
		var h: Rect2 = o[1]
		var rail_h: float = GrandBankRooms.LOW_RAIL_H if o[3] else Level.EDGE_H
		for side: String in String(o[2]).split("", false):
			match side:
				"n": _edge_box(lvl, body, "x", h.position.y, Vector2(h.position.x, h.end.x), base, rail_h, RAIL_T, C_RAIL)
				"s": _edge_box(lvl, body, "x", h.end.y, Vector2(h.position.x, h.end.x), base, rail_h, RAIL_T, C_RAIL)
				"w": _edge_box(lvl, body, "z", h.position.x, Vector2(h.position.y, h.end.y), base, rail_h, RAIL_T, C_RAIL)
				"e": _edge_box(lvl, body, "z", h.end.x, Vector2(h.position.y, h.end.y), base, rail_h, RAIL_T, C_RAIL)
			counts.railing += 1


## A box along a grid line: `along` "x" = it runs along x on the line z = `line`.
static func _edge_box(lvl: Level, body: StaticBody3D, along: String, line: float, span: Vector2, y0: float, height: float, thick: float, color: Color) -> void:
	var mid := (span.x + span.y) / 2.0
	var length := span.y - span.x
	var c := Vector3(mid, y0 + height / 2.0, line) if along == "x" else Vector3(line, y0 + height / 2.0, mid)
	var size := Vector3(length, height, thick) if along == "x" else Vector3(thick, height, length)
	add_box(lvl, body, c, size, color)


## A collision shape on `body` plus its mesh, at `center` (unmirrored).
static func add_box(lvl: Level, body: StaticBody3D, center: Vector3, size: Vector3, color: Color, shadow := true) -> void:
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	shape.position = lvl._m(center)
	body.add_child(shape)
	var mi := lvl._visual_box(body, center, size, color)
	mi.set_meta("storey", _k)
	if not shadow:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


# --- Slabs and floors -------------------------------------------------------------------

## Pure: the cells of storey `k` with a floor (a room that isn't the atrium, and
## not over a stair hole), as a set {Vector2i: true}.
static func floor_cells(k: int) -> Dictionary:
	var all := GrandBankRooms.rooms()
	var holes := GrandBankRooms.holes_on(k)
	var out := {}
	var g := GrandBankRooms.grid(k)
	for cell: Vector2i in g:
		if all[g[cell]].kind in [GrandBankRooms.VOID, GrandBankRooms.SHAFT]:
			continue
		if all[g[cell]].kind == GrandBankRooms.WELL and k != 0:
			continue  # a court is open above the ground floor
		var centre := Vector2(cell.x + 0.5, cell.y + 0.5)
		if holes.any(func(h: Rect2) -> bool: return h.has_point(centre)):
			continue
		out[cell] = true
	return out


## Pure: a set of cells as few rectangles as a greedy sweep finds (rows first,
## then grown down while the whole row below matches).
static func merge_cells(cells: Dictionary) -> Array[Rect2]:
	var left := cells.duplicate()
	var keys := left.keys()
	keys.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return a.y < b.y or (a.y == b.y and a.x < b.x))
	var out: Array[Rect2] = []
	for c: Vector2i in keys:
		if not left.has(c):
			continue
		var w := 1
		while left.has(Vector2i(c.x + w, c.y)):
			w += 1
		var d := 1
		while true:
			var ok := true
			for i in w:
				if not left.has(Vector2i(c.x + i, c.y + d)):
					ok = false
					break
			if not ok:
				break
			d += 1
		for i in w:
			for j in d:
				left.erase(Vector2i(c.x + i, c.y + j))
		out.append(Rect2(c.x, c.y, w, d))
	return out


static func _storey_slab(lvl: Level, body: StaticBody3D, k: int) -> void:
	var y := Storey.y(k)
	if k != 0:  # the ground floor stands on Level.ground()
		for r in merge_cells(floor_cells(k)):
			var c := r.get_center()
			add_box(lvl, body, Vector3(c.x, y - 0.1, c.y), Vector3(r.size.x, 0.2, r.size.y), C_SLAB, false)
			counts.slab += 1
	# A lid over indoor rooms with nothing built above them (the roof's bulkhead,
	# the tunnel under the solid ground of B1).
	if k + 1 != 0:
		var all := GrandBankRooms.rooms()
		var above := GrandBankRooms.grid(k + 1)
		var lids := {}
		var g := GrandBankRooms.grid(k)
		for cell: Vector2i in g:
			if all[g[cell]].kind == GrandBankRooms.ROOM and not above.has(cell):
				lids[cell] = true
		for r in merge_cells(lids):
			var c := r.get_center()
			add_box(lvl, body, Vector3(c.x, y + H - 0.1, c.y), Vector3(r.size.x, 0.2, r.size.y), C_SLAB, false)
			counts.lid += 1


## The visual floor of every room (its district's colour) and its footstep surface.
static func _storey_floors(lvl: Level, k: int) -> void:
	var holes := GrandBankRooms.holes_on(k)
	var g := GrandBankRooms.grid(k)
	for r in GrandBankRooms.rooms_on(k):
		if r.kind in [GrandBankRooms.VOID, GrandBankRooms.SHAFT] or (r.kind == GrandBankRooms.WELL and k != 0):
			continue
		var color: Color = GrandBankRooms.DISTRICT_COLOR.get(r.district, Level.C_FLOOR)
		for rect: Rect2 in _clipped(r.rects, g):
			for part in Level.cut_rects(rect, holes):
				var c := part.get_center()
				lvl._floor(Vector3(c.x, Storey.y(k) + 0.01, c.y), Vector3(part.size.x, 0.02, part.size.y), color, r.surface)
				counts.floor += 1


# --- Stairs -----------------------------------------------------------------------------

## A switchback stairwell: on each storey from its lowest to the one under its
## top, an up flight on the east half (landing -> half landing, north) and one
## on the west half (half landing -> the next landing, south), a half landing,
## and a divider between the flights.
static func _stairwell(lvl: Level, body: StaticBody3D, w: Dictionary) -> void:
	var r: Rect2 = w.rect
	var inner_w := r.size.x - T
	var x_mid := r.get_center().x
	var x_e := r.end.x - T / 2.0 - FLIGHT_W / 2.0
	var x_w := r.position.x + T / 2.0 + FLIGHT_W / 2.0
	var zl := GrandBankRooms.LANDING_Z
	var zh := GrandBankRooms.HALF_LANDING_Z
	var half := H / 2.0
	for k in range(int(w.from_k), int(w.to_k)):
		var y := Storey.y(k)
		_k = k
		_tag(lvl._add_stairs("Stair%sUp%d_E" % [w.id, k], Vector3(x_e, y, zl), Vector3(x_e, y + half, zh), FLIGHT_W))
		_tag(lvl._add_stairs("Stair%sUp%d_W" % [w.id, k], Vector3(x_w, y + half, zh), Vector3(x_w, y + H, zl), FLIGHT_W))
		var landing_d := zh - (r.position.y + T / 2.0)
		add_box(lvl, body, Vector3(x_mid, y + half - 0.1, (zh + r.position.y + T / 2.0) / 2.0), Vector3(inner_w, 0.2, landing_d), C_SLAB, false)
		counts.flight += 2
		# The divider between the flights, one storey high (so a storey's batch
		# and a cutaway stop at its slab).
		add_box(lvl, body, Vector3(x_mid, y + half, (zl + zh) / 2.0), Vector3(0.2, H, zl - zh), C_WALL)


static func _vault_stair(lvl: Level, _body: StaticBody3D) -> void:
	_k = -2
	_tag(lvl._add_stairs("VaultStair", GrandBankRooms.VAULT_STAIR_FOOT, GrandBankRooms.VAULT_STAIR_TOP, GrandBankRooms.VAULT_STAIR_W))
	counts.flight += 1


## Tags a stair flight's mesh with the storey being built (_k).
static func _tag(flight: StaticBody3D) -> void:
	for c in flight.get_children():
		if c is MeshInstance3D:
			c.set_meta("storey", _k)


## The parts of `rects` whose cells are in grid `g` (the outline clips them), as
## few rects as merge_cells finds; a rect wholly inside stays as it is. Pure.
static func _clipped(rects: Array, g: Dictionary) -> Array[Rect2]:
	var out: Array[Rect2] = []
	for rect: Rect2 in rects:
		var cells := {}
		var whole := true
		for x in range(int(rect.position.x), int(rect.end.x)):
			for z in range(int(rect.position.y), int(rect.end.y)):
				if g.has(Vector2i(x, z)):
					cells[Vector2i(x, z)] = true
				else:
					whole = false
		if whole:
			out.append(rect)
		else:
			out.append_array(merge_cells(cells))
	return out


# --- Stage 2b: the thick outline walls and the round railings ---------------------------

## The drum ledge's gap (degrees), over the bridge's west end (z -12..-10): link 17.
const LEDGE_GAP := Vector2(168, 179)
## The roof's inner railing (r 6.6..8 is floor the void's cells leave), open over the bridge.
const INNER_R := 6.55
const INNER_GAP := Vector2(167, 180)


## How high the outline's thick wall stands on storey `k`: Vector2(bottom, top).
## G and 1 are full height (0.2 m under the ground floor, up to the slab above);
## on 2 it's the terraces' parapet. Pure.
static func band_heights(k: int) -> Vector2:
	match k:
		0:
			return Vector2(-0.2, Storey.y(1))
		1:
			return Vector2(Storey.y(1), Storey.y(2))
	return Vector2(Storey.y(2), Storey.y(2) + Level.EDGE_H)


## The gaps cut in non-axis segment `s` on storey `k` (DOORS' "band" entries):
## [{from, to (m along it), sill, head (m over the floor)}]. Pure.
static func band_gaps(k: int, s: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for d: Array in GrandBankRooms.DOORS:
		var opts := GrandBankRooms.door_options(d)
		if int(d[0]) != k or not opts.get("band", false):
			continue
		var p := Vector2(d[1], d[2])
		if GrandBankRooms.band_at(p, 0.0) != s:
			continue
		var t := GrandBankRooms.seg_frame(s, p).y
		var w := float(d[3])
		out.append({"from": t - w / 2.0, "to": t + w / 2.0, "sill": float(opts.get("sill", 0.0)),
			"head": float(opts.get("head", DOOR_H if k < 2 else Level.EDGE_H))})
	return out


## How far a segment's solid runs on past an end so the joint's outer corner
## is closed: half its thickness × tan(half the turn), plus a hair. Pure.
static func band_overlap(s: Dictionary, neighbour: Dictionary, at_start: bool) -> float:
	var mine := _tangent(s, at_start)
	var theirs := _tangent(neighbour, not at_start)
	var turn := acos(clampf(mine.dot(theirs), -1.0, 1.0))
	return float(s.thick) / 2.0 * tan(minf(turn, deg_to_rad(100.0)) / 2.0) + 0.02


## A segment's direction of travel at its start or end. Pure.
static func _tangent(s: Dictionary, at_start: bool) -> Vector2:
	if s.kind == "arc":
		var ang := deg_to_rad(float(s.from if at_start else s.to))
		var sweep := signf(float(s.to) - float(s.from))
		return Vector2(-sin(ang), cos(ang)) * sweep
	return ((s.b as Vector2) - (s.a as Vector2)).normalized()


## A point `t` m along segment `s`, on its centre line. Pure.
static func seg_point(s: Dictionary, t: float) -> Vector2:
	if s.kind == "arc":
		var sweep := signf(float(s.to) - float(s.from))
		var ang := deg_to_rad(float(s.from)) + sweep * t / float(s.r)
		return (s.c as Vector2) + Vector2(cos(ang), sin(ang)) * float(s.r)
	return (s.a as Vector2) + ((s.b as Vector2) - (s.a as Vector2)).normalized() * t


## The pieces of one non-axis segment's solid on storey `k`: [{a, b (Vector2,
## its centre line), y0, y1, ea, eb (how far it runs on past a and b), thick}],
## chords of at most 1 m on the curve, split round its gaps. Pure.
static func band_pieces(k: int, s: Dictionary, prev: Dictionary, next: Dictionary) -> Array[Dictionary]:
	var hy := band_heights(k)
	var base := Storey.y(k)
	var length := GrandBankRooms.seg_length(s)
	var gaps := band_gaps(k, s)
	var gv: Array[Vector2] = []
	for gp in gaps:
		gv.append(Vector2(gp.from, gp.to))
	var out: Array[Dictionary] = []
	var e0 := band_overlap(s, prev, true)
	var e1 := band_overlap(s, next, false)
	for part in cut_span(Vector2(0, length), gv):
		_pieces_along(out, s, part, hy.x, hy.y, e0 if part.x <= 0.001 else 0.0, e1 if part.y >= length - 0.001 else 0.0)
	# Under and over each gap: a sill and a head.
	for gp in gaps:
		var span := Vector2(gp.from, gp.to)
		if gp.sill > 0.0:
			_pieces_along(out, s, span, hy.x, base + gp.sill, 0.0, 0.0)
		if base + gp.head < hy.y - 0.05:
			_pieces_along(out, s, span, base + gp.head, hy.y, 0.0, 0.0)
	return out


static func _pieces_along(out: Array[Dictionary], s: Dictionary, span: Vector2, y0: float, y1: float, ea: float, eb: float) -> void:
	var n := 1
	var joint := 0.0
	if s.kind == "arc":
		n = maxi(1, ceili((span.y - span.x) / 1.0))
		var step := (span.y - span.x) / n / float(s.r)  # radians per chord
		joint = float(s.thick) / 2.0 * tan(step / 2.0) + 0.02
	for i in n:
		var t0 := lerpf(span.x, span.y, float(i) / n)
		var t1 := lerpf(span.x, span.y, float(i + 1) / n)
		out.append({"a": seg_point(s, t0), "b": seg_point(s, t1), "y0": y0, "y1": y1,
			"ea": ea if i == 0 else joint, "eb": eb if i == n - 1 else joint, "thick": float(s.thick)})


## Storey `k`'s thick outline walls (colliders on `body`, faces in one mesh),
## and the round railings on 2 and the roof.
static func _bands(lvl: Level, body: StaticBody3D, k: int) -> void:
	var b := Arch.buf(lvl)
	if k in GrandBankRooms.OUTLINE_KS:
		var segs := GrandBankRooms.outline()
		for i in segs.size():
			var s: Dictionary = segs[i]
			if float(s.thick) <= 0.0:
				continue
			for p in band_pieces(k, s, segs[(i - 1 + segs.size()) % segs.size()], segs[(i + 1) % segs.size()]):
				_slab_piece(lvl, body, b, p)
				counts.wall += 1
	_emit(lvl, body, b, C_WALL)
	for p in round_railing(k):
		_slab_piece(lvl, body, null, p)
		_balustrade(_bal_buf(lvl), p.a, p.b, p.y0, float(p.y1) - float(p.y0))
		counts.railing += 1
	if _bal != null:
		_emit(lvl, body, _bal, C_BALUSTER)
		_bal = null


## The rotunda's railing (2: round the void, open where the bridge crosses) or
## the drum ledge's (the roof: open at the drop onto the bridge, link 17):
## 24 straight lengths on the circle. Pure.
static func round_railing(k: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if k != 2 and k != 3:
		return out
	var y := Storey.y(k)
	var gaps: Array[Vector2] = [LEDGE_GAP]
	if k == 2:
		gaps = [Vector2(0, 15), Vector2(165, 180)]
	else:
		# On the roof the cells kept round the void leave a floor ring inside the
		# railing: a second railing fences it off, open only over the bridge.
		for i in 48:
			for p in cut_span(Vector2(i * 7.5, (i + 1) * 7.5), [INNER_GAP] as Array[Vector2]):
				var a := GrandBankRooms.ROTUNDA_CENTRE + Vector2(cos(deg_to_rad(p.x)), sin(deg_to_rad(p.x))) * INNER_R
				var e := GrandBankRooms.ROTUNDA_CENTRE + Vector2(cos(deg_to_rad(p.y)), sin(deg_to_rad(p.y))) * INNER_R
				out.append({"a": a, "b": e, "y0": y, "y1": y + Level.EDGE_H, "ea": 0.03, "eb": 0.03, "thick": RAIL_T})
	var c := GrandBankRooms.ROTUNDA_CENTRE
	var rr := GrandBankRooms.ROTUNDA_R
	for i in 24:
		for p in cut_span(Vector2(i * 15.0, (i + 1) * 15.0), gaps):
			var a := c + Vector2(cos(deg_to_rad(p.x)), sin(deg_to_rad(p.x))) * rr
			var e := c + Vector2(cos(deg_to_rad(p.y)), sin(deg_to_rad(p.y))) * rr
			out.append({"a": a, "b": e, "y0": y, "y1": y + Level.EDGE_H, "ea": 0.03, "eb": 0.03, "thick": RAIL_T})
	return out


## One rotated box: a collider on `body`, its faces into `b`.
static func _slab_piece(lvl: Level, body: StaticBody3D, b: Arch.Buf, p: Dictionary) -> void:
	var a: Vector2 = p.a
	var e: Vector2 = p.b
	var dir := (e - a).normalized()
	var length := a.distance_to(e) + float(p.ea) + float(p.eb)
	var mid := a + dir * ((a.distance_to(e) + float(p.eb) - float(p.ea)) / 2.0)
	var h := float(p.y1) - float(p.y0)
	var centre := Vector3(mid.x, float(p.y0) + h / 2.0, mid.y)
	var size := Vector3(length, h, float(p.thick))
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	var md := Vector3(-dir.x if lvl.mirrored else dir.x, 0, dir.y)
	shape.transform = Transform3D(Basis(md, Vector3.UP, md.cross(Vector3.UP)), lvl._m(centre))
	body.add_child(shape)
	if b == null:
		return  # a collider only: its look is drawn some other way (a balustrade)
	var d3 := Vector3(dir.x, 0, dir.y)
	b.box(centre, size, Basis(d3, Vector3.UP, d3.cross(Vector3.UP)))


## The rotunda's balustrades (the bridge's sides, the round railings): stone.
const C_BALUSTER := Color(0.84, 0.8, 0.72)
static var _bal: Arch.Buf


static func _bal_buf(lvl: Level) -> Arch.Buf:
	if _bal == null:
		_bal = Arch.buf(lvl)
	return _bal


## Is `run` one of the bridge's sides over the rotunda (storey 2)? Pure.
static func _bridge_rail(k: int, run: Dictionary) -> bool:
	return k == 2 and run.along == "x" and (is_equal_approx(run.line, -12.0) or is_equal_approx(run.line, -10.0)) \
		and run.from >= -8.6 and run.to <= 8.6


## A balustrade from `a` to `b` (x, z) on floor `y`, `h` tall: a plinth, a top
## rail and turned balusters every 0.3 m. Visual.
static func _balustrade(buf: Arch.Buf, a: Vector2, e: Vector2, y: float, h: float) -> void:
	var length := a.distance_to(e)
	if length < 0.05:
		return
	var d := Vector3(e.x - a.x, 0, e.y - a.y) / length
	var basis := Basis(d, Vector3.UP, d.cross(Vector3.UP))
	var mid := Vector3((a.x + e.x) / 2.0, 0, (a.y + e.y) / 2.0)
	buf.box(mid + Vector3(0, y + 0.08, 0), Vector3(length, 0.16, 0.2), basis)
	buf.box(mid + Vector3(0, y + h - 0.07, 0), Vector3(length + 0.04, 0.14, 0.22), basis)
	var n := maxi(1, floori(length / 0.3))
	for i in n:
		var p := Vector3(a.x, 0, a.y) + d * (length * (i + 0.5) / n)
		buf.box(p + Vector3(0, y + 0.16 + (h - 0.3) / 2.0, 0), Vector3(0.09, h - 0.3, 0.09), basis)


## `b`'s triangles as one mesh on `body`, tagged with the storey being built.
static func _emit(lvl: Level, body: StaticBody3D, b: Arch.Buf, color: Color) -> void:
	if b.is_empty():
		return
	var mi := MeshInstance3D.new()
	mi.name = "Band"
	mi.mesh = b.to_mesh(lvl._mat(color))
	mi.set_meta("storey", _k)
	body.add_child(mi)
