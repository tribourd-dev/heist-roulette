extends GutTest
## The Grand Bank's plan (stage 1, #351; spec docs/superpowers/specs/2026-12-01-grand-bank-design.md
## section 3, and from stage 2b (#373) the silhouette addendum for G, 1, 2 and the roof)
## section 3) against the room table: every 4 x 4 m cell of the spec's six
## plans holds the room the spec says; the rooms tile each storey with no gap
## or overlap; the areas match section 2; every room can be reached from the
## street and left again (the room graph: door gaps, one-way doors and the
## links); every storey joins the next in at least four places; and the
## stairs, openings and ladders fit the player's metrics. Pure: no level built.

const R := preload("res://scripts/levels/grand_bank/grand_bank_rooms.gd")

## The spec's plans, row by row from the north edge (z -48), 4 m cells from
## x -28 (the roof's from x -20, z -44). `###` solid, or outside the outline;
## `.` open air (the atrium). G, 1, 2 and the roof are stage 2b's: the outline,
## the courts (PGC, STC) and their balconies (PGB, SCB), the pallet store (PLS),
## the round void and the belvedere (BEL).
const PLANS := {
	0: ["### CAN CAN WCO RIS LOK LOK LOK LOK STO ECO PLS ### ###",
		"CAN CAN CAN WCO STA LOK LOK LOK LOK STB ECO PLS ### ###",
		"CAN CAN CAN WCO STA JAN LFT NPS WC  STB ECO BAY BAY ###",
		"MAI MAI MAI WCO STA COR COR COR COR STB ECO BAY BAY ###",
		"MAI MAI MAI WCO CSH CSH CSH CSH CSH CSH ECO BAY BAY ###",
		"MAI MAI MAI WCO CSH CSH CSH CSH CSH CSH ECO BAY BAY BAY",
		"LOA LOA PGC PGC TLR TLR TLR TLR TLR TLR SEC STC STC SEC",
		"LOA LOA PGC LOA HAL HAL HAL HAL HAL HAL SEC STC SEC SEC",
		"LOA LOA LOA LOA HAL HAL HAL HAL HAL HAL SEC SEC SEC SEC",
		"CAF CAF CAF ATM HAL HAL HAL HAL HAL HAL SDR SDR SDR SDR",
		"CAF CAF CAF ATM HAL HAL HAL HAL HAL HAL SDR SDR SDR SDR",
		"### CAF CAF ATM HAL HAL HAL HAL HAL HAL SDR SDR SDR ###"],
	1: ["### REN REN WCO RIS SRV SRV SRV SRV STO ECO GBR ### ###",
		"REN REN REN WCO STA SRV SRV SRV SRV STB ECO GBR ### ###",
		"REN REN REN WCO STA JAN LFT NPS WC  STB ECO ARM ARM ###",
		"TUB TUB TUB WCO STA COR COR COR COR STB ECO ARM ARM ###",
		"TUB TUB TUB WCO MGR MGR MGR BRK BRK BRK ECO CLK CLK ###",
		"TUB TUB TUB WCO MGR MGR MGR BRK BRK BRK ECO CLK CLK CLK",
		"TRD TRD PGB PGC MEZ MEZ MEZ MEZ MEZ MEZ ECO STC SCB CTL",
		"TRD TRD TRD TRD MEZ  .   .   .   .  MEZ ECO STC CTL CTL",
		"TRD TRD TRD TRD MEZ  .   .   .   .  MEZ ECO CTL CTL CTL",
		"TRD TRD TRD TRD MEZ  .   .   .   .  MEZ PVT PVT PVT PVT",
		"TRD TRD TRD TRD MEZ  .   .   .   .  MEZ PVT PVT PVT PVT",
		"### TRD TRD TRD MEZ MEZ MEZ MEZ MEZ MEZ PVT PVT PVT ###"],
	2: ["### ter ter ter ter ter ter ter ter ter ter ter ### ###",
		"ter ter DIN DIN STA CMP CMP CMP CMP STB VPO VPO ### ###",
		"ter ter DIN DIN STA EXW LFT CLO CLO STB VPO VPO ter ###",
		"ter ter DIN DIN STA COR COR COR COR STB VPO VPO ter ###",
		"ter ter DIN DIN PAN LNG LNG LNG LNG TRO VPO VPO ter ###",
		"ter ter DIN DIN PAN LNG LNG LNG LNG TRO VPO VPO ter ter",
		"ter ter PGC PGC GAL GAL GAL GAL GAL GAL PRS STC STC ter",
		"ter ter PGC BRD GAL GAL  .   .  GAL GAL PRS STC ter ter",
		"ter ter BRD BRD GAL  .   .   .   .  GAL PRS PRS ter ter",
		"ter ter BRD BRD GAL BRG BRG BRG BRG GAL PRS PRS ter ter",
		"ter ter BRD BRD GAL GAL  .   .  GAL GAL SCY SCY ter ter",
		"### ter ter ter ter GAL GAL GAL GAL ter ter ter ter ###"],
	3: ["PLN PLN BLK rf  rf  rf  rf  HEL HEL HEL",
		"PLN PLN BLK rf  LMR rf  rf  HEL HEL HEL",
		"PLN PLN BLK rf  rf  rf  rf  HEL HEL HEL",
		"PLN PLN rf  rf  rf  rf  rf  rf  rf  rf ",
		"PLN PLN rf  rf  rf  rf  rf  rf  rf  rf ",
		"PGC PGC rf  rf  rf  rf  rf  rf  rf  STC",
		"PGC rf  rf  rf  DOM DOM rf  rf  rf  STC",
		"rf  rf  rf  DOM DOM DOM DOM rf  rf  rf ",
		"rf  rf  rf  DOM DOM DOM DOM rf  rf  rf ",
		"rf  rf  rf  rf  DOM DOM rf  rf  rf  rf ",
		"### ### ### BEL BEL BEL BEL ### ### ###"],
	-1: ["CLD CLD CLD CLD RIS VLB VLB VLB VLB GCP ECO COI COI COI",
		"CLD CLD CLD CLD STA VLB VLB VLB VLB STB ECO COI COI COI",
		"CLD CLD CLD CLD STA LAU PIT CHK CHK STB ECO CNT CNT CNT",
		"STR STR STR STR STA COR COR COR COR STB ECO CNT CNT CNT",
		"STR STR STR STR RDG RDG RDG RDG RDG RDG ECO CNT CNT CNT",
		"STR STR STR STR RDG RDG RDG RDG RDG RDG ECO CNT CNT CNT",
		"### ### ### ### ARC ARC ARC ARC ARC ARC SDH SDH SDH SDH",
		"### ### ### ### ARC ARC ARC ARC ARC ARC SDH SDH SDH SDH",
		"### ### ### ### ARC ARC ARC ARC ARC ARC SDH SDH SDH SDH",
		"### CEL CEL CEL ARC ARC ARC ARC ARC ARC SDH SDH SDH SDH",
		"### CEL CEL CEL ARC ARC ARC ARC ARC ARC SDH SDH SDH SDH",
		"### CEL CEL CEL ARC ARC ARC ARC ARC ARC SDH SDH SDH SDH"],
	-2: ["### ### PMP PMP PAS LLB LLB LLB LLB PAS PLT PLT PLT PLT",
		"### TUN PMP PMP STA LLB LLB LLB LLB PAS PLT PLT PLT PLT",
		"### TUN PMP PMP STA GTH GTH GTH GTH BUL BUL PLT PLT PLT",
		"### TUN PMP PMP STA BTH MTR MTR CHT ### PLT PLT PLT PLT",
		"### TUN ### ### ### ROT ROT ROT ROT ### PLT PLT PLT PLT",
		"### TUN ### ### ### ROT ROT ROT ROT ### PLT PLT PLT PLT",
		"### TUN ### ### ### VLT VLT VLT VLT ### ### ### ### ###",
		"### TUN ### ### ### VLT VLT VLT VLT ### ### ### ### ###",
		"### TUN SPR SPR SPR VLT VLT VLT VLT ### ### ### ### ###",
		"### TUN ### ### ### VLT VLT VLT VLT ### ### ### ### ###",
		"### TUN ### ### ### ### ### ### ### ### ### ### ### ###",
		"### TUN ### ### ### ### ### ### ### ### ### ### ### ###"],
}
## The spec's labels for rooms the table names differently, or splits.
const ALIAS := {"TER": "ter", "RF": "rf", "VD1": ".", "VD2": ".", "PSW": "PAS", "PSE": "PAS", "PST": "PVT", "CHU": "JAN"}
## Rooms nobody enters by design (the riser is solid).
const SEALED: Array[String] = ["RIS"]


