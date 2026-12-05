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
## Assisted, and said so: the guards and civilians stand still and the cameras are off (the routes'
## stealth isn't measured: a careful crew is slower), the dumbwaiter isn't
## used (stairs only). Prints "[hs-run] ..." lines and, per route,
## "[hs-run] done: seed S route R <id> crew N: vault at M:SS, line $L met at
## M:SS, grab-and-go M:SS, greedy M:SS take $T (trips K)". Quits when headless.

const PlayerScript := preload("res://scripts/gameplay/player.gd")
const DevWalkRun := preload("res://scripts/gameplay/dev_walk_run.gd")
const Drive := preload("res://scripts/levels/high_street/dev_hs_vault_route_run.gd")
const GoldBarScript := preload("res://scripts/levels/grand_bank/gold_bar.gd")
const BOTS: Array[int] = [9101, 9102, 9103]
const BOT_NAMES := {9101: "Rook", 9102: "Ace", 9103: "Mouse"}
## Where the crew stands to load the van (inside heist.gd's VAN_ZONE).
const VAN_POINT := Vector3(0, 0, 5.2)
const STEP_WAIT := 25.0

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
	for n: Node in h._guards + lvl.civilians:
		if is_instance_valid(n):
			n.process_mode = Node.PROCESS_MODE_DISABLED
	h.cameras_on = false
	_p = _body(1)
	_claimed.clear()
	_trips = 0
	_line_met_at = -1.0
	_grab_out = -1.0
	_sneak = route.id == "night_shift"
	for id in ids:
		var b := _body(id)
		b.set_physics_process(false)  # the run moves them (their own physics would push back off every pillar)
		b.set_meta("dev_unseen", true)
		b.global_position = lvl.to_global(Vector3(-1.5 + ids.find(id), 0.05, 5.2))
	h.unmasked_ids = PackedInt32Array([1]) if Drive.UNMASKED.get(route.id, false) else PackedInt32Array()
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
		while Drive._fail == "" and _now() - t0 < STEP_WAIT and not (k in tracker.done or k in tracker.skipped):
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
	_busy = ids.size()
	for id in ids:
		_member(id)
	while _busy > 0:
		await get_tree().physics_frame
	var all_out := _now()
	_say("everything's out: take $%d" % h.cash)
	await Drive._go(self, Vector3(1.2, -0.05, DispatchVan.REAR_Z + 4.93))  # the van radio (heist.gd VAN_RADIO)
	h.request_interact("van_radio")
	print("[hs-run] done: %s crew %d: vault at %s, line $%d met at %s, grab-and-go %s, greedy %s take $%d (trips %d, alarm=%s)" % [
		head, ids.size(), clock(vault_at), h.score_line(), clock(_line_met_at) if _line_met_at >= 0.0 else "never",
		clock(_grab_out) if _grab_out >= 0.0 else "never", clock(all_out), h.cash, _trips, h.alarm_rang])
	_release(lvl)


func _release(lvl: HighStreetLevel) -> void:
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
	while true:
		var piece := _claim(id)
		if piece == null:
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
	await _walk(id, box.global_position + Vector3(0, -1.0, 0.7), PlayerScript.WALK_SPEED)
	var until := _now() + DepositRoulette.PICK_TIME
	while _now() < until:
		await get_tree().physics_frame
	box.open_with(id, "lockpicks")
	if box.bag != null:
		_claimed.erase(box.bag)  # it's on the floor now: whoever's next fetches it


## The longest walk back to the van for the others when the line's met (the
## grab-and-go crew drops what it's doing and goes).
func _slowest_home(except: int) -> float:
	var lvl: HighStreetLevel = _heist.level
	var map := lvl.get_world_3d().navigation_map
	var worst := 0.0
	for id in ids:
		if id == except:
			continue
		var r := DevWalkRun.path_between(map, _body(id).global_position, VAN_POINT)
		worst = maxf(worst, float(r.metres) / PlayerScript.WALK_SPEED)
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
	var r := DevWalkRun.path_between(lvl.get_world_3d().navigation_map, body.global_position, to)
	var path: Array[Vector3] = []
	for q in (r.path as PackedVector3Array):
		path.append(q)
	if path.is_empty():
		path.append(body.global_position)
	path.append(to)
	# A keyholder walking along is moved with the crew (her own follow would
	# fight it), then handed back her trail where they stopped.
	var comp: Teller = Drive.companion as Teller
	if comp != null:
		comp.process_mode = Node.PROCESS_MODE_DISABLED
	var pos := body.global_position
	for i in range(1, path.size()):
		var b: Vector3 = path[i]
		while pos.distance_to(b) > 0.02:
			await get_tree().physics_frame
			pos = pos.move_toward(b, speed * get_physics_process_delta_time())
			body.global_position = pos + Vector3(0, 0.05, 0)
			if comp != null:
				comp.global_position = pos + Vector3(0.9, 0.05, 0)
	if comp != null:
		comp._trail = [pos]
		comp.process_mode = Node.PROCESS_MODE_INHERIT
	if body is CharacterBody3D:
		(body as CharacterBody3D).velocity = Vector3.ZERO
	_heist._move_watch.grace_all()
