class_name Punches
extends Node
## Punching (#332; spec docs/superpowers/specs/2026-12-01-cartoon-crew-punch-design.md §3, §5b).
## LMB with empty hands (player.gd) asks the host; the host owns the rest.
##
## - A guard or civilian is knocked out like the old loud takedown (Takedowns:
##   OUT_TIME, noise, witnesses panic). During the alarm a guard only staggers
##   (ALARM_STAGGER), and police officers always just stagger (OFFICER_STAGGER):
##   briefly down, the taser's pattern.
## - A crewmate staggers (CREW_STAGGER: can't act, walks, drops what they carry,
##   whatever they were doing ends, a grab they had breaks). A second hit within
##   COMBO_WINDOW knocks them out for CREW_KO. Once a stagger wears off, crew
##   punches do nothing for STAGGER_GAP; once up from a knock-out, for
##   KO_IMMUNITY. Nobody can keep a teammate down.
## - The punch lands WINDUP after the request (a step back dodges it), on the
##   first thing within REACH of the aim, in plain sight. One per COOLDOWN.
## - Only free, masked players with empty hands punch. Nobody hits someone who's
##   already down: tied, out cold, caught, cowering, held.

const NetUtil := preload("res://scripts/net_util.gd")

const COOLDOWN := 0.6
const WINDUP := 0.15
const REACH := 1.6
const RADIUS := 0.35
const BODY_R := 0.35  # a target's own width, added to the sweep
const CREW_STAGGER := 1.2
const CREW_KO := 3.0
const COMBO_WINDOW := 4.0
const KO_IMMUNITY := 6.0
const ALARM_STAGGER := 1.5
const OFFICER_STAGGER := 1.0
const CREW_NOISE := 4.0
## After a stagger wears off, crew punches do nothing this long, and after a
## knock-out KO_IMMUNITY: a griefer can't keep a teammate down (review fix).
const STAGGER_GAP := 1.0
## A crewmate knocked out stays out while carried (#411), up to this long in all.
const CARRIED_KO_MAX := 10.0
## Jump taps that wriggle a carried, knocked-out crewmate free (the guard-grab's bucket).
const WRIGGLE_TAPS := 8
## A knocked-out NPC's limp body (#409) sets off along the punch this fast (m/s), and up.
const KNOCK_SPEED := 3.0
const KNOCK_LIFT := 1.0

var heist: Node

## Synced: peer -> seconds left staggered / knocked out (the host counts them
## down; other peers only read who's in them).
var staggered := {}
var knocked_out := {}

# Host only
var _clock := 0.0
var _pending: Array = []  # [{peer, aim, t}]
var _cool := {}  # puncher -> seconds left
var _last_hit := {}  # victim -> _clock of the last crew hit
var _immune := {}  # victim -> seconds of KO immunity left
var _hits := {}  # victim -> crew hits taken (tests, heist log)
var _ko_since := {}  # victim -> _clock when knocked out (#411: the carried cap)
var _wriggles := {}  # victim -> wriggle taps while carried (#411)
var _tap_bucket := {}  # victim -> [tokens, time (s)]: GuardCatch's rate limit (K15)


func _ready() -> void:
	add_to_group("punches")
	NetUtil.add_sync(self, [".:staggered", ".:knocked_out"])
	_dev_punch.call_deferred()  # after game.gd has applied the dev flags


## --dev-punch-after (#332, tools/session_check.sh F): once in a heist with a
## body, wait, mask up, then punch the nearest other player twice (a stagger,
## then a knock-out), through the normal request.
func _dev_punch() -> void:
	if Network.dev_punch_after <= 0.0:
		return
	var me_id := multiplayer.get_unique_id()
	while heist == null or not heist.is_active() or heist.get_player(me_id) == null:
		await get_tree().create_timer(0.5).timeout
	await get_tree().create_timer(Network.dev_punch_after).timeout
	if heist.is_unmasked(me_id):
		heist.request_mask_up.rpc_id(1)
		await get_tree().create_timer(1.5).timeout
	for i in 2:
		var me: Node3D = heist.get_player(me_id)
		var best: Node3D = null
		for p in heist.get_players():
			if p != me and (best == null or p.global_position.distance_to(me.global_position) < best.global_position.distance_to(me.global_position)):
				best = p
		if me != null and best != null:
			print("[punch] dev: punching %s" % best.name)
			request_punch.rpc_id(1, best.global_position - me.global_position)
		await get_tree().create_timer(COOLDOWN + 0.3).timeout
	if Network.dev_carry and multiplayer.is_server():
		await _dev_carry(me_id)


