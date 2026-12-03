class_name GBCurvedWalls
extends RefCounted
## The Grand Bank's curved and angled walls, dressed (#431). The polish pass
## (GBPolish) and the colour bands (GBDressing) only follow axis-aligned wall
## runs, so the round south-west corner (the cafe on G, the trading floor's
## curve on 1, the boardroom on 2), the chamfers, the angled east side and the
## drum round the atrium (the roof's ledge inside the dome) stood bare. This
## gives them the straight walls' treatment, from the same tables:
## - **wainscot, dado rail, picture rail and frieze** in the district's colours
##   (GBDressing.BANDS), as chords of at most CHORD m that follow the curve;
## - **the mood's wall pieces** (GBPolish.MOODS: pictures, sconces, notices,
##   charts...), a radiator under each on these outer walls, a noticeboard in
##   the offices and a bench in the public and executive rooms, each flush on
##   its own facet (turned to it; the sagitta of a 1.8 m bench on the r 10.5
##   curve is 4 cm);
## - doors and windows in these walls (GBShell.band_gaps) stay clear, and every
##   piece keeps clear of whatever the polish pass already put there
##   (GBPolish.Taken). The benches are the only solids: each passes
##   GBPolish.clear (no way in, patrol, person, door, stair or spawn).
## Visual pieces batch with the polish pass's areas (no node each). Pure data
## in, pure placement out: `last_rows` records what went where for the tests.

const CHORD := 1.0
## The walls are built of straight chords of at most 1 m on the curve: a chord's
## middle stands about 1 cm in from the true circle, so the dressing does too.
const FACE_IN := 0.02
## How far proud of the face the bands sit (m).
const BAND_PROUD := 0.006
const RAIL_PROUD := 0.03
## Heights over the floor: wainscot top and dado rail, picture rail, frieze.
const DADO := GBDressing.DADO_H
const PICTURE_RAIL := Vector2(2.5, 2.56)
const FRIEZE := GBDressing.FRIEZE
## A bench stands this far off its wall (clear of the drum's skirting).
const BENCH_GAP := 0.24
## The drum ledge's skirting: [height, how far proud] (m).
const SKIRTING := Vector2(0.42, 0.2)
## Pieces along a face (m apart), and how far in from its ends and gaps.
const EVERY := 3.4
const END := 0.8
## The drum round the atrium (the roof's ledge, storey 3): its inner face.
const DRUM_K := 3
## Half a lunette's width along the drum, with a margin (m).
const LUNETTE_HALF := 0.95

## The last build's rows: [k, kind, face point (Vector3, unmirrored), yaw (rad), inward (Vector3)].
static var last_rows: Array = []
## The last build's band chords: [k, a (Vector3), b (Vector3), inward] (unmirrored, on the face).
static var last_chords: Array = []


## Every non-axis face to dress: [{k, seg (outline segment or the drum), length,
## gaps (Array[Vector2]), point (Callable t -> Vector2 on the face), inward
## (Callable t -> Vector2)}]. Pure.
static func faces() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for k: int in GrandBankRooms.OUTLINE_KS:
		for s: Dictionary in GrandBankRooms.outline():
			if float(s.thick) <= 0.0:
				continue
			var gv: Array[Vector2] = []
			for gp in GBShell.band_gaps(k, s):
				gv.append(Vector2(gp.from, gp.to))
			out.append({"k": k, "seg": s, "length": GrandBankRooms.seg_length(s), "gaps": gv})
	# The drum: a ring round the atrium on the roof, its door at DRUM_DOOR (degrees).
	var drum := {"kind": "arc", "c": GrandBankRooms.ROTUNDA_CENTRE, "r": GBSilhouette.DRUM_R, "from": 0.0, "to": 360.0,
		"thick": GBSilhouette.DRUM_T, "drum": true}
	var dr: float = GBSilhouette.DRUM_R
	var door := GBSilhouette.DRUM_DOOR
	var dgaps: Array[Vector2] = [Vector2(deg_to_rad(door.x) * dr, deg_to_rad(door.y) * dr)]
	for i in 8:  # the drum's eight lit lunettes (GBSilhouette._great_dome): 1.5 m frames
		var t := deg_to_rad(22.5 + i * 45.0) * dr
		dgaps.append(Vector2(t - LUNETTE_HALF, t + LUNETTE_HALF))
	dgaps.sort_custom(func(x: Vector2, y: Vector2) -> bool: return x.x < y.x)
	out.append({"k": DRUM_K, "seg": drum, "length": TAU * dr, "gaps": dgaps})
	return out


