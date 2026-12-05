class_name DevToolsRun
extends Node
## --dev-tools-run (#48): a scripted host-only run through every M4 tool path and
## the teller route, printing each step. It teleports the host's player around,
## like --dev-heist-run, so it checks the rules, not the movement:
##   1. lockpicks -> open the office door (quietly)
##   2. swap for the laptop at the van -> disable the cameras
##   3. swap for the drill -> the vault door, held like a careful player
##      (DrillHeat: easing off before the red)
##   4. restart
##   5. grab the teller and walk her to the vault (guards parked: the grab trips
##      the alarm, and they'd catch the escort before the 20 s opening is done)
##   6. restart; the drill held through the red until it jumps off the door
##   7. the manager's safe by ear: a noise masks a click, then three clicks
##   8. the thermal charge on the vault's floor plug (relit if it fizzles)
## It ends with the vault open both ways, and the three new rules seen.
##
## With --level=jewelry it runs the Jewelry Store instead: bolt cutters -> gate,
## glass cutter -> a case (and its bag to the van), lockpicks -> office, laptop ->
## panel, the safe by ear, restart, the manager opens the safe, a smashed case.

const HeistScript := preload("res://scripts/gameplay/heist.gd")

var _heist: Node
var _me: Node3D


## Adds the run under `parent` and starts it.
static func start(parent: Node, heist: Node, me: Node3D) -> void:
	var run := DevToolsRun.new()
	run.name = "DevToolsRun"
	run._heist = heist
	run._me = me
	parent.add_child(run)
	run._run()


func _run() -> void:
	await _wait(1.0)
	if _heist.level_id == "jewelry":
		await _run_jewelry()
		return
	if _heist.level_id == "casino":
		await _run_casino()
		return
	if _heist.level_id == "depot":
		await _run_depot()
		return
	if _heist.level_id == "training":
		await _run_training()
		return
	if _heist.level_id == "grand_bank":
		await GBDevToolsRun.run(self)  # one answer per layer (#352)
		return
	if _heist.level_id == "high_street":
		await HSDevToolsRun.run(self)  # one answer per layer, loot to the van (#605)
		return
	await _use_tool("lockpicks", "office_door", _lp(Vector3(-8, 0.1, -8.6)))
	_say("1 lockpicks -> office door: open=%s" % _heist.office_door_open)
	await _use_tool("laptop", "panel", _lp(Vector3(-8, 0.1, -20.5)))
	_say("2 laptop -> panel: cameras_on=%s" % _heist.cameras_on)
	# Guards parked: the antechamber guard would catch nine seconds of drilling
	# (this run checks the tool rules, not the sneaking).
	for g in _heist._guards:
		g.process_mode = Node.PROCESS_MODE_DISABLED
	var took := await _drill_vault(true)
	for g in _heist._guards:
		g.process_mode = Node.PROCESS_MODE_INHERIT
	_say("3 drill -> vault (eased off): vault_open=%s in %.1f s state=%s" % [_heist.vault_open, took, _state()])
	var drilled: bool = _heist.vault_open

	_heist.restart_heist()
	await _wait(0.3)
	_heist.start_heist()
	_say("4 restart: state=%s vault_open=%s door_open=%s cameras_on=%s" % [
		_state(), _heist.vault_open, _heist.office_door_open, _heist.cameras_on])

	var by_teller := await _teller_route()
	_say("5 teller -> vault: vault_open=%s state=%s alarm=%s" % [_heist.vault_open, _state(), _heist.alarm_reason])

	_heist.restart_heist()
	await _wait(0.3)
	_heist.start_heist()
	for g in _heist._guards:
		g.process_mode = Node.PROCESS_MODE_DISABLED  # the next three are loud on purpose
	var heat: DrillHeat = _heist.get_drill_heat()
	await _drill_vault(false, DrillHeat.RED / DrillHeat.HEAT_RATE + DrillHeat.RED_LIMIT + 1.0)
	var kept: float = heat.jobs.get("vault", {}).get("p", 0.0)
	var drill = _tool("drill")
	await _wait(1.0)
	var jumped: bool = drill.carried_by == 0 and kept > 0.0 and not _heist.vault_open
	_say("6 drill held in the red: jumped=%s kept=%.1f s of %.1f, drill %.1f m away" % [
		jumped, kept, DrillHeat.WORK, HeistScript._flat_dist(drill.global_position, _me.global_position)])

	var ear_ok := await _safe_by_ear()
	var plug_ok := await _blow_plug()
	_say("done: vault opened by drill=%s, by teller=%s; jump-off=%s safe by ear=%s plug=%s" % [
		drilled, by_teller, jumped, ear_ok, plug_ok])


