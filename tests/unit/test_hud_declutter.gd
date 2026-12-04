extends GutTest
## #278 (K1, K3): the first seconds of a heist. Key hints (at most 3, dropped
## once used), the stats block hidden until something changes, the role card
## shrinking into the secret corner, and at most 4 text blocks 10 s in.

const RoleCardScript := preload("res://scripts/ui/role_card.gd")
const HudScript := preload("res://scripts/ui/hud.gd")


func test_at_most_three_hints() -> void:
	var h := HudDeclutter.hints({"holding": true, "staging": true}, {})
	assert_eq(h, ["drop", "throw", "interact"] as Array[String])


func test_casing_hints_skip_drop_throw_and_pause() -> void:
	var h := HudDeclutter.hints({"holding": false, "staging": false}, {})
	assert_eq(h, ["interact", "crouch", "sprint"] as Array[String])


func test_used_keys_drop_out() -> void:
	var h := HudDeclutter.hints({"holding": false, "staging": false}, {"interact": true, "sprint": true})
	assert_eq(h, ["crouch"] as Array[String])
	assert_eq(HudDeclutter.hints({}, {"interact": true, "sprint": true, "crouch": true}), [] as Array[String],
		"everything used: no hints")


func test_pause_only_in_staging() -> void:
	assert_true("ui_cancel" in HudDeclutter.hints({"staging": true}, {"interact": true, "crouch": true}))
	assert_false("ui_cancel" in HudDeclutter.hints({}, {"interact": true, "crouch": true}))


func _press(target: Node, action: String) -> void:
	var ev := InputEventAction.new()
	ev.action = action
	ev.pressed = true
	target._unhandled_input(ev)


func test_presses_in_menus_dont_count() -> void:
	var saved := HudDeclutter.used.duplicate()
	HudDeclutter.used.clear()
	var d: HudDeclutter = HudDeclutter.new()
	add_child_autofree(d)
	var mode := Input.mouse_mode
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE  # a menu, the pause menu, key rebinding
	_press(d, "crouch")
	assert_false(HudDeclutter.used.has("crouch"), "the mouse isn't captured: not play")
	Network.dev_virtual_capture = true  # in play (headless stands in for a captured mouse)
	_press(d, "crouch")
	Network.dev_virtual_capture = false
	assert_true(HudDeclutter.used.has("crouch"), "in play it counts")
	assert_false(HudDeclutter.used.has("sprint"))
	Input.mouse_mode = mode
	HudDeclutter.used = saved


func test_pause_ranks_high_in_staging() -> void:
	assert_eq(HudDeclutter.hints({"staging": true}, {}), ["interact", "ui_cancel", "crouch"] as Array[String])


func test_hint_pairs_fill_keys() -> void:
	var p: Array = HudDeclutter.hint_pairs(["interact"] as Array[String])[0]
	assert_false(p[0].contains("{"), str(p))
	assert_eq(p[1], "use")


func test_stats_hidden_until_something_changes() -> void:
	var start := "Secured: $0\nCameras: ON"
	assert_false(HudDeclutter.stats_shown(start, start, false), "nothing happened yet")
	assert_true(HudDeclutter.stats_shown("Secured: $0\nCameras: OFF", start, false), "cameras cut")
	assert_true(HudDeclutter.stats_shown(start, start, true), "the alarm")
	assert_false(HudDeclutter.stats_shown("", "", true), "nothing to show")
	assert_true(HudDeclutter.stats_shown(start, start, false, true), "once shown it stays (cameras back on)")


func test_card_points_at_the_corner_instead_of_repeating() -> void:
	var text: String = Objectives.get_def("vault_cracker").text
	var p := RoleCardScript.pointer_text("crew", "vault_cracker")
	assert_ne(p, "")
	assert_false(p.contains(text), "the objective lives in the corner only")
	assert_ne(RoleCardScript.pointer_text("saboteur", ""), "")
	assert_eq(RoleCardScript.pointer_text("crew", ""), "", "no objective (joined mid-heist)")


func _card() -> Control:
	var card: Control = RoleCardScript.new()
	card.size = Vector2(1280, 720)
	add_child_autofree(card)
	return card


func test_card_collapses_after_show_time() -> void:
	var card := _card()
	watch_signals(card)
	card.show_role("crew", "vault_cracker")
	card._process(RoleCardScript.SHOW_TIME - 0.1)
	assert_true(card.visible, "still up just before")
	card._process(0.1 + RoleCardScript.COLLAPSE_TIME * 0.5)
	assert_true(card.visible, "shrinking")
	assert_lt(card._band.scale.x, 1.0)
	card._process(RoleCardScript.COLLAPSE_TIME)
	assert_false(card.visible)
	assert_signal_emitted(card, "collapsed")


func test_first_interaction_collapses_but_not_during_the_spin() -> void:
	var card := _card()
	watch_signals(card)
	card.show_role("crew", "vault_cracker")
	card._process(0.5)
	card.collapse_now()  # still spinning: the reveal isn't skipped
	card._process(RoleCardScript.SPIN_TIME)
	assert_true(card.visible)
	card.collapse_now()
	card._process(RoleCardScript.COLLAPSE_TIME + 0.01)
	card._process(0.01)
	assert_false(card.visible, "gone well before SHOW_TIME")
	assert_signal_emitted(card, "collapsed")


