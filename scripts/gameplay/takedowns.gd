class_name Takedowns
extends Node
## Takedowns (#184): knocking out guards and civilians, on its own key (F / LB).
## Spec: docs/superpowers/specs/2026-11-29-takedowns-phones-radios-design.md
##
## - Silent: from behind and unseen (you're outside their view cone, they aren't
##   suspicious of you), empty hands, SILENT_TIME. Nobody hears it.
## - The loud way is a punch since #332 (Punches: LMB with empty hands): it
##   ends in take_down(..., silent = false). Guards within NOISE_RADIUS come to
##   look, and civilians who see it panic and run for help. A silent attempt
##   that's noticed just fails.
## Either way the target is out cold for OUT_TIME, then wakes: a guard calls it
## in, a civilian runs. Tie them (Hostages) to keep them out. Alarmed guards
## can't be taken down, except one busy cuffing a crewmate (GuardCatch), who is
## out for Guard.ALARM_OUT_MAX.
##
## Host-timed like restraints: the player's machine calls request_action_start
## while F is held and request_action_end on release; the host re-checks every tick
## (a silent takedown fails if they turn and see you).

const NetUtil := preload("res://scripts/net_util.gd")

const SILENT_TIME := 1.5
const SILENT_RANGE := 1.5
## Frisking's reach (the name is from the loud takedown, gone since #332).
const BRUTE_RANGE := 1.8
const OUT_TIME := 45.0
const NOISE_RADIUS := 10.0
const SUSPICION_LIMIT := 0.5
## Mobile phones (#205): F on a held, tied or out-cold civilian searches them.
const FRISK_TIME := 1.0

var heist: Node

## Synced: actor peer id -> [kind ("silent"/"frisk"/"frisk_guard"), target, progress 0..1] (HUD).
var actions := {}

var _active := {}  # host: actor -> {kind, target, t}


func _ready() -> void:
	add_to_group("takedowns")
	NetUtil.add_sync(self, [".:actions"])


func reset() -> void:
	_active.clear()
	actions = {}


# --- What F offers ------------------------------------------------------------------------

## {prompt, kind, time, [hint]} for taking down `target` ("guard:<name>" or
## "civ:<name>"), or {} if `peer` can't. Safe on every peer (uses synced state).
func get_takedown(target: String, peer: int) -> Dictionary:
	if heist == null or not heist.is_active() or not heist.can_act(peer):
		return {}
	if heist.hands_full(peer):  # carrying, dragging, or both hands on the gold cart (#339)
		return {}
	var npc := _npc(target)
	var p: Node3D = heist.get_player(peer)
	if npc != null and p != null and npc is Civilian and npc.can_frisk() \
			and _flat(p.global_position, npc.global_position) <= BRUTE_RANGE:
		return {"prompt": "Frisk them", "kind": "frisk", "time": FRISK_TIME, "hint": "Someone here carries a phone"}
	# The job (#227): frisk the key card off the job's guard, out cold or held up.
	var job = heist.get_job() if heist.has_method("get_job") else null
	if npc != null and p != null and job != null and job.current.get("kind", "") == "frisk" \
			and npc.name == job.current.get("guard", "") and npc.is_out() and not job.frisked() \
			and _flat(p.global_position, npc.global_position) <= BRUTE_RANGE:
		return {"prompt": "Frisk him", "kind": "frisk_guard", "time": FRISK_TIME}
	# A guard with a key on him (the Grand Bank's checkpoint guard, #353), out cold, tied or held up.
	if npc != null and p != null and not npc is Civilian and npc.has_meta("carries") and npc.get("key_taken") != true \
			and (npc.is_down() or npc.get("tied") == true) and _flat(p.global_position, npc.global_position) <= BRUTE_RANGE:
		return {"prompt": "Frisk him", "kind": "frisk_guard", "time": FRISK_TIME, "hint": "He carries a key"}
	if npc == null or p == null or not _can_be_taken_down(npc):
		return {}
	var d := _flat(p.global_position, npc.global_position)
	if d > BRUTE_RANGE:
		return {}
	if d <= SILENT_RANGE and not _notices(npc, p):
		return {"prompt": "Take down quietly", "kind": "silent", "time": SILENT_TIME}
	return {}  # seen: no quiet way (the loud way is a punch since #332: Punches)


func hold_status(peer: int) -> Dictionary:
	var a = actions.get(peer)
	if a == null:
		return {}
	if a[0] == "frisk" or a[0] == "frisk_guard":
		return {"prompt": "Frisking…", "progress": a[2]}
	if a[0] == "silent":
		return {"prompt": "Taking them down…", "progress": a[2]}
	return {"prompt": "Taking them down (loud)…", "progress": a[2]}


@rpc("any_peer", "call_local", "reliable")
func request_action_start(target: String) -> void:
	if not multiplayer.is_server():
		return
	var actor := _sender()
	_active.erase(actor)
	if not heist.move_ok(actor):
		return  # #255
	var info := get_takedown(target, actor)
	if not info.is_empty():
		_active[actor] = {"kind": info.kind, "target": target, "t": 0.0}


@rpc("any_peer", "call_local", "reliable")
func request_action_end() -> void:
	if multiplayer.is_server():
		_active.erase(_sender())
		_publish()


# --- Host --------------------------------------------------------------------------------

func _physics_process(delta: float) -> void:
	if multiplayer.is_server():
		_host_step(delta)


