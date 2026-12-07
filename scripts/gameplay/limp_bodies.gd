class_name LimpBodies
extends Node
## Knocked-out bodies (spec docs/superpowers/specs/2026-12-03-ko-ragdoll-design.md,
## plan docs/superpowers/plans/2026-12-03-ko-ragdoll.md): anyone out cold goes
## limp as a LimpBody that can be shoved, punched and blown about, and gets up
## where it lies. Lives under heist.gd ("LimpBodies"); the bodies live in the
## level, named "Limp_<character>", the same on every peer.
##
## Host-authoritative:
## - go_limp() spawns the body on every peer (an RPC, like the police's
##   officers) where the character stood, toppling over (and along a punch).
## - While it's limp the character's brain is parked (its own is_limp() check)
##   and the host keeps the character at the floor under the body, so every
##   rule that asks where the character is (bodies found, ties, labels)
##   gets the body's place.
## - Picking up (hold T, spec docs/superpowers/specs/2026-12-06-pick-up-design.md):
##   anyone limp, or anyone tied (a civilian, a guard, a player), is carried in
##   front of you. A tied person who isn't limp gets a *held* body for it: the
##   same body, flagged `held` (no knock-out of its own). It never wakes while
##   carried, except an NPC untied in your arms; put down or thrown, it gets up
##   where it comes to rest, still tied. Players wriggle out (Punches.wriggle).
## - Once the character's own knock-out is over (or `seconds` ran out), it
##   wakes when the body has come to rest, or WAKE_WAIT s later at most, on the
##   navmesh nearest where the body lies (wake_point).
## - A player walking into a body shoves it; punches and the thermal charge's
##   blast push it.
## Tying a limp NPC wakes the body first (it's tied where it lay).

const LimpBodyScript := preload("res://scripts/gameplay/limp_body.gd")

## Seconds a body that's still moving may keep someone down after their knock-out ends.
const WAKE_WAIT := 3.0
## A shove sets the body moving this many times as fast as the player walks into it.
const SHOVE := 1.2
## A player's capsule radius, for overlapping a body.
const PLAYER_R := 0.4
## Slower than this (m/s) a player doesn't shove anything.
const SHOVE_MIN := 0.5
## Faster than this (m/s) it's a teleport, not a walk.
const SHOVE_MAX := 15.0
## A position change after more than this long (s), or longer than SHOVE_STEP (m), isn't a walk.
const SHOVE_GAP := 0.15
const SHOVE_STEP := 1.0
## Going limp: the sack tips over at this spin (rad/s), the way it's pushed (or backwards).
const TOPPLE_SPIN := 3.0
## A punch on a body: this fast along the swing, and this much up (m/s).
const PUNCH_SPEED := 4.5
const PUNCH_LIFT := 2.0
## A body landing faster than this (m/s) thuds: a noise of that many metres, clamped.
const THUD_SPEED := 3.0
const THUD_MIN := 2.0
const THUD_MAX := 6.0
## Hold T this long on someone limp or tied to pick them up (#410, pick-up spec).
const PICKUP_TIME := 0.6
## A thrown body flies at this share of an item's throw (heavier).
const THROW_SCALE := 0.6
## A thrown body can bonk someone for this long, or until it comes to rest.
const THROWN_FOR := 2.0
## How far (flat) the navmesh may be from where a body lies, to wake there.
const WAKE_REACH := 6.0

var heist: Node

var _bodies := {}  # character -> LimpBody (every peer)
var _info := {}  # character -> {seconds, t, over_t, held} (host)
var _last_player_pos := {}  # player -> position last tick (host: shove speeds)


var _log_t := 0.0  # --log: seconds since the last [limp] lines


func _ready() -> void:
	add_to_group("limp_bodies")
	_dev_limp.call_deferred()  # after game.gd has applied the dev flags


