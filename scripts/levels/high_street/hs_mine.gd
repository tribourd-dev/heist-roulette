class_name HSMine
extends RefCounted
## The forgotten coal workings behind the wine cellar's boards (#823): the
## workings' chamber under the café's bin yard (HSRooms MIN, with its caved-in
## side gallery, a dead end) and the old coal tunnel under the back lane (TUN,
## a crawl) to the head of the old incline down under the vault (#830: the
## inclines, the galleries below and the way up into the vault are
## HSMineBreach's; the lamps down there are this file's). Abandoned and forgotten: timber sets propping the
## roof, a short run of rail with a rusted coal cart on it, a rubble pile where
## the gallery fell in, coal heaps, a pick and a helmet left behind, a boarded
## "keep out" notice, and old lamps on the timbers, dim, two of them still
## flickering. Coal dust hangs in the air (a few slow motes: High Street's
## ArtProfile has no per-area hook, so the gloom is these lamps' own).
##
## Greybox: every piece is a named box listed (size, position rule) in
## docs/ASSET_MANIFEST.md, "Café kitchen, freezer and the forgotten mine: art
## needed". Plan space (unmirrored), placed with the level's helpers. The
## tunnel's rock lumps narrow it unevenly but leave its crawl line (z -36,
## HSWaysIn) at least 2.6 m clear; nothing solid stands on the walk from the
## boards to the tunnel's mouth.

const B1 := -3.7
const B2 := -7.4
const B3 := -11.1
## The crawl's ceiling (HSShell.CRAWL_H): the tunnel's timbers stand under it.
const CRAWL_H := 1.3
const C_TIMBER := Color(0.33, 0.24, 0.15)
const C_RUST := Color(0.42, 0.22, 0.12)
const C_ROCK := Color(0.2, 0.19, 0.18)
const C_COAL := Color(0.07, 0.07, 0.075)
const C_RAIL := Color(0.3, 0.2, 0.15)
const LAMP_COLOUR := Color(1.0, 0.72, 0.4)
const LAMP_RANGE := 5.5
const LAMP_ENERGY := 0.55

## Timber sets in the chamber (x 7 m across, posts on its west and east walls,
## a cap beam across): their z lines.
const CHAMBER_SETS: Array[float] = [-27.5, -32.5]
const CHAMBER_X := Vector2(-28.7, -22.3)  # each post stands with its side on its wall face
## Timber sets along the tunnel: their x lines (posts on the north and south walls, a cap beam over).
const TUNNEL_SETS: Array[float] = [-26.0, -22.5, -19.0]
const TUNNEL_Z := Vector2(-37.75, -34.25)

