extends GutTest
## Job brief at staging (#47): what the target involves, without naming tools.

const HeistScript := preload("res://scripts/gameplay/heist.gd")
const BRIEF := BankLevel.BRIEF


func test_bank_brief_matches_spec() -> void:
	assert_eq(PackedStringArray(BRIEF), PackedStringArray([
		"VAULT — thermal-locked door",
		"OFFICE — keyed lock",
		"CAMERAS — wired to the office panel",
		"STAFF — one teller at the counter",
		"UPSTAIRS — the manager's safe, the tape room",
		"BASEMENT — deposit boxes under the vault",
	]))


func test_brief_never_names_a_tool() -> void:
	for line in BRIEF:
		for id in Tools.DEFS:
			assert_false(Tools.name_of(id).to_lower() in line.to_lower(),
				"'%s' names the %s" % [line, Tools.name_of(id)])


func test_van_board_shows_the_brief() -> void:
	var heist = HeistScript.new()
	add_child_autofree(heist)
	var board: Label3D = heist.get_node("BriefBoard")
	for line in BRIEF:
		assert_string_contains(board.text, line)


func test_staging_banner_lists_the_brief() -> void:
	var text := HeistScript.staging_banner(2, 4, true, BRIEF)
	assert_string_starts_with(text, "STAGING — 2/4 crew at the van\n\n")
	for line in BRIEF:
		assert_string_contains(text, line)
	assert_string_ends_with(text, "Hold E on the van to start the heist")
	assert_string_ends_with(HeistScript.staging_banner(2, 4, false, BRIEF), "Waiting for the host to start the heist")
