class_name HSLinks
extends RefCounted
## The High Street Branch's links between storeys (#596; spec section 3): the
## straight flights (STAIRS), the freezer's hatch with its ladder (LADDERS),
## the dumbwaiter's and the old coal shaft's shafts (SHAFTS, loot only: their
## machines are HSLoot's, #604, and HSMineBreach's, #830) and the fire escape's
## landing on the roof. The coal tunnel's crawl is the shell's (HSShell, a
## CRAWL room); the mine's inclines and the breach in the vault's floor are
## HSMineBreach's (#830), their openings in holes_on too. Each flight opens the floor over its top part (so
## heads clear it) and rails that opening's long sides and low end; the floors
## (HighStreetLevel._build_floors, ground_holes) and the ceilings
## (HSShell.voids_over) leave holes_on(k) open. Pure tables plus build().

const B1 := -3.7
const B2 := -7.4
const ONE := 3.7
const ROOF := 7.4
## A flight's opening starts where a player's head would meet the floor above:
## this far under that floor's top (the street's ground is 0.5 m thick, a head
## 1.8 m over the step, a capsule's lean on the slope).
const HEAD := 2.5

## Straight flights, `low` up to `high` (unmirrored), `w` wide. `hole` false:
## the flight opens into no floor (the atrium, the yard); `margin`: how much
## wider than the flight its opening is on each side (0.1 m unless given).
const STAIRS := [
	# The grand stair: up the hall's west side through the atrium to the mezzanine's west walk (#847: its foot
	# 2.4 m off the front door's axis, x -5, and 3.5 m clear of the tellers' counter; it used to rise from the axis).
	{"id": "GrandStair", "low": Vector3(-8, 0, -8), "high": Vector3(-19, ONE, -8), "w": 3.0, "hole": false},
	# The staff stair, B2 to the roof: one flight a storey, switching sides (2.5 m
	# lanes, x 12-14.5 and 14.5-17). The railing and the wall over each opening's
	# edges stand 0.35 m off the flight, so a guard's navmesh keeps its headroom
	# to the top (#598).
	{"id": "StaffStairB2", "low": Vector3(15.75, B2, -32), "high": Vector3(15.75, B1, -24), "w": 1.8, "margin": 0.35},
	{"id": "StaffStairB1", "low": Vector3(13.25, B1, -24), "high": Vector3(13.25, 0, -32), "w": 1.8, "margin": 0.35},
	{"id": "StaffStairG", "low": Vector3(15.75, 0, -32), "high": Vector3(15.75, ONE, -24), "w": 1.8, "margin": 0.35},
	{"id": "StaffStair1", "low": Vector3(13.25, ONE, -24), "high": Vector3(13.25, ROOF, -32), "w": 1.8, "margin": 0.35},
	# The vault stair: from the antechamber (in sight through its glass door) down
	# into the checkpoint, then from the checkpoint down to the vault lobby.
	{"id": "VaultStairG", "low": Vector3(6.5, B1, -30), "high": Vector3(6.5, 0, -22), "w": 2.4},
	{"id": "VaultStairB1", "low": Vector3(10.5, B2, -32), "high": Vector3(10.5, B1, -24), "w": 2.2},
	# The deposit stair: loans down to the deposit stair hall (public, by appointment).
	{"id": "DepositStair", "low": Vector3(18.5, B1, -12), "high": Vector3(18.5, 0, -4), "w": 3.0},
	# (The café's cellar stair and back stair went in #823: the freezer's hatch and its ladder instead.)
	# The fire escape: up the building's east wall from the yard to the roof.
	{"id": "FireEscape", "low": Vector3(23, 0, -32), "high": Vector3(23, ROOF, -18), "w": 1.4, "hole": false},
]

## Climb volumes (Ladder, GBLinks.add_ladder): the café freezer's floor hatch
## down to the old wine cellar (#823: its leaf is HSFreezerHatch, boxes on it),
## and the opening it climbs through. (The coal store's hatch down to the vault
## lobby went in #830: the mine runs under the vault now.)
const LADDERS := [
	{"id": "FreezerHatchLadder", "rect": Rect2(-24.1, -25.85, 1.2, 1.0), "y0": B1, "y1": 0.7, "wall": "n",
		"hole": Rect2(-24.2, -25.9, 1.4, 1.4), "k": 0},
]

