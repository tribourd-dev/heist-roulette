class_name HSMine
extends RefCounted
## The forgotten coal mine behind the wine cellar's boards (#823, #830), since
## #863 a proper mineshaft: HSMineshaft builds its galleries (their linings,
## timbering, rails, lamps and the things left behind), HSMineBreach the two
## inclines, the chamber under the vault and the coal hoist. What is left here
## is what hangs in the pit bottom's air: the boarded "keep out" notice on the
## barrier across the rail's end, the coal dust drifting in the lamplight (a few
## slow motes: High Street's ArtProfile has no per-area hook, so the gloom is
## the lamps' own), and the lamps' light (MineLamp: dim, some flickering).
##
## Plan space (unmirrored), placed with the level's helpers.

const B1 := -3.7
const B2 := -7.4
const B3 := -11.1
## The crawl's ceiling (HSShell.CRAWL_H): the squeeze's low sets stand under it.
const CRAWL_H := 1.3
const C_TIMBER := Color(0.33, 0.24, 0.15)
## The warning notice: nailed to the barrier across the rail's end, facing the boards.
const NOTICE_AT := Vector3(HSMineshaft.MAIN_X, B1 + 1.22, -27.13)


static func build(lvl: Level) -> void:
	HSMineshaft.build(lvl)
	var board := lvl._visual_box(lvl, NOTICE_AT + Vector3(0, 0, -0.03), Vector3(1.3, 0.75, 0.04), C_TIMBER)
	board.name = "MineNoticeBoard"
	WorldSign.flat(lvl, "MineNotice", tr_notice(), lvl._m(NOTICE_AT), 0.0, 30, Color(0.55, 0.08, 0.05), Color(0.78, 0.72, 0.58))
	_dust(lvl)


## The notice's text, translated (a literal for the extractor).
static func tr_notice() -> String:
	return I18n.t("KEEP OUT\nWORKINGS CLOSED 1931\nBY ORDER")


## Coal dust drifting in the pit bottom: a few slow motes (visual only).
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
