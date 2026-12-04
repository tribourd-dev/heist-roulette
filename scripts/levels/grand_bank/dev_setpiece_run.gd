extends Node
## --dev-setpiece-run=ID (Grand Bank stage 4, #354): plays one set piece by
## script on the host, in the running game, and prints what happened:
## "[setpiece-run] <id>: ..." lines, then "[setpiece-run] done: <id> ok" (or
## "FAILED: why"). ID "all" plays every one in turn and ends
## "[setpiece-run] done: N/N set pieces ok".
##
## Each one drives the real rules (the host's own player, moved by teleport
## where a walk would only take time) and checks the outcome the players would
## see: a body moved, a bag arrived, a box opened, a letter fell. Timed so a
## --shot taken a few seconds in catches the moment mid-action.
##
## IDs: door, tubes, polisher, conveyor, vault, chandelier, roulette, clock,
## freezer, sign, gags, bell (the trading floor's SELL! bell, #430), levers (the
## vault routes' lever rooms, #485-#495: every one pulled).

const IDS: Array[String] = ["door", "tubes", "polisher", "conveyor", "vault", "chandelier", "roulette", "clock",
	"freezer", "sign", "gags", "bell", "levers"]

var _heist: Node
var _lvl: GrandBankLevel
var _sp: GBSetPieces
var _me: CharacterBody3D
var _id := 1
var _events: Array[String] = []


static func start(parent: Node, heist: Node, which: String) -> void:
	var run: Node = load("res://scripts/levels/grand_bank/dev_setpiece_run.gd").new()
	run.name = "DevSetPieceRun"
	run._heist = heist
	parent.add_child(run)
	run._run(which)


func _run(which: String) -> void:
	# With --start-heist-in (K35's two-instance run) the host waits for the heist.
	for i in 3000:
		if _heist.is_active():
			break
		await get_tree().create_timer(0.1).timeout
	if not _heist.is_active():
		print("[setpiece-run] FAILED: the heist never started (5 min)")
		return
	for i in 20:
		await get_tree().physics_frame
	_lvl = _heist.level as GrandBankLevel
	if _lvl == null or _lvl.set_pieces == null:
		print("[setpiece-run] FAILED: not the Grand Bank (use --level=grand_bank)")
		return
	_sp = _lvl.set_pieces
	_watch()  # every peer: the synced state, for comparing host and client (K35)
	if not multiplayer.is_server():
		return
	_id = multiplayer.get_unique_id()
	_me = _heist.get_player(_id) as CharacterBody3D
	_heist.heist_event.connect(func(kind: String, _d: Dictionary) -> void: _events.append(kind))
	_log("start: %s" % which)
	var ids: Array[String] = IDS if which == "all" else ([which] as Array[String])
	var ok := 0
	for id in ids:
		if not id in IDS:
			print("[setpiece-run] FAILED: no set piece %s (%s)" % [id, ", ".join(IDS)])
			return
		_events.clear()
		var why: String = await call("_" + id)
		if why == "":
			ok += 1
			print("[setpiece-run] done: %s ok" % id)
		else:
			print("[setpiece-run] done: %s FAILED: %s" % [id, why])
		_me.crouching = false
	if which == "all":
		print("[setpiece-run] done: %d/%d set pieces ok" % [ok, ids.size()])


# --- K35: what every peer sees ---------------------------------------------------------------------

## Every peer, until the game quits: prints "[setpiece-sync] <unix time> <json>"
## whenever the set pieces' synced properties (and what each peer draws from
## them) change, at most four times a second: compare a host's log with a
## joined client's (the client should reach each host state within a second).
func _watch() -> void:
	var last := ""
	while is_inside_tree():
		if not is_instance_valid(_sp) or not is_instance_valid(_lvl):
			print("[setpiece-sync] stopped: the level was rebuilt")
			return
		var snap := _snapshot()
		var line := JSON.stringify(snap, "", true)
		if line != last:
			print("[setpiece-sync] %.2f %s" % [Time.get_unix_time_from_system(), line])
			last = line
		await get_tree().create_timer(0.25).timeout