## Hold the drill on the vault door through DrillHeat's real hold. `careful`:
## let go at 70% heat and wait for 30%. Returns the seconds it took (or `limit`).
func _drill_vault(careful: bool, limit := 30.0) -> float:
	var heat: DrillHeat = _heist.get_drill_heat()
	if _heist.carried_item(1) != null:
		_heist.request_drop()
	var drill = _tool("drill")
	await _teleport(_beside(drill))
	_heist.request_interact("item:" + drill.name)
	await _teleport(_lp(Vector3(8, 0.1, -12.8)))
	var t := 0.0
	var holding := false
	while not _heist.vault_open and t < limit and drill.carried_by == 1:
		var h: float = heat.jobs.get("vault", {}).get("h", 0.0)
		if not holding and (not careful or h < 0.3):
			_heist.request_action_start("drill:vault", 0)
			holding = true
		elif holding and careful and h >= 0.7:
			_heist.request_action_end()
			holding = false
		await get_tree().physics_frame
		t += 1.0 / Engine.physics_ticks_per_second
	_heist.request_action_end()
	return t


## The manager's safe by ear (SafeEar): a noise first, to see it mask the click.
func _safe_by_ear() -> bool:
	var ear: SafeEar = _heist.get_safe_ear()
	var safe: Safe = _heist.level.obstacles.safe
	if _heist.carried_item(1) != null:
		_heist.request_drop()
	await _teleport(safe.global_position + Vector3(0, -0.5, 1.3))
	safe.request_action_start("listen:safe", 0)
	await _wait(0.5)
	_heist.make_noise(safe.global_position + Vector3(2, 0, 2), 9.0)
	await get_tree().physics_frame
	var masked: bool = ear.safes.get("safe", {}).get("masked", false)
	var t := 0.0
	while not safe.open and t < 20.0:
		if ear.safes.get("safe", {}).get("phase", "") == "click":
			safe.request_knot(true)
		await _wait(0.1)
		t += 0.1
	_say("7 ear -> safe: masked by a noise=%s open=%s in %.1f s" % [masked, safe.open, t])
	return masked and safe.open


## The thermal charge on the vault's floor plug (ChargePlug).
func _blow_plug() -> bool:
	var plug: ChargePlug = _heist.level.obstacles.vault_floor
	if _heist.carried_item(1) != null:
		_heist.request_drop()
	var charge = _tool("thermal_charge")
	await _teleport(_beside(charge))
	_heist.request_interact("item:" + charge.name)
	var at := plug.global_position + Vector3(0, -Level.WALL_H / 2.0 + 0.1, 1.2)
	await _teleport(at)
	_interact("vault_floor")
	var lit: bool = plug.is_burning()
	var relit := false
	var t := 0.0
	while not plug.open and t < 15.0:
		if plug.fizzled:
			await _teleport(at)
			_interact("vault_floor")
			relit = true
		elif t > 0.5:
			await _teleport(at + Vector3(6.0 * _sx(), 0, 0))  # back off, along the corridor
		await _wait(0.1)
		t += 0.1
	_say("8 charge -> plug: lit=%s fizzled and relit=%s open=%s vault_open=%s" % [lit, relit, plug.open, _heist.vault_open])
	return lit and plug.open and _heist.vault_open


