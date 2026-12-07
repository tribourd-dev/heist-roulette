class_name DevInformantRun
extends DevToolsRun
## --dev-informant-run (#519, spec criterion 7): the Informant's loop by
## script on the bank (seed 0), host + 2 bots (Rook, Ace), the host the
## informant. Like --dev-tools-run it teleports and shortcuts the clock: it
## checks the rules, not the movement. Three heists, each printing its steps:
##   1. the sting: face time with the crew and two tools by hand (the missions),
##      a bot cuts the phone line, the informant splices it and makes the call,
##      the florist van parks (real time), the sting set up (clock forwarded),
##      the spark plug pulled at the hood, the stall waited out, a cash drawer
##      aboard, and the van leaves with everyone in it -> winner=saboteur;
##   2. Play again: the call and the sting again (missions marked done), then
##      the bots grab and tie the informant and leave -> winner=crew ("left
##      behind");
##   3. Play again: the alarm, the assault and SWAT sealing the building ->
##      winner=none ("The bank wins.").
## It ends "[informant-run] done: N/3".
##
## A joined client with the flag (`start_client`) stands by the host for the
## face time, then prints what it sees of the synced world: the florist van
## parked and the pay phone's repaired sign ("[informant-run] client: ...").

const RestraintsScript := preload("res://scripts/gameplay/restraints.gd")
const BOTS := {911: "Rook", 912: "Ace"}
const FACE_WAIT := 10.0
const CLIENT_WAIT := 8.0  # how long the host waits for a client to join

var _results: Array[String] = []
var _ended: Dictionary = {}
var _heists := 0


## Adds the run under `parent` and starts it (host).
static func start_informant(parent: Node, heist: Node, me: Node3D) -> void:
	var run := DevInformantRun.new()
	run.name = "DevInformantRun"
	run._heist = heist
	run._me = me
	parent.add_child(run)
	run._run()


func _say(text: String) -> void:
	print("[informant-run] " + text)


func _run() -> void:
	var waited := 0.0
	while multiplayer.get_peers().is_empty() and waited < CLIENT_WAIT:
		await _wait(0.25)
		waited += 0.25
	for id: int in BOTS:
		if not id in Network.bot_ids:
			Network.bot_ids.append(id)
			Network.bot_names[id] = BOTS[id]
			get_tree().current_scene.spawn_bot(id)
	await _wait(0.5)
	_heist.heist_ended.connect(func(outcome: Dictionary) -> void: _ended = outcome)
	_say("crew: host (informant) + %d bot(s) + %d client(s)" % [BOTS.size(), multiplayer.get_peers().size()])
	await _sting_win()
	await _left_behind()
	await _bank_wins()
	var won := _results.size()
	_say("done: %d/3 (%s)" % [won, ", ".join(_results)])


# --- 1. The sting -------------------------------------------------------------------------

func _sting_win() -> void:
	await _begin(["face_time", "hands_on"])
	var inf: Informant = _heist.get_informant()
	# Face time: the crew stands by the informant while casing.
	var t := 0.0
	while not inf.is_done("face_time") and t < FACE_WAIT:
		_bots_beside(_me.global_position)
		await _wait(0.25)
		t += 0.25
	_say("1a face_time done=%s after %.1f s" % [inf.is_done("face_time"), t])
	await _use_tool("lockpicks", "office_door", _lp(Vector3(-8, 0.1, -8.6)))
	await _use_tool("laptop", "panel", _lp(Vector3(-8, 0.1, -20.5)))
	_heist.request_drop()
	_say("1b hands_on done=%s missions done=%s can_call=%s" % [inf.is_done("hands_on"), inf.done(), inf.can_call(1)])

	var phone = _heist.get_pay_phone()
	var p: Vector3 = phone.global_position
	var stand := Vector3(p.x - 1.2, 0.1, p.z)
	await _bot_cuts_phone(911, stand)
	_say("1c a bot cut the line: works=%s" % phone.works())
	await _teleport(stand)
	phone.request_interact(phone.interact_id)  # the repair comes first (a dead line carries no call)
	await get_tree().process_frame  # the sign updates in _process
	await get_tree().process_frame
	_say("1d spliced: works=%s sign=%s" % [phone.works(), phone.label().text.replace("\n", " / ")])
	phone.request_interact(phone.interact_id)
	var sting: Sting = _heist.get_sting()
	_say("1e the call: called=%s sting clock=%.1f" % [inf.called(), sting.clock()])
	await _wait(Sting.TELL_AT + 1.0)  # real time: the tell is part of the check
	_say("1f florist van parked=%s at %.1f s" % [sting.shown, sting.clock()])
	sting._clock = Sting.STING_SETUP - 0.3  # the other 50 s skipped
	await _wait(0.6)
	_say("1g sting in place=%s" % sting.in_place())

	await _grab_drawer()
	var levers: SaboteurLevers = _heist.get_levers()
	await _teleport(levers.HOOD_POS + Vector3(0, -0.9, 1.5))
	levers.request_interact("van_hood")
	_say("1h spark plug pulled: stalled=%s (%.0f s)" % [levers.stalled(), levers.stall_left])
	await _all_aboard()
	_heist.request_interact("van")
	_say("1i van while stalled: state=%s" % _state())
	while levers.stalled():
		await _wait(0.25)
	await _leave(1)
	_score("saboteur")