## --dev-carry (#411, tools/session_check.sh D2): the host picks up the player it
## knocked out, walks 4 m and throws them, through the host's own rules.
func _dev_carry(me_id: int) -> void:
	var limp: LimpBodies = heist.get_limp_bodies()
	var me: Node3D = heist.get_player(me_id)
	var body: LimpBody = null
	for i in 20:
		for b in limp.all():
			if limp.character_for(b) != me:
				body = b
		if body != null and body.at_rest():
			break
		await get_tree().create_timer(0.2).timeout
	if body == null or me == null:
		print("[limp] dev: nobody to carry")
		return
	me.global_position = body.rest_point() + Vector3(0, 0.05, 1.0)
	me.rotation = Vector3.ZERO
	await get_tree().physics_frame
	limp.pick_up(me_id, body)
	print("[limp] dev: carrying %s: %s" % [limp.character_for(body).name, body.carried_by == me_id])
	for i in 40:  # 4 m in 1.3 s
		me.global_position += Vector3(0, 0, -0.1)
		await get_tree().physics_frame
	limp.throw(me_id)
	print("[limp] dev: threw %s" % limp.character_for(body).name)


func is_staggered(peer: int) -> bool:
	return staggered.has(peer)


func is_knocked_out(peer: int) -> bool:
	return knocked_out.has(peer)


func hits_on(peer: int) -> int:
	return _hits.get(peer, 0)


## What a punch does (pure): {result: "ko"|"stagger", seconds}. `kind` is
## "guard", "civilian" or "crew"; `hits_recent` counts crew hits in the window.
static func resolve(kind: String, alarmed: bool, officer: bool, hits_recent: int, immune: bool) -> Dictionary:
	match kind:
		"guard":
			if officer:
				return {"result": "stagger", "seconds": OFFICER_STAGGER}
			if alarmed:
				return {"result": "stagger", "seconds": ALARM_STAGGER}
			return {"result": "ko", "seconds": Takedowns.OUT_TIME}
		"civilian":
			return {"result": "ko", "seconds": Takedowns.OUT_TIME}
	if immune:
		return {"result": "none", "seconds": 0.0}
	if hits_recent >= 1:
		return {"result": "ko", "seconds": CREW_KO}
	return {"result": "stagger", "seconds": CREW_STAGGER}


## Any peer -> host: I punched along `aim`.
@rpc("any_peer", "call_local", "reliable")
func request_punch(aim: Vector3) -> void:
	if multiplayer.is_server():
		punch(_sender(), aim)


## Host -> everyone: `peer` is swinging (their copy plays the punch right away).
@rpc("authority", "call_local", "unreliable")
func _show_swing(peer: int) -> void:
	if heist == null:
		return
	var p: Node3D = heist.get_player(peer)
	var crew := p.get_node_or_null("ToonCrew") if p != null else null
	if crew != null and not p.is_multiplayer_authority():
		crew.toon.punch_now(randf() < 0.5)


## Host: `peer` punches along `aim` (lands after WINDUP, if still allowed).
func punch(peer: int, aim: Vector3) -> void:
	if heist == null or not heist.is_active() or _cool.get(peer, 0.0) > 0.0:
		return
	_cool[peer] = COOLDOWN  # refused punches count too
	if not can_punch(peer) or not aim.is_finite():
		return
	_pending.append({"peer": peer, "aim": aim, "t": WINDUP})
	if _online():
		_show_swing.rpc(peer)


## Host: may `peer` throw a punch now?
func can_punch(peer: int) -> bool:
	if heist.get_player(peer) == null or not heist.can_act(peer) or heist.hands_full(peer):
		return false
	var hs = heist.get_hostages()
	if hs != null and str(hs.actions.get(peer, [""])[0]) == "grab_civ":
		return false  # a hand on a hostage
	if heist.has_method("pushing_truck") and heist.pushing_truck(peer):
		return false
	return true  # someone in your arms is hands_full


func reset() -> void:
	staggered = {}
	knocked_out = {}
	_pending.clear()
	_cool.clear()
	_last_hit.clear()
	_immune.clear()
	_hits.clear()
	_ko_since.clear()
	_wriggles.clear()
	_tap_bucket.clear()


func _physics_process(delta: float) -> void:
	if multiplayer.is_server():
		_host_step(delta)


