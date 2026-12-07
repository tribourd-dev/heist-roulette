class_name HSScenarios
extends RefCounted
## The High Street Branch's input-driven scenarios, played through ScenarioRunner with real key and mouse
## events like the rest (scenarios.gd lists them):
##
## - hs_mine_walk (#863): the old mine on foot. Run it hosted on the level, e.g.
##   `-- --host --start-heist --level=high_street --seed=0 --start-at=-24,0,-17 --scenario=hs_mine_walk`.
##   From the café's kitchen: into the freezer, down the hatch's ladder, through the cellar's doorway, the
##   pit bottom and its haulage road, the squeeze under the roof fall (crouched), down the incline and the
##   trestle, round the bank's footing, across the chamber and up the crates; up the rope ladder into the
##   vault; a bag of cash picked up, taken down the hole, carried back up the whole mine and put in the old
##   coal hoist, which is sent up. W, the mouse, C and E throughout (HSWaysIn's own path, both ways).
##   The hatch is heaved and the boards pulled with a held E. Assisted, and said so in its notes: the
##   freezer's boxes and the cellar's rack are moved aside for it and the vault's floor is opened (the
##   drill job is --dev-vault-route-run's), and the guards, cameras and customers stand still.

const DEFS := {
	"hs_mine_walk": {"timeout": 420.0, "about": "High Street on foot: the freezer hatch, the cellar, the whole mine, the squeeze, up into the vault, a bag carried back to the coal hoist"},  # i18n-ignore
}


static func run(n: String, r: ScenarioRunner) -> void:
	match n:
		"hs_mine_walk":
			await _mine_walk(r)


static func _room(r: ScenarioRunner) -> String:
	var lvl: Level = r.heist().level
	var p := lvl.to_local(r.player().global_position)
	return HSRooms.room_at(Storey.of(p.y + 0.3), -p.x if lvl.mirrored else p.x, p.z)


## Walks `path` from index `from` to `to` (WayInRuns.walk_path) and notes how far and how long.
static func _leg(r: ScenarioRunner, what: String, path: Array, from: int, to: int) -> bool:
	var t0 := Time.get_ticks_msec()
	var at0 := r.player().global_position
	var ok := await WayInRuns.walk_path(r, path, from, to)
	var metres := 0.0
	var step := 1 if to >= from else -1
	for i in range(from, to, step):
		metres += ApproachCheck.point_of(path[i]).distance_to(ApproachCheck.point_of(path[i + step]))
	r.check(what, true, ok)
	r.note("%s: %.1f m of path in %.1f s, from %s to %s (in %s)" % [what, metres, (Time.get_ticks_msec() - t0) / 1000.0, at0, r.player().global_position, _room(r)])
	return ok


## On a ladder: S until our feet are under `y` (level space). A player on the rungs climbs with W and goes down with S.
static func _down(r: ScenarioRunner, y: float) -> bool:
	var lvl: Level = r.heist().level
	return await r.hold("move_down", func() -> bool: return lvl.to_local(r.player().global_position).y < y, 12.0)


## Up onto something a jump high: W towards `goal`, Space every half second, until we're there.
static func _hop(r: ScenarioRunner, goal: Vector3) -> bool:
	var t := 0.0
	var next := 0.0
	var there := false
	r.press("move_up")
	while t < 10.0 and not there:
		var me := r.player()
		var flat := (goal - me.global_position) * Vector3(1, 0, 1)
		there = flat.length() < 0.5 and me.global_position.y > goal.y - 0.15
		var dyaw := wrapf(atan2(-flat.x, -flat.z) - me.global_rotation.y, -PI, PI)
		if absf(dyaw) > 0.02:
			r.look(clampf(dyaw, -0.25, 0.25), 0.0)
		if me.global_position.y > goal.y - 0.15:
			r.release("jump")  # up: just walk to it
		elif t >= next:
			next = t + 0.5
			r.press("jump")
		elif t >= next - 0.4:
			r.release("jump")
		await r.get_tree().physics_frame
		t += r.get_physics_process_delta_time()
	r.release("jump")
	r.release("move_up")
	await r.frames(3)
	r.note("hopped for %.1f s towards %s: now at %s" % [t, goal, r.player().global_position])
	return there


## Hold E on `bag` until it's ours.
static func _take(r: ScenarioRunner, bag: Node3D, me: int) -> bool:
	var off: Vector3 = (r.player().global_position - bag.global_position) * Vector3(1, 0, 1)
	if off.length() > 1.1:
		await r.walk_to(bag.global_position + off.normalized(), [], 0.35, 15.0)
	await r.aim_at(bag.global_position)
	await r.hold("interact", func() -> bool: return bag.carried_by == me, 3.0)
	return bag.carried_by == me


