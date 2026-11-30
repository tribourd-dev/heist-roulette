extends GutTest
## UI art (#73): the theme, the smaller role card (K1), the shorter status line
## (K3) and the BUSTED stamp.

const ResultsScript := preload("res://scripts/ui/results_screen.gd")
const RoleCardScript := preload("res://scripts/ui/role_card.gd")
const GameScript := preload("res://scripts/gameplay/game.gd")
const HeistScript := preload("res://scripts/gameplay/heist.gd")


func test_the_theme_is_on_every_control() -> void:
	assert_true(UiTheme.is_applied(), "Settings applied it at start-up")
	var b := Button.new()
	add_child_autofree(b)
	var focus := b.get_theme_stylebox("focus") as StyleBoxFlat
	assert_not_null(focus, "buttons use the theme's styles")
	assert_eq(focus.border_color, UiTheme.ACCENT, "gamepad focus has the gold edge")
	assert_eq(b.get_theme_color("font_outline_color"), Color.BLACK, "outlined text")
	# Under a CanvasLayer too (where a root-window theme wouldn't reach).
	var layer := CanvasLayer.new()
	add_child_autofree(layer)
	var b2 := Button.new()
	layer.add_child(b2)
	assert_eq((b2.get_theme_stylebox("focus") as StyleBoxFlat).border_color, UiTheme.ACCENT)


func test_role_card_is_smaller_k1() -> void:
	assert_lte(RoleCardScript.BAND_HALF_WIDTH, 400.0, "narrower than the old 520")
	var card: Control = RoleCardScript.new()
	card.size = Vector2(1280, 720)
	add_child_autofree(card)
	await wait_process_frames(1)
	var h: float = card._box.get_combined_minimum_size().y + RoleCardScript.BAND_PAD
	assert_lt(h / 720.0, 0.22, "the card takes under 22% of a 720p screen (was about 26%)")


func test_status_line_drops_the_keys_after_the_start_k3() -> void:
	assert_true(GameScript.status_shows_hints(HeistScript.State.STAGING, 999999, 0), "staging: keys shown")
	assert_true(GameScript.status_shows_hints(HeistScript.State.CASING, 1000, 5000), "just started: still shown")
	assert_false(GameScript.status_shows_hints(HeistScript.State.CASING, 6000, 5000), "later: just the crew line")


func test_busted_stamp_on_a_failed_heist_only() -> void:
	var r: Control = ResultsScript.new()
	add_child_autofree(r)
	await wait_process_frames(1)
	r.show_result(false, true)
	await wait_process_frames(2)
	var s: BustedStamp = r.stamp()
	assert_true(s.is_stamped(), "failed: BUSTED")
	var panel := s.get_child(0) as Control
	assert_gt(panel.size.x, 50.0, "it has a size")
	r.size = Vector2(1280, 720)
	await wait_process_frames(1)
	var c := panel.get_global_rect().get_center()
	assert_true(Rect2(Vector2.ZERO, r.size).has_point(c), "on screen (was off the top-left: %s)" % c)
	assert_gt(c.x, 640.0, "beside the title, right of centre")
	r.show_result(true, true)
	assert_false(s.is_stamped(), "success: no stamp")