## The face's point `t` m along segment `s` and the way into the room there:
## [point (Vector2), inward (Vector2)]. The face is the segment's centre line
## moved half its thickness inwards. Pure.
static func face_at(s: Dictionary, t: float) -> Array:
	var centre := GBShell.seg_point(s, t) if not s.get("drum", false) else \
		(s.c as Vector2) + Vector2(cos(t / float(s.r)), sin(t / float(s.r))) * float(s.r)
	var inward: Vector2
	if s.kind == "arc":
		inward = ((s.c as Vector2) - centre).normalized()
		if not s.get("drum", false) and not GrandBankRooms.in_outline(centre.x + inward.x, centre.y + inward.y):
			inward = -inward
	else:
		var d := ((s.b as Vector2) - (s.a as Vector2)).normalized()
		inward = Vector2(-d.y, d.x)
		if not GrandBankRooms.in_outline(centre.x + inward.x * 1.5, centre.y + inward.y * 1.5):
			inward = -inward
	return [centre + inward * (float(s.thick) / 2.0 + FACE_IN), inward]


## The room (a GrandBankRooms room dictionary) a face looks into at `p`, and
## its mood ("" to leave it bare). The drum's ledge reads as public. Pure.
static func mood_at(k: int, p: Vector2, inward: Vector2) -> Array:
	var q := p + inward * 0.6
	var code := GrandBankRooms.room_at(k, q.x, q.y)
	for room in GrandBankRooms.rooms_on(k):
		if room.code == code:
			if k == DRUM_K:
				return [room, "public"]
			return [room, GBPolish.mood_of(room)]
	return [{}, "public" if k == DRUM_K else ""]


static func build(lvl: GrandBankLevel, areas: Dictionary, taken: GBPolish.Taken) -> int:
	last_rows = []
	last_chords = []
	var count := 0
	var turn := 0
	for f in faces():
		var k: int = f.k
		var s: Dictionary = f.seg
		var base := Storey.y(k)
		for span in GBShell.cut_span(Vector2(0, float(f.length)), f.gaps):
			if span.y - span.x < 0.3:
				continue
			# The bands, chord by chord.
			var n := maxi(1, ceili((span.y - span.x) / CHORD))
			for i in n:
				var t0 := lerpf(span.x, span.y, float(i) / n)
				var t1 := lerpf(span.x, span.y, float(i + 1) / n)
				var fa: Array = face_at(s, t0)
				var fb: Array = face_at(s, t1)
				var mid: Array = face_at(s, (t0 + t1) / 2.0)
				var mood: Array = mood_at(k, mid[0], mid[1])
				if mood[1] == "":
					continue
				var district: String = mood[0].get("district", "D2") if not mood[0].is_empty() else "D2"
				count += _bands(lvl, areas, k, district, fa[0], fb[0], mid[1], base)
			# The pieces, every EVERY m, clear of the span's ends (doors, corners).
			var m := floori((span.y - span.x - END * 2.0) / EVERY) + 1
			for i in maxi(0, m):
				var t := span.x + (span.y - span.x) * (i + 0.5) / maxf(m, 1)
				var fp: Array = face_at(s, t)
				var mood: Array = mood_at(k, fp[0], fp[1])
				if mood[1] == "":
					continue
				var district: String = mood[0].get("district", "D2") if not mood[0].is_empty() else "D2"
				var kinds: Array = GBPolish.MOODS[mood[1]].wall
				var kind: String = kinds[turn % kinds.size()]
				turn += 1
				count += _piece(lvl, areas, taken, k, district, kind, fp, base, turn)
				# Low on the same facet: a radiator (outer walls), or in public and
				# executive rooms every other one a bench; in offices a noticeboard
				# beside it where there's room.
				if k != DRUM_K:
					count += _piece(lvl, areas, taken, k, district, "radiator", fp, base, turn)
				if mood[1] in ["public", "exec"] and turn % 2 == 0:
					count += _bench(lvl, areas, taken, k, district, fp, base)
				elif mood[1] in ["office", "service"] and span.y - span.x > EVERY * 1.5 and turn % 2 == 0:
					var t2 := clampf(t + 1.6, span.x + END, span.y - END)
					count += _piece(lvl, areas, taken, k, district, "noticeboard", face_at(s, t2), base, turn)
	return count


