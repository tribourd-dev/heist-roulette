extends Node
## --dev-grand-run[=CREW] --level=high_street (#624): a timed run of the High
## Street Branch by a crew of CREW (default 3: the host plus bots), to measure
## how long a run takes, grab-and-go and greedy. It plays each of tonight's
## three vault routes in turn (Play again on the same layout between them), or
## only route `route` (1-3, --dev-vault-route-run=N alongside):
##
## 1. The route: the host drives every step through its real interactables
##    (dev_hs_vault_route_run.gd's drivers, #610), walking between them on the
##    navmesh at Player.WALK_SPEED (The Night Shift crept, CROUCH_SPEED; never
##    a teleport; a keyholder walks down with him), fetches each van tool from
##    the rack and back, and waits for the time lock's window in heist time.
##    The bots come along.
## 2. The loot: everyone fetches at once, a piece each per trip, vault cash
##    first, then the cage's gold (at its crawl, GoldBar.CARRY_SPEED), then the
##    deposit boxes (all twelve picked, PICK_TIME each, the cash carried): walk to it,
##    pick it up, carry it to the van's green zone on the navmesh at carry
##    speed (heist.carry_speed), walk back. "Line met" is when the take passes
##    the score line: grab-and-go leaves then (its time adds the slowest
##    member's walk back to the van). Greedy goes on until nothing's left.
## 3. The van: everyone in, the radio, away.
##
## The guards walk their rounds (#621): every walk goes through DevCarefulCrew
## (the Grand Bank run's careful crew: cover, back-offs, coins, takedowns), and
## so do a deposit box's pick and the time lock's wait; a step's own short work
## (a drill, a wheel, a panel) is done where it stands. On the way in only the
## host walks (the bots come along on his spot) and only he is watched for
## close calls; in the loot everyone is.
##
## Assisted, and said so: the civilians stand still and the cameras are off,
## the dumbwaiter isn't used (stairs only), and the deposit boxes are picked without fetching the
## lockpicks (the crew is taken to share the rack's set). The rooms under the
## café freezer's hatch (the wine cellar, the coal workings, the old tunnel and
## the mine on down under the vault, #823 and #830) aren't on the navmesh: walks there go down the ladder and on at CROUCH_SPEED
## (`tunnel_legs`); any other walk the navmesh can't find is counted and
## printed ("off-mesh N"), and N > 0 means that route's times aren't real. Prints "[hs-run] ..." lines and, per route,
## "[hs-run] done: seed S route R <id> crew N: vault at M:SS, line $L met at
## M:SS, grab-and-go M:SS, greedy M:SS take $T (trips K, alarm, off-mesh; hid,
## coins, takedowns, slipped past, close calls)". Quits when headless.

