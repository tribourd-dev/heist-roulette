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


func test_banner_is_at_most_two_lines() -> void:
	var extras: Array[String] = ["Your face is on the security tapes — take them before you leave", "NEGOTIATOR: release a hostage"]
	var text := GameScript.compose_banner("STEALTH — stay out of sight of guards and cameras", extras, "YOU'VE BEEN CAUGHT", "Carrying $5,000")
	assert_eq(text.split("\n").size(), 2)
	assert_true(text.ends_with("YOU'VE BEEN CAUGHT"), "being caught matters most")
	text = GameScript.compose_banner("STEALTH", extras, "", "Carrying $5,000")
	assert_true(text.ends_with(extras[0]), "then the heist's own warnings")
	text = GameScript.compose_banner("STEALTH", [] as Array[String], "", "Carrying $5,000")
	assert_true(text.ends_with("Carrying $5,000"), "then what you hold")
	assert_eq(GameScript.compose_banner("STEALTH", [] as Array[String], "", ""), "STEALTH", "one line when there's nothing else")
