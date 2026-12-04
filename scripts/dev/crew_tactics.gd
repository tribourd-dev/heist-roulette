class_name CrewTactics
extends RefCounted
## Crew tactics for the on-foot bot (#393): what a careful solo player does
## that the naive way-in runs (WayInRuns, #385) don't. Played with real input
## through ScenarioRunner, like the runs themselves:
## - eyes: before each leg, wait until no guard, camera or (while carrying)
##   customer is looking at it, not just the guards;
## - the panel first: the laptop through the janitor's vent to the security
##   office, the cameras off, back out the same way;
## - a takedown: from behind and unseen (F), then tied (E, the knot), on the
##   guard who stands where we have to work;
## - customers: a tool or a bag in hand is "acting", so wait for nobody to see it.
## Like the naive bot it reads every NPC's position and facing, which a player
## can't: it plays a patient, well-informed solo player, not a typical one.

## How long to wait for a leg to clear before walking it anyway.
const LEG_WAIT := 30.0
## A guard this close to where we'll work, on the same floor and in the same
## room, gets taken down first.
const WORK_GUARD_RADIUS := 9.0
## The player's walk (player.gd WALK_SPEED), for closing on a guard.
const PLAYER_WALK := 4.5
const GuardScript := preload("res://scripts/gameplay/guard.gd")


# --- Eyes ------------------------------------------------------------------------------

## Is anyone looking at `point` (a floor point; checked at chest height)? A
## standing guard, a working camera, or, while we carry something, a customer.
static func eyes_on(r: ScenarioRunner, point: Vector3) -> bool:
	var h := r.heist()
	var at := point + Vector3(0, 1.2, 0)
	for g in h.get_guards():
		if not g.is_out() and g.sees(at):
			return true
	if h.cameras_on and not h.is_alarm():
		for c in r.get_tree().get_nodes_in_group("security_cameras"):
			if not c.is_jammed() and not c.get("broken") and c.sees_point(at):
				return true
	var me := r.player()
	if me != null and h.is_acting(me.name.to_int()) and h.state == WayInRuns.HeistScript.State.CASING:
		for c in h.get_civilians():
			if c is Civilian and c.cstate in [Civilian.CState.IDLE, Civilian.CState.WITNESS] and c.can_see_point(at):
				return true
	return false


## Could guard `g` see `p` soon: in his sight range (plus a step) and within
## 75 degrees of his facing (a small turn), or close enough to hear a walk?
static func threat(g: Node3D, p: Vector3) -> bool:
	if g.is_out() or not Storey.same(g.global_position, p):
		return false
	var d := Vector2(g.global_position.x, g.global_position.z).distance_to(Vector2(p.x, p.z))
	if d < Footsteps.WALK_RADIUS + 0.5:
		return true
	return d < GuardScript.VIEW_RANGE * float(g.get("view_scale")) + 1.5 and not back_to(g, p, 75.0)


## Is the route through `points` safe to walk now: no guard facing it (threat)
## with a clear line to it, and nobody looking at any of it (eyes_on)?
static func clear_now(r: ScenarioRunner, points: Array) -> bool:
	for g in r.heist().get_guards():
		for p: Vector3 in points:
			if threat(g, p) and not Scenarios._walled_off(r, g, p):
				return false
	for p: Vector3 in points:
		if eyes_on(r, p):
			return false
	return true


## Is the run over for us: caught, or the heist no longer on?
static func lost(r: ScenarioRunner) -> bool:
	return WayInRuns._caught(r) or not r.heist().is_active()


## Wait (up to `max_s`) until the route through `points` is clear (clear_now).
## Stops early in the alarm (too late to wait) or once the run is lost.
static func wait_eyes_clear(r: ScenarioRunner, points: Array, max_s := LEG_WAIT) -> bool:
	if r.heist().is_alarm():
		return true
	return await r.wait_for(func() -> bool: return lost(r) or clear_now(r, points), max_s) and not lost(r)


