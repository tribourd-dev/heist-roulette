extends GutTest
## NPC barks (#120): when guards bark, which events make staff/civilians bark,
## captions with the speaker, and audio file names.

const BarksScript := preload("res://scripts/audio/barks.gd")


func test_guard_state_from_synced_values() -> void:
	assert_eq(BarksScript.guard_state(0.0, false), "calm")
	assert_eq(BarksScript.guard_state(0.3, false), "suspicious")
	assert_eq(BarksScript.guard_state(0.3, true), "alert")


func test_guards_bark_on_the_way_up_only() -> void:
	assert_eq(BarksScript.guard_bark("calm", "suspicious"), "suspicious")
	assert_eq(BarksScript.guard_bark("suspicious", "alert"), "alert")
	assert_eq(BarksScript.guard_bark("calm", "alert"), "alert")
	assert_eq(BarksScript.guard_bark("suspicious", "suspicious"), "", "no repeat while it stays")
	assert_eq(BarksScript.guard_bark("alert", "calm"), "", "calming down is silent")


func test_events_that_make_npcs_speak() -> void:
	assert_eq(BarksScript.event_bark("civilian_grabbed"), ["civilian", "grabbed"])
	assert_eq(BarksScript.event_bark("civilian_reported"), ["civilian", "report"])
	assert_eq(BarksScript.event_bark("teller_grabbed"), ["staff", "grabbed"])
	assert_eq(BarksScript.event_bark("caught"), ["guard", "cuffing"])
	assert_eq(BarksScript.event_bark("door_picked"), [], "tools don't talk")
	assert_eq(BarksScript.event_bark("alarm_raised"), [], "the alarm itself isn't a bark")


func test_every_bark_situation_has_lines() -> void:
	for speaker: String in BarksScript.LINES:
		for situation: String in BarksScript.LINES[speaker]:
			var lines: Array = BarksScript.LINES[speaker][situation]
			assert_between(lines.size(), 3, 6, "%s/%s has 3-6 lines" % [speaker, situation])
	for kind in ["witnessed", "civilian_grabbed", "civilian_reported", "hostage_tied", "teller_grabbed", "caught"]:
		var b: Array = BarksScript.event_bark(kind)
		assert_true(BarksScript.LINES.has(b[0]) and BarksScript.LINES[b[0]].has(b[1]), kind)


func test_lines_never_mention_roles() -> void:
	for speaker: String in BarksScript.LINES:
		for situation: String in BarksScript.LINES[speaker]:
			for line: String in BarksScript.LINES[speaker][situation]:
				assert_false(line.to_lower().contains("saboteur"), line)


func test_caption_names_the_speaker() -> void:
	assert_eq(BarksScript.caption("guard", "Hey, you!"), "Guard: Hey, you!")
	assert_eq(BarksScript.caption("pit boss", "Okay, okay!"), "Pit boss: Okay, okay!")


func test_audio_file_names() -> void:
	assert_eq(BarksScript.audio_path("guard", "alert", 0), "res://assets/audio/shared/bark_guard_alert_1.ogg")


func test_bark_shows_a_caption() -> void:
	var captions: Captions = preload("res://scenes/ui/captions.tscn").instantiate()
	add_child_autofree(captions)
	var b = BarksScript.new()
	add_child_autofree(b)
	b.bark("guard", "guard", "alert", 2, Vector3.INF)
	assert_eq(captions.line_texts(), ["Guard: Hey, you!"])
