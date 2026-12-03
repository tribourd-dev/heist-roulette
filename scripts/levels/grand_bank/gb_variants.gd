class_name GBVariants
extends RefCounted
## The Grand Bank's seeded variation (stage 6, #356; spec section 7). Stage 2
## and 3 built `vault_lock`, `timelock`, `cash`, `second_key`, `lane_guard`,
## `shift_change` and the deposit boxes; this adds the rest, each from
## Level.choice(), so the same seed is the same bank on every peer and odd
## seeds are their even neighbour mirrored:
##
## | choice | options | what changes | how a casing crew finds out |
## |---|---|---|---|
## | `reno` | 3 | which wing is being renovated: 0 the first floor's north-west wing (its hole down to the canteen, as stage 1 built it); 1 the vice-presidents' offices (the hole is boarded; the control room's skylight is a tarp, open and quiet); 2 half the deposit hall (the hole is boarded; a stud wall through to the counting room can be kicked in) | the brief; the tarp from the terraces; the plasterboard |
## | `shortcuts` | 20 | which 3 of the 6 inside-opening shortcuts are already open (the roof bulkhead, the kitchen door, Stair A's chained flight, the booth's back door, the fire escape's door, the executive staff door) | an open door is an open door |
## | `tunnel` | 2 | the spur to the vault's wall open, or collapsed (rubble in its mouth: no drilling in from the tunnel) | the rubble, from the tunnel |
## | `tubes` | 2 | where the Exchange's dial points at the start: the cash office or the counting room | the dial |
## | `cams_down` | 6 | which two cameras are out of order (dark, they see nobody) | no light, no LED |
## | `shift` | 2 | the patrols' direction (every walking guard's round, reversed) | watching them |
##
## The original layout (seeds 0 and 1) is option 0 of everything: nothing open,
## nothing collapsed, every camera working, as stages 1–5 built and tested it.
##
## Decided here (stage 6): the scaffolding stays in the west alley on every
## layout, because two of the twelve ways in (and two job routes) climb it; the
## renovation moves its hole, tarp and stud wall instead. Its skylight over the
## renovated wing stays glass (a drop on every layout, as before).

const ONE := 3.7
const B1 := -3.7
const B2 := -7.4
## The six shortcuts that open from the inside: interact ids (GBWaysIn).
const SHORTCUTS: Array[String] = ["bulkhead", "kitchen_door", "stair_a_chain", "booth_door", "escape_door", "president_door"]
const RENO_WINGS: Array[String] = ["north_west", "vice_presidents", "deposit_hall"]
const RENO_TEXT := {
	"north_west": "RENOVATION: the first floor's north-west wing — a hole through to the canteen",
	"vice_presidents": "RENOVATION: the vice-presidents' offices — a tarp over the control room's skylight",
	"deposit_hall": "RENOVATION: half the deposit hall — plasterboard through to the counting room",
}
## The renovation hole in the first floor (GrandBankRooms' holes on storey 1).
const RENO_HOLE := Rect2(-20, -39, 2, 2)
## The stud wall in the deposit hall's south wall, into the counting room (B1).
const STUD_WALL := Vector3(23.5, B1, -24)
## The spur's mouth off the tunnel (B2), where it collapses.
const SPUR_MOUTH := Vector3(-20, B2, -14)
## Pairs of cameras out of order (`cams_down`): six, none of them the vault's
## own two, so the deep end is always watched.
const CAM_PAIRS := [["CamTellers", "CamMail"], ["CamATM", "CamDock"], ["CamLoans", "CamTrading"],
	["CamSecurity", "CamGallery"], ["CamEntrance", "CamDeposit"], ["CamBay", "CamMezzanine"]]
## Where the dial points at the start (`tubes`): TubeNetwork.ORDER indices.
const DIALS: Array[int] = [1, 5]


## Every choice for `lvl`'s layout: {reno, shortcuts (ids open), tunnel_open,
## dial, cams_down (names), shift}. Pure over the seed.
static func pick(lvl: Level) -> Dictionary:
	@warning_ignore("integer_division")
	var reference: bool = lvl.built_seed / 2 == 0
	var open: Array[String] = []
	if not reference:
		var combos := combinations(SHORTCUTS.size(), 3)
		for i: int in combos[lvl.choice("shortcuts", combos.size())]:
			open.append(SHORTCUTS[i])
	return {
		"reno": RENO_WINGS[lvl.choice("reno", RENO_WINGS.size())],
		"shortcuts": open,
		"tunnel_open": lvl.choice("tunnel", 2) == 0,
		"dial": DIALS[lvl.choice("tubes", DIALS.size())],
		"cams_down": [] if reference else CAM_PAIRS[lvl.choice("cams_down", CAM_PAIRS.size())],
		"shift": lvl.choice("shift", 2),
	}


## Every way to choose `k` of `n` (index lists, in order). Pure.
static func combinations(n: int, k: int) -> Array:
	var out := []
	_combine(n, k, 0, [], out)
	return out


static func _combine(n: int, k: int, start: int, cur: Array, out: Array) -> void:
	if cur.size() == k:
		out.append(cur.duplicate())
		return
	for i in range(start, n):
		cur.append(i)
		_combine(n, k, i + 1, cur, out)
		cur.pop_back()


