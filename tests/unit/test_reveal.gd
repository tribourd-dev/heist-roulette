extends GutTest
## The Reveal (#23): ResultsScreen.format_reveal() and title_for().

const SAB := 1003


func _players(sab_status := "left behind") -> Array:
	return [
		{"id": 1, "name": "Host", "status": "escaped"},
		{"id": 1002, "name": "Crew 2", "status": "escaped"},
		{"id": SAB, "name": "Crew 3", "status": sab_status},
	]


func _reveal(winner: String, saboteur := SAB, left := false) -> Dictionary:
	var objectives := {1: "vault_cracker", 1002: "alarm_raiser"}
	if saboteur == -1:
		objectives[SAB] = "ghost"
	return {"saboteur": saboteur, "saboteur_left": left, "objectives": objectives, "winner": winner}


func test_crew_win_lists_objectives_and_unmasks_saboteur() -> void:
	var r := _reveal("crew")
	r["completed"] = {1: true, 1002: false}
	assert_eq(ResultsScreen.format_reveal(r, _players()), PackedStringArray([
		"Host — escaped · Crack the vault yourself. ✓",
		"Crew 2 — escaped · Be the one who sets off the alarm. ✗",
		"Crew 3 — left behind · INFORMANT",
		"",
		"Crew 3 was the informant.",
	]))


func test_saboteur_win_unmasks_saboteur() -> void:
	var lines := ResultsScreen.format_reveal(_reveal("saboteur"), _players("escaped"))
	assert_eq(lines[2], "Crew 3 — escaped · INFORMANT")
	assert_eq(lines[-1], "Crew 3 was the informant.")


func test_no_saboteur() -> void:
	var lines := ResultsScreen.format_reveal(_reveal("none", -1), _players("escaped"))
	assert_eq(lines[2], "Crew 3 — escaped · Escape without the alarm ever going off.")
	assert_eq(lines[-1], "There was no informant this time.")
	for line in lines:
		assert_false("SABOTEUR" in line, "no saboteur tag: %s" % line)


func test_saboteur_left() -> void:
	var still_here := _players().slice(0, 2)  # the saboteur disconnected
	var lines := ResultsScreen.format_reveal(_reveal("crew", SAB, true), still_here)
	assert_eq(lines.size(), 4, "two players, blank, saboteur line")
	assert_eq(lines[-1], "The informant (Crew 3) left the game.")


func test_without_tracking_shows_objectives_without_marks() -> void:
	var lines := ResultsScreen.format_reveal(_reveal("crew"), _players())
	assert_eq(lines[0], "Host — escaped · Crack the vault yourself.")


func test_player_without_objective_shows_only_outcome() -> void:
	var players := _players()
	players.append({"id": 1004, "name": "Crew 4", "status": "tied"})  # joined mid-heist
	assert_eq(ResultsScreen.format_reveal(_reveal("crew"), players)[3], "Crew 4 — tied")


func test_title_for_crew_win() -> void:
	var t := ResultsScreen.title_for("crew")
	assert_eq(t.text, "CREW WINS")
	assert_eq(t.color, ResultsScreen.GREEN)


func test_title_for_saboteur_win() -> void:
	var t := ResultsScreen.title_for("saboteur")
	assert_eq(t.text, "THE INFORMANT WINS")
	assert_eq(t.color, ResultsScreen.RED)


func test_title_for_none_keeps_heist_title() -> void:
	assert_eq(ResultsScreen.title_for("none"), {})


# --- player_status: one player's outcome line ---------------------------------

func test_status_escaped() -> void:
	assert_eq(ResultsScreen.player_status(true, false, false, true), "escaped")


func test_status_caught_beats_left_behind() -> void:
	assert_eq(ResultsScreen.player_status(false, true, false, true), "caught")


func test_status_tied() -> void:
	assert_eq(ResultsScreen.player_status(false, false, true, true), "tied")


func test_status_left_behind_when_van_left_without_you() -> void:
	# Also when the heist counts as failed (the van left with only the saboteur).
	assert_eq(ResultsScreen.player_status(false, false, false, true), "left behind")


func test_status_busted_when_van_never_left() -> void:
	assert_eq(ResultsScreen.player_status(false, false, false, false), "busted")
