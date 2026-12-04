extends "res://tests/unit/gb_room_harness.gd"
## The loans hall's approved application (vault routes #476): unmasked, an 8 s
## chat with the loan officer at his desk gives `appointment_slip`; with it the
## deposit grille's appointment takes 3 s instead of 12.


func before_all() -> void:
	await make(0)


func after_all() -> void:
	await unmake()


func before_each() -> void:
	fresh()
	var o := _officer()
	o.global_position = ob("loa_loan").global_position * Vector3(1, 0, 1) + lvl._m(Vector3(2.0, 0, 0))


func _officer() -> Node3D:
	for c in lvl.civilians:
		if str(c.name) == "LoanOfficer":
			return c
	return null


func _unmask() -> void:
	heist.unmasked_ids = PackedInt32Array([id()])


func test_loan_chat_unmasked_only() -> void:
	stand_by("loa_loan")
	assert_eq(offer("loa_loan"), {}, "masked: no offer")
	_unmask()
	var info := offer("loa_loan")
	assert_eq(info.prompt, "Talk the loan officer into approving a loan (keep your mask off)")
	assert_eq(info.time, 8.0)
	ob("loa_loan").request_interact("loa_loan")
	assert_true(lvl.keyring.has_key("appointment_slip"))
	assert_eq(offer("loa_loan").prompt, "Approved! Show the slip at the deposit grille")
	ob("loa_loan").request_interact("loa_loan")
	assert_eq(kinds().count("key_taken"), 1, "once")


func test_officer_away() -> void:
	_unmask()
	stand_by("loa_loan")
	var o := _officer()
	o.global_position = ob("loa_loan").global_position * Vector3(1, 0, 1) + lvl._m(Vector3(6.0, 0, 0))
	assert_eq(offer("loa_loan"), {}, "more than 4 m from his desk")
	o.global_position = ob("loa_loan").global_position * Vector3(1, 0, 1) + lvl._m(Vector3(2.0, 0, 0))
	assert_false(offer("loa_loan").is_empty(), "back at his desk")
	o.knock_out(30.0)
	assert_eq(offer("loa_loan"), {}, "knocked out: no chat")


func test_grille_faster() -> void:
	var grille := ob("deposit_grille") as AppointmentGrille
	assert_eq(grille.appointment_time(), 12.0)
	_unmask()
	stand_by("deposit_grille")
	if not offer("deposit_grille").is_empty():
		assert_eq(offer("deposit_grille").time, 12.0)
	lvl.keyring.give("appointment_slip", id())
	assert_eq(grille.appointment_time(), 3.0)
	if not offer("deposit_grille").is_empty():
		assert_eq(offer("deposit_grille").time, 3.0, "the slip gets you seen at once")


func test_loa_placed() -> void:
	assert_true(in_room("loa_loan", "LOA"), "seed 0")
	await make(1)
	assert_true(in_room("loa_loan", "LOA"), "seed 1")