## --dev-limp=N (host): once the heist runs, knock out N NPCs, guards first.
func _dev_limp() -> void:
	if Network.dev_limp <= 0:
		return
	while heist == null or not heist.is_active():
		await get_tree().create_timer(0.5).timeout
	if not multiplayer.is_server():
		return
	await get_tree().create_timer(1.0).timeout
	var rng := RandomNumberGenerator.new()
	rng.seed = 409
	var who: Array = []
	who.append_array(heist.get_guards())
	who.append_array(heist.get_civilians())
	var n := 0
	for c: Node3D in who:
		if n >= Network.dev_limp:
			break
		if not is_instance_valid(c) or c.is_out() or (c is Civilian and ((c as Civilian).inert or (c as Civilian).is_restrained())):
			continue
		var a := rng.randf() * TAU
		c.knock_out(600.0, Vector3(cos(a), 0.0, sin(a)) * rng.randf_range(1.0, 4.0))
		n += 1
	print("[limp] dev: knocked out %d" % n)


## --log: every peer prints where each body is once a second (the two-machine check).
func _process(delta: float) -> void:
	if multiplayer.is_server() and heist != null:
		_shoves(delta)
	if not Network.dev_log_positions or _bodies.is_empty():
		return
	_log_t += delta
	if _log_t < 1.0:
		return
	_log_t = 0.0
	for b in all():
		var c := character_for(b)
		var p := b.global_position
		var held := ""
		var carrier: Node3D = heist.get_player(b.carried_by) if b.carried_by != 0 and heist != null else null
		if carrier != null:  # in someone's arms: where, as this peer sees it (the pick-up spec)
			var rel: Vector3 = carrier.global_basis.inverse() * (p - carrier.global_position)
			held = " carried by %d ahead=%.2f up=%.2f" % [b.carried_by, -rel.z, rel.y]  # i18n-ignore (a --log line)
		print("[limp] %s body at (%.2f, %.2f, %.2f)%s%s" % [c.name if c != null else b.name, p.x, p.y, p.z, " rest" if b.asleep else "", held])


# --- Queries (every peer) -----------------------------------------------------------------

## Untyped: the host's loops ask with keys whose character may have been freed.
func body_for(character) -> LimpBody:
	if character == null or not is_instance_valid(character) or not _bodies.has(character):
		return null
	var b = _bodies[character]
	return b if is_instance_valid(b) and b.is_inside_tree() else null


func character_for(body: LimpBody) -> Node3D:
	if body == null or not is_instance_valid(body):
		return null
	var c = body.character
	return c if c != null and is_instance_valid(c) else null


func all() -> Array[LimpBody]:
	var out: Array[LimpBody] = []
	for c in _bodies.keys():
		var b := body_for(c)
		if b != null:
			out.append(b)
	return out


# --- Host ---------------------------------------------------------------------------------

## Host: `character` goes limp where it stands, pushed by `push` (a velocity,
## m/s, added to its own). `seconds` >= 0 wakes it after that long whatever its
## own timer says (a tumble, Part 3's knock-downs); -1 follows its knock-out.
## Returns the body (the one it already had, pushed again), or null if it can't.
func go_limp(character: Node3D, push := Vector3.ZERO, seconds := -1.0) -> LimpBody:
	if not multiplayer.is_server() or character == null or not character.is_inside_tree() \
			or heist == null or heist.get("level") == null or _restrained(character):
		return null
	var b := body_for(character)
	if b == null:
		var yaw: float = character.global_rotation.y
		# Stood up in the character's own capsule (never inside a wall), head up.
		var xf := Transform3D(Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, -PI / 2.0),
			character.global_position + Vector3(0, LimpBody.HEIGHT / 2.0 + 0.02, 0))
		_spawn.rpc(heist.get_path_to(character), xf)
		b = body_for(character)
		if b == null:
			return null
		var was = character.get("velocity")
		if was is Vector3 and (was as Vector3).is_finite():
			b.linear_velocity = was
		# It tips over the way it's pushed (backwards without a push).
		var flat := Vector3(push.x, 0, push.z)
		var dir := flat.normalized() if flat.length() > 0.05 else Basis(Vector3.UP, yaw).z
		b.angular_velocity = Vector3.UP.cross(dir) * TOPPLE_SPIN
		_info[character] = {"seconds": seconds, "t": 0.0, "over_t": 0.0, "held": false}
		var at: Vector3 = character.global_position
		print("[limp] %s limp at (%.1f, %.1f)" % [character.name, at.x, at.z])
	elif _info.has(character):
		# Already limp: a knock-out takes over a short limp; a short one adds to a short one.
		var info: Dictionary = _info[character]
		if seconds < 0.0:
			info.seconds = -1.0
		elif float(info.seconds) >= 0.0:
			info.seconds = maxf(float(info.seconds), float(info.t) + seconds)
		info.over_t = 0.0
	if push != Vector3.ZERO:
		b.push(push * b.mass)
	return b


