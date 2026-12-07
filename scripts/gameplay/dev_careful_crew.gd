class_name DevCarefulCrew
extends Node
## A careful bot crew for the timed dev runs (#429, shared since #621): walks
## a crew member through points a physics tick at a time while the guards walk
## their rounds. A guard who'd see the next stretch is waited out in cover
## (crouched); one who can already see you is backed away from; one who keeps
## the way in view gets a coin thrown past him, then is stalked and taken down
## from behind (tied and dragged out of every round's sight); after that the
## crew slips past. The guards' own sight rules skip the crew ("dev_unseen"):
## this watches with their eyes instead and counts close calls. Lifted out of
## the Grand Bank's run (dev_grand_run.gd) unchanged, so the High Street crew
## run (dev_hs_crew_run.gd) walks the same way. Host only, dev only.

const PlayerScript := preload("res://scripts/gameplay/player.gd")
const HeistScript := preload("res://scripts/gameplay/heist.gd")
const GuardScript := preload("res://scripts/gameplay/guard.gd")

var heist: Node
var lvl: Level
## The crew's peer ids, watched for close calls once `watching` is on.
var ids: Array[int] = []
var watching := false
## The run's tag in its prints ("grand-run", "hs-run").
var tag := "careful"
## The run's say(id, text): its own clock and names.
var say: Callable
## Metres walked per crew member (the run's own tally, shared).
var walked := {}


func setup(p_heist: Node, p_lvl: Level, p_ids: Array[int], p_tag: String, p_say: Callable, p_walked: Dictionary) -> void:
	heist = p_heist
	lvl = p_lvl
	ids = p_ids
	tag = p_tag
	say = p_say
	walked = p_walked


func _now() -> float:
	return float(heist.heist_seconds)


func _wait(seconds: float) -> void:
	var until := _now() + seconds
	while _now() < until and heist.is_active():  # heist time stops with the heist
		await get_tree().physics_frame


func _say(id: int, text: String) -> void:
	say.call(id, text)


func _body(id: int) -> Node3D:
	return heist.get_player(id)


func _act(id: int, f: Callable) -> void:
	if id == 1:
		f.call()
	else:
		Network.act_as_bot(id, f)


