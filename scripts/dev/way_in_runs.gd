class_name WayInRuns
extends RefCounted
## On-foot heists, one per way into the bank (#385): played with real input
## from the van to the loot and back, no teleports. A pure planner turns a way
## in (Level.approaches(): its path and gates) into steps a solo player takes
## with one carry slot: fetch a tool from the van, walk to the gate, open it,
## drop the tool, and so on; then haul loot home until the goal is met, and
## leave. The runner below plays the steps through ScenarioRunner.

const HeistScript := preload("res://scripts/gameplay/heist.gd")

## What opens each gate: a van tool id, "" for bare hands (a grate's screws,
## or forcing a keycard door, loud), or "teller" (the inside job).
const GATE_TOOLS := {
	"skylight": "glass_cutter", "vault": "drill", "vent_hall": "", "vent_office": "",
	"cafe_wall": "drill", "dock_door": "", "utility_gate": "bolt_cutters",
	"vault_floor": "thermal_charge", "exec_door": "keycard_cloner",
}
## The street, by the van (every approach's path starts here).
const STREET := Vector3(0, 0, 3)
## Inside the van zone (HeistScript.VAN_ZONE), where carried loot is secured.
const VAN_SPOT := Vector3(0, 0, 4.6)


# --- The plan (pure, unit-tested) ------------------------------------------------

## Crew tactics (#393): keycard doors are swiped with the barista's cloned
## card, quietly, instead of forced (loud).
const CREW_GATE_TOOLS := {"dock_door": "keycard_cloner"}


## Index of the path point to stand on to open a gate at `gate` (its floor
## point): the start of the leg passing nearest to it.
static func stand_index(path: Array, gate: Vector3) -> int:
	var best := 0
	var best_d := INF
	for i in range(1, path.size()):
		var a := ApproachCheck.point_of(path[i - 1])
		var b := ApproachCheck.point_of(path[i])
		var d := gate.distance_to(Geometry3D.get_closest_point_to_segment(gate, a, b))
		if d < best_d - 0.01:
			best_d = d
			best = i - 1
	return best


## The steps for way in `way` (an approaches() entry), given each gate's floor
## point (gate_floor_points()). Steps are dictionaries with a "do" key:
## mask; tool (take `tool` at the van); clone (the cafe barista's keycard);
## walk (`from` -> `to`, path indices); gate (open `gate` with `tool` from path
## point `stand`; the teller walks us on `to` the vault); drop; haul (loot
## from path point `from` until `goal`: "score" or "quiet", home by `home`:
## "back" the same way or "inside" through the hall); leave. `crew`: with
## CREW_GATE_TOOLS (#393).
static func plan(way: Dictionary, gate_points: Dictionary, crew := false) -> Array:
	var tools := GATE_TOOLS.duplicate()
	if crew:
		tools.merge(CREW_GATE_TOOLS, true)
	var path: Array = way.path
	var steps: Array = []
	var at := 0
	var gates: Array = way.gates.duplicate()
	gates.sort_custom(func(a: String, b: String) -> bool:
		return stand_index(path, gate_points.get(a, Vector3.ZERO)) < stand_index(path, gate_points.get(b, Vector3.ZERO)))
	var carrying := ""
	for gi in gates.size():
		var g: String = gates[gi]
		var s := stand_index(path, gate_points.get(g, Vector3.ZERO))
		var tool: String = "teller" if way.id == "inside" and g == "vault" else tools.get(g, "")
		# A bare-hands gate before a tool's gate: take that tool along from the
		# van (forcing a door works with it in hand), not a trip back for it.
		if tool == "" and at == 0 and carrying == "" and gi + 1 < gates.size():
			var next_tool: String = tools.get(gates[gi + 1], "")
			if next_tool not in ["", "keycard_cloner"] and not (way.id == "inside"):
				steps.append({"do": "tool", "tool": next_tool})
				carrying = next_tool
		if tool == "teller":
			# Grab her in the hall (path point 1) and walk her to the vault door.
			if at != 1:
				steps.append({"do": "walk", "from": at, "to": 1})
			steps.append({"do": "gate", "gate": g, "tool": tool, "stand": 1, "to": s})
			at = s
			continue
		if tool != "" and carrying != tool:
			if at != 0:
				steps.append({"do": "walk", "from": at, "to": 0})
				at = 0
			steps.append({"do": "tool", "tool": tool})
			carrying = tool
			if tool == "keycard_cloner":
				steps.append({"do": "clone"})
		if at != s:
			steps.append({"do": "walk", "from": at, "to": s})
			at = s
		steps.append({"do": "gate", "gate": g, "tool": tool, "stand": s})
		if tool != "":
			steps.append({"do": "drop"})
			carrying = ""
	var drops := path.any(func(p) -> bool: return ApproachCheck.is_drop(p))
	steps.append({"do": "haul", "from": at, "goal": "score" if way.kind == "loud" or way.id == "inside" else "quiet",
		"home": "inside" if drops else "back"})
	steps.append({"do": "leave"})
	# Mask up as late as possible: a customer crosses the public hall unnoticed,
	# but tools and gates need a mask (and masks don't come off).
	for i in steps.size():
		if steps[i].do in ["tool", "gate", "haul"]:
			steps.insert(i, {"do": "mask"})
			break
	return steps