## Host: `character` gets up now, on the navmesh nearest where its body lies
## (`snap` false: right where it lies, e.g. being tied). Returns where (its own
## position if it wasn't limp).
func wake(character: Node3D, snap := true) -> Vector3:
	var b := body_for(character)
	if b == null:
		_info.erase(character)
		return character.global_position if character != null and is_instance_valid(character) else Vector3.ZERO
	if b.carried_by != 0:
		drop(b.carried_by)  # waking in someone's arms: put down on their side of any wall first
	var rest := b.rest_point()
	var point := wake_point(heist.level if heist != null else null, rest) if snap else rest
	var then: Callable = _info.get(character, {}).get("then", Callable())
	_info.erase(character)
	_despawn.rpc(str(b.name))
	var peer := player_id(character)
	if peer != 0:
		# A player (#411): their own machine owns their movement. It's put back
		# where the body lay, and the host takes the jump for a respawn.
		_grace(peer)
		_wake_player.rpc(peer, point, character.global_rotation.y)
	elif character.has_method("wake_at"):
		character.wake_at(point)
	else:
		character.global_position = point
	print("[limp] %s woke at (%.1f, %.1f)" % [character.name, point.x, point.z])
	if then.is_valid():
		then.call(point)
	return point


## Host: is `character` limp on a timer of its own (a tumble, a knock-down), not out cold?
func timed(character: Node3D) -> bool:
	return float(_info.get(character, {}).get("seconds", -1.0)) >= 0.0


## Host: once `character` (limp now) is up again, call `then(point)` (a
## knock-down's get-up, #416). Replaces any earlier one; dropped on Play again.
func when_up(character: Node3D, then: Callable) -> void:
	if _info.has(character):
		_info[character].then = then


## The peer id of `c` if it's a player (a crewmate, a tutorial bot), else 0.
func player_id(c: Node3D) -> int:
	if c == null or heist == null or not heist.has_method("get_player"):
		return 0
	var id := str(c.name).to_int()
	return id if id != 0 and heist.get_player(id) == c else 0


## Host: the jumps a limp player's position makes aren't teleports (MoveGuard).
func _grace(peer: int) -> void:
	var mw = heist.get_node_or_null("MoveWatch") if heist != null else null
	if mw != null and mw.has_method("grace"):
		mw.grace(peer)


## Every peer: `peer` gets up at `pos` (only their own machine moves them).
@rpc("authority", "call_local", "reliable")
func _wake_player(peer: int, pos: Vector3, yaw: float) -> void:
	if heist == null:
		return
	var p: Node3D = heist.get_player(peer)
	if p != null and p.is_multiplayer_authority() and p.has_method("respawn"):
		p.respawn(pos, yaw)
		print("[limp] %d woke at (%.2f, %.2f)" % [peer, pos.x, pos.z])


