class_name HSWalls
extends RefCounted
## High Street's wall dressing (#684, the art bible's walls): every face of
## every wall wears the Blender wall kit (tools/blender/build_hs_walls.py ->
## assets/models/high_street/hs_walls.glb) in its room's painted sheet
## (assets/textures/high_street/hs_wall_*.png):
##
## | Style | Rooms | The sheet |
## |---|---|---|
## | public | the hall, the café, loans, the mezzanine, the lounge, the deposit hall | jade plaster, a panelled wainscot, brass rails, a cream frieze and cornice |
## | staff | corridors, offices, stairs | slate paint over a boarded dado, a walnut rail |
## | works | kitchens, stores, the boiler and plant rooms | glazed brick, an oxblood tile band, cream brick |
## | vault | the vault level and its approaches | riveted plate, blued steel, brass |
## | bank_ground, bank_upper, parapet | the bank's street faces | jade faience on granite; ashlar with lit windows; the coping |
## | cafe_ground, cafe_upper | the café's street faces | red brick, cream dressings, lit windows |
## | roof | the roof's plant room and bulkhead | plain ashlar |
##
## A run is one room's side of a wall between two corners or doors (read off
## HSRooms and HSShell, the same table the shell is built from): the profile
## stretched along it, a raised panel per metre (public, vault), a window per
## two metres (upper storeys), pilasters and wall lamps on the long public walls,
## piers on the bank's front, a mitred piece on every outside corner, and at
## every doorway a casing: two jambs a face, a beam over it, a keystone.
##
## Visual only: no collider, no navmesh edge, nothing thicker than 0.17 m off a
## wall (a capsule's radius is more), and nothing lower than 2.75 m across a
## doorway. plan() is pure (unmirrored plan space); build() merges the pieces
## into one mesh per room and sheet. Without the kit's file the walls stay bare.