## The four bands on one chord a-b (unmirrored floor points on the face). Returns 1.
static func _bands(lvl: Level, areas: Dictionary, k: int, district: String, a: Vector2, b: Vector2, inward: Vector2, base: float) -> int:
	var cols: Array = GBDressing.BANDS.get(district, [Color(0.55, 0.5, 0.42), Color(0.3, 0.26, 0.2)])
	var area := "%d:%s" % [k, district]
	var parts: Dictionary = areas.get_or_add(area, {})
	var along := Vector3(b.x - a.x, 0, b.y - a.y)
	var len := along.length()
	if len < 0.02:
		return 0
	var x := along / len
	var z := Vector3(inward.x, 0, inward.y)
	var basis := Basis(x, Vector3.UP, z)
	var mid := Vector3((a.x + b.x) / 2.0, 0, (a.y + b.y) / 2.0)
	var top := base + (Level.WALL_H if k != DRUM_K else GBSilhouette.DRUM_TOP - base)
	# [y0, y1, colour index, proud]: wainscot, dado rail, picture rail, frieze.
	var spans := [[0.0, DADO, 0, BAND_PROUD], [DADO - 0.03, DADO + 0.05, 1, RAIL_PROUD], [PICTURE_RAIL.x, PICTURE_RAIL.y, 1, RAIL_PROUD],
		[FRIEZE.x, FRIEZE.y, 0, BAND_PROUD]]
	if k == DRUM_K:
		# The ledge's stone curb runs along the drum's foot and poked through the
		# wainscot between chords (review, #431): a deep skirting covers it.
		spans.append([0.0, SKIRTING.x, 1, SKIRTING.y])
	for sp: Array in spans:
		var y0: float = base + float(sp[0])
		var y1: float = minf(base + float(sp[1]), top)
		if y1 - y0 < 0.02:
			continue
		var proud: float = sp[3]
		var c := mid + z * proud / 2.0 + Vector3(0, (y0 + y1) / 2.0, 0)
		var mat := Arch.mat(cols[int(sp[2])], 0.7)
		Arch.part(lvl, parts, mat).box(c, Vector3(len + 0.02, y1 - y0, proud), basis)  # 1 cm past each end: no seam at a joint
	last_chords.append([k, Vector3(a.x, base, a.y), Vector3(b.x, base, b.y), z])
	return 1


## A wall piece flush on the facet at `fp` ([point, inward]); 1 if it fitted.
static func _piece(lvl: GrandBankLevel, areas: Dictionary, taken: GBPolish.Taken, k: int, district: String, kind: String, fp: Array,
		base: float, variant: int) -> int:
	var p: Vector2 = fp[0]
	var inward: Vector2 = fp[1]
	var at := Vector3(p.x, base, p.y)
	var box := _box(kind, at, inward)
	if not clear_of(taken, box):
		return 0
	taken.add(box)
	var yaw := atan2(inward.x, inward.y)
	var lift := float(GBFurniture.KINDS[kind].get("y", 0.0)) if GBFurniture.KINDS.has(kind) else 0.0
	GBPolish.place(lvl, areas, k, district, kind, at + Vector3(inward.x, 0, inward.y) * 0.004 + Vector3(0, lift, 0), yaw, variant)
	last_rows.append([k, kind, at, yaw, Vector3(inward.x, 0, inward.y)])
	return 1


