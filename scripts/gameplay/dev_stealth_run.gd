class_name DevStealthRun
extends DevToolsRun
## --dev-stealth-run (#193): a scripted host-only run through the stealth
## systems on the bank (original layout), printing each step:
##   1. laptop -> panel (cameras off, as a real crew would)
##   2. take the hall guard down silently from behind
##   3. tie him up, then drag him a few metres
##   4. bolt cutters -> cut the pay phone line
##   5. lockpicks -> the office, a cash drawer to the van, and leave
## It prints "done: ... alarm=false" when everything stayed quiet. Then, after a
## restart, the weapons (#198): hold up a customer, tase a guard, a warning shot
## (the alarm), and tase a chasing guard: "weapons: ...". Last, a chaser grabs
## the host, who wriggles free and is grabbed and cuffed ("[dev-catch] solo done").


## Adds the run under `parent` and starts it.
static func start_stealth(parent: Node, heist: Node, me: Node3D) -> void:
	var run := DevStealthRun.new()
	run.name = "DevStealthRun"
	run._heist = heist
	run._me = me
	parent.add_child(run)
	run._run()


func _run() -> void:
	await _wait(1.0)
	if _heist.level_id == "grand_bank":
		await _run_grand_bank()
		return
	await _use_tool("laptop", "panel", Vector3(-8, 0.1, -20.5))
	_say("1 laptop -> panel: cameras_on=%s" % _heist.cameras_on)
	_heist.request_drop()

	var g: Node3D = _hall_guard()
	var target := "guard:" + g.name
	var tds: Takedowns = _heist.get_takedowns()
	await _behind(g)
	_say("2a behind %s: offer=%s" % [g.name, tds.get_takedown(target, 1).get("kind", "none")])
	tds.request_action_start(target)
	var t := 0.0
	while t < Takedowns.SILENT_TIME + 0.5 and not g.is_down():
		await _behind(g)
		t += get_physics_process_delta_time() * 2.0
	tds.request_action_end()
	_say("2 silent takedown: down=%s alarm=%s" % [g.is_down(), _heist.is_alarm()])

	var hostages: Hostages = _heist.get_hostages()
	hostages._start(1, "tie_guard:" + g.name, true)  # no screen to press the knot on (#279)
	await _wait(Hostages.TIE_TIME + 0.4)
	_say("3a tied: %s" % g.tied)
	_heist.request_take_target(target)
	var start: Vector3 = g.global_position
	var dragging: String = _heist.carrying(1)  # picked up (the pick-up spec)
	var away: Vector3 = (Vector3(0, 0, -5) - _me.global_position) * Vector3(1, 0, 1)
	away = away.normalized() * 0.1  # towards the middle of the hall: no walls in the way
	for i in 30:  # a slow walk, so he keeps up
		await _teleport(_me.global_position + away)
	_heist.request_drop()
	await _wait(LimpBodies.WAKE_WAIT + 0.5)  # put down: he gets up where he lies, still tied
	_say("3 carried %s: %.1f m, tied=%s, alarm=%s" % [dragging, _flat(start, g.global_position), g.tied, _heist.is_alarm()])

	var phone = _heist.get_pay_phone()
	var p: Vector3 = phone.global_position
	await _use_tool("bolt_cutters", "phone", Vector3(p.x - 1.2, 0.1, p.z))
	_say("4 bolt cutters -> phone: works=%s alarm=%s" % [phone.works(), _heist.is_alarm()])
	_heist.request_drop()

	await _use_tool("lockpicks", "office_door", Vector3(-8, 0.1, -8.6))
	_heist.request_drop()
	for it in _heist.get_items():
		if it.get("kind") == "drawer":
			await _teleport(Vector3(it.global_position.x - 1.0, 0.1, it.global_position.z))
			_heist.request_interact("item:" + it.name)
			break
	await _teleport(Vector3(0, 0.1, 5.5))
	await _wait(0.3)
	_say("5a drawer -> van: cash=$%d" % _heist.cash)
	_heist.request_interact("van")
	_say("5 van: state=%s" % _state())
	_say("done: silent=%s tied=%s line_cut=%s alarm=%s" % [
		g.is_out(), g.tied, not phone.works(), _heist.alarm_reason != ""])
	await _weapons_part()


func _weapons_part() -> void:
	_heist.restart_heist()
	await _wait(0.3)
	_heist.start_heist()
	await _wait(0.3)
	var w: Weapons = _heist.get_weapons()
	var civ: Civilian = _heist.get_civilians()[0]
	await _fetch("pistol")
	await _teleport(civ.global_position + Vector3(5, 0.1, 0))
	w.request_action_start("civ:" + civ.name)
	await _wait(Weapons.HOLD_UP_TIME + 0.3)
	_say("6 pistol -> %s: hands up=%s alarm=%s" % [civ.name, civ.surrendered, _heist.is_alarm()])
	var g: Node3D = _hall_guard()
	await _fetch("taser")
	await _teleport(g.global_position + g.global_basis.z * 4.0 + Vector3(0, 0.1, 0))
	w.request_action_start("guard:" + g.name)
	await _wait(Weapons.TASE_TIME + 0.3)
	_say("7 taser -> %s: down=%s charges=%d" % [g.name, g.is_down(), _heist.carried_item(1).charges])
	await _fetch("pistol")
	await _teleport(Vector3(0, 0.1, -5))
	w.request_action_start("shot:")
	await _wait(Weapons.SHOT_TIME + 0.3)
	_say("8 warning shot: alarm=%s" % _heist.alarm_reason)
	var chaser: Node3D = null
	for other in _heist.level.guards:
		if not other.is_out() and Storey.same(other.global_position, Vector3.ZERO):
			chaser = other  # on the street-level floor, where the shot was
	await _fetch("taser")
	# 3 m away, on a side with a clear line to him (he may be chasing along a wall).
	var spot := chaser.global_position + Vector3(0, 0.1, 3)
	for off: Vector3 in [Vector3(0, 0, 3), Vector3(3, 0, 0), Vector3(-3, 0, 0), Vector3(0, 0, -3)]:
		var at := chaser.global_position + off
		if w._clear(at + Vector3(0, 1.5, 0), chaser.global_position + Vector3(0, 1.0, 0)):
			spot = at + Vector3(0, 0.1, 0)
			break
	await _teleport(spot)
	w.request_action_start("guard:" + chaser.name)
	await _wait(Weapons.TASE_TIME + 0.3)
	_say("weapons: held up=%s tased=%s alarm=%s chaser down=%s (%.0f s)" % [
		civ.surrendered, g.is_down(), _heist.is_alarm(), chaser.is_down(), chaser.down_left])
	# Guards grab, then cuff (GuardCatch): grabbed, wriggle free, grabbed again, cuffed.
	if _heist.carried_item(1) != null:
		_heist.request_drop()
	await DevCatchRun.make(self, _heist).solo(_me)


