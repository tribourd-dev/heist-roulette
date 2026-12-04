extends "res://tests/unit/gb_room_case.gd"
## HAL (#485, vault-routes spec section 3b): the chandelier's crash sends
## GuardHall and GuardFront to the wreck for 20 s; nothing in the alarm; Play
## again puts them back. Also: every lever room's placement on a mirrored seed,
## and the public banner a running lever shows.

const Hal := preload("res://scripts/levels/grand_bank/roles/hal_crash.gd")


func _crash() -> void:
	heist.heist_event.emit("chandelier_fell", {"by": id(), "stunned": 0})


func test_numbers() -> void:
	var l := lever("HalCrash")
	assert_eq(l.lever_id, "hal_crash")
	assert_numbers(l, 2.0, 20.0, 0.0, 1, 0.0, "GuardHall")


func test_crash_sends_hall_guards() -> void:
	_crash()
	var l := lever("HalCrash")
	assert_true(l.active(), "the crash pulled the lever")
	assert_true("lever_pulled" in kinds())
	for n in ["GuardHall", "GuardFront"]:
		var g := person(n)
		assert_true(lvl.errands.on_errand(g), "%s goes to gawp" % n)
		assert_eq(lvl.errands.errand_of(g), "chandelier")
		assert_eq(errand_left(g), 20.0, "for 20 s")
		assert_lt(errand_to(g).distance_to(lvl._m(Hal.AT)), 3.0, "at the wreck")
	assert_false(lvl.errands.on_errand(person("GuardTea")), "nobody else")
	_crash()
	assert_eq(l.used, 1, "once a heist")


func test_winch_drops_it() -> void:
	var l := lever("HalCrash")
	var ch := lvl.set_pieces.chandelier
	assert_eq(l.get_interaction("hal_crash", id()), {"prompt": "Let the chandelier's winch go", "time": 2.0})
	l._use("hal_crash", id())
	assert_true(ch.fallen, "the chain runs out")
	assert_true(l.get_interaction("hal_crash", id()).get("info_only", false), "nothing more to let go")
	assert_true(GrandBankRooms.contains("MEZ", 1, lvl._m(lvl.to_local(l.spot()))), "the winch is on the mezzanine")
	_crash()  # it lands
	assert_true(l.active())
	heist.reset_state()
	assert_false(ch.fallen, "Play again: it hangs again")


func test_not_in_alarm() -> void:
	heist.state = heist.State.ALARM
	_crash()
	assert_false(lever("HalCrash").active())
	assert_false(lvl.errands.on_errand(person("GuardHall")))


func test_reset() -> void:
	var g := person("GuardHall")
	var route: Array[Vector3] = g.waypoints.duplicate()
	_crash()
	heist.reset_state()
	assert_false(lvl.errands.on_errand(g))
	assert_eq(g.waypoints, route, "back on his round")
	assert_false(lever("HalCrash").active())
	assert_eq(lever("HalCrash").used, 0)


func test_banner() -> void:
	assert_eq(lvl.banner_lines(id()).size(), 0)
	_crash()
	var lines := lvl.banner_lines(id())
	assert_eq(lines.size(), 1, "the crew knows a lever was pulled")
	assert_string_contains(lines[0], "chandelier")
	assert_string_contains(lines[0], "20")
	at(lever("HalCrash"), 20.0)
	assert_eq(lvl.banner_lines(id()).size(), 0, "gone when it's over")


## Every lever room's lever on a mirrored seed: where its constant says, mirrored.
const MIRROR_SPOTS := {
	"HalCrash": preload("res://scripts/levels/grand_bank/roles/hal_crash.gd").AT,
	"CanBell": preload("res://scripts/levels/grand_bank/roles/can_bell.gd").AT,
	"TrdRush": preload("res://scripts/levels/grand_bank/roles/trd_rush.gd").AT,
	"LngAnthem": preload("res://scripts/levels/grand_bank/roles/lng_anthem.gd").PIANO,
	"CafDecaf": preload("res://scripts/levels/grand_bank/roles/caf_decaf.gd").AT,
	"GbrDonuts": preload("res://scripts/levels/grand_bank/roles/gbr_donuts.gd").TABLE,
	"CldCold": preload("res://scripts/levels/grand_bank/roles/cld_cold.gd").AT,
	"SrvReboot": preload("res://scripts/levels/grand_bank/roles/srv_reboot.gd").AT,
	"CtlLasers": preload("res://scripts/levels/grand_bank/roles/ctl_lasers.gd").AT,
	"PlnBreaker": preload("res://scripts/levels/grand_bank/roles/pln_breaker.gd").AT,
	"PmpValve": preload("res://scripts/levels/grand_bank/roles/pmp_valve.gd").AT,
}


func test_mirrored_placement() -> void:
	var h: Node = HeistScript.new()
	h.layout_seed = 1
	add_child_autofree(h)
	h.players_root = Node3D.new()
	add_child_autofree(h.players_root)
	h._swap_level("grand_bank")
	var m: GrandBankLevel = h.level
	assert_true(m.mirrored)
	for n: String in MIRROR_SPOTS:
		var l := m.get_node_or_null(n) as GBLever
		assert_not_null(l, n)
		if l == null:
			continue
		var want: Vector3 = MIRROR_SPOTS[n]
		assert_almost_eq(l.global_position.x, -want.x, 0.01, "%s mirrored" % n)
		assert_almost_eq(l.global_position.z, want.z, 0.01, n)
