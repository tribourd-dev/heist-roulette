extends GutTest
## Unit tests for the role card's text/colour and the HUD's secret corner.

const RoleCardScript := preload("res://scripts/ui/role_card.gd")
const HudScript := preload("res://scripts/ui/hud.gd")


func test_crew_card_with_loyal_objective() -> void:
	var c := RoleCardScript.card_for("crew", "vault_cracker")
	assert_eq(c.title, RoleCardScript.CREW_TITLE)
	assert_string_contains(c.title, "Maybe not", "the crew can't be sure there's a saboteur")
	assert_eq(c.objective, Objectives.get_def("vault_cracker").text)
	assert_eq(c.color, RoleCardScript.COLOR_LOYAL)


func test_crew_card_with_chaos_objective() -> void:
	var c := RoleCardScript.card_for("crew", "alarm_raiser")
	assert_eq(c.color, RoleCardScript.COLOR_CHAOS)


func test_crew_card_without_objective() -> void:
	var c := RoleCardScript.card_for("crew", "")  # joined mid-heist
	assert_eq(c.objective, "")
	assert_eq(c.color, RoleCardScript.COLOR_CREW)


func test_saboteur_card() -> void:
	var c := RoleCardScript.card_for("saboteur", "")
	assert_eq(c.title, RoleCardScript.SABOTEUR_TITLE)
	assert_false(c.title.contains("run out the clock"), "the clock alone doesn't win any more")
	assert_string_contains(c.title, "score")
	assert_eq(c.objective, "")
	assert_eq(c.color, RoleCardScript.COLOR_SABOTEUR)


func test_secret_lines_for_crew() -> void:
	var lines := RoleCardScript.secret_lines("crew", "vault_cracker", PackedStringArray())
	assert_eq(lines, PackedStringArray(["YOUR OBJECTIVE (LOYAL)", Objectives.get_def("vault_cracker").text]))


func test_secret_lines_for_saboteur() -> void:
	var tasks := PackedStringArray(["Get the alarm tripped.", "Stall."])
	var lines := RoleCardScript.secret_lines("saboteur", "", tasks)
	assert_eq(lines[0], "SABOTAGE — only you can see this")
	assert_string_contains(lines[1], "You win if", "the real win conditions come first")
	assert_string_contains(lines[2], "van's hood", "the stall lever")
	assert_string_contains(lines[3], "pay phone", "the tip lever")
	assert_eq(lines.slice(4), PackedStringArray(["• Get the alarm tripped.", "• Stall."]))


func test_secret_lines_empty_for_crew_without_objective() -> void:
	assert_eq(RoleCardScript.secret_lines("crew", "", PackedStringArray()).size(), 0)


func test_hud_secret_corner_shows_toggles_and_clears() -> void:
	var hud = HudScript.new()
	add_child_autofree(hud)
	hud.set_secret(PackedStringArray(["YOUR OBJECTIVE", "Crack the vault yourself."]), Color.GREEN)
	assert_true(hud.is_secret_visible())
	hud.toggle_secret()
	assert_false(hud.is_secret_visible(), "Tab hides it")
	hud.toggle_secret()
	assert_true(hud.is_secret_visible(), "Tab shows it again")
	hud.clear_secret()
	assert_false(hud.is_secret_visible())
	hud.toggle_secret()
	assert_false(hud.is_secret_visible(), "nothing to show after clearing")