## The Grand Bank (#353): the same stealth steps with its own places. Every
## guard but the hall's goes off duty first (it checks the rules, not thirteen
## patrols): the control room's laptop panel, the hall guard taken down, tied
## and dragged, the pay phone in the ATM lobby cut, the east teller gate picked
## and a teller's drawer to the van. Then the weapons and the catch.
func _run_grand_bank() -> void:
	var lvl = _heist.level
	var g: Node3D = _hall_guard()
	for other in lvl.guards:
		if other != g:
			other.retire()
	var panel: Node3D = lvl.obstacles["panel"]
	await _use_tool("laptop", "panel", Vector3(panel.global_position.x, 3.8, panel.global_position.z + 1.1))
	_say("1 laptop -> panel: cameras_on=%s" % _heist.cameras_on)
	_heist.request_drop()
	var target := "guard:" + g.name
	var tds: Takedowns = _heist.get_takedowns()
	await _behind(g)
	_say("2a behind %s: offer=%s" % [g.name, tds.get_takedown(target, 1).get("kind", "none")])
	tds.request_action_start(target)
	var t := 0.0
	while t < Takedowns.SILENT_TIME + 0.5 and not g.is_down():
		await _behind(g)
		t += get_physics_process_delta_time() * 2.0
	tds.request_action_end()
	_say("2 silent takedown: down=%s alarm=%s" % [g.is_down(), _heist.is_alarm()])
	var hostages: Hostages = _heist.get_hostages()
	hostages._start(1, "tie_guard:" + g.name, true)
	await _wait(Hostages.TIE_TIME + 0.4)
	_say("3a tied: %s" % g.tied)
	_heist.request_take_target(target)
	var start: Vector3 = g.global_position
	var dragging: String = _heist.carrying(1)  # picked up (the pick-up spec)
	var away: Vector3 = (Vector3(0, 0, -10) - _me.global_position) * Vector3(1, 0, 1)
	away = away.normalized() * 0.1
	for i in 30:
		await _teleport(_me.global_position + away)
	_heist.request_drop()
	await _wait(LimpBodies.WAKE_WAIT + 0.5)  # put down: he gets up where he lies, still tied
	_say("3 carried %s: %.1f m, tied=%s, alarm=%s" % [dragging, _flat(start, g.global_position), g.tied, _heist.is_alarm()])
	var phone = _heist.get_pay_phone()
	var p: Vector3 = phone.global_position
	await _use_tool("bolt_cutters", "phone", Vector3(p.x + (1.2 if not lvl.mirrored else -1.2), 0.1, p.z))
	_say("4 bolt cutters -> phone: works=%s alarm=%s" % [phone.works(), _heist.is_alarm()])
	_heist.request_drop()
	var gate: Node3D = lvl.obstacles["teller_gate_e"]
	await _use_tool("lockpicks", "teller_gate_e", Vector3(gate.global_position.x, 0.1, -18.6))
	_say("5a lockpicks -> the east teller gate: open=%s" % gate.open)
	_heist.request_drop()
	for it in _heist.get_items():
		if it.get("kind") == "drawer":
			await _teleport(Vector3(it.global_position.x - 1.0, 0.1, it.global_position.z))
			_heist.request_interact("item:" + it.name)
			break
	await _teleport(Vector3(0, 0.1, 5.5))
	await _wait(0.3)
	_say("5b drawer -> van: cash=$%d" % _heist.cash)
	_heist.request_interact("van")
	_say("5 van: state=%s" % _state())
	_say("done: silent=%s tied=%s line_cut=%s alarm=%s" % [g.is_out(), g.tied, not phone.works(), _heist.alarm_reason != ""])
	await _weapons_part()  # solo, the catch ends the heist: the Clink is --dev-assault-run's


## The guard nearest the middle of the hall (on its floor: not one upstairs).
func _hall_guard() -> Node3D:
	var best: Node3D = null
	for g in _heist.level.guards:
		if not Storey.same(g.global_position, Vector3(0, 0, -5)):
			continue
		if best == null or _flat(g.global_position, Vector3(0, 0, -5)) < _flat(best.global_position, Vector3(0, 0, -5)):
			best = g
	return best


## Stand 1.1 m behind `g` (he faces -z in his own space).
func _behind(g: Node3D) -> void:
	await _teleport(g.global_position + g.global_basis.z * 1.1 + Vector3(0, 0.1, 0))


static func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x, a.z).distance_to(Vector2(b.x, b.z))
