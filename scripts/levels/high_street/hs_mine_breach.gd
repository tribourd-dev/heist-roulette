class_name HSMineBreach
extends RefCounted
## The forgotten mine's way down under the vault, and the way up into it (#830;
## spec "The mine under the vault"). The mine is older than the bank: the bank
## was built on top of it and nobody remembered. So its galleries keep their own
## lines (HSRooms TUN, INC, DRF, UVL: none lines up with a room above), the
## bank's foundations cut across them (a footing you squeeze round in the drift,
## a pier stood on the old rail in the chamber) and the vault's underside shows
## in the chamber's roof.
##
## - Two old inclines (INCLINES, ramps like the stairs but not HSLinks.STAIRS:
##   no storey signs, no bank treads): from the tunnel's crawl (B1) down to the
##   landing gallery INC (B2's level), and on down to the drift DRF (B3).
## - The chamber UVL right under the vault: the vault's underside (a 0.8 m slab
##   under the vault level's own, so a metre of floor overhead) with the drill's
##   mark (HSVaultFloor, the plug filling BREACH, a permanent hole in the vault's
##   floor: HSLinks.holes_on), a crate platform under it to stand on, a crate
##   step up to that.
## - Through: the plug's gone (a real opening), the rim and the rubble show, a
##   rope ladder hangs from the rim to the platform (a Ladder: players climb with
##   empty hands; bags are dropped down the hole and land on the platform).
## - The old coal shaft (HOIST, a LootLift like the dumbwaiter: loot only, never
##   people) from the workings MIN up to the café's bin yard, so bags leave by the
##   mine: the freezer's ladder takes no loot. Gold is too heavy for it.
##
## Greybox: every node is named for the art kit's kinds (vault_underside,
## drill_target, crate_platform, breach_rim, breach_rubble, rope_ladder,
## bank_footing, bank_pier, coal_trail) and listed in docs/ASSET_MANIFEST.md.
## Plan space, unmirrored; placed with the level's helpers.

const B1 := -3.7
const B2 := -7.4
const B3 := -11.1
## The two inclines: [id, high end (floor point), low end, width, the opening in the high storey's floor].
const INCLINES := [
	# #863: each opening is as long as its incline, so the road keeps its headroom all the way down; the
	# lower one is a timber trestle 1.8 m wide down the north side of a stope, open to the stall below.
	["MineInclineUpper", Vector3(-18, B1, -36), Vector3(-10, B2, -36), 3.6, Rect2(-18, -38, 8, 4)],
	["MineInclineLower", Vector3(-8, B2, HSMineshaft.TRACK_Z), Vector3(0, B3, HSMineshaft.TRACK_Z), 1.8, Rect2(-8, -38, 8, 4)],
]
## The hole in the vault's floor (plan x/z), the mark's centre, and the vault's underside overhead.
const BREACH := Rect2(-11.8, -29.8, 1.6, 1.6)
const UNDERSIDE_Y := -8.4
## The crate platform under the mark (its top 0.7 m up: standing on it, the mark is overhead), its step.
const PLATFORM := Rect2(-12.2, -30.2, 2.4, 2.4)
const PLATFORM_H := 0.7
const STEP := Rect2(-9.6, -29.5, 0.8, 1.0)
const STEP_H := 0.3
## The rope ladder's climb volume, along the hole's far side from the step (its rungs on "n").
const LADDER := Rect2(-11.6, -29.75, 1.2, 0.8)
## The old coal shaft: its centre (plan x/z), the bin yard's opening, where a bag comes out at each stop.
const HOIST := Vector2(-23.0, -29.5)
const HOIST_HOLE := Rect2(-23.35, -29.85, 0.7, 0.7)
const HOIST_OUT_Z := -28.5
const HOIST_ID := "coal_hoist"
## Each stop's panel (plan x/z off the shaft's centre): on the bank's wall in the workings, a metre north;
## on a post in the bin yard. Both clear of the name plates on the other side of that wall (the archive's,
## the lockers': HSDressing keeps a reach round every interactable).
const PANEL_AT: Array[Vector2] = [Vector2(0.71, -1.0), Vector2(-1.3, 0.0)]  # (#863: on the foundation's concrete, 9 cm proud of the wall)

const C_CONCRETE := Color(0.5, 0.5, 0.48)
const C_VAULT_FLOOR := Color(0.48, 0.40, 0.33)
const C_MARK := Color(0.85, 0.12, 0.08)
const C_CRATE := Color(0.42, 0.31, 0.19)
const C_ROPE := Color(0.62, 0.5, 0.3)
const C_RUST := Color(0.42, 0.22, 0.12)
const C_COAL := Color(0.07, 0.07, 0.075)
const C_PANEL := Color(0.25, 0.3, 0.35)