## Host: a player at `player` moving at `velocity` shoves any body their capsule overlaps.
func shove_from(player: Node3D, velocity: Vector3) -> void:
	var flat_v := Vector3(velocity.x, 0, velocity.z)
	var speed := flat_v.length()
	if player == null or speed < SHOVE_MIN or speed > SHOVE_MAX or not flat_v.is_finite():
		return  # standing still, or a teleport (a respawn), not a walk
	var dir := flat_v / speed
	var at: Vector3 = player.global_position
	for b in all():
		if b.carried_by != 0 or b.held:
			continue
		var dy := b.global_position.y - at.y
		if dy < -0.5 or dy > 1.8:
			continue  # a floor apart (or under their feet on the stairs below)
		var half: Vector3 = b.global_basis.z * (LimpBody.HEIGHT / 2.0 - LimpBody.RADIUS)
		var near := _closest_flat(at, b.global_position - half, b.global_position + half)
		var gap := Vector2(near.x - at.x, near.z - at.z)
		if gap.length() > PLAYER_R + LimpBody.RADIUS:
			continue
		if gap.length() > 0.01 and Vector2(dir.x, dir.z).dot(gap.normalized()) <= 0.0:
			continue  # walking away from it
		var target := speed * SHOVE
		var now := b.linear_velocity.dot(dir)
		if now < target:
			b.push(dir * (target - now) * b.mass)


## Host: a punch from `peer` along `aim` landed on `body`: it goes flying.
func punch(body: LimpBody, aim: Vector3) -> void:
	var flat := Vector3(aim.x, 0, aim.z)
	if body == null or flat.length() < 0.0001:
		return
	body.push((flat.normalized() * PUNCH_SPEED + Vector3.UP * PUNCH_LIFT) * body.mass)


# --- Carrying and throwing (#410) ------------------------------------------------------

## The limp body an aim target names ("guard:<name>", "civ:<name>", "limp:<name>"), or null.
func body_for_target(target: String) -> LimpBody:
	var n := target.get_slice(":", 1)
	if n == "" or not (target.begins_with("guard:") or target.begins_with("civ:") or target.begins_with("limp:")
			or target.begins_with("player:")):
		return null
	for b in all():
		var c := character_for(b)
		if c != null and str(c.name) == n:
			return b
	return null


## The body `peer` carries in their arms, or null. Every peer (carried_by is synced).
func carried_by(peer: int) -> LimpBody:
	if peer == 0:
		return null
	for b in all():
		if b.carried_by == peer:
			return b
	return null


## Is someone carrying `character`'s body?
func carried_by_anyone(character: Node3D) -> bool:
	var b := body_for(character)
	return b != null and b.carried_by != 0


## The colliders of characters whose bodies are being carried: the aim ray looks past them.
func carried_rids() -> Array[RID]:
	var out: Array[RID] = []
	for b in all():
		var c := character_for(b)
		if b.carried_by != 0 and c is CollisionObject3D:
			out.append((c as CollisionObject3D).get_rid())
	return out


## What holding T on `body` offers `peer`: {prompt, time}, or {} (hands full, carried already, their own body).
func offer(peer: int, body: LimpBody) -> Dictionary:
	if body == null or body.carried_by != 0 or heist == null or not heist.is_active() or not heist.can_act(peer):
		return {}
	if heist.hands_full(peer) or character_for(body) == heist.get_player(peer):
		return {}
	return {"prompt": tr("Pick them up"), "time": PICKUP_TIME}


## What holding T on aim target `target` offers `peer`: someone limp, or
## someone tied ("civ:", "guard:", "player:"). {prompt, time} or {}.
func offer_target(peer: int, target: String) -> Dictionary:
	var b := body_for_target(target)
	if b != null:
		return offer(peer, b)
	var c := character_for_target(target)
	if c == null or not tied(c) or heist == null or not heist.is_active() or not heist.can_act(peer):
		return {}
	if heist.hands_full(peer) or c == heist.get_player(peer):
		return {}
	return {"prompt": tr("Pick them up"), "time": PICKUP_TIME}


## Host: `peer` picks up whoever `target` names, limp or tied (hold and range
## already checked). Returns whether they now carry them.
func pick_up_target(peer: int, target: String) -> bool:
	if offer_target(peer, target).is_empty():
		return false
	var b := body_for_target(target)
	if b == null:
		b = _held_body(character_for_target(target))
	if b == null:
		return false
	pick_up(peer, b)
	return b.carried_by == peer


