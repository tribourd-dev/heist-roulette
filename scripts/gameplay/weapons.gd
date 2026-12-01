class_name Weapons
extends Node
## Weapons: the pistol and the taser, from the van rack, used with F (the
## takedown key: with a weapon in hand there's no takedown). Spec:
## docs/superpowers/specs/2026-11-29-weapons-design.md. Nobody gets hurt.
##
## - Pistol, aimed at a person within PISTOL_RANGE: hold them up (HOLD_UP_TIME).
##   A civilian, or a guard who isn't chasing (or is busy cuffing a crewmate,
##   GuardCatch: then for at most Guard.ALARM_OUT_MAX), surrenders for SURRENDER_TIME
##   (out of the game like out cold, "HANDS UP"); tie them to keep them.
## - Pistol, aimed at nobody: a warning shot (SHOT_TIME, SHOT_COOLDOWN). In
##   stealth it raises the alarm; civilians near it cower; chasing guards near
##   it take cover for COVER_TIME.
## - Taser, aimed at a person within TASER_RANGE: out cold (TASE_OUT_TIME, or
##   TASE_CHASE_TIME for a chasing guard). TASER_CHARGES per heist; guards within
##   TASE_NOISE hear the crackle.
##
## Same small API as Takedowns (get_takedown, hold_status, request_action_start /
## end, actions), so the player's F channel asks one, then the other.

const NetUtil := preload("res://scripts/net_util.gd")

const PISTOL_RANGE := 8.0
const TASER_RANGE := 7.0
const HOLD_UP_TIME := 0.6
const SHOT_TIME := 0.3
const TASE_TIME := 0.3
const SURRENDER_TIME := 20.0
const TASE_OUT_TIME := 30.0
const TASE_CHASE_TIME := 10.0
const SHOT_COOLDOWN := 8.0
const PANIC_RADIUS := 20.0
const COVER_RADIUS := 12.0
const COVER_TIME := 4.0
const TASE_NOISE := 6.0
const TASER_CHARGES := 3
## How far off-centre (degrees) the crosshair may be and still pick someone.
const AIM_HALF_ANGLE := 7.0
## Aiming down sights (#267): a tighter pick and a little more reach.
const ADS_HALF_ANGLE := 3.5
const ADS_REACH := 2.0
const SHOTS_ALARM_TEXT := "Shots fired!"
const WEAPON_IDS: Array[String] = ["pistol", "taser"]

var heist: Node

## Synced: actor -> [kind ("hold_up"/"shot"/"tase"), target, progress 0..1].
var actions := {}

var _active := {}  # host: actor -> {kind, target, t}
var _cooldown := {}  # host: actor -> seconds until the next warning shot


func _ready() -> void:
	add_to_group("interaction_providers")  # for aim_target() only
	add_to_group("weapons")
	NetUtil.add_sync(self, [".:actions"])


func reset() -> void:
	_active.clear()
	_cooldown.clear()
	actions = {}


# --- Aim (every peer) ------------------------------------------------------------------------

## A person under the crosshair within the weapon's range: "guard:<n>" / "civ:<n>".
## With the pistol and nobody there: "shot:" (a warning shot). "" without a weapon.
func aim_target(peer: int, eye: Vector3, forward: Vector3) -> String:
	if heist == null or not heist.is_active():
		return ""
	var tool: String = heist.carried_tool(peer)
	if not tool in WEAPON_IDS:
		return ""
	var reach := reach_for(peer, tool)
	var best := ""
	var best_angle := ADS_HALF_ANGLE if _aiming(peer) else AIM_HALF_ANGLE
	for n in _people():
		var chest: Vector3 = n.global_position + Vector3(0, 1.0, 0)
		var to := chest - eye
		if to.length() > reach + 0.5:
			continue
		var a := rad_to_deg(forward.angle_to(to))
		if a <= best_angle and _clear(eye, chest):
			best_angle = a
			best = _id_of(n)
	if tool == "pistol":
		# The keyholder (teller / manager) answers "open the vault" (#267).
		var k: Node3D = heist.get_teller() if heist.has_method("get_teller") else null
		if k != null and is_instance_valid(k) and k.visible:
			var chest: Vector3 = k.global_position + Vector3(0, 1.0, 0)
			var to := chest - eye
			var a := rad_to_deg(forward.angle_to(to))
			if to.length() <= reach + 0.5 and a <= best_angle and _clear(eye, chest):
				best = str(k.get("interact_id"))
	if best == "" and tool == "pistol":
		return "shot:"
	return best