const KIT := "res://assets/models/high_street/hs_walls.glb"
const TEXTURES := "res://assets/textures/high_street/"
## Half a wall's thickness: a face stands this far off its grid line.
const T := Level.WALL_T / 2.0
## Rooms dressed as back-of-house whatever their access.
const WORKS: Array[String] = ["CAK", "FRZ", "BOI", "PLT", "BLK"]
## The café's rooms: their outside faces are the café's (CFU: its shut upper storey, #823).
const CAFE: Array[String] = ["CAF", "CAK", "FRZ", "CFU"]
## Rooms left rough, no sheet (none since #823's art pass gave the coal workings their own, OLD).
const ROUGH: Array[String] = []
## The old rooms under the café and their own styles (#823's art): the wine cellar's brick, the coal
## workings' rock and seam, the old tunnel's (a crawl: the foot of the same sheet). Their pieces are in
## the cellar and mine kit (OLD_KIT), not the walls'. The mine under the vault (#830: the incline's
## landing, the drift and the working under the vault) wears the workings' rock too.
const OLD := {"CEL": "cellar", "MIN": "mine", "TUN": "tunnel", "HED": "mine", "INC": "mine", "DRF": "mine", "UVL": "mine"}
const OLD_KIT := "res://assets/models/high_street/hs_cellar_mine.glb"
## Style -> [seg piece, corner piece, sheet, the pattern's period along the wall (m), the bay piece or ""].
const STYLES := {
	"public": ["seg_interior", "corner_interior", "hs_wall_public", 1.0, "bay_panel"],
	"staff": ["seg_interior", "corner_interior", "hs_wall_staff", 1.0, ""],
	"works": ["seg_interior", "corner_interior", "hs_wall_works", 1.0, ""],
	"vault": ["seg_interior", "corner_interior", "hs_wall_vault", 1.0, "bay_panel"],
	"bank_ground": ["seg_facade_ground", "corner_facade_ground", "hs_wall_bank_ground", 1.0, ""],
	"bank_upper": ["seg_facade_upper", "corner_facade_upper", "hs_wall_bank_upper", 2.0, "bay_window"],
	"cafe_ground": ["seg_facade_ground", "corner_facade_ground", "hs_wall_cafe_ground", 1.0, ""],
	"cafe_upper": ["seg_facade_upper", "corner_facade_upper", "hs_wall_cafe_upper", 2.0, "bay_window"],
	"roof": ["seg_facade_upper", "corner_facade_upper", "hs_wall_bank_upper", 0.0, ""],
	"parapet": ["seg_parapet", "corner_parapet", "hs_wall_bank_parapet", 1.0, ""],
	"cellar": ["seg_cellar", "", "hs_wall_cellar", 1.0, ""],
	"mine": ["seg_mine", "", "hs_wall_mine", 1.0, ""],
	"tunnel": ["seg_tunnel", "", "hs_wall_mine", 1.0, ""],
}
const TRIM := "hs_wall_trim"
const GLOW := "glow"
## The casing's strip on the trim sheet per style family (u shifts by 0.125 a strip).
const CASING := {"public": 0, "staff": 1, "works": 1, "vault": 3}
const CASING_STREET := 2
## A long public wall takes a pilaster about every this many metres, a lamp between each pair.
const PILASTER_EVERY := 4.0
const PILASTER_MIN := 7.0
const SCONCE_MIN := 3.0
const SCONCE_Y := 2.05
## The piers on the bank's ground-floor street faces.
const PIER_EVERY := 4.0
const PIER_MIN := 7.0
## A pier keeps this far (m, along the wall) from a street lamp or the flagpole standing against the bank's front.
const PIER_CLEAR := 0.7
## A run shorter than this share of its pattern takes the sheet's plain column.
const SHORT := 0.6
## Doorways that keep their own surround (the hall's glass door, HSHall; the vault door, HSVaultDoorArt) or stay rough (the tunnel's hatches).
const NO_CASING: Array = [["HAL", "ANT"], ["GTH", "VLT"], ["CEL", "MIN"], ["DRF", "UVL"]]
## Walls with something built along them (the tellers' counter): no pilasters or lamps. [storey, room, "h"/"v", line].
const PLAIN_WALLS: Array = [[0, "HAL", "h", -14], [-1, "DEP", "h", -18], [-1, "DEP", "h", -6]]  # #836: the deposit hall's furnished long walls
## Roughness per sheet (the glazed faces shine).
const ROUGHNESS := {"hs_wall_public": 0.55, "hs_wall_bank_ground": 0.5, "hs_wall_vault": 0.42, "hs_wall_works": 0.5,
	"hs_wall_cellar": 0.85, "hs_wall_mine": 0.88}
## How much of each sheet's painted value the material keeps (default DEFAULT_VALUE). The sheets are painted at
## the art bible's palette; the High Street profile (exposure 1.1, saturation 1.3) and the sun on the street
## lift them, so the faces in full sun keep the least.
const VALUE := {"hs_wall_public": 0.72, "hs_wall_staff": 0.8, "hs_wall_bank_ground": 0.6, "hs_wall_bank_upper": 0.64,
	"hs_wall_bank_parapet": 0.64, "hs_wall_cafe_ground": 0.74, "hs_wall_cafe_upper": 0.74, "hs_wall_trim": 0.8}
const DEFAULT_VALUE := 0.85
## How brightly the lit windows and the lamps' globes glow (above the art profile's bloom threshold).
const WINDOW_GLOW := 1.9
const LAMP_GLOW := 3.2

## The kit's pieces by name: {v, n, uv, i} arrays, read once.
static var _kit: Dictionary = {}
static var _kit_read := false
static var _materials: Dictionary = {}


static func uses_kit() -> bool:
	return ResourceLoader.exists(KIT)