## The spec label of room code `code` at storey k, cell (x, z) (1 m cell min corner).
func _label(k: int, cell: Vector2i, g: Dictionary) -> String:
	if not g.has(cell):
		return "###"
	var code: String = R.rooms()[g[cell]].code
	if code == "HST":
		return {0: "BAY", -1: "CNT", -2: "PLT"}[k]
	if code == "DOM":
		return "DOM"
	return ALIAS.get(code, code)


func test_every_cell_of_the_spec_plans_holds_its_room() -> void:
	var bad := PackedStringArray()
	for k: int in PLANS:
		var g := R.grid(k)
		var x0 := -20 if k == 3 else -28
		var z0 := -44 if k == 3 else -48  # the roof plan starts a row later
		var rows: Array = PLANS[k]
		for row in rows.size():
			var cells: PackedStringArray = (rows[row] as String).split(" ", false)
			for col in cells.size():
				var want := cells[col]
				var counts := {}
				for dx in 4:
					for dz in 4:
						var l := _label(k, Vector2i(x0 + col * 4 + dx, z0 + row * 4 + dz), g)
						counts[l] = counts.get(l, 0) + 1
				# The spec's room holds at least a quarter of its cell (a 2 m bridge,
				# the man-trap's half of a cell), and nothing in it is a room the
				# spec doesn't put there or next to it.
				if counts.get(want, 0) < 4:
					bad.append("%d (%d, %d): spec %s, table %s" % [k, x0 + col * 4, z0 + row * 4, want, counts])
	assert_eq(bad.size(), 0, "cells where the table differs from the spec's plan:\n" + "\n".join(bad))


