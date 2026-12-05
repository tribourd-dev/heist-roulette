class_name HSDevToolsRun
extends RefCounted
## --dev-tools-run --level=high_street (#605): one answer per layer, street to
## the vault, and loot out to the van. Like the other tools runs it teleports
## the host's player and parks the guards (it checks the rules, not the
## sneaking), using DevToolsRun's helpers:
##   1 the staff side: lockpicks on the back lane's side door
##   2 the checkpoint: the jammer on the day gate
##   3 the time lock: the cash office's safe book, then the code at the security console
##   4 the vault door: the three digits, the dial dialled in, then the wheel alone
##   5 the cage: bolt cutters
##   6 a bag of vault cash up the dumbwaiter to the archive, and a gold bar, both to the van
## Prints "[dev-tools] done: ... secured=N take=$N".

const B1 := -3.7
const B2 := -7.4
const ONE := 3.7
## Where the van's green zone is (heist.gd's VAN_ZONE): carry loot here.
const VAN := Vector3(0, 0.1, 5.0)


static func run(r: DevToolsRun) -> void:
	var h: Node = r._heist
	var lvl: HighStreetLevel = h.level
	var o: Dictionary = lvl.obstacles
	for g in h._guards:
		g.process_mode = Node.PROCESS_MODE_DISABLED
	var side: Vector3 = HSLayers.door_at("LNE", "LOK")[0]
	await r._use_tool("lockpicks", "side_door", r._lp(side + Vector3(0, 0.1, -1.0)))
	print("[dev-tools] " + "1 staff side: lockpicks -> side door: open=%s (%s)" % [o.side_door.open, o.side_door.how])
	await r._use_tool("jammer", "day_gate", r._lp(HSLayers.DAY_GATE + Vector3(0, 0.1, 1.0)))
	print("[dev-tools] " + "2 checkpoint: jammer -> day gate: open=%s (%s)" % [o.day_gate.open, o.day_gate.how])
	if h.carried_item(1) != null:
		h.request_drop()
	await r._teleport(r._lp(Vector3(HSLayers.SAFE_BOOK.x, 0.1, HSLayers.SAFE_BOOK.z + 1.0)))
	r._interact("safe_book")
	await r._teleport(r._lp(Vector3(HSLayers.CONSOLE.x, ONE + 0.1, HSLayers.CONSOLE.z + 1.0)))
	r._interact("security_console")
	print("[dev-tools] " + "3 time lock: code noted=%s, keyed in: gate open=%s (%s)" % [lvl.keyring.has_note("override_code"), o.timelock_gate.open,
		o.timelock_gate.how])
	for note in ["digit_1", "digit_2", "digit_3"]:
		var spot: Node3D = o[note + "_spot"]
		await r._teleport(spot.global_position + Vector3(0, -0.4, 1.0))
		r._interact(note + "_spot")
	var door: GBVaultDoor = o.vault_door
	await r._teleport(r._lp(Vector3(HSLayers.DIAL.x + 0.8, B2 + 0.1, HSLayers.DIAL.z)))
	r._interact("vault_dial")
	var unlocked := door.unlocked
	await r._teleport(r._lp(Vector3(HSLayers.WHEELS[0].x + 0.6, B2 + 0.1, HSLayers.WHEELS[0].z)))
	var t0 := Time.get_ticks_msec()
	o.vault_wheel_w.request_action_start("wheel:vault_wheel_w", 0)
	while not door.open and Time.get_ticks_msec() - t0 < 20000:
		await r.get_tree().physics_frame
	o.vault_wheel_w.request_action_end()
	print("[dev-tools] " + "4 vault door: %d digits, dialled in: unlocked=%s; the wheel alone: open=%s in %.1f s" % [lvl.keyring.notes.size() - 1,
		unlocked, door.open, (Time.get_ticks_msec() - t0) / 1000.0])
	await r._use_tool("bolt_cutters", "bullion_cage", r._lp(HSLoot.CAGE_GATE + Vector3(1.0, 0.1, 0)))
	print("[dev-tools] " + "5 cage: bolt cutters: open=%s" % o.bullion_cage.open)
	if h.carried_item(1) != null:
		h.request_drop()
	# A bag of cash up the dumbwaiter to the archive.
	var bag: Node3D = lvl.find_child("VaultCash1", true, false)
	var dw: LootLift = lvl.dumbwaiter
	await r._teleport(bag.global_position + Vector3(r._sx() * 0.6, -0.15, 0))
	h.request_interact("item:" + bag.name)
	await r._teleport(r._lp(Vector3(HSLoot.DUMBWAITER.x, B2 + 0.1, HSLoot.DUMBWAITER.y + 1.4)))
	r._interact("dumbwaiter_0")  # with a bag in hand: in it goes
	r._interact("dumbwaiter_0")  # empty-handed: send it up
	while dw.moving or dw.at_stop() != 1:
		await r.get_tree().physics_frame
	print("[dev-tools] " + "6 the dumbwaiter at %s: the bag at y %.1f" % [dw.stop_names[dw.at_stop()], bag.global_position.y])
	await r._teleport(bag.global_position + Vector3(r._sx() * 0.6, -0.15, 0))
	h.request_interact("item:" + bag.name)
	await r._teleport(VAN)
	await r._wait(0.3)
	# And a gold bar, the hard way (a crawl by hand: teleported here).
	var bar: Node3D = lvl.find_child("GoldBar1", true, false)
	await r._teleport(bar.global_position + Vector3(r._sx() * 0.6, -0.15, 0))
	h.request_interact("item:" + bar.name)
	await r._teleport(VAN)
	await r._wait(0.3)
	var secured: int = h.get_bags().filter(func(b) -> bool: return b.secured).size()
	print("[dev-tools] " + "done: four layers open (side door=%s day gate=%s time lock=%s vault=%s), cage=%s; secured=%d take=$%d state=%s" % [
		o.side_door.open, o.day_gate.open, o.timelock_gate.open, door.open, o.bullion_cage.open, secured, h.cash, r._state()])