## Walk `id` through `points` (level space when `mirrored_already`, else
## unmirrored) at `speed`, a physics tick's step at a time, carefully (#429):
## a guard who'd see the next stretch is waited out in cover (crouched); one
## who can already see you is backed away from, along the way you came; one
## who keeps the way in view for DISTRACT_AFTER s gets a coin thrown past him.
## `low`: walk crouched (a creeping route; the guards' sight counts it).
func walk(id: int, points: Array, speed: float, _carry := false, mirrored_already := false, low := false) -> void:
	var me := _body(id)
	if me == null:
		return
	for pt in points:
		var to: Vector3 = pt if mirrored_already else lvl._m(pt)
		var wait_from := -1.0  # heist time this wait began (-1: walking)
		var clear_since := -1.0
		var i := 0
		var stalled := 0  # steps in a row the body didn't travel
		var stepped_from := Vector3.INF  # where the last step started (INF: none yet)
		var stepped := 0.0  # how far it should have gone
		while true:
			i += 1
			if not heist.is_active():
				return  # heist time has stopped: no guard will ever move on
			var d := Vector3(to.x - me.global_position.x, to.y - me.global_position.y, to.z - me.global_position.z)
			var flat := Vector2(d.x, d.z).length()
			if flat < 0.05 and absf(d.y) < 0.3:
				break
			var dt := get_physics_process_delta_time() * Engine.time_scale
			var dir := d.normalized()
			var here_seen := _threat(id, me.global_position)
			var watcher := _threat(id, me.global_position + dir * minf(LOOK_AHEAD, d.length()))
			if watcher == null:
				watcher = here_seen
			if watcher != null:
				clear_since = -1.0
				if wait_from < 0.0:
					wait_from = _now()
				elif _now() - wait_from >= DISTRACT_AFTER:
					await _impatient(id, watcher)  # waiting or ducking back and forth: the same wait
					wait_from = _now()
					continue
				if await _ambush(id):
					continue
				if here_seen == null:
					# In cover with him watching the way on: wait, low.
					me.set("crouching", true)
					hidden[id] = float(hidden.get(id, 0.0)) + dt
					await get_tree().physics_frame
					continue
				var hid: bool = await _back_off(id)
				await get_tree().physics_frame
				if hid:
					continue  # out of his view again: look again
			me.set("crouching", low)
			if watcher == null:
				# A wait ends after CLEAR_S of clear going (a guard who flickers in and
				# out of view, pacing his post, is one wait; pressing on past a failed
				# back-off is the same wait too).
				if clear_since < 0.0:
					clear_since = _now()
				elif _now() - clear_since >= CLEAR_S:
					wait_from = -1.0
			var step := minf(d.length(), speed * dt)
			if stepped_from != Vector3.INF and stepped > 0.001:
				# Did the last step happen? A floor's edge or a wall pushes the body
				# back each frame; backing off from a guard and coming on again is travel.
				if me.global_position.distance_to(stepped_from) < stepped * STALL_TRAVEL:
					stalled += 1
				else:
					stalled = 0
			if stalled > stall_steps:
				var depth: int = _replanning.get(id, 0)
				if depth < MAX_REPLANS:
					# A back-off left the straight line to `to` crossing a floor's edge or
					# a wall the body can't pass (High Street's stairs, #621): walk the
					# navmesh's path from here instead.
					var path := NavigationServer3D.map_get_path(lvl.get_world_3d().navigation_map, me.global_position, to, true)
					_say(id, "replans a stuck leg to %s (%d points)" % [to, path.size()])
					replans += 1
					_replanning[id] = depth + 1
					await walk(id, Array(path) + [to], speed, _carry, true, low)
					_replanning[id] = depth
					break
				# Still stuck on the navmesh's own path: give the leg up (counted).
				_say(id, "skips a stuck leg to %s, at %s" % [to, me.global_position])
				skipped += 1
				me.global_position = to
				break
			stepped_from = me.global_position
			stepped = step
			me.global_position += dir * step
			me.velocity = Vector3.ZERO
			_note_trail(id)
			if i == 6000:
				_say(id, "slow leg to %s, at %s" % [to, me.global_position])
			walked[id] = float(walked.get(id, 0.0)) + step
			await get_tree().physics_frame
	me.set("crouching", low)


## A leg whose steps don't happen (the body ends each one less than
## STALL_TRAVEL of the way, pushed back) STALL_STEPS times in a row is stuck:
## it replans on the navmesh, at most MAX_REPLANS deep, then skips the leg
## (both counted). Waiting or backing off from a guard isn't being stuck.
const STALL_STEPS := 600
const STALL_TRAVEL := 0.25
const MAX_REPLANS := 2
var stall_steps := STALL_STEPS  # (a test shortens it)
var _replanning := {}  # id -> how many replanned walks deep
var replans := 0
var skipped := 0


# --- Careful (#429): the guards are awake -------------------------------------------------------

## Clear going this long ends a wait (seconds).
const CLEAR_S := 2.0
## How far ahead a careful crew looks before stepping on (m).
const LOOK_AHEAD := 2.5
## A guard this close is trouble whichever way he faces (he'd walk into you).
const CLOSE := 2.5
## A guard's sight, widened for a careful crew: a little further and wider than he sees.
const MARGIN_M := 3.0
const MARGIN_DEG := 20.0
## Waiting in cover this long for one guard: a coin thrown past him.
const DISTRACT_AFTER := 12.0
## How far past him the coin lands, and how far it's heard.
const COIN_PAST := 5.0
const COIN_NOISE := 5.0
## The back-off: at most this far back along the way you came.
const BACK_OFF_M := 14.0
const TRAIL_STEP := 0.5
const TRAIL_MAX := 40

