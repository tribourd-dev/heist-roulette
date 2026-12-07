class_name PuzzleTangle
extends RefCounted
## Cutting the pay phone with bolt cutters (#633, spec #627): a tangle of WIRES
## identical wires runs from the wall box (sockets along the top) down to WIRES
## snip points (along the bottom). Only one comes from the phone's socket;
## follow it by eye and snip its end. No reading, no colours: a different verb
## from the tapes.
##
## - The right snip: the line is dead ("cut").
## - A wrong one: the phone rings once, loudly (the host makes PayPhone's
##   NOISE_RADIUS noise), that wire is gone for the rest of the attempt, and
##   you pick again ("ring").
## - A repair makes a fresh tangle (`rev`, the phone's repairs: a new night of
##   wiring), as does Play again (the layout seed).
## Wires are cubic Béziers with their control points at fixed heights, so y
## runs straight down each wire and they never loop back: hard to follow, never
## ambiguous. Pure: a state Dictionary in, a new one out; no nodes.

const WIRES := 4
## Unit-square heights of the sockets, the two control rows and the snip points.
const TOP := 0.14
const BOTTOM := 0.86
const CTRL_Y: Array[float] = [0.38, 0.62]
## Seconds the panel takes no input after a ring.
const RING_LOCK := 0.6
## Readable: no three wires bunch within BUNCH of each other at one height; two
## wires that meet cross at a steep enough angle (CROSS_SLOPE: their gap
## changes that much over the whole height) and never just graze (closer than
## GRAZE without crossing). A layout that isn't is rolled again (TRIES).
const BUNCH := 0.1
const CROSS_SLOPE := 0.6
const GRAZE := 0.04
const SAMPLES := 60
const TRIES := 80


## A fresh tangle at `target` on the night `layout_seed`, after `rev` repairs.
static func make(target: String, layout_seed: int, rev := 0) -> Dictionary:
	var r := ToolPuzzles.rng("tangle", target if rev == 0 else "%s#%d" % [target, rev], layout_seed)
	var ends: Array = range(WIRES)
	for i in range(WIRES - 1, 0, -1):
		var j := r.randi_range(0, i)
		var t = ends[i]
		ends[i] = ends[j]
		ends[j] = t
	var socket := r.randi_range(0, WIRES - 1)
	if ends[socket] == socket:  # never straight down: you have to follow it
		var k := (socket + 1 + r.randi_range(0, WIRES - 2)) % WIRES
		var t = ends[socket]
		ends[socket] = ends[k]
		ends[k] = t
	var snipped := []
	snipped.resize(WIRES)
	snipped.fill(false)
	var s := {"ends": ends, "socket": socket, "ctrl": [], "snipped": snipped, "cut": false, "rev": rev,
		"mistakes": 0, "last": ""}
	for attempt in TRIES:  # each wire swings across: two seeded control xs, until it reads
		var ctrl := []
		for i in WIRES:
			ctrl.append([r.randf_range(0.08, 0.92), r.randf_range(0.08, 0.92)])
		s.ctrl = ctrl
		if readable(s) and crossings(s, socket) >= 1:
			break
	return s


## Can the wires be told apart all the way down? (See BUNCH, CROSS_SLOPE, GRAZE.)
static func readable(s: Dictionary) -> bool:
	var xs := []  # xs[k][i]: wire i's x at sample k
	for k in SAMPLES + 1:
		var row := []
		for i in WIRES:
			row.append(point(s, i, k / float(SAMPLES)).x)
		xs.append(row)
		var sorted := row.duplicate()
		sorted.sort()
		for i in WIRES - 2:
			if float(sorted[i + 2]) - float(sorted[i]) < BUNCH:
				return false
	for a in WIRES:
		for b in range(a + 1, WIRES):
			for k in SAMPLES + 1:
				var d := float(xs[k][a]) - float(xs[k][b])
				if k < SAMPLES:
					var d2 := float(xs[k + 1][a]) - float(xs[k + 1][b])
					if signf(d) != signf(d2) and absf(d2 - d) * SAMPLES < CROSS_SLOPE:
						return false  # a shallow crossing: which way did it go?
				if absf(d) < GRAZE and not _crosses_near(xs, a, b, k):
					return false  # they touch without crossing
	return true


static func _crosses_near(xs: Array, a: int, b: int, k: int) -> bool:
	for j in range(maxi(0, k - 3), mini(SAMPLES, k + 3)):
		if signf(float(xs[j][a]) - float(xs[j][b])) != signf(float(xs[j + 1][a]) - float(xs[j + 1][b])):
			return true
	return false


## How many other wires the wire from socket `i` crosses.
static func crossings(s: Dictionary, i: int) -> int:
	var n := 0
	for k in WIRES:
		if k == i:
			continue
		var before := signf(point(s, i, 0.0).x - point(s, k, 0.0).x)
		for step in range(1, SAMPLES + 1):
			var now := signf(point(s, i, step / float(SAMPLES)).x - point(s, k, step / float(SAMPLES)).x)
			if now != before and now != 0.0:
				n += 1
				before = now
	return n


## The x of socket or snip point `i` (unit square).
static func column(i: int) -> float:
	return (i + 0.5) / float(WIRES)


## A point along the wire from socket `i` (t: 0 at the socket, 1 at its end).
static func point(s: Dictionary, i: int, t: float) -> Vector2:
	var c: Array = s.ctrl[i]
	var p0 := Vector2(column(i), TOP)
	var p1 := Vector2(float(c[0]), CTRL_Y[0])
	var p2 := Vector2(float(c[1]), CTRL_Y[1])
	var p3 := Vector2(column(int(s.ends[i])), BOTTOM)
	var u := 1.0 - t
	return p0 * u * u * u + p1 * 3.0 * u * u * t + p2 * 3.0 * u * t * t + p3 * t * t * t


## The wire (by socket) that ends at snip point `j`.
static func wire_to(s: Dictionary, j: int) -> int:
	return (s.ends as Array).find(j)


## The snip point that cuts the phone.
static func answer(s: Dictionary) -> int:
	return int(s.ends[int(s.socket)])


## Snip at point `j`. `last`: "cut" (the phone's: dead), "ring" (another:
## gone, and the phone rings) or "" (nothing: already snipped, or done).
static func snip(s: Dictionary, j: int) -> Dictionary:
	var out := s.duplicate(true)
	out.last = ""
	if solved(s) or j < 0 or j >= WIRES or s.snipped[j]:
		return out
	out.snipped[j] = true
	if j == answer(s):
		out.cut = true
		out.last = "cut"
	else:
		out.mistakes = int(out.mistakes) + 1
		out.last = "ring"
	return out


static func steps(s: Dictionary) -> int:
	return 1 if solved(s) else 0


static func solved(s: Dictionary) -> bool:
	return bool(s.cut)
