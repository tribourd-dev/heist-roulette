class_name KnockDownWatch
extends Node
## Knock-downs (#416, plan docs/superpowers/plans/2026-12-03-knock-downs.md):
## the host side. A hard hit knocks a conscious guard, civilian, officer or
## player flat for KnockDowns' short time. They go limp through LimpBodies on
## a timer, then get up and carry on. Lives under heist.gd ("KnockDownWatch").
##
## - Not a knock-out: no down_left, no OUT, no knocked_out. A guard keeps his
##   suspicion and alert state and gets up investigating where the hit came
##   from; a civilian gets up panicked; a player gets up where the body lay.
## - Loud: a noise of KnockDowns.NOISE at the victim, and customers who see it
##   react as to a punch.
## - Fair: nothing knocks the same person down again within KnockDowns.IMMUNITY
##   of getting up, and tied, cuffed, held or already limp people can't fall.
## - A knocked-down player drops what they carried.
## Sources: the thermal charge's blast (blast()); a fast heavy thrown thing
## (Shoves.item_struck for every loose item, Part 2; a thrown body counts as
## BODY_MASS, from LimpBodies) through object_hit(); two players running into
## each other, one sprinting (check_sprints(), #417); a second bonk within
## KnockDowns.BONK_WINDOW (Bonk calls knock_down, #417).

## A thrown body counts as this heavy (kg): it knocks down at KnockDowns.BODY_SPEED.
const BODY_MASS := 60.0
## A knock-down by an object sends them off along its flight this fast (m/s), and up.
const HIT_SPEED := 3.0
const HIT_LIFT := 1.0
## A sprint collision (#417) bounces both back off each other this fast (m/s), and up.
const BOUNCE_SPEED := 2.5
const BOUNCE_LIFT := 0.8
## Each player's velocity is measured over this long (s) from their synced place:
## owner-synced positions arrive in steps (30 a second), so a short window can
## catch an extra step and read a walk as a run (QA, #417).
const SAMPLE := 0.2
## A sample faster than this (m/s) is a teleport (a respawn, Play again), not a run.
const MAX_RUN := 12.0
## A measured speed is capped at the top speed of the gait the player's own
## machine reports (QA, #417): a step of network jitter can't turn a walk into a
## run. Player.WALK_SPEED and SPRINT_SPEED (+ a little); standing or in the air
## barely counts.
const GAIT_CAP := {Footsteps.GAIT_STILL: 0.5, Footsteps.GAIT_WALK: 4.5, Footsteps.GAIT_SPRINT: 7.5}

var heist: Node

var _up_at := {}  # character -> when they last got up from a knock-down (s, host clock)
var _down := {}  # character -> true while knocked down (not a knock-out)
var _samples := {}  # player -> [flat place, host time] at the last velocity sample (#417)
var _vel := {}  # player -> flat velocity over the last SAMPLE s (#417)


func _ready() -> void:
	add_to_group("knock_downs")
	_hook_items.call_deferred()
	_dev_knock.call_deferred()


## --dev-knock-after (#416, tools/session_check.sh D4): the host knocks every
## other player down, as a thrown chair would, once there's someone to knock.
func _dev_knock() -> void:
	if Network.dev_knock_after <= 0.0:
		return
	var me_id := multiplayer.get_unique_id()
	while heist == null or not heist.is_active() or heist.get_players().size() < 2:
		await get_tree().create_timer(0.5).timeout
	if not multiplayer.is_server():
		return
	await get_tree().create_timer(Network.dev_knock_after).timeout
	var me: Node3D = heist.get_player(me_id)
	for p: Node3D in heist.get_players():
		if p != me:
			var ok := object_hit(p, 8.0, 6.0, me_id, me.global_position + Vector3.UP if me != null else p.global_position + Vector3.BACK)
			print("[knock] dev: knocked %s down: %s" % [p.name, ok])


func _physics_process(_delta: float) -> void:
	if heist == null or not multiplayer.is_server() or not heist.is_active():
		return
	check_sprints(_now())


## Host, every physics step (#417): two free players closer than
## KnockDowns.SPRINT_RANGE, closing faster than KnockDowns.SPRINT_CLOSING with
## one of them sprinting (their own synced gait), both go down for
## KnockDowns.SHORT, bounced off each other. Positions and gait are each
## player's own synced values (net_position, gait), as Prop's bumps read them,
## so the host judges what each player's machine did. Returns how many fell.
func check_sprints(now: float) -> int:
	var players: Array[Node3D] = heist.get_free_players()
	for p in players:
		var at := _flat_place(p)
		var s: Array = _samples.get(p, [])
		if s.is_empty():
			_samples[p] = [at, now]
			_vel[p] = Vector3.ZERO
		elif now - float(s[1]) >= SAMPLE - 0.001:
			var v: Vector3 = (at - (s[0] as Vector3)) / (now - float(s[1]))
			_vel[p] = v.limit_length(gait_cap(p.get("gait"))) if v.length() <= MAX_RUN else Vector3.ZERO
			_samples[p] = [at, now]
	for gone in _samples.keys():
		if not is_instance_valid(gone) or not (gone in players):
			_samples.erase(gone)
			_vel.erase(gone)
	var fell := 0
	for i in players.size():
		for j in range(i + 1, players.size()):
			fell += _sprint_pair(players[i], players[j], now)
	return fell