## Points every 2 m along the leg `a` -> `b`, ending at `b` (where we'll be
## when we stop). Pure.
static func leg_points(a: Vector3, b: Vector3) -> Array:
	var n := maxi(1, ceili(a.distance_to(b) / 2.0))
	var out: Array = []
	for k in range(1, n + 1):
		out.append(a.lerp(b, float(k) / n))
	return out


## Walk path items `from` -> `to` one leg at a time. Before each leg, wait
## until nobody would see us on it. While waiting: if a guard in the way has
## his back to us and can be caught, take him down and tie him then and there;
## if someone could see where we stand, step back a path point and wait there.
## A guard still in the way after LEG_WAIT is taken down (or tried).
static func walk(r: ScenarioRunner, path: Array, from: int, to: int, loud := false) -> bool:
	var step := 1 if to >= from else -1
	var i := from
	while i != to:
		if lost(r):
			return false
		var nxt := i + step
		if not loud and not r.heist().is_alarm():
			await _wait_leg(r, path, i, nxt, step)
		if lost(r) or not await WayInRuns.walk_path(r, path, i, nxt, loud):
			return false
		i = nxt
	return true


## The wait before the leg `i` -> `nxt` (see walk). Ends standing at `i`.
static func _wait_leg(r: ScenarioRunner, path: Array, i: int, nxt: int, step: int) -> void:
	var h := r.heist()
	var here: Vector3 = WayInRuns._pt(r, path[i])
	var leg := leg_points(here, WayInRuns._pt(r, path[nxt]))
	var back := i - step
	var t := 0.0
	var backed := false
	while t < LEG_WAIT and not lost(r) and not h.is_alarm():
		if clear_now(r, leg):
			break
		# A guard on the leg with his back to us: catch him now, before he turns.
		var mine: Vector3 = r.player().global_position
		for g in h.get_guards():
			if leg.any(func(p: Vector3) -> bool: return threat(g, p)) and catchable(g, mine) 					and Vector2(g.global_position.x, g.global_position.z).distance_to(Vector2(mine.x, mine.z)) < 7.0:
				await take_down_and_tie(r, g)
				await _back_to(r, here)
				break
		# Someone could see where we stand: step back out of it (once), wait there.
		if not backed and back >= 0 and back < path.size() and not clear_now(r, [r.player().global_position]):
			backed = true
			await WayInRuns.walk_path(r, path, i, back)
			await r.wait_for(func() -> bool: return lost(r) or clear_now(r, leg + [here]), LEG_WAIT)
			if not lost(r):
				await WayInRuns.walk_path(r, path, back, i)
			continue
		await r.wait(0.25)
		t += 0.25
	if not lost(r) and not h.is_alarm() and not clear_now(r, leg):
		# A guard who won't move on (he walks this stretch): take him down.
		await clear_spot(r, leg[-1])
		await _back_to(r, here)


## After a gate: if it brought guards to look (a forced door, a drill's
## whine), walk back two path points, out of the way, wait for them to give
## up and walk back (up to a minute), then return.
static func lie_low(r: ScenarioRunner, path: Array, stand: int) -> void:
	var h := r.heist()
	await r.wait(0.5)
	var coming := func() -> bool:
		for g in h.get_guards():
			if not g.is_out() and g.is_investigating():
				return true
		return false
	if h.is_alarm() or not coming.call():
		return
	# Two points back: one is often on the way they come round to look.
	var hide := maxi(stand - 2, 0)
	r.note("a gate drew guards: lying low at path point %d" % hide)
	await WayInRuns.walk_path(r, path, stand, hide)  # a walk: a sprint is heard 9 m off
	await r.wait_for(func() -> bool: return lost(r) or h.is_alarm() or not coming.call(), 60.0)
	if lost(r):
		return
	await r.wait(3.0)
	await walk(r, path, hide, stand)


## Back to `spot` (a world point) standing up, after a takedown took us off it.
static func _back_to(r: ScenarioRunner, spot: Vector3) -> void:
	if lost(r):
		return
	if r.player().get("crouching") == true:
		await r.tap("crouch")
	await r.walk_to(spot, [], 0.45, 15.0)


