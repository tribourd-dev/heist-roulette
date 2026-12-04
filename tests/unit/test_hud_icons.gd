extends GutTest
## The HUD's pictures instead of sentences: stat chips, the mode badge, the
## status bar's crew pips and keycaps.

const HudScript := preload("res://scripts/ui/hud.gd")
const GameScript := preload("res://scripts/gameplay/game.gd")


func test_short_money() -> void:
	assert_eq(HudStatChips.short_money(0), "$0")
	assert_eq(HudStatChips.short_money(950), "$950")
	assert_eq(HudStatChips.short_money(4250), "$4.2k", "rounded down: never shows more than you have")
	assert_eq(HudStatChips.short_money(9000), "$9k")
	assert_eq(HudStatChips.short_money(25000), "$25k")
	assert_eq(HudStatChips.short_money(1_500_000), "$1.5M")


func test_loot_bar_fill() -> void:
	assert_eq(HudStatChips.fill(0, 9000), 0.0)
	assert_almost_eq(HudStatChips.fill(4500, 9000), 0.5, 0.001)
	assert_eq(HudStatChips.fill(12000, 9000), 1.0, "full once the line is met")
	assert_eq(HudStatChips.fill(500, 0), 0.0, "no line: no fill")


func test_chips_have_shape_and_badge_not_just_colour() -> void:
	var d := {"cash": 0, "line": 9000, "cameras": true, "vault": "locked", "safe": "open", "hostage_s": 30, "job": "done"}
	var ids := []
	for c: Dictionary in HudStatChips.chips(d):
		ids.append("%s/%s" % [c.icon, c.badge])
	assert_eq(ids, ["camera/", "vault/lock", "safe/unlock", "hostage/", "job/check"])
	d.cameras = false
	d.job = "todo"
	var chips := HudStatChips.chips(d)
	assert_eq(chips[0].icon, "camera_off", "cameras off: a different shape (the slash)")
	assert_eq(chips[-1].badge, "", "job not done: no check")
	assert_eq(chips[3].text, "+30s", "the hostage time is the only text")


func test_no_words_in_the_chips() -> void:
	var d := {"cash": 1234, "line": 9000, "cameras": true, "vault": "open", "hostage_s": 0, "job": "todo"}
	for c: Dictionary in HudStatChips.chips(d):
		assert_eq(c.text, "", "%s: icon only" % c.icon)


func test_stats_data_from_the_heist() -> void:
	var d := GameScript.stats_data(5000, 9000, false, {"vault": null}, true, 0, null)
	assert_eq(d.cash, 5000)
	assert_eq(d.vault, "open")
	assert_false(d.has("safe"), "no safe on this target")
	assert_eq(d.job, "", "no job")
	assert_false(d.cameras)


func test_mode_for() -> void:
	assert_eq(HudMode.mode_for(false, false, false, false), "stealth")
	assert_eq(HudMode.mode_for(false, false, false, true), "casing")
	assert_eq(HudMode.mode_for(false, false, true, true), "trespass", "trespassing outranks casing")
	assert_eq(HudMode.mode_for(false, true, true, true), "alarm")
	assert_eq(HudMode.mode_for(true, true, false, false), "assault")
	for id: String in HudMode.MODES:
		assert_true(HudMode.MODES[id].icon in HudIcon.IDS, "%s has an icon" % id)


func test_explain_fades_after_six_seconds() -> void:
	assert_true(HudMode.explain_shown(1000, 1000))
	assert_true(HudMode.explain_shown(1000, 6999))
	assert_false(HudMode.explain_shown(1000, 7000))


func test_countdown() -> void:
	assert_eq(HudMode.countdown(90.0), "1:30")
	assert_eq(HudMode.countdown(59.2), "1:00")
	assert_eq(HudMode.countdown(12.0), "12 s")
	assert_eq(HudMode.countdown(-3.0), "0 s")


func test_banner_is_only_the_second_line_once_the_badge_explains() -> void:
	var none: Array[String] = []
	assert_eq(GameScript.compose_banner("", none, "", none, ""), "", "steady stealth: no banner at all")
	assert_eq(GameScript.compose_banner("", none, "CUFFED!", none, ""), "CUFFED!")


func test_hint_pairs_are_key_and_verb() -> void:
	assert_eq(HudStatusBar.split_hint("{drop} drop", "G"), ["G", "drop"])
	assert_eq(HudStatusBar.split_hint("lâcher {drop}", "G"), ["G", "lâcher"], "token anywhere")
	var pairs := HudDeclutter.hint_pairs(["interact", "crouch"] as Array[String])
	assert_eq(pairs.size(), 2)
	assert_eq(pairs[0][1], "use")
	assert_false("{" in pairs[0][0], "the key is filled in")