func _tool(id: String):
	for t in _heist.get_tools():
		if t.tool_id == id:
			return t
	return null


## Drop whatever is in hand, take `tool` from the van rack, stand at `stand`, use `target`.
func _use_tool(tool: String, target: String, stand: Vector3) -> void:
	if _heist.carried_item(1) != null:
		_heist.request_drop()
	for t in _heist.get_tools():
		if t.tool_id == tool:
			await _teleport(_beside(t))
			_heist.request_interact("item:" + t.name)
	await _teleport(stand)
	_interact(target)


## Scripted obstacles (gate, cases, safe) are their own providers; the rest is heist.gd.
func _interact(target: String) -> void:
	var o = _heist.level.obstacles.get(target)
	if o is Obstacle:
		o.request_interact(target)
	else:
		_heist.request_interact(target)


## The Golden Ace: clone a dealer's card, swipe the count room, laptop off the
## lasers, a cart to the van; restart; EMP the lasers; the pit boss opens the cage.
func _run_casino() -> void:
	var obstacles: Dictionary = _heist.level.obstacles
	var lasers: LaserGrid = _heist.level.get_node("CountLasers")
	# 1. The cloner, from behind the dealer at the first table (they face north).
	var cloner = await _fetch("keycard_cloner")
	await _teleport(_lp(Vector3(-12, 0.1, -2.4)))
	_heist.get_hostages().request_interact("civ:Dealer1")
	_say("1 cloner -> dealer: card=%s state=%s" % [cloner.card, _state()])
	await _teleport(_lp(Vector3(5, 0.1, -12.6)))
	_interact("count_door")
	_say("2 swipe -> count room: open=%s card=%s" % [obstacles.count_door.open, cloner.card])
	await _use_tool("laptop", "panel", _lp(Vector3(-11.5, 0.1, -22.5)))
	_say("3 laptop -> panel: cameras_on=%s lasers_live=%s" % [_heist.cameras_on, lasers.is_live()])
	_heist.request_drop()
	await _teleport(_lp(Vector3(7, 0.1, -20.8)))
	_heist.request_interact("item:Cart0")
	await _teleport(_lp(Vector3(0, 0.1, 5.5)))
	await _wait(0.3)
	_say("4 cart -> van: cash=$%d alarm=%s" % [_heist.cash, _heist.is_alarm()])
	var quiet: bool = not _heist.is_alarm()

	_heist.restart_heist()
	await _wait(0.3)
	_heist.start_heist()
	obstacles = _heist.level.obstacles
	lasers = _heist.level.get_node("CountLasers")
	_say("5 restart: count_door=%s cage_door=%s lasers_live=%s" % [obstacles.count_door.open, obstacles.cage_door.open, lasers.is_live()])
	# 6. An EMP over the lasers (as if thrown there).
	var emp = await _fetch("emp")
	emp.carried_by = 0
	emp.thrown_by = 1
	emp._land(_lp(Vector3(9, 0.25, -19)))
	_say("6 EMP -> lasers: live=%s charges=%d" % [lasers.is_live(), emp.charges])
	var by_boss := await _keyholder_route(_lp(Vector3(2, 0.1, -5.8)), [_lp(Vector3(6, 0.1, -6)), _lp(Vector3(8.1, 0.1, -6))],
		func() -> bool: return obstacles.cage_door.open)
	_say("7 pit boss -> cage: open=%s alarm=%s" % [obstacles.cage_door.open, _heist.alarm_reason])
	_say("done: quiet cart run=%s, cage opened by pit boss=%s" % [quiet, by_boss])