## The rest: [node name, centre (plan), size, colour, solid].
const PIECES := [
	# The rail: two rusted rails on sleepers from the tunnel's mouth north up the chamber, the cart on them.
	["MineRailWest", Vector3(-25.35, B1 + 0.03, -30.5), Vector3(0.06, 0.06, 6.6), C_RUST, false],
	["MineRailEast", Vector3(-24.65, B1 + 0.03, -30.5), Vector3(0.06, 0.06, 6.6), C_RUST, false],
	["CoalCart", Vector3(-25.0, B1 + 0.55, -29.6), Vector3(0.9, 0.8, 1.3), C_RUST, true],
	["CoalCartLoad", Vector3(-25.0, B1 + 0.97, -29.6), Vector3(0.75, 0.12, 1.1), C_COAL, false],
	# The caved-in side gallery (x -32..-29, z -31..-29): a rubble pile chokes its far end, a broken timber askew.
	["GalleryRubble1", Vector3(-31.4, B1 + 0.7, -30.0), Vector3(1.2, 1.4, 2.0), C_ROCK, true],
	["GalleryRubble2", Vector3(-30.5, B1 + 0.35, -30.0), Vector3(0.8, 0.7, 1.8), C_ROCK, true],
	["GalleryRubble3", Vector3(-29.85, B1 + 0.15, -29.8), Vector3(0.5, 0.3, 1.0), C_ROCK, false],
	["GalleryBrokenTimber", Vector3(-30.3, B1 + 1.2, -30.0), Vector3(0.18, 0.18, 2.2), C_TIMBER, false],
	["GalleryPostLeft", Vector3(-29.1, B1 + 1.6, -30.85), Vector3(0.2, 3.2, 0.2), C_TIMBER, true],
	["GalleryPostRight", Vector3(-29.1, B1 + 1.6, -29.15), Vector3(0.2, 3.2, 0.2), C_TIMBER, true],
	["GalleryLintel", Vector3(-29.1, B1 + 3.25, -30.0), Vector3(0.24, 0.2, 2.0), C_TIMBER, false],
	# Coal heaps in the chamber's corners, the pick and the helmet left by the cart.
	["CoalHeapNE", Vector3(-23.25, B1 + 0.25, -26.95), Vector3(1.2, 0.5, 1.2), C_COAL, true],
	["CoalHeapSW", Vector3(-27.55, B1 + 0.2, -32.85), Vector3(1.2, 0.4, 1.2), C_COAL, true],
	["Pickaxe", Vector3(-23.9, B1 + 0.5, -30.5), Vector3(0.06, 1.0, 0.4), C_TIMBER, false],  # i18n-ignore (node name)
	["MinerHelmet", Vector3(-23.6, B1 + 0.08, -31.4), Vector3(0.3, 0.16, 0.34), Color(0.5, 0.44, 0.2), false],
	# The tunnel's uneven sides: rock lumps against its walls (solid, never past 0.7 m in).
	# (#830: the tunnel stops at the incline's head, x -18; its lumps past there went with it.)
	["TunnelLumpN1", Vector3(-21.3, B1 + 0.6, -37.5), Vector3(2.0, 1.2, 0.7), C_ROCK, true],
	["TunnelLumpS1", Vector3(-19.9, B1 + 0.6, -34.45), Vector3(1.2, 1.2, 0.6), C_ROCK, true],
	["TunnelLumpN3", Vector3(-26.5, B1 + 0.6, -37.55), Vector3(0.62, 1.2, 0.6), C_ROCK, true],
	["TunnelCoalSpill", Vector3(-21.0, B1 + 0.01, -35.2), Vector3(2.0, 0.02, 0.9), C_COAL, false],
]
## The lamps: [name, centre (plan), flickers].
const LAMPS := [
	["MineLamp1", Vector3(-28.55, B1 + 2.4, -28.8), false],
	["MineLamp2", Vector3(-22.45, B1 + 2.4, -31.2), true],
	["MineLamp3", Vector3(-22.0, B1 + 1.05, -34.45), false],
	# Down the inclines (#830): the landing gallery, the drift, the chamber under the vault.
	["MineLamp4", Vector3(-9.0, B2 + 2.4, -37.55), true],
	["MineLamp5", Vector3(2.4, B3 + 2.4, -37.55), false],
	["MineLamp6", Vector3(-6.0, B3 + 2.2, -26.45), false],
	["MineLamp7", Vector3(-14.55, B3 + 2.2, -28.0), true],
]
## The warning notice: nailed to the chamber's first timber, facing the boards.
const NOTICE_AT := Vector3(-25.5, B1 + 2.7, -27.36)


