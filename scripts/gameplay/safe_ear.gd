class_name SafeEar
extends Node
## Cracking a safe by ear (tools with personality). A child of heist.gd.
##
## No tool: put your ear to the dial (hold E). The dial turns for TURN_TIME,
## then a tumbler is about to drop: the timing gauge shows and a press in the
## gold catches the click (the tie's knot mechanic: judged on the listener's
## screen, the host owns the progress). TUMBLERS clicks open it; tumblers
## already set stay set if you let go. About 6-10 s in a quiet room.
##
## Noise ruins it: any noise within NOISE_RANGE of the safe (a teammate
## sprinting, a prop knocked over, a thrown thing landing, a running drill, a
## shout, a forced door) masks the click. The tumbler you were on starts
## over and the dial won't turn again for MASK_TIME. So the rest of the crew
## has to tiptoe and shut up.
##
## By hand (#637): a player's own machine says it turns the dial itself
## (`by_hand`, sent as the listening starts): then the host only turns it while
## they report turning it (`turn`, the mouse or the right stick, each tumbler the
## other way: right, left, right) within TURN_GRACE s. The host still times the
## turn (TURN_TIME of turning, never faster) and the click. Scripted actors (dev
## runs, bots) never say so, and the dial turns by itself for them as before.
## The dial panel (SafeDialPanel) shows the click on a waveform for players who
## can't hear it.
##
## Host-authoritative: the host runs the dial and decides what was heard;
## `safes` is synced for the prompts. Scripted actors (dev runs, tutorial bots)
## open it with a plain request_interact (Safe._use).

const NetUtil := preload("res://scripts/net_util.gd")

const TUMBLERS := 3
const TURN_TIME := 1.5       # seconds of dial before each click
const NOISE_RANGE := 6.0     # a noise this close to the safe masks the click
## Noises quieter than this (heist.make_noise's radius) don't count: a walk.
const MIN_NOISE := 3.5
const MASK_TIME := 1.2       # seconds the dial is lost for after a noise
## By hand: the dial keeps turning this long after the last report of turning it.
const TURN_GRACE := 0.3

var heist: Node

## Synced: safe id -> {set: tumblers caught, by: the listener (0 = nobody),
## phase: "turn" | "click", t: 0..1 of this turn, masked: bool}.
var safes := {}

## Host: safe id -> {set, by, phase, t, wait, masked}.
var _state := {}
var _clock := 0.0
## Host: carried things seen flying last tick (a landing is a noise).
var _flying := {}


func _ready() -> void:
	NetUtil.add_sync(self, [".:safes"])
	if heist != null and heist.has_signal("noise_made"):
		heist.noise_made.connect(on_noise)


## Host: a fresh heist.
func reset() -> void:
	_state.clear()
	_flying.clear()
	safes = {}


# --- Offers (every peer) ------------------------------------------------------------

## What holding E on `safe` offers `peer`.
func offer(safe: Safe, peer: int) -> Dictionary:
	var id := safe.interact_id
	var listener := int(safes.get(id, {}).get("by", 0))
	if listener != 0 and listener != peer:
		return {"prompt": "Shh! Someone is listening to the dial", "time": 0.0, "info_only": true}
	var out := {"prompt": "Put your ear to the dial", "time": TURN_TIME, "hold_action": "listen:" + id,
		"hint": "Noise nearby drowns the clicks"}
	if heist.carried_tool(peer) == "drill":
		out.merge({"hint": "Too thick to drill. Listen to it."}, true)
	return out