## The story pieces: [node name, centre (plan), size, colour, solid].
const PIECES := [
	# The bank's footing under the gate hall's wall crosses the drift where it turns: squeeze round it.
	["BankFooting", Vector3(1.825, B3 + 1.7, -31.5), Vector3(2.05, 3.4, 2.0), C_CONCRETE, true],
	# A pier of the bank's, poured straight across the old rail in the chamber (the rail stops either side).
	# The kit's bank_pier's proportions: long across the rail.
	["BankPier", Vector3(-4.0, B3 + 1.35, -27.5), Vector3(1.1, 2.7, 2.0), C_CONCRETE, true],
	# The rail (gauge 0.7, as the workings'): not "MineRail*", which HSCellarArt reads as the workings' pair.
	["ChamberRailA", Vector3(-9.6, B3 + 0.03, -27.6), Vector3(10.0, 0.06, 0.06), C_RUST, false],
	["ChamberRailB", Vector3(-9.6, B3 + 0.03, -26.9), Vector3(10.0, 0.06, 0.06), C_RUST, false],
	["ChamberRailA", Vector3(-2.4, B3 + 0.03, -27.6), Vector3(2.0, 0.06, 0.06), C_RUST, false],
	["ChamberRailB", Vector3(-2.4, B3 + 0.03, -26.9), Vector3(2.0, 0.06, 0.06), C_RUST, false],
	# Coal dust trodden along the drift (off the incline's foot, west of the footing), and a heap where the
	# old working stopped.
	["CoalTrail", Vector3(1.4, B3 + 0.012, -36.0), Vector3(2.6, 0.01, 1.2), C_COAL, false],
	["CoalTrail", Vector3(0.0, B3 + 0.012, -31.15), Vector3(0.9, 0.01, 5.3), C_COAL, false],
	["CoalHeapChamber", Vector3(-14.0, B3 + 0.25, -31.0), Vector3(1.4, 0.5, 1.4), C_COAL, true],
]


## Every opening the mine makes in storey k's floor: the inclines' (in their high storey) and the
## breach in the vault's (B2). Pure.
static func holes_on(k: int) -> Array[Rect2]:
	var out: Array[Rect2] = []
	for inc: Array in INCLINES:
		if Storey.of(float((inc[1] as Vector3).y)) == k:
			out.append(inc[4])
	if k == -2:
		out.append(BREACH)
	return out


## The walk (plan) from the tunnel's mouth to the platform's top: crouched through the crawl and down
## the squeeze and down the first incline, on down the trestle, round the footing, into the chamber, up the crates. Each item
## a point or [point, "crouch" | "climb"] (ApproachCheck's). Pure.
static func walk_down(mouth: Vector3) -> Array:
	var z := HSMineshaft.TRACK_Z
	return [[mouth, "crouch"], [Vector3(-21.0, B1, HSMineshaft.SQUEEZE_Z), "crouch"], [Vector3(-18.6, B1, HSMineshaft.SQUEEZE_Z), "crouch"], [Vector3(-18.0, B1, z), "crouch"],
		Vector3(-16.9, B1 - 1.1 * HSMineshaft.FALL, z), Vector3(-10.0, B2, z), Vector3(-8.0, B2, z), Vector3(0.0, B3, z), Vector3(1.0, B3, -35),
		Vector3(0.0, B3, -33.2), Vector3(0.0, B3, -30), Vector3(-8.2, B3, -29),
		[Vector3(-8.2, B3 + STEP_H + 0.05, -29), "climb"], [Vector3(-9.2, B3 + STEP_H, -29), "climb"], [Vector3(-9.2, B3 + PLATFORM_H + 0.1, -29), "climb"],
		[Vector3(-10.4, B3 + PLATFORM_H + 0.1, -29), "climb"], Vector3(-11.0, B3 + PLATFORM_H, -29)]


## Up the rope ladder through the hole and off it onto the vault's floor (open: the plug's gone). Pure.
static func climb_up() -> Array:
	var c := BREACH.get_center()
	return [[Vector3(c.x, B2 + 0.1, c.y), "climb"], [Vector3(c.x, B2 + 0.1, BREACH.position.y - 0.8), "climb"],
		Vector3(BREACH.position.x - 1.2, B2, BREACH.position.y - 0.8)]


## Builds it all; returns {floor: HSVaultFloor, hoist: LootLift}.
static func build(lvl: HighStreetLevel) -> Dictionary:
	for inc: Array in INCLINES:
		lvl._add_stairs(inc[0], inc[2], inc[1], inc[3], not HSMineshaft.on())
	_underside(lvl)
	var plug := _plug(lvl)
	_platform(lvl)
	_ladder(lvl, plug)
	for p: Array in PIECES:
		if p[4]:
			lvl._box(lvl._nav, p[0], p[1], p[2], p[3])
		else:
			var mi := lvl._visual_box(lvl, p[1], p[2], p[3])
			mi.name = p[0]
	var hoist := _hoist(lvl)
	return {"floor": plug, "hoist": hoist}


