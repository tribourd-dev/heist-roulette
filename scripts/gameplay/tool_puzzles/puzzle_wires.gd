class_name PuzzleWires
extends RefCounted
## Wire matching (#628, spec #627): splice a cut phone line. PAIRS wire stubs on
## the left, fixed; their partners on the right in a seeded order. Each pair
## shares a colour and an end shape. Drag a stub onto its partner: it clicks in
## and stays. A wrong one sparks (the host makes a SPARK_NOISE m noise at the
## phone), the wire springs back, and the panel locks for SPARK_LOCK s.
## Pure: a state Dictionary in, a new one out; no nodes.

const PAIRS := 4
const SPARK_NOISE := 3.0
const SPARK_LOCK := 0.5
## Colour + shape per wire (colour is never the only cue).
const COLOURS: Array[Color] = [Color(0.9, 0.25, 0.2), Color(0.25, 0.5, 0.95), Color(0.95, 0.85, 0.2),
	Color(0.3, 0.8, 0.35), Color(0.92, 0.92, 0.92), Color(0.7, 0.35, 0.85)]
const SHAPES: Array[String] = ["round", "square", "triangle", "star", "diamond", "cross"]


## A fresh puzzle for `target` on the night `layout_seed`, with `pairs` wires.
## `right[j]` is the wire whose partner sits in slot j on the right.
static func make(target: String, layout_seed: int, pairs := PAIRS, puzzle := "wires") -> Dictionary:
	var r := ToolPuzzles.rng(puzzle, target, layout_seed)
	var right: Array = range(pairs)
	for i in range(pairs - 1, 0, -1):  # Fisher-Yates with the seeded generator
		var j := r.randi_range(0, i)
		var t = right[i]
		right[i] = right[j]
		right[j] = t
	if pairs > 1 and right == range(pairs):
		right.push_back(right.pop_front())  # never straight across: that's no puzzle
	var linked := []
	linked.resize(pairs)
	linked.fill(false)
	return {"pairs": pairs, "right": right, "linked": linked, "mistakes": 0, "last": ""}


## Drag stub `stub` onto right slot `slot`. `last` says what happened: "ok"
## (clicked in), "spark" (wrong partner) or "" (nothing: off the board, or
## either end already connected).
static func connect_wire(s: Dictionary, stub: int, slot: int) -> Dictionary:
	var out := s.duplicate(true)
	out.last = ""
	if stub < 0 or stub >= s.pairs or slot < 0 or slot >= s.pairs:
		return out
	if s.linked[stub] or s.linked[s.right[slot]]:
		return out  # that stub is in, or that slot's partner is already in
	if s.right[slot] == stub:
		out.linked[stub] = true
		out.last = "ok"
	else:
		out.mistakes += 1
		out.last = "spark"
	return out


## The right slot holding `stub`'s partner.
static func partner_slot(s: Dictionary, stub: int) -> int:
	return (s.right as Array).find(stub)


static func steps(s: Dictionary) -> int:
	return (s.linked as Array).count(true)


static func solved(s: Dictionary) -> bool:
	return steps(s) == int(s.pairs)