## Ironclad Depot: cut the gate, read the dispatch board, spread the loaded truck,
## a crate to the van; restart; drill an empty truck (loud); the driver opens his.
func _run_depot() -> void:
	var lvl: Node = _heist.level
	var loaded: String = "truck:" + DepotLevel.TRUCK_NAMES[lvl.loaded_index]
	var empty: String = "truck:" + DepotLevel.TRUCK_NAMES[(lvl.loaded_index + 1) % 3]
	await _use_tool("bolt_cutters", "gate", _lp(Vector3(0, 0.1, 1.2)))
	_say("1 bolt cutters -> gate: open=%s" % lvl.obstacles.gate.open)
	_heist.request_drop()
	await _teleport(_lp(Vector3(7.8, 0.1, -26.5)))
	_interact("dispatch")
	_say("2 dispatch board: read=%s answer=%s" % [lvl.obstacles.dispatch.open, lvl.obstacles.dispatch.answer])
	var spot: Vector3 = lvl.obstacles[loaded].global_position
	await _use_tool("spreader", loaded, Vector3(spot.x, 0.1, spot.z + 1.2))
	_say("3 spreader -> %s: open=%s alarm=%s" % [loaded, lvl.obstacles[loaded].open, _heist.is_alarm()])
	_heist.request_drop()
	await _teleport(Vector3(spot.x - 0.5 * _sx(), 0.1, -21.2))
	_heist.request_interact("item:Crate0")
	await _teleport(_lp(Vector3(0, 0.1, 5.5)))
	await _wait(0.3)
	_say("4 crate -> van: cash=$%d" % _heist.cash)
	var quiet: bool = not _heist.is_alarm()

	_heist.restart_heist()
	await _wait(0.3)
	_heist.start_heist()
	lvl = _heist.level
	var espot: Vector3 = lvl.obstacles[empty].global_position
	await _use_tool("drill", empty, Vector3(espot.x, 0.1, espot.z + 1.2))
	var noisy := 0
	for g in _heist._guards:
		if g.is_investigating():
			noisy += 1
	_say("5 drill -> %s (empty): open=%s guards investigating=%d" % [empty, lvl.obstacles[empty].open, noisy])
	spot = lvl.obstacles[loaded].global_position
	var by_driver := await _keyholder_route(_lp(Vector3(-6, 0.1, -14.8)), [Vector3(spot.x + 1.8 * _sx(), 0.1, -17), Vector3(spot.x + 1.8 * _sx(), 0.1, -20.5)],
		func() -> bool: return lvl.obstacles[loaded].open)
	_say("6 driver -> %s: open=%s alarm=%s" % [loaded, lvl.obstacles[loaded].open, _heist.alarm_reason])
	_say("done: quiet truck run=%s, opened by driver=%s" % [quiet, by_driver])


## The practice warehouse course (#151): lockpicks, laptop, drill, cutters,
## a bag to the van, then grab and tie the mannequin.
func _run_training() -> void:
	var o: Dictionary = _heist.level.obstacles
	await _use_tool("lockpicks", "office_door", _lp(Vector3(-8, 0.1, -8.8)))
	_say("1 lockpicks -> office: open=%s" % _heist.office_door_open)
	await _use_tool("laptop", "panel", _lp(Vector3(-8, 0.1, -18.5)))
	_say("2 laptop -> panel: cameras_on=%s" % _heist.cameras_on)
	await _use_tool("drill", "vault", _lp(Vector3(2, 0.1, -13.8)))
	_say("3 drill -> mock vault: open=%s" % _heist.vault_open)
	await _use_tool("bolt_cutters", "gate", _lp(Vector3(5.6, 0.1, -5.8)))
	_say("4 cutters -> cage: open=%s" % o.gate.open)
	_heist.request_drop()
	await _teleport(_lp(Vector3(8.5, 0.1, -7.6)))
	_heist.request_interact("item:Pallet0")
	await _teleport(_lp(Vector3(0, 0.1, 5.5)))
	await _wait(0.3)
	_say("5 bag -> van: cash=$%d alarm=%s" % [_heist.cash, _heist.is_alarm()])
	var dummy: Civilian = _heist.get_civilians()[0]
	var hostages: Hostages = _heist.get_hostages()
	for g in _heist._guards:  # parked: this step is about the tie, not the guard
		g.process_mode = Node.PROCESS_MODE_DISABLED
	await _teleport(dummy.global_position + _lp(Vector3(1.2, 0.1, 0)))
	dummy.set_held(2)  # a stand-in teammate holds it; we tie
	hostages._start(1, "tie_civ:" + dummy.name, true)  # no screen to press the knot on (#279)
	await _wait(Hostages.TIE_TIME + 0.4)
	_say("6 mannequin: state=%s alarm=%s" % [Civilian.CState.keys()[dummy.cstate], _heist.is_alarm()])
	for g in _heist._guards:
		g.process_mode = Node.PROCESS_MODE_INHERIT
	_say("done: quiet course=%s" % (not _heist.is_alarm()))