func _host_step(delta: float) -> void:
	if heist == null or not heist.is_active():
		if not _active.is_empty():
			_active.clear()
			_publish()
		return
	for actor in _active.keys():
		var a: Dictionary = _active[actor]
		var info := get_takedown(a.target, actor)
		# Still possible, and (for a silent one) still unseen.
		if info.is_empty() or info.kind != a.kind and (a.kind in ["silent", "frisk", "frisk_guard"] or info.kind in ["frisk", "frisk_guard"]):
			_active.erase(actor)
			continue
		a.t += delta
		if a.t >= _time_of(a.kind):
			_active.erase(actor)
			if a.kind == "frisk":
				_frisk(actor, a.target)
			elif a.kind == "frisk_guard":
				_frisk_guard(actor, a.target)
			else:
				take_down(actor, a.target, a.kind == "silent")
	_publish()


## Host: `target` ("guard:<name>"/"civ:<name>") is out cold. Loud (a punch,
## #332) also makes noise and panics witnesses. `push`: the velocity their limp
## body (#409) sets off with (a punch's swing).
func take_down(actor: int, target: String, silent: bool, push := Vector3.ZERO) -> void:
	var npc := _npc(target)
	if npc == null:
		return
	npc.knock_out(OUT_TIME, push)
	print("[heist] %s taken down (%s)" % [npc.name, "silent" if silent else "loud"])
	heist.heist_event.emit("takedown", {"by": actor, "target": target, "silent": silent})
	if silent:
		return
	heist.make_noise(npc.global_position, NOISE_RADIUS)
	# Anyone who sees it happen panics and runs for help.
	for c in heist.get_civilians():
		if c == npc or c.inert or c.is_restrained() or c.is_out() or heist.is_alarm():
			continue
		if c.can_see_point(npc.global_position + Vector3.UP):
			c.witness = 1.0
			c.reporting_on = actor
			c.cstate = Civilian.CState.RUN


## Host (#205): search a civilian; a phone they had is gone.
func _frisk(actor: int, target: String) -> void:
	var c = _npc(target)
	if c == null or not c is Civilian:
		return
	var found: bool = c.frisk()
	if c.has_meta("carries") and heist.level.has_method("frisked"):
		heist.level.frisked(c, actor)  # a key or badge on them (the Grand Bank's staff, #353)
	print("[heist] %s frisked: %s" % [c.name, "a phone" if found else "nothing"])
	heist.heist_event.emit("frisked", {"by": actor, "civilian": str(c.name), "found": found})


## Host: frisked the job's guard (#227): the key card drops at his feet.
func _frisk_guard(actor: int, target: String) -> void:
	var g := _npc(target)
	if g != null and heist.get_job():
		heist.get_job().drop_frisk_item(g, actor)
	if g != null and heist.level.has_method("frisked"):
		heist.level.frisked(g, actor)  # a level's keys on its people (the Grand Bank's)


static func _time_of(kind: String) -> float:
	match kind:
		"silent":
			return SILENT_TIME
	return FRISK_TIME


func _publish() -> void:
	var out := {}
	for actor in _active:
		var a: Dictionary = _active[actor]
		out[actor] = [a.kind, a.target, clampf(a.t / _time_of(a.kind), 0.0, 1.0)]
	if out != actions:
		actions = out


# --- Helpers ---------------------------------------------------------------------------------

func _npc(target: String) -> Node3D:
	if heist == null or heist.get("level") == null:
		return null
	if target.begins_with("guard:"):
		for g in heist.get_guards():  # officers too (#226)
			if is_instance_valid(g) and g.name == target.substr(6):
				return g
	elif target.begins_with("civ:"):
		for c in heist.get_civilians():
			if is_instance_valid(c) and c.name == target.substr(4):
				return c
	return null


func _can_be_taken_down(npc: Node3D) -> bool:
	if npc is Civilian:
		var c: Civilian = npc
		return not (c.is_out() or c.is_restrained() or c.inert)
	# A guard: awake, not tied, and not chasing (no takedowns during the alarm),
	# unless his hands are full cuffing someone (a rescue, GuardCatch).
	return not npc.is_out() and (not heist.is_alarm() or npc.is_busy())


## Does `npc` notice `p` (so a takedown can't be silent)?
func _notices(npc: Node3D, p: Node3D) -> bool:
	if npc is Civilian:
		var c: Civilian = npc
		if c.cstate in [Civilian.CState.WITNESS, Civilian.CState.RUN, Civilian.CState.CALL]:
			return true
		return c.can_see_point(p.global_position + Vector3(0, 1.2, 0))
	if npc.suspicion >= SUSPICION_LIMIT:
		return true
	var forward: Vector3 = -npc.global_basis.z
	var to: Vector3 = p.global_position - npc.global_position
	forward.y = 0.0
	to.y = 0.0
	return to.length() > 0.01 and rad_to_deg(forward.angle_to(to)) <= npc.VIEW_HALF_ANGLE


func _sender() -> int:
	if Network.bot_sender != 0:
		return Network.bot_sender
	var id := multiplayer.get_remote_sender_id()
	return id if id != 0 else multiplayer.get_unique_id()


## Flat distance, or INF across floors (storeys).
static func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x, a.z).distance_to(Vector2(b.x, b.z)) if Storey.same(a, b) else INF