func test_recall_shows_it_again_without_the_spin() -> void:
	var card := _card()
	card.show_role("saboteur", "")
	card._process(RoleCardScript.SHOW_TIME + RoleCardScript.COLLAPSE_TIME + 0.1)
	assert_false(card.visible)
	card.recall()
	card._process(0.01)
	assert_true(card.visible)
	assert_eq(card._spin.text, "INFORMANT", "no flicker")
	card._process(RoleCardScript.RECALL_TIME + RoleCardScript.COLLAPSE_TIME)
	assert_false(card.visible, "goes back to the corner")


func test_corner_held_until_the_card_lands() -> void:
	var hud: Hud = HudScript.new()
	add_child_autofree(hud)
	hud.set_secret(PackedStringArray(["YOUR OBJECTIVE", "Crack the vault."]), Color.GREEN, true)
	assert_false(hud.is_secret_visible(), "held while the card is up")
	hud.reveal_secret()
	assert_true(hud.is_secret_visible())
	assert_false(hud.toggle_secret(), "Tab hides it")
	assert_true(hud.toggle_secret(), "Tab shows it again (game.gd recalls the card)")


func test_tab_while_held_waits_for_the_card() -> void:
	var hud: Hud = HudScript.new()
	add_child_autofree(hud)
	hud.set_secret(PackedStringArray(["YOUR OBJECTIVE", "Crack the vault."]), Color.GREEN, true)
	assert_false(hud.toggle_secret(), "not a recall")
	assert_false(hud.is_secret_visible(), "never beside a spinning card: it lands when the card collapses")


func test_only_play_input_collapses_the_card() -> void:
	var card := _card()
	card.show_role("crew", "vault_cracker")
	card._process(RoleCardScript.SPIN_TIME + 0.1)
	var mode := Input.mouse_mode
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE  # the pause menu is open
	_press(card, "fire")
	card._process(RoleCardScript.COLLAPSE_TIME + 0.1)
	assert_true(card.visible, "Resume click: still up")
	Network.dev_virtual_capture = true
	_press(card, "fire")
	Network.dev_virtual_capture = false
	card._process(RoleCardScript.COLLAPSE_TIME + 0.1)
	card._process(0.01)
	assert_false(card.visible, "a shot in play collapses it")
	Input.mouse_mode = mode


## The HUD as the bank looks 10 s into a heist start (the role card gone, the
## stats unchanged, still unmasked): at most 4 text blocks.
func test_at_most_four_blocks_ten_seconds_in() -> void:
	var ui := Control.new()
	ui.size = Vector2(1280, 720)
	add_child_autofree(ui)
	var hud: Hud = HudScript.new()
	ui.add_child(hud)
	var card := RoleCardScript.new()
	ui.add_child(card)
	card.show_role("crew", "vault_cracker")
	hud.set_secret(RoleCardScript.secret_lines("crew", "vault_cracker", PackedStringArray()), Color.GREEN, true)
	card.collapsed.connect(hud.reveal_secret)
	var start := "{\"cameras\":true}"
	hud.set_crew(1, 4, true)
	hud.set_hints(HudDeclutter.hint_pairs(HudDeclutter.hints({"holding": false, "staging": false}, {})))
	hud.set_mode("casing")
	hud.set_banner("Look around like a customer; staff-only rooms draw attention")  # the first 6 s
	hud.set_stat_data({"cameras": true} if HudDeclutter.stats_shown(start, start, false) else {})
	hud.set_prompt("Hold X to mask up")
	card._process(0.01)
	assert_eq(HudDeclutter.visible_blocks(ui), 5, "at 0 s: keycaps, badge, its explanation, prompt and the card (the corner held)")
	hud.set_banner("")  # HudMode.EXPLAIN_MS later
	for i in 99:
		card._process(0.1)  # 10 s
	assert_true(hud.is_secret_visible(), "the corner appeared as the card landed")
	assert_eq(HudDeclutter.visible_blocks(ui), 4, "keycaps, badge, prompt, corner")


## #342: no throw hint for what can't be thrown (the Founder's Statue, a drum).
func test_no_throw_hint_for_the_statue() -> void:
	var keys := HudDeclutter.hints({"holding": true, "throwable": false}, {})
	assert_true("drop" in keys)
	assert_false("throw" in keys)
	assert_true("throw" in HudDeclutter.hints({"holding": true}, {}), "throwable unless said otherwise")


## The informant's progress redraws the corner's text only: a corner the
## player hid stays hidden (#517).
func test_new_secret_lines_keep_a_hidden_corner_hidden() -> void:
	var hud: Hud = HudScript.new()
	add_child_autofree(hud)
	hud.set_secret(PackedStringArray(["INFORMANT", "• a mission"]), Color.RED, false)
	assert_true(hud.is_secret_visible())
	hud.toggle_secret()
	assert_false(hud.is_secret_visible(), "hidden by the player")
	hud.update_secret_lines(PackedStringArray(["INFORMANT", "✓ a mission"]))
	assert_false(hud.is_secret_visible(), "still hidden")
	hud.toggle_secret()
	assert_true(hud.is_secret_visible())