## Each of `way`'s gates' floor points on `level` (the obstacle's x and z, on
## its storey's floor), unmirrored like the path.
static func gate_floor_points(level: Level, way: Dictionary) -> Dictionary:
	var out := {}
	for g: String in way.gates:
		var o: Node3D = level.obstacles.get(g)
		if o == null:
			continue
		var p := o.global_position
		if level.mirrored:
			p.x = -p.x
		out[g] = Vector3(p.x, snappedf(p.y - 1.4, Storey.HEIGHT), p.z)
	return out


# --- The run (real input through ScenarioRunner) ----------------------------------

## Play way in `id` start to finish. Checks each step, then the goal. `calm`:
## guards, cameras and customers on hold (the way's mechanics end to end, one
## bag home); otherwise the real thing, its goal by kind. `crew` (#393): the
## same plan played with crew tactics (CrewTactics): the panel first, eyes on
## cameras and customers too, takedowns where we work.
static func run(r: ScenarioRunner, id: String, calm := false, crew := false) -> void:
	Network.dev_lemon = "none"  # the route under test, not a lemon tool (lemon_tools covers those)
	if not await Scenarios.host_from_menu(r):
		return
	if not await Scenarios.start_heist_at_van(r):
		return
	var h := r.heist()
	var way := _way(h.level, id)
	if not r.check("the bank has the way in %s" % id, true, not way.is_empty()):
		return
	var steps := plan(way, gate_floor_points(h.level, way), crew)
	r.set_meta("calm", calm)
	r.set_meta("crew", crew)
	if calm:
		for n: Node in h.level.guards + h.level.cameras + h.level.civilians:
			if n is CollisionObject3D:
				# Still there to bump into and aim at (the barista's keycard).
				(n as CollisionObject3D).disable_mode = CollisionObject3D.DISABLE_MODE_KEEP_ACTIVE
			n.process_mode = Node.PROCESS_MODE_DISABLED
		steps[-2].goal = "one"
	if crew and way.kind != "social":
		# The social ways cross the public hall unmasked as customers; the panel
		# detour masks at the van (its laptop), and masks don't come off.
		steps.insert(0, {"do": "panel"})
	r.note("%s (%s)%s: %s" % [way.name, way.kind, " with crew tactics" if crew else "", " > ".join(steps.map(_label))])
	var seen := {"alarm": -1.0}
	var t0: float = r._now()
	var watch := func() -> void:
		if seen.alarm < 0.0 and h.is_alarm():
			seen.alarm = r._now() - t0
			r.note("the alarm rang at %.1f s, me at %s" % [seen.alarm, r.player().global_position if r.player() else Vector3.ZERO])
	r.get_tree().physics_frame.connect(watch)
	var ok := true
	var alarm_at_leave := false
	for s: Dictionary in steps:
		if not h.is_active() or _caught(r):
			r.note("stopped before %s: %s" % [_label(s), "caught" if _caught(r) else HeistScript.State.keys()[h.state]])
			ok = false
			break
		if s.do == "leave":
			alarm_at_leave = h.is_alarm()
		ok = await _step(r, way, s)
		if not ok:
			if _caught(r):
				r.note("caught during %s (not a stuck route)" % _label(s))
			break
	r.get_tree().physics_frame.disconnect(watch)
	var escaped: bool = h.state == HeistScript.State.ESCAPED
	r.note("cash $%d of a $%d score line; alarm at %.1f s; %s" % [h.cash, h.score_line(), seen.alarm, HeistScript.State.keys()[h.state]])
	var goal: String = steps[-2].goal
	# The game's own verdict (game.gd): escaped with the haul (the score line
	# secured, or the job done).
	var won: bool = escaped and h.haul_ok()
	if goal == "one":
		r.check("the way in works end to end, guards on hold (%s)" % id, true, ok and escaped and h.cash > 0)
	elif goal == "quiet":
		r.check("the goal: a win with no alarm (%s)" % id, true, ok and won and not alarm_at_leave and seen.alarm < 0.0)
	else:
		r.check("the goal: a win, escaped with the score (%s)" % id, true, ok and won)


