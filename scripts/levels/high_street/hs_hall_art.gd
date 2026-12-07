class_name HSHallArt
extends RefCounted
## The hall's stand-ins from layout pass 2 (#847) in the hall's own green and gold
## (#856; tools/blender/build_hs_public_props_6.py -> hs_public_props_6.glb):
## - the six columns under the mezzanine's walks (HSHall's HallColumn boxes): a
##   marble pillar with a jade inlay and a jade and brass capital, on the same node;
## - the grand stair's closed base (HallStairBase): its two raking sides panelled
##   in jade and brass over a green marble plinth, its back with the cleaners'
##   cupboard door, on the same node;
## - the mezzanine's balcony edge round the atrium: a fascia along every railed
##   edge (a jade frieze between brass beads, hanging as a beam's face under the
##   walk), a coping where a wall stands under the edge (the tellers' counter's),
##   and a block where the walk turns an outside corner (the stair's notch).
## Visual only: no collider, name or position changes; without the kit's kinds
## the stand-ins stay. Call after HSHall.build and HSRailings.build.

const COLUMN := "hall_column"
const BASE_SIDE := "stair_base_side"
const BASE_BACK := "stair_base_back"
const BASE_TOP := "stair_base_top"
const FASCIA := "mezz_fascia"
const COPING := "mezz_fascia_wall"
const CORNER := "mezz_fascia_corner"
## The fascia stands this proud of the slab's edge (its kind's depth): a run along z stops this short of a
## corner where a run along x passes (a butt joint, not two fascias through each other).
const FASCIA_DEPTH := 0.075
const COPING_DEPTH := 0.24
## The side panel as modelled: its run and its height (HSHall.base_points() gives the real ones; it is stretched to them).
const SIDE_RUN := 10.0
const SIDE_H := 3.446
const BACK_W := 3.0
## The storey whose railed edges onto the atrium get the fascia.
const MEZZANINE := 1
const VOID_CODE := "ATR"

static var last_counts := {}


static func build(lvl: HighStreetLevel) -> Dictionary:
	var counts := {"columns": 0, "base": 0, "fascia": 0, "coping": 0, "corners": 0, "meshes": 0, "triangles": 0}
	last_counts = counts
	if HSRailings.greybox_only:
		return counts
	_columns(lvl, counts)
	_stair_base(lvl, counts)
	_fascia(lvl, counts)
	for mi in HSArtProps.emit(lvl, "HallArt"):
		counts.meshes += 1
		counts.triangles += (mi.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() / 3
	return counts


## A plan-space transform as HSArtProps wants it on this layout: [transform, mirrored]. On a mirrored layout
## the piece is mirrored and its transform conjugated by the mirror, so it lands on the mirror image of
## where `xf` puts it on the original layout. `flip`: the piece itself is wanted mirrored in plan.
static func placed(lvl: Level, xf: Transform3D, flip := false) -> Array:
	if not lvl.mirrored:
		return [xf, flip]
	var m := Basis.from_scale(Vector3(-1, 1, 1))
	return [Transform3D(m * xf.basis * m, lvl._m(xf.origin)), not flip]


static func _columns(lvl: HighStreetLevel, counts: Dictionary) -> void:
	if not HSArtProps.has(COLUMN):
		return
	for n in lvl.get_children():
		var mi := n as MeshInstance3D
		if mi == null or not str(mi.name).lstrip("@").begins_with("HallColumn") or not (mi.mesh is BoxMesh):
			continue
		var h: float = (mi.mesh as BoxMesh).size.y
		mi.mesh = HSArtProps.mesh_of(COLUMN, Transform3D(Basis.IDENTITY, Vector3(0, -h / 2.0, 0)))
		mi.set_meta("no_batch", true)
		if HSArtProps.audit != null:
			(HSArtProps.audit as Array).append({"kind": COLUMN, "node": mi})
		counts.columns += 1


## The base's panels as [kind, plan transform, flip]: the two sides (the second the first's mirror image),
## the back under the landing and the top under the flight, from HSHall.base_points(). Pure.
static func base_panels() -> Array:
	var p := HSHall.base_points()
	if p.size() < 6:
		return []
	var out: Array = []
	var run := p[2] - p[0]  # along the flight, on the floor
	var across := p[1] - p[0]  # from the first side to the second
	var top: float = p[4].y
	var along := run.normalized()
	var side_out := -across.normalized()  # the first side's face looks away from the second
	var stretch := Vector3(run.length() / SIDE_RUN, top / SIDE_H, 1.0)
	# The model runs along +x with its face to +z. First side: x -> along, z -> side_out. If that is left-handed the piece is flipped.
	for i in 2:
		var face := side_out if i == 0 else -side_out
		var foot := p[i]
		var right_handed := along.cross(Vector3.UP).dot(face) > 0.0
		var x_axis := along if right_handed else -along
		out.append([BASE_SIDE, Transform3D(Basis(x_axis * stretch.x, Vector3.UP * stretch.y, face), foot), not right_handed])
	var back_face := along
	var mid := (p[2] + p[3]) / 2.0
	out.append([BASE_BACK, Transform3D(Basis(Vector3.UP.cross(back_face) * (across.length() / BACK_W), Vector3.UP * (top / SIDE_H), back_face), mid), false])
	var slope := p[4] - p[0]
	var normal := across.cross(slope).normalized()
	if normal.y < 0.0:
		normal = -normal
	var x_axis := normal.cross(across.normalized())
	out.append([BASE_TOP, Transform3D(Basis(x_axis * slope.length(), normal, across), (p[0] + p[1] + p[4] + p[5]) / 4.0), false])
	return out


static func _stair_base(lvl: HighStreetLevel, counts: Dictionary) -> void:
	var node := lvl.get_node_or_null("HallStairBase") as MeshInstance3D
	if node == null or not (HSArtProps.has(BASE_SIDE) and HSArtProps.has(BASE_BACK) and HSArtProps.has(BASE_TOP)):
		return
	var mesh := ArrayMesh.new()
	for panel: Array in base_panels():
		var at := placed(lvl, panel[1], panel[2])
		var part := HSArtProps.mesh_of(panel[0], at[0], at[1])
		for s in part.get_surface_count():
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, part.surface_get_arrays(s))
			mesh.surface_set_material(mesh.get_surface_count() - 1, part.surface_get_material(s))
	node.mesh = mesh
	node.material_override = null
	node.set_meta("no_batch", true)
	counts.base = 1


