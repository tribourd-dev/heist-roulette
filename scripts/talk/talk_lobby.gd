extends Node
## --talk-lobby (host, #383): the small bank's lobby set up for talking to its
## NPCs (spec §7). On top of --one-more-thing (layout 0, no saboteur, casing,
## everyone by the statue): the guards walk the back offices instead of the
## hall, the cameras are off, the teller faces the hall, and the old witness
## meter never fills (NPCs here answer through talk; the meter would send them
## running for a guard before anyone said a word).
##
## --dev-talk-host: also plays the host's half of the `talk_lobby` scenario
## (a joined client plays the other half, tools/talk_check.sh): the second,
## conflicting story to the concierge, the parrot account at the teller while
## the client talks to the janitor out of earshot, then waits for the client's
## group shout and silent statue lift, and prints every NPC's memory.
## Prints "[talk-lobby] ..." lines.

const HeistScript := preload("res://scripts/gameplay/heist.gd")
## Where the hall's guards walk instead (the back offices).
const OFFICE_BEAT: Array[Vector3] = [Vector3(-12.4, 0, -12), Vector3(-12.4, 0, -20.5), Vector3(-4, 0, -20.5), Vector3(-4, 0, -12)]
## The teller faces the hall at an angle.
const TELLER_YAW := 2.83
const HOST_STORY := "Good evening! I'm the new night janitor, and I've come to collect my mop."
const HOST_PARROT := "I'd like to open a savings account for my parrot, please."

var _game: Node
var _heist: Node
var _players: Node
var _scripted := false
var _set_for := -1
var _lines := {}  # npc name -> lines seen (host)
var _said_ready := false


static func start(game: Node, heist: Node, players: Node) -> void:
	if game.has_node("TalkLobby"):
		return
	var n: Node = load("res://scripts/talk/talk_lobby.gd").new()
	n.name = "TalkLobby"
	n._game = game
	n._heist = heist
	n._players = players
	n._scripted = Network.dev_talk_host
	game.add_child(n)
	if Network.dev_orders_host:
		load("res://scripts/talk/orders_check.gd").start(game, heist, players)  # spoken orders (#383)


func _ready() -> void:
	process_physics_priority = 60  # after the civilians' own think
	var net := _net()
	if net != null:
		net.line_received.connect(func(_u: int, path: NodePath, _v: String, _t: String, a: String, _tg: String) -> void:
			if a == "filler":
				return  # a stopgap while the model thinks, not an answer
			var who := TalkLog.npc_name(path)
			_lines[who] = int(_lines.get(who, 0)) + 1)
	if _scripted:
		_host_script()


func _net() -> TalkNet:
	return _heist.get_node_or_null("TalkNet") as TalkNet if _heist != null else null


func _director() -> TalkDirector:
	return _heist.get_node_or_null("TalkDirector") as TalkDirector if _heist != null else null


func _physics_process(_delta: float) -> void:
	if _heist == null or not multiplayer.is_server() or _heist.level == null:
		return
	if _heist.is_active() and _set_for != _heist.layout_seed + 1000 * int(_heist.state):
		_set_for = _heist.layout_seed + 1000 * int(_heist.state)
		_set_up()
	for c: Civilian in _heist.get_civilians():
		if is_instance_valid(c) and c.cstate == Civilian.CState.WITNESS:
			c.witness = minf(c.witness, 0.45)  # never full: they talk instead (below "witnessed" too)
	var d := _director()
	if not _said_ready and d != null and d.brain != null and d.brain.is_ready():
		_said_ready = true
		print("[talk-lobby] brain ready: %s" % d.brain.brain_name())


func _set_up() -> void:
	_heist.cameras_on = false
	for g: Node3D in _heist.level.guards:
		var in_hall := false
		for w: Vector3 in g.waypoints:
			if absf(w.y) < 1.0 and absf(w.x) < 15.0 and w.z > -10.0 and w.z < 0.5:
				in_hall = true
		if in_hall:
			g.waypoints = OFFICE_BEAT.duplicate()
			g.position = OFFICE_BEAT[0]
			g.net_position = g.position
	var t: Node3D = _heist.get_teller()
	if t != null:
		t.rotation.y = TELLER_YAW
	print("[talk-lobby] set: guards in the back offices, cameras off, teller facing the hall")


# --- The host's half of the talk_lobby scenario --------------------------------------

func _npc(n: String) -> Node3D:
	return _heist.level.find_child(n, true, false) as Node3D if _heist.level != null else null