func _host_step(delta: float) -> void:
	_clock += delta
	for k in _cool.keys():
		_cool[k] -= delta
		if _cool[k] <= 0.0:
			_cool.erase(k)
	for k in _immune.keys():
		_immune[k] -= delta
		if _immune[k] <= 0.0:
			_immune.erase(k)
	_count_down(staggered, false, delta)
	_count_down(knocked_out, true, delta)
	_forget_wriggles()
	for i in range(_pending.size() - 1, -1, -1):
		var p: Dictionary = _pending[i]
		p.t -= delta
		if p.t <= 0.0:
			_pending.remove_at(i)
			_land(p.peer, p.aim)


## Host: wriggles count per carry: put down (or never carried), the tally starts
## again, so 7 taps in one pair of arms don't make the next carry a 1-tap escape.
func _forget_wriggles() -> void:
	if _wriggles.is_empty():
		return
	var limp = heist.get_limp_bodies() if heist != null and heist.has_method("get_limp_bodies") else null
	for k in _wriggles.keys():
		var p: Node3D = heist.get_player(int(k)) if heist != null else null
		if limp == null or p == null or not limp.carried_by_anyone(p):
			_wriggles.erase(k)


## Pure (#411): a knock-out's seconds left after `delta`. It holds while the
## crewmate is carried (or being tied from the floor, Restraints), but never
## once they've been out CARRIED_KO_MAX in all.
static func ko_left(left: float, carried: bool, out_for: float, delta: float) -> float:
	if carried and out_for < CARRIED_KO_MAX:
		return left
	return left - delta


func _count_down(table: Dictionary, ko: bool, delta: float) -> void:
	var gone: Array = []
	var limp = heist.get_limp_bodies() if ko and heist != null and heist.has_method("get_limp_bodies") else null
	var restraints = get_tree().get_first_node_in_group("restraints") if ko and is_inside_tree() else null
	if restraints != null and not restraints.has_method("being_tied"):
		restraints = null
	for k in table:
		if ko:
			var p: Node3D = heist.get_player(k)
			var carried: bool = limp != null and p != null and limp.carried_by_anyone(p)
			if not carried and restraints != null:
				carried = restraints.being_tied(int(k))  # tied from the floor: they stay down for it
			table[k] = ko_left(table[k], carried, _clock - float(_ko_since.get(k, _clock)), delta)
		else:
			table[k] -= delta
		if table[k] <= 0.0:
			gone.append(k)
	if gone.is_empty():
		return
	var d := table.duplicate()
	for k in gone:
		d.erase(k)
		if ko:
			_immune[k] = KO_IMMUNITY
			_last_hit.erase(k)  # a fresh start: the next hit is a stagger
			_ko_since.erase(k)
			_wriggles.erase(k)
			print("[punch] %d is up again" % k)
		elif not knocked_out.has(k):
			_immune[k] = STAGGER_GAP
	if ko:
		knocked_out = d
	else:
		staggered = d


## Host: the punch lands (or whiffs) after the wind-up.
func _land(peer: int, aim: Vector3) -> void:
	if not heist.is_active() or not can_punch(peer):
		return
	var t := punch_target(peer, aim)
	if t.is_empty():
		heist.heist_event.emit("punched", {"by": peer, "target": "", "kind": "whiff", "result": "none"})
		return
	var r: Dictionary
	match t.kind:
		"crew":
			var victim: int = t.id
			var recent := 1 if _last_hit.has(victim) and _clock - float(_last_hit[victim]) <= COMBO_WINDOW else 0
			r = resolve("crew", false, false, recent, _immune.has(victim))
			if r.result != "none":
				_hit_crew(peer, victim, r, aim)
		"guard":
			r = resolve("guard", heist.is_alarm(), heist.has_method("is_officer") and heist.is_officer(t.node), 0, false)
			_hit_npc(peer, t, r, aim)
		"limp":
			r = {"result": "shove", "seconds": 0.0}  # a limp body goes flying; nobody's more out (#409)
			heist.get_limp_bodies().punch(t.node, aim)
			heist.make_noise(t.node.global_position, CREW_NOISE)  # a thump guards come to look at
		_:
			r = resolve("civilian", false, false, 0, false)
			_hit_npc(peer, t, r, aim)
	print("[punch] %d punched %s: %s" % [peer, t.target, r.result])
	var data := {"by": peer, "target": t.target, "kind": t.kind, "result": r.result}
	if t.kind == "crew":
		data["victim"] = t.id  # sounds and effects find the player by id
	heist.heist_event.emit("punched", data)


