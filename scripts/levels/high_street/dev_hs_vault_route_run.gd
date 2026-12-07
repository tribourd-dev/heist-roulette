class_name HSDevVaultRouteRun
extends RefCounted
## --dev-vault-route-run[=ROUTE] --level=high_street (#610): plays High Street's
## three vault routes (The Customer, The Night Shift, The Fire Drill) step by
## step on the running host, as the Grand Bank's run does (dev_vault_route_run.gd
## hands High Street to this). For each route: Play again on the same layout,
## lock it on the van's board, start, then drive every step (DRIVE, by step id)
## and wait up to STEP_WAIT s for the tracker (GBRouteTracker) to mark it.
## Prints "[vault-route] seed S route R step K <id> ok|FAIL <why>" and ends
## "[dev-vault-route] done: N/M routes completable (layout S)".
##
## Real interactions as the host (request_interact, held tools, the keyholders'
## trust and their walk-and-open in real time, the drill's heat, the charge's
## burn, the news van's drive). The walking between is a teleport. Assisted,
## and said so: the manager kept beside the crew down the stairs (a teleport
## would lose him), the bank clock wound on to tonight's window, bags secured
## for the getaway, van tools put in hand. The guards and the civilians stand
## still (restored after), the cameras are off and the host is `dev_unseen`:
## the run checks the routes, not the stealth. A step whose gate or door didn't
## open fails there (`_fail`), never walked through; an alarm on a quiet route
## fails the route.

const STEP_WAIT := 25.0
## How long the news van may take to drive up and park.
const VAN_WAIT := 60.0
const B1 := -3.7
const B2 := -7.4

## The step ids `_drive` has a driver for (test_high_street_routes.gd holds
## every route on every seed to it; an "escaped" step is driven by its kind).
const DRIVEN: Array[String] = ["cu_front", "cu_rota", "cu_teller", "cu_badge", "cu_viewing", "cu_code",
	"cu_console", "cu_manager", "cu_cage", "ns_hatch", "ns_boards", "ns_tunnel", "ns_drill", "ns_cutters_drf",
	"ns_cutters_van", "ns_hoist", "ns_out", "fd_gate", "fd_alarm", "fd_jam", "fd_timelock", "fd_door", "fd_cage",
	"fd_news"]
## The mine under the vault (#830, plan space): where the driller stands on the
## crate platform, and where the host stands on the vault's floor beside the hole.
const PLATFORM_TOP := Vector3(-11.0, -11.1 + HSMineBreach.PLATFORM_H, -29.0)
const BESIDE_HOLE := Vector3(-13.0, B2, -29.0)
## Down the mine (plan space, the inclines' ramps stepped round): the workings, the crawl, the
## landing gallery between the inclines, the drift by the footing, the chamber under the vault.
const MINE_WAY: Array[Vector3] = [Vector3(-25.5, -3.7, -30.0), Vector3(-22.0, -3.7, -36.0), Vector3(-9.0, B2, -36.0),
	Vector3(1.5, -11.1, -35.5), Vector3(0.5, -11.1, -29.5), Vector3(-8.0, -11.1, -29.0)]
## How long the coal hoist may take to come up (s).
const HOIST_WAIT := 30.0

## The café's back (#823, plan space): where the host stands in the freezer to
## lift the boxes and heave the hatch, where the boxes go down in the kitchen's
## back passage, the ladder's foot in the wine cellar, and where the rack goes.
const FREEZER_STAND := Vector3(-23.5, 0, -23.5)
const KITCHEN_DROPS: Array[Vector3] = [Vector3(-27.5, 0, -23.0), Vector3(-28.4, 0, -23.8), Vector3(-27.3, 0, -24.7),
	Vector3(-28.8, 0, -25.2), Vector3(-29.6, 0, -22.6)]
const LADDER_FOOT := Vector3(-23.5, -3.7, -24.4)
const CELLAR_DROPS: Array[Vector3] = [Vector3(-26.5, -3.7, -22.2), Vector3(-25.0, -3.7, -22.6), Vector3(-27.6, -3.7, -21.6)]

## Every route, unmasked? (The Customer stays a customer until the vault.)
const UNMASKED := {"customer": true}
## Routes that must end with no alarm (The Fire Drill is loud).
const QUIET := ["customer", "night_shift"]

