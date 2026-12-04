extends "res://tests/unit/gb_room_case.gd"
## PMP (#492, vault-routes spec section 3b): flood the gate hall. Its numbers;
## the gate hall's spill reaches SlipTrip while it runs, not after; the booth
## guard goes to mop; a sprinting player trips on it (guards don't: SlipTrip
## only trips players, so the spec's "guards slip" is dropped).

const Pmp := preload("res://scripts/levels/grand_bank/roles/pmp_valve.gd")


func _flood() -> Array[Dictionary]:
	return lvl.set_pieces.hazards().filter(func(h: Dictionary) -> bool: return h.get("prop", "") == "flood")


func test_numbers() -> void:
	var l := lever("PmpValve")
	assert_eq(l.lever_id, "pmp_valve")
	assert_numbers(l, 4.0, 45.0, 0.0, 1, 8.0, "")
	assert_eq(l.get_interaction("pmp_valve", id()), {"prompt": "Open the flood valve", "time": 4.0})


func test_spill_while_active() -> void:
	var l := lever("PmpValve")
	assert_eq(_flood().size(), 0, "dry")
	l.pull(id())
	assert_eq(_flood().size(), Pmp.FLOOD.size(), "the gate hall's floor")
	# Every point of the gate hall (x -8..8, z -40..-36) is in a puddle.
	for x in range(-7, 8):
		for z in [-39.5, -38.0, -36.5]:
			var p := lvl.to_global(lvl._m(Vector3(x, -7.4, z)))
			var wet := false
			for h in _flood():
				if Storey.same(p, h.pos) and Vector2(p.x - h.pos.x, p.z - h.pos.z).length() <= h.r:
					wet = true
			assert_true(wet, "(%d, %.1f) is wet" % [x, z])
	at(l, 45.0)
	assert_eq(_flood().size(), 0, "drained after 45 s")


func test_booth_guard_mops() -> void:
	lever("PmpValve").pull(id())
	var booth := person("GuardBooth")
	assert_true(lvl.errands.on_errand(booth))
	assert_eq(lvl.errands.errand_of(booth), "mop")
	assert_eq(errand_left(booth), 45.0)
	assert_true(GrandBankRooms.contains("GTH", -2, lvl._m(errand_to(booth))), "in the gate hall")


func test_sprinting_guard_trips() -> void:
	# SlipTrip trips players only: a sprinting player trips, walking or crouched is safe.
	lever("PmpValve").pull(id())
	var h: Dictionary = _flood()[1]
	assert_true(SlipTrip.trips(0.5, h.r, Footsteps.GAIT_SPRINT, false, 10.0), "sprinting: down you go")
	assert_false(SlipTrip.trips(0.5, h.r, Footsteps.GAIT_WALK, false, 10.0), "walking is safe")
	assert_false(SlipTrip.trips(0.5, h.r, Footsteps.GAIT_SPRINT, true, 10.0), "crouched is safe")
	assert_eq(h.kind, "spill", "drawn as a puddle on every peer")


func test_not_in_alarm() -> void:
	heist.state = heist.State.ALARM
	assert_false(lever("PmpValve").pull(id()))
	assert_eq(_flood().size(), 0)


func test_reset() -> void:
	lever("PmpValve").pull(id())
	heist.reset_state()
	assert_eq(_flood().size(), 0)
	assert_false(lvl.errands.on_errand(person("GuardBooth")))
