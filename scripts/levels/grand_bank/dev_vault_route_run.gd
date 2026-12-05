extends Node
## --dev-vault-route-run[=ROUTE] (vault routes, #468; spec section 5): plays the
## Grand Bank's routes into the vault step by step on the running host. For each
## route (or the one given, 1-3): Play again on the same layout, lock the route
## on the van's board, start the heist, then for each step drive it (DRIVERS, by
## its `done` kind) and wait up to STEP_WAIT s for the tracker (GBRouteTracker)
## to mark it. Prints "[vault-route] seed S route R step K <id> ok|FAIL <why>"
## and ends "[dev-vault-route] done: N/M routes completable".
##
## A step whose room's script isn't written yet prints "SKIP unbuilt <code>"; a
## route counts as completable when every built step passes. Real interactions
## where the framework has them (walking into a room: a teleport; a key on a
## hook, a lever: request_interact as the host); otherwise an assisted step
## ("ok (assisted)": a gate opened like --dev-route-run does, a bag secured, the
## crew stood past a layer). A room task adds a driver for its own step with
## `static func drive(run, step) -> void` in its script (tried first).
## The host's player is masked and unseen by guards (`dev_unseen`) and the
## cameras are off, so the run tests the route, not the stealth.

const STEP_WAIT := 20.0

var _heist: Node
var _which := -1
var _p: Node3D


static func start(parent: Node, heist: Node, which: int) -> void:
	var run: Node = load("res://scripts/levels/grand_bank/dev_vault_route_run.gd").new()
	run.name = "DevVaultRouteRun"
	run._heist = heist
	run._which = which
	parent.add_child(run)
	run._run()


func _frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _lvl() -> GrandBankLevel:
	return _heist.level as GrandBankLevel


func _run() -> void:
	await _frames(30)
	if _heist.level is HighStreetLevel:
		await HSDevVaultRouteRun.run(self)  # High Street's three routes (#610)
		return
	if not _heist.level is GrandBankLevel:
		print("[dev-vault-route] not the Grand Bank: nothing to run (use --level=grand_bank)")
		return
	var routes: Array[Dictionary] = _lvl().vault_routes()
	var which: Array[int] = [0, 1, 2]
	if _which > 0:
		which = [_which - 1]
	var ok := 0
	for r in which:
		if await _play(r, routes[r]):
			ok += 1
	print("[dev-vault-route] done: %d/%d routes completable (layout %d)" % [ok, which.size(), _lvl().built_seed])


func _play(index: int, route: Dictionary) -> bool:
	_heist.restart_heist()
	await _frames(10)
	var board: RouteBoard = _heist.get_node("RouteBoard")
	board.chosen = -1
	board.lock(index)
	_heist.start_heist()
	await _frames(5)
	var lvl := _lvl()  # after the start: on the ride the target isn't built yet (#555)
	_heist.unmasked_ids = PackedInt32Array()  # masked: free to act
	_heist.cameras_on = false
	_p = _heist.get_player(1)
	_p.set_meta("dev_unseen", true)
	var tracker := lvl.route_tracker
	tracker.check()
	print("[vault-route] seed %d route %d %s (%s): %d steps" % [lvl.built_seed, index + 1, route.id, route.name, route.steps.size()])
	if index == (0 if _which < 0 else _which - 1):
		await _manual_demo()
	var all_ok := true
	for k in route.steps.size():
		var step: Dictionary = route.steps[k]
		var head := "[vault-route] seed %d route %d step %d %s" % [lvl.built_seed, index + 1, k + 1, step.id]
		if k in tracker.done or k in tracker.skipped:
			print("%s ok (already)" % head)
			continue
		if _unbuilt(step.room) and _room_driver(step.room).is_empty() and not _generic(step):
			print("%s SKIP unbuilt %s" % [head, step.room])
			continue
		var how: String = await _drive(step)
		var t := 0.0
		while t < STEP_WAIT and not (k in tracker.done or k in tracker.skipped):
			tracker.check()
			await _frames(6)
			t += 0.1
		if k in tracker.done:
			print("%s ok%s" % [head, "" if how == "" else " (%s)" % how])
		elif k in tracker.skipped:
			print("%s FAIL skipped (the layer was passed first)" % head)
			all_ok = false
		else:
			print("%s FAIL not done after %d s (%s)" % [head, int(STEP_WAIT), how if how != "" else step.done.kind])
			all_ok = false
	_p.remove_meta("dev_unseen")
	return all_ok


## A room whose row lists scripts, none of which exists yet.
func _unbuilt(code: String) -> bool:
	var scripts: Array = GBRoomRoles.ROWS.get(code, {}).get("scripts", [])
	if scripts.is_empty():
		return false
	for path: String in scripts:
		if ResourceLoader.exists(path):
			return false
	return true