func _hit_crew(_by: int, victim: int, r: Dictionary, aim := Vector3.ZERO) -> void:
	_last_hit[victim] = _clock
	_hits[victim] = _hits.get(victim, 0) + 1
	interrupt(victim)
	heist.drop_item_of(victim)
	if r.result == "ko":
		var s := staggered.duplicate()
		s.erase(victim)
		staggered = s
		var k := knocked_out.duplicate()
		k[victim] = r.seconds
		knocked_out = k
		_ko_since[victim] = _clock
		_wriggles.erase(victim)
		var limp = heist.get_limp_bodies() if heist.has_method("get_limp_bodies") else null
		var vp: Node3D = heist.get_player(victim)
		if limp != null and vp != null:
			limp.go_limp(vp, knock_push(aim))  # flat out as a limp body (#411)
	else:
		var s2 := staggered.duplicate()
		s2[victim] = r.seconds
		staggered = s2
	var p: Node3D = heist.get_player(victim)
	if p != null:
		heist.make_noise(p.global_position, CREW_NOISE)


## Any peer -> host: a Jump tap from a knocked-out crewmate being carried (#411).
@rpc("any_peer", "call_local", "reliable")
func request_wriggle() -> void:
	if multiplayer.is_server():
		wriggle(_sender())


## Host: one wriggle from `peer`, carried (knocked out, or awake in someone's
## arms; never while tied: they work the ropes loose first, Restraints).
## WRIGGLE_TAPS of them (no faster than a human taps) drop them off the carrier
## and they get up (a knock-out ends, with KO_IMMUNITY). `now` (s) for tests; -1 = the clock.
func wriggle(peer: int, now := -1.0) -> void:
	var limp = heist.get_limp_bodies() if heist != null and heist.has_method("get_limp_bodies") else null
	var p: Node3D = heist.get_player(peer) if heist != null else null
	if limp == null or p == null or not limp.carried_by_anyone(p) or limp.tied(p):
		return
	if now < 0.0:
		now = Time.get_ticks_msec() / 1000.0
	var b: Array = _tap_bucket.get(peer, [GuardCatch.TAP_BURST, now])
	var tokens := minf(GuardCatch.TAP_BURST, float(b[0]) + (now - float(b[1])) * GuardCatch.TAP_RATE)
	if tokens < 1.0:
		_tap_bucket[peer] = [tokens, now]
		return  # faster than any human taps (K15)
	_tap_bucket[peer] = [tokens - 1.0, now]
	_wriggles[peer] = int(_wriggles.get(peer, 0)) + 1
	if int(_wriggles[peer]) < WRIGGLE_TAPS:
		return
	print("[punch] %d wriggled free" % peer)
	var body = limp.body_for(p)
	if body != null and body.carried_by != 0:
		limp.drop(body.carried_by)
	if not knocked_out.has(peer):
		limp.wake(p)  # awake in their arms: straight back on their feet
		_wriggles.erase(peer)
		heist.heist_event.emit("wriggled_free", {"id": peer})
		return
	var k := knocked_out.duplicate()
	k.erase(peer)
	knocked_out = k
	_immune[peer] = KO_IMMUNITY
	_last_hit.erase(peer)
	_ko_since.erase(peer)
	_wriggles.erase(peer)
	heist.heist_event.emit("wriggled_free", {"id": peer})


## How many wriggle taps `peer` has made (tests, the HUD).
func wriggles_of(peer: int) -> int:
	return int(_wriggles.get(peer, 0))


## Host: `victim` stumbles for `seconds` without a punch (a trip, #337): what
## they were doing stops, they drop what they carry, and they wobble (the
## stagger: no actions, slow). No noise, no hit counted. `at`: where they
## really are (a remote player's own position), if known.
func stumble(victim: int, seconds: float, at := Vector3.INF) -> void:
	if not multiplayer.is_server() or knocked_out.has(victim):
		return
	interrupt(victim)
	heist.drop_item_of(victim, at)
	var s := staggered.duplicate()
	s[victim] = maxf(seconds, float(s.get(victim, 0.0)))
	staggered = s


func _hit_npc(by: int, t: Dictionary, r: Dictionary, aim := Vector3.ZERO) -> void:
	var push := knock_push(aim)  # the limp body sets off along the swing (#409)
	if r.result == "ko":
		heist.get_takedowns().take_down(by, t.target, false, push)
	else:
		t.node.knock_out(r.seconds, push)


## The velocity a punch along `aim` gives the body it knocks out (#409). Pure.
static func knock_push(aim: Vector3) -> Vector3:
	var flat := Vector3(aim.x, 0, aim.z)
	if flat.length() < 0.0001 or not flat.is_finite():
		return Vector3.ZERO
	return flat.normalized() * KNOCK_SPEED + Vector3.UP * KNOCK_LIFT