## Host: `peer` lifts `body` in front of them (range and hold already checked).
func pick_up(peer: int, body: LimpBody) -> void:
	if offer(peer, body).is_empty():
		return
	body.let_go()
	body.set_carried(peer)
	var c := character_for(body)
	print("[limp] %d picked up %s" % [peer, c.name if c != null else body.name])
	heist.heist_event.emit("body_picked_up", {"by": peer, "who": str(c.name) if c != null else ""})


## Host: a held body for tied `character` (who isn't limp): no knock-out of its own.
func _held_body(character: Node3D) -> LimpBody:
	if character == null or not multiplayer.is_server() or heist == null or heist.get("level") == null:
		return null
	var yaw: float = character.global_rotation.y
	var xf := Transform3D(Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, -PI / 2.0),
		character.global_position + Vector3(0, LimpBody.HEIGHT / 2.0 + 0.02, 0))
	_spawn.rpc(heist.get_path_to(character), xf)
	var b := body_for(character)
	if b != null:
		_info[character] = {"seconds": 0.0, "t": 0.0, "over_t": 0.0, "held": true}
	return b


## What `peer` carries, as an aim target ("civ:<name>", "guard:<name>", "player:<id>"), or "".
func carrying(peer: int) -> String:
	var b := carried_by(peer)
	return target_of(character_for(b)) if b != null else ""


## Who carries the character `target` names, or 0.
func carrier_of(target: String) -> int:
	var c := character_for_target(target)
	var b := body_for(c) if c != null else null
	return b.carried_by if b != null else 0


## The aim target that names `c`, or "".
func target_of(c: Node3D) -> String:
	if c == null:
		return ""
	var peer := player_id(c)
	if peer != 0:
		return "player:%d" % peer
	return str(c.get_meta("interact_id")) if c.has_meta("interact_id") else ""


## The character an aim target names ("civ:", "guard:", "player:", "limp:"), or null.
func character_for_target(target: String) -> Node3D:
	if heist == null:
		return null
	var b := body_for_target(target)
	if b != null:
		return character_for(b)
	if target.begins_with("player:"):
		return heist.get_player(target.substr(7).to_int()) if heist.has_method("get_player") else null
	var n := target.get_slice(":", 1)
	if target.begins_with("civ:") and heist.has_method("get_civilians"):
		for civ in heist.get_civilians():
			if is_instance_valid(civ) and str(civ.name) == n:
				return civ
	elif target.begins_with("guard:") and heist.has_method("get_guards"):
		for g in heist.get_guards():
			if is_instance_valid(g) and str(g.name) == n:
				return g
	return null


## Tied up: a guard, a civilian or a player (every peer: all synced).
func tied(c: Node3D) -> bool:
	if c == null:
		return false
	if c.get("tied") == true:
		return true
	if c is Civilian:
		return (c as Civilian).cstate == Civilian.CState.TIED
	var peer := player_id(c)
	if peer != 0 and is_inside_tree():
		var r := get_tree().get_first_node_in_group("restraints")
		return r != null and r.has_method("is_tied") and r.is_tied(peer)
	return false


## Host: `peer` puts down who they carry (G): in front of them, on the floor.
func drop(peer: int) -> void:
	var b := carried_by(peer)
	if b == null:
		return
	var p: Node3D = heist.get_player(peer)
	var at := b.global_position
	if p != null:
		var fwd := -Basis(Vector3.UP, p.global_rotation.y).z
		at = _clear_spot(p.global_position + Vector3.UP * 0.6, fwd, 0.9)
	b.set_carried(0)
	b.global_position = at
	print("[limp] %d put down a body" % peer)