# --- Takedowns -------------------------------------------------------------------------

## Standing guards near `spot` (same floor, within `radius`, no wall between).
static func guards_near(r: ScenarioRunner, spot: Vector3, radius := WORK_GUARD_RADIUS) -> Array:
	var out: Array = []
	for g in r.heist().get_guards():
		if g.is_out() or not Storey.same(g.global_position, spot):
			continue
		if Vector2(g.global_position.x, g.global_position.z).distance_to(Vector2(spot.x, spot.z)) > radius:
			continue
		if Scenarios._walled_off(r, g, spot):
			continue
		out.append(g)
	return out


## Is guard `g`'s back to `p` (it lies more than `deg` degrees off his facing)?
static func back_to(g: Node3D, p: Vector3, deg := 110.0) -> bool:
	var fwd: Vector3 = -g.global_basis.z
	var to: Vector3 = p - g.global_position
	fwd.y = 0.0
	to.y = 0.0
	return to.length() < 0.1 or rad_to_deg(fwd.angle_to(to)) > deg


## Can we get in behind guard `g` from `from` before he turns? His back is to
## us and the rest of his leg (to his next waypoint, at his walk) lasts longer
## than walking up to just outside his hearing (a crouch closes no gap on a
## walking guard: both 2.2 m/s), with a margin. The last few metres close as
## he turns his next corner (take_down_and_tie cuts it), or not at all on a
## long straight: a heuristic, not a promise.
static func catchable(g: Node3D, from: Vector3) -> bool:
	if not back_to(g, from, 125.0):
		return false
	var raw = g.get("waypoints")
	if not raw is Array or (raw as Array).is_empty():
		return true  # he stands: his back is enough
	var wps: Array = raw
	var next: Vector3 = wps[int(g.get("_wp")) % wps.size()]
	var left := Vector2(g.global_position.x, g.global_position.z).distance_to(Vector2(next.x, next.z)) / GuardScript.WALK_SPEED
	var gap := Vector2(g.global_position.x, g.global_position.z).distance_to(Vector2(from.x, from.z))
	var walk_in := maxf(0.0, gap - (Footsteps.WALK_RADIUS + 0.4)) / (PLAYER_WALK - GuardScript.WALK_SPEED)
	return left > walk_in + 1.0