func _snapshot() -> Dictionary:
	var out := {}
	var roots: Array[Node] = [_sp]
	for piece in _sp.pieces:  # the pieces live in the level, not under GBSetPieces
		roots.append(piece)
	if _lvl.vault_door != null:
		roots.append(_lvl.vault_door)
	if _lvl.obstacles.has("master_clock"):
		roots.append(_lvl.obstacles.master_clock)
	var stack: Array[Node] = roots.duplicate()
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		for c in n.get_children():
			stack.append(c)
		var sync := n as MultiplayerSynchronizer
		if sync == null or sync.replication_config == null:
			continue
		var owner_node := sync.get_node(sync.root_path)
		var key := str(_lvl.get_path_to(owner_node))
		for prop in sync.replication_config.get_properties():
			out["%s:%s" % [key, prop.get_concatenated_subnames()]] = _plain(owner_node.get_indexed(NodePath(prop.get_concatenated_subnames())))
	# What each peer draws from the synced state.
	var ch := _sp.chandelier
	if ch != null and ch._rig != null:
		out["drawn:chandelier_y"] = snappedf(ch._rig.position.y, 0.5)
		out["drawn:chandelier_solid"] = ch._platform.collision_layer if ch._platform != null else -1
	var fz := _sp.freezer
	if fz != null and fz._door != null:
		out["drawn:freezer_door_solid"] = fz._door.collision_layer
	var po := _sp.polisher
	if po != null and po._puddles != null:
		out["drawn:puddles"] = po._puddles.multimesh.visible_instance_count
	var sb := _sp.bell
	if sb != null:
		var running := 0
		for r in sb._runners:
			if r.visible:
				running += 1
		out["drawn:traders_running"] = running
	var sg := _sp.sign
	if sg != null:
		var fallen_letters := 0
		for l in sg._letters:
			if l != null and l.position.y < 1.0:
				fallen_letters += 1
		out["drawn:sign_letters_down"] = fallen_letters
	return out


static func _plain(v: Variant) -> Variant:
	match typeof(v):
		TYPE_FLOAT:
			return snappedf(v, 0.5)
		TYPE_VECTOR3:
			return "%.0f,%.0f,%.0f" % [v.x, v.y, v.z]
		TYPE_PACKED_VECTOR3_ARRAY:
			return "%d points" % v.size()
		TYPE_PACKED_INT32_ARRAY, TYPE_PACKED_BYTE_ARRAY, TYPE_ARRAY, TYPE_DICTIONARY:
			return str(v)
	return v


# --- Helpers -------------------------------------------------------------------------------------

func _at(p: Vector3) -> Vector3:
	return _lvl.to_global(_lvl._m(p))


func _put(p: Vector3, yaw := NAN) -> void:
	_heist._move_watch.grace_all()
	_me.global_position = _at(p)
	_me.velocity = Vector3.ZERO
	if not is_nan(yaw):
		_me.rotation.y = yaw
	await get_tree().physics_frame
	await get_tree().physics_frame


func _wait(s: float) -> void:
	await get_tree().create_timer(s).timeout


func _log(text: String) -> void:
	print("[setpiece-run] %s (t=%.1f s)" % [text, Time.get_ticks_msec() / 1000.0])


func _had(kind: String) -> bool:
	return kind in _events


func _bag(prefix: String) -> Node3D:
	for b in _lvl.bags:
		if String(b.name).begins_with(prefix) and not b.locked and int(b.carried_by) == 0:
			return b
	return null


# --- The set pieces ---------------------------------------------------------------------------------