## What the HUD shows the listener: {} when not listening, else {prompt,
## progress, [knot]} (`knot`: the gauge is up, a press is a try).
func hold_status(peer: int) -> Dictionary:
	for id: String in safes:
		var s: Dictionary = safes[id]
		if int(s.get("by", 0)) != peer:
			continue
		var caught := int(s.get("set", 0))
		var out := {"prompt": "Turning the dial… listen", "progress": clampf((caught + float(s.get("t", 0.0))) / TUMBLERS, 0.0, 1.0),
			"dial": dial_dir(caught), "safe": id, "masked": bool(s.get("masked", false)), "set": caught}
		if s.get("hand", false):  # by hand (#637): which way
			if dial_dir(caught) > 0:  # the panel's arrow and the mouse or stick do the rest
				out.merge({"prompt": "Turn the dial right and listen"}, true)
			else:
				out.merge({"prompt": "Turn the dial left and listen"}, true)
		if s.get("masked", false):
			out.merge({"prompt": "Too noisy! You lost the click"}, true)
		elif s.get("phase", "turn") == "click":
			out.merge({"prompt": "A tumbler! Press {interact} when the needle is in the gold",
				"knot": "%s:%d" % [id, caught], "progress": float(caught + 1) / TUMBLERS}, true)
		return out
	return {}


# --- Host ---------------------------------------------------------------------------

## Host: `peer` put their ear to it ("listen:<safe id>").
func start(peer: int, kind: String) -> void:
	if not multiplayer.is_server() or heist == null or not heist.is_active():
		return
	var id := kind.get_slice(":", 1)
	var safe := _safe(id)
	stop(peer)
	if safe == null or safe.open or offer(safe, peer).get("hold_action", "") != kind or not _can_reach(peer, safe):
		return
	if not _state.has(id):
		_state[id] = {"set": 0, "by": 0, "phase": "turn", "t": 0.0, "wait": 0.0, "masked": 0.0}
	var st: Dictionary = _state[id]
	st.by = peer
	st.phase = "turn"
	st.t = 0.0
	st.hand = false
	st.turned = -100.0
	_publish()


## Which way tumbler `set` turns: 1 right, -1 left. Pure.
static func dial_dir(set_count: int) -> int:
	return 1 if set_count % 2 == 0 else -1


## Host: `peer`, listening, turns the dial by hand from now on (#637).
func by_hand(peer: int) -> void:
	for st: Dictionary in _state.values():
		if int(st.by) == peer:
			st.hand = true
			_publish()


## Host: `peer` reports turning the dial `dir` (1 right, -1 left). Only the
## tumbler's own direction turns it.
func turn(peer: int, dir: int) -> void:
	for st: Dictionary in _state.values():
		if int(st.by) == peer and dir == dial_dir(int(st.set)):
			st.turned = _now()


## Host: the dial's own clock, advanced by host_step (the turn's time is its time).
func _now() -> float:
	return _clock


## Host: `peer` took their ear away. Tumblers already caught stay caught.
func stop(peer: int) -> void:
	for id: String in _state:
		var st: Dictionary = _state[id]
		if int(st.by) == peer:
			st.by = 0
			st.phase = "turn"
			st.t = 0.0
			_publish()


## Host: the listener pressed at the click (`hit`: in the gold on their screen).
func press(peer: int, hit: bool) -> void:
	if not multiplayer.is_server():
		return
	for id: String in _state.keys():
		var st: Dictionary = _state[id]
		if int(st.by) != peer or st.phase != "click":
			continue
		st.phase = "turn"
		st.t = 0.0
		st.turned = -100.0  # the next tumbler turns from a fresh turn of the hand (its own way)
		if not hit:
			heist.heist_event.emit("safe_click_missed", {"by": peer, "safe": id})
		else:
			st.set = int(st.set) + 1
			heist.heist_event.emit("safe_click", {"by": peer, "safe": id})
			if int(st.set) >= TUMBLERS:
				_state.erase(id)
				_safe(id).cracked(peer)
		_publish()
		return