## Take guard `g` down silently from behind (hold F) and tie him (hold E, the
## knot). Waits for his back, closes in behind him, keeps holding while he
## walks. Returns whether he ends up tied.
static func take_down_and_tie(r: ScenarioRunner, g: Node3D, max_s := 60.0) -> bool:
	var h := r.heist()
	var tds: Takedowns = h.get_takedowns()
	var target := "guard:" + g.name
	var t := 0.0
	var holding := false
	var me := r.player()
	var crouch_cd := 0.0
	while t < max_s and not g.is_down() and not h.is_alarm() and not WayInRuns._caught(r):
		me = r.player()
		var back: Vector3 = g.global_basis.z  # his forward is -z
		back.y = 0.0
		back = back.normalized()
		var behind: Vector3 = g.global_position + back * 0.9
		var to_me: Vector3 = (me.global_position - g.global_position) * Vector3(1, 0, 1)
		# Close in only while his back is to us (we're behind his shoulders);
		# while he faces our way, hold still where we are and let him turn.
		var behind_him: bool = to_me.length() < 1.6 or back_to(g, me.global_position)
		var goal := behind if behind_him else me.global_position
		var flat := (goal - me.global_position) * Vector3(1, 0, 1)
		var face := (g.global_position + Vector3(0, 1.1, 0)) if flat.length() < 1.6 or not behind_him else (goal + Vector3(0, 1.4, 0))
		var want := face - (me.global_position + Vector3(0, 1.5, 0))
		var want_yaw := atan2(-want.x, -want.z)
		var dyaw := wrapf(want_yaw - me.global_rotation.y, -PI, PI)
		var pitch_want := atan2(want.y, Vector2(want.x, want.z).length())
		var head: Node3D = me.get("_head")
		var dpitch := pitch_want - (head.rotation.x if head != null else 0.0)
		r.look(clampf(dyaw, -0.3, 0.3), clampf(dpitch, -0.2, 0.2))
		# Move while the gap's open; stop on his heels, a step off him (any
		# closer and the crosshair starts inside him).
		var gap := to_me.length()
		# Footsteps (Footsteps.WALK_RADIUS, 3 m): walk up to just outside his
		# hearing, then crouch, silent, and close in as he rounds his corners.
		crouch_cd -= r.get_physics_process_delta_time()
		var want_crouch := gap < Footsteps.WALK_RADIUS + 0.4
		if want_crouch != (me.get("crouching") == true) and crouch_cd <= 0.0:
			await r.tap("crouch")  # a toggle
			crouch_cd = 0.3
		if flat.length() > 0.4 and gap > 1.1:
			r.press("move_up")
		else:
			r.release("move_up")
		if gap < 0.75:
			r.press("move_down")
		else:
			r.release("move_down")
		var offer: Dictionary = tds.get_takedown(target, me.name.to_int())
		if offer.get("kind", "") == "silent" and me.get("aim_target") == target:
			if not holding:
				r.press("takedown")
				holding = true
		elif holding and not tds.actions.has(me.name.to_int()):
			r.release("takedown")  # lost him: let go and close in again
			holding = false
		await r.get_tree().physics_frame
		t += r.get_physics_process_delta_time()
	r.release("move_up")
	r.release("move_down")
	if holding:
		r.release("takedown")
	await r.frames(3)
	if not g.is_down():
		me = r.player()
		r.note("no takedown on %s after %.1f s (alarm %s, me %s, him %s yaw %d, suspicion %.2f, aiming at '%s', offer %s)" % [g.name, t, h.is_alarm(),
			me.global_position if me else Vector3.ZERO, g.global_position, int(rad_to_deg(g.global_rotation.y)), g.get("suspicion"),
			me.get("aim_target") if me else "", tds.get_takedown(target, me.name.to_int()) if me else {}])
		return false
	r.note("took %s down quietly after %.1f s" % [g.name, t])
	return await tie(r, g)


## Hold E on the guard out cold and press at the knot (like tie_with_knot).
static func tie(r: ScenarioRunner, g: Node3D) -> bool:
	await r.aim_at(g.global_position + Vector3(0, 0.3, 0))
	r.press("interact")
	var t := 0.0
	var pressed := false
	while t < 10.0 and not g.tied and g.is_down():
		await r.get_tree().physics_frame
		t += r.get_physics_process_delta_time()
		var gauge: Dictionary = r.player().interact_gauge
		if pressed or gauge.is_empty():
			continue
		if absf(gauge.needle - (gauge.lo + gauge.hi) / 2.0) < (gauge.hi - gauge.lo) * 0.25:
			r.release("interact")
			await r.get_tree().process_frame
			await r.get_tree().physics_frame
			r.press("interact")
			pressed = true
			for k in 3:
				await r.get_tree().physics_frame
			r.release("interact")  # a tap: the tie carries on by itself
	r.release("interact")
	await r.wait_for(func() -> bool: return g.tied or not g.is_down(), 4.0)
	return r.check("tied %s up" % g.name, true, g.tied)


## Take down and tie every standing guard who'd see us work at `spot`.
static func clear_spot(r: ScenarioRunner, spot: Vector3, radius := WORK_GUARD_RADIUS) -> bool:
	for g in guards_near(r, spot, radius):
		if not await take_down_and_tie(r, g):
			return false
	return true


# --- A keycard, quietly ---------------------------------------------------------------