## Drop whatever is in hand and take `tool` from the rack; returns the item.
func _fetch(tool: String):
	if _heist.carried_item(1) != null:
		_heist.request_drop()
	for t in _heist.get_tools():
		if t.tool_id == tool:
			await _teleport(_beside(t))
			_heist.request_interact("item:" + t.name)
			return t
	return null


func _run_jewelry() -> void:
	var obstacles: Dictionary = _heist.level.obstacles
	await _use_tool("bolt_cutters", "gate", _lp(Vector3(0, 0.1, 1.2)))
	_say("1 bolt cutters -> gate: open=%s state=%s" % [obstacles.gate.open, _state()])
	await _use_tool("glass_cutter", "case:0", _lp(Vector3(-6, 0.1, -5.8)))
	_heist.request_drop()
	await _teleport(_lp(Vector3(-6, 0.1, -5.9)))
	_heist.request_interact("item:Jewel0")
	var bag = _heist.carried_bag(1)
	_say("2 glass cutter -> case: open=%s alarm=%s carrying=%s light=%s" % [
		obstacles["case:0"].open, _heist.is_alarm(), bag != null, bag != null and bag.light])
	await _teleport(_lp(Vector3(0, 0.1, 5.5)))
	await _wait(0.3)
	_say("2b at the van: cash=$%d" % _heist.cash)
	await _use_tool("lockpicks", "office_door", _lp(Vector3(5, 0.1, -10.8)))
	_say("3 lockpicks -> office door: open=%s" % _heist.office_door_open)
	await _use_tool("laptop", "panel", _lp(Vector3(3, 0.1, -16.5)))
	_say("4 laptop -> panel: cameras_on=%s" % _heist.cameras_on)
	_heist.request_drop()
	await _teleport(_lp(Vector3(8, 0.1, -15.8)))
	_interact("safe")  # scripted: the clicks are caught for us (SafeEar)
	_say("5 ear -> safe: open=%s state=%s" % [obstacles.safe.open, _state()])
	var drilled: bool = obstacles.safe.open

	_heist.restart_heist()
	await _wait(0.3)
	_heist.start_heist()
	obstacles = _heist.level.obstacles
	_say("6 restart: gate=%s case0=%s safe=%s Jewel0 locked=%s" % [
		obstacles.gate.open, obstacles["case:0"].open, obstacles.safe.open, _heist.level.bags[0].locked])

	var by_manager := await _keyholder_route(_lp(Vector3(6.5, 0.1, -13.4)), [_lp(Vector3(8, 0.1, -16.2))],
		func() -> bool: return obstacles.safe.open)
	_say("7 manager -> safe: open=%s alarm=%s" % [obstacles.safe.open, _heist.alarm_reason])
	if _heist.carried_item(1) != null:
		_heist.request_drop()
	await _teleport(_lp(Vector3(0, 0.1, -6.3)))
	_interact("case:1")
	_say("8 smash case: open=%s state=%s" % [obstacles["case:1"].open, _state()])
	_say("done: safe opened by ear=%s, by manager=%s" % [drilled, by_manager])