## How far `peer`'s weapon reaches: a little farther while aiming down sights.
func reach_for(peer: int, tool: String) -> float:
	var base := PISTOL_RANGE if tool == "pistol" else TASER_RANGE
	return base + (ADS_REACH if _aiming(peer) else 0.0)


func _aiming(peer: int) -> bool:
	var p: Node3D = heist.get_player(peer) if heist != null else null
	return p != null and (p.get("aiming") == true)


## The E channel never offers anything here: weapons are on F.
func get_interaction(_target: String, _peer: int) -> Dictionary:
	return {}


# --- What F offers -----------------------------------------------------------------------------

## {prompt, kind, time, [hint]} for using the weapon `peer` holds on `target`, or {}.
func get_takedown(target: String, peer: int) -> Dictionary:
	if heist == null or not heist.is_active() or not heist.can_act(peer):
		return {}
	var tool: String = heist.carried_tool(peer)
	if not tool in WEAPON_IDS:
		return {}
	var p: Node3D = heist.get_player(peer)
	if p == null:
		return {}
	var npc := _npc(target)
	if npc == null and _is_keyholder(target):
		return {}  # the keyholder answers the hold-up lines, not F (#267)
	if tool == "taser":
		if _item(peer) == null or _item(peer).charges <= 0:
			return {}
		if npc != null and _can_tase(npc) and _in_reach(p, npc, reach_for(peer, tool)):
			return {"prompt": "Tase them", "kind": "tase", "time": TASE_TIME}
		return {}
	if npc != null and _can_hold_up(npc) and _in_reach(p, npc, reach_for(peer, tool)):
		return {"prompt": "Hold them up", "kind": "hold_up", "time": HOLD_UP_TIME}
	if npc != null:
		return {}  # someone the pistol can't hold up (out cold, tied, chasing): no shot either
	if _cooldown.get(peer, 0.0) > 0.0:
		return {}
	var info := {"prompt": "Fire a warning shot", "kind": "shot", "time": SHOT_TIME}
	if heist.state == heist.State.CASING:
		info["hint"] = tr("It sets off the alarm")
	return info


func hold_status(peer: int) -> Dictionary:
	var a = actions.get(peer)
	if a == null:
		return {}
	match a[0]:
		"hold_up":
			return {"prompt": "\"Hands up!\"", "progress": a[2]}
		"tase":
			return {"prompt": "Tasing…", "progress": a[2]}
	return {"prompt": "Firing…", "progress": a[2]}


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


# --- Host --------------------------------------------------------------------------------------

func _physics_process(delta: float) -> void:
	if multiplayer.is_server():
		_host_step(delta)


func _host_step(delta: float) -> void:
	for peer in _cooldown.keys():
		_cooldown[peer] = maxf(0.0, _cooldown[peer] - delta)
	if heist == null or not heist.is_active():
		if not _active.is_empty():
			_active.clear()
			_publish()
		return
	for actor in _active.keys():
		var a: Dictionary = _active[actor]
		var info := get_takedown(a.target, actor)
		if info.is_empty() or info.kind != a.kind:
			_active.erase(actor)
			continue
		a.t += delta
		if a.t >= _time_of(a.kind):
			_active.erase(actor)
			_use(actor, a.kind, a.target)
	_publish()


func _use(actor: int, kind: String, target: String) -> void:
	match kind:
		"hold_up":
			var npc := _npc(target)
			var lines = get_tree().get_first_node_in_group("holdup_lines") if is_inside_tree() else null
			if lines != null:
				lines.hands_up(actor, npc)  # the same "Hands up!", answered in character (#267)
			else:
				npc.surrender(SURRENDER_TIME)
			print("[heist] %s held up %s" % [actor, npc.name])
			heist.heist_event.emit("held_up", {"by": actor, "target": target})
		"tase":
			var npc := _npc(target)
			_item(actor).charges -= 1
			var chasing: bool = npc is not Civilian and heist.is_alarm()
			npc.knock_out(TASE_CHASE_TIME if chasing else TASE_OUT_TIME)
			heist.make_noise(npc.global_position, TASE_NOISE)
			_fired(actor, "tase")
			print("[heist] %s tased %s" % [actor, npc.name])
			heist.heist_event.emit("tased", {"by": actor, "target": target, "chasing": chasing})
		"shot":
			_warning_shot(actor)


## Host: a warning shot said from the hold-up lines (#267). False on cooldown.
func warning_shot(actor: int) -> bool:
	if heist == null or not heist.is_active() or heist.carried_tool(actor) != "pistol" 			or _cooldown.get(actor, 0.0) > 0.0:
		return false
	_warning_shot(actor)
	return true