## The vault's underside in the chamber's roof: a slab from UNDERSIDE_Y up to the vault level's own,
## over the whole chamber, round the breach.
static func _underside(lvl: Level) -> void:
	var top := B2 - 0.2
	var room: Rect2 = (HSRooms.room("UVL").rects as Array)[0]
	for part in Level.cut_rects(room, [BREACH] as Array[Rect2]):
		var c := part.get_center()
		lvl._box(lvl._nav, "VaultUnderside", Vector3(c.x, (UNDERSIDE_Y + top) / 2.0, c.y),
			Vector3(part.size.x, top - UNDERSIDE_Y, part.size.y), C_CONCRETE)


## The plug in the breach: the vault's floor from above, the marked underside from below.
static func _plug(lvl: HighStreetLevel) -> HSVaultFloor:
	var c := BREACH.get_center()
	var f := HSVaultFloor.new()
	var size := Vector3(BREACH.size.x, B2 - UNDERSIDE_Y, BREACH.size.y)
	lvl._add_scripted_obstacle(f, HSVaultFloor.ID, "VaultFloor", Vector3(c.x, (B2 + UNDERSIDE_Y) / 2.0, c.y), size, C_VAULT_FLOOR)
	f.platform_y = lvl.to_global(Vector3(0, B3 + PLATFORM_H, 0)).y
	f.floor_y = lvl.to_global(Vector3(0, B2, 0)).y
	# The drill's mark, painted on the underside (hides with the plug's box).
	var mesh := f.get_node("Mesh") as Node3D
	for yaw in [PI / 4.0, -PI / 4.0]:
		var bar := lvl._visual_box(mesh, Vector3.ZERO, Vector3(1.1, 0.02, 0.14), C_MARK)
		bar.name = "DrillTarget"
		bar.position = Vector3(0, -size.y / 2.0 - 0.015, 0)
		bar.rotation.y = yaw
	# Shown once it's through: the broken rim round the hole on the vault's floor, the rubble below.
	for r: Array in rim_boxes():
		_shown(lvl, f, "BreachRim", r[0], r[1], C_CONCRETE)
	for r: Array in rubble_boxes():
		_shown(lvl, f, "BreachRubble", r[0], r[1], C_CONCRETE)
	return f


## The broken rim round the hole, on the vault's floor: [centre, size] (plan). Pure.
static func rim_boxes() -> Array:
	var c := BREACH.get_center()
	return [[Vector3(c.x, B2 + 0.04, BREACH.position.y - 0.15), Vector3(2.0, 0.08, 0.3)],
		[Vector3(c.x, B2 + 0.04, BREACH.end.y + 0.15), Vector3(2.0, 0.08, 0.3)],
		[Vector3(BREACH.position.x - 0.15, B2 + 0.04, c.y), Vector3(0.3, 0.08, 1.6)],
		[Vector3(BREACH.end.x + 0.15, B2 + 0.04, c.y), Vector3(0.3, 0.08, 1.6)]]


## The rubble that fell through: two lumps on the crates, one on the chamber's floor west of them
## (clear of the rails and the coal heap): [centre, size] (plan). Pure.
static func rubble_boxes() -> Array:
	var c := BREACH.get_center()
	var top := B3 + PLATFORM_H
	return [[Vector3(c.x + 0.5, top + 0.12, c.y + 0.6), Vector3(0.5, 0.24, 0.4)],
		[Vector3(c.x - 0.6, top + 0.08, c.y + 0.4), Vector3(0.4, 0.16, 0.5)],
		[Vector3(PLATFORM.position.x - 0.6, B3 + 0.1, c.y), Vector3(0.4, 0.2, 0.6)]]


## Every greybox piece this builds, as [name, centre, size] (plan; the ladder's rungs and the plug's
## mark aside): what the clipping check (test_high_street_mine_breach.gd) holds to the walls and each other.
static func pieces() -> Array:
	var out: Array = []
	for p: Array in PIECES:
		out.append([p[0], p[1], p[2]])
	var pc := PLATFORM.get_center()
	out.append(["CratePlatform", Vector3(pc.x, B3 + PLATFORM_H / 2.0, pc.y), Vector3(PLATFORM.size.x, PLATFORM_H, PLATFORM.size.y)])
	var s := STEP.get_center()
	out.append(["CratePlatformStep", Vector3(s.x, B3 + STEP_H / 2.0, s.y), Vector3(STEP.size.x, STEP_H, STEP.size.y)])
	for r: Array in rim_boxes():
		out.append(["BreachRim", r[0], r[1]])
	for r: Array in rubble_boxes():
		out.append(["BreachRubble", r[0], r[1]])
	for i in PANEL_AT.size():
		var y := B1 if i == 0 else 0.0
		out.append(["CoalHoistPanel", Vector3(HOIST.x + PANEL_AT[i].x, y + 1.1, HOIST.y + PANEL_AT[i].y), Vector3(0.1, 0.5, 0.6)])
	out.append(["CoalHoistPost", Vector3(HOIST.x + PANEL_AT[1].x, 0.43, HOIST.y + PANEL_AT[1].y), Vector3(0.12, 0.86, 0.12)])
	return out