var hidden := {}  # id -> seconds spent waiting in cover or backing off
var _trail := {}  # id -> recent positions (level space), every TRAIL_STEP m
var distractions := 0
var takedowns := 0
var alarm_at := "no"


var _noted := {}


## The crew is out of the guards' own sight rules (the "dev_unseen" meta), so a
## bot's clumsy moment doesn't end a measurement. Instead the run watches with
## the guards' eyes (_sees: their cone, range and line of sight, crouching
## counted) and counts close calls: someone in a guard's view for more than
## CLOSE_CALL_S at a stretch (about when a real guard's suspicion fills).
const CLOSE_CALL_S := 2.0
var _in_view := {}  # id -> seconds in some guard's view at a stretch
var close_calls := 0
var exposed := 0.0  # crew-seconds in a guard's view


func _physics_process(delta: float) -> void:
	if lvl != null and heist.is_active() and watching:
		for id in ids:
			var me := _body(id)
			if me == null or (heist.is_unmasked(id) and not lvl.is_restricted(me.global_position)):
				_in_view[id] = 0.0
				continue
			var seen_by: Node3D = null
			for g in lvl.guards:
				if _sees(g, me):
					seen_by = g
					break
			if seen_by == null:
				_in_view[id] = 0.0
				continue
			exposed += delta
			var was: float = _in_view.get(id, 0.0)
			_in_view[id] = was + delta
			if was < CLOSE_CALL_S and was + delta >= CLOSE_CALL_S:
				close_calls += 1
				_say(id, "close call: in %s's view at %s" % [seen_by.name, me.global_position.snapped(Vector3.ONE * 0.1)])
		for b in _bodies:
			var seen_body := false
			for g in lvl.guards:
				if g != b and is_instance_valid(g) and not g.is_out() and not g.off_duty and g.sees(b.global_position + Vector3(0, 0.4, 0)):
					seen_body = true
					break
			var was_b: float = _in_view.get(b, 0.0)
			_in_view[b] = was_b + delta if seen_body else 0.0
			if was_b < GuardScript.BODY_TIME + 3.0 and was_b + delta >= GuardScript.BODY_TIME + 3.0:
				close_calls += 1
				_say(0, "close call: %s's body in a guard's view" % b.name)
	if alarm_at == "no" and heist != null and heist.is_alarm():
		var t := int(_now())
		@warning_ignore("integer_division")
		alarm_at = "%d:%02d (%s)" % [t / 60, t % 60, heist.alarm_reason]
		print("[%s] ALARM at %s" % [tag, alarm_at])
		for g in lvl.guards:
			if is_instance_valid(g) and not g.off_duty:
				print("[%s]   %s at %s%s" % [tag, g.name, g.global_position.snapped(Vector3.ONE * 0.1), " (tied)" if g.tied else ""])


## Guard.can_spot's rules without the crew's "dev_unseen" (cone, range,
## crouching, storeys, smoke, walls). Host.
func _sees(g: Node3D, p: Node3D) -> bool:
	if not is_instance_valid(g) or g.off_duty or g.is_out() or g.surrendered or g.tied:
		return false
	var eye: Vector3 = g.global_position + Vector3(0, 1.6, 0)
	var fwd: Vector3 = -g.global_basis.z
	fwd.y = 0.0
	var low: bool = p.get("crouching") == true
	var target := p.global_position + Vector3(0, 0.7 if low else 1.2, 0)
	var to := target - eye
	if to.length() > GuardScript.VIEW_RANGE * float(g.view_scale) * (GuardScript.CROUCH_VIEW if low else 1.0):
		return false
	if rad_to_deg(fwd.angle_to(Vector3(to.x, 0, to.z))) > GuardScript.VIEW_HALF_ANGLE:
		return false
	if not Storey.in_vertical_view(eye, target) or heist.smoke_blocks(eye, target):
		return false
	var q := PhysicsRayQueryParameters3D.create(eye, target, DoorSwing.SIGHT_MASK)
	return lvl.get_world_3d().direct_space_state.intersect_ray(q).is_empty()