## Loot-only shafts: [storey whose floor it opens, the opening]. Too narrow for a
## player (0.8 m across): railed all round.
const SHAFTS := [
	[-1, Rect2(-6.85, -22.85, 0.7, 0.7)],  # the dumbwaiter, the vault (B2) up to the archive (B1)
	[0, HSMineBreach.HOIST_HOLE],  # the old coal shaft, the workings (B1) up to the café's bin yard (#830)
]

## The fire escape's landing at roof level, through the parapet's gap.
const LANDING := Rect2(22, -18, 2, 3)


static func build(lvl: Level) -> void:
	for s: Dictionary in STAIRS:
		lvl._add_stairs(s.id, s.low, s.high, s.w)
		for r: Array in stair_rails(s):
			var k := Storey.of(float(s.high.y))
			lvl._add_railing(Vector3(r[0].x, Storey.y(k), r[0].y), Vector3(r[1].x, Storey.y(k), r[1].y))
	for l: Dictionary in LADDERS:
		GBLinks.add_ladder(lvl, l)
	for sh: Array in SHAFTS:
		var h: Rect2 = sh[1]
		var y := Storey.y(int(sh[0]))
		for e: Array in _sides(h, "nswe"):
			lvl._add_railing(Vector3(e[0].x, y, e[0].y), Vector3(e[1].x, y, e[1].y))
	lvl._slab("FireEscapeLanding", AABB(Vector3(LANDING.position.x, ROOF, LANDING.position.y), Vector3(LANDING.size.x, 0, LANDING.size.y)))
	lvl._add_railing(Vector3(LANDING.end.x, ROOF, LANDING.position.y), Vector3(LANDING.end.x, ROOF, LANDING.end.y))
	lvl._add_railing(Vector3(LANDING.position.x, ROOF, LANDING.end.y), Vector3(LANDING.end.x, ROOF, LANDING.end.y))


## The opening a flight needs in the floor at its top (level space), or an
## empty Rect2 when it opens into no floor. Pure.
static func stair_hole(s: Dictionary) -> Rect2:
	if not s.get("hole", true):
		return Rect2()
	var low: Vector3 = s.low
	var high: Vector3 = s.high
	var run := Vector2(high.x - low.x, high.z - low.z)
	var dir := run.normalized()
	var rise := high.y - low.y
	var start := maxf(0.0, (rise - HEAD) * run.length() / rise - 0.3)
	var a := Vector2(low.x, low.z) + dir * start
	var b := Vector2(high.x, high.z)
	var side := Vector2(-dir.y, dir.x) * (float(s.w) / 2.0 + float(s.get("margin", 0.1)))
	var r := Rect2(a - side, Vector2.ZERO)
	for p: Vector2 in [a + side, b - side, b + side]:
		r = r.expand(p)
	return r


## The railings round a flight's opening: its long sides and its low end, as
## [from, to] (level x/z). Pure.
static func stair_rails(s: Dictionary) -> Array:
	var h := stair_hole(s)
	if h.size == Vector2.ZERO:
		return []
	var low: Vector3 = s.low
	var high: Vector3 = s.high
	var along_x := absf(high.x - low.x) > absf(high.z - low.z)
	var low_end := ""
	if along_x:
		low_end = "w" if low.x < high.x else "e"
	else:
		low_end = "n" if low.z < high.z else "s"
	return _sides(h, ("ns" if along_x else "we") + low_end)


## Edges of `h` as [from, to]: "n" its smallest z, "s" its largest, "w" smallest x, "e" largest.
static func _sides(h: Rect2, which: String) -> Array:
	var out: Array = []
	for c: String in which.split("", false):
		match c:
			"n": out.append([h.position, Vector2(h.end.x, h.position.y)])
			"s": out.append([Vector2(h.position.x, h.end.y), h.end])
			"w": out.append([h.position, Vector2(h.position.x, h.end.y)])
			"e": out.append([Vector2(h.end.x, h.position.y), h.end])
	return out


## Every opening in storey k's floor (flights, the hatch, the shafts). Pure.
static func holes_on(k: int) -> Array[Rect2]:
	var out: Array[Rect2] = []
	for s: Dictionary in STAIRS:
		var h := stair_hole(s)
		if h.size != Vector2.ZERO and Storey.of(float(s.high.y)) == k:
			out.append(h)
	for l: Dictionary in LADDERS:
		if int(l.k) == k:
			out.append(l.hole)
	for sh: Array in SHAFTS:
		if int(sh[0]) == k:
			out.append(sh[1])
	out.append_array(HSMineBreach.holes_on(k))
	return out