const PlayerScript := preload("res://scripts/gameplay/player.gd")
const Drive := preload("res://scripts/levels/high_street/dev_hs_vault_route_run.gd")
const GoldBarScript := preload("res://scripts/levels/grand_bank/gold_bar.gd")
const BOTS: Array[int] = [9101, 9102, 9103]
const BOT_NAMES := {9101: "Rook", 9102: "Ace", 9103: "Mouse"}
## Where the crew stands to load the van (inside heist.gd's VAN_ZONE).
const VAN_POINT := Vector3(0, 0, 5.2)
const STEP_WAIT := 25.0
## Wall-clock cap on the loot phase, so a stuck run still ends (ms).
const LOOT_CAP_MS := 20 * 60 * 1000
## How far a walk's end may be off the navmesh, on the same floor (m).
const OFF_MESH_OK := 6.0
## The rooms under the café freezer's hatch, off the navmesh (#823: a ladder
## down, then a crawl; #830: on down the old mine under the vault;
## test_high_street_nav OFF_MESH).
const CRAWL_ROOMS: Array[String] = ["CEL", "MIN", "TUN", "HED", "INC", "DRF", "UVL"]
## The squeeze's line past the roof fall, and the haulage road's turn towards it in the workings (#863: the
## road runs into the squeeze by HSRooms' MIN-TUN link; B1, unmirrored plan x/z).
const TUNNEL_Z := -36.5
const HATCH := Vector2(-25.5, -34.6)
## The way down (plan space): the freezer by its hatch (on the navmesh), the
## ladder's foot, the cellar by its boards, the workings, their mouth, the
## tunnel (TUNNEL_I); then the mine (#830): the first incline's top, the landing
## gallery, the second incline down to the drift, round the bank's footing, into
## the chamber under the vault, up the crates (PLATFORM_I) and, once the vault's
## floor is through, up the rope ladder into the vault (VAULT_I).
const CHAIN: Array[Vector3] = [Vector3(-23.5, 0, -23.5), Vector3(-23.5, -3.7, -24.4), Vector3(-28, -3.7, -24.4),
	Vector3(-27.4, -3.7, -30.3), Vector3(HATCH.x, -3.7, HATCH.y), Vector3(-22.8, -3.7, TUNNEL_Z),
	Vector3(-18, -3.7, TUNNEL_Z), Vector3(-10, -7.4, TUNNEL_Z), Vector3(-8, -7.4, TUNNEL_Z), Vector3(0, -11.1, TUNNEL_Z),
	Vector3(1, -11.1, -35), Vector3(0, -11.1, -33.2), Vector3(0, -11.1, -30), Vector3(-8.2, -11.1, -29),
	Vector3(-11, -10.4, -29), Vector3(-13, -7.4, -29)]
const TUNNEL_I := 5
const PLATFORM_I := 14
const VAULT_I := 15
## Where each room under the hatch joins CHAIN, and the vault (only once its floor is through: `breach`).
const CHAIN_AT := {"CEL": 1, "MIN": 3, "TUN": TUNNEL_I, "HED": 6, "INC": 7, "DRF": 11, "UVL": 13}

var _heist: Node
var _p: Node3D
var _which := 0
var crew := 3
var ids: Array[int] = []
var _claimed := {}
var _trips := 0
var _busy := 0
var _line_met_at := -1.0
var _grab_out := -1.0
## The quiet route is crept (Player.CROUCH_SPEED) on the way in.
var _sneak := false
## Deposit boxes being picked now (a crew member with nothing to claim waits
## for their bags rather than going home).
var _picking := 0
## Walks the navmesh couldn't find this route (walked straight: not real).
var _offmesh := 0
## The careful walker (#621): guards walk their rounds, the crew waits them out.
var _careful: DevCarefulCrew
## A keyholder walking beside the host (moved with him a frame at a time).
var _following: Teller
## Which route this is (each _play adds one): a loot member from a route cut
## short stops instead of working the next one.
var _gen := 0


static func start(parent: Node, heist: Node, crew_size: int, route: int) -> void:
	var run: Node = load("res://scripts/levels/high_street/dev_hs_crew_run.gd").new()
	run.name = "DevHSCrewRun"
	run._heist = heist
	run.crew = clampi(crew_size, 1, 4)
	run._which = route
	parent.add_child(run)
	run._run.call_deferred()


func _now() -> float:
	return float(_heist.heist_seconds)


static func clock(t: float) -> String:
	@warning_ignore("integer_division")
	return "%d:%02d" % [int(t) / 60, int(t) % 60]


func _say(text: String) -> void:
	print("[hs-run] %s %s" % [clock(_now()), text])


func _body(id: int) -> Node3D:
	return _heist.get_player(id)


func _act(id: int, f: Callable) -> void:
	if id == 1:
		f.call()
	else:
		Network.act_as_bot(id, f)