## Would being at `p` (level space) get `id` noticed, and by whom? A guard on
## duty, awake to it, on that storey, with `p` in his widened cone and a clear
## line to it; or one within CLOSE. Bare faces in public are nobody's business.
## Host.
func _threat(id: int, p: Vector3, as_masked := false) -> Node3D:
	if _bold(id):
		return null
	var me := _body(id)
	if not as_masked and heist.is_unmasked(id) and not lvl.is_restricted(p):
		return null
	var space := lvl.get_world_3d().direct_space_state
	for g in lvl.guards:
		if not is_instance_valid(g) or g.off_duty or g.is_out() or g.surrendered or g.tied:
			continue
		var gp: Vector3 = g.global_position
		if absf(gp.y - p.y) > Storey.HEIGHT * 1.2 or not Storey.in_vertical_view(gp + Vector3(0, 1.6, 0), p + Vector3(0, 1.2, 0)):
			continue  # a storey or more apart (a stair's height is in view: the rays decide)
		var flat := Vector2(p.x - gp.x, p.z - gp.z)
		if flat.length() < CLOSE and Storey.same(gp, p):
			return g
		var reach := 1.0
		if flat.length() > GuardScript.VIEW_RANGE * float(g.view_scale) * reach + MARGIN_M:
			continue
		var fwd: Vector3 = -g.global_basis.z
		if rad_to_deg(absf(Vector2(fwd.x, fwd.z).angle_to(flat))) > GuardScript.VIEW_HALF_ANGLE + MARGIN_DEG:
			continue
		var q := PhysicsRayQueryParameters3D.create(gp + Vector3(0, 1.6, 0), p + Vector3(0, 1.2, 0), DoorSwing.SIGHT_MASK)
		if space.intersect_ray(q).is_empty():
			return g
	return null


func _note_trail(id: int) -> void:
	var t: Array = _trail.get_or_add(id, [])
	var p := _body(id).global_position
	if t.is_empty() or (t[-1] as Vector3).distance_to(p) >= TRAIL_STEP:
		t.append(p)
		if t.size() > TRAIL_MAX:
			t.pop_front()


## Seen where you stand: back along the way you came (at most BACK_OFF_M) to the
## first spot he can't see, low; failing that, the nearest cover the navmesh
## reaches (_find_cover). True if it found one.
func _back_off(id: int) -> bool:
	if await _back_along(id):
		return true
	return await _find_cover(id)


## Cover nearby: the closest spot the navmesh reaches within COVER_M that no
## guard can see, not towards the one who's looking. Walked to by the navmesh.
const COVER_M: Array[float] = [2.0, 4.0, 6.0, 9.0, 12.0]
func _find_cover(id: int) -> bool:
	var me := _body(id)
	var here := me.global_position
	var g := _threat(id, here)
	var map := lvl.get_world_3d().navigation_map
	for r in COVER_M:
		var best := Vector3.INF
		var best_len := INF
		for k in 16:
			var a := TAU * k / 16.0
			var c := NavigationServer3D.map_get_closest_point(map, here + Vector3(cos(a), 0, sin(a)) * r)
			if not Storey.same(c, here) or _threat(id, c) != null:
				continue
			if g != null and Vector2(c.x - here.x, c.z - here.z).dot(Vector2(here.x - g.global_position.x, here.z - g.global_position.z)) < -0.5 * r:
				continue  # not past him
			var path := NavigationServer3D.map_get_path(map, NavigationServer3D.map_get_closest_point(map, here), c, true)
			if path.is_empty():
				continue
			var plen := 0.0
			for i in range(1, path.size()):
				plen += path[i - 1].distance_to(path[i])
			if plen < best_len and plen < r * 1.8:
				best_len = plen
				best = c
		if best != Vector3.INF:
			var path := NavigationServer3D.map_get_path(map, NavigationServer3D.map_get_closest_point(map, here), best, true)
			var dt := get_physics_process_delta_time()
			for pt in path:
				while me.global_position.distance_to(pt) > 0.05:
					me.global_position = me.global_position.move_toward(pt, PlayerScript.WALK_SPEED * dt)
					hidden[id] = float(hidden.get(id, 0.0)) + dt
					walked[id] = float(walked.get(id, 0.0)) + PlayerScript.WALK_SPEED * dt
					await get_tree().physics_frame
			# Back the same way later: the trail runs through it.
			for pt in path:
				_note_trail_at(id, pt)
			return true
	return false


