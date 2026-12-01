class_name GBLinks
extends RefCounted
## The Grand Bank's links between storeys, inside the block (stage 1, #351;
## spec section 3, "the 20 links"): the straight stairs (GrandBankRooms.STAIRS),
## the climb volumes (LADDERS) with their rungs, the laundry chute's box, the
## dome's glass, catwalk and hatch, the skylights, the crawl ducts, and markers
## for the loot-only links whose machines are stage 2's (the dumbwaiter and the
## mail chute). The floors' holes and their railings are GBShell's (OPENINGS).
##
## Everything solid here is a shape on one StaticBody3D ("ShellLinks", in the
## navmesh's parse), except the dome's glass, which guards mustn't path on.

const C_LADDER := Color(0.3, 0.32, 0.35)
const C_GLASS := Color(0.6, 0.8, 0.95, 0.45)
const C_MACHINE := Color(0.4, 0.37, 0.33)
const RUNG_STEP := 0.45

## The dome's catwalk from the sign's strip to the hatch over the bridge.
const CATWALK := Rect2(-0.7, -10.4, 1.4, 6.4)
const DOME_HATCH := Rect2(-0.7, -11.6, 1.4, 1.2)
const DOME_Y := 11.1
## The dumbwaiter's column (a shaft whose cage is stage 2's), on every storey B1..2.
const DUMBWAITER := Rect2(-20, -44, 1, 1)


static func build(lvl: Level) -> void:
	var body := StaticBody3D.new()
	body.name = "ShellLinks"
	lvl._nav.add_child(body, true)
	for s: Dictionary in GrandBankRooms.STAIRS:
		GBShell._k = Storey.of(s.low.y)
		GBShell._tag(lvl._add_stairs(s.id, s.low, s.high, s.w))
	for l: Dictionary in GrandBankRooms.LADDERS:
		add_ladder(lvl, l)
	_dome(lvl, body)
	_vents(lvl)
	_skylights(lvl)
	_loot_links(lvl, body)


## A climb volume (Ladder) and its rails and rungs on `wall`, split by storey
## so no batch spans two.
static func add_ladder(lvl: Level, l: Dictionary) -> Ladder:
	var r: Rect2 = l.rect
	var lad := Ladder.new()
	lad.name = l.id
	var box := AABB(Vector3(r.position.x, l.y0, r.position.y), Vector3(r.size.x, l.y1 - l.y0, r.size.y))
	if lvl.mirrored:
		box.position.x = -(box.position.x + box.size.x)
	lad.box = box
	var toward: Vector3 = {"n": Vector3(0, 0, -1), "s": Vector3(0, 0, 1), "w": Vector3(-1, 0, 0), "e": Vector3(1, 0, 0)}[l.wall]
	lad.toward = Vector3(-toward.x, 0, toward.z) if lvl.mirrored else toward
	lvl.add_child(lad, true)
	# The rungs: along the wall side, from the bottom floor to the top floor.
	var along_x: bool = l.wall in ["n", "s"]
	var line: float = {"n": r.position.y + 0.06, "s": r.end.y - 0.06, "w": r.position.x + 0.06, "e": r.end.x - 0.06}[l.wall]
	var mid := r.get_center()
	var half := 0.3
	var top: float = l.y1 - 0.6
	var y: float = l.y0 + 0.3
	while y < top + 0.01:
		GBShell._k = floori(y / Storey.HEIGHT + 0.001)
		var c := Vector3(mid.x, y, line) if along_x else Vector3(line, y, mid.y)
		var size := Vector3(half * 2.0, 0.05, 0.05) if along_x else Vector3(0.05, 0.05, half * 2.0)
		var mi := lvl._visual_box(lvl, c, size, C_LADDER)
		mi.set_meta("storey", GBShell._k)
		y += RUNG_STEP
	var k0 := floori(l.y0 / Storey.HEIGHT + 0.001)
	var k1 := floori(top / Storey.HEIGHT + 0.001)
	for k in range(k0, k1 + 1):
		var y_a := maxf(l.y0, Storey.y(k))
		var y_b := minf(top + 0.6, Storey.y(k + 1))
		if y_b - y_a < 0.1:
			continue
		for s in [-half, half]:
			var c := Vector3(mid.x + s, (y_a + y_b) / 2.0, line) if along_x else Vector3(line, (y_a + y_b) / 2.0, mid.y + s)
			var mi := lvl._visual_box(lvl, c, Vector3(0.06, y_b - y_a, 0.06), C_LADDER)
			mi.set_meta("storey", k)
	return lad


