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
	assert_string_contains(c.title, "call it in")
	assert_eq(c.objective, "")
	assert_eq(c.color, RoleCardScript.COLOR_SABOTEUR)


func test_secret_lines_for_crew() -> void:
	var lines := RoleCardScript.secret_lines("crew", "vault_cracker", PackedStringArray())
	assert_eq(lines, PackedStringArray(["YOUR OBJECTIVE (LOYAL)", Objectives.get_def("vault_cracker").text]))


func test_secret_lines_for_the_informant() -> void:
	var tasks := PackedStringArray(["Blend in.", "Stall."])
	var lines := RoleCardScript.secret_lines("saboteur", "", tasks)
	assert_eq(lines[0], "INFORMANT — only you can see this")
	assert_string_contains(lines[1], "call it in", "the win line comes first")
	assert_eq(lines.slice(2), PackedStringArray(["• Blend in.", "• Stall."]), "no missions yet: just the tasks")


func test_the_informants_missions_then_the_call_then_the_sting() -> void:
	var inf := {"missions": ["hands_on", "insider"], "done": ["insider"], "called": false, "sting": false}
	var l := RoleCardScript.informant_lines(inf)
	assert_eq(l.size(), 2, "the call waits for both")
	assert_true(l[0].begins_with("• ") and l[0].contains("two different van tools"))
	assert_true(l[1].begins_with("✓ "), "a done mission is ticked")
	inf.done = ["insider", "hands_on"]
	l = RoleCardScript.informant_lines(inf)
	assert_eq(l.size(), 3)
	assert_eq(l[2], "• Call your contact from a pay phone.")
	inf.called = true
	l = RoleCardScript.informant_lines(inf)
	assert_eq(l[2], "✓ Call your contact from a pay phone.")
	assert_string_contains(l[3], "setting up")
	assert_string_contains(l[4], "stall", "the stall once they've called")
	inf.sting = true
	l = RoleCardScript.informant_lines(inf)
	assert_eq(l[3], "✓ The sting is in place.")
	assert_true(l[4].begins_with("• "), "the stall not used yet")
	inf.stalled = true
	assert_true(RoleCardScript.informant_lines(inf)[4].begins_with("✓ "), "used: ticked (#517 review)")
	assert_eq(RoleCardScript.informant_lines({}).size(), 0)
	for m in Informant.POOL:
		assert_ne(RoleCardScript.mission_text(m), m, "%s has its words" % m)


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