func _note_trail_at(id: int, p: Vector3) -> void:
	var t: Array = _trail.get_or_add(id, [])
	t.append(p)
	if t.size() > TRAIL_MAX:
		t.pop_front()


func _back_along(id: int) -> bool:
	var me := _body(id)
	var t: Array = _trail.get(id, [])
	var gone := 0.0
	var dt := get_physics_process_delta_time()
	while not t.is_empty() and gone < BACK_OFF_M:
		var to: Vector3 = t[-1]
		if to.distance_to(me.global_position) < 0.3:
			t.pop_back()  # where you stand: no cover there
			continue
		if _threat(id, to) == null:
			# Walk there and stop.
			while me.global_position.distance_to(to) > 0.05:
				var step := minf(me.global_position.distance_to(to), PlayerScript.WALK_SPEED * dt)
				me.global_position = me.global_position.move_toward(to, step)
				gone += step
				hidden[id] = float(hidden.get(id, 0.0)) + dt
				await get_tree().physics_frame
			return true
		t.pop_back()
		var step2 := me.global_position.distance_to(to)
		while me.global_position.distance_to(to) > 0.05:
			var s := minf(me.global_position.distance_to(to), PlayerScript.WALK_SPEED * dt)
			me.global_position = me.global_position.move_toward(to, s)
			hidden[id] = float(hidden.get(id, 0.0)) + dt
			await get_tree().physics_frame
		gone += step2
	return false