static func _label(s: Dictionary) -> String:
	match s.do:
		"tool":
			return "take %s" % s.tool
		"walk":
			return "walk %d-%d" % [s.from, s.to]
		"gate":
			return "%s (%s)" % [s.gate, s.tool if s.tool != "" else "hands"]
		"haul":
			return "haul to %s, home %s" % [s.goal, s.home]
		"panel":
			return "the panel first (laptop, vent)"
	return s.do


static func _way(level: Level, id: String) -> Dictionary:
	for w in level.approaches():
		if w.id == id:
			return w
	return {}


static func _caught(r: ScenarioRunner) -> bool:
	var h := r.heist()
	var me := r.player()
	return me == null or h.is_cuffed(me.name.to_int()) or h.is_nabbed(me.name.to_int())


## Path item `item` on this layout (odd seeds mirror x).
static func _pt(r: ScenarioRunner, item) -> Vector3:
	var p := ApproachCheck.point_of(item)
	return Vector3(-p.x, p.y, p.z) if r.heist().level.mirrored else p


static func _step(r: ScenarioRunner, way: Dictionary, s: Dictionary) -> bool:
	var h := r.heist()
	var me_id := r.player().name.to_int()
	match s.do:
		"mask":
			return await Scenarios.mask_up(r)
		"tool":
			return await Scenarios.take_tool(r, s.tool)
		"clone":
			if r.get_meta("crew", false):
				return await CrewTactics.clone(r)
			return await _clone(r)
		"panel":
			return r.check("cameras off before the way in", true, await CrewTactics.panel_run(r))
		"walk":
			# Quietly: masked, wait for the guards to clear the way. Loudly: just run.
			var loud: bool = way.kind == "loud"
			if r.get_meta("crew", false):
				return r.check("walked %s %d -> %d" % [way.id, s.from, s.to], true, await CrewTactics.walk(r, way.path, s.from, s.to, loud and h.is_alarm()))
			if not h.is_unmasked(me_id) and not loud:
				await _wait_clear(r, way.path, s.from, s.to)
			return r.check("walked %s %d -> %d" % [way.id, s.from, s.to], true, await walk_path(r, way.path, s.from, s.to, loud))
		"gate":
			if r.get_meta("crew", false) and s.tool != "teller" and not h.is_alarm():
				# Nobody to watch us work: take down whoever stands there.
				if not await CrewTactics.clear_spot(r, _pt(r, way.path[s.stand])) and _caught(r):
					return false
				var me := r.player()
				if me.get("crouching") == true and not ApproachCheck.is_crouch(way.path[s.stand]):
					await r.tap("crouch")
				await r.walk_to(_pt(r, way.path[s.stand]), [], 0.45, 15.0)
			var opened: bool = r.check("opened %s (%s)" % [s.gate, s.tool if s.tool != "" else "hands"], true, await _open(r, way, s))
			if opened and r.get_meta("crew", false) and s.tool != "teller":
				await CrewTactics.lie_low(r, way.path, s.stand)
			return opened
		"drop":
			if h.carried_item(me_id) != null:
				await r.tap("drop")
			return r.check("dropped the tool", true, h.carried_item(me_id) == null)
		"haul":
			return await _haul(r, way, s)
		"leave":
			return r.check("drove off in the van", true, await _leave(r))
	return false