func _run() -> void:
	for i in 10:
		await get_tree().physics_frame
	ids = [1]
	var game := get_parent()
	for k in crew - 1:
		var id := BOTS[k]
		Network.bot_ids.append(id)
		Network.bot_names[id] = BOT_NAMES[id]
		if game.has_method("spawn_bot"):
			game.spawn_bot(id)
		ids.append(id)
	for i in 10:
		await get_tree().physics_frame
	_heist.start_heist()  # builds the target (the ride builds only the van)
	for i in 10:
		await get_tree().physics_frame
	if not _heist.level is HighStreetLevel:
		print("[hs-run] done: not High Street (use --level=high_street)")
		return
	var routes: Array[Dictionary] = (_heist.level as HighStreetLevel).vault_routes()
	var which: Array[int] = [0, 1, 2]
	if _which > 0:
		which = [_which - 1]
	Drive.walker = _host_walk
	Drive.timed = true
	for i in which:
		await _play(i, routes[i])
	Drive.walker = Callable()
	Drive.lurker = Callable()
	Drive.timed = false
	if DisplayServer.get_name() == "headless":
		await get_tree().create_timer(1.0).timeout
		get_tree().quit()


func _play(index: int, route: Dictionary) -> void:
	var h := _heist
	h.restart_heist()  # the same layout, a fresh bank
	for i in 10:
		await get_tree().physics_frame
	var board: RouteBoard = h.get_node("RouteBoard")
	board.chosen = -1
	board.lock(index)
	h.start_heist()
	for i in 5:
		await get_tree().physics_frame
	var lvl: HighStreetLevel = h.level
	for n: Node in lvl.civilians:
		if is_instance_valid(n):
			n.process_mode = Node.PROCESS_MODE_DISABLED
	h.cameras_on = false
	# The guards walk their rounds (#621): the crew walks carefully, as the
	# Grand Bank's run does (DevCarefulCrew), and counts its close calls.
	_gen += 1  # a stale member of the last route stops at its next look (_member)
	if _careful != null:
		_careful.watching = false  # kept, not freed: a stale walk may still be awaiting it
	_careful = DevCarefulCrew.new()
	_careful.name = "Careful"
	add_child(_careful)
	_careful.setup(h, lvl, ids, "hs-run", func(id: int, text: String) -> void: _say("%s %s" % [BOT_NAMES.get(id, "Host"), text]), {})
	var host_only: Array[int] = [1]
	_careful.ids = host_only  # on the way in only the host walks (the bots ride along on his spot)
	_careful.watching = true
	Drive.lurker = func() -> void: await _careful.lurk(1)
	_p = _body(1)
	_claimed.clear()
	_trips = 0
	_line_met_at = -1.0
	_grab_out = -1.0
	_picking = 0
	_offmesh = 0
	_sneak = route.id == "night_shift"
	for id in ids:
		var b := _body(id)
		b.set_physics_process(false)  # the run moves them (their own physics would push back off every pillar)
		b.set_meta("dev_unseen", true)
		b.global_position = lvl.to_global(VAN_POINT + Vector3(0, 0.05, 0))  # on the navmesh (x -1.5 beside it isn't joined)
	h.unmasked_ids = PackedInt32Array(ids) if Drive.UNMASKED.get(route.id, false) else PackedInt32Array()  # the whole crew are customers
	# The fresh bank's navmesh syncs a frame or two later (until then every
	# query answers the origin): wait for it before the first walk.
	var map := lvl.get_world_3d().navigation_map
	var hall := lvl.to_global(lvl._m(HSRoomRoles.centre("HAL")))
	for i in 120:
		if NavigationServer3D.map_get_closest_point(map, hall).distance_to(hall) < 1.0:
			break
		await get_tree().physics_frame
	var tracker := lvl.route_tracker
	tracker.check()
	var head := "seed %d route %d %s" % [lvl.built_seed, index + 1, route.id]
	_say("%s: crew %d, %d steps" % [head, ids.size(), route.steps.size()])
	var ok := true
	for k in route.steps.size():
		var step: Dictionary = route.steps[k]
		if str(step.done.kind) == "escaped":
			continue  # the loot first, then out
		if k in tracker.done:
			continue
		Drive._fail = ""
		Drive._assists = PackedStringArray()
		var how: String = await Drive._drive(self, lvl, step)
		if how != "":
			Drive._assists.append(how)
		var t0 := _now()
		while Drive._fail == "" and _now() - t0 < STEP_WAIT and h.is_active() and not (k in tracker.done or k in tracker.skipped):
			tracker.check()
			await get_tree().physics_frame
		var done: bool = k in tracker.done
		_say("step %d %s %s%s" % [k + 1, step.id, "ok" if done else "FAIL " + Drive._fail,
			"" if Drive._assists.is_empty() else " (%s)" % "; ".join(Drive._assists)])
		ok = ok and done
		if not done:
			break
	h.unmasked_ids = PackedInt32Array()
	if not ok or not lvl.obstacles.vault_door.open:
		print("[hs-run] done: %s FAILED before the vault (%s)" % [head, Drive._fail])
		_release(lvl)
		return
	var vault_at := _now()
	_sneak = false
	if h.carried_item(1) != null:
		h.drop_item_of(1)
	# The crew came along: beside the host at the vault.
	for id in ids:
		if id != 1:
			_body(id).global_position = _p.global_position + Vector3(0.8 * ids.find(id), 0, 0.6)
	_say("in the vault, the cage next")
	if not lvl.obstacles.bullion_cage.open:
		await Drive._hold(self, "bolt_cutters")
		await Drive._use(self, lvl, "bullion_cage", Vector3(1.0, 0, 0), 1.2)
		if h.carried_item(1) != null:
			h.drop_item_of(1)
	_careful.ids = ids  # the loot: everyone walks, everyone's watched
	_busy = ids.size()
	for id in ids:
		_member(id)
	var t_wall := Time.get_ticks_msec()
	while _busy > 0 and Time.get_ticks_msec() - t_wall < LOOT_CAP_MS:
		await get_tree().physics_frame
	if _busy > 0:
		print("[hs-run] done: %s FAILED in the loot (%d of the crew never got home)" % [head, _busy])
		_release(lvl)
		return
	var all_out := _now()
	_say("everything's out: take $%d" % h.cash)
	await Drive._go(self, Vector3(1.2, -0.05, DispatchVan.REAR_Z + 4.93))  # the van radio (heist.gd VAN_RADIO)
	h.request_interact("van_radio")
	var hid := 0.0
	for id in ids:
		hid += float(_careful.hidden.get(id, 0.0))
	print("[hs-run] done: %s crew %d: vault at %s, line $%d met at %s, grab-and-go %s, greedy %s take $%d (trips %d, alarm=%s, off-mesh %d; hid %d s each, coins %d, takedowns %d, slipped past %d, close calls %d, replanned legs %d, skipped legs %d)" % [
		head, ids.size(), clock(vault_at), h.score_line(), clock(_line_met_at) if _line_met_at >= 0.0 else "never",
		clock(_grab_out) if _grab_out >= 0.0 else "never", clock(all_out), h.cash, _trips, h.alarm_rang, _offmesh,
		int(hid / maxf(1.0, ids.size())), _careful.distractions, _careful.takedowns, _careful.slips, _careful.close_calls, _careful.replans, _careful.skipped])
	_release(lvl)