static func build(lvl: Level) -> void:
	for z in CHAMBER_SETS:
		for x in [CHAMBER_X.x, CHAMBER_X.y]:
			lvl._box(lvl._nav, "MinePost", Vector3(x, B1 + 1.6, z), Vector3(0.22, 3.2, 0.22), C_TIMBER)
		var cap := lvl._visual_box(lvl, Vector3((CHAMBER_X.x + CHAMBER_X.y) / 2.0, B1 + 3.25, z),
			Vector3(CHAMBER_X.y - CHAMBER_X.x + 0.3, 0.24, 0.26), C_TIMBER)
		cap.name = "MineCapBeam"
	for x in TUNNEL_SETS:
		for z in [TUNNEL_Z.x, TUNNEL_Z.y]:
			lvl._box(lvl._nav, "TunnelPost", Vector3(x, B1 + CRAWL_H / 2.0, z), Vector3(0.18, CRAWL_H, 0.18), C_TIMBER)
		var cap := lvl._visual_box(lvl, Vector3(x, B1 + CRAWL_H - 0.1, (TUNNEL_Z.x + TUNNEL_Z.y) / 2.0),
			Vector3(0.2, 0.16, TUNNEL_Z.y - TUNNEL_Z.x + 0.2), C_TIMBER)
		cap.name = "TunnelCapBeam"
	for i in 12:  # the rail's sleepers
		var s := lvl._visual_box(lvl, Vector3(-25.0, B1 + 0.01, -27.4 - i * 0.55), Vector3(1.0, 0.02, 0.18), C_TIMBER)
		s.name = "MineSleeper"
	for p: Array in PIECES:
		if p[4]:
			lvl._box(lvl._nav, p[0], p[1], p[2], p[3])
		else:
			var mi := lvl._visual_box(lvl, p[1], p[2], p[3])
			mi.name = p[0]
	for l: Array in LAMPS:
		_lamp(lvl, l[0], l[1], l[2])
	var board := lvl._visual_box(lvl, NOTICE_AT + Vector3(0, 0, -0.03), Vector3(1.3, 0.75, 0.04), C_TIMBER)
	board.name = "MineNoticeBoard"
	WorldSign.flat(lvl, "MineNotice", tr_notice(), lvl._m(NOTICE_AT), 0.0, 30, Color(0.55, 0.08, 0.05), Color(0.78, 0.72, 0.58))
	_dust(lvl)


## The notice's text, translated (a literal for the extractor).
static func tr_notice() -> String:
	return I18n.t("KEEP OUT\nWORKINGS CLOSED 1931\nBY ORDER")


## An old lamp: a little cage on its timber and a dim warm light; some flicker.
static func _lamp(lvl: Level, n: String, at: Vector3, flickers: bool) -> void:
	var cage := lvl._visual_box(lvl, at, Vector3(0.16, 0.24, 0.16), Color(0.55, 0.45, 0.3))
	cage.name = n + "Cage"
	var light := MineLamp.new()
	light.name = n
	light.flickers = flickers
	light.position = lvl._m(at + Vector3(0, -0.1, 0))
	light.light_color = LAMP_COLOUR
	light.omni_range = LAMP_RANGE
	light.omni_attenuation = 1.6
	light.light_energy = LAMP_ENERGY
	light.base_energy = LAMP_ENERGY
	light.shadow_enabled = false
	light.set_meta("storey", Storey.of(at.y - 1.0))
	light.set_meta("light_kind", "MineLamp")
	lvl.add_child(light, true)


## Coal dust drifting in the chamber: a few slow motes (visual only).
static func _dust(lvl: Level) -> void:
	var p := CPUParticles3D.new()
	p.name = "MineDust"
	p.position = lvl._m(Vector3(-25.5, B1 + 1.6, -30.0))
	p.amount = 40
	p.lifetime = 8.0
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(3.2, 1.4, 3.6)
	p.gravity = Vector3(0, -0.02, 0)
	p.initial_velocity_min = 0.02
	p.initial_velocity_max = 0.08
	p.direction = Vector3(1, 0.2, 0)
	p.spread = 180.0
	var quad := QuadMesh.new()
	quad.size = Vector2(0.03, 0.03)
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.6, 0.55, 0.48, 0.5)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	quad.material = m
	p.mesh = quad
	lvl.add_child(p, true)


## An old lamp's light: steady, or (flickers) dipping now and then like a bad
## contact. Visual only, every peer on its own clock.
class MineLamp:
	extends OmniLight3D

	var flickers := false
	var base_energy := 0.55
	var _t := 0.0

	func _process(delta: float) -> void:
		if not flickers:
			return
		_t += delta
		light_energy = base_energy * flicker(_t)

	## The lamp's share of its light at time `t` (s): mostly 1, a dip or a stutter now and then. Pure.
	static func flicker(t: float) -> float:
		var slow := sin(t * 0.7) * sin(t * 1.9)
		if slow > 0.82:
			return 0.15 if fmod(t * 23.0, 1.0) < 0.5 else 0.9
		return 0.85 + 0.15 * sin(t * 13.0)