## The style of the face a wall shows room `here` (a code, "" outside), `there` being the room behind it. "" = bare.
static func style(k: int, here: String, there: String, kind := "wall") -> String:
	var here_kind := "" if here == "" else String(HSRooms.room(here).kind)
	if here == "" or here_kind == HSRooms.OUTDOOR:
		if k < 0:
			return ""  # underground
		if kind == "parapet":
			return "parapet"
		if k >= HSRooms.HIGHEST:
			return "roof"
		var building := "cafe" if there in CAFE else "bank"
		return building + ("_ground" if k == 0 else "_upper")
	if kind == "wall" and OLD.has(here):
		if here != "CEL" and HSMineshaft.on():
			return ""  # #863: the mine's own rock stands in front of its walls (HSMineshaft)
		return OLD[here] if ResourceLoader.exists(OLD_KIT) else ("works" if here == "CEL" else "")
	if kind == "wall" and [there, here] in HSShell.WALLED_VOIDS:
		return "staff"  # a room walled off from a void (the security room, #847): the void's side is a staff wall too
	if here_kind != HSRooms.ROOM or kind != "wall" or here in ROUGH:
		return ""
	if here in WORKS:
		return "works"
	match String(HSRooms.room(here).access):
		HSRooms.PUBLIC:
			return "public"
		HSRooms.VAULT:
			return "vault"
	return "staff"


## What stands on the unit edge of storey k: "h" from (c, line) to (c + 1, line), "v" from (line, c) to (line, c + 1).
static func _edge(k: int, o: String, line: int, c: int, gaps: Dictionary) -> String:
	if o == "h":
		if gaps.has("h:%d:%d" % [c, line]):
			return ""
		return HSShell.edge_kind(k, HSRooms.room_at(k, c + 0.5, line - 0.5), HSRooms.room_at(k, c + 0.5, line + 0.5))
	if gaps.has("v:%d:%d" % [line, c]):
		return ""
	return HSShell.edge_kind(k, HSRooms.room_at(k, line - 0.5, c + 0.5), HSRooms.room_at(k, line + 0.5, c + 0.5))


static func _solid(kind: String) -> bool:
	return kind == "wall" or kind == "parapet"


static func _gap(o: String, line: int, c: int, gaps: Dictionary) -> bool:
	return gaps.has(("h:%d:%d" % [c, line]) if o == "h" else ("v:%d:%d" % [line, c]))


## The room on side `sgn` (-1 or 1) of the unit edge.
static func _room(k: int, o: String, line: int, c: int, sgn: int) -> String:
	if o == "h":
		return HSRooms.room_at(k, c + 0.5, line + sgn * 0.5)
	return HSRooms.room_at(k, line + sgn * 0.5, c + 0.5)


## A point from (along, across) on an "h" or "v" line.
static func _pt(o: String, along: float, across: float, y: float) -> Vector3:
	return Vector3(along, y, across) if o == "h" else Vector3(across, y, along)


static func _normal(o: String, sgn: int) -> Vector3:
	return Vector3(0, 0, sgn) if o == "h" else Vector3(sgn, 0, 0)


