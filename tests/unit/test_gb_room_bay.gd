extends "res://tests/unit/gb_room_case.gd"
## The armoured-car bay's delivery window (#497, vault routes plan "routes and
## tools", Task 2): on `delivery` 1 (or the armoured-car night) the car docks
## at bank second 420: both hoist gates open for 120 s with a public banner,
## then shut, but not on someone in the doorway; never on other nights; Play
## again shuts them.


func _delivery() -> GBLever:
	return lvl.get_node("BayDelivery") as GBLever


func _gates_open() -> Array:
	return GBBayDelivery.GATES.map(func(id: String) -> bool: return lvl.obstacles[id].open)


func _step(seconds: float) -> void:
	lvl.clock.elapsed += seconds
	_delivery()._physics_process(0.0)


## The first layout seed whose `delivery` choice is `v`.
static func seed_for(v: int) -> int:
	for s in 400:
		var p := GrandBankLevel.new()
		p.built_seed = s
		var c := p.choice("delivery", 2)
		p.free()
		if c == v:
			return s
	return -1


func before_all() -> void:
	layout_seed = seed_for(1)
	super.before_all()


func test_delivery_by_choice() -> void:
	assert_true(GBBayDelivery.comes(lvl), "seed %d: delivery 1" % layout_seed)
	_step(419.0)
	assert_eq(_gates_open(), [false, false], "not before bank second 420")
	_step(1.5)
	assert_eq(_gates_open(), [true, true], "at 420 both hoist gates open")
	assert_true(events.any(func(e: Array) -> bool: return e[0] == "delivery_docked"))
	_step(119.0)
	assert_eq(_gates_open(), [true, true], "open for 120 s")
	# Someone stands in the ground floor's doorway when the window ends.
	me.global_position = lvl.obstacles["hoist_gate"].global_position + Vector3(0, -1.2, 0)
	_step(2.0)
	assert_eq(_gates_open(), [true, false], "the bay's gate waits for them; the lower one shuts")
	me.global_position = Vector3(40, 0, 40)
	_step(0.5)
	assert_eq(_gates_open(), [false, false], "then it shuts")
	_step(600.0)
	assert_eq(_gates_open(), [false, false], "once a heist")


func test_banner() -> void:
	_step(421.0)
	var lines := "\n".join(lvl.banner_lines(id()))
	assert_string_contains(lines, "armoured car", "a public banner while it's docked: %s" % lines)


func test_reset() -> void:
	_step(421.0)
	assert_eq(_gates_open(), [true, true])
	heist.reset_state()
	assert_eq(_gates_open(), [false, false], "Play again: gates shut")
	assert_eq(_delivery().used, 0, "and it can come again")


func test_no_delivery() -> void:
	# delivery 0 with no armoured-car night: the car never comes.
	var probe := GrandBankLevel.new()
	probe.built_seed = seed_for(0)
	assert_false(GBBayDelivery.comes(probe), "delivery 0, no night")
	probe.free()
	# Here it came once already: no second docking.
	_step(421.0)
	heist.reset_state()
	_delivery().used = 1
	_step(500.0)
	assert_eq(_gates_open(), [false, false])
