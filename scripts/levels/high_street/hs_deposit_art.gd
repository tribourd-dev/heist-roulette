class_name HSDepositArt
extends RefCounted
## The deposit hall's and the strongroom's greyboxes (HSDepositHall, #836) in
## their art (#856; tools/blender/build_hs_public_props_6.py ->
## hs_public_props_6.glb): the marble pillars, the wall benches, the queue
## rails, the viewing booths (partitions, header, curtains, tables with their
## lamps, chairs, the box out on booth 2's table), the strongroom's folding
## gate and the guard's lectern, and the walls and the island of deposit boxes.
##
## HSDepositHall still plans every piece and builds every collider from its
## plan; this only says which of the plan's flat boxes are not drawn (covers)
## and lays the kit's pieces where they stood (pieces), from the same constants.
## Still greybox there: the rugs, the curtain rods, the island's top, the
## guard's brass floor plate (docs/ASSET_MANIFEST.md).
##
## Also the banking hall's ceiling: B1's rooms sit under the street's ground,
## whose underside is painted as setts (a brick pattern overhead); the deposit
## stair, the hall and the strongroom get a thin plaster panel under it, which
## HSSurfaces coffers like the storeys' ceilings above.
## Visual only. Plan space, unmirrored; placed through the level's mirror.

const F := HSDepositHall.F
## A plan row's node name -> the kind that draws it instead (exact names).
const COVERED := {
	"QueuePost": "queue_rail", "QueuePostFoot": "queue_rail", "QueueRope": "queue_rail",
	"BoothPartition": "booth_partition", "BoothHeader": "booth_header", "BoothCurtain": "booth_curtain",
	"BoothTableTop": "booth_table", "BoothTableBody": "booth_table", "BoothLamp": "booth_table", "BoothLampShade": "booth_table",
	"BoothChairSeat": "booth_chair", "BoothChairLegs": "booth_chair", "BoothChairBack": "booth_chair", "BoothDepositBox": "box_tray",
	"DayGrilleBar": "day_grille", "DayGrilleRail": "day_grille",
	"GuardLectern": "guard_lectern", "GuardLecternTop": "guard_lectern",
	"BoxDoor": "box_bank", "BoxKeyhole": "box_bank",
}
## The same by a name's start: [prefix, kind].
const COVERED_PREFIX := [["Pillar", "dep_pillar"], ["Bench", "wall_bench"], ["Bank", "box_bank"], ["IslandWest", "box_bank_low"], ["IslandEast", "box_bank_low"]]  # i18n-ignore (node names)
## The kinds as modelled: the bench's and the header's length, the partition's ends about its origin (z), a bank module's width.
const BENCH_LEN := 3.0
const HEADER_LEN := 7.09
const PARTITION_Z := Vector2(-1.06, 1.05)
const MODULE := 1.0
## The curtain's rings are modelled 1.94 m over its foot; the rod is 2.0 m over the floor, and its hem brushes the tile.
const CURTAIN_STRETCH := 1.0247
const CURTAIN_FOOT := 0.012
## The rooms that get the plaster ceiling, its thickness, and the ground's underside over B1's floor.
const CEILED: Array[String] = ["DEP", "SDR", "DST"]
const CEILING_T := 0.015
const CEILING := 3.2

static var last_counts := {}


## Whether plan row `row`'s flat box is left undrawn (the kit draws that piece).
static func covers(row: Dictionary) -> bool:
	var n := String(row.name)
	if String(row.mat) == "":
		return false  # a collider's row: nothing drawn
	if COVERED.has(n):
		return HSArtProps.has(COVERED[n]) and HSArtProps.has("box_bank_low")
	if n == "IslandTop":
		return false
	for c: Array in COVERED_PREFIX:
		if n.begins_with(c[0]):
			return HSArtProps.has(c[1]) and HSArtProps.has("box_bank_low")
	return false


