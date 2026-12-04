extends "res://tests/unit/gb_room_harness.gd"
## The mail room's registered parcel (vault routes #477): on the sorting table
## from bank second 360 to 390 (grab it: `clerk_key`); missed, it's in the
## counting room's pigeonhole; grabbed in the mail clerk's view, he reports it.

const MaiParcel := preload("res://scripts/levels/grand_bank/roles/mai_parcel.gd")


func before_all() -> void:
	await make(0)


func after_all() -> void:
	await unmake()


func before_each() -> void:
	fresh()
	_clerk().global_position = Vector3(60, 0, 60)  # out of the way unless a test wants him


func _clerk() -> Node3D:
	for c in lvl.civilians:
		if str(c.name) == "MailClerk":
			return c
	return null


func _at(t: float) -> void:
	lvl.clock.elapsed = t
	lvl.clock.offset = 0.0


func test_parcel_window() -> void:
	stand_by("mai_parcel")
	_at(100.0)
	assert_eq(offer("mai_parcel"), {}, "no post yet")
	_at(365.0)
	assert_eq(offer("mai_parcel").prompt, "Grab the registered parcel")
	assert_eq(offer("mai_parcel").time, 2.0)
	assert_eq(offer("mai_parcel", 2).prompt, "Grab the registered parcel", "a client's prompt agrees (synced clock)")
	ob("mai_parcel").request_interact("mai_parcel")
	assert_true(lvl.keyring.has_key("clerk_key"))
	assert_eq(offer("mai_parcel"), {}, "grabbed: gone")
	assert_eq(offer("cnt_pigeonhole"), {}, "nothing goes to the pigeonhole")
	_at(395.0)
	assert_eq(offer("cnt_pigeonhole"), {}, "still nothing: the crew has it")


func test_missed_goes_to_pigeonhole() -> void:
	_at(380.0)
	assert_eq(offer("cnt_pigeonhole"), {}, "not sorted yet")
	_at(391.0)
	stand_by("mai_parcel")
	assert_eq(offer("mai_parcel"), {}, "the clerk sorted it")
	assert_eq(offer("cnt_pigeonhole").prompt, "Take the vault clerk's cage key")
	use("cnt_pigeonhole")
	assert_true(lvl.keyring.has_key("clerk_key"))
	assert_true(MaiParcel.sorted(391.0) and not MaiParcel.on_table(391.0))


func test_seen_by_mail_clerk() -> void:
	_at(370.0)
	var c := _clerk()
	var at := ob("mai_parcel").global_position
	c.global_position = Vector3(at.x, 0, at.z) + lvl._m(Vector3(0, 0, -2.5))
	var d := at - c.global_position
	c.rotation.y = atan2(-d.x, -d.z)
	await wait_physics_frames(2)
	use("mai_parcel")
	assert_true("witnessed" in kinds(), "he saw the parcel go")
	assert_eq(c.reporting_on, id())


func test_unseen_grab() -> void:
	_at(370.0)
	use("mai_parcel")
	assert_false("witnessed" in kinds())


func test_clock_face() -> void:
	assert_eq(ob("mai_parcel").get_node("Tag").text, "REGISTERED POST\n%s" % BankClock.face(360.0))


func test_mai_placed() -> void:
	assert_true(in_room("mai_parcel", "MAI"), "seed 0")
	assert_true(in_room("cnt_pigeonhole", "CNT"), "seed 0")
	await make(1)
	assert_true(in_room("mai_parcel", "MAI"), "seed 1")
	assert_true(in_room("cnt_pigeonhole", "CNT"), "seed 1")