## A guard walking his round past you with his back turned, within AMBUSH_M:
## step up behind him, take him down quietly and tie him (a careful crew's
## answer to a guard whose round keeps crossing its way). True if it did.
const AMBUSH_M := 5.0
const AMBUSH_ANGLE := 110.0
func _ambush(id: int) -> bool:
	if heist.is_unmasked(id) or heist.carried_item(id) != null:
		return false
	var me := _body(id)
	for g in lvl.guards:
		if not is_instance_valid(g) or g.off_duty or g.is_out() or g.tied or g.surrendered or g.alerted:
			continue
		var gp: Vector3 = g.global_position
		if not Storey.same(gp, me.global_position):
			continue
		var to := Vector2(me.global_position.x - gp.x, me.global_position.z - gp.z)
		if to.length() > AMBUSH_M:
			continue
		var fwd: Vector3 = -g.global_basis.z
		if rad_to_deg(absf(Vector2(fwd.x, fwd.z).angle_to(to))) < AMBUSH_ANGLE:
			continue
		var q := PhysicsRayQueryParameters3D.create(me.global_position + Vector3(0, 1.0, 0), gp + Vector3(0, 1.0, 0), DoorSwing.SIGHT_MASK)
		if not lvl.get_world_3d().direct_space_state.intersect_ray(q).is_empty():
			continue
		# Up behind him at a quick creep, then the takedown and the knot.
		var dt := get_physics_process_delta_time()
		for i in 240:
			var behind: Vector3 = g.global_position + g.global_basis.z * 0.8
			behind.y = me.global_position.y
			if me.global_position.distance_to(behind) < 0.15:
				break
			me.global_position = me.global_position.move_toward(behind, PlayerScript.WALK_SPEED * 1.3 * dt)
			await get_tree().physics_frame
		var target: String = "guard:" + str(g.name)
		var tds = heist.get_takedowns()
		if tds.get_takedown(target, id).get("kind", "") != "silent":
			return false
		var until: float = _now() + float(tds.SILENT_TIME)
		while _now() < until:  # the hold, a step behind him as he walks
			var b: Vector3 = g.global_position + g.global_basis.z * 0.8
			b.y = me.global_position.y
			me.global_position = me.global_position.move_toward(b, GuardScript.WALK_SPEED * 1.5 * dt)
			await get_tree().physics_frame
		_act(id, func() -> void: tds.take_down(id, target, true))
		_stashed(g)  # his body's sightings are this run's to count from here on
		for attempt in 6:
			var by: Vector3 = g.global_position + (me.global_position - g.global_position).normalized() * 0.7
			by.y = me.global_position.y
			var dy := absf(g.global_position.y - me.global_position.y)
			if attempt > 0 and dy > 0.5 and dy < Storey.HEIGHT * 1.2:
				# The knot didn't take: a body taken down on a stair slides down it,
				# as far as the storey below (High Street's vault stair, #621). Kneel
				# by him at his height.
				by.y = g.global_position.y
			me.global_position = by
			_act(id, func() -> void: heist.get_hostages()._start(id, "tie_guard:" + str(g.name), true))
			await _wait(heist.get_hostages().TIE_TIME + 0.4)
			if g.tied:
				break
		takedowns += 1
		_say(id, "takes %s down from behind and ties him (tied=%s)" % [g.name, g.tied])
		await _stash(id, g, target)
		return true
	return false