## Every run of storey k: {k, o, line, sgn, a, b (the run's ends along the line, trimmed), style, room,
## end_a, end_b ("corner_in", "corner_out", "door", "join", "end")}. Pure.
static func runs(k: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var gaps := HSShell.door_gaps(k)
	var p := HSRooms.PLAN
	var lo := {"h": int(p.position.x) - 1, "v": int(p.position.y) - 1}
	var hi := {"h": int(p.end.x) + 1, "v": int(p.end.y) + 1}
	for o: String in ["h", "v"]:
		var other := "v" if o == "h" else "h"
		for line in range(lo[other], hi[other] + 1):
			for sgn: int in [-1, 1]:
				var run_style := ""
				var run_room := ""
				var start := 0
				for c in range(lo[o], hi[o] + 2):
					var kind := _edge(k, o, line, c, gaps) if c <= hi[o] else ""
					var here := _room(k, o, line, c, sgn)
					var s := style(k, here, _room(k, o, line, c, -sgn), kind) if _solid(kind) else ""
					var key := s + "|" + here
					if key != run_style + "|" + run_room or s == "":
						if run_style != "":
							out.append(_run(k, o, line, sgn, start, c, run_style, run_room, gaps))
						run_style = s
						run_room = here
						start = c
	return out


static func _run(k: int, o: String, line: int, sgn: int, a: int, b: int, s: String, room: String, gaps: Dictionary) -> Dictionary:
	var ends: Array = []
	for at_b: bool in [false, true]:
		var corner := b if at_b else a  # the grid point the run ends on
		var beyond := b if at_b else a - 1  # the unit edge past it, on this line
		var other := "v" if o == "h" else "h"
		var near := line + (0 if sgn > 0 else -1)  # the crossing edge on this room's side
		var far := line + (-1 if sgn > 0 else 0)
		var kind := "end"
		if _solid(_edge(k, other, corner, near, gaps)):
			kind = "corner_in"
		elif _gap(o, line, beyond, gaps):
			kind = "door"
		elif _solid(_edge(k, o, line, beyond, gaps)):
			kind = "join"
		elif _solid(_edge(k, other, corner, far, gaps)):
			kind = "corner_out"
		ends.append(kind)
	var trim := {"corner_in": T, "door": 0.0, "join": 0.0, "corner_out": -T, "end": -T}
	return {"k": k, "o": o, "line": line, "sgn": sgn, "a": a + float(trim[ends[0]]), "b": b - float(trim[ends[1]]),
		"style": s, "room": room, "end_a": ends[0], "end_b": ends[1]}


## Every placement of the level: {piece, sheet, group, xf (Transform3D, unmirrored), un (u multiplier), us (u shift)}. Pure.
static func plan() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var corners := {}
	for k in range(HSRooms.LOWEST, HSRooms.HIGHEST + 1):
		for r: Dictionary in runs(k):
			_plan_run(out, corners, r)
		_plan_heads(out, k)
	return out


static func _group(r: Dictionary) -> String:
	return String(r.room) if r.room != "" and not String(r.style).contains("_") and r.style != "roof" and r.style != "parapet" \
		else "out%d%s%d" % [r.k, r.o, r.line]


static func _plan_run(out: Array[Dictionary], corners: Dictionary, r: Dictionary) -> void:
	var st: Array = STYLES[r.style]
	var length: float = r.b - r.a
	if length < 0.05:
		return
	var o: String = r.o
	var sgn: int = r.sgn
	var y := Storey.y(int(r.k))
	var n := _normal(o, sgn)
	var along := Vector3.UP.cross(n)  # the pieces' local x
	var forward := (along.x + along.z) > 0.0  # local x runs up the line's coordinate
	var face: float = r.line + sgn * T
	var group := _group(r)
	var basis := Basis(along, Vector3.UP, n)
	var from := float(r.a) if forward else float(r.b)  # where local x = 0
	var dir := 1.0 if forward else -1.0
	var origin := _pt(o, from, face, y)
	var period := float(st[3])
	var count := maxi(1, roundi(length / period)) if period > 0.0 else 0
	var short := period <= 0.0 or length < SHORT * period
	out.append({"piece": st[0], "sheet": st[2], "group": group,
		"xf": Transform3D(basis * Basis.from_scale(Vector3(length, 1, 1)), origin), "un": 0.0 if short else count * period, "us": 0.0})
	if st[4] != "" and not short:
		var step := length / count
		for i in count:
			out.append({"piece": st[4], "sheet": st[2], "group": group,
				"xf": Transform3D(basis * Basis.from_scale(Vector3(step / period, 1, 1)), origin + along * step * i), "un": 1.0, "us": i * period * 0.25})
	# Outside corners: one mitred piece each (both runs find it).
	for at_b: bool in [false, true]:
		var kind: String = r.end_b if at_b else r.end_a
		var end: float = r.b if at_b else r.a
		var grid := roundf(end + (T if at_b else -T)) if kind == "corner_out" else end
		if kind == "corner_out":
			var n2 := _pt(o, 1.0 if at_b else -1.0, 0.0, 0.0)  # the other face's normal: on past the run's end
			var at := _pt(o, end, face, y)
			var ck := "%d:%s:%s" % [r.k, at.snapped(Vector3.ONE * 0.01), r.style]
			if not corners.has(ck):
				corners[ck] = true
				var z_axis := n if Vector3.UP.cross(n).is_equal_approx(n2) else n2
				out.append({"piece": st[1], "sheet": st[2], "group": group,
					"xf": Transform3D(Basis(Vector3.UP.cross(z_axis), Vector3.UP, z_axis), at), "un": 1.0, "us": 0.0})
		elif (kind == "door" or kind == "end") and r.style != "parapet" and _casing_at(int(r.k), o, int(r.line), int(grid), at_b):
			# A jamb on this face: from the opening's edge onto the wall.
			var into := -1.0 if at_b else 1.0  # along the line, into the run
			var flip := (into * dir) < 0.0
			var jb := basis * Basis.from_scale(Vector3(-1.0 if flip else 1.0, 1, 1))
			var variant := int(CASING.get(r.style, CASING_STREET))
			out.append({"piece": "jamb", "sheet": TRIM, "group": group, "xf": Transform3D(jb, _pt(o, end, face, y)), "un": 1.0, "us": variant * 0.125})
	# Pilasters and lamps on the long public walls; piers on the bank's ground-floor faces.
	if _is_plain(r):
		return
	if r.style == "public":
		if length >= PILASTER_MIN:
			var m := roundi(length / PILASTER_EVERY)
			for i in range(1, m):
				var j := roundi(float(i) * count / m)
				out.append({"piece": "pilaster", "sheet": TRIM, "group": group, "xf": Transform3D(basis, origin + along * (length * j / count)), "un": 1.0, "us": 0.0})
		if length >= SCONCE_MIN:
			var bays := maxi(1, roundi(length / PILASTER_EVERY)) if length >= PILASTER_MIN else 1
			for i in bays:
				var j0 := roundi(float(i) * count / bays)
				var j1 := roundi(float(i + 1) * count / bays)
				var at := origin + along * (length * (j0 + j1) / 2.0 / count) + Vector3(0, SCONCE_Y, 0) + n * 0.012
				out.append({"piece": "sconce_body", "sheet": TRIM, "group": group, "xf": Transform3D(basis, at), "un": 1.0, "us": 0.0})
				out.append({"piece": "sconce_glow", "sheet": GLOW, "group": group, "xf": Transform3D(basis, at), "un": 1.0, "us": 0.0})
	elif r.style == "bank_ground" and length >= PIER_MIN:
		var m := roundi(length / PIER_EVERY)
		for i in range(1, m):
			var j := roundi(float(i) * count / m)
			if o == "h" and int(r.line) == 0:  # a post in the way: a panel along, either side, or no pier
				var free := -1
				for c: int in [j, j + 1, j - 1]:
					if free < 0 and c > 0 and c < count and _clear_of_posts((origin + along * (length * c / count)).x):
						free = c
				if free < 0:
					continue
				j = free
			out.append({"piece": "pier", "sheet": TRIM, "group": group, "xf": Transform3D(basis, origin + along * (length * j / count)), "un": 1.0, "us": 0.0})


## Is x on the bank's front (z 0) clear of the street's posts (HSStreet's lamps and flagpole)?
static func _clear_of_posts(x: float) -> bool:
	for post: float in HSStreet.LAMP_XS:
		if absf(x - post) < PIER_CLEAR:
			return false
	return absf(x - HSStreet.FLAG_X) >= PIER_CLEAR


static func _is_plain(r: Dictionary) -> bool:
	for w: Array in PLAIN_WALLS:
		if int(w[0]) == int(r.k) and w[1] == r.room and w[2] == r.o and int(w[3]) == int(r.line):
			return true
	return false


## The door whose gap ends at grid point `corner` of the line (the gap lying before it if `gap_after` is false...).
static func _door_at(k: int, o: String, line: int, cell: int) -> Array:
	for d: Array in HSRooms.DOORS:
		if int(d[0]) != k:
			continue
		var span := HSShell.door_span(d)
		var at: Vector2 = d[3]
		var along_z: bool = span[2]
		if along_z != (o == "v"):
			continue
		if roundi(at.x if along_z else at.y) != line:
			continue
		if cell >= int(span[0]) and cell < int(span[0]) + int(span[1]):
			return d
	return []


## Does the doorway beside grid point `corner` (past the run's end) take a casing?
static func _casing_at(k: int, o: String, line: int, corner: int, at_b: bool) -> bool:
	var d := _door_at(k, o, line, corner if at_b else corner - 1)
	return not d.is_empty() and cased(d)


## Does door `d` (an HSRooms.DOORS row) take a casing? Not the glass door (its own surround), not a tunnel hatch,
## not a gap in a railing or a parapet.
static func cased(d: Array) -> bool:
	for pair: Array in NO_CASING:
		if (d[1] == pair[0] and d[2] == pair[1]) or (d[1] == pair[1] and d[2] == pair[0]):
			return false
	for code: String in [d[1], d[2]]:
		if code != "" and HSRooms.room(code).kind == HSRooms.CRAWL:
			return false
	return HSShell.edge_kind(int(d[0]), d[1], d[2]) == "wall"


## The casing strip for a doorway between two rooms: the street's if one side is outdoors, else the grander side's.
static func head_variant(k: int, a: String, b: String) -> int:
	var sa := style(k, a, b)
	var sb := style(k, b, a)
	for s: String in [sa, sb]:
		if not CASING.has(s):
			return CASING_STREET
	for s: String in ["public", "vault", "staff", "works"]:
		if sa == s or sb == s:
			return int(CASING[s])
	return CASING_STREET


static func _plan_heads(out: Array[Dictionary], k: int) -> void:
	for d: Array in HSRooms.DOORS:
		if int(d[0]) != k or not cased(d):
			continue
		var span := HSShell.door_span(d)
		var at: Vector2 = d[3]
		var o := "v" if span[2] else "h"
		var line := roundf(at.x if span[2] else at.y)
		var y := Storey.y(k)
		var n := _normal(o, 1)
		var along := Vector3.UP.cross(n)
		var forward := (along.x + along.z) > 0.0
		var a := float(span[0])
		var w := float(span[1])
		var variant := head_variant(k, d[1], d[2])
		var group := "doors%d" % k
		out.append({"piece": "head", "sheet": TRIM, "group": group,
			"xf": Transform3D(Basis(along, Vector3.UP, n) * Basis.from_scale(Vector3(w, 1, 1)), _pt(o, a if forward else a + w, line, y)),
			"un": 1.0, "us": variant * 0.125})
		for sgn: int in [-1, 1]:
			var kn := _normal(o, sgn)
			out.append({"piece": "key", "sheet": TRIM, "group": group,
				"xf": Transform3D(Basis(Vector3.UP.cross(kn), Vector3.UP, kn), _pt(o, a + w / 2.0, line + sgn * T, y)), "un": 1.0, "us": variant * 0.125})


# --- The scene build -----------------------------------------------------------------------------

## Dresses `lvl`'s walls. Returns the stats: {placed (the plan), pieces (name -> count), meshes, triangles}.
static func build(lvl: Level) -> Dictionary:
	var stats := {"placed": [], "pieces": {}, "meshes": 0, "triangles": 0}
	_read_kit()
	if _kit.is_empty():
		return stats
	var placed := plan()
	stats.placed = placed
	var root := Node3D.new()
	root.name = "WallDressing"  # i18n-ignore (a node name)
	lvl.add_child(root, true)
	var chunks := {}  # "group|sheet" -> {v, n, uv, i}
	for p: Dictionary in placed:
		var piece: Dictionary = _kit.get(p.piece, {})
		if piece.is_empty():
			continue
		stats.pieces[p.piece] = int(stats.pieces.get(p.piece, 0)) + 1
		var key := "%s|%s" % [p.group, p.sheet]
		if not chunks.has(key):
			chunks[key] = {"v": PackedVector3Array(), "n": PackedVector3Array(), "uv": PackedVector2Array(), "i": PackedInt32Array()}
		_append(chunks[key], piece, p.xf, float(p.un), float(p.us), lvl.mirrored)
	for key: String in chunks:
		var c: Dictionary = chunks[key]
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = c.v
		arrays[Mesh.ARRAY_NORMAL] = c.n
		arrays[Mesh.ARRAY_TEX_UV] = c.uv
		arrays[Mesh.ARRAY_INDEX] = c.i
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		mesh.surface_set_material(0, material(key.get_slice("|", 1)))
		var mi := MeshInstance3D.new()
		mi.name = "Walls_" + key.replace("|", "_")
		mi.mesh = mesh
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.set_meta("no_batch", true)
		root.add_child(mi, true)
		stats.meshes += 1
		stats.triangles += c.i.size() / 3
	print("[hs-walls] %d pieces in %d meshes, %d triangles" % [placed.size(), stats.meshes, stats.triangles])
	return stats


## Appends `piece` at `xf` (unmirrored) to chunk `c`, its u scaled and shifted, flipped across x if `mirrored`.
static func _append(c: Dictionary, piece: Dictionary, xf: Transform3D, un: float, us: float, mirrored: bool) -> void:
	var full := xf
	if mirrored:
		full = Transform3D(Basis.from_scale(Vector3(-1, 1, 1)), Vector3.ZERO) * xf
	var nb := full.basis.inverse().transposed()
	var base: int = c.v.size()
	var verts: PackedVector3Array = piece.v
	var norms: PackedVector3Array = piece.n
	var uvs: PackedVector2Array = piece.uv
	for i in verts.size():
		c.v.append(full * verts[i])
		c.n.append((nb * norms[i]).normalized())
		c.uv.append(Vector2(uvs[i].x * un + us, uvs[i].y))
	var idx: PackedInt32Array = piece.i
	var turned := full.basis.determinant() < 0.0
	for t in range(0, idx.size(), 3):
		c.i.append(base + idx[t])
		c.i.append(base + idx[t + 2 if turned else t + 1])
		c.i.append(base + idx[t + 1 if turned else t + 2])


## The material for a sheet (or the lamps' glow), made once.
static func material(sheet: String) -> StandardMaterial3D:
	if _materials.has(sheet):
		return _materials[sheet]
	var m := StandardMaterial3D.new()
	if sheet == GLOW:
		m.albedo_color = Color(1.0, 0.9, 0.7)
		m.emission_enabled = true
		m.emission = Color(1.0, 0.8, 0.5)
		m.emission_energy_multiplier = LAMP_GLOW
	else:
		m.albedo_texture = _texture(sheet)
		var value := float(VALUE.get(sheet, DEFAULT_VALUE))
		m.albedo_color = Color(value, value, value)
		m.roughness = float(ROUGHNESS.get(sheet, 0.7))
		var glow := _texture(sheet + "_glow")
		if glow != null:
			m.emission_enabled = true
			m.emission_texture = glow
			m.emission = Color.BLACK  # the picture alone: black off the windows
			m.emission_operator = BaseMaterial3D.EMISSION_OP_ADD
			m.emission_energy_multiplier = WINDOW_GLOW
	_materials[sheet] = m
	return m


static func _texture(file: String) -> Texture2D:
	var path := TEXTURES + file + ".png"
	return load(path) as Texture2D if ResourceLoader.exists(path) else null


static func _read_kit() -> void:
	if _kit_read:
		return
	_kit_read = true
	if not uses_kit():
		return
	_read_file(KIT)
	if ResourceLoader.exists(OLD_KIT):
		_read_file(OLD_KIT)


## One file's wall__<piece> meshes into _kit.
static func _read_file(path: String) -> void:
	var packed := load(path) as PackedScene
	if packed == null:
		return
	var root: Node = packed.instantiate()
	for mi: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		var bits := mi.name.split("__")
		if bits.size() != 2 or bits[0] != "wall" or mi.mesh == null or mi.mesh.get_surface_count() < 1:
			continue
		var arrays: Array = mi.mesh.surface_get_arrays(0)
		var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var idx := PackedInt32Array()
		if arrays[Mesh.ARRAY_INDEX] != null:
			idx = arrays[Mesh.ARRAY_INDEX]
		else:
			for i in verts.size():
				idx.append(i)
		var uvs := PackedVector2Array()
		if arrays[Mesh.ARRAY_TEX_UV] != null:
			uvs = arrays[Mesh.ARRAY_TEX_UV]
		else:
			uvs.resize(verts.size())
		_kit[bits[1]] = {"v": verts, "n": arrays[Mesh.ARRAY_NORMAL], "uv": uvs, "i": idx}
	root.free()
