extends GutTest
## Pay phone repair (#512, the Informant spec's "Phone lines"): anyone can
## splice a cut line (5 s, quiet) or rewire a ripped-out phone (10 s, a 3 m
## noise). It works again, civilians can call from it again, and its label
## shows the repair. Cut and repair any number of times.

const HeistScript := preload("res://scripts/gameplay/heist.gd")


class FakePlayer extends Node3D:
	func respawn(pos: Vector3, _yaw := 0.0) -> void:
		global_position = pos


class FakeRoles extends Node:
	var sab := 0

	func _ready() -> void:
		add_to_group("roles")

	func saboteur_id() -> int:
		return sab


var heist
var me: Node3D
var phone: PayPhone
var civ: Civilian


func before_each() -> void:
	heist = HeistScript.new()
	add_child_autofree(heist)
	heist.players_root = Node3D.new()
	add_child_autofree(heist.players_root)
	me = FakePlayer.new()
	me.name = str(multiplayer.get_unique_id())
	heist.players_root.add_child(me)
	heist.reset_state()
	heist.start_heist()
	for g in heist._guards:
		g.process_mode = Node.PROCESS_MODE_DISABLED
		g.global_position = Vector3(-14, 0, -20)
	for c in heist.get_civilians():
		c.process_mode = Node.PROCESS_MODE_DISABLED
	phone = heist.get_pay_phone()
	civ = heist.get_civilians()[0]
	me.global_position = phone.global_position + Vector3(-1, -1.2, 0)


func _id() -> int:
	return me.name.to_int()


func _cutters(on: bool) -> void:
	var cutters
	for t in heist.get_tools():
		if t.tool_id == "bolt_cutters":
			cutters = t
	if cutters == null:  # the bank has none: make some
		cutters = heist.get_tools()[0]
		cutters.tool_id = "bolt_cutters"
	cutters.carried_by = _id() if on else 0


func _cut() -> void:
	_cutters(true)
	phone.request_interact("phone")
	_cutters(false)


func _rip() -> void:
	_cutters(false)
	phone.request_interact("phone")


func _guard_near(d: float) -> Node3D:
	var guard: Node3D = heist._guards[0]
	guard.global_position = phone.global_position + Vector3(-d, -1.3, 0)
	return guard


func test_a_cut_line_is_spliced_quietly() -> void:
	_cut()
	assert_false(phone.works())
	assert_eq(phone.how, "cut")
	var offer: Dictionary = phone.get_interaction("phone", _id())
	assert_eq(offer.prompt, "Splice the line")
	assert_almost_eq(float(offer.time), PayPhone.SPLICE_TIME, 0.001)
	assert_false(offer.has("tool"), "no tool needed")
	var guard := _guard_near(2.0)
	watch_signals(heist)
	phone.request_interact("phone")
	assert_true(phone.works())
	assert_false(guard.is_investigating(), "quiet")
	assert_eq(phone.repaired, "spliced")
	assert_eq(phone.repairs, 1)
	assert_signal_emitted_with_parameters(heist, "heist_event", ["phone_repaired", {"by": _id(), "how": "spliced"}])


func test_a_ripped_phone_is_rewired_with_a_small_noise() -> void:
	_rip()
	assert_eq(phone.how, "ripped")
	var offer: Dictionary = phone.get_interaction("phone", _id())
	assert_eq(offer.prompt, "Rewire the phone")
	assert_almost_eq(float(offer.time), PayPhone.REWIRE_TIME, 0.001)
	var near := _guard_near(PayPhone.REWIRE_NOISE - 1.0)
	phone.request_interact("phone")
	assert_true(phone.works())
	assert_eq(phone.repaired, "taped")
	assert_true(near.is_investigating(), "heard the rewire within 3 m")


func test_the_rewire_noise_is_small() -> void:
	_rip()  # placed after the rip: only the rewire's noise could reach it
	var far := _guard_near(PayPhone.REWIRE_NOISE + 3.0)
	phone.request_interact("phone")
	assert_true(phone.works())
	assert_false(far.is_investigating(), "3 m is all it carries")


func test_the_label_shows_the_repair() -> void:
	assert_eq(PayPhone.label_text(""), "PAY PHONE")
	assert_eq(PayPhone.label_text("spliced"), "PAY PHONE (spliced)")
	assert_eq(PayPhone.label_text("taped"), "PAY PHONE (taped together)")
	_cut()
	phone._process(0.0)
	assert_eq(phone.label().text, "LINE CUT")
	phone.request_interact("phone")
	phone._process(0.0)
	assert_eq(phone.label().text, "PAY PHONE (spliced)")
	assert_true(phone._tape.visible, "tape on the cord")


func test_repaired_state_is_synced() -> void:
	var props: Array = []
	for c in phone.get_children():
		if c is MultiplayerSynchronizer:
			for p in (c as MultiplayerSynchronizer).replication_config.get_properties():
				props.append(str(p))
	for want in [".:open", ".:how", ".:repaired", ".:repairs"]:
		assert_has(props, want, "a client sees " + want)


func test_repeated_cycles() -> void:
	for i in 3:
		_cut()
		assert_false(phone.works(), "cut %d" % i)
		phone.request_interact("phone")
		assert_true(phone.works(), "spliced %d" % i)
	_rip()
	assert_false(phone.works())
	assert_eq(phone.get_interaction("phone", _id()).prompt, "Rewire the phone", "the last kill decides the repair")
	phone.request_interact("phone")
	assert_true(phone.works())
	assert_eq(phone.repairs, 4)
	assert_eq(phone.repaired, "taped", "the label shows the last repair")


func test_a_working_phone_offers_no_repair() -> void:
	var offer: Dictionary = phone.get_interaction("phone", _id())
	assert_ne(offer.get("prompt", ""), "Splice the line")
	assert_ne(offer.get("prompt", ""), "Rewire the phone")


func test_a_civilian_calls_from_a_repaired_phone() -> void:
	_cut()
	phone.request_interact("phone")
	civ.cstate = Civilian.CState.RUN
	civ.global_position = phone.global_position + Vector3(-1.0, -1.3, 0)
	civ._think(0.1, 0)
	assert_eq(civ.cstate, Civilian.CState.CALL)
	var t := 0.0
	while t < PayPhone.CALL_TIME + 0.5:
		civ._think(0.1, 0)
		t += 0.1
	assert_true(heist.is_alarm())
	assert_eq(heist.alarm_reason, PayPhone.CALLED_ALARM_TEXT)


func test_play_again_forgets_the_repair() -> void:
	_cut()
	phone.request_interact("phone")
	heist.reset_state()
	assert_true(phone.works())
	assert_eq(phone.repaired, "")
	assert_eq(phone.repairs, 0)
	assert_eq(phone.how, "")


func test_a_dead_line_carries_no_call() -> void:
	var roles := FakeRoles.new()
	roles.sab = _id()
	add_child_autofree(roles)
	var inf: Informant = heist.get_informant()
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	inf.deal(_id(), rng)
	for m in inf.missions():
		inf._complete(m)
	_cut()
	assert_eq(phone.get_interaction("phone", _id()).prompt, "Splice the line", "the informant can repair too")
	phone.request_interact("phone")
	assert_true(phone.works(), "the informant's hold repaired it")
	assert_false(inf.called(), "no call through a dead line (#512 review)")
	assert_eq(phone.get_interaction("phone", _id()).prompt, "Make a call", "then the call")