## A bench against the facet: a solid, only where GBPolish.clear allows it.
static func _bench(lvl: GrandBankLevel, areas: Dictionary, taken: GBPolish.Taken, k: int, district: String, fp: Array, base: float) -> int:
	var p: Vector2 = fp[0]
	var inward: Vector2 = fp[1]
	var size: Vector3 = GBFurniture.KINDS.bench.size
	var centre := p + inward * (size.z / 2.0 + BENCH_GAP)
	var at := Vector3(centre.x, base, centre.y)
	var box := _box("bench", Vector3(p.x, base, p.y), inward)
	var row := [k, "", "bench", centre.x, centre.y, 0.0, district]
	if not clear_of(taken, box) or not GBPolish.clear(row, box):
		return 0
	taken.add(box)
	var yaw := atan2(inward.x, inward.y)
	GBPolish.place(lvl, areas, k, district, "bench", at, yaw)
	_solid(lvl, k, district, at, yaw, size)
	last_rows.append([k, "bench", Vector3(p.x, base, p.y), yaw, Vector3(inward.x, 0, inward.y)])
	return 1


## Is `box` (grown 5 cm) clear of everything in `taken` but the walls
## themselves? A curved wall's chords are small boxes the polish pass keeps
## (their bounds reach past the face at a slant); anything full height is a
## wall, not a thing on one.
const WALL_TALL := 2.4
static func clear_of(taken: GBPolish.Taken, box: AABB) -> bool:
	var g := box.grow(0.05)
	var cell := GBPolish.Taken.CELL
	for x in range(floori(g.position.x / cell), floori(g.end.x / cell) + 1):
		for z in range(floori(g.position.z / cell), floori(g.end.z / cell) + 1):
			for t: AABB in taken.cells.get(Vector2i(x, z), []):
				if t.size.y < WALL_TALL and g.intersects(t):
					return false
	return true


## The axis-aligned box (unmirrored) round `kind` set on the face at `at`, facing
## `inward`: its footprint turned to the facet, as deep as it stands proud. Pure.
static func _box(kind: String, at: Vector3, inward: Vector2) -> AABB:
	var s: Vector3 = GBPolishKit.KINDS[kind].size if GBPolishKit.KINDS.has(kind) else GBFurniture.KINDS[kind].size
	var lo := 0.0
	var hi := s.y
	if GBPolishKit.KINDS.has(kind) and kind != "bench":
		var wb := GBPolish.wall_box(kind, at, Vector3(0, 0, 1))
		lo = wb.position.y - at.y
		hi = wb.end.y - at.y
	elif GBFurniture.KINDS.has(kind):
		lo = float(GBFurniture.KINDS[kind].get("y", 0.0))
		hi = lo + s.y
	var x := Vector2(inward.y, -inward.x)  # along the face
	var half_w := s.x / 2.0
	var depth := s.z if kind == "bench" else GBPolishKit.WALL_PROUD
	var corners: Array[Vector2] = []
	for u in [-half_w, half_w]:
		for v in [0.0, depth + (BENCH_GAP if kind == "bench" else 0.0)]:
			corners.append(Vector2(at.x, at.z) + x * u + inward * v)
	var mn := corners[0]
	var mx := corners[0]
	for c in corners:
		mn = Vector2(minf(mn.x, c.x), minf(mn.y, c.y))
		mx = Vector2(maxf(mx.x, c.x), maxf(mx.y, c.y))
	return AABB(Vector3(mn.x, at.y + lo, mn.y), Vector3(mx.x - mn.x, hi - lo, mx.y - mn.y))


## The bench's collider: a turned box in a body per storey and district under
## the navmesh region, so guards path round it (the furniture's rule).
static func _solid(lvl: GrandBankLevel, k: int, district: String, at: Vector3, yaw: float, size: Vector3) -> void:
	var key := "CurvedWallSolids%d%s" % [k, district]
	var body := lvl._nav.get_node_or_null(key.replace("-", "B")) as StaticBody3D
	if body == null:
		body = StaticBody3D.new()
		body.name = key.replace("-", "B")
		body.set_meta("no_paint", true)
		lvl._nav.add_child(body, true)
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = size
	cs.shape = sh
	cs.position = lvl._m(at + Vector3(0, size.y / 2.0, 0))
	cs.rotation.y = -yaw if lvl.mirrored else yaw
	body.add_child(cs)
