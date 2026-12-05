extends Node
## --dev-manual[=N] (#571): open Heisting for Dummies on the host, for looking
## at the book (a windowed run with --shot) or measuring it (--perf). Play again
## on the same layout, lock route 1 on the van's board, start, mark the first N
## steps done, take the manual off the rack and read it. Every 2 s prints
## "[manual] spread=S step=C overflow=O photos=P" from this screen's book, so a
## headless run checks the layout too. Turns the pages as a reader would: at
## 4 s back to the title, at 8 s to the last spread, at 12 s back to the
## current step (time a --shot-at to see one). Keeps reading until --quit-after.

var _heist: Node
var _done := 2
var _view: ManualView
## The worst frame (ms) while a photo was being taken, and otherwise while reading.
var _worst_photo := 0.0
var _worst_other := 0.0
var _last_taken := 0


static func start(parent: Node, heist: Node, done: int) -> void:
	var run: Node = load("res://scripts/levels/grand_bank/dev_manual.gd").new()
	run.name = "DevManual"
	run._heist = heist
	run._done = done
	parent.add_child(run)
	run._run()


func _frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _run() -> void:
	await _frames(30)
	var lvl := _heist.level as Level
	if lvl == null or lvl.vault_routes().is_empty() or lvl.get_node_or_null("RouteTracker") == null:
		print("[manual] no vault routes here: no manual (use --level=grand_bank or high_street)")
		return
	_heist.restart_heist()
	await _frames(10)
	var board: RouteBoard = _heist.get_node("RouteBoard")
	board.chosen = -1
	board.lock(0)
	_heist.start_heist()
	await _frames(10)
	lvl = _heist.level as Level
	var tracker: GBRouteTracker = lvl.get_node("RouteTracker")
	tracker.check()
	var n: int = tracker.route().steps.size() if not tracker.route().is_empty() else 0
	for i in mini(_done, n):
		tracker.done.append(i)
	tracker.current = GBRouteTracker.current_of(n, tracker.done)
	var m := ManualItem.of(_heist)
	var p: Node3D = _heist.get_player(1)
	if m == null or p == null:
		print("[manual] no manual or no player")
		return
	_heist.unmasked_ids = PackedInt32Array()
	p.global_position = Vector3(_heist.rack_aisle_x(), 0.1, m.global_position.z)
	await _frames(3)
	_heist.request_interact("item:" + m.name)
	await _frames(3)
	m.set_reading(1, true)
	print("[manual] route %s: %d steps, %d done, reading=%s" % [tracker.route().get("name", ""), n, tracker.done.size(), m.reading])
	var view := _find_view(get_tree().root)
	_view = view
	var t := 0
	while is_inside_tree():
		await get_tree().create_timer(2.0).timeout
		t += 2
		if view != null and is_instance_valid(view):
			match t:
				4:
					view.turn_to(0)
				8:
					view.turn_to(ManualView.spread_count(n) - 1)
				12:
					view.turn_to(ManualView.spread_of(tracker.current))
		if view != null and is_instance_valid(view):
			print("[manual] spread=%d step=%d overflow=%.1f photos=%d visible=%s frames: worst %.1f ms with a photo, %.1f ms without" % [
				view.spread, tracker.current + 1, view.overflow(), view.photos().taken, view.visible, _worst_photo, _worst_other])


func _process(delta: float) -> void:
	if _view == null or not is_instance_valid(_view) or not _view.visible:
		return
	var taken := _view.photos().taken
	if delta > 0.025:
		print("[manual] slow frame %.1f ms at %.2f s: spread=%d taken=%d busy=%s" % [delta * 1000.0, Time.get_ticks_msec() / 1000.0, _view.spread, taken, _view.photos().busy()])
	if taken != _last_taken or _view.photos().busy():
		_worst_photo = maxf(_worst_photo, delta * 1000.0)
	else:
		_worst_other = maxf(_worst_other, delta * 1000.0)
	_last_taken = taken


func _find_view(n: Node) -> ManualView:
	if n is ManualView:
		return n
	for c in n.get_children():
		var v := _find_view(c)
		if v != null:
			return v
	return null