## A tied guard carried out of every other guard's sight: the nearest spot the
## navmesh reaches (within STASH_M) that no point of any guard's round on that
## storey can see. Carrying goes at carrying speed.
const STASH_M: Array[float] = [2.0, 3.5, 5.0, 7.0, 9.0, 12.0, 16.0, 20.0]
const STASH_CLEAR := 6.0
const ROUND_SAMPLE_M := 2.0
func _stash(id: int, g: Node3D, target: String) -> void:
	var me := _body(id)
	var here: Vector3 = g.global_position
	var map := lvl.get_world_3d().navigation_map
	var space := lvl.get_world_3d().direct_space_state
	var eyes: Array[Vector3] = []
	for o in lvl.guards:
		if o == g or not is_instance_valid(o) or o.off_duty or o.is_out() or o.tied:
			continue
		var w: Array = o.waypoints.duplicate()
		w.append(o.global_position)
		for i in w.size():
			var leg := NavigationServer3D.map_get_path(map, w[i], w[(i + 1) % w.size()], true)  # his round as he walks it
			for j in range(1, leg.size()):
				var a: Vector3 = leg[j - 1]
				var b: Vector3 = leg[j]
				var n := maxi(1, int(a.distance_to(b) / ROUND_SAMPLE_M))
				for k in n + 1:
					var e := a.lerp(b, float(k) / n)
					if absf(e.y - here.y) < Storey.HEIGHT and Vector2(e.x - here.x, e.z - here.z).length() < 30.0:
						eyes.append(e + Vector3(0, 1.6, 0))
	var spot := Vector3.INF
	for r in STASH_M:
		var best_len := INF
		for k in 16:
			var a := TAU * k / 16.0
			var c := NavigationServer3D.map_get_closest_point(map, here + Vector3(cos(a), 0, sin(a)) * r)
			if not Storey.same(c, here):
				continue
			var out_of_sight := true
			for e in eyes:
				if e.distance_to(c) > GuardScript.VIEW_RANGE + 3.0 or not Storey.same(e - Vector3(0, 1.6, 0), c):
					continue
				if Vector2(e.x - c.x, e.z - c.z).length() < STASH_CLEAR:
					out_of_sight = false  # right by his round: he'd trip over him
					break
				if space.intersect_ray(PhysicsRayQueryParameters3D.create(e, c + Vector3(0, 0.4, 0), DoorSwing.SIGHT_MASK)).is_empty():
					out_of_sight = false
					break
			if not out_of_sight:
				continue
			var path := NavigationServer3D.map_get_path(map, NavigationServer3D.map_get_closest_point(map, here), c, true)
			var plen := 0.0
			for i in range(1, path.size()):
				plen += path[i - 1].distance_to(path[i])
			if not path.is_empty() and plen < best_len and plen < r * 2.0:
				best_len = plen
				spot = c
		if spot != Vector3.INF:
			break
	if spot == Vector3.INF:
		_say(id, "leaves %s where he fell (nowhere out of sight nearby)" % g.name)
		_stashed(g)
		return
	_act(id, func() -> void: heist.get_limp_bodies().pick_up_target(id, target))  # in his arms (the pick-up spec)
	var path := NavigationServer3D.map_get_path(map, NavigationServer3D.map_get_closest_point(map, me.global_position), spot, true)
	var dt := get_physics_process_delta_time()
	for pt in path:
		while me.global_position.distance_to(pt) > 0.05:
			me.global_position = me.global_position.move_toward(pt, PlayerScript.CARRY_SPEED * dt)
			walked[id] = float(walked.get(id, 0.0)) + PlayerScript.CARRY_SPEED * dt
			await get_tree().physics_frame
	_act(id, func() -> void: heist.request_drop())
	var lb: LimpBodies = heist.get_limp_bodies()
	var t := 0.0
	while lb.body_for(g) != null and t < LimpBodies.WAKE_WAIT + 1.0:  # put down: up where he lies, still tied
		await _wait(0.25)
		t += 0.25
	if lb.body_for(g) == null and g.global_position.distance_to(spot) > 1.5:
		g.global_position = spot  # a body moved by hand: put down short of the spot
	_say(id, "carries %s out of sight (%.1f m)" % [g.name, here.distance_to(spot)])
	_stashed(g)


## A stashed body is out of the guards' own body rules (heist.get_bodies skips
## "dev_unseen"), like the crew; the run counts who'd have found it (close_calls).
var _bodies: Array[Node3D] = []
func _stashed(g: Node3D) -> void:
	g.set_meta("dev_unseen", true)
	if not g in _bodies:
		_bodies.append(g)


## Waited DISTRACT_AFTER s on guard `g`: the first time a coin past him;
## after that (a post he keeps), creep up while his back's turned and take him down.
var _coins := {}  # guard -> coins thrown at him
func _impatient(id: int, g: Node3D) -> void:
	var n: int = _coins.get(g, 0)
	_coins[g] = n + 1
	if n == 0:
		_distract(id, g)
		return
	if n == 1 and heist.carried_item(id) == null:
		await _stalk(id, g)  # a post he keeps: creep up and take him down
		return
	# Nothing else works on him: wait for the moment his back's turned the
	# longest and slip past (a close call the run counts, BOLD_S of nerve).
	_bold_until[id] = _now() + BOLD_S
	slips += 1
	_say(id, "slips past %s" % g.name)


## After a coin and a stalk, a careful crew stops waiting for a guard and goes.
const BOLD_S := 6.0
var _bold_until := {}  # id -> heist time
var slips := 0


func _bold(id: int) -> bool:
	return _now() < float(_bold_until.get(id, -1.0))


