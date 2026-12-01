extends GutTest
## Job brief at staging (#47): what the target involves, without naming tools.

const HeistScript := preload("res://scripts/gameplay/heist.gd")
const BRIEF := BankLevel.BRIEF


func test_bank_brief_matches_spec() -> void:
	assert_eq(PackedStringArray(BRIEF), PackedStringArray([
		"VAULT — thermal-locked door; what cuts it runs hot",
		"OFFICE — keyed lock",
		"CAMERAS — wired to the office panel",
		"STAFF — one teller at the counter",
		"UPSTAIRS — the tape room; the manager's safe (its dial talks, if it's quiet)",
		"BASEMENT — deposit boxes; a plug under the vault that wants a bang",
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


func test_staging_banner_is_three_short_lines() -> void:
	# First impression: the job, a compact ways-in line, the prompt. The full
	# brief is the panel by the van (test_brief_panel.gd).
	var job := I18n.pack("MAIN JOB: %s, %s", ["The tiara", "the showroom"])
	var text := HeistScript.staging_banner(true, job, 6)
	assert_eq(text.split("\n"), PackedStringArray([
		"MAIN JOB: The tiara, the showroom",
		"Ways in: 6 — full brief at the van",
		"Hold E on the van to start the heist",
	]))
	for line in BRIEF:
		assert_false(text.contains(line), "the target's brief isn't in the banner: %s" % line)
	assert_string_ends_with(HeistScript.staging_banner(false, job, 6), "Waiting for the host to start the heist")
	assert_string_starts_with(HeistScript.staging_banner(true, "", 0), "STAGING — the crew gathers at the van\nFull brief at the van")