## Before the navmesh bakes (GrandBankLevel.build_target, after the set pieces):
## everything `pick` says that is geometry or a starting state.
static func build(lvl: GrandBankLevel) -> void:
	var v := pick(lvl)
	lvl.variants = v
	# The renovation: the hole boarded where it isn't; the tarp; the stud wall.
	if v.reno != "north_west":
		_board_hole(lvl)
	if v.reno == "vice_presidents":
		var sky = lvl.obstacles.get("skylight_ctl")
		if sky != null:
			sky.starts_open = true
			sky.open = true
			_tarp(lvl, Vector3(24, ONE + Level.ROOF_Y, -18))
	lvl._nav_block(STUD_WALL, Vector2(1.8, 0.4))  # guards never path through it, kicked in or not
	var stud := StudWall.new()
	stud.weak = v.reno == "deposit_hall"
	lvl._add_scripted_obstacle(stud, "stud_wall", "StudWall", STUD_WALL + Vector3(0, Level.WALL_H / 2.0, 0),
		Vector3(1.8, Level.WALL_H, Level.WALL_T), Color(0.86, 0.84, 0.78) if stud.weak else Level.C_WALL)
	if stud.weak:
		var tag := GBLandmarks.add_sign(lvl, I18n.t("PLASTERBOARD — MIND THE WIRES"), STUD_WALL + Vector3(0, 1.6, 0.2), 0.004, Color(0.3, 0.3, 0.3))
		tag.name = "StudWallSign"
		tag.rotation.y = 0.0
	# The shortcuts left open.
	for id: String in v.shortcuts:
		var o = lvl.obstacles.get(id)
		if o != null:
			o.starts_open = true
			o.open = true
	# The spur collapsed: rubble fills its mouth (solid, so the navmesh bakes round it).
	if not v.tunnel_open:
		_rubble(lvl)
	# The tubes' dial.
	if lvl.set_pieces != null and lvl.set_pieces.tubes != null:
		lvl.set_pieces.tubes.start_dial = v.dial
		lvl.set_pieces.tubes.dial = v.dial
	# Cameras out of order.
	for c in lvl.cameras:
		if str(c.name) in v.cams_down:
			c.broken = true


## A plank board over the renovation hole: walkable, and the drop is gone.
static func _board_hole(lvl: GrandBankLevel) -> void:
	var body := StaticBody3D.new()
	body.name = "RenoBoard"
	lvl._nav.add_child(body, true)
	GBShell._k = 1
	var c := RENO_HOLE.get_center()
	GBShell.add_box(lvl, body, Vector3(c.x, ONE - 0.06, c.y), Vector3(RENO_HOLE.size.x + 0.3, 0.1, RENO_HOLE.size.y + 0.3), Color(0.72, 0.6, 0.4), false)


## A blue tarp roped over an open skylight (visual only).
static func _tarp(lvl: GrandBankLevel, at: Vector3) -> void:
	var parts := {}
	var b := Arch.part(lvl, parts, Arch.mat(Color(0.16, 0.34, 0.66), 0.8))
	b.box(at + Vector3(1.4, 0.05, 0), Vector3(0.8, 0.06, 2.6))  # folded back off the opening
	for z: float in [-1.15, 1.15]:
		b.box(at + Vector3(0, 0.03, z), Vector3(2.6, 0.04, 0.3))
	for mi in Arch.emit(lvl, "RenoTarp", parts, false):  # i18n-ignore (node names)
		mi.set_meta("storey", 2)


## Rubble in the spur's mouth: a solid heap and broken bricks.
static func _rubble(lvl: GrandBankLevel) -> void:
	var body := StaticBody3D.new()
	body.name = "SpurRubble"
	lvl._nav.add_child(body, true)
	GBShell._k = -2
	var brick := Color(0.45, 0.33, 0.27)
	GBShell.add_box(lvl, body, SPUR_MOUTH + Vector3(0, 1.3, 0), Vector3(1.4, 2.6, 2.2), brick)
	var rng := RandomNumberGenerator.new()
	rng.seed = 356
	var parts := {}
	var b := Arch.part(lvl, parts, Arch.mat(brick.darkened(0.15)))
	for i in 14:
		var p := SPUR_MOUTH + Vector3(rng.randf_range(-1.6, 1.6), 0.12, rng.randf_range(-1.0, 1.0))
		b.box(p, Vector3(0.4, 0.22, 0.25), Basis(Vector3.UP, rng.randf() * TAU))
	for mi in Arch.emit(lvl, "SpurBricks", parts, false):  # i18n-ignore (node names)
		mi.set_meta("storey", -2)


## The brief's line on the renovation (packed for I18n.show).
static func brief_line(v: Dictionary) -> String:
	return I18n.pack(RENO_TEXT.get(v.get("reno", "north_west"), ""))


## Layer routes the layout leaves open (the spur's wall needs the spur). Pure.
static func routes_open(routes: Array[Dictionary], v: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for r in routes:
		if r.get("id", "") == "spur_wall" and not v.get("tunnel_open", true):
			continue
		out.append(r)
	return out
