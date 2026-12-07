extends GutTest
## The High Street Branch's atmosphere (#694): the building's box for the warm
## indoor fog, the light shafts' beam through the lantern (it follows the sun and
## the layout's mirror), what each graphics quality shows, and that it is visual
## only: no collider, nothing in a player's way.

const HeistScript := preload("res://scripts/gameplay/heist.gd")

var heist
var lvl: Level
var _saved: String


func before_all() -> void:
	_saved = str(Settings.get_value("graphics_quality"))


func _load(seed: int) -> void:
	if heist != null:
		_unload()
		await wait_physics_frames(2)
	heist = HeistScript.new()
	add_child(heist)
	var players := Node3D.new()
	add_child(players)
	heist.players_root = players
	heist.layout_seed = seed
	heist._swap_level("high_street")
	lvl = heist.level
	await wait_physics_frames(3)


func _unload() -> void:
	var players: Node = heist.players_root
	remove_child(heist)
	heist.free()
	players.free()
	heist = null


func after_all() -> void:
	Settings.set_value("graphics_quality", _saved)
	if heist != null:
		_unload()
	await wait_physics_frames(2)


func _atmosphere() -> HSAtmosphere:
	return lvl.get_node("Atmosphere") as HSAtmosphere


# --- Pure rules -------------------------------------------------------------------------

func test_indoors_is_the_block_and_the_cafe_under_the_roof() -> void:
	var box := HSAtmosphere.indoor_bounds(false)
	assert_true(box.has_point(Vector3(0, 1.7, -6)), "the hall")
	assert_true(box.has_point(Vector3(-28, 1.7, -6)), "the café")
	assert_true(box.has_point(Vector3(0, Storey.y(1) + 1.7, -16)), "the mezzanine")
	assert_true(box.has_point(Vector3(0, Storey.y(-2) + 1.7, -20)), "the vault's level")
	assert_false(box.has_point(Vector3(0, 1.7, 6)), "the street")
	assert_false(box.has_point(Vector3(26, 1.7, -24)), "the yard")
	assert_false(box.has_point(Vector3(0, Storey.y(2) + 1.7, -20)), "the roof")


func test_indoors_mirrors_with_the_layout() -> void:
	var box := HSAtmosphere.indoor_bounds(true)
	assert_true(box.has_point(Vector3(28, 1.7, -6)), "the café is on the other side")
	assert_false(box.has_point(Vector3(-26, 1.7, -24)), "and so is the yard")


func test_the_hole_mirrors_with_the_layout() -> void:
	var r := HSHall.ROOF_HOLE
	assert_eq(HSAtmosphere.hole_rect(false), Vector4(r.position.x, r.position.y, r.end.x, r.end.y))
	var m := HSAtmosphere.hole_rect(true)
	assert_eq(m, Vector4(-r.end.x, r.position.y, -r.position.x, r.end.y))
	assert_lt(m.x, m.z, "still min before max")


func test_the_beam_leans_away_from_the_sun() -> void:
	var shear := HSAtmosphere.shear_for(HSAtmosphere.SUN_DIR)
	assert_gt(shear.x, 0.0, "the sun stands to +x")
	assert_gt(shear.y, 0.0, "and over the street (+z)")
	var hole := HSAtmosphere.hole_rect(false)
	var box := HSAtmosphere.shaft_bounds(hole, shear, Storey.y(2), 0.0)
	assert_almost_eq(box.position.y, 0.0, 0.001)
	assert_almost_eq(box.end.y, Storey.y(2), 0.001, "from the roof to the hall's floor")
	assert_almost_eq(box.end.x, hole.z, 0.001, "the beam starts under the hole")
	assert_lt(box.position.x, hole.x - 2.0, "and lands further from the sun")
	assert_lt(box.position.z, hole.y - 4.0, "towards the tellers")
	assert_eq(HSAtmosphere.shear_for(Vector3(1, 0, 0)), Vector2.ZERO, "a sun on the horizon: no beam")
	assert_eq(HSAtmosphere.shear_for(Vector3(0, 1, 0)), Vector2.ZERO, "nor one under it")


func test_the_shafts_fade_with_the_sun_and_the_quality() -> void:
	var p := ArtProfile.high_street()
	assert_eq(HSAtmosphere.shaft_strength(p, "low", HSAtmosphere.SUN_DAY), 0.0, "Low has none")
	var medium := HSAtmosphere.shaft_strength(p, "medium", HSAtmosphere.SUN_DAY)
	assert_gt(medium, 0.0)
	var lockdown := HSAtmosphere.shaft_strength(p, "medium", Lighting.params(1.0, false, 1.0).sun_energy)
	assert_lt(lockdown, medium * 0.3, "the lockdown's dim sun: the beam all but goes")
	assert_eq(HSAtmosphere.shaft_strength(p, "medium", 0.0), 0.0)
	assert_lt(HSAtmosphere.shaft_strength(p, "high", HSAtmosphere.SUN_DAY), medium, "the haze does part of the work on High")