func _door() -> String:
	var d := _sp.door
	await _put(Vector3(0, 0, 3.5))  # in the street
	await _wait(1.0)
	d.spin_left = RevolvingDoor.SPIN_TIME
	d._spinner = 999  # a friend sprinted through a moment ago
	var before := _me.global_position
	await _put(Vector3(0, 0, 0.8))  # step into the spinning drum
	_log("stepped into the spinning door at z %.1f" % _me.global_position.z)
	await _wait(1.0)
	var moved := _me.global_position.z - before.z
	_log("flung: now at z %.1f (%.1f m into the hall)" % [_me.global_position.z, -_me.global_position.z])
	if not _had("door_flung") or _me.global_position.z > -0.8:
		return "not flung (z %.2f, events %s)" % [moved, _events]
	d._jam(_id, "two")
	await _wait(0.5)
	_log("jammed: %.1f s left, wings solid %s" % [d.jam_left, d.get_node("WingBody").collision_layer == 1])
	return "" if _had("door_jammed") and d.jam_left > 0.0 else "didn't jam"


func _tubes() -> String:
	var t := _sp.tubes
	var bag := _bag("Bonds")
	if bag == null:
		return "no light loot"
	await _put(TubeNetwork.STATIONS.TLR[0] + Vector3(1.0, 0, 0), -PI / 2.0)
	bag.carried_by = _id
	await _wait(0.2)
	t._use("tube:TLR", _id)
	_log("posted %s at the teller aisle, the dial at %s" % [bag.name, TubeNetwork.ORDER[t.dial]])
	for i in 60:
		await _wait(0.25)
		if not bag.locked:
			break
	var at := _lvl.to_local(bag.global_position)
	_log("it arrived at (%.1f, %.1f, %.1f)" % [at.x, at.y, at.z])
	var csh: Vector3 = _lvl._m(TubeNetwork.STATIONS.CSH[0])
	if bag.locked or Vector2(at.x - csh.x, at.z - csh.z).length() > 1.5:
		return "didn't land in the cash office"
	return "" if _had("tube_sent") else "no tube_sent"


func _polisher() -> String:
	var p := _sp.polisher
	await _put(FloorPolisher.PARK + Vector3(-1.0, 0, 0), -PI / 2.0)
	p._use("polisher", _id)
	var start := _me.global_position
	_log("holding on to the polisher")
	for k in 5:
		await _wait(1.0)
		_me.rotation.y = -PI / 2.0 - k * 0.3  # turning: it follows, late
	var dragged := _me.global_position.distance_to(start)
	_log("dragged %.1f m; %d wet points" % [dragged, p.wet.size()])
	p._use("polisher", _id)
	await _wait(1.5)
	_log("let go: it runs off on its own (%s)" % ("on" if p.on else "off"))
	if dragged < 5.0:
		return "only dragged %.1f m" % dragged
	if p.wet.size() < 5:
		return "no wet trail"
	return "" if _had("polisher_runaway") else "no runaway"


func _conveyor() -> String:
	var c := _sp.conveyor
	var bag := _bag("DayCash")
	if bag == null:
		bag = _bag("Bonds")
	bag.global_position = _at(MailConveyor.FROM + Vector3(-1.0, 0.25, 0))
	await _put(MailConveyor.FROM + Vector3(-2.5, 0, 0))
	_me.crouching = true
	_log("a bag and a crouched rider on the belt")
	await _wait(8.0)
	var b := _lvl.to_local(bag.global_position)
	var me := _lvl.to_local(_me.global_position)
	if _lvl.mirrored:
		b.x = -b.x
		me.x = -me.x
	_log("bag at x %.1f, rider at x %.1f, flap open %s" % [b.x, me.x, c.flap.open])
	_me.crouching = false
	c._use("conveyor_switch", _id)
	await _wait(0.3)
	if b.x > MailConveyor.TO.x:
		return "the bag stayed inside (x %.1f)" % b.x
	if not _had("conveyor_rode"):
		return "the rider didn't ride out (x %.1f)" % me.x
	return "" if _had("conveyor_reversed") and c.dir == MailConveyor.IN else "the switch didn't reverse it"


