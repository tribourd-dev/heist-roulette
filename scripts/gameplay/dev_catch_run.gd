class_name DevCatchRun
extends Node
## Dev-run steps for "guards grab, then cuff" (GuardCatch), printed as
## "[dev-catch] ...". Host only; it shortcuts the input (wriggle taps at a
## human pace, a scripted throw) but the guards chase and grab for real.
## - solo() (--dev-stealth-run, after the weapons): a chaser grabs the host,
##   who wriggles free; the guard pinwheels; the next grab is harder and,
##   with nobody to help, the cuffs close.
## - crew() (--dev-restraint-run, two clients): a guard grabs one client, who
##   wriggles free; he grabs again; the other client bonks him with a thrown
##   bag and the victim gets away.

const HeistScript := preload("res://scripts/gameplay/heist.gd")
const CarryableScript := preload("res://scripts/gameplay/carryable.gd")
const TAP_GAP := 0.12  # seconds between wriggle taps: a brisk human mash

var _heist: Node


static func make(parent: Node, heist: Node) -> DevCatchRun:
	var run := DevCatchRun.new()
	run.name = "DevCatchRun"
	run._heist = heist
	parent.add_child(run)
	return run


func _say(text: String) -> void:
	print("[dev-catch] " + text)


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


## Wriggle `peer` free at a human pace; true if it worked before the cuffs closed.
func _wriggle(peer: int) -> bool:
	var c: GuardCatch = _heist.get_guard_catch()
	while c.is_nabbed(peer):
		c.struggle_tap(peer)
		await _wait(TAP_GAP)
	return not _heist.is_cuffed(peer)


## Wait up to `seconds` until someone in `peers` is nabbed; returns them, or 0.
func _await_nab(peers: Array[int], seconds: float) -> int:
	var t := 0.0
	while t < seconds:
		for p in peers:
			if _heist.is_nabbed(p):
				return p
		await get_tree().physics_frame
		t += get_physics_process_delta_time()
	return 0


func _guard_of(peer: int) -> Node3D:
	var c: GuardCatch = _heist.get_guard_catch()
	for g in _heist.get_guards():
		if is_instance_valid(g) and c.holding(str(g.name)) == peer:
			return g
	return null


func _nearest_awake(pos: Vector3) -> Node3D:
	var best: Node3D = null
	for g in _heist.get_guards():
		if not is_instance_valid(g) or g.is_out() or g.dizzy or not Storey.same(g.global_position, pos):
			continue
		if best == null or g.global_position.distance_to(pos) < best.global_position.distance_to(pos):
			best = g
	return best


## The host alone (`me` is the host's player): grabbed, wriggles free, grabbed
## again, cuffed.
func solo(me: Node3D) -> void:
	var c: GuardCatch = _heist.get_guard_catch()
	if not _heist.is_alarm():
		_heist.raise_alarm("dev-catch")
	var t := 0.0
	while not _heist.is_nabbed(1) and t < 8.0:
		var g := _nearest_awake(me.global_position)
		if g == null:
			_say("solo FAIL: no guard awake")
			return
		if g.global_position.distance_to(me.global_position) > 3.0:
			me.global_position = g.global_position + (me.global_position - g.global_position).normalized() * 2.0 + Vector3(0, 0.1, 0)
		await _wait(0.25)
		t += 0.25
	var g1 := _guard_of(1)
	if g1 == null:
		_say("solo FAIL: never grabbed")
		return
	_say("1 nabbed by %s: cuffs in %.2f s, %d taps, cuffed=%s" % [g1.name, c._cuff_time[1], c._taps[1], _heist.is_cuffed(1)])
	var free := await _wriggle(1)
	_say("2 wriggled free=%s: %s dizzy=%s heat=%d slip=%.1f s" % [free, g1.name, g1.dizzy, c.heat_of(1), c.slip_left(1)])
	var again := await _await_nab([1] as Array[int], 8.0) == 1
	if not again:
		_say("solo FAIL: no second grab")
		return
	_say("3 nabbed again by %s: cuffs in %.2f s, %d taps (harder)" % [_guard_of(1).name, c._cuff_time[1], c._taps[1]])
	var t0 := Time.get_ticks_msec()
	while _heist.is_nabbed(1):
		await get_tree().physics_frame
	_say("4 nobody to help: cuffed=%s after %.1f s" % [_heist.is_cuffed(1), (Time.get_ticks_msec() - t0) / 1000.0])
	_say("solo done: wriggled=%s regrabbed=%s cuffed=%s" % [free, again, _heist.is_cuffed(1)])


