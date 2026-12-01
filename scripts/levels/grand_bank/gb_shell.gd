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
		return {GrandBankRooms.ROOM: "wall", GrandBankRooms.SHAFT: "wall", GrandBankRooms.OPEN: "parapet"}.get(r.kind, "")
	var ka: String = all[a].kind
	var kb: String = all[b].kind
	if ka == GrandBankRooms.VOID or kb == GrandBankRooms.VOID:
		return "railing"
	if ka == GrandBankRooms.OPEN and kb == GrandBankRooms.OPEN:
		return ""
	for e: Array in GrandBankRooms.LOW_EDGES:
		if int(e[0]) == k and ((e[1] == all[a].code and e[2] == all[b].code) or (e[2] == all[a].code and e[1] == all[b].code)):
			return e[3]
	return "wall"


## Every run of edge on storey `k`: [{kind, along ("x"/"z"), line, from, to}],
## merged along each grid line, door gaps not yet cut. Pure (given the table).
static func edge_runs(k: int) -> Array[Dictionary]:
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
			if kind != "":
				var key := "%s|x|%d" % [kind, z]
				if not units.has(key):
					units[key] = []
				units[key].append(x)
	for x in range(x0, x1 + 1):  # walls along z, on the line x
		for z in range(z0, z1):
			var kind := edge_kind(k, g.get(Vector2i(x - 1, z), -1), g.get(Vector2i(x, z), -1))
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
			out.append({"kind": parts[0], "along": parts[1], "line": float(parts[2]), "from": float(a), "to": float(prev + 1)})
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
		var span := Vector2(run.from - half, run.to + half)
		var doors: Array[Dictionary] = []
		for d in doors_on(k, run.along, run.line):
			if d.span.y > span.x and d.span.x < span.y:
				doors.append(d)
		var gaps: Array[Vector2] = []
		for d in doors:
			gaps.append(d.span)
		for p in cut_span(span, gaps):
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
			elif kind == "railing" and opts.get("low_rail", false):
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
	for r in GrandBankRooms.rooms_on(k):
		if r.kind in [GrandBankRooms.VOID, GrandBankRooms.SHAFT]:
			continue
		var color: Color = GrandBankRooms.DISTRICT_COLOR.get(r.district, Level.C_FLOOR)
		for rect: Rect2 in r.rects:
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