## Walk path items from index `from` to `to` (either way), crouching on the
## path's crawl legs. Returns false if a leg doesn't arrive.
static func walk_path(r: ScenarioRunner, path: Array, from: int, to: int, sprint := false) -> bool:
	var step := 1 if to >= from else -1
	var i := from
	while i != to:
		var prev := i
		i += step
		var me := r.player()
		if me == null or _caught(r):
			return false
		# A crawl leg: either end of it is a crouch point (into, along or out of a duct).
		var want_crouch := ApproachCheck.is_crouch(path[i]) or ApproachCheck.is_crouch(path[prev])
		if want_crouch != (me.get("crouching") == true):
			await r.tap("crouch")
		if not await r.walk_to(_pt(r, path[i]), [], 0.45, 25.0, sprint and not want_crouch):
			if _caught(r):
				return false
			r.note("stuck walking to path point %d %s at %s" % [i, _pt(r, path[i]), r.player().global_position if r.player() else Vector3.ZERO])
			return false
	var me2 := r.player()
	if me2 != null and me2.get("crouching") == true and not ApproachCheck.is_crouch(path[to]):
		await r.tap("crouch")
	return true


## Masked, wait (up to a minute) until no guard is near or watching the path
## from `from` to `to`. (It reads every guard's position, which a player can't.)
static func _wait_clear(r: ScenarioRunner, path: Array, from: int, to: int) -> bool:
	if r.heist().is_alarm() or r.get_meta("calm", false):
		return true  # too late for that: run (or nobody's watching)
	var pts: Array = []
	var step := 1 if to >= from else -1
	var i := from
	while i != to:
		i += step
		pts.append(_pt(r, path[i]))
	if pts.is_empty():
		return true
	return await Scenarios.wait_clear(r, pts, 60.0, 6.0)


## Is gate `id` open?
static func gate_open(h: Node, id: String) -> bool:
	if h.get(id + "_open") != null:
		return bool(h.get(id + "_open"))
	var o = h.level.obstacles.get(id)
	return o != null and o.get("open") == true


static func _open(r: ScenarioRunner, way: Dictionary, s: Dictionary) -> bool:
	var h := r.heist()
	var o: Node3D = h.level.obstacles.get(s.gate)
	if o == null:
		return false
	if gate_open(h, s.gate):
		return true
	match s.tool:
		"teller":
			return await _teller(r, way, s)
		"drill":
			await _aim_gate(r, o)
			return await _drill(r, s.gate, 40.0)
		"thermal_charge":
			return await _charge(r, way, s, o)
	await _aim_gate(r, o)
	var me := r.player()
	var info: Dictionary = o.get_interaction(str(o.get("interact_id")), me.name.to_int()) if o.has_method("get_interaction") else {}
	if str(info.get("puzzle", "")) == "circle":  # the glass cutter traces its circle now (#631)
		await r.tap("interact")
		return await Scenarios.solve_circle(r, me.puzzle_panel(), func() -> bool: return gate_open(h, s.gate), 8.0)
	if str(info.get("puzzle", "")) == "pump":  # the bolt cutters pump their handles now (#632)
		await r.tap("interact")
		return await Scenarios.solve_pump(r, me.puzzle_panel(), func() -> bool: return gate_open(h, s.gate), 8.0)
	await r.hold("interact", func() -> bool: return gate_open(h, s.gate), 8.0)
	return gate_open(h, s.gate)


## Aim at the gate: its middle, or chest height for a tall door or wall.
static func _aim_gate(r: ScenarioRunner, o: Node3D) -> void:
	var p := o.global_position
	var me := r.player()
	if me != null and p.y - me.global_position.y > 1.0 and p.y - me.global_position.y < 2.5:
		p.y = me.global_position.y + 1.3
	await r.aim_at(p)


## The drill's heat dance (DrillHeat): hold until it runs hot, ease off till
## it cools, hold again, until the gate opens.
static func _drill(r: ScenarioRunner, job: String, max_s: float) -> bool:
	var h := r.heist()
	var heat: DrillHeat = h.get_drill_heat()
	var t := 0.0
	var holding := false
	while not gate_open(h, job) and t < max_s and not _caught(r):
		var hv: float = heat.jobs.get(job, {}).get("h", 0.0)
		if not holding and hv < 0.3:
			r.press("interact")
			holding = true
		elif holding and hv >= 0.7:
			r.release("interact")
			holding = false
		await r.get_tree().physics_frame
		t += r.get_physics_process_delta_time()
	if holding:
		r.release("interact")
	return gate_open(h, job)