## Host: a noise at `point` (heist.make_noise's `radius`). Close enough to a
## safe someone is listening to, the click is lost.
## `through_walls` false (a muffled noise: a shout, a clatter): a wall between
## it and the safe keeps it off the click (#340).
func on_noise(point: Vector3, radius: float, through_walls := true) -> void:
	if not multiplayer.is_server() or radius < MIN_NOISE:
		return
	for id: String in _state:
		var st: Dictionary = _state[id]
		var safe := _safe(id)
		if int(st.by) == 0 or safe == null or not Storey.hears(point, safe.global_position, NOISE_RANGE):
			continue
		if not through_walls and _walled_off(point, safe):
			continue
		var fresh: bool = float(st.masked) <= 0.0
		st.masked = MASK_TIME
		st.phase = "turn"
		st.t = 0.0
		if fresh:
			heist.heist_event.emit("safe_click_masked", {"by": int(st.by), "safe": id})
			_publish()


func _physics_process(delta: float) -> void:
	if heist == null or not multiplayer.is_server() or _state.is_empty():
		return
	if not heist.is_active():
		reset()
		return
	host_step(delta)


## Host: one tick (public for tests).
func host_step(delta: float) -> void:
	_clock += delta
	var listening := false
	for id: String in _state.keys():
		var st: Dictionary = _state[id]
		var safe := _safe(id)
		if safe == null or safe.open:
			_state.erase(id)  # the keyholder opened it meanwhile
			continue
		if int(st.by) != 0 and not _can_reach(int(st.by), safe):
			stop(int(st.by))
		if int(st.by) == 0:
			continue
		listening = true
		if float(st.masked) > 0.0:
			st.masked = float(st.masked) - delta
			continue  # can't hear a thing
		if st.phase == "turn":
			if bool(st.get("hand", false)) and _now() - float(st.get("turned", -100.0)) > TURN_GRACE:
				continue  # by hand, and the hand is still: the dial doesn't turn
			st.t = float(st.t) + delta
			if st.t >= TURN_TIME:
				st.phase = "click"
				st.wait = 0.0
		else:
			st.wait = float(st.wait) + delta
			if st.wait > SkillChecks.KNOT_WAIT + SkillChecks.KNOT_GRACE:
				press(int(st.by), false)  # it dropped while they dithered
	if listening:
		_listen_for_others()
	else:
		_flying.clear()
	_publish()


## Host: noises nobody reports through make_noise: a teammate sprinting past
## (masked or not: unmasked footsteps aren't the guards' business, but the
## dial doesn't care) and a thrown thing coming down.
func _listen_for_others() -> void:
	var listeners := {}
	for st: Dictionary in _state.values():
		listeners[int(st.by)] = true
	for p: Node3D in heist.get_players():
		if not listeners.has(p.name.to_int()) and p.get("gait") != null and int(p.get("gait")) == Footsteps.GAIT_SPRINT:
			on_noise(p.global_position, Footsteps.SPRINT_RADIUS)
	var now := {}
	for it in heist.get_items():
		if it.flying:
			now[it] = true
		elif _flying.has(it):
			on_noise(it.global_position, Footsteps.SPRINT_RADIUS)
	_flying = now


func _walled_off(point: Vector3, safe: Safe) -> bool:
	if not is_inside_tree():
		return false
	var q := PhysicsRayQueryParameters3D.create(point + Vector3(0, 1.0, 0), safe.global_position, DoorSwing.SIGHT_MASK)
	q.exclude = [safe.get_rid()]
	return not get_viewport().get_world_3d().direct_space_state.intersect_ray(q).is_empty()


func _safe(id: String) -> Safe:
	return heist.level.obstacles.get(id) as Safe if heist != null and heist.level != null else null


func _can_reach(peer: int, safe: Safe) -> bool:
	var p: Node3D = heist.get_player(peer)
	return p != null and heist.can_act(peer) and heist.move_ok(peer) and safe.in_reach(p.global_position)


func _publish() -> void:
	var out := {}
	for id: String in _state:
		var st: Dictionary = _state[id]
		out[id] = {"set": int(st.set), "by": int(st.by), "phase": str(st.phase),
			"t": snappedf(float(st.t) / TURN_TIME, 0.1) if st.phase == "turn" else 0.0, "masked": float(st.masked) > 0.0,
			"hand": bool(st.get("hand", false))}
	if out != safes:
		safes = out