func _release(lvl: HighStreetLevel) -> void:
	if _careful != null:
		_careful.watching = false
	for n: Node in _heist._guards + lvl.civilians:
		if is_instance_valid(n):
			n.process_mode = Node.PROCESS_MODE_INHERIT
	for id in ids:
		var b := _body(id)
		if b != null:
			b.set_physics_process(true)
			b.remove_meta("dev_unseen")


# --- The loot ----------------------------------------------------------------------------------

func _member(id: int) -> void:
	var lvl: HighStreetLevel = _heist.level
	var gen := _gen
	while _heist.is_active() and gen == _gen:
		var piece := _claim(id)
		if piece == null:
			if _picking > 0:  # a box still being picked may drop a bag
				await get_tree().physics_frame
				continue
			break
		if piece is HSDepositBox:
			await _pick_box(id, piece as HSDepositBox)
			continue
		await _walk(id, piece.global_position, PlayerScript.WALK_SPEED)
		_act(id, func() -> void: _heist.request_interact("item:" + piece.name))
		if _heist.carried_item(id) != piece:
			_say("%s couldn't pick up %s" % [BOT_NAMES.get(id, "Host"), piece.name])
			continue
		await _walk(id, VAN_POINT, _heist.carry_speed(id, PlayerScript.CARRY_SPEED))
		for i in 5:
			await get_tree().physics_frame
		if piece.get("secured"):
			_trips += 1
			_say("%s secured %s: take $%d" % [BOT_NAMES.get(id, "Host"), piece.name, _heist.cash])
			if _line_met_at < 0.0 and _heist.cash >= _heist.score_line():
				_line_met_at = _now()
				_grab_out = _now() + _slowest_home(id)
	if gen != _gen:
		return  # a route cut short: this one's done, the new one isn't ours
	await _walk(id, VAN_POINT, PlayerScript.WALK_SPEED)
	_busy -= 1