## This step's failure, set by a driver ("" = none) and its assisted notes.
static var _fail := ""
static var _assists: PackedStringArray = []
## The timed crew run (#624, dev_hs_crew_run.gd) walks instead of teleporting:
## `walker.call(at)` takes the host there at a player's speed, `companion` (a
## keyholder) walking along beside; and it waits for the time lock's window
## rather than winding the clock (`timed`).
static var walker := Callable()
## The timed crew run's wait (#621): one careful tick of waiting about.
static var lurker := Callable()
static var companion: Node3D = null
static var timed := false


static func run(r: Node) -> void:
	var h: Node = r._heist
	var routes: Array[Dictionary] = (h.level as HighStreetLevel).vault_routes()
	var which: Array[int] = [0, 1, 2]
	if r._which > 0:
		which = [r._which - 1]
	var ok := 0
	for i in which:
		if await _play(r, i, routes[i]):
			ok += 1
	print("[dev-vault-route] done: %d/%d routes completable (layout %d)" % [ok, which.size(), (h.level as Level).built_seed])


static func _play(r: Node, index: int, route: Dictionary) -> bool:
	var h: Node = r._heist
	h.restart_heist()
	await _frames(r, 10)
	var board: RouteBoard = h.get_node("RouteBoard")
	board.chosen = -1
	board.lock(index)
	h.start_heist()
	await _frames(r, 5)
	var lvl: HighStreetLevel = h.level
	var parked: Dictionary = {}  # node -> its process mode, given back after
	for n: Node in h._guards + lvl.civilians:
		if is_instance_valid(n):
			parked[n] = n.process_mode
			n.process_mode = Node.PROCESS_MODE_DISABLED
	h.cameras_on = false
	r._p = h.get_player(1)
	r._p.set_meta("dev_unseen", true)
	h.unmasked_ids = PackedInt32Array([1]) if UNMASKED.get(route.id, false) else PackedInt32Array()
	var tracker := lvl.route_tracker
	tracker.check()
	print("[vault-route] seed %d route %d %s: %d steps" % [lvl.built_seed, index + 1, route.id, route.steps.size()])
	var all_ok := true
	for k in route.steps.size():
		var step: Dictionary = route.steps[k]
		var head := "[vault-route] seed %d route %d step %d %s" % [lvl.built_seed, index + 1, k + 1, step.id]
		if k in tracker.done or k in tracker.skipped:
			print("%s %s (already)" % [head, "ok" if k in tracker.done else "FAIL skipped"])
			all_ok = all_ok and k in tracker.done
			continue
		_fail = ""
		_assists = PackedStringArray()
		var how: String = await _drive(r, lvl, step)
		if how != "":
			_assists.append(how)
		how = "; ".join(_assists)
		if _fail != "":
			print("%s FAIL %s" % [head, _fail])
			all_ok = false
			continue
		var t := 0.0
		while t < STEP_WAIT and not (k in tracker.done or k in tracker.skipped):
			tracker.check()
			await _frames(r, 6)
			t += 6.0 / Engine.physics_ticks_per_second
		if k in tracker.done:
			print("%s ok%s" % [head, "" if how == "" else " (%s)" % how])
		elif k in tracker.skipped:
			print("%s FAIL skipped (the layer was passed first)" % head)
			all_ok = false
		else:
			print("%s FAIL not done after %d s (%s)" % [head, int(STEP_WAIT), how if how != "" else step.done.kind])
			all_ok = false
	if h.alarm_rang and route.id in QUIET:
		print("[vault-route] seed %d route %d %s FAIL the alarm rang on a quiet route" % [lvl.built_seed, index + 1, route.id])
		all_ok = false
	if h.carried_item(1) != null:
		h.drop_item_of(1)
	r._p.remove_meta("dev_unseen")
	for n: Node in parked:
		if is_instance_valid(n):
			n.process_mode = parked[n]
	return all_ok


static func _frames(r: Node, n: int) -> void:
	for i in n:
		await r.get_tree().physics_frame


static func _wait(r: Node, seconds: float) -> void:
	await _frames(r, maxi(1, int(seconds * Engine.physics_ticks_per_second)))


