class_name DevStealthRun
extends DevToolsRun
## --dev-stealth-run (#193): a scripted host-only run through the stealth
## systems on the bank (original layout), printing each step:
##   1. laptop -> panel (cameras off, as a real crew would)
##   2. take the hall guard down silently from behind
##   3. tie him up, then drag him a few metres
##   4. dispatch checks in on him: answer his radio
##   5. bolt cutters -> cut the pay phone line
##   6. lockpicks -> the office, a cash drawer to the van, and leave
## It ends with "done: ... alarm=false" when everything stayed quiet.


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
	hostages._start(1, "tie_guard:" + g.name)
	await _wait(Hostages.TIE_TIME + 0.4)
	_say("3a tied: %s" % g.tied)
	_heist.request_take_target(target)
	var start: Vector3 = g.global_position
	var dragging := hostages.dragging(1)
	var away: Vector3 = (Vector3(0, 0, -5) - _me.global_position) * Vector3(1, 0, 1)
	away = away.normalized() * 0.1  # towards the middle of the hall: no walls in the way
	for i in 30:  # a slow walk, so he keeps up
		await _teleport(_me.global_position + away)
	_heist.request_drop()
	_say("3 dragged %s: %.1f m, alarm=%s" % [dragging, _flat(start, g.global_position), _heist.is_alarm()])

	g._radio_next = 0.05  # dispatch calls him now
	await _wait(0.3)
	var squawked: bool = g.radio_left > 0.0
	await _teleport(g.global_position + Vector3(1.0, 0.1, 0))
	hostages._start(1, "radio:" + g.name)
	await _wait(Hostages.RADIO_TIME + 0.4)
	_say("4 radio: squawked=%s answered=%s alarm=%s" % [squawked, g.radio_left == 0.0, _heist.is_alarm()])

	var phone = _heist.get_pay_phone()
	var p: Vector3 = phone.global_position
	await _use_tool("bolt_cutters", "phone", Vector3(p.x - 1.2, 0.1, p.z))
	_say("5 bolt cutters -> phone: works=%s alarm=%s" % [phone.works(), _heist.is_alarm()])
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
	_say("6a drawer -> van: cash=$%d" % _heist.cash)
	_heist.request_interact("van")
	_say("6 van: state=%s" % _state())
	_say("done: silent=%s tied=%s radio=%s line_cut=%s alarm=%s" % [
		g.is_out(), g.tied, g.radio_left == 0.0, not phone.works(), _heist.alarm_reason != ""])


## The guard nearest the middle of the hall.
func _hall_guard() -> Node3D:
	var best: Node3D = null
	for g in _heist.level.guards:
		if best == null or _flat(g.global_position, Vector3(0, 0, -5)) < _flat(best.global_position, Vector3(0, 0, -5)):
			best = g
	return best


## Stand 1.1 m behind `g` (he faces -z in his own space).
func _behind(g: Node3D) -> void:
	await _teleport(g.global_position + g.global_basis.z * 1.1 + Vector3(0, 0.1, 0))


static func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x, a.z).distance_to(Vector2(b.x, b.z))