func _sprint_pair(a: Node3D, b: Node3D, now: float) -> int:
	var pa := _flat_place(a)
	var pb := _flat_place(b)
	if not Storey.same(_place(a), _place(b)):
		return 0
	var rel := pb - pa
	var dist := rel.length()
	if dist >= KnockDowns.SPRINT_RANGE or dist < 0.001:
		return 0
	var closing := -((_vel.get(b, Vector3.ZERO) as Vector3) - (_vel.get(a, Vector3.ZERO) as Vector3)).dot(rel / dist)
	var sprinting := int(a.get("gait") if a.get("gait") != null else 0) == Footsteps.GAIT_SPRINT 		or int(b.get("gait") if b.get("gait") != null else 0) == Footsteps.GAIT_SPRINT
	var seconds := KnockDowns.from_sprint(closing, sprinting, dist)
	if seconds <= 0.0:
		return 0
	if not (_can_knock(a, now) and _can_knock(b, now)):
		return 0  # both or neither (QA, #417): an immune or limp one flattens nobody
	var dir := rel / dist
	var bounce := Vector3.UP * BOUNCE_LIFT
	var fell := 0
	print("[knock] sprint collision: %s and %s, closing at %.1f m/s" % [a.name, b.name, closing])
	if knock_down(a, -dir * BOUNCE_SPEED + bounce, seconds, b.name.to_int(), _place(b), now, false, "sprint"):
		fell += 1
	if knock_down(b, dir * BOUNCE_SPEED + bounce, seconds, a.name.to_int(), _place(a), now, false, "sprint"):
		fell += 1
	return fell


## Pure: the most a player moving with `gait` (Footsteps.GAIT_*, or null) counts as moving (m/s).
static func gait_cap(gait: Variant) -> float:
	return float(GAIT_CAP.get(int(gait) if gait != null else Footsteps.GAIT_SPRINT, GAIT_CAP[Footsteps.GAIT_SPRINT]))


## Could `c` be knocked down at `now`: not in the get-up immunity, and free to
## fall (not tied, cuffed, held or limp already)?
func _can_knock(c: Node3D, now: float) -> bool:
	return not KnockDowns.immune(float(_up_at.get(c, -INF)), now) and KnockDowns.can_fall(_state_of(c))


## A player's own synced place (net_position) where there is one, else where it stands.
func _place(p: Node3D) -> Vector3:
	var n = p.get("net_position")
	return n if n is Vector3 and (n as Vector3) != Vector3.ZERO else p.global_position


func _flat_place(p: Node3D) -> Vector3:
	var at := _place(p)
	return Vector3(at.x, 0.0, at.z)


## Every loose thing's throw that hits someone (Part 2 relays them all).
func _hook_items() -> void:
	var relay := get_tree().get_first_node_in_group("shoves") if is_inside_tree() else null
	if relay != null and relay.has_signal("item_struck") and not relay.item_struck.is_connected(_on_item_struck):
		relay.item_struck.connect(_on_item_struck)


func _on_item_struck(_item: Node3D, who: Node3D, speed: float, mass: float, by: int, from: Vector3) -> void:
	object_hit(who, speed, mass, by, from)


## Host: something thrown by `by` from `from` hit `who` at `speed` (m/s), weighing
## `mass` (kg): a knock-down if it's fast and heavy enough (KnockDowns.from_object).
func object_hit(who: Node3D, speed: float, mass: float, by: int, from: Vector3) -> bool:
	var seconds := KnockDowns.from_body(speed) if mass >= BODY_MASS else KnockDowns.from_object(speed, mass)
	if who == null or seconds <= 0.0 or not is_instance_valid(who):
		return false
	var dir: Vector3 = who.global_position - from
	dir.y = 0.0
	dir = dir.normalized() if dir.length() > 0.05 else Vector3.ZERO
	return knock_down(who, dir * HIT_SPEED + Vector3.UP * HIT_LIFT, seconds, by, from)


func _now() -> float:
	return Time.get_ticks_msec() / 1000.0


## Is `c` knocked down right now (limp from a hard hit, not out cold)? Host.
func is_down(c: Node3D) -> bool:
	return _down.has(c)