## The host's player to a world point (feet), standing still.
static func _go(r: Node, at: Vector3) -> void:
	if walker.is_valid():
		await walker.call(at)
		return
	r._p.global_position = at + Vector3(0, 0.15, 0)
	if r._p is CharacterBody3D:
		(r._p as CharacterBody3D).velocity = Vector3.ZERO
	r._heist._move_watch.grace_all()  # a dev teleport isn't a cheat (#255)
	await _frames(r, 3)


## Stand in room `code` (its centre on its storey).
static func _room(r: Node, lvl: HighStreetLevel, code: String) -> void:
	var c := HSRoomRoles.centre(code)
	await _go(r, lvl.to_global(lvl._m(c)))


## Stand by obstacle `id` (feet `drop` m under its centre, `off` m out) and use it.
static func _use(r: Node, lvl: HighStreetLevel, id: String, off := Vector3(0, 0, 1.0), drop := 0.5) -> void:
	var o: Node3D = lvl.obstacles[id]
	await _go(r, o.global_position + Vector3(_sx(lvl) * off.x, -drop, off.z))
	o.request_interact(id)
	await _frames(r, 2)


## Hold van tool `tool_id` (the rack's, put in the host's hand: assisted, no
## trip to the van). False, and the step failed, if there's none.
static func _hold(r: Node, tool_id: String) -> bool:
	var h: Node = r._heist
	if h.carried_item(1) != null:
		h.drop_item_of(1)
	for t in h.get_tools():
		if t.tool_id == tool_id and not t.has_meta("site_tool") and t.carried_by == 0:
			if walker.is_valid():  # the timed run: there and back to the van's rack for it
				var back: Vector3 = r._p.global_position
				await _go(r, t.global_position + Vector3(0, -1.0, 0.8))
				t.carried_by = 1
				h.heist_event.emit("tool_picked", {"by": 1, "tool": tool_id})
				await _go(r, back)
				return true
			t.carried_by = 1
			h.heist_event.emit("tool_picked", {"by": 1, "tool": tool_id})
			_assists.append("assisted: the %s put in hand" % tool_id)
			return true
	_fail = "no %s on the van's rack" % tool_id
	return false


## #830: fetch van tool `tool_id` for real: over to the van's rack, picked up
## through the heist like any carryable, and back to where the host stood
## (the walk both ways a teleport). Falls back to `_hold` (said so) if the
## pick-up is refused.
static func _fetch(r: Node, tool_id: String) -> bool:
	var h: Node = r._heist
	for t in h.get_tools():
		if t.tool_id == tool_id and not t.has_meta("site_tool") and t.carried_by == 0:
			var back: Vector3 = r._p.global_position
			await _go(r, t.global_position + Vector3(0, -1.0, 0.8))
			var ok := await _take(r, t)
			await _go(r, back)
			if ok:
				_assists.append("the walk to the van for the %s teleported" % tool_id)
				return true
			break
	return await _hold(r, tool_id)


## Pick up `t` (a tool or bag in reach) through the heist's own interaction; true if it's in hand.
static func _take(r: Node, t: Node3D) -> bool:
	var h: Node = r._heist
	if h.carried_item(1) != null:
		h.drop_item_of(1)
	h.request_interact("item:" + t.name)
	await _frames(r, 2)
	return int(t.get("carried_by")) == 1


## Into room `code` past a gate or door, only if `open` (else the step fails).
static func _through(r: Node, lvl: HighStreetLevel, code: String, open: bool, what: String) -> void:
	if not open:
		_fail = "%s didn't open" % what
		return
	await _room(r, lvl, code)


## Plan point `p` (unmirrored) as a world point on `lvl`.
static func _at(lvl: Level, p: Vector3) -> Vector3:
	return lvl.to_global(lvl._m(p))


