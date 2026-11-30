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
	var hover := b.get_theme_stylebox("hover") as StyleBoxFlat
	assert_ne(hover.border_color, UiTheme.ACCENT, "hover isn't gold: only focus is")
	assert_ne(b.get_theme_color("font_hover_color"), UiTheme.ACCENT)
	var tabs := TabContainer.new()
	add_child_autofree(tabs)
	var sel := tabs.get_theme_stylebox("tab_selected") as StyleBoxFlat
	assert_eq(sel.border_width_left, 0, "the selected tab is a gold strip, not a gold frame like focus")
	assert_eq(sel.border_width_top, 3)
	for type: Control in [CheckBox.new(), CheckButton.new(), HSlider.new()]:
		add_child_autofree(type)
		assert_eq((type.get_theme_stylebox("focus") as StyleBoxFlat).border_color, UiTheme.ACCENT,
			"%s: gold focus" % type.get_class())
	assert_eq(b.get_theme_color("font_outline_color"), Color.BLACK, "outlined text")
	# Under a CanvasLayer too (where a root-window theme wouldn't reach).
	var layer := CanvasLayer.new()
	add_child_autofree(layer)
	var b2 := Button.new()
	layer.add_child(b2)
	assert_eq((b2.get_theme_stylebox("focus") as StyleBoxFlat).border_color, UiTheme.ACCENT)


## The card's height on a 720p screen with its real text, after the spin.
func _card_height(role: String, objective_id: String) -> float:
	var card: Control = RoleCardScript.new()
	card.size = Vector2(1280, 720)
	add_child_autofree(card)
	await wait_process_frames(1)
	card.show_role(role, objective_id)
	for i in 3:
		card._process(RoleCardScript.SPIN_TIME)  # past the spin: title and objective shown
		await wait_process_frames(1)
	return card._box.get_combined_minimum_size().y + RoleCardScript.BAND_PAD


func test_role_card_is_smaller_k1() -> void:
	assert_lte(RoleCardScript.BAND_HALF_WIDTH, 400.0, "narrower than the old 520")
	var longest := ""
	for id: String in Objectives.POOL:
		if longest == "" or tr(Objectives.POOL[id].text).length() > tr(Objectives.POOL[longest].text).length():
			longest = id
	var h: float = await _card_height("crew", longest)
	assert_lt(h / 720.0, 0.22, "the longest English crew card: under 22%% of 720p (was about 26%%): %d px" % h)
	assert_lt(await _card_height("saboteur", "") / 720.0, 0.22, "the saboteur's card")
	var was := TranslationServer.get_locale()
	TranslationServer.set_locale("de")
	h = await _card_height("crew", longest)
	TranslationServer.set_locale(was)
	assert_lt(h / 720.0, 0.25, "German, the longest: under 25%%: %d px" % h)


func test_status_line_drops_the_keys_after_the_start_k3() -> void:
	assert_true(GameScript.status_shows_hints(HeistScript.State.STAGING, 999999, 0), "staging: keys shown")
	assert_true(GameScript.status_shows_hints(HeistScript.State.CASING, 1000, 5000), "just started: still shown")
	assert_false(GameScript.status_shows_hints(HeistScript.State.CASING, 6000, 5000), "later: just the crew line")
	var st := HeistScript.State
	assert_true(GameScript.hints_restart(st.STAGING, st.CASING), "the heist starts")
	assert_true(GameScript.hints_restart(-1, st.ALARM), "joined mid-heist")
	assert_true(GameScript.hints_restart(st.FAILED, st.CASING), "a quick Play again that skipped staging on a client")
	assert_false(GameScript.hints_restart(st.CASING, st.ALARM), "the alarm doesn't bring them back")
	assert_false(GameScript.hints_restart(st.ALARM, st.ASSAULT))
	assert_false(GameScript.hints_restart(st.ESCAPED, st.STAGING), "back to staging shows them anyway")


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
	var c := panel.position + panel.size / 2.0  # untransformed: where it rests after the slam
	var title: Label = r._title
	var tr_rect := title.get_global_rect()
	var words := title.get_theme_font("font").get_string_size(title.text, HORIZONTAL_ALIGNMENT_LEFT, -1,
		title.get_theme_font_size("font_size")).x
	assert_almost_eq(c.y, tr_rect.get_center().y, 2.0, "level with the title")
	assert_almost_eq(c.x, tr_rect.get_center().x + words / 2.0 + 16.0 + panel.size.x / 2.0, 2.0,
		"just right of the title's words, not over them")
	r.show_result(true, true)
	assert_false(s.is_stamped(), "success: no stamp")


func test_the_stamp_stays_on_small_screens() -> void:
	var sz := Vector2(180, 70)
	var c := BustedStamp.centre_for(Rect2(), sz, Vector2(1280, 720))
	assert_eq(c, Vector2(640, 360) + BustedStamp.OFFSET, "no title: from the screen centre")
	for screen: Vector2 in [Vector2(853, 480), Vector2(640, 360)]:
		c = BustedStamp.centre_for(Rect2(Vector2(300, 20), Vector2(300, 40)), sz, screen)
		assert_true(Rect2(Vector2.ZERO, screen).encloses(Rect2(c - sz / 2.0, sz)), "inside %s: %s" % [screen, c])


func test_main_menu_scrolls_so_settings_is_reachable() -> void:
	var menu: Control = load("res://scenes/main_menu.tscn").instantiate()
	add_child_autofree(menu)
	await wait_process_frames(2)
	var scroll := menu.get_node_or_null("MenuScroll") as ScrollContainer
	assert_not_null(scroll, "the column scrolls when it's taller than the screen (big UI scale)")
	assert_true(scroll.follow_focus, "and follows gamepad focus down to Settings")
	var buttons := menu.find_children("*", "Button", true, false)
	assert_gt(buttons.size(), 5)
	for b: Node in buttons:
		if b.get_parent() is VBoxContainer and b.text in ["Settings", "Tutorial"]:
			assert_true(scroll.is_ancestor_of(b), "%s is in the scrolling column" % b.text)
