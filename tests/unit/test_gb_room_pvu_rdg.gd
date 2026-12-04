extends "res://tests/unit/gb_room_harness.gd"
## The Founder's plaque (the third digit) and the reading room's catalogue (the
## maker's manual) (vault routes #472): each a read that puts a note in the
## crew's notebook, which the dial then uses. On a keys night the plaque is
## just the Founder's motto.


func before_all() -> void:
	await make(0)


func after_all() -> void:
	await unmake()


func before_each() -> void:
	fresh()


func test_plaque_gives_digit_3() -> void:
	assert_eq(offer("pvu_plaque").prompt, "Read the Founder's plaque")
	assert_eq(offer("pvu_plaque").time, 3.0)
	assert_eq(offer("pvu_plaque", 2).prompt, "Read the Founder's plaque", "a client's prompt agrees")
	use("pvu_plaque")
	assert_true(lvl.keyring.has_note("digit_3"))
	assert_true(offer("pvu_plaque").get("info_only", false))
	assert_eq(noises, [], "a quiet read")


func test_catalogue_gives_manual() -> void:
	assert_eq(offer("rdg_catalogue").time, 4.0)
	use("rdg_catalogue")
	assert_true(lvl.keyring.has_note("dial_manual"))
	assert_eq((ob("vault_dial") as VaultDial).preset(), 1, "the dial needs one tumbler fewer")


func test_plaque_and_manual_help_the_dial() -> void:
	use("pvu_plaque")
	use("rdg_catalogue")
	assert_eq(VaultDial.tumblers_needed(lvl.keyring.notes), 1)


func test_placed() -> void:
	assert_true(in_room("pvu_plaque", "PVU"), "seed 0: the plaque is in the Founder's Room")
	assert_true(in_room("rdg_catalogue", "RDG"), "seed 0: the catalogue is in the reading room")
	await make(1)
	assert_true(in_room("pvu_plaque", "PVU"), "seed 1: the plaque is in the Founder's Room")
	assert_true(in_room("rdg_catalogue", "RDG"), "seed 1: the catalogue is in the reading room")


func test_wrong_night_plaque() -> void:
	await make(_seed_for_lock("keys"))
	assert_eq(lvl.vault_door.lock, "keys")
	use("pvu_plaque")
	assert_eq(offer("pvu_plaque").prompt, "The Founder's motto: 'Never trust a lock with no numbers'")
	use("rdg_catalogue")
	assert_eq(offer("rdg_catalogue").prompt, "Manual for a dial. Tonight's vault doesn't have one.")
	assert_eq(lvl.keyring.notes.size(), 0, "no notes on a night with no dial")


func _seed_for_lock(which: String) -> int:
	var probe := GrandBankLevel.new()
	for s in range(3, 400, 2):
		probe.built_seed = s
		if GBLayers.LOCKS[probe.choice("vault_lock", GBLayers.LOCKS.size())] == which:
			probe.free()
			return s
	probe.free()
	return -1
