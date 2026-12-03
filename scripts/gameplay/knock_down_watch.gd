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
## Sources: the thermal charge's blast (blast()); fast heavy objects (Part 2's
## physical items) call knock_down() with KnockDowns.from_object().

var heist: Node

var _up_at := {}  # character -> when they last got up from a knock-down (s, host clock)
var _down := {}  # character -> true while knocked down (not a knock-out)


func _ready() -> void:
	add_to_group("knock_downs")


func _now() -> float:
	return Time.get_ticks_msec() / 1000.0


## Is `c` knocked down right now (limp from a hard hit, not out cold)? Host.
func is_down(c: Node3D) -> bool:
	return _down.has(c)


## Host: knock `character` down for `seconds`, pushed by `push` (a velocity).
## `by`: the player behind it (0: nobody); `from`: where the hit came from (a
## guard looks there once up). False if refused (immune, can't fall, already limp).
func knock_down(character: Node3D, push: Vector3, seconds: float, by := 0, from := Vector3.INF, now := -1.0) -> bool:
	if not multiplayer.is_server() or heist == null or character == null or seconds <= 0.0 or not is_instance_valid(character):
		return false
	if now < 0.0:
		now = _now()
	if KnockDowns.immune(float(_up_at.get(character, -INF)), now) or not KnockDowns.can_fall(_state_of(character)):
		return false
	var limp: LimpBodies = heist.get_limp_bodies() if heist.has_method("get_limp_bodies") else null
	if limp == null or limp.go_limp(character, push, seconds) == null:
		return false
	_down[character] = true
	var at: Vector3 = character.global_position
	var whence := from if from != Vector3.INF else at - Vector3(push.x, 0, push.z)
	limp.when_up(character, func(point: Vector3) -> void: _got_up(character, point, whence))
	var peer := limp.player_id(character)
	if peer != 0:
		var pn = heist.get_punches() if heist.has_method("get_punches") else null
		if pn != null:
			pn.interrupt(peer)  # whatever they were doing stops (a grab, a hold)
		heist.drop_item_of(peer)
	heist.make_noise(at, KnockDowns.NOISE)
	_witnesses(at, by)
	print("[knock] %s down %.1f s" % [character.name, seconds])
	heist.heist_event.emit("knocked_down", {"who": str(character.name), "by": by, "seconds": seconds})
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
		knock_down(c, away * speed + Vector3.UP * lift, seconds, by, at)


## Host: forget everyone's immunity (Play again).
func reset() -> void:
	_up_at.clear()
	_down.clear()


func _got_up(c: Node3D, _point: Vector3, from: Vector3) -> void:
	_down.erase(c)
	if not is_instance_valid(c):
		return
	_up_at[c] = _now()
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
	var s := {"limp": limp != null and limp.body_for(c) != null}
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