## Creep towards guard `g` while his back's turned (up to STALK_S), ducking
## still when he turns; within AMBUSH_M behind him, the takedown.
const STALK_S := 20.0
func _stalk(id: int, g: Node3D) -> void:
	var me := _body(id)
	var dt := get_physics_process_delta_time()
	var t := 0.0
	_say(id, "stalks %s" % g.name)
	while t < STALK_S and heist.is_active() and is_instance_valid(g) and not g.is_out() and not g.tied and not heist.is_alarm():
		if await _ambush(id):
			return
		var to := Vector2(me.global_position.x - g.global_position.x, me.global_position.z - g.global_position.z)
		var fwd: Vector3 = -g.global_basis.z
		var away := rad_to_deg(absf(Vector2(fwd.x, fwd.z).angle_to(to))) >= AMBUSH_ANGLE
		if not away and _threat(id, me.global_position) != null:
			await _back_off(id)  # he's turned this way: out of sight, and wait again
			return
		if away:
			var map := lvl.get_world_3d().navigation_map
			var path := NavigationServer3D.map_get_path(map, NavigationServer3D.map_get_closest_point(map, me.global_position),
				NavigationServer3D.map_get_closest_point(map, g.global_position), true)
			var next: Vector3 = path[1] if path.size() > 1 else g.global_position
			next.y = me.global_position.y if absf(next.y - me.global_position.y) < 0.5 else next.y
			me.global_position = me.global_position.move_toward(next, PlayerScript.CROUCH_SPEED * 1.6 * dt)
			_note_trail(id)
		me.set("crouching", true)
		hidden[id] = float(hidden.get(id, 0.0)) + dt
		t += dt
		await get_tree().physics_frame


## A coin thrown past guard `g`: he goes to look where it landed, away from the crew.
func _distract(id: int, g: Node3D) -> void:
	var me := _body(id)
	var away := g.global_position - me.global_position
	away.y = 0.0
	var at: Vector3 = g.global_position + away.normalized() * COIN_PAST
	var map := lvl.get_world_3d().navigation_map
	at = NavigationServer3D.map_get_closest_point(map, at)
	heist.make_noise(at, COIN_NOISE)
	distractions += 1
	_say(id, "throws a coin past %s" % g.name)


## Hold still at a gate for `seconds` of work, carefully: the work stops while
## a guard could see the spot (the holder ducks back out of view and comes back).
func hold(id: int, seconds: float, as_masked := false) -> void:
	var me := _body(id)
	var spot := me.global_position
	var left := seconds
	var wait_from := -1.0
	var dt := get_physics_process_delta_time()
	while left > 0.0 and heist.is_active():
		var g := _threat(id, spot, as_masked)
		if g == null:
			if me.global_position.distance_to(spot) > 0.05:
				await walk(id, [spot], PlayerScript.WALK_SPEED, false, true)
				continue
			left -= dt
			wait_from = -1.0
			await get_tree().physics_frame
			continue
		if wait_from < 0.0:
			wait_from = _now()
		elif _now() - wait_from >= DISTRACT_AFTER:
			await _impatient(id, g)
			wait_from = _now()
			continue
		if await _ambush(id):
			continue
		if me.global_position.distance_to(spot) < 0.1 and _threat(id, me.global_position) != null:
			await _back_off(id)
		me.set("crouching", true)
		hidden[id] = float(hidden.get(id, 0.0)) + dt
		await get_tree().physics_frame
	me.set("crouching", false)


## One tick of waiting about, carefully: low, and backing off if a guard can see you.
func lurk(id: int) -> void:
	var me := _body(id)
	me.set("crouching", true)
	if await _ambush(id):
		return
	if _threat(id, me.global_position) != null:
		await _back_off(id)
	hidden[id] = float(hidden.get(id, 0.0)) + get_physics_process_delta_time()
	await get_tree().physics_frame


## The mask on (MASK_TIME), out of every guard's view, before the first gate.
func mask_up(id: int) -> void:
	if not heist.is_unmasked(id):
		return
	await hold(id, HeistScript.MASK_TIME, true)
	_act(id, func() -> void: heist.request_mask_up())