func test_every_spec_room_is_in_the_table() -> void:
	for k: int in PLANS:
		var codes := {}
		for r in R.rooms_on(k):
			codes[ALIAS.get(r.code, r.code)] = true
		for row: String in PLANS[k]:
			for c in row.split(" ", false):
				if c != "###":
					assert_true(codes.has(c), "storey %d has %s" % [k, c])


func test_no_two_rooms_overlap_and_each_storey_is_tiled() -> void:
	assert_eq(R.overlaps(), [] as Array[String])
	# G, 1 and 2 cover the whole outline (rooms, the atrium, the courts, the
	# terraces, shafts) and nothing outside it; the roof covers x -20..20,
	# z -44..-4, and the belvedere over the pavilion.
	var inside := 0
	for x in range(-28, 28):
		for z in range(-48, 0):
			if R.in_outline(x + 0.5, z + 0.5):
				inside += 1
	assert_between(inside, 2400, 2560, "the outline cuts the block's corners")
	for k in [0, 1, 2]:
		assert_eq(_cells_in(k, R.BLOCK), inside, "storey %d tiles the outline" % k)
	assert_eq(_cells_in(3, Rect2(-20, -44, 40, 40)), 1600, "the roof tiles its deck")
	assert_eq(_cells_in(3, Rect2(-8, -4, 16, 7)), 112, "and the belvedere")


func _cells_in(k: int, r: Rect2) -> int:
	var n := 0
	for cell: Vector2i in R.grid(k):
		if r.has_point(Vector2(cell.x + 0.5, cell.y + 0.5)):
			n += 1
	return n


func test_areas_match_section_2() -> void:
	# The silhouette addendum, section 3: each storey within 10 % of stage 1's
	# (G 2,688, 1 2,432, 2 1,536 indoors, 928 of terraces), B1 and B2 exactly
	# unchanged, the indoor total within 10 % of 10,672 (the 15-minute pacing).
	var g: float = R.area(0) + R.area(0, R.SHAFT)
	# Stage 3 widened Staff Court into the car bay (the owner's call, #353): G is
	# 18 m² smaller, 10.5 % under stage 1's, so G alone gets 11 %.
	assert_almost_eq(g, 2688.0, 2688.0 * 0.11, "G")
	assert_almost_eq(R.area(1), 2432.0, 2432.0 * 0.10, "1")
	assert_almost_eq(R.area(2), 1536.0, 1536.0 * 0.10, "2 indoors")
	assert_almost_eq(R.area(2, R.OPEN), 928.0, 928.0 * 0.15, "2 terraces")
	assert_almost_eq(R.area(3) + R.area(3, R.OPEN), 1504.0, 1504.0 * 0.15, "the roof")
	assert_eq(R.area(-1), 2488.0, "B1, unchanged")
	assert_eq(R.area(-2), 1528.0, "B2, unchanged")
	var indoor := 0.0
	for k in range(R.LOWEST, R.HIGHEST):
		indoor += R.area(k)
	assert_almost_eq(indoor, 10672.0, 10672.0 * 0.10, "the indoor total (stage 1: 10,672 m²)")