## Host: knock `character` down for `seconds`, pushed by `push` (a velocity).
## `by`: the player behind it (0: nobody); `from`: where the hit came from (a
## guard looks there once up). `slip`: their own doing (a sprint onto a spill,
## #337): quiet, as the trip it replaced (no noise, no witnesses), and the
## get-up immunity doesn't stop it (SlipTrip's own cooldown does). False if
## refused (immune, can't fall, already limp).
## `cause` names the hit in the event and log: "object", "blast", "sprint", "bonks".
func knock_down(character: Node3D, push: Vector3, seconds: float, by := 0, from := Vector3.INF, now := -1.0, slip := false, cause := "object") -> bool:
	if not multiplayer.is_server() or heist == null or character == null or seconds <= 0.0 or not is_instance_valid(character):
		return false
	if now < 0.0:
		now = _now()
	if (not slip and KnockDowns.immune(float(_up_at.get(character, -INF)), now)) or not KnockDowns.can_fall(_state_of(character)):
		return false
	var limp: LimpBodies = heist.get_limp_bodies() if heist.has_method("get_limp_bodies") else null
	if limp == null:
		return false
	var catch = heist.get_guard_catch() if heist.has_method("get_guard_catch") else null
	if catch != null and character.has_method("holding") and character.holding() != 0:
		catch.bonk(character, by if by != character.holding() else 0)  # a guard knocked flat lets go (a rescue)
	if limp.go_limp(character, push, seconds) == null:
		return false
	_down[character] = true
	var at: Vector3 = character.global_position
	var whence := from if from != Vector3.INF else at - Vector3(push.x, 0, push.z)
	limp.when_up(character, func(point: Vector3) -> void: _got_up(character, point, whence, slip))
	var peer := limp.player_id(character)
	if peer != 0:
		var pn = heist.get_punches() if heist.has_method("get_punches") else null
		if pn != null:
			pn.interrupt(peer)  # whatever they were doing stops (a grab, a hold)
		heist.drop_item_of(peer)
	if not slip:
		heist.make_noise(at, KnockDowns.NOISE)
		_witnesses(at, by)
	print("[knock] %s down %.1f s%s" % [character.name, seconds, " (slipped)" if slip else " (%s)" % cause])
	if not slip:  # a slip has its own event and sound ("tripped"): no knock-down thud
		heist.heist_event.emit("knocked_down", {"who": str(character.name), "by": by, "seconds": seconds, "cause": cause})
	return true


## Host: the thermal charge went off at `at`: everyone within `range_m` on that
## floor goes down for KnockDowns.BLAST, thrown away from it. `by`: who lit it.
func blast(at: Vector3, range_m: float, speed := 5.0, lift := 4.0, by := 0) -> void:
	for c in _people():
		var d: float = (c.global_position - at).length()
		if not Storey.same(c.global_position, at):
			continue
		var seconds := KnockDowns.from_blast(d, range_m)
		if seconds <= 0.0:
			continue
		var away: Vector3 = c.global_position - at
		away.y = 0.0
		away = away.normalized() if away.length() > 0.05 else Vector3.BACK
		knock_down(c, away * speed + Vector3.UP * lift, seconds, by, at, -1.0, false, "blast")


## Host: forget everyone's immunity (Play again).
func reset() -> void:
	_up_at.clear()
	_down.clear()
	_samples.clear()
	_vel.clear()


func _got_up(c: Node3D, _point: Vector3, from: Vector3, slip := false) -> void:
	_down.erase(c)
	if not is_instance_valid(c):
		return
	if not slip:
		_up_at[c] = _now()  # a slip buys no immunity: it'd be a shield on demand
	if c.has_method("wake_from_knock_down"):
		c.wake_from_knock_down(from)
	print("[knock] %s up" % c.name)


## Everyone who could be knocked down: guards (officers too), civilians, players.
func _people() -> Array[Node3D]:
	var out: Array[Node3D] = []
	for g in heist.get_guards():
		if is_instance_valid(g) and not g.off_duty:
			out.append(g)
	for c in heist.get_civilians():
		if is_instance_valid(c) and not c.is_released() and not c.inert:
			out.append(c)
	for p in heist.get_players():
		out.append(p as Node3D)
	return out


## {tied, cuffed, held, limp} for KnockDowns.can_fall.
func _state_of(c: Node3D) -> Dictionary:
	var limp: LimpBodies = heist.get_limp_bodies() if heist.has_method("get_limp_bodies") else null
	# Limp already: out cold or knocked down. (A bonk's tumble, a timed limp of
	# its own, can still become a knock-down: the same body, longer.)
	var s := {"limp": limp != null and limp.body_for(c) != null and (_down.has(c) or not limp.timed(c))}
	var peer := limp.player_id(c) if limp != null else 0
	if peer != 0:
		s.cuffed = heist.is_cuffed(peer)
		s.tied = heist._is_tied(peer)
		s.held = heist._is_held(peer) or (heist.has_method("is_nabbed") and heist.is_nabbed(peer))
	elif c is Civilian:
		var civ := c as Civilian
		s.tied = civ.cstate == Civilian.CState.TIED
		s.held = civ.cstate == Civilian.CState.HELD or civ.is_out()
	else:
		s.tied = c.get("tied") == true
		s.held = c.has_method("is_down") and c.is_down()  # out cold already
	return s


## Customers who see someone knocked flat by a player react as to a punch.
func _witnesses(at: Vector3, by: int) -> void:
	if by == 0 or heist.is_alarm():
		return
	for c in heist.get_civilians():
		if not is_instance_valid(c) or c.inert or c.is_restrained() or c.is_out() or c.is_limp():
			continue
		if c.can_see_point(at + Vector3.UP):
			c.witness = 1.0
			c.reporting_on = by
			c.cstate = Civilian.CState.RUN