## The kit's pieces: [kind, plan transform, room]. Pure (HSDepositHall's constants and plan).
static func pieces() -> Array:
	var out: Array = []
	for p: Vector2 in HSDepositHall.PILLARS:
		out.append(["dep_pillar", _at(p.x, F, p.y, 0.0), "DEP"])
	var top := F + HSDepositHall.TOP
	for x in HSDepositHall.RAILS:
		out.append(["queue_rail", _at(x, top, (HSDepositHall.RAIL_Z.x + HSDepositHall.RAIL_Z.y) / 2.0, 0.0), "DEP"])
	# The booths (HSDepositHall._booths' own sums).
	var back := -6 - HSDepositHall.FACE
	var front := HSDepositHall.BOOTH_FRONT
	var xs := HSDepositHall.BOOTH_X
	var stretch := (back - front) / (PARTITION_Z.y - PARTITION_Z.x)
	for i in range(1, xs.size()):
		out.append(["booth_partition", Transform3D(Basis.from_scale(Vector3(1, 1, stretch)), Vector3(xs[i], F, front - PARTITION_Z.x * stretch)), "DEP"])
	var span := xs[-1] + 0.04 - xs[0]
	out.append(["booth_header", Transform3D(Basis.from_scale(Vector3(span / HEADER_LEN, 1, 1)), Vector3((xs[0] + xs[-1] + 0.04) / 2.0, F + HSDepositHall.BOOTH_H - 0.25, front + 0.05)), "DEP"])
	for i in range(xs.size() - 1):
		var x0 := xs[i] + (0.04 if i > 0 else 0.0)
		var x1 := xs[i + 1] - 0.04
		var cx := (x0 + x1) / 2.0
		# to the floor (its stand-in stopped 8 cm short), its rings on the rod
		out.append(["booth_curtain", Transform3D(Basis.from_scale(Vector3(1, CURTAIN_STRETCH, 1)), Vector3(x0 + 0.37, F + CURTAIN_FOOT, front + 0.06)), "DEP"])
		out.append(["booth_table", _at(cx, F, back - HSDepositHall.GAP - 0.275, 0.0), "DEP"])
		out.append(["booth_chair", _at(cx, F, back - HSDepositHall.GAP - 0.55 - 0.08 - 0.225, 0.0), "DEP"])
		if i == 1:
			out.append(["box_tray", _at(cx - 0.15, F + 0.75, back - HSDepositHall.GAP - 0.3, 0.0), "DEP"])
	# The folded gate on each jamb (its lock plate to the opening), the lectern (its book to the guard).
	var gz := HSDepositHall.GRILLE_Z
	out.append(["day_grille", _at(-12, F, gz.x + 0.02 + 0.15, 0.0), "DEP"])
	out.append(["day_grille", _at(-12, F, gz.y - 0.32 + 0.15, 180.0), "DEP"])
	out.append(["guard_lectern", _at(-12 + HSDepositHall.FACE + HSDepositHall.GAP + 0.2, F, -13.6, 90.0), "DEP"])
	# The benches and the banks, from their plan rows (the one solid row of each group).
	for row: Dictionary in HSDepositHall.plan():
		var n := String(row.name)
		var box: AABB = row.box
		var c := box.get_center()
		if n in ["BenchEast", "BenchSouth"]:
			var along_x := box.size.x > box.size.z
			var length := box.size.x if along_x else box.size.z
			# its back to the wall: the south bench's at +z, the east bench's at +x
			out.append(["wall_bench", Transform3D(Basis(Vector3.UP, PI if along_x else -PI / 2.0) * Basis.from_scale(Vector3(length / BENCH_LEN, 1, 1)), Vector3(c.x, F, c.z)), "DEP"])
		elif row.mat == "bank" and row.solid:
			var low := box.size.y < HSDepositHall.BANK_H - 0.01
			var yaw: float = BANK_FRONT[n]
			var along_x := is_zero_approx(fmod(absf(yaw), 180.0))
			var length := box.size.x if along_x else box.size.z
			var count := maxi(1, roundi(length / MODULE))
			var w := length / count
			for i in count:
				var t := (i + 0.5) * w - length / 2.0
				var at := Vector3(c.x + (t if along_x else 0.0), F, c.z + (0.0 if along_x else t))
				out.append(["box_bank_low" if low else "box_bank", Transform3D(Basis(Vector3.UP, deg_to_rad(yaw)) * Basis.from_scale(Vector3(w / MODULE, 1, 1)), at), "SDR"])
	return out


## The way each bank's doors face (deg: 0 = +z), as HSDepositHall._strongroom lays them.
const BANK_FRONT := {"BankWest": 90.0, "BankNorth": 0.0, "BankSouth": 180.0, "BankEastN": -90.0, "BankEastS": -90.0, "IslandWest": -90.0, "IslandEast": 90.0}


static func _at(x: float, y: float, z: float, yaw: float) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, deg_to_rad(yaw)), Vector3(x, y, z))


## Lays the pieces (HSDepositHall.build emits them with its own) and hangs the ceiling. Returns the counts.
static func build(lvl: HighStreetLevel) -> Dictionary:
	var counts := {"pieces": 0, "ceilings": 0}
	last_counts = counts
	for p: Array in pieces():
		if not (HSArtProps.has(p[0]) and HSArtProps.has("box_bank_low")):
			continue
		var at := HSHallArt.placed(lvl, p[1])
		HSArtProps.place("-1:%s" % p[2], p[0], at[0], at[1])
		counts.pieces += 1
	for code in CEILED:
		for rect: Rect2 in HSRooms.room(code).rects:
			for part in Level.cut_rects(rect, HSShell.voids_over(-1)):
				var c := part.get_center()
				var m := lvl._visual_box(lvl, Vector3(c.x, F + CEILING - CEILING_T / 2.0, c.y), Vector3(part.size.x, CEILING_T, part.size.y), Level.C_CEILING)
				m.name = "%sHallCeiling" % code
				m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				m.set_meta("storey", -1)
				counts.ceilings += 1
	return counts
