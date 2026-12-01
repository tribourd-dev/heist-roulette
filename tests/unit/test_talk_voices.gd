extends GutTest
## Voice assignment for NPC speech (#383).


func test_named_roles_keep_their_voice() -> void:
	assert_eq(TalkVoices.for_npc("concierge", "Concierge", 0), "bm_george")
	assert_eq(TalkVoices.for_npc("Janitor", "Janitor", 99), "am_michael")


func test_pool_voice_is_stable_and_from_pool() -> void:
	var a := TalkVoices.for_npc("customer", "Customer1", 7)
	assert_eq(a, TalkVoices.for_npc("customer", "Customer1", 7))
	assert_true(TalkVoices.POOL.has(a))


func test_pool_spreads_across_names() -> void:
	var seen := {}
	for i in 20:
		seen[TalkVoices.for_npc("customer", "Customer%d" % i, 3)] = true
	assert_gt(seen.size(), 2)