## The fascia's pieces along the railed edges onto the atrium, level space (as built): [kind, transform].
## Reads the railings HSShell built (HSRailings.runs), so a gap in the railing (the stair's top) has none.
static func fascia_pieces(lvl: Level) -> Array:
	var out: Array = []
	var corners := {}
	var y := Storey.y(MEZZANINE)
	for r: Array in HSRailings.runs(lvl):
		var from: Vector3 = r[1]
		var to: Vector3 = r[2]
		if Storey.of(from.y + 0.1) != MEZZANINE:
			continue
		var along := (to - from).normalized()
		var mid := (from + to) / 2.0
		var face := Vector3.ZERO  # into the void
		for n: Vector3 in [along.cross(Vector3.UP), -along.cross(Vector3.UP)]:
			if _void(lvl, mid + n * 0.5):
				face = n
		if face == Vector3.ZERO or _void(lvl, mid - face * 0.5):
			continue
		var x_axis := Vector3.UP.cross(face)  # the piece's x, for its face to the void
		var a := from
		var b := to
		for end in 2:
			var e := from if end == 0 else to
			var beyond := -along if end == 0 else along
			if _void(lvl, e + beyond * 0.5 - face * 0.5):  # the walk's outside corner: the void wraps round it
				var key := "%d:%d" % [roundi(e.x * 10.0), roundi(e.z * 10.0)]
				if not corners.has(key):
					corners[key] = true
					var d := (beyond + face).normalized()
					out.append([CORNER, Transform3D(Basis(Vector3.UP, atan2(d.x, d.z) - PI / 4.0), Vector3(e.x, y, e.z))])
			elif not _void(lvl, e + beyond * 0.5 + face * 0.5) and absf(along.z) > 0.5:  # an inside corner: the run along x passes
				var passing := COPING_DEPTH if _wall_under(lvl, e + face * 0.5, -beyond) else FASCIA_DEPTH
				if end == 0:
					a += along * passing
				else:
					b -= along * passing
		# Spans of one kind along the run, cell by cell (a coping where a wall stands under the edge); the coping
		# runs on over its wall's end (half a wall's thickness), the fascia starts clear of it.
		var cells := maxi(1, roundi(from.distance_to(to)))
		var spans: Array = []  # [from, to (m along the run from `from`), kind]
		for i in cells:
			var kind := COPING if _wall_under(lvl, from + along * (i + 0.5), face) else FASCIA
			if not spans.is_empty() and spans[-1][2] == kind:
				spans[-1][1] = float(i + 1)
			else:
				spans.append([float(i), float(i + 1), kind])
		for i in range(1, spans.size()):
			var shift := Level.WALL_T / 2.0 * (1.0 if spans[i - 1][2] == COPING else -1.0)
			spans[i - 1][1] += shift
			spans[i][0] += shift
		spans[0][0] = from.distance_to(a)
		spans[-1][1] = from.distance_to(b)
		for s: Array in spans:
			var length: float = float(s[1]) - float(s[0])
			var n := maxi(1, roundi(length))
			for i in n:
				var c: Vector3 = from + along * (float(s[0]) + (i + 0.5) * length / n)
				out.append([s[2], Transform3D(Basis(x_axis * (length / n), Vector3.UP, face), Vector3(c.x, y, c.z))])
	return out


static func _fascia(lvl: HighStreetLevel, counts: Dictionary) -> void:
	if not (HSArtProps.has(FASCIA) and HSArtProps.has(COPING) and HSArtProps.has(CORNER)):
		return
	for piece: Array in fascia_pieces(lvl):
		HSArtProps.place("%d:hall" % (MEZZANINE - 1), piece[0], piece[1], false)  # seen from the hall: the hall's storey
		match piece[0]:
			FASCIA:
				counts.fascia += 1
			COPING:
				counts.coping += 1
			_:
				counts.corners += 1


## Whether level point `p` is over the atrium on the mezzanine's storey.
static func _void(lvl: Level, p: Vector3) -> bool:
	var q := lvl._m(p)
	return HSRooms.room_at(MEZZANINE, q.x, q.z) == VOID_CODE


## Whether a wall stands on the storey below under the edge at level point `c` (the void on its `face` side).
static func _wall_under(lvl: Level, c: Vector3, face: Vector3) -> bool:
	var a := lvl._m(c - face * 0.5)
	var b := lvl._m(c + face * 0.5)
	return HSShell.edge_kind(MEZZANINE - 1, HSRooms.room_at(MEZZANINE - 1, a.x, a.z), HSRooms.room_at(MEZZANINE - 1, b.x, b.z)) == "wall"