## The barista's keycard (the cafe's staff), cloned like a careful crew: into
## the cafe when nobody would see the cloner, then only from behind her ("stay
## out of their sight") while no customer is looking, then back to the street.
static func clone(r: ScenarioRunner) -> bool:
	var h := r.heist()
	var barista: Node3D = null
	for c in h.get_civilians():
		if c.name == "Barista":
			barista = c
	var cloner = h.carried_item(r.player().name.to_int())
	if barista == null or cloner == null:
		return r.check("cloned the barista's keycard", true, false)
	var outside := WayInRuns._pt(r, Vector3(-21, 0, 3))
	var inside := WayInRuns._pt(r, Vector3(-21, 0, -1))
	await wait_eyes_clear(r, leg_points(WayInRuns._pt(r, WayInRuns.STREET), outside) + leg_points(outside, inside), 60.0)
	await r.walk_to(inside, [outside], 0.6, 20.0)
	var t := 0.0
	while not cloner.card and t < 90.0 and not WayInRuns._caught(r) and not h.is_alarm():
		var me := r.player()
		var free: bool = barista.cstate == Civilian.CState.IDLE and back_to(barista, me.global_position, 110.0) and not eyes_on(r, me.global_position)
		if not free:
			await r.wait(0.25)
			t += 0.25
			continue
		var behind: Vector3 = barista.global_position + barista.global_basis.z * Vector3(1, 0, 1) * 1.0
		await r.walk_to(behind, [], 0.35, 3.0)
		await r.aim_at(barista.global_position + Vector3(0, 1.1, 0))
		await r.hold("interact", func() -> bool:
			return cloner.card or barista.cstate != Civilian.CState.IDLE or not back_to(barista, r.player().global_position, 100.0), 3.0)
		t += 3.5
	var ok: bool = r.check("cloned the barista's keycard (from behind)", true, cloner.card)
	await wait_eyes_clear(r, leg_points(inside, outside) + leg_points(outside, WayInRuns._pt(r, WayInRuns.STREET)), 30.0)
	await r.walk_to(WayInRuns._pt(r, WayInRuns.STREET), [inside, outside], 0.6, 20.0)
	return ok


# --- The panel first ---------------------------------------------------------------------

## The cameras off before the way in: the laptop from the van, through the
## janitor's vent (its grates open with a tool in hand) into the security
## office, the office guard taken down and tied, the panel hacked (its
## handshakes like lock pins), the laptop dropped, back out the vent.
static func panel_run(r: ScenarioRunner) -> bool:
	var h := r.heist()
	if not h.cameras_on:
		return true
	var vent := WayInRuns._way(h.level, "vent")
	var panel: Node3D = h.level.obstacles.get("panel")
	if vent.is_empty() or panel == null:
		return r.check("the bank has the vent and the panel", true, false)
	var gp := WayInRuns.gate_floor_points(h.level, vent)
	var s1 := WayInRuns.stand_index(vent.path, gp.get("vent_hall", Vector3.ZERO))
	var s2 := WayInRuns.stand_index(vent.path, gp.get("vent_office", Vector3.ZERO))
	var end: int = vent.path.size() - 1
	if not await Scenarios.mask_up(r):
		return false
	if not await Scenarios.take_tool(r, "laptop"):
		return false
	if not await walk(r, vent.path, 0, s1):
		return r.check("reached the janitor's vent with the laptop", true, false)
	if not r.check("opened vent_hall (hands, laptop in hand)", true, await WayInRuns._open(r, vent, {"gate": "vent_hall", "tool": "", "stand": s1})):
		return false
	if not await walk(r, vent.path, s1, s2):
		return false
	if not r.check("opened vent_office (hands, laptop in hand)", true, await WayInRuns._open(r, vent, {"gate": "vent_office", "tool": "", "stand": s2})):
		return false
	# Out of the duct: the office guard first. Put the laptop down to have empty
	# hands (a takedown needs them), take him down, then pick it up again.
	# The office guard walks the whole room (its four corners, 8 x 8.5 m), so
	# anyone standing in it counts, not just near the panel.
	var office := WayInRuns._pt(r, vent.path[end])
	var guards := guards_near(r, office, 13.0)
	if not guards.is_empty():
		# Out of the duct while he isn't looking at its mouth, so the laptop
		# lands on the office floor (not in the duct, where we can't reach it
		# again), then empty hands for him.
		var mouth := WayInRuns._pt(r, vent.path[end - 1])
		await r.wait_for(func() -> bool:
			for g in guards:
				if not g.is_out() and not catchable(g, mouth):
					return false
			return true, 60.0)
		if lost(r):
			return false
		if not await WayInRuns.walk_path(r, vent.path, s2, end - 1):
			return false
		await r.tap("drop")
		var laptop_at: Vector3 = r.player().global_position
		for g in guards:
			if not await take_down_and_tie(r, g):
				return false
		if not await _pick_up_tool(r, "laptop", laptop_at):
			return false
	if guards.is_empty() and not await WayInRuns.walk_path(r, vent.path, s2, end):
		return false
	await r.walk_to(Vector3(panel.global_position.x, 0, panel.global_position.z + 1.0), [], 0.35, 6.0)
	await r.aim_at(panel.global_position)
	var off: bool = await Scenarios.pick_lock(r, func() -> bool: return not h.cameras_on, 25.0)
	r.check("cameras off at the panel (laptop, hold E)", true, off)
	await r.tap("drop")
	# Back through the duct to the janitor's closet, and wait there, out of
	# sight, until the whole way out through the public hall is clear.
	if not await WayInRuns.walk_path(r, vent.path, end, s1):
		return false
	var out: Array = []
	for i in range(s1, 0, -1):
		out.append_array(leg_points(WayInRuns._pt(r, vent.path[i]), WayInRuns._pt(r, vent.path[i - 1])))
	var clear := await wait_eyes_clear(r, out, 90.0)
	r.note("the hall %s from the closet" % ("cleared" if clear else "never cleared (90 s)"))
	if not await WayInRuns.walk_path(r, vent.path, s1, 0):
		return r.check("back out of the vent to the street", true, false)
	return off


