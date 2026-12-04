extends GutTest
## Who speaks with which of the 12 recorded voices (TalkVoices; docs/audio/npc-voice-script.md "The cast").


func test_named_roles_keep_their_voice() -> void:
	assert_eq(TalkVoices.pick("civilian", "Concierge", "calm", true, "Concierge", 0), "concierge")
	assert_eq(TalkVoices.pick("civilian", "janitor", "bold", true, "Janitor", 99), "janitor")
	assert_eq(TalkVoices.pick("teller", "teller", "", false, "Teller", 5), "teller")
	assert_eq(TalkVoices.pick("teller", "head teller", "", false, "HeadTeller", 5), "teller", "the Grand Bank's counter staff")
	assert_eq(TalkVoices.pick("civilian", "manager", "calm", true, "Manager", 0), "manager")
	assert_eq(TalkVoices.pick("civilian", "president", "calm", true, "President", 0), "manager", "the Grand Bank's executives")


func test_customers_speak_by_temperament_and_staff_as_staff() -> void:
	for t: String in ["calm", "nervous", "bold", "nosy"]:
		assert_eq(TalkVoices.pick("civilian", "customer", t, false, "Customer1", 3), "customer_" + t)
	assert_eq(TalkVoices.pick("civilian", "barista", "calm", true, "Barista", 3), "staff")
	assert_eq(TalkVoices.pick("civilian", "customer", "weird", false, "Customer1", 3), TalkVoices.FALLBACK)
	assert_eq(TalkVoices.pick("police", "", "", false, "Officer1", 3), "police")


func test_guards_alternate_a_and_b() -> void:
	assert_eq(TalkVoices.pick("guard", "", "", false, "Guard1", 0), "guard_a")
	assert_eq(TalkVoices.pick("guard", "", "", false, "Guard2", 0), "guard_b")
	assert_eq(TalkVoices.pick("guard", "", "", false, "Guard3", 0), "guard_a")
	assert_eq(TalkVoices.pick("guard", "", "", false, "Guard1", 1), "guard_b", "an odd seed swaps them")
	var g := TalkVoices.pick("guard", "", "", false, "NightGuard", 4)
	assert_eq(g, TalkVoices.pick("guard", "", "", false, "NightGuard", 4), "stable without a number")
	assert_true(g in ["guard_a", "guard_b"])


func test_every_cast_voice_is_in_the_line_table_and_has_a_kokoro_stand_in() -> void:
	for v: String in TalkLines.VOICES:
		assert_true(TalkVoices.KOKORO.has(v), v)