func _warning_shot(actor: int) -> void:
	_cooldown[actor] = SHOT_COOLDOWN
	_fired(actor, "shot")
	var p: Node3D = heist.get_player(actor)
	var at: Vector3 = p.global_position if p != null else Vector3.ZERO
	print("[heist] %s fired a warning shot" % actor)
	heist.heist_event.emit("warning_shot", {"by": actor})
	if heist.state == heist.State.CASING:
		heist.raise_alarm(SHOTS_ALARM_TEXT, actor)
	for c in heist.get_civilians():
		if is_instance_valid(c) and not (c.inert or c.is_out() or c.is_restrained()) \
				and c.global_position.distance_to(at) <= PANIC_RADIUS:
			c.cstate = Civilian.CState.PANIC
	for g in heist.get_guards():  # officers too (#226)
		if is_instance_valid(g) and not g.is_out() and g.global_position.distance_to(at) <= COVER_RADIUS:
			g.take_cover(COVER_TIME)


func _publish() -> void:
	var out := {}
	for actor in _active:
		var a: Dictionary = _active[actor]
		out[actor] = [a.kind, a.target, clampf(a.t / _time_of(a.kind), 0.0, 1.0)]
	if out != actions:
		actions = out


## Host: tell every peer `actor` fired, for the kick and the muzzle flash.
func _fired(actor: int, kind: String) -> void:
	if is_inside_tree() and multiplayer.has_multiplayer_peer():
		_show_fired.rpc(actor, kind)


@rpc("authority", "call_local", "reliable")
func _show_fired(actor: int, kind: String) -> void:
	var p: Node3D = heist.get_player(actor) if heist != null else null
	if p != null and p.has_method("on_fired"):
		p.on_fired(kind)


# --- Helpers -----------------------------------------------------------------------------------

## Public for the hold-up lines (#267).
func can_hold_up(npc: Node3D) -> bool:
	return _can_hold_up(npc)


## `npc` is within `peer`'s weapon reach (aiming counts) and in clear sight of `p`.
func reachable(peer: int, p: Node3D, npc: Node3D) -> bool:
	return _in_reach(p, npc, reach_for(peer, heist.carried_tool(peer)))


func npc(target: String) -> Node3D:
	return _npc(target)


func _is_keyholder(target: String) -> bool:
	var k: Node3D = heist.get_teller() if heist != null and heist.has_method("get_teller") else null
	return k != null and is_instance_valid(k) and target == str(k.get("interact_id"))


static func _time_of(kind: String) -> float:
	match kind:
		"hold_up":
			return HOLD_UP_TIME
		"tase":
			return TASE_TIME
	return SHOT_TIME


func _can_hold_up(npc: Node3D) -> bool:
	if npc is Civilian:
		var c: Civilian = npc
		return not (c.inert or c.is_out() or c.is_restrained())
	# A guard warning you is facing you and ready: no hold-up (else spotted ->
	# hold-up would always beat the warning; the taser still works).
	# A guard busy cuffing a crewmate (GuardCatch) can be held up even in the alarm.
	if not npc.is_out() and npc.has_method("is_busy") and npc.is_busy():
		return true
	return not npc.is_out() and not heist.is_alarm() and float(npc.get("warning")) <= 0.0


func _can_tase(npc: Node3D) -> bool:
	if npc is Civilian:
		var c: Civilian = npc
		return not (c.inert or c.is_out() or c.is_restrained())
	return not npc.is_out()


func _in_reach(p: Node3D, npc: Node3D, reach: float) -> bool:
	var eye := p.global_position + Vector3(0, 1.5, 0)
	var chest := npc.global_position + Vector3(0, 1.0, 0)
	return eye.distance_to(chest) <= reach + 0.5 and _clear(eye, chest)


## Nothing solid (world layer) between the two points.
func _clear(a: Vector3, b: Vector3) -> bool:
	if not is_inside_tree():
		return true
	return get_viewport().world_3d.direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(a, b, 1)).is_empty()


func _people() -> Array:
	var out: Array = []
	if heist == null or heist.get("level") == null:
		return out
	for g in heist.get_guards():  # officers too (#226)
		if is_instance_valid(g):
			out.append(g)
	for c in heist.get_civilians():
		if is_instance_valid(c):
			out.append(c)
	return out


func _id_of(n: Node3D) -> String:
	return ("civ:" if n is Civilian else "guard:") + n.name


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


func _item(peer: int):
	return heist.carried_item(peer)


func _sender() -> int:
	if Network.bot_sender != 0:
		return Network.bot_sender
	var id := multiplayer.get_remote_sender_id()
	return id if id != 0 else multiplayer.get_unique_id()