## The next thing to fetch: vault cash, then the gold, then a deposit box.
func _claim(id: int) -> Node3D:
	var lvl: HighStreetLevel = _heist.level
	var best: Node3D = null
	var rank := 9
	for b in lvl.bags:
		if not is_instance_valid(b) or b in _claimed or b.secured or b.carried_by != 0 or b.get("locked"):
			continue
		var n := String(b.name)
		var r := 0 if n.begins_with("VaultCash") else (1 if b is GoldBarScript else (2 if n.begins_with("DepositCash") else 9))
		if r < rank:
			rank = r
			best = b
	if best == null:
		for o: Node in lvl.obstacles.values():
			if o is HSDepositBox and not o.open and not o in _claimed:
				best = o
				break
	if best != null:
		_claimed[best] = id
	return best


## Pick a deposit box (every one: nobody knows which hold cash); a cash one's
## bag drops out for whoever's next to carry.
func _pick_box(id: int, box: HSDepositBox) -> void:
	var gen := _gen
	_picking += 1
	await _walk(id, box.global_position + Vector3(0, -1.0, 0.7), PlayerScript.WALK_SPEED)
	await _careful.hold(id, DepositRoulette.PICK_TIME)  # picked carefully: the work stops while a guard could see
	if gen != _gen:
		return
	box.open_with(id, "lockpicks")
	if box.bag != null:
		_claimed.erase(box.bag)  # it's on the floor now: whoever's next fetches it
	_picking -= 1


## The longest walk back to the van for the others when the line's met (the
## grab-and-go crew drops what it's doing and goes).
func _slowest_home(except: int) -> float:
	var lvl: HighStreetLevel = _heist.level
	var map := lvl.get_world_3d().navigation_map
	var worst := 0.0
	for id in ids:
		if id == except:
			continue
		var secs := 0.0
		for leg: Dictionary in _legs(map, _body(id).global_position, VAN_POINT, PlayerScript.WALK_SPEED, false):
			var pts: Array[Vector3] = leg.pts
			for i in range(1, pts.size()):
				secs += pts[i - 1].distance_to(pts[i]) / float(leg.speed)
		worst = maxf(worst, secs)
	return worst


# --- Walking ------------------------------------------------------------------------------------

## The route drivers' walker (Drive.walker): the host at a walk, or at carry
## speed with something in hand; the keyholder (Drive.companion) beside him.
func _host_walk(at: Vector3) -> void:
	var speed := PlayerScript.CROUCH_SPEED if _sneak else PlayerScript.WALK_SPEED
	if _heist.carried_item(1) != null and _heist.carried_bag(1) != null:
		speed = _heist.carry_speed(1, PlayerScript.CARRY_SPEED)
	await _walk(1, at, speed)
	for id in ids:
		if id != 1:
			# The crew follows: on the host's own spot (an offset could put one
			# through a shut door on a mirrored layout, and the layer watch
			# would count the layer passed).
			_body(id).global_position = _p.global_position