## Host: whatever `peer` was doing stops (a grab they had breaks).
func interrupt(peer: int) -> void:
	var r := get_tree().get_first_node_in_group("restraints")
	if r != null:
		r._end_action(peer)
	var hs = heist.get_hostages()
	if hs != null:
		hs._end(peer)
	var truck = HandTruck.of_peer(heist.level, peer) if heist.get("level") != null else null
	if truck != null:
		truck.let_go("punched")
	for n in [heist.get_takedowns(), heist.get_weapons() if heist.has_method("get_weapons") else null]:
		if n != null and n._active.has(peer):
			n._active.erase(peer)
			n._publish()


## Host: the first thing a punch from `peer` along `aim` hits: {kind, target,
## node, [id]} or {} for a whiff. A sweep of RADIUS out to REACH from the chest,
## flat, with nothing solid in the way.
func punch_target(peer: int, aim: Vector3) -> Dictionary:
	var me: Node3D = heist.get_player(peer)
	if me == null:
		return {}
	var dir := Vector3(aim.x, 0, aim.z)
	if dir.length_squared() < 0.0001:
		return {}
	dir = dir.normalized()
	var origin := me.global_position + Vector3(0, 1.2, 0)
	var best := {}
	var best_along := INF
	for c in _candidates(peer):
		var node: Node3D = c.node
		var to := node.global_position + Vector3(0, 1.0, 0) - origin
		if absf(to.y) > 1.3:
			continue
		var flat := Vector3(to.x, 0, to.z)
		var along := flat.dot(dir)
		if along <= 0.0 or along > REACH + BODY_R:
			continue
		if (flat - dir * along).length() > RADIUS + BODY_R or along >= best_along:
			continue
		if not _clear(origin, node.global_position + Vector3(0, 1.0, 0), me, node):
			continue
		best = c
		best_along = along
	return best


func _candidates(peer: int) -> Array:
	var out: Array = []
	var r := get_tree().get_first_node_in_group("restraints")
	for p in heist.get_players():
		var id: int = str(p.name).to_int()
		if id == peer or heist.get_player(id) == null or heist.is_cuffed(id) or is_knocked_out(id):
			continue
		if heist.has_method("is_nabbed") and heist.is_nabbed(id):
			continue  # in a guard's grip (#330): held by an NPC
		if r != null and r.is_tied(id):
			continue
		if "escaped_ids" in heist and id in heist.escaped_ids:
			continue
		out.append({"kind": "crew", "target": "player:%d" % id, "node": p, "id": id})
	for g in heist.get_guards():
		if is_instance_valid(g) and not g.is_out() and not g.get("surrendered"):
			out.append({"kind": "guard", "target": "guard:" + g.name, "node": g})
	for c: Civilian in heist.get_civilians():  # the training mannequin only in Field training (#280)
		if is_instance_valid(c) and not (c.is_out() or c.is_restrained() or c.surrendered or c.cstate == Civilian.CState.PANIC
				or (c.inert and heist.get("training_extras") != true)):
			out.append({"kind": "civilian", "target": "civ:" + c.name, "node": c})
	var limp = heist.get_limp_bodies() if heist.has_method("get_limp_bodies") else null
	if limp != null:
		for b: LimpBody in limp.all():  # knocked-out bodies: a punch sends them flying (#409)
			var who: Node3D = limp.character_for(b)
			if b.carried_by == 0 and who != null and who != heist.get_player(peer):
				out.append({"kind": "limp", "target": "limp:" + str(who.name), "node": b})
	return out


func _clear(from: Vector3, to: Vector3, me: Node3D, target: Node3D) -> bool:
	var q := PhysicsRayQueryParameters3D.create(from, to, DoorSwing.SIGHT_MASK)
	var ex: Array[RID] = []
	for n in [me, target]:
		if n is CollisionObject3D:
			ex.append((n as CollisionObject3D).get_rid())
	q.exclude = ex
	var hit := get_viewport().get_world_3d().direct_space_state.intersect_ray(q)
	return hit.is_empty()


func _online() -> bool:
	var mp := multiplayer.multiplayer_peer
	return mp != null and not (mp is OfflineMultiplayerPeer)


func _sender() -> int:
	if Network.bot_sender != 0:
		return Network.bot_sender
	var id := multiplayer.get_remote_sender_id()
	return id if id != 0 else multiplayer.get_unique_id()