## Pick `it` up (standing at plan `stand`), carry it to plan `drop` and put it
## down there (#823: the freezer's boxes, the cellar's rack). Real pick-up and
## drop through the heist; the walk between is `_go`'s.
static func _shift(r: Node, lvl: HighStreetLevel, it: Node3D, stand: Vector3, drop: Vector3) -> void:
	var h: Node = r._heist
	if h.carried_item(1) != null:
		h.drop_item_of(1)
	await _go(r, _at(lvl, stand))
	h.request_interact("item:" + it.name)
	await _frames(r, 2)
	if int(it.get("carried_by")) != 1:
		_fail = "couldn't pick up %s" % it.name
		return
	await _go(r, _at(lvl, drop))
	h.drop_item_of(1, _at(lvl, drop))
	await _frames(r, 6)


## +1, or -1 on a mirrored layout (x offsets).
static func _sx(lvl: Level) -> float:
	return -1.0 if lvl.mirrored else 1.0


static func _keyholder(lvl: HighStreetLevel, n: String) -> Teller:
	for c in lvl.get_children():
		if str(c.name) == n:
			return c
	return null


## Drill `target` (held drill, from where the player stands) until `done`.
static func _drill(r: Node, target: Node3D, id: String, done: Callable) -> void:
	var t0 := Time.get_ticks_msec()
	while not done.call() and Time.get_ticks_msec() - t0 < 120000:
		target.request_action_start("drill:" + id, 0)
		await _wait(r, 2.0)
		target.request_action_end()
		await _wait(r, 0.6)


## Turn the vault door's wheel alone until it swings.
static func _wheel(r: Node, lvl: HighStreetLevel) -> void:
	var door: GBVaultDoor = lvl.obstacles["vault_door"]
	await _go(r, lvl.to_global(lvl._m(Vector3(HSLayers.WHEELS[0].x + 0.6, B2, HSLayers.WHEELS[0].z))))
	var t0 := Time.get_ticks_msec()
	lvl.obstacles["vault_wheel_w"].request_action_start("wheel:vault_wheel_w", 0)
	while not door.open and Time.get_ticks_msec() - t0 < 20000:
		await _frames(r, 1)
	lvl.obstacles["vault_wheel_w"].request_action_end()


## A keyholder who trusts the crew (Teller.trusts) asked along, and kept beside
## the host at `lock` until she's opened it (`walk_with`: the run moves her
## with the host, as a teleport would lose her).
static func _trusted_open(r: Node, lvl: HighStreetLevel, who: String, lock: Node3D, done: Callable, walk_with: bool) -> String:
	var t := _keyholder(lvl, who)
	await _go(r, t.global_position + Vector3(0, 0, 1.2))
	t.request_interact(t.interact_id)
	await _frames(r, 2)
	if t.escorted_by != 1:
		_fail = "%s didn't come along" % who
		return ""
	var stand := lock.global_position + Vector3(_sx(lvl) * 0.8, -1.0, 0.9)
	if walk_with and walker.is_valid():
		companion = t  # the timed run: he walks down beside the crew
		await _go(r, stand)
		companion = null
	elif walk_with:
		# Floors apart: the host and the keyholder moved down together (a
		# teleport alone is past her trail and she'd let go).
		r._p.global_position = stand + Vector3(0, 0.15, 0)
		t.global_position = stand + Vector3(_sx(lvl) * 0.9, 0, 0)
		t._trail = [stand]
		r._heist._move_watch.grace_all()
	elif walker.is_valid():
		await _go(r, stand)  # the timed run: on the navmesh; she follows, on her own feet
	else:
		await _walk(r, stand)  # she follows, on her own feet
	var t0 := Time.get_ticks_msec()
	while not done.call() and Time.get_ticks_msec() - t0 < 20000:
		await _frames(r, 1)
	if not done.call():
		_fail = "%s didn't open it" % who
		print("[vault-route] %s didn't open it: %.1f m from the lock, the host %.1f m, escorted_by=%d opening=%.2f" % [who,
			t.global_position.distance_to(lock.global_position), r._p.global_position.distance_to(lock.global_position),
			t.escorted_by, t.opening])
	t.request_action_end()
	return "assisted: walked him down the stairs" if walk_with and not walker.is_valid() else ""