func _vault() -> String:
	var d := _lvl.vault_door
	var hinge := d.to_global(DoorSwing.hinge(DoorSwing._size_of(d)))
	var spot := hinge + d.inside * 1.6 + (d.to_global(Vector3.ZERO) - hinge).normalized() * 0.6
	_heist._move_watch.grace_all()
	_me.global_position = Vector3(spot.x, d.global_position.y - 1.3, spot.z)
	await _wait(0.5)
	var before := _me.global_position
	d._swing("release", _id)
	await _wait(0.8)
	_log("the vault door swung: shoved %.1f m" % _me.global_position.distance_to(before))
	return "" if _had("door_bonk") and _me.global_position.distance_to(before) > 0.8 else "no bonk"


func _chandelier() -> String:
	var c := _sp.chandelier
	await _put(Vector3(0, 7.4, -11.5), 0.0)
	await _wait(1.0)
	c._use("chandelier_leap", _id)
	_log("leapt onto the chandelier")
	for i in 30:
		await _wait(0.25)
		if c.fallen:
			break
	_log("the chain snapped: %s" % c.fallen)
	await _wait(2.0)
	var loose := 0
	for k in c.crystals:
		if not k.locked:
			loose += 1
	_log("crashed: %d crystals loose; I'm at y %.1f" % [loose, _me.global_position.y])
	if not _had("chandelier_fell"):
		return "it didn't fall"
	return "" if loose == Chandelier.CRYSTALS else "crystals still locked"


func _roulette() -> String:
	var r := _sp.roulette
	await _put(Vector3(25.5, -3.7, -15.5), PI / 2.0)
	r._use("deposit_ledger", _id)
	var best := DepositRoulette.best(r.rolls)
	_log("ledger stars boxes %s" % [best.map(func(i: int) -> int: return i + 1)])
	var junk := -1
	var dye := -1
	for i in r.rolls.size():
		if r.rolls[i].what == "junk" and (junk < 0 or (r.rolls[i].junk == "false teeth" and r.rolls[junk].junk != "false teeth")):
			junk = i
		if dye < 0 and r.rolls[i].what == "dye":
			dye = i
	r.open_box(best[0], _id)
	r.open_box(junk, _id)
	await _wait(0.5)
	var cash = r.cash_bags.get(best[0])
	_log("box %d: $%d cash out: %s; box %d: %s, at %s" % [best[0] + 1, r.rolls[best[0]].value, not cash.locked, junk + 1, r.rolls[junk].junk,
		_lvl.to_global(_lvl._m(DepositRoulette.face(junk)))])
	r.open_box(dye, _id)
	await _wait(0.3)
	_log("box %d was a dye pack: dyed %s, guards see me from %.0fx as far" % [dye + 1, r.is_dyed(_id), _sp.spot_reach(_me)])
	if cash.locked or not r.is_dyed(_id) or _sp.spot_reach(_me) != 2.0:
		return "the boxes didn't pay out as rolled"
	return "" if _events.count("box_opened") == 3 else "box_opened %d times" % _events.count("box_opened")


func _clock() -> String:
	var c: MasterClock = _lvl.obstacles.get("master_clock")
	var at := _lvl.to_local(c.global_position)
	if _lvl.mirrored:
		at.x = -at.x
	await _put(Vector3(at.x, 3.7, at.z + 1.2))
	c._use(_id)
	await _wait(0.3)
	_log("wound: the guards' focus is %.1f" % _lvl.guard_focus())
	return "" if _had("clock_wound") and _lvl.guard_focus() >= MasterClock.WATCH_FOCUS else "no clock"