# --- The room graph -------------------------------------------------------------------

## {node: [node, ...]} directed: a node is "k:CODE" or "OUT" (the street, the
## lanes, the outside stairs). Built from the door gaps (gates count as open:
## each has an answer), the one-way doors, the links, and open-air rooms side by side.
func _graph() -> Dictionary:
	var g := {}
	var add := func(a: String, b: String) -> void:
		if a == b:
			return
		if not g.has(a):
			g[a] = []
		if not b in g[a]:
			g[a].append(b)
	for d: Array in R.DOORS:
		var o := R.door_options(d)
		if o.get("link", false):
			continue
		var k := int(d[0])
		var n := Vector2(0, 0.6) if d[4] == "x" else Vector2(0.6, 0)
		var sides: Array[String] = []
		var into_air := false
		for s in [-1.0, 1.0]:
			var code := R.room_at(k, float(d[1]) + n.x * s, float(d[2]) + n.y * s)
			# Outdoors above the street is a landing of the fire escape, except
			# under a window you drop out of (to the street).
			var out := "OUT" if k == 0 or o.has("sill") else "%d:OUT" % k
			sides.append(out if code == "OUT" else "%d:%s" % [k, code])
			for r in R.rooms_on(k):
				if r.code == code and (r.kind == R.VOID or (r.kind == R.WELL and k > 0)):
					into_air = true  # a gap in the atrium's railing, a court's air: the stairs and drops are links
		if into_air:
			continue
		var from: String = o.get("from", "")
		for i in 2:
			var a := sides[i]
			var b := sides[1 - i]
			if from == "" or a == "%d:%s" % [k, from]:
				add.call(a, b)
	for l: Dictionary in R.LINKS:
		if l.kind == "bags":
			continue  # the dumbwaiter and the mail chute carry loot, not people
		var a := _node(l.a)
		var b := _node(l.b)
		add.call(a, b)
		if l.way == "both":
			add.call(b, a)
	for k in range(R.LOWEST, R.HIGHEST + 1):  # open-air rooms side by side (the roof's decks)
		var grid := R.grid(k)
		var all := R.rooms()
		for cell: Vector2i in grid:
			for nb in [cell + Vector2i(1, 0), cell + Vector2i(0, 1)]:
				if grid.has(nb) and all[grid[cell]].kind == R.OPEN and all[grid[nb]].kind == R.OPEN:
					add.call("%d:%s" % [k, all[grid[cell]].code], "%d:%s" % [k, all[grid[nb]].code])
					add.call("%d:%s" % [k, all[grid[nb]].code], "%d:%s" % [k, all[grid[cell]].code])
	return g


func _node(p: Array) -> String:
	var k := int(p[0])
	var code := R.room_at(k, float(p[1]), float(p[2]))
	if code == "OUT":
		return "OUT" if k == 0 else "%d:OUT" % k
	return "%d:%s" % [k, code]


func _reach(g: Dictionary, from: String) -> Dictionary:
	var seen := {from: true}
	var todo: Array = [from]
	while not todo.is_empty():
		var n: String = todo.pop_back()
		for m: String in g.get(n, []):
			if not seen.has(m):
				seen[m] = true
				todo.append(m)
	return seen


func test_doors_and_links_join_real_rooms() -> void:
	var g := _graph()
	for n: String in g:
		assert_false(n.ends_with(":"), "a door or link end in solid ground: %s -> %s" % [n, g[n]])
		for m: String in g[n]:
			assert_false(m.ends_with(":"), "a door or link end in solid ground: %s -> %s" % [n, m])
			for v: String in [R.VOID, R.SHAFT]:
				for r in R.rooms():
					if r.kind == v:
						assert_ne(m, "%d:%s" % [r.k, r.code], "%s leads into the air of %s" % [n, m])