## Walk the host's player to `to` (same floor) at a walk, a step a physics frame.
static func _walk(r: Node, to: Vector3) -> void:
	var from: Vector3 = r._p.global_position
	var n := maxi(1, int(from.distance_to(to) / (3.5 / Engine.physics_ticks_per_second)))
	for i in range(1, n + 1):
		r._p.global_position = from.lerp(to + Vector3(0, 0.15, 0), float(i) / n)
		if r._p is CharacterBody3D:
			(r._p as CharacterBody3D).velocity = Vector3.ZERO
		await _frames(r, 1)
	r._heist._move_watch.grace_all()


## Drive one step (by its id); returns "" for real interactions or what was assisted.
static func _drive(r: Node, lvl: HighStreetLevel, step: Dictionary) -> String:
	var h: Node = r._heist
	var o: Dictionary = lvl.obstacles
	match str(step.id):
		"cu_front":
			await _room(r, lvl, "HAL")
		"cu_rota":
			await _use(r, lvl, "staff_rota", Vector3(0, 0, 1.0), 0.4)
		"cu_teller":
			var gate: Node3D = o.teller_gate
			return await _trusted_open(r, lvl, "HeadTeller", gate, func() -> bool: return gate.open, false)
		"cu_badge":
			await _room(r, lvl, "TLR")
			await _room(r, lvl, "COR")
			await _use(r, lvl, "badge_hook", Vector3(1.0, 0, 0), 1.2)
		"cu_viewing":
			await _room(r, lvl, "HAL")
			await _use(r, lvl, "deposit_desk", Vector3(0, 0, 1.2))
			await _frames(r, 30)
			if not o.day_gate.open:  # #827: the step is the gate opening; the crew goes down later, with the manager
				_fail = "the day gate (the viewing) didn't open"
		"cu_code":
			await _room(r, lvl, "COR")
			await _use(r, lvl, "safe_book")
		"cu_console":
			await _use(r, lvl, "security_console", Vector3(0, 0, 1.2), 0.6)
		"cu_manager":
			var door: GBVaultDoor = o.vault_door
			var how := await _trusted_open(r, lvl, "BranchManager", o.vault_dial, func() -> bool: return door.unlocked, true)
			if _fail != "":
				return how
			h.unmasked_ids = PackedInt32Array()  # in the vault: masks on, for good
			await _wheel(r, lvl)
			if not door.open:
				_fail = "the vault door's wheel didn't swing it"
			elif lvl.keyring.has_key("cage_key"):  # #827: the key came from the counting room on the way down
				await _use(r, lvl, "bullion_cage", Vector3(1.0, 0, 0), 1.2)
			return how
		"cu_cage":
			# #827: the counting room's key on the way to the viewing; the cage itself once the vault is open.
			await _use(r, lvl, "cage_key_hook")
			if o.vault_door.open:
				await _use(r, lvl, "bullion_cage", Vector3(1.0, 0, 0), 1.2)
		"ns_hatch":
			# The freezer: every box off the hatch by hand (top one first), then heave it open and climb down.
			var hatch: HSFreezerHatch = o[HSCafeBack.HATCH_ID]
			await _room(r, lvl, "CAK")
			var boxes: Array = hatch.boxes.duplicate()
			boxes.reverse()
			for i in boxes.size():
				await _shift(r, lvl, boxes[i], FREEZER_STAND, KITCHEN_DROPS[i % KITCHEN_DROPS.size()])
				if _fail != "":
					return ""
			await _go(r, _at(lvl, FREEZER_STAND))
			if hatch.blocked() > 0:
				_fail = "%d thing(s) still on the freezer's hatch" % hatch.blocked()
				return ""
			hatch.request_interact(HSCafeBack.HATCH_ID)
			await _frames(r, 3)
			if not hatch.open:
				_fail = "the freezer's hatch didn't open"
				return ""
			await _go(r, _at(lvl, LADDER_FOOT))  # down the ladder: the climb is a teleport
			await _room(r, lvl, "CEL")
			return "the climb down the ladder teleported"
		"ns_boards":
			# The cellar: the rack off the boarded doorway, the boards off, into the workings.
			var boards: HSCellarBoards = o[HSCafeBack.BOARDS_ID]
			var stand := Vector3(HSCafeBack.BOARDS_AT.x, B1, -24.4)
			if not boards.open:
				for i in boards.movables.size():
					var it: Node3D = boards.movables[i]
					var p := lvl.to_local(it.global_position)
					if HSCafeBack.BOARDS_FRONT.has_point(Vector2(-p.x if lvl.mirrored else p.x, p.z)):
						await _shift(r, lvl, it, stand, CELLAR_DROPS[i % CELLAR_DROPS.size()])
						if _fail != "":
							return ""
				await _go(r, _at(lvl, stand))
				if boards.get_interaction(HSCafeBack.BOARDS_ID, 1).is_empty():
					_fail = "the boards offer nothing (%d thing(s) in front)" % boards.blocked()
					return ""
				boards.request_interact(HSCafeBack.BOARDS_ID)
				await _frames(r, 3)
			await _through(r, lvl, "MIN", boards.open, "the cellar's boarded doorway")
		"ns_tunnel":
			# The van's drill comes along (a pocket down the ladder), through the crawl and down the inclines.
			if not await _fetch(r, "drill"):
				return ""
			for p: Vector3 in MINE_WAY:
				await _go(r, _at(lvl, p))
			if h.carried_item(1) == null or str(h.carried_item(1).get("tool_id")) != "drill":
				_fail = "the drill didn't come along"
		"ns_drill":
			var plug: HSVaultFloor = o[HSVaultFloor.ID]
			var held = h.carried_item(1)
			if held == null or str(held.get("tool_id")) != "drill":
				if not await _hold(r, "drill"):
					return ""
			await _go(r, _at(lvl, PLATFORM_TOP))
			if not plug.in_reach(r._p.global_position):
				_fail = "the platform's top isn't under the mark (%s)" % r._p.global_position
				return ""
			var t0 := Time.get_ticks_msec()
			await _drill(r, plug, HSVaultFloor.ID, func() -> bool: return plug.open)
			print("[vault-route] the vault floor took %.1f s of drilling bursts; rumble %.2f" % [
				(Time.get_ticks_msec() - t0) / 1000.0, plug.rumble])
			if not plug.open:
				_fail = "the vault's floor didn't go through"
				return ""
			if not plug.ladder.box.has_volume():
				_fail = "no rope ladder up through the hole"
				return ""
			await _go(r, _at(lvl, BESIDE_HOLE))  # up the rope ladder: the climb is a teleport
			await _through(r, lvl, "VLT", plug.open, "the hole in the vault's floor")
			return "the climb up the rope ladder teleported"
		"ns_cutters_drf":
			var got := false
			for t in lvl.site_tools:
				if is_instance_valid(t) and str(t.name) == "SiteCutters":
					await _go(r, t.global_position + Vector3(0, -0.2, -0.8))  # on the drift's side, clear of the footing
					got = await _take(r, t)
			if not got:
				_fail = "no bolt cutters picked up in the old drift"
				return ""
			await _use(r, lvl, "bullion_cage", Vector3(1.0, 0, 0), 1.2)
		"ns_cutters_van":
			if not await _hold(r, "bolt_cutters"):
				return ""
			await _use(r, lvl, "bullion_cage", Vector3(1.0, 0, 0), 1.2)
		"ns_hoist":
			return await _hoist_a_bag(r, lvl)
		"ns_out":
			return await _bag_out_of_the_yard(r, lvl)
		"fd_gate":
			var gate: RollUpDoor = o.yard_gate
			if not await _hold(r, "thermal_charge"):
				return ""
			await _go(r, gate.global_position + Vector3(0, -1.2, -1.0))
			gate.request_interact("yard_gate")
			var t0 := Time.get_ticks_msec()
			while not gate.open and Time.get_ticks_msec() - t0 < 15000:
				await _frames(r, 1)
			# #847: then in over the dock: its door opens to force only (HSDoors), loud.
			var dock: GBDoor = lvl.obstacles.get("hs_dock_door")
			if dock != null and not dock.open:
				await _go(r, dock.global_position - (dock.inside as Vector3) * 0.9 + Vector3(0, -1.2, 0))
				dock.request_interact("hs_dock_door")
				print("[vault-route] the dock door: %s" % (dock.how if dock.open else "still shut"))
		"fd_alarm":
			await _go(r, lvl.fire_alarm.spot() + Vector3(0, -1.4, 0.8))
			lvl.fire_alarm.request_interact("fire_alarm")
		"fd_jam":
			if not await _hold(r, "jammer"):
				return ""
			var gate: Node3D = o.day_gate
			await _go(r, gate.global_position - (gate.get("inside") as Vector3) + Vector3(0, -1.2, 0))
			gate.request_interact("day_gate")
			await _frames(r, 10)
			await _through(r, lvl, "VLB", gate.open, "the day gate (jammed)")
		"fd_timelock":
			if not await _hold(r, "drill"):
				return ""
			var gate: TimeLockGate = o.timelock_gate
			await _go(r, gate.global_position - (gate.get("inside") as Vector3) + Vector3(0, -1.2, 0))
			await _drill(r, gate, "timelock_gate", func() -> bool: return gate.open)
			await _through(r, lvl, "GTH", gate.open, "the time-lock gate (drilled)")
		"fd_door":
			if not await _hold(r, "drill"):
				return ""
			var tl: Node3D = o.vault_thermal
			var door: GBVaultDoor = o.vault_door
			await _go(r, tl.global_position + Vector3(_sx(lvl) * 0.8, -1.2, 0))
			await _drill(r, tl, "vault_thermal", func() -> bool: return door.unlocked)
			await _wheel(r, lvl)
			await _through(r, lvl, "VLT", door.open, "the vault door (drilled)")
		"fd_cage":
			if not await _hold(r, "bolt_cutters"):
				return ""
			await _use(r, lvl, "bullion_cage", Vector3(1.0, 0, 0), 1.2)
		"fd_news":
			var van := lvl.news_van
			var t0 := Time.get_ticks_msec()
			while van.stage != HSNewsVan.Stage.PARKED and Time.get_ticks_msec() - t0 < VAN_WAIT * 1000.0:
				await _frames(r, 1)
			var bag: Node3D = lvl.find_child("VaultCash2", true, false)
			if h.carried_item(1) != null:
				h.drop_item_of(1)
			await _go(r, bag.global_position + Vector3(_sx(lvl) * 0.6, -0.15, 0))
			h.request_interact("item:" + bag.name)
			await _frames(r, 2)
			await _go(r, van.global_position + Vector3(0, -HSNewsVan.SIZE.y / 2.0, -HSNewsVan.SIZE.z / 2.0 - 0.8))
			van.request_interact("news_van")
		_:
			if str(step.done.kind) == "escaped":
				return await _escape(r)
			return "no driver for %s" % step.id
	return ""


