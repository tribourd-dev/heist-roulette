extends GutTest
## Feedback pass (#225, audit P3): detection arcs point at the watcher, the
## role card never covers the prompt, and the banner is at most 2 lines.

const DI := preload("res://scripts/ui/detection_indicator.gd")
const RoleCardScript := preload("res://scripts/ui/role_card.gd")
const HudScript := preload("res://scripts/ui/hud.gd")
const GameScript := preload("res://scripts/gameplay/game.gd")

const NORTH := Vector3(0, 0, -1)


func _deg(r: float) -> float:
	return rad_to_deg(r)


func test_arc_points_at_the_watcher() -> void:
	var me := Vector3(2, 0, 3)
	assert_almost_eq(_deg(DI.screen_angle(NORTH, me, me + Vector3(0, 0, -6))), 0.0, 10.0, "ahead: top")
	assert_almost_eq(_deg(DI.screen_angle(NORTH, me, me + Vector3(6, 0, 0))), 90.0, 10.0, "right")
	assert_almost_eq(_deg(DI.screen_angle(NORTH, me, me + Vector3(-6, 0, 0))), -90.0, 10.0, "left")
	assert_almost_eq(absf(_deg(DI.screen_angle(NORTH, me, me + Vector3(0, 0, 6)))), 180.0, 10.0, "behind")
	assert_almost_eq(_deg(DI.screen_angle(NORTH, me, me + Vector3(4, 3, -4))), 45.0, 10.0, "front-right; height ignored")


func test_arc_follows_where_you_look() -> void:
	var me := Vector3.ZERO
	var watcher := Vector3(0, 0, -8)  # north of you
	var east := Vector3(1, 0, 0)
	assert_almost_eq(_deg(DI.screen_angle(east, me, watcher)), -90.0, 10.0, "looking east, a watcher to the north is on your left")
	var looking_down := Vector3(0, -0.9, -0.1)  # mostly down, a little north
	assert_almost_eq(_deg(DI.screen_angle(looking_down, me, watcher)), 0.0, 10.0, "pitch doesn't matter")


func test_only_watchers_filling_a_meter_on_you_count() -> void:
	assert_true(DI.is_watching(0.3, false, true))
	assert_true(DI.is_watching(0.0, true, true), "an alerted guard who sees you")
	assert_false(DI.is_watching(0.3, false, false), "suspicious, but of someone else")
	assert_false(DI.is_watching(0.0, false, true), "sees you, meter empty (casing customer)")


func test_arc_colour_warms_with_the_meter() -> void:
	var low := DI.color_for(0.1, false)
	var high := DI.color_for(0.9, false)
	var danger := Palette.danger(false)
	assert_lt(Vector3(high.r - danger.r, high.g - danger.g, high.b - danger.b).length(),
		Vector3(low.r - danger.r, low.g - danger.g, low.b - danger.b).length(), "redder as it fills")
	assert_eq(DI.color_for(0.0, true), danger, "alerted: danger colour")
	assert_eq(DI.color_for(0.0, true, true), Palette.danger(true), "colour-blind palette")


func test_role_card_stays_clear_of_the_prompt() -> void:
	# Both are laid out from the screen centre, so this holds at any resolution and UI scale.
	assert_lt(RoleCardScript.BAND_BOTTOM, -DI.RADIUS - DI.WIDTH, "above the crosshair and the detection arcs")
	assert_lt(RoleCardScript.BAND_BOTTOM, HudScript.PROMPT_TOP, "above the prompt")


func test_role_card_fits_at_every_ui_scale() -> void:
	for screen in [Vector2(1280, 720), Vector2(1920, 1080), Vector2(853, 480)]:  # 480 = 720 at ui_scale 1.5
		var f := RoleCardScript.fit_band(screen, 140.0)  # spin + title + the pointer line (#278)
		assert_eq(f.bottom, RoleCardScript.BAND_BOTTOM, "%s: never pushed down onto the prompt" % screen)
		var top_on_screen: float = screen.y / 2.0 + f.bottom - (f.bottom - f.top) * f.scale
		assert_gte(top_on_screen, RoleCardScript.TOP_CLEAR - 0.01, "%s: clear of the status line and banner" % screen)
		assert_lte(f.half_width * 2.0, screen.x, "%s: not wider than the screen" % screen)
	assert_eq(RoleCardScript.fit_band(Vector2(1280, 720), 140.0).scale, 1.0, "full size at 720p")
	assert_lt(RoleCardScript.fit_band(Vector2(853, 480), 140.0).scale, 1.0, "shrunk to fit at ui_scale 1.5")


func test_stats_sit_beside_the_banner_only_when_there_is_room() -> void:
	assert_eq(HudScript.stats_top(1280.0), 12.0, "720p: top right, beside the banner")
	assert_gte(HudScript.stats_top(853.0), HudScript.BANNER_TOP + 3 * HudScript.BANNER_LINE, "ui_scale 1.5: below the 3-line banner")


func test_the_banner_sits_under_the_route_line() -> void:
	assert_eq(HudScript.banner_top(false), HudScript.BANNER_TOP, "no route: where it always was")
	assert_gte(HudScript.banner_top(true), RouteLine.TOP + RouteLine.HEIGHT, "a route: under its line, not over it")
	assert_gte(HudScript.stats_top(853.0, true), HudScript.banner_top(true) + 3 * HudScript.BANNER_LINE, "narrow: still below the banner")
	var hud = HudScript.new()
	add_child(hud)
	var line: RouteLine = null
	for c in hud.get_children():
		if c is RouteLine:
			line = c
	assert_eq(hud.banner_label().offset_top, HudScript.BANNER_TOP)
	line.show()
	assert_eq(hud.banner_label().offset_top, HudScript.banner_top(true), "the route line shows: the banner moves down")
	line.hide()
	assert_eq(hud.banner_label().offset_top, HudScript.BANNER_TOP, "and back up when it goes")
	hud.free()


func test_banner_is_at_most_two_lines() -> void:
	var none: Array[String] = []
	var demand: Array[String] = ["NEGOTIATOR: release a hostage out the front (20 s), or they move in early"]
	var tapes: Array[String] = ["Your face is on the security tapes — take them before you leave"]
	var text := GameScript.compose_banner("ALARM!", demand, "YOU'VE BEEN CAUGHT", tapes, "Carrying $5,000")
	assert_eq(text.split("\n").size(), 2)
	assert_true(text.ends_with(demand[0]), "a timed team-wide demand beats everything")
	text = GameScript.compose_banner("ALARM!", none, "YOU'VE BEEN CAUGHT", tapes, "Carrying $5,000")
	assert_true(text.ends_with("YOU'VE BEEN CAUGHT"), "then being caught")
	text = GameScript.compose_banner("STEALTH", none, "", tapes, "Carrying $5,000")
	assert_true(text.ends_with(tapes[0]), "then a standing note")
	text = GameScript.compose_banner("STEALTH", none, "", none, "Carrying $5,000")
	assert_true(text.ends_with("Carrying $5,000"), "then what you hold")
	var two: Array[String] = [demand[0], "Patrol car outside: police arrive faster  (12 s)"]
	text = GameScript.compose_banner("ALARM!", two, "", none, "")
	assert_eq(text.split("\n").size(), 2, "two timed warnings share the second line")
	assert_true(text.contains("Patrol car"), "both shown")
	assert_eq(GameScript.compose_banner("STEALTH", none, "", none, ""), "STEALTH", "one line when there's nothing else")
