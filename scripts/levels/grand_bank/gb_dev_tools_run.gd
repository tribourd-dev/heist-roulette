class_name GBDevToolsRun
extends RefCounted
## --dev-tools-run --level=grand_bank (stage 2, #352): one answer per layer,
## street to the vault, out by the hoist, and the take. Like the other tools
## runs it teleports the host's player and parks the guards (it checks the
## rules, not the sneaking), using DevToolsRun's helpers:
##   1 the staff line: lockpicks on the east teller gate
##   2 the day gate: the laptop on the checkpoint terminal
##   3 the time lock: wind the master clock (the gate opens on the next tick)
##   4 the man-trap: the jammer on its panel (both doors, a minute)
##   5 the vault door: the dial by ear, then the wheel, alone (12 s, clanking)
##   6 the cage: bolt cutters
## then six bars on the cart, the cart through the man-trap and onto the cash
## hoist, up to the car bay, out of the roller door and into the van.
## Prints "[dev-tools] done: ... take=$N".

const B1 := -3.7
const B2 := -7.4
const ONE := 3.7


static func run(r: DevToolsRun) -> void:
	var h: Node = r._heist
	var lvl: GrandBankLevel = h.level
	var o: Dictionary = lvl.obstacles
	for g in h._guards:
		g.process_mode = Node.PROCESS_MODE_DISABLED
	await r._use_tool("lockpicks", "teller_gate_e", r._lp(Vector3(10.8, 0.1, -18.6)))
	print("[dev-tools] " + "1 staff line: lockpicks -> teller gate: open=%s (%s)" % [o.teller_gate_e.open, o.teller_gate_e.how])
	await r._use_tool("laptop", "checkpoint_terminal", r._lp(Vector3(6.4, B1 + 0.1, -38)))
	print("[dev-tools] " + "2 day gate: laptop -> checkpoint terminal: open=%s (%s)" % [o.day_gate.open, o.day_gate.how])
	await r._teleport(r._lp(Vector3(-4, ONE + 0.1, -22.6)))
	r._interact("master_clock")
	await r._wait(0.3)
	print("[dev-tools] " + "3 time lock: master clock wound=%s, %s, gate open=%s (%s)" % [lvl.clock.was_wound(),
		BankClock.face(lvl.clock.bank_time()), o.timelock_gate.open, o.timelock_gate.how])
	await r._use_tool("jammer", "mantrap_panel", r._lp(Vector3(-4.5, B2 + 0.1, -37.4)))
	var trap_held: bool = lvl.man_trap.door_out.open and lvl.man_trap.door_in.open
	print("[dev-tools] " + "4 man-trap: jammer -> panel: out=%s in=%s held %d s" % [lvl.man_trap.door_out.open, lvl.man_trap.door_in.open,
		int(lvl.man_trap.hold_left)])
	var door: GBVaultDoor = lvl.vault_door
	if h.carried_item(1) != null:
		h.request_drop()
	match door.lock:
		"dial":
			await r._teleport(r._lp(Vector3(2.2, B2 + 0.1, -25.4)))
			r._interact("vault_dial")  # scripted: no screen to catch the clicks on
		"thermal":
			await r._use_tool("drill", "vault_thermal", r._lp(Vector3(2.2, B2 + 0.1, -25.6)))
		"keys":
			for k in ["president_key", "cabinet_key"]:
				lvl.keyring.give(k, 1)  # the keys' walks are their own test
			await r._teleport(r._lp(Vector3(-2.4, B2 + 0.1, -25.4)))
			r._interact("vault_key_w")
			await r._teleport(r._lp(Vector3(2.4, B2 + 0.1, -25.4)))
			r._interact("vault_key_e")
	await r._teleport(r._lp(Vector3(-1.2, B2 + 0.1, -25.4)))
	var t0 := Time.get_ticks_msec()
	o.vault_wheel_w.request_action_start("wheel:vault_wheel_w", 0)
	while not door.open and Time.get_ticks_msec() - t0 < 20000:
		await r.get_tree().physics_frame
	o.vault_wheel_w.request_action_end()
	print("[dev-tools] " + "5 vault door: %s unlocked=%s, the wheel alone: open=%s in %.1f s (%s)" % [door.lock, door.unlocked, door.open,
		(Time.get_ticks_msec() - t0) / 1000.0, door.how])
	await r._use_tool("bolt_cutters", "bullion_cage", r._lp(Vector3(0, B2 + 0.1, -13.4)))
	print("[dev-tools] " + "6 cage: bolt cutters: open=%s" % lvl.cage.open)
	# Six bars onto the cart.
	if h.carried_item(1) != null:
		h.request_drop()
	var cart: BullionCart = lvl.cart
	for i in 6:
		var bar: Node3D = lvl.find_child("GoldBar%d" % (i + 1), true, false)
		await r._teleport(Vector3(bar.global_position.x + r._sx() * 0.6, B2 + 0.1, bar.global_position.z))
		h.request_interact("item:" + bar.name)
		await r._teleport(cart.global_position + Vector3(0.8, 0.1, 0))
		cart.request_interact("hand_truck")
	print("[dev-tools] " + "7 the cart: %d bars aboard" % cart.cargo.size())
	# Wheel it through the held man-trap to the hoist's foot.
	await r._teleport(cart.global_position + Vector3(0, 0.1, -0.8))
	cart.request_interact("hand_truck")
	for p in [Vector3(-2, B2, -16), Vector3(0, B2, -22), Vector3(0, B2, -30), Vector3(0, B2, -38.5), Vector3(8, B2, -38.5),
			Vector3(14, B2, -39), Vector3(15.2, B2, -39)]:
		await _walk(r, r._lp(p), 3.9)
	cart.let_go("dev")
	cart.global_position = lvl.hoist.center + Vector3(0, B2, 0)
	await r._teleport(r._lp(Vector3(14, B2 + 0.1, -39)))
	var why := lvl.hoist.go(2, 1)
	print("[dev-tools] " + "8 the cart on the hoist: %s" % ("sent up" if why == "" else why))
	while lvl.hoist.moving:
		await r.get_tree().physics_frame
	print("[dev-tools] " + "9 the hoist at %s: cart at y %.1f with %d bars" % [lvl.hoist.stop_names[lvl.hoist.at_stop()], cart.global_position.y,
		cart.cargo.size()])
	# The car bay: open the hoist's door and the roller door, wheel it to the van.
	await r._teleport(r._lp(Vector3(20, 0.1, -39)))
	r._interact("hoist_gate")
	await r._teleport(r._lp(Vector3(20.5, 0.1, -37.25)))  # stage 2b: the roller door is in the notch
	r._interact("roller_door")
	await r._teleport(r._lp(Vector3(18.6, 0.1, -39)))
	cart.request_interact("hand_truck")
	for p in [Vector3(21, 0, -37.25), Vector3(24, 0, -37.25), Vector3(34, 0, -37.25), Vector3(34, 0, 2), Vector3(3, 0, 5), Vector3(0, 0, 5)]:
		await _walk(r, r._lp(p), 3.9)
	await r._wait(0.3)
	var secured: int = h.get_bags().filter(func(b) -> bool: return b.secured).size()
	print("[dev-tools] " + "done: six layers open (staff line=%s day gate=%s clock wound=%s man-trap held=%s vault=%s cage=%s), out by the hoist; take=$%d in %d pieces, score line $%d, state=%s" % [
		o.teller_gate_e.open, o.day_gate.open, lvl.clock.was_wound(), trap_held, door.open, lvl.cage.open,
		h.cash, secured, h.score_line(), r._state()])


## Walk the host's player to `to` at `speed` (teleported a tick's step at a time,
## so a pushed cart follows on its floor).
static func _walk(r: DevToolsRun, to: Vector3, speed: float) -> void:
	var me: Node3D = r._me
	var dt := 1.0 / Engine.physics_ticks_per_second
	for i in 2000:
		var d := Vector3(to.x - me.global_position.x, 0, to.z - me.global_position.z)
		if d.length() < 0.1:
			return
		var step := minf(d.length(), speed * dt)
		me.global_position = Vector3(me.global_position.x, to.y + 0.05, me.global_position.z) + d.normalized() * step
		me.look_at(me.global_position + d.normalized(), Vector3.UP)
		await r.get_tree().physics_frame