func _me() -> Node3D:
	return _players.get_node_or_null("1") as Node3D


func _client() -> Node3D:
	for p in _heist.get_players():
		if p.name != "1":
			return p
	return null


func _wait(s: float) -> void:
	await get_tree().create_timer(s).timeout


func _until(cond: Callable, max_s: float) -> bool:
	var t := 0.0
	while t < max_s:
		if cond.call():
			return true
		await get_tree().physics_frame
		t += get_physics_process_delta_time()
	return cond.call()


func _place(pos: Vector3, face: Vector3) -> void:
	var me := _me()
	if me == null:
		return
	me.velocity = Vector3.ZERO
	me.global_position = pos
	var d := face - pos
	me.rotation.y = atan2(-d.x, -d.z)
	await get_tree().physics_frame
	await get_tree().physics_frame


func _has_claim(npc: String, peer: int, word: String) -> bool:
	var d := _director()
	if d == null or not d.minds.has(npc):
		return false
	for e in d.minds[npc].memories:
		if e.kind == NpcMind.CLAIM and int(e.source) == peer and (word == "" or str(e.text).to_lower().contains(word)):
			return true
	return false


func _host_script() -> void:
	if not await _until(func() -> bool: return _heist.is_active() and _me() != null and _npc("Concierge") != null, 60.0):
		print("[talk-lobby] FAIL: no heist")
		return
	if not await _until(func() -> bool: return _said_ready, 150.0):
		print("[talk-lobby] FAIL: the brain never got ready")
		return
	# Out of the way while the client walks up to the concierge.
	await _place(Vector3(5.0, 0.1, -4.0), Vector3(0, 0, -4))
	if not await _until(func() -> bool: return _client() != null, 120.0):
		print("[talk-lobby] FAIL: no client")
		return
	var cid: int = _client().name.to_int()
	print("[talk-lobby] client %d is in" % cid)
	# (a) The client tells the concierge one story; we tell him another.
	if not await _until(func() -> bool: return _has_claim("Concierge", cid, "") and int(_lines.get("Concierge", 0)) >= 1, 90.0):
		print("[talk-lobby] FAIL: the client never talked to the concierge")
		return
	print("[talk-lobby] phase=a host story")
	var con := _npc("Concierge")
	await _place(Vector3(2.8, 0.1, -3.2), con.global_position)
	await _wait(0.5)
	_net().say(HOST_STORY, con.get_path(), TalkNet.MODE_DIRECT)
	await _until(func() -> bool: return int(_lines.get("Concierge", 0)) >= 2, 60.0)
	# (b) The parrot at the teller while the client tells the janitor something else.
	print("[talk-lobby] phase=b host to the teller")
	var tel: Node3D = _heist.get_teller()
	await _place(Vector3(0.0, 0.1, -5.6), tel.global_position)
	await _until(func() -> bool: return _has_claim("Janitor", cid, ""), 60.0)
	await _wait(0.3)
	_net().say(HOST_PARROT, tel.get_path(), TalkNet.MODE_DIRECT)
	await _until(func() -> bool: return int(_lines.get("Teller", 0)) >= 1, 60.0)
	print("[talk-lobby] phase=c waiting for the client's shout")
	await _place(Vector3(6.0, 0.1, -3.0), Vector3(0, 0, -3))
	# (d) The client lifts and moves the statue; then everyone's memory.
	var statue := FounderStatue.of(_heist)
	if await _until(func() -> bool: return statue != null and statue.carried_by == cid, 150.0):
		print("[talk-lobby] phase=d the client lifted the statue")
	await _until(func() -> bool: return statue.carried_by == 0, 30.0)
	await _wait(2.0)
	_dump()
	print("[talk-lobby] done requests=%d lines=%d" % [TalkLog.requests, _director().lines_sent])
	await _until(func() -> bool: return _client() == null, 40.0)  # the client finishes its checks first
	await _wait(1.0)
	Network.leave_game()
	get_tree().quit()


## Every NPC's memory, as its prompt would render it.
func _dump() -> void:
	var d := _director()
	var keys: Array = d.minds.keys()
	keys.sort()
	for k: String in keys:
		var m: NpcMind = d.minds[k]
		print("[talk] dump npc=%s role=%s mood=%s suspicion=%s entries=%d" % [k, m.role, m.mood, JSON.stringify(m.suspicion), m.all_entries().size()])
		for e in m.all_entries():
			print("[talk] dump npc=%s %s %s" % [k, e.kind, NpcMind.render_entry(e, d._names(), d._npc_names())])