## Grab the keyholder from `stand`, walk `path`, hold until `is_open` says so.
func _keyholder_route(stand: Vector3, path: Array, is_open: Callable) -> bool:
	for g in _heist._guards:
		g.process_mode = Node.PROCESS_MODE_DISABLED
	var k: Node3D = _heist.get_teller()
	await _teleport(stand)
	k.request_action_start("grab", 0)
	await _wait(k.GRAB_TIME + 0.2)
	_say("   grabbed the %s: escorted_by=%d state=%s" % [k.role_name, k.escorted_by, _state()])
	for p in path:
		await _walk_to(p)
	var t := 0.0
	while not is_open.call() and t < k.open_time + 3.0 and k.escorted_by == 1:
		await _wait(0.5)
		t += 0.5
	k.request_action_end()
	for g in _heist._guards:
		g.process_mode = Node.PROCESS_MODE_INHERIT
	return is_open.call()


## Grab the teller, walk her to the vault door, hold until she opens it. True if she did.
func _teller_route() -> bool:
	for g in _heist._guards:
		g.process_mode = Node.PROCESS_MODE_DISABLED
	var teller: Node3D = _heist.get_teller()
	await _teleport(_lp(Vector3(0, 0.1, -8.9)))
	teller.request_action_start("grab", 0)
	await _wait(teller.GRAB_TIME + 0.2)
	_say("5a grabbed: escorted_by=%d state=%s" % [teller.escorted_by, _state()])
	for p in [_lp(Vector3(7, 0.1, -8.9)), _lp(Vector3(7, 0.1, -11.0)), _lp(Vector3(8, 0.1, -13.1))]:
		await _walk_to(p)
	await _wait(0.5)
	_say("5b at the vault: teller %.1f m from the door, opening=%.2f" % [
		HeistScript._flat_dist(teller.global_position, _heist.vault_door_position()), teller.opening])
	var t := 0.0
	while not _heist.vault_open and t < teller.OPEN_TIME + 3.0 and teller.escorted_by == 1:
		await _wait(0.5)
		t += 0.5
	teller.request_action_end()
	for g in _heist._guards:
		g.process_mode = Node.PROCESS_MODE_INHERIT
	return _heist.vault_open


## Walk (by small teleports, 3 m/s) so the teller can keep up.
func _walk_to(goal: Vector3) -> void:
	while _me.global_position.distance_to(goal) > 0.1:
		_me.global_position = _me.global_position.move_toward(goal, 3.0 / Engine.physics_ticks_per_second)
		await get_tree().physics_frame


func _teleport(pos: Vector3) -> void:
	_me.global_position = pos
	await get_tree().physics_frame
	await get_tree().physics_frame


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func _state() -> String:
	return HeistScript.State.keys()[_heist.state]


func _say(text: String) -> void:
	print("[dev-tools] " + text)


## A point given in the original layout's coordinates, in this layout: x flips
## on mirrored (odd) seeds, like the level script's own `_m()`.
func _lp(v: Vector3) -> Vector3:
	return Vector3(-v.x, v.y, v.z) if _heist.level.mirrored else v


## +1, or -1 on a mirrored layout: for x offsets from something already placed.
func _sx() -> float:
	return -1.0 if _heist.level.mirrored else 1.0


## Where to stand to take tool `t`: the aisle in the dispatch van (#395) while
## it's on the rack, else 1 m west of it.
func _beside(t: Node3D) -> Vector3:
	var p := t.global_position
	if _heist.in_van_zone(Vector3(p.x, 0.1, p.z)):
		return Vector3(_heist.rack_aisle_x(), 0.1, p.z)
	return Vector3(p.x - 1.0, 0.1, p.z)