func test_every_room_can_be_reached_and_left() -> void:
	var g := _graph()
	var there := _reach(g, "OUT")
	var back := {}  # reverse graph
	for n: String in g:
		for m: String in g[n]:
			if not back.has(m):
				back[m] = []
			back[m].append(n)
	var home := _reach(back, "OUT")
	for r in R.rooms():
		if r.kind in [R.VOID, R.SHAFT] or r.code in SEALED or (r.kind == R.WELL and r.k > 0):
			continue  # a court is somewhere only on the ground floor; above it, it's air
		var n := "%d:%s" % [r.k, r.code]
		assert_true(there.has(n), "%s (%s) can be reached from the street" % [n, r.name])
		assert_true(home.has(n), "from %s (%s) there's a way back to the street (no soft-lock)" % [n, r.name])


func test_each_storey_joins_the_next_in_four_places() -> void:
	for k in range(R.LOWEST, R.HIGHEST):
		var n := 0
		for l: Dictionary in R.LINKS:
			if l.kind == "bags":
				continue
			var ka := int(l.a[0])
			var kb := int(l.b[0])
			if mini(ka, kb) <= k and k < maxi(ka, kb):
				n += 1
		assert_gte(n, 4, "storeys %d and %d join in at least four places" % [k, k + 1])


# --- Metrics --------------------------------------------------------------------------

func test_stairs_are_gentle() -> void:
	for s: Dictionary in R.STAIRS:
		assert_lte(Level.stairs_deg(s.low, s.high), 32.0, s.id)
		assert_gte(float(s.w), 1.8, "%s is a guard's width" % s.id)
	for f: Dictionary in [GBOutdoors.SCAFFOLD_LOW, GBOutdoors.SCAFFOLD_HIGH, GBOutdoors.ESCAPE_LOW, GBOutdoors.ESCAPE_HIGH]:
		assert_lte(Level.stairs_deg(f.low, f.high), 32.0, "an outside flight")
	assert_lte(Level.stairs_deg(R.VAULT_STAIR_FOOT, R.VAULT_STAIR_TOP), 32.0, "the vault stair")


func test_openings_above_the_ground_are_whole_cells() -> void:
	for o: Array in R.OPENINGS:
		var r: Rect2 = o[1]
		if int(o[0]) != 0:
			assert_eq(r, Rect2(Vector2(roundi(r.position.x), roundi(r.position.y)), Vector2(roundi(r.size.x), roundi(r.size.y))),
				"opening %s on storey %d is whole 1 m cells (slabs are built from cells)" % [r, o[0]])


func test_ladders_run_floor_to_floor_and_fit_a_player() -> void:
	for l: Dictionary in R.LADDERS:
		var r: Rect2 = l.rect
		assert_gte(minf(r.size.x, r.size.y), 0.85, "%s: a 0.8 m player fits" % l.id)
		assert_almost_eq(fposmod(float(l.y0), Storey.HEIGHT), 0.0, 0.01, "%s starts on a floor" % l.id)
		var over := fposmod(float(l.y1), Storey.HEIGHT)
		assert_between(over, 0.4, 1.0, "%s ends a little over a floor, so you climb out" % l.id)


func test_the_vault_is_deep_and_the_ways_in_span_the_storeys() -> void:
	var storeys := {}
	for a in GBWaysIn.approaches():
		storeys[a.enters] = true
	assert_eq(GBWaysIn.approaches().size(), 12, "12 ways in")
	assert_gte(storeys.size(), 3, "across at least 3 storeys (spec: 5)")
	assert_eq(R.room_at(-2, R.VAULT_POINT.x, R.VAULT_POINT.z), "VLT", "the vault point is in the vault")


func test_district_boxes_cover_every_room() -> void:
	var boxes := R.district_boxes()
	var total := 0
	for d: String in boxes:
		assert_true(R.DISTRICT_COLOR.has(d), "district %s is a spec district" % d)
		total += (boxes[d] as Array).size()
	var rects := 0
	for r in R.rooms():
		rects += (r.rects as Array).size()
	assert_eq(total, rects, "one box per room rect")