## Two clients `a` and `b` standing together (the restraint run): a guard
## grabs one, they wriggle free, he grabs again, the other bonks him.
func crew(a: int, b: int) -> void:
	var c: GuardCatch = _heist.get_guard_catch()
	var pa: Node3D = _heist.get_player(a)
	var pb: Node3D = _heist.get_player(b)
	var me: Node3D = _heist.get_player(1)
	if pa == null or pb == null:
		_say("crew FAIL: clients gone")
		return
	if me != null:
		me.global_position = pa.global_position + Vector3(0, 0, 12)  # the host stays out of it
	var g: Node3D = _heist.get_guards()[0]
	var parked: Array = []
	for o in _heist.get_guards():
		if o != g:
			o.set_physics_process(false)  # one guard is enough for this
			parked.append(o)
	var side := (pa.global_position - pb.global_position) * Vector3(1, 0, 1)
	side = side.normalized() if side.length() > 0.1 else Vector3(-1, 0, 0)
	g.global_position = Vector3(pa.global_position.x, 0.0, pa.global_position.z) + side * 1.6
	_heist.raise_alarm("dev-catch")
	var victim := await _await_nab([a, b] as Array[int], 6.0)
	if victim == 0:
		_say("crew FAIL: never grabbed")
		_unpark(parked)
		return
	var helper := b if victim == a else a
	_say("1 %s nabbed %d: cuffs in %.2f s, %d taps" % [g.name, victim, c._cuff_time[victim], c._taps[victim]])
	var free := await _wriggle(victim)
	_say("2 %d wriggled free=%s: %s dizzy=%s heat=%d" % [victim, free, g.name, g.dizzy, c.heat_of(victim)])
	var again := await _await_nab([victim, helper] as Array[int], 8.0)
	if again == 0:
		_say("crew FAIL: no second grab")
		_unpark(parked)
		return
	if again != victim:
		var swap := victim
		victim = again
		helper = swap
	_say("3 %s nabbed %d again: cuffs in %.2f s, %d taps (heat %d)" % [g.name, victim, c._cuff_time[victim], c._taps[victim], c.heat_of(victim)])
	await _wait(0.4)
	# The helper throws a bag at him (what Q does on their machine, aimed true).
	var ph: Node3D = _heist.get_player(helper)
	var bag = _heist.get_bags()[0]
	var start: Vector3 = ph.global_position + Vector3(0, 1.5, 0)
	var chest: Vector3 = g.global_position + Vector3(0, 1.0, 0)
	start += (chest - start).normalized() * 0.4
	var flight := 0.25
	var v := (chest - start) / flight + Vector3.UP * 0.5 * CarryableScript.GRAVITY * flight
	bag.carried_by = 0
	bag.thrown_by = helper
	bag.launch(start, v)
	var t := 0.0
	while _heist.is_nabbed(victim) and t < 2.0:
		await get_tree().physics_frame
		t += get_physics_process_delta_time()
	var rescued: bool = not _heist.is_nabbed(victim) and not _heist.is_cuffed(victim)
	_say("4 %d threw a bag at %s: rescued=%s dizzy=%s cuffed=%s" % [helper, g.name, rescued, g.dizzy, _heist.is_cuffed(victim)])
	_say("crew done: wriggled=%s regrabbed=%s rescued_by_bonk=%s" % [free, true, rescued])
	_unpark(parked)


func _unpark(parked: Array) -> void:
	for o in parked:
		if is_instance_valid(o):
			o.set_physics_process(true)