## Out: a bag secured if nothing is yet (assisted), then the van radio.
static func _escape(r: Node) -> String:
	var h: Node = r._heist
	var how := ""
	if h.carried_item(1) != null:
		h.drop_item_of(1)
	if not h.haul_ok():
		for b in h.get_bags():
			if h.haul_ok():
				break
			if is_instance_valid(b) and not b.secured and not b.get("locked") and not b.has_meta("bonus"):
				h._secure(b)
		how = "assisted: bags secured"
	await _go(r, Vector3(1.2, -0.05, DispatchVan.REAR_Z + 4.93))  # by the van radio (heist.gd VAN_RADIO)
	h.request_interact("van_radio")
	return how


## The Night Shift's loot out (#830): a cash bag from the vault dropped down the
## hole (it must land on the crate platform below), picked up again, carried
## back up the inclines and the crawl to the workings and put in the old coal
## shaft's hoist, which is sent up to the bin yard. Real pick-ups, drops and
## panel presses; the walking is a teleport.
static func _hoist_a_bag(r: Node, lvl: HighStreetLevel) -> String:
	var h: Node = r._heist
	var plug: HSVaultFloor = lvl.obstacles[HSVaultFloor.ID]
	var bag: Node3D = null
	var best := INF
	for b in h.get_bags():
		if not is_instance_valid(b) or b.secured or b.get("locked") or b.get("bonus") or b.get("kind") == "gold":
			continue
		var p := lvl.to_local((b as Node3D).global_position)
		if HSRooms.room_at(-2, -p.x if lvl.mirrored else p.x, p.z) != "VLT":
			continue
		var d := (b as Node3D).global_position.distance_to(plug.top_point())
		if d < best:
			best = d
			bag = b
	if bag == null:
		_fail = "no cash in the vault to take"
		return ""
	if h.carried_item(1) != null:
		h.drop_item_of(1)  # the drill (or the cutters) stays in the vault
	await _go(r, bag.global_position + Vector3(_sx(lvl) * 0.6, -0.15, 0))
	h.request_interact("item:" + bag.name)
	await _frames(r, 2)
	if int(bag.get("carried_by")) != 1:
		_fail = "couldn't pick up %s" % bag.name
		return ""
	await _go(r, _at(lvl, BESIDE_HOLE))
	h.drop_item_of(1, plug.top_point() + Vector3(0, 0.3, 0))  # let go over the hole
	await _frames(r, 10)
	var landed := lvl.to_local(bag.global_position).y
	print("[vault-route] %s dropped down the hole: landed at y %.2f (the platform's top is %.2f)" % [bag.name, landed,
		-11.1 + HSMineBreach.PLATFORM_H])
	if landed > B2 - 1.0:
		_fail = "the bag didn't go down the hole (y %.2f)" % landed
		return ""
	await _go(r, _at(lvl, PLATFORM_TOP))  # down the rope ladder: a teleport
	await _go(r, bag.global_position + Vector3(_sx(lvl) * 0.5, -0.25, 0))
	h.request_interact("item:" + bag.name)
	await _frames(r, 2)
	if int(bag.get("carried_by")) != 1:
		_fail = "couldn't pick %s up off the platform" % bag.name
		return ""
	for i in range(MINE_WAY.size() - 1, -1, -1):
		await _go(r, _at(lvl, MINE_WAY[i]))  # back up the mine with it (crouched through the crawl)
	var panel: Node3D = lvl.obstacles[HSMineBreach.HOIST_ID + "_0"]
	var hoist: LootLift = lvl.coal_hoist
	await _use(r, lvl, HSMineBreach.HOIST_ID + "_0", Vector3(-0.6, 0, 0.9), 1.1)
	await _wait(r, 1.0)
	if not str(bag.name) in hoist.inside:
		_fail = "the bag didn't go in the coal hoist (carried_by %d)" % int(bag.get("carried_by"))
		return ""
	panel.request_interact(HSMineBreach.HOIST_ID + "_0")
	await _wait(r, 1.0)
	if not hoist.moving and hoist.at_stop() != 1:
		_fail = "the coal hoist didn't go"
	r.set_meta("hs_hoisted_bag", bag)
	return "the walks up and down the mine teleported"


