extends "res://tests/unit/gb_room_case.gd"
## LNG (#490, vault-routes spec section 3b): the Founder's anthem. Its numbers;
## GuardExec, the secretary and the president (if in) gather in the lounge for
## 40 s; the piano's own tap still plays one note; Play again resets.

const Lng := preload("res://scripts/levels/grand_bank/roles/lng_anthem.gd")


func before_each() -> void:
	super.before_each()
	var exec := person("GuardExec")
	if exec.off_duty:
		exec.reset()  # crew scaling sends him home below three players; the tests want him


func test_numbers() -> void:
	var l := lever("LngAnthem")
	assert_eq(l.lever_id, "lng_anthem")
	assert_numbers(l, 5.0, 40.0, 300.0, 2, 12.0, "GuardExec")
	assert_eq(l.get_interaction("lng_anthem", id()), {"prompt": "Play the Founder's anthem", "time": 5.0})


func test_gathering() -> void:
	assert_true(lever("LngAnthem").pull(id()))
	var lounge := lvl._m(Lng.GATHER)
	for n in ["GuardExec", "Secretary"]:
		var p := person(n)
		assert_true(lvl.errands.on_errand(p), "%s stands for the anthem" % n)
		assert_eq(lvl.errands.errand_of(p), "anthem")
		assert_eq(errand_left(p), 40.0)
		assert_true(GrandBankRooms.contains("LNG", 2, lvl._m(errand_to(p))), "%s in the lounge" % n)
		assert_lt(errand_to(p).distance_to(lounge), 3.0)
	var president := person("President")
	if president != null:
		assert_true(lvl.errands.on_errand(president), "the president, when he's in")
	assert_true("lever_pulled" in kinds())


func test_piano_tap_unchanged() -> void:
	var gags: Node = null
	for p in lvl.set_pieces.pieces:
		if p.targets.has("piano"):
			gags = p
	assert_not_null(gags, "the piano gag is still there")
	assert_eq(gags.get_interaction("piano", id()).prompt, "Play the grand piano")
	assert_eq(gags.get_interaction("piano", id()).time, 0.3, "a tap")
	gags._use("piano", id())
	assert_true("piano_played" in kinds(), "one note")
	assert_false("lever_pulled" in kinds(), "not the anthem")
	assert_false(lever("LngAnthem").active())


func test_reset() -> void:
	lever("LngAnthem").pull(id())
	heist.reset_state()
	assert_false(lvl.errands.on_errand(person("Secretary")))
	assert_eq(lever("LngAnthem").used, 0)