## Pick tool `tool_id` up off the floor: the one nearest `near` (where we
## stood when we put it down). Back to that spot, aim at it, and hold E only
## once the crosshair is on it (a cash drawer on the desk beside it would be
## picked up instead); otherwise step a little closer and aim again.
static func _pick_up_tool(r: ScenarioRunner, tool_id: String, near: Vector3) -> bool:
	var h := r.heist()
	var tool: Node3D = null
	for t in h.get_tools():
		if t.tool_id == tool_id and t.get("carried_by") in [0, null] 				and (tool == null or t.global_position.distance_to(near) < tool.global_position.distance_to(near)):
			tool = t
	if tool == null:
		return r.check("found the %s again" % tool_id, true, false)
	var me_id := r.player().name.to_int()
	var want := "item:" + tool.name
	if r.player().get("crouching") == true:
		await r.tap("crouch")
	await r.walk_to(Vector3(near.x, r.player().global_position.y, near.z), [], 0.3, 10.0)
	var got := false
	for attempt in 6:
		if h.carried_item(me_id) != null and h.carried_tool(me_id) != tool_id:
			await r.tap("drop")  # a mistaken pick-up: put it down
		await r.aim_at(tool.global_position)
		if r.player().get("aim_target") != want:
			var to: Vector3 = (tool.global_position - r.player().global_position) * Vector3(1, 0, 1)
			if to.length() > 0.6:
				await r.walk_to(r.player().global_position + to.normalized() * minf(0.4, to.length() - 0.5), [], 0.15, 1.5)
			continue
		got = await r.hold("interact", func() -> bool: return h.carried_tool(me_id) == tool_id, 3.0)
		if got:
			break
	if not got:
		r.note("%s pick-up missed: me %s, it at %s, aiming at '%s', offer %s, can act %s, carrying %s" % [tool_id, r.player().global_position, tool.global_position,
			r.player().get("aim_target"), h.get_interaction(want, me_id), h.can_act(me_id), h.carried_item(me_id)])
	return r.check("picked the %s up again" % tool_id, true, got)
