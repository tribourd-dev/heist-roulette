extends "res://tests/unit/gb_room_harness.gd"
## The VPs' offices and the combination dial (vault routes #471): two of the
## three desk drawers hold a digit; the dial needs one tumbler fewer per known
## digit (and the manual); with all three it's dialled in, no listening. On a
## night with no dial the notes are a joke and give nothing.

const DRAWERS: Array[String] = ["vpo_drawer_1", "vpo_drawer_2", "vpo_drawer_3"]


func before_all() -> void:
	await make(0)


func after_all() -> void:
	await unmake()


func before_each() -> void:
	fresh()


func test_tumblers_needed() -> void:
	assert_eq(VaultDial.tumblers_needed(PackedStringArray()), 3)
	assert_eq(VaultDial.tumblers_needed(PackedStringArray(["digit_1"])), 2)
	assert_eq(VaultDial.tumblers_needed(PackedStringArray(["digit_1", "dial_manual"])), 1)
	assert_eq(VaultDial.tumblers_needed(PackedStringArray(["digit_1", "digit_2", "digit_3"])), 0)
	assert_eq(VaultDial.tumblers_needed(PackedStringArray(["digit_1", "digit_2", "digit_3", "dial_manual"])), 0, "never below 0")
	assert_eq(VaultDial.tumblers_needed(PackedStringArray(["locker_no", "timelock_code"])), 3, "other notes don't count")


func test_dial_it_in() -> void:
	assert_eq(lvl.vault_door.lock, "dial", "seed 0: the combination")
	var dial := ob("vault_dial") as VaultDial
	stand_by("vault_dial", Vector3(0, 0, 0.8))
	assert_true(offer("vault_dial").has("hold_action"), "no digits: listen to it")
	for d in ["digit_1", "digit_2", "digit_3"]:
		lvl.keyring.give_note(d, id())
	var info := offer("vault_dial")
	assert_eq(info.prompt, "Dial in the combination")
	assert_eq(info.time, 3.0)
	assert_false(info.has("hold_action"), "nothing to listen for")
	assert_eq(offer("vault_dial", 2).prompt, "Dial in the combination", "a client's prompt agrees (synced notes)")
	dial.request_interact("vault_dial")
	assert_true(dial.open, "dialled in")
	assert_true(lvl.vault_door.unlocked, "the door is unlocked; the wheel is next")
	assert_false("safe_click" in kinds(), "no tumblers caught by ear")


func test_notebook_presets_tumblers() -> void:
	var dial := ob("vault_dial") as VaultDial
	stand_by("vault_dial", Vector3(0, 0, 0.8))
	lvl.keyring.give_note("digit_1", id())
	lvl.keyring.give_note("dial_manual", id())
	assert_eq(dial.preset(), 2)
	assert_eq(offer("vault_dial").hint, "Your notebook sets 2 of 3 tumblers")
	dial.request_action_start("listen:vault_dial", 0)
	var ear: SafeEar = heist.get_safe_ear()
	assert_eq(int(ear.safes["vault_dial"].set), 2, "two tumblers already set")
	for k in 60:
		if dial.open:
			break
		ear.host_step(0.1)
		if ear.hold_status(id()).has("knot"):
			ear.press(id(), true)
	assert_true(dial.open, "one tumbler by ear opens it")
	assert_eq(kinds().count("safe_click"), 1)


func test_vpo_desks_by_seed() -> void:
	var empty := lvl.choice("digits", 3)
	var given: Array[String] = []
	for i in DRAWERS.size():
		var s := ob(DRAWERS[i]) as GBRoomSpot
		assert_eq(offer(DRAWERS[i]).prompt, "Search the desk drawer")
		assert_eq(offer(DRAWERS[i]).time, 2.0)
		var before := lvl.keyring.notes.size()
		use(DRAWERS[i])
		assert_true(s.searched)
		if i == empty:
			assert_eq(lvl.keyring.notes.size(), before, "the empty desk")
			assert_eq(offer(DRAWERS[i]).prompt, "Paperclips. Hundreds of paperclips.")
		else:
			given.append(lvl.keyring.notes[lvl.keyring.notes.size() - 1])
			assert_eq(offer(DRAWERS[i]).prompt, "Empty: the sticky note is in your notebook")
		assert_true(offer(DRAWERS[i]).get("info_only", false), "searched: nothing more to take")
	assert_eq(given, ["digit_1", "digit_2"] as Array[String], "two desks, two digits")
	assert_eq(noises.size(), 3, "every drawer squeaks")
	assert_eq(noises[0][1], 3.0)
	# Every seed choice: a different desk is the empty one, the other two hold the digits.
	for k in 3:
		var notes := []
		for i in 3:
			if i != k:
				notes.append("digit_%d" % (notes.size() + 1))
		assert_eq(notes, ["digit_1", "digit_2"], "option %d" % k)


func test_given_once() -> void:
	use(DRAWERS[(lvl.choice("digits", 3) + 1) % 3])
	assert_eq(kinds().count("note_taken"), 1)
	use(DRAWERS[(lvl.choice("digits", 3) + 1) % 3])
	assert_eq(kinds().count("note_taken"), 1, "the second player finds it searched")


func test_play_again_puts_it_back() -> void:
	use(DRAWERS[1])
	fresh()
	assert_false((ob(DRAWERS[1]) as GBRoomSpot).searched)
	assert_eq(lvl.keyring.notes.size(), 0)


func test_vpo_placed() -> void:
	for d in DRAWERS:
		assert_true(in_room(d, "VPO"), "seed 0: %s is in the VPs' offices" % d)
	await make(1)
	assert_true(lvl.mirrored)
	for d in DRAWERS:
		assert_true(in_room(d, "VPO"), "seed 1: %s is in the VPs' offices" % d)


func test_wrong_night() -> void:
	await make(_seed_for_lock("thermal"))
	assert_eq(lvl.vault_door.lock, "thermal")
	assert_null(ob("vault_dial"), "no dial tonight")
	var empty := lvl.choice("digits", 3)
	var i := (empty + 1) % 3
	use(DRAWERS[i])
	assert_eq(offer(DRAWERS[i]).prompt, "Wrong vault, wrong night")
	assert_eq(lvl.keyring.notes.size(), 0, "nothing useful")


## A layout seed whose vault lock is `which` (odd: mirrored too).
func _seed_for_lock(which: String) -> int:
	var probe := GrandBankLevel.new()
	for s in range(3, 400, 2):
		probe.built_seed = s
		if GBLayers.LOCKS[probe.choice("vault_lock", GBLayers.LOCKS.size())] == which:
			probe.free()
			return s
	probe.free()
	return -1