## Host: `peer` throws who they carry (Q), from their head along their view.
func throw(peer: int) -> void:
	var b := carried_by(peer)
	var p: Node3D = heist.get_player(peer)
	if b == null or p == null:
		return
	var head := p.get_node_or_null("Head") as Node3D
	var aim: Node3D = head if head != null else p
	var forward := -aim.global_basis.z
	var from: Vector3 = aim.global_position if head != null else p.global_position + Vector3.UP * 1.5
	b.set_carried(0)
	b.global_position = _clear_spot(from, forward, 0.8)
	b.global_basis = Basis(Vector3.UP, p.global_rotation.y) * Basis(Vector3.UP, PI / 2.0)  # sideways, like a log
	b.push((forward * heist.THROW_SPEED + Vector3.UP * heist.THROW_LIFT) * THROW_SCALE * b.mass)
	b.thrown_by = peer
	var c := character_for(b)
	if c != null and _info.has(c):
		_info[c].thrown_t = 0.0
		_info[c].last = b.global_position
	print("[limp] %d threw %s" % [peer, c.name if c != null else b.name])
	heist.heist_event.emit("body_thrown", {"by": peer, "who": str(c.name) if c != null else ""})


## A spot `dist` along `dir` from `from`, short of any wall (layer 1).
func _clear_spot(from: Vector3, dir: Vector3, dist: float) -> Vector3:
	var to := from + dir * dist
	if heist == null or not heist.is_inside_tree():
		return to
	var hit: Dictionary = heist.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, 1))
	return to if hit.is_empty() else (hit.position as Vector3) - dir * (LimpBody.RADIUS + 0.05)


## Host, each tick: a carrier who can't hold on any more (punched, grabbed, cuffed,
## gone) drops the body at their feet; a thrown body bonks the first person it reaches.
func _step_carry(c: Node3D, b: LimpBody, info: Dictionary, delta: float) -> void:
	if b.carried_by != 0:
		var p: Node3D = heist.get_player(b.carried_by)
		if p == null or not heist.can_act(b.carried_by):
			var at: Vector3 = p.global_position + Vector3.UP * 0.5 if p != null else b.global_position
			print("[limp] %d lost hold of %s" % [b.carried_by, c.name])
			b.set_carried(0)
			b.global_position = at
	if b.thrown_by == 0:
		return
	info.thrown_t = float(info.get("thrown_t", 0.0)) + delta
	var last: Vector3 = info.get("last", b.global_position)
	info.last = b.global_position
	if float(info.thrown_t) > THROWN_FOR or (float(info.thrown_t) > 0.3 and b.at_rest()):
		b.thrown_by = 0
		return
	if heist.has_method("thrown_hit") and heist.thrown_hit(b, last, b.global_position):
		var by := b.thrown_by
		b.thrown_by = 0  # one bonk per throw; it stops on them and drops
		var bonk = heist.get("_bonk")
		var kd = heist.get_knock_downs() if heist.has_method("get_knock_downs") else null
		if kd != null and bonk != null and bonk.get("last_victim") != null:
			kd.object_hit(bonk.last_victim, b.linear_velocity.length(), KnockDownWatch.BODY_MASS, by, last)  # (#416)
		b.linear_velocity = Vector3(0, minf(b.linear_velocity.y, 0.0), 0)


## Host: a blast at `at` throws every body within `radius` (same floor) away from it.
func blast(at: Vector3, radius: float, speed: float, lift: float) -> void:
	for b in all():
		if b.carried_by != 0 or not Storey.near(b.global_position, at, radius):
			continue
		var away := b.global_position - at
		away.y = 0.0
		away = away.normalized() if away.length() > 0.05 else Vector3.BACK
		b.push((away * speed + Vector3.UP * lift) * b.mass)


## Where someone whose body lies at `rest` gets up: the nearest navmesh point on
## the same storey (within WAKE_REACH), so a body in a wall, a sealed room or off
## a ledge wakes where they can walk from; `rest` itself if there's none.
static func wake_point(level: Node3D, rest: Vector3) -> Vector3:
	if level == null or not level.is_inside_tree() or not rest.is_finite():
		return rest
	var map := level.get_world_3d().navigation_map
	if not NavReady.ready(map, rest):  # no navmesh, or still a freed level's (#550)
		return rest
	if not NavigationServer3D.map_get_closest_point_owner(map, rest).is_valid():
		return rest  # regions without a mesh (tests): nothing to snap to
	var p := NavigationServer3D.map_get_closest_point(map, rest)
	if not Storey.near(p, rest, WAKE_REACH):
		return rest
	# Only where they could have crawled to: no wall (layer 1) in between, so a
	# body in a nook never gets up in the next room.
	var up := Vector3.UP * 0.5
	var q := PhysicsRayQueryParameters3D.create(rest + up, p + up, 1)
	if not level.get_world_3d().direct_space_state.intersect_ray(q).is_empty():
		return rest
	return p