## The thermal charge: set it (2 s), back off along the corridor, relight a fizzle.
static func _charge(r: ScenarioRunner, way: Dictionary, s: Dictionary, plug: Node3D) -> bool:
	var h := r.heist()
	var stand := _pt(r, way.path[s.stand])
	var away := _pt(r, way.path[maxi(s.stand - 1, 0)])
	for attempt in 3:
		await r.walk_to(stand, [], 0.4, 8.0)
		await _aim_gate(r, plug)
		await r.hold("interact", func() -> bool: return plug.is_burning() or gate_open(h, s.gate), 4.0)
		await r.walk_to(away, [], 0.6, 8.0, true)
		await r.wait_for(func() -> bool: return gate_open(h, s.gate) or plug.fizzled, 10.0)
		if gate_open(h, s.gate):
			break
	await r.walk_to(stand, [], 0.4, 8.0)
	return gate_open(h, s.gate)


## The inside job: grab the teller in the hall (hold E, keep holding) and walk
## her to the vault door; she opens it over 20 s.
static func _teller(r: ScenarioRunner, way: Dictionary, s: Dictionary) -> bool:
	var h := r.heist()
	var teller: Node3D = h.level.get("teller")
	if teller == null:
		return false
	# Round the counter first: she follows in a straight line, so grab her from
	# the path point nearest her (behind the counter), not across it.
	var k: int = s.stand
	for j in range(s.stand, s.to + 1):
		if _pt(r, way.path[j]).distance_to(teller.global_position) < _pt(r, way.path[k]).distance_to(teller.global_position):
			k = j
	await walk_path(r, way.path, s.stand, k)
	var me := r.player()
	await r.walk_to(teller.global_position + ((me.global_position - teller.global_position) * Vector3(1, 0, 1)).normalized() * 1.1, [], 0.35, 10.0)
	await r.aim_at(teller.global_position + Vector3(0, 1.1, 0))
	r.press("interact")
	await r.wait(1.0)
	var i: int = k
	while i < s.to:
		i += 1
		await r.walk_to(_pt(r, way.path[i]), [], 0.5, 12.0)
	# Right up to the door, so she's in range too (2.5 m of it, 1.2 m behind us).
	var door: Vector3 = h.vault_door_position()
	var me_at: Vector3 = r.player().global_position
	await r.walk_to(door + ((me_at - door) * Vector3(1, 0, 1)).normalized() * 0.9, [], 0.3, 4.0)
	await r.aim_at(h.level.obstacles.vault.global_position)
	await r.wait_for(func() -> bool: return h.vault_open or _caught(r), 35.0)
	if not h.vault_open:
		r.note("the teller at %s (%.1f m from the door), escorted by %s, opening %.2f" % [teller.global_position,
			teller.global_position.distance_to(door), teller.get("escorted_by"), teller.get("opening")])
	r.release("interact")
	return h.vault_open


## The cafe barista's keycard: walk into the cafe, step up to her while she's
## idle and hold E with the cloner (2 s), then back to the street.
static func _clone(r: ScenarioRunner) -> bool:
	var h := r.heist()
	var barista: Node3D = null
	for c in h.get_civilians():
		if c.name == "Barista":
			barista = c
	var cloner = h.carried_item(r.player().name.to_int())
	if barista == null or cloner == null:
		return r.check("cloned the barista's keycard", true, false)
	var outside := _pt(r, Vector3(-21, 0, 3))
	var inside := _pt(r, Vector3(-21, 0, -1))
	await r.walk_to(inside, [outside], 0.6, 20.0)
	var t := 0.0
	while not cloner.card and t < 40.0 and not _caught(r):
		await r.walk_to(barista.global_position, [], 1.6, 3.0)
		await r.aim_at(barista.global_position + Vector3(0, 1.1, 0))
		await r.hold("interact", func() -> bool: return cloner.card, 3.0)
		t += 4.0
	if not cloner.card:
		var head: Vector3 = r.player().get("_head").global_position
		var q := PhysicsRayQueryParameters3D.create(head, barista.global_position + Vector3(0, 1.1, 0), 1 | 2 | 4)
		q.collide_with_areas = true
		q.exclude = [r.player().get_rid()]
		var hit := r.player().get_world_3d().direct_space_state.intersect_ray(q)
		r.note("no clone: me %s, the barista at %s (state %s, layer %d), aiming at '%s', the ray hits %s" % [r.player().global_position, barista.global_position,
			barista.get("cstate"), barista.collision_layer, r.player().get("aim_target"), hit.get("collider") if hit else "nothing"])
	var ok: bool = r.check("cloned the barista's keycard", true, cloner.card)
	await r.walk_to(_pt(r, STREET), [inside, outside], 0.6, 20.0)
	return ok