## Walk `id` to world point `to` along the navmesh at `speed` m/s (heist time),
## the last step straight to the point.
func _walk(id: int, to: Vector3, speed: float) -> void:
	var body := _body(id)
	var lvl: Level = _heist.level
	var legs := _legs(lvl.get_world_3d().navigation_map, body.global_position, to, speed, true)
	# A keyholder walking along is moved with the crew (her own follow would
	# fight it), then handed back her trail where they stopped.
	var comp: Teller = Drive.companion as Teller
	if comp != null and id == 1:
		comp.process_mode = Node.PROCESS_MODE_DISABLED
		_following = comp
	for leg: Dictionary in legs:
		var pts: Array = (leg.pts as Array).slice(1)
		var low := _sneak or float(leg.speed) <= PlayerScript.CROUCH_SPEED
		await _careful.walk(id, pts, float(leg.speed), false, true, low)
	if comp != null and id == 1:
		_following = null
		comp._trail = [body.global_position]
		comp.process_mode = Node.PROCESS_MODE_INHERIT
	if body is CharacterBody3D:
		(body as CharacterBody3D).velocity = Vector3.ZERO
	_heist._move_watch.grace_all()


func _physics_process(_delta: float) -> void:
	if _following != null and is_instance_valid(_following) and _p != null:
		_following.global_position = _p.global_position + Vector3(0.9, 0.05, 0)


## The legs of a walk from `from` to `to` ([{pts, speed}], each leg's first
## point where the last ended): along the navmesh at `speed`, except into and
## out of the rooms under the café freezer's hatch, which go down its ladder at
## CROUCH_SPEED. `count`: a navmesh miss adds to the route's off-mesh count.
func _legs(map: RID, from: Vector3, to: Vector3, speed: float, count: bool) -> Array[Dictionary]:
	var lvl: Level = _heist.level
	var out: Array[Dictionary] = []
	var plug = lvl.get("vault_floor")
	var crawl := tunnel_legs(lvl, from, to, is_instance_valid(plug) and plug.open)
	if crawl.is_empty():
		out.append({"pts": _nav(map, from, to, count), "speed": speed})
		return out
	var head: Array[Vector3] = crawl.head
	var tail: Array[Vector3] = crawl.tail
	var tun: Array[Vector3] = crawl.tunnel
	var at := from
	if not head.is_empty():
		out.append({"pts": _nav(map, from, head[0], count), "speed": speed})
		at = head[0]
	var mid: Array[Vector3] = [at]
	mid.append_array(tun)
	out.append({"pts": mid, "speed": PlayerScript.CROUCH_SPEED})
	if not tail.is_empty():
		out.append({"pts": _nav(map, tun[tun.size() - 1], to, count), "speed": speed})
	return out


## A navmesh path from `from` to `to` (both ends included). The ends may be a
## little off the mesh (the van's spot on the street, a deposit box against the
## wall): walked straight, on the same floor, within OFF_MESH_OK m. A path
## that doesn't join, or an end a floor away or further, is walked straight
## and counted when `count` (the route's times aren't real).
func _nav(map: RID, from: Vector3, to: Vector3, count: bool) -> Array[Vector3]:
	var a := NavigationServer3D.map_get_closest_point(map, from)
	var b := NavigationServer3D.map_get_closest_point(map, to)
	var mesh := NavigationServer3D.map_get_path(map, a, b, true)
	var path: Array[Vector3] = [from]
	var joined := not mesh.is_empty() and mesh[mesh.size() - 1].distance_to(b) < 1.0
	if joined and _near(from, a) and _near(to, b):
		for q in mesh:
			path.append(q)
	elif count:
		_offmesh += 1
		var sn := Vector3.ONE * 0.1
		print("[hs-run] off-mesh: no navmesh path %s -> %s (walked straight; mesh %s -> %s, path ends %s)" % [from.snapped(sn),
			to.snapped(sn), a.snapped(sn), b.snapped(sn), (mesh[mesh.size() - 1] if not mesh.is_empty() else a).snapped(sn)])
	path.append(to)
	return path