## Host: everything back to standing (Play again), on every peer. Characters
## reset themselves (this doesn't move them).
func reset() -> void:
	_info.clear()
	_last_player_pos.clear()
	for b in all():
		if multiplayer.is_server():
			_despawn.rpc(str(b.name))
		else:
			_free_body(b)
	_bodies.clear()


## Host: `peer_id` just built the current level: build the bodies lying there now.
func replay_to(peer_id: int) -> void:
	if not multiplayer.is_server() or heist == null:
		return
	for b in all():
		var c := character_for(b)
		if c == null:
			continue
		_spawn.rpc_id(peer_id, heist.get_path_to(c), b.global_transform)
		var sync := b.get_node_or_null("Sync") as MultiplayerSynchronizer
		if sync != null:
			sync.set_visibility_for(peer_id, true)


func _physics_process(delta: float) -> void:
	if not multiplayer.is_server() or heist == null:
		return
	for c in _bodies.keys():
		var b := body_for(c)
		if b == null or not is_instance_valid(c):
			var ghost = _bodies[c]
			_bodies.erase(c)
			_info.erase(c)
			if is_instance_valid(ghost) and multiplayer.is_server():
				_despawn.rpc(str(ghost.name))  # its character is gone: no body left lying about
			continue
		var info: Dictionary = _info.get(c, {})
		if info.is_empty():
			continue
		if not info.get("held", false) and _restrained(c):
			wake(c)  # tied (or grabbed): back to the tied pose
			continue
		_step_body(c, b, info, delta)


## Host, every frame (remote players move on the host at render rate, not per
## physics tick): shove what each player walks into, at their real speed.
func _shoves(delta: float) -> void:
	if _bodies.is_empty() or not heist.has_method("get_players") or delta <= 0.0:
		_last_player_pos.clear()
		return
	for p: Node3D in heist.get_players():
		if body_for(p) != null:
			_last_player_pos.erase(p)
			continue  # limp: where they are is where their body is
		var last: Array = _last_player_pos.get(p, [p.global_position, 0.0])
		var moved: Vector3 = p.global_position - (last[0] as Vector3)
		var dt: float = float(last[1]) + delta
		if moved.length_squared() < 0.000001 and dt < 0.25:
			_last_player_pos[p] = [last[0], dt]  # no new position yet: keep timing
			continue
		_last_player_pos[p] = [p.global_position, 0.0]
		if dt > SHOVE_GAP or moved.length() > SHOVE_STEP:
			continue  # after a long still spell, or a jump: a teleport (a respawn, a dev placement), not a walk
		shove_from(p, moved / dt)


func _step_body(c: Node3D, b: LimpBody, info: Dictionary, delta: float) -> void:
	var peer := player_id(c)
	if peer != 0:
		_grace(peer)  # their own machine keeps them at the body (player.gd): no teleport
	else:
		c.global_position = b.rest_point()  # where the rules look for it
	_step_carry(c, b, info, delta)
	var held: bool = info.get("held", false)
	if held and peer == 0 and not tied(c):
		wake(c)  # an NPC untied in someone's arms is free
		return
	info.t += delta
	var seconds: float = info.seconds
	var over: bool = float(info.t) >= seconds if seconds >= 0.0 else not _out_cold(c)
	if b.carried_by != 0 and (held or (peer != 0 and tied(c))):
		over = false  # tied, or a player picked up tied: in your arms until they wriggle out or are put down
	if not over:
		info.over_t = 0.0
		return
	info.over_t += delta
	if b.at_rest() or info.over_t >= WAKE_WAIT:
		wake(c)