func test_the_day_sun_matches_lighting() -> void:
	assert_almost_eq(HSAtmosphere.SUN_DAY, float(Lighting.params(0.0, false, 0.0).sun_energy), 0.001)


# --- On the level -----------------------------------------------------------------------

func test_the_level_has_its_atmosphere_and_it_is_visual_only() -> void:
	await _load(0)
	var a := _atmosphere()
	assert_not_null(a)
	assert_eq(a.find_children("*", "CollisionObject3D", true, false).size(), 0, "no collider")
	assert_eq(a.find_children("*", "Light3D", true, false).size(), 0, "no extra light")
	assert_eq(a.haze.size(), HSAtmosphere.HAZE.size())
	assert_eq(lvl.art_profile().indoor_bounds, HSAtmosphere.indoor_bounds(false), "the profile knows where indoors is")
	assert_lt(a.vignette.layer, 0, "the vignette sits under the HUD and the menus")
	var rect := a.vignette.get_child(0) as Control
	assert_eq(rect.mouse_filter, Control.MOUSE_FILTER_IGNORE, "and never eats a click")
	assert_eq(a.shafts.cast_shadow, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
	# The shafts' box reaches from the hole to the hall's floor.
	var box := (a.shafts.mesh as BoxMesh).size
	assert_almost_eq(box.y, Storey.y(2), 0.01)
	assert_gt(box.x, HSHall.ROOF_HOLE.size.x)


func test_each_quality_shows_what_it_allows() -> void:
	await _load(0)
	var a := _atmosphere()
	Settings.set_value("graphics_quality", "low")
	a.apply_quality({})
	assert_false(a.shafts.visible, "Low: no shafts")
	assert_false(a.motes.emitting, "no motes")
	assert_false(a.vignette.visible, "no vignette")
	assert_false(a.haze[0].visible, "no haze")
	Settings.set_value("graphics_quality", "medium")
	a.apply_quality({})
	assert_true(a.shafts.visible, "Medium: the shafts")
	assert_true(a.motes.emitting)
	assert_true(a.vignette.visible, "and the vignette")
	assert_false(a.haze[0].visible, "the haze waits for High")
	Settings.set_value("graphics_quality", "high")
	a.apply_quality({})
	assert_true(a.shafts.visible)
	assert_true(a.haze[0].visible, "High: the volumetric haze")
	Settings.set_value("graphics_quality", _saved)


func test_a_mirrored_layout_moves_the_beam_and_the_haze() -> void:
	await _load(1)
	assert_true(lvl.mirrored)
	var a := _atmosphere()
	var hole: Vector4 = a.shafts.material_override.get_shader_parameter("hole")
	assert_eq(hole, HSAtmosphere.hole_rect(true))
	assert_eq(lvl.art_profile().indoor_bounds, HSAtmosphere.indoor_bounds(true))
	var cafe: FogVolume = a.haze[2]
	assert_gt(cafe.position.x, 22.0, "the café's haze follows the café")


func test_the_mine_is_underground_and_the_bank_is_not() -> void:
	# #870: the sky's ambient light stops at the old workings (ArtProfile.ambient_at), and only there.
	var b1 := Storey.y(-1)
	var b2 := Storey.y(-2)
	var b3 := Storey.y(-3)
	var eye := 1.6
	for mirrored: bool in [false, true]:
		var p := ArtProfile.high_street()
		p.under_bounds = HSAtmosphere.under_bounds(mirrored)
		p.under_margin = HSAtmosphere.UNDER_MARGIN
		assert_eq(p.under_bounds.size(), 3, "the pit, the road down, the drift and the chamber")
		var s := -1.0 if mirrored else 1.0
		for at: Vector3 in [Vector3(-27.5, b1 + eye, -27.2), Vector3(-25.0, b1 + eye, -36.0), Vector3(-23.0, b1 + 1.0, -36.5),
				Vector3(-17.4, b1 + eye, -36.0), Vector3(-11.5, b2 + eye, -36.0), Vector3(0.4, b3 + eye, -34.9),
				Vector3(-2.0, b3 + eye, -29.0), Vector3(-13.0, b3 + eye, -28.0)]:
			assert_eq(p.underground_at(Vector3(at.x * s, at.y, at.z)), 1.0, "mirrored %s: %s is down the mine" % [mirrored, at])
		for at: Vector3 in [Vector3(-2.0, b2 + eye, -29.0), Vector3(0.0, eye, -10.0), Vector3(0.0, eye, 6.0),
				Vector3(-27.5, eye, -27.2), Vector3(-27.5, b1 + eye, -20.0)]:
			assert_eq(p.underground_at(Vector3(at.x * s, at.y, at.z)), 0.0, "mirrored %s: %s keeps the sky's ambient" % [mirrored, at])
	var here := HSAtmosphere.under_bounds(false)
	var there := HSAtmosphere.under_bounds(true)
	for i in here.size():
		assert_almost_eq(there[i].position.x, -here[i].end.x, 0.001, "a mirrored layout flips the box")
		assert_eq(there[i].size, here[i].size)