func _freezer() -> String:
	var f := _sp.freezer
	await _put(Vector3(-20, -3.7, -40), 0.0)
	f._use("freezer_latch", _id)
	await _wait(1.0)
	_log("latched with me inside: shut in %s; door solid %s" % [f.shut_in(_id), f._door.collision_layer == 1])
	var ok := _had("freezer_friend") and f.shut_in(_id)
	f._use("freezer_latch", _id)
	return "" if ok else "not shut in"


func _sign() -> String:
	var s := _sp.sign
	await _put(Vector3(0, 11.1, 1.5), 0.0)
	for i in [4, 5, 6, 7]:
		s._use("sign_%d" % i, _id)
		await _wait(0.4)
	await _wait(1.5)
	var now := RoofSign.reads(s.gone)
	_log("the sign reads \"%s\"" % now)
	return "" if _events.count("sign_edited") == 4 and now == "PROS    US BANK" else "it reads %s" % now


func _gags() -> String:
	var g := _sp.gags
	for i in 6:
		g._use("atm", _id)
	_log("thumped the ATM six times: it paid %d times" % g.atm_paid)
	g._use("piano", _id)
	await _put(Vector3(5, -3.7, (GBGags.STACK_FIXED_Z + GBGags.STACK_SHUT_Z) / 2.0))
	g._use("stacks_crank", _id)
	await _wait(1.5)
	_log("cranked the aisle shut on myself: hidden %s" % g.hidden(_id))
	var hid := g.hidden(_id)
	g._use("stacks_crank", _id)
	var tool: Node3D = _heist.get_tools()[0] if not _heist.get_tools().is_empty() else null
	if tool != null:
		tool.carried_by = _id
		await _put(GBGags.DETECTOR + Vector3(-1.5, 0, 0))
		await _put(GBGags.DETECTOR)
		await _wait(0.3)
		tool.carried_by = 0
	_log("the metal detector beeped: %s" % _had("detector_beep"))
	return "" if hid and _had("atm_thumped") and _had("piano_played") and _had("detector_beep") else "events %s" % [_events]


## #430: stand in a stampede lane on the trading floor, ring the bell from the
## wall (the ringer is in no lane), then step into the rush: bowled over; a
## guard nearby comes to look at the bell; the bell won't ring again at once.
func _bell() -> String:
	var b := _sp.bell
	var g: Node3D = null
	for gd in _lvl.guards:
		if str(gd.name) == "GuardTea":
			g = gd
	if g != null:
		g.global_position = _at(Vector3(-20, SellBell.ONE, -16))  # within earshot, on the floor
	await _put(SellBell.BELL_AT - Vector3(0.8, 1.7, 0), -PI / 2.0)
	b._use("sell_bell", _id)
	_log("rang the SELL! bell: ready again %s" % SellBell.ready_at(b.rang_at, _heist.heist_seconds))
	await _put(Vector3(-19.0, SellBell.ONE, SellBell.LANE_Z[0]))  # into the first lane, ahead of the runner
	await _wait(SellBell.RUSH_TIME + 0.5)
	var punches = _heist.get_punches()
	var bowled := _had("stampede_bowled")
	var looked: bool = g != null and g.is_investigating()
	var again: Dictionary = b.get_interaction("sell_bell", _id)
	_log("bowled over: %s (stumbled %s); %s came to look: %s; the bell again: %s" % [bowled,
		punches.staggered.has(_id) if punches != null else "?", g.name if g != null else "-", looked, again.get("prompt", "")])
	var ok: bool = _had("sell_bell") and bowled and bool(again.get("info_only", false))
	return "" if ok else "events %s, guard looked %s, again %s" % [_events, looked, again]