static func _mine_walk(r: ScenarioRunner) -> void:
	if not await r.wait_for(func() -> bool: return r.player() != null and r.heist() != null and r.heist().is_active(), 20.0):
		r.check("hosted on the High Street with the heist running (--host --start-heist --level=high_street)", true, false)
		return
	var h := r.heist()
	var lvl := h.level as HighStreetLevel
	if not r.check("the level is the High Street Branch", true, lvl != null):
		return
	await r.wait(1.0)
	for n in h.get_guards() + h.get_civilians() + h._cameras:
		n.process_mode = Node.PROCESS_MODE_DISABLED
	r.note("assisted: guards, cameras and customers stand still")
	var way := {}
	for a: Dictionary in lvl.approaches():
		if a.id == "cafe":
			way = a
	var path: Array = way.path
	# From the kitchen: the path point nearest us on the ground floor.
	var start := 0
	var best := INF
	for i in path.size():
		var p := WayInRuns._pt(r, path[i])
		var d := p.distance_to(r.player().global_position)
		if absf(p.y) < 0.1 and d < best:
			best = d
			start = i
	var crates := path.size() - 1  # the mark on the crates: the last point at the platform's height that isn't a climb
	while crates > 0 and (ApproachCheck.is_climb(path[crates]) or absf(ApproachCheck.point_of(path[crates]).y - (Storey.y(-3) + HSMineBreach.PLATFORM_H)) > 0.01):
		crates -= 1
	var squeeze := -1
	var road := -1
	for i in path.size():
		var p := ApproachCheck.point_of(path[i])
		if squeeze < 0 and ApproachCheck.is_crouch(path[i]) and p.y < -3.0:
			squeeze = i
		if road < 0 and is_equal_approx(p.x, HSMineshaft.MAIN_X) and is_equal_approx(p.z, -31.3):
			road = i
	r.check("the way has its road and its squeeze", true, road > start and squeeze > road and crates > squeeze)
	# The freezer: its boxes set down in the kitchen and the hatch heaved open (its own request, not a held E).
	var hatch_i := start
	while hatch_i < road and not ApproachCheck.is_drop(path[hatch_i + 1]):
		hatch_i += 1
	if not await _leg(r, "the kitchen into the freezer, to the hatch", path, start, hatch_i):
		return
	var hatch: HSFreezerHatch = lvl.obstacles[HSCafeBack.HATCH_ID]
	var boxes: Array = hatch.boxes.duplicate()
	for i in boxes.size():
		(boxes[i] as Node3D).global_position = lvl._m(Vector3(-28.8 + 0.8 * (i % 3), 0.3 + 0.5 * int(i / 3.0), -22.6))
	await r.frames(10)
	r.check("nothing left on the hatch", 0, hatch.blocked())
	r.note("assisted: the freezer's boxes moved off the hatch")
	r.check("masked up", true, await Scenarios.mask_up(r))
	await r.aim_at(hatch.global_position)
	await r.hold("interact", func() -> bool: return hatch.open, 8.0)
	if not r.check("the hatch heaved open (hold E)", true, hatch.open):
		r.note("aiming at '%s', offer %s" % [r.player().get("aim_target"), hatch.get_interaction(HSCafeBack.HATCH_ID, r.player().name.to_int())])
		return
	await r.wait(1.0)
	var boards_i := hatch_i
	while boards_i < road and not (absf(ApproachCheck.point_of(path[boards_i]).x - HSCafeBack.BOARDS_AT.x) < 0.01 and ApproachCheck.point_of(path[boards_i]).y < -3.0):
		boards_i += 1
	await _leg(r, "onto the ladder in the hatch", path, hatch_i, hatch_i + 2)
	if not r.check("down the hatch's ladder (S on the rungs)", true, await _down(r, Storey.y(-1) + 0.2)):
		return
	if not await _leg(r, "off the ladder and across the cellar to the boarded doorway", path, hatch_i + 3, boards_i):
		return
	r.check("in the old wine cellar", "CEL", _room(r))
	var boards: HSCellarBoards = lvl.obstacles[HSCafeBack.BOARDS_ID]
	var k := 0
	for it: Node3D in boards.movables:
		var q := lvl.to_local(it.global_position)
		if HSCafeBack.BOARDS_FRONT.has_point(Vector2(-q.x if lvl.mirrored else q.x, q.z)):
			it.global_position = lvl._m(Vector3(-26.5 + 1.2 * k, Storey.y(-1) + 0.3, -22.2))
			k += 1
	await r.frames(10)
	r.note("assisted: what stood before the boards moved aside")
	await r.aim_at(boards.global_position)
	await r.hold("interact", func() -> bool: return boards.open, 10.0)
	if not r.check("the boards pulled off (hold E)", true, boards.open):
		r.note("aiming at '%s', offer %s" % [r.player().get("aim_target"), boards.get_interaction(HSCafeBack.BOARDS_ID, r.player().name.to_int())])
		return
	await r.wait(0.5)
	if not await _leg(r, "through the cellar's doorway into the pit bottom, onto the haulage road", path, boards_i, road):
		return
	r.check("in the old coal workings", "MIN", _room(r))
	var foot := crates - 5  # HSMineBreach.walk_down: four climb points up the crates' step and top, then the mark
	if not await _leg(r, "along the road, crouched through the squeeze, down the incline and the trestle, round the footing, across the chamber", path, road, foot):
		return
	r.check("up the crates (W and Space)", true, await _hop(r, WayInRuns._pt(r, path[crates])))
	r.check("under the vault", "UVL", _room(r))
	var plug: HSVaultFloor = lvl.obstacles[HSVaultFloor.ID]
	r.check("standing on the crates under the mark", true, plug.in_reach(r.player().global_position))
	ApproachCheck.open_gates(lvl, {"gates": [HSVaultFloor.ID]})
	r.note("assisted: the vault's floor opened (the drill job is --dev-vault-route-run's)")
	await r.wait(0.5)
	if not await _leg(r, "up the rope ladder into the vault", path, crates, path.size() - 1):
		return
	await r.wait(0.5)
	r.check("in the vault", "VLT", _room(r))
	# A bag of cash: picked up, taken down the hole, carried back to the hoist.
	var me := r.player().name.to_int()
	var bag: Node3D = null
	var near := INF
	for b in h.get_bags():
		if b.secured or b.get("locked") or b.get("bonus") or b.get("kind") == "gold" or b.carried_by != 0:
			continue
		var d: float = b.global_position.distance_to(r.player().global_position)
		if absf(b.global_position.y - r.player().global_position.y) < 2.0 and d < near:
			near = d
			bag = b
	if not r.check("cash in the vault", true, bag != null):
		return
	if not r.check("picked up %s in the vault" % bag.name, true, await _take(r, bag, me)):
		return
	# Back to the hole's edge: the bag let go (G) over the hole, then down after it.
	var top := plug.top_point()
	await r.walk_to(WayInRuns._pt(r, path[path.size() - 2]), [WayInRuns._pt(r, path[path.size() - 1])], 0.3, 15.0)
	await r.aim_at(top)
	await r.tap("drop")
	await r.wait(1.5)
	var below := lvl.to_local(bag.global_position).y < Storey.y(-2) - 1.0
	r.note("the bag let go at the hole's edge: %s (y %.2f)" % ["fell through onto the crates" if below else "stayed on the vault's floor", lvl.to_local(bag.global_position).y])
	if not below:
		await _take(r, bag, me)
		r.note("picked it up again: carrying it down through the hole instead")
	await r.walk_to(top, [], 0.25, 8.0)
	r.check("down the rope ladder (S on the rungs)", true, await _down(r, Storey.y(-3) + HSMineBreach.PLATFORM_H + 0.3))
	await r.wait(0.8)
	r.check("down the hole, under the vault again", "UVL", _room(r))
	if bag.carried_by != me:
		await _take(r, bag, me)
	if not r.check("carrying %s under the vault" % bag.name, true, bag.carried_by == me):
		return
	await r.walk_to(WayInRuns._pt(r, path[crates]), [], 0.5, 8.0)
	if not await _leg(r, "the bag carried back: down the crates, the chamber, the footing, up the trestle and the incline, the squeeze, the road", path, crates, road):
		return
	r.check("still carrying the bag in the workings", true, bag.carried_by == me and _room(r) == "MIN")
	var panel: Node3D = lvl.obstacles[HSMineBreach.HOIST_ID + "_0"]
	var hoist: LootLift = lvl.coal_hoist
	await r.walk_to(WayInRuns._pt(r, Vector3(-23.3, Storey.y(-1), -30.85)), [], 0.3, 12.0)
	await r.aim_at(panel.global_position)
	await r.hold("interact", func() -> bool: return str(bag.name) in hoist.inside, 4.0)
	if not r.check("the bag is in the coal hoist", true, str(bag.name) in hoist.inside):
		r.note("at %s aiming at '%s', offer %s" % [r.player().global_position, r.player().get("aim_target"), h.get_interaction(HSMineBreach.HOIST_ID + "_0", me)])
		return
	await r.wait(0.6)
	await r.aim_at(panel.global_position)
	await r.hold("interact", func() -> bool: return hoist.moving or hoist.at_stop() == 1, 4.0)
	r.check("the hoist goes up", true, hoist.moving or hoist.at_stop() == 1)
	r.check("no alarm", false, h.is_alarm())