## The glass dome (solid, not walkable: railed off, and kept out of the
## navmesh), its catwalk from the sign strip and the hatch onto the bridge.
static func _dome(lvl: Level, body: StaticBody3D) -> void:
	GBShell._k = 3
	var dome := Rect2(-8, -20, 16, 16)
	var glass := StaticBody3D.new()
	glass.name = "DomeGlass"
	lvl.add_child(glass, true)
	for part in Level.cut_rects(dome, [Rect2(CATWALK.position.x, DOME_HATCH.position.y, CATWALK.size.x, CATWALK.end.y - DOME_HATCH.position.y)] as Array[Rect2]):
		var c := part.get_center()
		GBShell.add_box(lvl, glass, Vector3(c.x, DOME_Y - 0.05, c.y), Vector3(part.size.x, 0.1, part.size.y), C_GLASS, false)
	var cw := CATWALK.get_center()
	GBShell.add_box(lvl, body, Vector3(cw.x, DOME_Y - 0.1, cw.y), Vector3(CATWALK.size.x, 0.2, CATWALK.size.y), GBShell.C_SLAB, false)
	# Railings along both sides and across the far end (past the hatch).
	for x in [CATWALK.position.x, CATWALK.end.x]:
		GBShell.add_box(lvl, body, Vector3(x, DOME_Y + Level.EDGE_H / 2.0, (DOME_HATCH.position.y + CATWALK.end.y) / 2.0),
			Vector3(GBShell.RAIL_T, Level.EDGE_H, CATWALK.end.y - DOME_HATCH.position.y), GBShell.C_RAIL)
	GBShell.add_box(lvl, body, Vector3(cw.x, DOME_Y + Level.EDGE_H / 2.0, DOME_HATCH.position.y),
		Vector3(CATWALK.size.x, Level.EDGE_H, GBShell.RAIL_T), GBShell.C_RAIL)
	var hc := DOME_HATCH.get_center()
	lvl._add_scripted_obstacle(Hatch.new(), "dome_hatch", "DomeHatch", Vector3(hc.x, DOME_Y - 0.05, hc.y),
		Vector3(DOME_HATCH.size.x, 0.1, DOME_HATCH.size.y), Color(0.42, 0.44, 0.46))


## The crawl ducts: the laundry vent (B1, into the vault lobby) and the cart
## hatch's pass-through (B2, the gate hall to the rotunda beside the man-trap).
## A grate shuts each one's near end.
static func _vents(lvl: Level) -> void:
	var b1 := Storey.y(-1)
	var b2 := Storey.y(-2)
	GBShell._k = -1
	lvl._add_vent("LaundryVent", Vector3(-6, b1, -39.4), Vector3(-6, b1, -40.6))
	lvl._add_vent_grate("laundry_vent", "LaundryVentGrate", Vector3(-6, b1, -39.4), true)
	GBShell._k = -2
	lvl._add_vent("CartHatch", Vector3(5, b2, -36.6), Vector3(5, b2, -31.4))
	lvl._add_vent_grate("cart_hatch", "CartHatchGrate", Vector3(5, b2, -36.6), true)


## The three skylights in the terraces (glass cutter, or kick them in): over
## the trading floor (the scaffolding's way in), the control room and the
## renovated wing.
static func _skylights(lvl: Level) -> void:
	var one := Storey.y(1)
	for s: Array in [["skylight_trd", "SkylightTrading", Vector3(-24, one, -12)], ["skylight_ctl", "SkylightControl", Vector3(24, one, -18)],
			["skylight_ren", "SkylightRenovation", Vector3(-24, one, -42)]]:
		lvl._add_skylight(s[0], s[1], s[2], Vector2(2, 2))


## The loot-only links, as their shells: the dumbwaiter's column on each storey
## from B1 to 2, the mail chute's mouth on the trading floor and its outlet in
## the mail room. Stage 2 makes them carry bags.
static func _loot_links(lvl: Level, body: StaticBody3D) -> void:
	var c := DUMBWAITER.get_center()
	for k in range(-1, 3):
		GBShell._k = k
		GBShell.add_box(lvl, body, Vector3(c.x, Storey.y(k) + Level.WALL_H / 2.0, c.y), Vector3(DUMBWAITER.size.x, Level.WALL_H, DUMBWAITER.size.y), C_MACHINE)
	GBShell._k = 1
	GBShell.add_box(lvl, body, Vector3(-26, Storey.y(1) + 0.6, -23.6), Vector3(0.9, 1.2, 0.5), C_MACHINE)  # the mouth
	GBShell._k = 0
	GBShell.add_box(lvl, body, Vector3(-26, 0.5, -24.4), Vector3(0.9, 1.0, 0.5), C_MACHINE)  # the outlet