## Vault routes (#485-#495): pull every lever room's lever in turn (the effect,
## as a hold of E or the set piece's event would), then check each one runs:
## its public banner, the people its errand sends walking off, its window.
func _levers() -> String:
	var levers: Array[GBLever] = []
	for l in get_tree().get_nodes_in_group("gb_levers"):
		if l is GBLever and _lvl.is_ancestor_of(l):
			levers.append(l)
	if levers.is_empty():
		return "no levers"
	var bad: Array[String] = []
	var walkers := {}
	var carried: String = await _carry_levers()
	if carried != "":
		bad.append(carried)
	for l in levers:
		if l.active():
			pass  # already running: carried there
		elif not l.pull(_id):
			bad.append(l.lever_id)
			continue
		for p in _lvl.guards + _lvl.civilians:
			if is_instance_valid(p) and _lvl.errands.on_errand(p) and not walkers.has(p):
				walkers[p] = p.global_position
		_log("%s pulled: running %s, %d s" % [l.lever_id, l.active(), int(l.seconds_left())])
	_log("banner: %s" % " | ".join(_lvl.banner_lines(_id)))
	await _wait(4.0)
	var moved := 0
	for p: Node3D in walkers:
		var d: float = p.global_position.distance_to(walkers[p])
		if d > 0.5:
			moved += 1
		_log("%s on an errand (%s): moved %.1f m" % [p.name, _lvl.errands.errand_of(p), d])
	var we := get_tree().current_scene.get_node_or_null("WorldEnvironment") as WorldEnvironment if get_tree().current_scene != null else null
	var jammed := _lvl.cameras.filter(func(c: Node) -> bool: return c.is_jammed()).size()
	var laser = _lvl.get_node_or_null("CartHatchLaser")
	_log("cameras jammed %d/%d, cart hatch laser lit %s, ambient light %s, hazards %d" % [jammed, _lvl.cameras.size(),
		laser.lit() if laser != null else "-", "%.2f" % we.environment.ambient_light_energy if we != null else "-", _sp.hazards().size()])
	_log("%d/%d levers pulled, %d people on errands, %d walking" % [levers.size() - bad.size(), levers.size(), walkers.size(), moved])
	var pulled := _events.count("lever_pulled")
	return "" if bad.is_empty() and pulled == levers.size() and moved > 0 else "refused %s, %d pulled, %d walking" % [bad, pulled, moved]


## The two carried levers, the way a player works them: the decaf (the order
## swapped at the cafe's board in its window, the tray carried up to the
## control room's desk) and the donuts (the box carried to the break room's
## table). "" if both run, else what went wrong.
func _carry_levers() -> String:
	var decaf := _lvl.get_node_or_null("CafDecaf") as GBLever
	var donuts := _lvl.get_node_or_null("GbrDonuts") as GBLever
	if decaf == null or donuts == null:
		return "no decaf or donuts"
	_lvl.clock.elapsed = maxf(_lvl.clock.elapsed, 250.0)  # the control room's order is up (240-300)
	await _put(Vector3(-22.0, 0, -4.8))
	var swap: Dictionary = decaf.get_interaction("caf_order", _id)
	decaf._use("caf_order", _id)
	var tray: Node3D = decaf.get("tray")
	_log("the order board: \"%s\"; swapped %s; the tray pickable %s" % [swap.get("prompt", ""), decaf.get("swapped"), tray.is_pickable()])
	tray.carried_by = _id
	await _put(Vector3(24.5, 3.7, -18.4))
	var desk: Dictionary = decaf.get_interaction("caf_desk", _id)
	decaf._use("caf_desk", _id)
	_log("the monitor desk: \"%s\"; dozing %s; cameras watched %s" % [desk.get("prompt", ""), decaf.active(), _lvl.cameras_watched()])
	var box: Node3D = donuts.get("box")
	box.carried_by = _id
	await _put(Vector3(17.5, 3.7, -43.2))
	var table: Dictionary = donuts.get_interaction("gbr_table", _id)
	donuts._use("gbr_table", _id)
	_log("the break room table: \"%s\"; donut time %s" % [table.get("prompt", ""), donuts.active()])
	if not decaf.active() or _lvl.cameras_watched() or not donuts.active():
		return "carried: decaf %s, donuts %s" % [decaf.active(), donuts.active()]
	return ""