# --- 2. Left behind -----------------------------------------------------------------------

func _left_behind() -> void:
	await _begin(["face_time", "hands_on"])
	var inf: Informant = _heist.get_informant()
	var phone = _heist.get_pay_phone()
	var p: Vector3 = phone.global_position
	for id in inf.missions():
		inf._complete(id)  # done in heist 1: only the endings are new here
	await _teleport(Vector3(p.x - 1.2, 0.1, p.z))
	phone.request_interact(phone.interact_id)
	var sting: Sting = _heist.get_sting()
	sting._clock = Sting.STING_SETUP - 0.3
	await _wait(0.6)
	_say("2a called=%s sting in place=%s" % [inf.called(), sting.in_place()])
	await _grab_drawer()
	_heist.cash = maxi(_heist.cash, _heist.score_line())  # the rest of the haul skipped: a crew win needs the line
	_say("2b the haul: cash=$%d of $%d" % [_heist.cash, _heist.score_line()])
	# The crew catches on: Rook knocks the informant out, Ace ties them, in the van zone.
	var r: Node = get_tree().get_first_node_in_group("restraints")
	await _teleport(Vector3(1.5, 0.1, 5.5))
	_bots_beside(_me.global_position)
	_heist.get_punches()._hit_crew(911, 1, {"result": "ko", "seconds": 3.0})  # down first (the pick-up spec)
	await _wait(0.3)
	r._start_action(912, "tie", 1)
	await _wait(RestraintsScript.TIE_TIME + 0.4)
	_say("2c the crew tied the informant: tied=%s" % r.is_tied(1))
	for id: int in BOTS:
		_heist.get_player(id).global_position = Vector3(-1.0 + (id - 911) * 1.5, 0.1, 5.5)
	await _wait(0.1)
	await _leave(911)
	_score("crew")


# --- 3. SWAT ------------------------------------------------------------------------------

func _bank_wins() -> void:
	await _begin(["face_time", "hands_on"])
	for g in _heist.get_guards():
		if not g.police:
			g.process_mode = Node.PROCESS_MODE_DISABLED
	_heist.raise_alarm("dev informant run")
	_heist.time_left = 0.5
	while not _heist.is_assault() and _heist.is_active():
		await get_tree().physics_frame
	_say("3a alarm -> assault: state=%s" % _state())
	_heist.assault_left = 0.2  # the rest of the assault skipped
	_ended = {}
	var t := 0.0
	while _ended.is_empty() and t < 5.0:
		await _wait(0.1)
		t += 0.1
	_report()
	_score("none")


# --- Helpers ------------------------------------------------------------------------------

## Play again (after the first), start, and give the informant `missions`.
func _begin(missions: Array) -> void:
	if _heist.state != HeistScript.State.STAGING:
		await _wait(0.5)
		_heist.restart_heist()
		await _wait(0.3)
	_ended = {}
	_heist.start_heist()
	await _wait(0.5)
	var inf: Informant = _heist.get_informant()
	inf._missions.assign(missions)  # tonight's pair fixed, so the run is the same each time
	inf._tell()
	for g in _heist.get_guards():  # the guards look away: this checks the informant's rules
		if not g.police:
			g.global_position = Vector3(-14, 0, -21)
			g.process_mode = Node.PROCESS_MODE_DISABLED
	var roles := get_tree().get_first_node_in_group("roles")
	_heists += 1
	_say("heist %d: saboteur=%d missions=%s" % [_heists, roles.saboteur_id(), ", ".join(inf.missions())])