## A visual piece the plug shows once it's through (never batched: it's the obstacle's).
static func _shown(lvl: Level, f: HSVaultFloor, n: String, at: Vector3, size: Vector3, colour: Color) -> MeshInstance3D:
	var mi := lvl._visual_box(lvl, at, size, colour)
	mi.name = n
	mi.set_meta("no_batch", true)
	mi.visible = false
	f.shown_open.append(mi)
	return mi


## The crates to stand on under the mark, and the one to step up by.
static func _platform(lvl: Level) -> void:
	var c := PLATFORM.get_center()
	lvl._box(lvl._nav, "CratePlatform", Vector3(c.x, B3 + PLATFORM_H / 2.0, c.y), Vector3(PLATFORM.size.x, PLATFORM_H, PLATFORM.size.y), C_CRATE)
	var s := STEP.get_center()
	lvl._box(lvl._nav, "CratePlatformStep", Vector3(s.x, B3 + STEP_H / 2.0, s.y), Vector3(STEP.size.x, STEP_H, STEP.size.y), C_CRATE)


## The rope ladder from the rim down to the platform: its climb volume (live only once it's through)
## and its rungs (shown then).
static func _ladder(lvl: Level, f: HSVaultFloor) -> void:
	var lad := Ladder.new()
	lad.name = "RopeLadder"
	var y0 := B3 + PLATFORM_H
	var y1 := B2 + 0.7
	var box := AABB(Vector3(LADDER.position.x, y0, LADDER.position.y), Vector3(LADDER.size.x, y1 - y0, LADDER.size.y))
	if lvl.mirrored:
		box.position.x = -(box.position.x + box.size.x)
	lad.toward = Vector3(0, 0, -1)
	lad.box = AABB()
	lvl.add_child(lad, true)
	f.ladder = lad
	f.ladder_box = box
	var line := LADDER.position.y + 0.06
	var mid := LADDER.get_center().x
	var y := y0 + 0.3
	while y < B2 - 0.05:
		_shown(lvl, f, "RopeLadder", Vector3(mid, y, line), Vector3(0.6, 0.05, 0.05), C_ROPE)
		y += 0.3
	for sx in [-0.3, 0.3]:
		_shown(lvl, f, "RopeLadder", Vector3(mid + sx, (y0 + B2) / 2.0, line), Vector3(0.03, B2 - y0, 0.03), C_ROPE)


## The old coal shaft from the workings up to the café's bin yard: a loot lift, a panel at each end.
static func _hoist(lvl: HighStreetLevel) -> LootLift:
	var lift := LootLift.new()
	lift.name = "CoalHoist"
	lift.heist = lvl.heist
	lift.stops = [B1, 0.0] as Array[float]
	lift.stop_names = [I18n.t("the old coal workings"), I18n.t("the bin yard")] as Array[String]
	lift.per_storey = 8.0
	lift.capacity = 1
	lift.physical = false
	lift.home_stop = 0
	lift.center = lvl._m(Vector3(HOIST.x, 0, HOIST.y))
	lift.size = HOIST_HOLE.size
	lift.lift_name = HOIST_ID
	lift.label = I18n.t("coal hoist")
	for y in lift.stops:
		lift.out_spots.append(lvl._m(Vector3(HOIST.x, y + 0.25, HOIST_OUT_Z)))
	lvl.add_child(lift, true)
	for i in lift.stops.size():
		var panel := LiftPanel.new()
		panel.lift = lift
		panel.stop = i
		lvl._add_scripted_obstacle(panel, "%s_%d" % [HOIST_ID, i], "CoalHoistPanel", Vector3(HOIST.x + PANEL_AT[i].x, lift.stops[i] + 1.1, HOIST.y + PANEL_AT[i].y),
			Vector3(0.1, 0.5, 0.6), C_PANEL)
		if i == lift.stops.size() - 1:  # the yard's panel stands on a post
			lvl._box(lvl._nav, "CoalHoistPost", Vector3(HOIST.x + PANEL_AT[i].x, lift.stops[i] + 0.43, HOIST.y + PANEL_AT[i].y),
				Vector3(0.12, 0.86, 0.12), C_PANEL)
	return lift