## Is `c`'s own knock-out still running? (Guards: down_left; civilians: OUT.)
func _out_cold(c: Node3D) -> bool:
	var peer := player_id(c)
	if peer != 0:
		var pn = heist.get_punches() if heist.has_method("get_punches") else null
		return pn != null and pn.is_knocked_out(peer)
	if c is Civilian:
		return (c as Civilian).cstate == Civilian.CState.OUT
	if c.has_method("is_down"):
		return c.is_down()
	return false


## Tied, held as a hostage, or let go to the police: never limp.
func _restrained(c: Node3D) -> bool:
	if c.get("tied") == true:
		return true
	if c is Civilian:
		var civ := c as Civilian
		return civ.is_restrained() or civ.is_released()
	return false


## Host: a body landed hard: a thud guards hear (walls muffle it).
func _on_impact(speed: float, at: Vector3, b: LimpBody) -> void:
	if speed < THUD_SPEED or heist == null:
		return
	if heist.has_method("make_noise"):
		heist.make_noise(at, clampf(speed, THUD_MIN, THUD_MAX), false)
	if heist.has_signal("heist_event") and is_instance_valid(b):
		heist.heist_event.emit("limp_thud", {"body": str(b.name), "speed": snappedf(speed, 0.1)})  # Sfx: a thud there


## The point of segment a-b nearest `p`, on the flat (x, z).
static func _closest_flat(p: Vector3, a: Vector3, b: Vector3) -> Vector3:
	var d := Vector2(b.x - a.x, b.z - a.z)
	var len2 := d.length_squared()
	var t := 0.0 if len2 < 0.000001 else clampf(Vector2(p.x - a.x, p.z - a.z).dot(d) / len2, 0.0, 1.0)
	return a.lerp(b, t)


# --- Every peer ---------------------------------------------------------------------------

## Build `character`'s body at `xf` (the same name on every peer).
@rpc("authority", "call_local", "reliable")
func _spawn(character_path: NodePath, xf: Transform3D) -> void:
	if heist == null or heist.get("level") == null:
		return
	var c := heist.get_node_or_null(character_path) as Node3D
	if c == null or body_for(c) != null:
		return
	var body_name := "Limp_" + str(c.name)
	if heist.level.has_node(body_name):
		return
	var b: LimpBody = LimpBodyScript.new()
	b.name = body_name
	b.heist = heist
	b.transform = xf
	b.home = xf.origin
	heist.level.add_child(b)
	b.attach(c)
	_bodies[c] = b
	if "limp_body" in c:
		c.set("limp_body", b)
	if multiplayer.is_server():
		b.impact.connect(_on_impact.bind(b))
		var sync := b.get_node_or_null("Sync") as MultiplayerSynchronizer
		if sync != null and heist.has_method("built_peers"):
			sync.public_visibility = false  # only peers that have this level (police's pattern)
			for peer: int in heist.built_peers():
				sync.set_visibility_for(peer, true)


## Free the body called `body_name`; its character gets its ToonBody back.
@rpc("authority", "call_local", "reliable")
func _despawn(body_name: String) -> void:
	if heist == null or heist.get("level") == null:
		return
	var b := heist.level.get_node_or_null(body_name) as LimpBody
	if b != null:
		if Network.dev_log_positions:
			var c := character_for(b)
			var p := b.global_position
			print("[limp] %s body last at (%.2f, %.2f, %.2f)" % [c.name if c != null else b.name, p.x, p.y, p.z])  # every peer: compare them
		_free_body(b)


func _free_body(b: LimpBody) -> void:
	var c := character_for(b)
	b.detach()
	if c != null:
		_bodies.erase(c)
		if "limp_body" in c and c.get("limp_body") == b:
			c.set("limp_body", null)
	if b.get_parent() != null:
		b.get_parent().remove_child(b)  # now: a new body may take the name this tick
	b.queue_free()