func _bots_beside(at: Vector3) -> void:
	var i := 0
	for id: int in BOTS:
		var b: Node3D = _heist.get_player(id)
		if b != null:
			b.global_position = at + Vector3(1.2 if i == 0 else -1.2, 0, 0.8)
		i += 1


## Bot `id` takes the bolt cutters off the rack and cuts the line from `stand`.
func _bot_cuts_phone(id: int, stand: Vector3) -> void:
	var cutters = _tool("bolt_cutters")
	var bot: Node3D = _heist.get_player(id)
	if cutters == null or bot == null:
		return
	cutters.carried_by = id
	bot.global_position = stand
	await get_tree().physics_frame
	var phone = _heist.get_pay_phone()
	Network.act_as_bot(id, func() -> void: phone.request_interact(phone.interact_id))
	cutters.carried_by = 0
	cutters.global_position = Vector3(stand.x, 0.3, stand.z + 1.0)


## The informant takes a cash drawer to the van: the van won't go empty.
func _grab_drawer() -> void:
	if _heist.carried_item(1) != null:
		_heist.request_drop()
	for it in _heist.get_items():
		if it.get("kind") == "drawer" and it.carried_by == 0:
			await _teleport(Vector3(it.global_position.x - 1.0, 0.1, it.global_position.z))
			_heist.request_interact("item:" + it.name)
			break
	await _teleport(Vector3(0, 0.1, 5.5))
	await _wait(0.3)
	_say("   a drawer aboard: cash=$%d" % _heist.cash)


func _all_aboard() -> void:
	await _teleport(Vector3(0, 0.1, 5.5))
	_bots_beside(_me.global_position)
	await get_tree().physics_frame


## `by` presses the van, and the ending is read.
func _leave(by: int) -> void:
	_ended = {}
	if by == 1:
		await _all_aboard()
		_heist.request_interact("van")
	else:
		Network.act_as_bot(by, func() -> void: _heist.request_interact("van"))
	var t := 0.0
	while _ended.is_empty() and t < 3.0:
		await _wait(0.1)
		t += 0.1
	_report()


func _report() -> void:
	_say("   ended: state=%s winner=%s escaped=%s ending=\"%s\"" % [
		_state(), _ended.get("winner", "?"), Array(_ended.get("escaped_ids", PackedInt32Array())),
		I18n.show(str(_ended.get("ending", "")))])


func _score(expected: String) -> void:
	var got: String = _ended.get("winner", "?")
	_say("winner=%s (expected %s)" % [got, expected])
	if got == expected:
		_results.append(expected)


# --- The client half ------------------------------------------------------------------------

## A joined client: stand by the host for the face time, then report the florist
## van and the phone's sign as this machine sees them.
static func start_client(parent: Node, heist: Node, players: Node) -> void:
	var run := DevInformantRun.new()
	run.name = "DevInformantRun"
	run._heist = heist
	parent.add_child(run)
	run._client(players)


func _client(players: Node) -> void:
	var saw_van := false
	var saw_sign := ""
	var t := 0.0
	var beside := 0.0  # seconds of the first heist spent by the host
	var was_active := false
	var first_over := false
	while t < 150.0 and not (saw_van and saw_sign != "" and first_over):
		var host: Node3D = players.get_node_or_null("1")
		_me = players.get_node_or_null(str(multiplayer.get_unique_id()))
		var active: bool = _heist.is_active()
		if was_active and not active:
			first_over = true  # heist 1 is over: the client stays where Play again puts it
		was_active = was_active or active
		if host != null and _me != null and active and not first_over:
			if beside < 8.0:
				_me.global_position = host.global_position + Vector3(0, 0, -1.5)  # the face time
				beside += 0.25
			elif not _heist.in_van_zone(_me.global_position):
				_me.global_position = Vector3(1.6, 0.1, 6.5)  # aboard: a short getaway needs everyone
		var sting: Sting = _heist.get_sting()
		if not saw_van and sting != null and sting._van != null and sting._van.visible:
			saw_van = true
			_say("client: the florist van parked at (%.1f, %.1f)" % [sting._van.global_position.x, sting._van.global_position.z])
		var phone = _heist.get_pay_phone()
		if saw_sign == "" and phone != null and phone.label() != null and "(spliced)" in phone.label().text:
			saw_sign = phone.label().text.replace("\n", " / ")
			_say("client: the phone's sign reads %s" % saw_sign)
		await _wait(0.25)
		t += 0.25
	_say("client: done van=%s sign=%s" % [saw_van, saw_sign != ""])