## The room's own driver script (its `static func drive(run, step)`), or "".
func _room_driver(code: String) -> String:
	for path: String in GBRoomRoles.ROWS.get(code, {}).get("scripts", []):
		if ResourceLoader.exists(path) and (load(path) as Script).get_script_method_list().any(
				func(m: Dictionary) -> bool: return m.name == "drive"):
			return path
	return ""


## Can the framework drive this step without the room's own machine?
func _generic(step: Dictionary) -> bool:
	return step.done.kind in ["zone", "gate", "layer", "loot", "escaped"]


## Drive one step; returns "" for a real interaction or what was assisted.
func _drive(step: Dictionary) -> String:
	var path := _room_driver(step.room)
	if path != "":
		await load(path).drive(self, step)
		return "room driver"
	var lvl := _lvl()
	match str(step.done.kind):
		"zone":
			teleport(GBRoomRoles.spot(lvl, step.done.room))
			return ""
		"key":
			for o in lvl.obstacles.values():
				if o is KeyHook and o.key_id == step.done.id and not o.open:
					teleport(lvl.to_local(o.global_position) + Vector3(0, -1.0, 0))
					await _frames(2)
					o.request_interact(o.interact_id)
					return ""
			return "no hook for %s" % step.done.id
		"lever":
			for n in get_tree().get_nodes_in_group("gb_levers"):
				if n is GBLever and n.lever_id == step.done.id:
					teleport(lvl.to_local(n.spot()))
					await _frames(2)
					n.request_interact(n.lever_id)
					return ""
			return "no lever %s" % step.done.id
		"gate":
			var ob = lvl.obstacles.get(step.done.id)
			if ob != null:
				teleport(lvl.to_local(ob.global_position))
			ApproachCheck.open_gates(lvl, {"gates": [step.done.id]}, true)
			return "assisted: gate opened"
		"layer":
			teleport(_beyond(int(step.done.layer)))
			return "assisted: stood past layer %d" % int(step.done.layer)
		"loot":
			_secure_up_to(int(step.done.count))
			return "assisted: bags secured"
		"escaped":
			if _heist.cash <= 0:
				_secure_up_to(int(_heist.get("_secured_count")) + 1)
			_p.global_position = Vector3(1.2, 0.1, DispatchVan.REAR_Z + 4.93)  # by the van radio (heist.gd VAN_RADIO)
			await _frames(3)
			_heist.request_interact("van_radio")
			return ""
	return "no driver for %s" % step.done.kind


## Host: the host's player to a floor point (level space).
func teleport(at: Vector3) -> void:
	_p.global_position = _lvl().to_global(at) + Vector3(0, 0.15, 0)
	if _p is CharacterBody3D:
		(_p as CharacterBody3D).velocity = Vector3.ZERO


## A floor point past layer `layer` (level space, mirrored).
func _beyond(layer: int) -> Vector3:
	var lvl := _lvl()
	if layer >= 6:
		var c := GBLayers.CAGE.get_center()
		return lvl._m(Vector3(c.x, GBLayers.B2, c.y))
	var room: String = GBRoomRoles.LAYER_BEYOND[layer][0][1]
	return GBRoomRoles.spot(lvl, room)


func _secure_up_to(count: int) -> void:
	for b in _heist.get_bags():
		if int(_heist.get("_secured_count")) >= count:
			return
		if is_instance_valid(b) and not b.secured and not b.get("job") and not b.get("bonus") and not b.has_meta("bonus"):
			_heist._secure(b)



## Heisting for Dummies (#469): take it off the rack, read it for a few seconds
## (a windowed run's --shot sees the page), then put it back down.
func _manual_demo() -> void:
	var m := ManualItem.of(_heist)
	if m == null:
		print("[vault-route] manual: none on the rack")
		return
	_p.global_position = Vector3(_heist.rack_aisle_x(), 0.1, m.global_position.z)
	await _frames(3)
	_heist.request_interact("item:" + m.name)
	await _frames(3)
	m.set_reading(1, true)
	await _frames(2)
	var page := ManualView.page_text(_lvl().route_tracker.route(), _lvl().route_tracker.done, _lvl().route_tracker.skipped,
		_lvl().route_tracker.current)
	print("[vault-route] manual (%.1f s): carried_by=%d reading=%s reader=%d page_lines=%d" % [Time.get_ticks_msec() / 1000.0, m.carried_by, m.reading,
		ManualItem.reader_of(_heist), page.count("\n") + 1])
	await _frames(180)  # three seconds with the page open
	m.set_reading(1, false)
	_heist.drop_item_of(1)
	await _frames(3)