## Haul loot home until the goal: from the end of the way in, the best bag
## near it, home (back the same way, or through the hall), into the van zone.
static func _haul(r: ScenarioRunner, way: Dictionary, s: Dictionary) -> bool:
	var h := r.heist()
	var trip_way := way if s.home == "back" else _way(h.level, "inside")
	var at: int = s.from
	var on_way := way
	var trips := 0
	while trips < 6 and h.is_active() and not _caught(r):
		# To the last point but one: the loot lies about the way's end (bags in a
		# vault can stand on its last point).
		var near_end: int = maxi(on_way.path.size() - 2, at)
		if r.get_meta("crew", false):
			if not await CrewTactics.walk(r, on_way.path, at, near_end):
				return r.check("reached the loot (%s)" % way.id, true, false)
		else:
			await _wait_clear(r, on_way.path, at, on_way.path.size() - 1)
			if not await walk_path(r, on_way.path, at, near_end):
				return r.check("reached the loot (%s)" % way.id, true, false)
		var bag = _best_bag(r, _pt(r, on_way.path[-1]))
		if bag == null:
			r.note("no loot left near the end of the way in")
			break
		# Step up to it from our side (a drawer sits on a desk): about 1 m off.
		var off: Vector3 = (r.player().global_position - bag.global_position) * Vector3(1, 0, 1)
		var stand_at: Vector3 = bag.global_position + off.normalized() * minf(1.0, off.length())
		await r.walk_to(stand_at, [], 0.35, 10.0)
		await r.aim_at(bag.global_position)
		var me_id := r.player().name.to_int()
		await r.hold("interact", func() -> bool: return bag.carried_by == me_id, 3.0)
		if bag.carried_by != me_id:
			r.note("pick-up missed: me %s, %s at %s, aiming at '%s', offer %s, carrying %s, can act %s" % [r.player().global_position, bag.name, bag.global_position,
				r.player().get("aim_target"), h.get_interaction("item:" + bag.name, me_id), h.carried_item(me_id), h.can_act(me_id)])
		if not r.check("picked up %s ($%d)" % [bag.name, bag.value], true, bag.carried_by == me_id):
			return false
		var cash0: int = h.cash
		# Home from wherever the loot was: back to the way's last point but one first.
		var home_from: int = trip_way.path.size() - 2
		await r.walk_to(_pt(r, trip_way.path[home_from]), [], 0.6, 8.0)
		var home := false
		if r.get_meta("crew", false):
			home = await CrewTactics.walk(r, trip_way.path, home_from, 0, h.is_alarm())
		else:
			await _wait_clear(r, trip_way.path, home_from, 0)
			home = await walk_path(r, trip_way.path, home_from, 0, true)
		if not home:
			return r.check("carried the loot home (%s)" % way.id, true, false)
		await r.walk_to(VAN_SPOT, [], 0.5, 6.0)
		await r.wait_for(func() -> bool: return h.cash > cash0, 3.0)
		r.check("secured %s at the van" % bag.name, true, h.cash > cash0)
		trips += 1
		if s.goal == "one" or h.haul_ok():
			break
		await r.walk_to(_pt(r, STREET), [], 0.5, 6.0)
		on_way = trip_way
		at = 0
	return h.cash > 0


## The most valuable loose bag within 7 m of `near` on its floor (no job items
## or bonuses).
static func _best_bag(r: ScenarioRunner, near: Vector3):
	var best = null
	for b in r.heist().get_bags():
		if b.secured or b.carried_by != 0 or b.get("bonus") == true or b.has_meta("bonus") or b.get("job") == true:
			continue
		if b.global_position.distance_to(near) > 7.0 or absf(b.global_position.y - near.y) > 2.0:
			continue
		if best == null or b.value > best.value or (b.value == best.value and b.global_position.distance_to(near) < best.global_position.distance_to(near)):
			best = b
	return best


## Hold E at the van until it drives off (it waits out a flooded engine).
static func _leave(r: ScenarioRunner) -> bool:
	var h := r.heist()
	await r.walk_to(Vector3(0, 0, 6.0), [], 0.5, 6.0)
	await r.aim_at(Vector3(0, 1.2, 7.5))
	var t := 0.0
	while h.state != HeistScript.State.ESCAPED and h.is_active() and t < 30.0:
		await r.hold("interact", func() -> bool: return h.state == HeistScript.State.ESCAPED, 3.0)
		t += 3.0
	return h.state == HeistScript.State.ESCAPED