## Is navmesh point `m` a short, same-floor step from `p`?
static func _near(p: Vector3, m: Vector3) -> bool:
	return absf(p.y - m.y) < 1.2 and Vector2(p.x - m.x, p.z - m.z).length() < OFF_MESH_OK


## The off-mesh part of a walk on `lvl` from `from` to `to` that starts or ends
## under the café freezer's hatch (#823: the wine cellar, the coal workings,
## the old tunnel and the mine under the vault: a ladder, a crawl and two inclines, off the navmesh), or
## {} if neither does. Returns {head: [the freezer point to walk to first] or
## [], tunnel: [points walked or crawled along CHAIN, ending at `to` when it's
## under the hatch], tail: [] or [the freezer point to walk on from]}. Pure.
## #830: the mine runs on down under the vault; with `breach` (the vault's floor
## is through) the vault joins it too, up the rope ladder.
static func tunnel_legs(lvl: Level, from: Vector3, to: Vector3, breach := false) -> Dictionary:
	var ia := _attach(lvl, from, breach)
	var ib := _attach(lvl, to, breach)
	if (ia < 0 and ib < 0) or (ia == VAULT_I and ib == VAULT_I):
		return {}
	var tun: Array[Vector3] = []
	var head: Array[Vector3] = []
	var tail: Array[Vector3] = []
	if ia < 0:
		head.append(_w(lvl, CHAIN[0]))
	else:
		tun.append(_entry(lvl, from, ia))
	if ia >= 0 and ia == ib:
		tun.append(_entry(lvl, to, ib))
	else:
		var s := maxi(ia, 0)
		var e := maxi(ib, 0)
		var step := 1 if e >= s else -1
		for i in range(s, e + step, step):
			tun.append(_w(lvl, CHAIN[i]))
	if ib >= 0:
		if ia != ib:
			tun.append(_entry(lvl, to, ib))
		tun.append(to)
	else:
		tail.append(_w(lvl, CHAIN[0]))
	return {"head": head, "tunnel": tun, "tail": tail}


## Where `p` joins CHAIN: its room's index there, or -1 when it isn't under the hatch.
static func _attach(lvl: Level, p: Vector3, breach := false) -> int:
	var l := lvl.to_local(p)
	var k := Storey.of(l.y)
	if k > -1:
		return -1
	var code := HSRooms.room_at(k, _plan_x(lvl, p), l.z)
	if breach and code == "VLT":
		return VAULT_I
	return int(CHAIN_AT.get(code, -1))


## The point on CHAIN's index `i` nearest `p`: in the tunnel, on its line under `p`.
static func _entry(lvl: Level, p: Vector3, i: int) -> Vector3:
	if i == TUNNEL_I:
		return _w(lvl, Vector3(_plan_x(lvl, p), Storey.y(-1), TUNNEL_Z))
	return _w(lvl, CHAIN[i])


static func _in_crawl(lvl: Level, p: Vector3) -> bool:
	return _attach(lvl, p) >= 0


static func _plan_x(lvl: Level, p: Vector3) -> float:
	var x := lvl.to_local(p).x
	return -x if lvl.mirrored else x


static func _w(lvl: Level, plan: Vector3) -> Vector3:
	return lvl.to_global(lvl._m(plan))


func _exit_tree() -> void:
	# The route drivers' hooks are static: never leave them pointing here.
	Drive.walker = Callable()
	Drive.lurker = Callable()
	Drive.timed = false
	Drive.companion = null