## Up the freezer's ladder, out to the bin yard: the bag off the hoist when it
## comes up, carried round the back lane to the van (secured there), then away.
static func _bag_out_of_the_yard(r: Node, lvl: HighStreetLevel) -> String:
	var h: Node = r._heist
	var hoist: LootLift = lvl.coal_hoist
	var bag: Node3D = r.get_meta("hs_hoisted_bag", null)
	r.remove_meta("hs_hoisted_bag")
	await _room(r, lvl, "BIN")
	var t0 := Time.get_ticks_msec()
	while (hoist.moving or hoist.at_stop() != 1) and Time.get_ticks_msec() - t0 < HOIST_WAIT * 1000.0:
		await _frames(r, 6)
	if bag == null or hoist.at_stop() != 1:
		_fail = "the coal hoist never came up to the bin yard"
		return ""
	if bag.get("locked"):
		_fail = "the bag is still locked in the hoist"
		return ""
	await _go(r, bag.global_position + Vector3(_sx(lvl) * 0.6, -0.2, 0))
	h.request_interact("item:" + bag.name)
	await _frames(r, 2)
	if int(bag.get("carried_by")) != 1:
		_fail = "couldn't take %s off the hoist" % bag.name
		return ""
	await _go(r, Vector3(1.2, -0.05, DispatchVan.REAR_Z + 4.93))  # round the back lane to the van
	await _frames(r, 10)
	print("[vault-route] %s off the coal hoist: secured=%s" % [bag.name, bag.get("secured")])
	if not bag.get("secured"):
		_fail = "the hoisted bag wasn't secured at the van"
		return ""
	var how := await _escape(r)
	return "the walk to the van teleported" + ("" if how == "" else "; " + how)