## The HUD in steady stealth (badge, chips, keycaps): no sentence anywhere up top.
func test_steady_stealth_has_no_text_blocks_up_top() -> void:
	var ui := Control.new()
	ui.size = Vector2(1280, 720)
	add_child_autofree(ui)
	var hud: Hud = HudScript.new()
	ui.add_child(hud)
	hud.set_crew(2, 4, true)
	hud.set_hints([["E", "use"]])
	hud.set_mode("stealth")
	hud.set_banner(GameScript.compose_banner("", [] as Array[String], "", [] as Array[String], ""))
	hud.set_stat_data({"cash": 0, "line": 9000, "cameras": false})
	assert_true(hud.mode_badge().visible)
	assert_true(hud.stat_chips().visible)
	assert_eq(HudDeclutter.visible_blocks(ui), 3, "keycaps, badge, chips: no sentence")
	hud.set_mode("")
	hud.set_stat_data({})
	assert_false(hud.mode_badge().visible, "staging: no badge")
	assert_false(hud.stat_chips().visible)


func test_every_chip_icon_is_drawn() -> void:
	var d := {"cash": 0, "line": 9000, "cameras": false, "vault": "open", "safe": "locked", "hostage_s": 120, "job": "done"}
	for c: Dictionary in HudStatChips.chips(d):
		assert_true(c.icon in HudIcon.IDS, c.icon)
		assert_true(c.badge == "" or c.badge in HudIcon.IDS, c.badge)


func test_a_wide_chip_row_shrinks_to_fit() -> void:
	assert_eq(HudStatChips.row_scale(200.0, 220.0), 1.0, "fits: full size")
	assert_almost_eq(HudStatChips.row_scale(275.0, 220.0), 0.8, 0.001, "every chip at once: shrunk")


func test_keycaps_stop_before_the_badge() -> void:
	assert_eq(HudStatusBar.fitting([60.0, 80.0, 90.0], 100.0, 1000.0), 3)
	assert_eq(HudStatusBar.fitting([60.0, 80.0, 90.0], 100.0, 300.0), 2, "the third would run under the badge")
	assert_eq(HudStatusBar.fitting([60.0], 100.0, 120.0), 0)
	# ui_scale 1.5: an 853 px screen with a 130 px STEALTH badge leaves ~340 px.
	assert_almost_eq(HudScript.status_room(853.0, 130.0), 329.5, 0.01)
	assert_eq(HudScript.status_room(853.0, 0.0), 821.0, "no badge (staging): the whole row")


func test_drawn_widgets_count_as_text_blocks() -> void:
	var ui := Control.new()
	add_child_autofree(ui)
	var hud: Hud = HudScript.new()
	ui.add_child(hud)
	hud.set_crew(1, 4, true)
	assert_eq(HudDeclutter.visible_blocks(ui), 0, "crew pips alone are no text")
	hud.set_hints([["E", "use"]])
	hud.set_mode("alarm", "1:30")
	hud.set_stat_data({"cash": 0, "line": 9000})
	assert_eq(HudDeclutter.visible_blocks(ui), 3, "keycaps, badge, chips")


func _kinds(line: Dictionary) -> Array:
	var out := []
	for s: Dictionary in line.segs:
		out.append(("[%s:%s]" % [s.s, s.kind]) if s.t == "key" else s.s)
	return out


func test_prompt_keys_become_caps() -> void:
	var keys: Array[String] = ["E", "X", "Space", "Left stick"]
	var lines := HudPrompt.parse("Hold E — open the door", keys)
	assert_eq(_kinds(lines[0]), ["[E:hold]", "open the door"], "the verb and the dash go: the cap's mark says hold")
	assert_eq(_kinds(HudPrompt.parse("Hold X to mask up", keys)[0]), ["[X:hold]", "mask up"])
	assert_eq(_kinds(HudPrompt.parse("NABBED! Mash Space to wriggle free!", keys)[0]), ["NABBED! ", "[Space:mash]", "wriggle free!"])
	assert_eq(_kinds(HudPrompt.parse("Holding Bob — release E to let go", keys)[0]), ["Holding Bob — ", "[E:release]", "let go"])
	assert_eq(_kinds(HudPrompt.parse("Press Left stick — sprint", keys)[0]), ["[Left stick:press]", "sprint"], "pad names with spaces")


func test_prompt_leaves_other_words_alone() -> void:
	var keys: Array[String] = ["E", "X"]
	assert_eq(_kinds(HudPrompt.parse("Exit through the van", keys)[0]), ["Exit through the van"], "E inside a word is no key")
	assert_eq(_kinds(HudPrompt.parse("Hold Extra tight", keys)[0]), ["Hold Extra tight"])
	assert_eq(HudPrompt.parse("a\nb", keys).size(), 2, "one entry per line")


func test_prompt_tone() -> void:
	assert_eq(HudPrompt.tone("NABBED! Mash Space to wriggle free!"), "alert")
	assert_eq(HudPrompt.tone("GRABBED — tap Space to struggle free"), "alert")
	assert_eq(HudPrompt.tone("You're TIED UP — talk someone into untying you"), "alert")
	assert_eq(HudPrompt.tone("Hold E — open the door"), "", "an ordinary prompt is white")
