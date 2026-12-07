extends GutTest
## The forgotten coal mine under the vault (#830; HSMineBreach, HSVaultFloor):
## the rooms (the mine keeps its own lines, under the vault, no way back to the
## old coal store's hatch), every room's role, the drill job up through the
## vault's floor (longer than the thermal lock, only from the crate platform),
## its noise upstairs and the rumble's alarm, the hole it leaves (no collision,
## the rim, the rubble, the rope ladder; a bag dropped down it lands on the
## crates), Play again (shut, synced fields reset), the coal hoist (cash, not
## gold) and the café's way in ending up through the floor.

const HeistScript := preload("res://scripts/gameplay/heist.gd")
const MINE := ["TUN", "HED", "INC", "DRF", "UVL"]  # (#863: HED, the incline's head past the squeeze)

var heist
var lvl: HighStreetLevel
var me: Node3D


func before_all() -> void:
	heist = HeistScript.new()
	add_child(heist)
	var players := Node3D.new()
	add_child(players)
	heist.players_root = players
	me = Node3D.new()
	me.name = str(multiplayer.get_unique_id())
	players.add_child(me)
	heist._swap_level("high_street")
	lvl = heist.level


func after_all() -> void:
	var players: Node = heist.players_root
	remove_child(heist)
	heist.free()
	players.free()
	await wait_physics_frames(2)


func before_each() -> void:
	heist.reset_state()
	heist.get_drill_heat().jobs.clear()
	me.global_position = Vector3(40, 0, 40)
	for t in heist.get_tools():
		t.carried_by = 0
	_plug()._process(0.0)


func _id() -> int:
	return me.name.to_int()


func _plug() -> HSVaultFloor:
	return lvl.obstacles[HSVaultFloor.ID]


func _w(plan: Vector3) -> Vector3:
	return lvl.to_global(lvl._m(plan))


func _platform_top() -> Vector3:
	return _w(Vector3(-11.0, Storey.y(-3) + HSMineBreach.PLATFORM_H, -29.0))


func _hold(tool_id: String) -> void:
	for t in heist.get_tools():
		if t.carried_by == _id():
			t.carried_by = 0
	for t in heist.get_tools():
		if t.tool_id == tool_id and not t.has_meta("site_tool"):
			t.carried_by = _id()
			return


## Drill the vault's floor from the platform for `seconds` of holding (2 s bursts, as a careful driller).
func _drill_for(seconds: float) -> void:
	var heat: DrillHeat = heist.get_drill_heat()
	var plug := _plug()
	var held := 0.0
	while held < seconds and not plug.open:
		plug.request_action_start("drill:" + HSVaultFloor.ID, 0)
		for i in 40:
			heat.host_step(0.05)
		plug.request_action_end()
		held += 2.0
		for i in 12:
			heat.host_step(0.05)


func test_the_mine_runs_under_the_vault_on_its_own_lines() -> void:
	assert_true(HSRooms.room("CST").is_empty(), "the old coal store is gone")
	assert_eq(int(HSRooms.room("TUN").k), -1, "the crawl is still B1")
	assert_eq(HSRooms.room("TUN").kind, HSRooms.CRAWL, "and still a crawl")
	assert_false((HSRooms.room("TUN").rects as Array).is_empty(), "TUN keeps its rects")
	assert_eq(int(HSRooms.room("INC").k), -2)
	assert_eq(int(HSRooms.room("DRF").k), -3)
	assert_eq(int(HSRooms.room("UVL").k), -3)
	assert_eq(HSRooms.LOWEST, -3, "the mine's storey is built")
	assert_gt(Storey.y(-3), MoveGuard.FELL_BELOW, "above the fell-out-of-the-world line")
	assert_eq(HSRooms.room("UVL").name, "Under the vault")
	var c := HSMineBreach.BREACH.get_center()
	assert_eq(HSRooms.room_at(-2, c.x, c.y), "VLT", "the hole opens in the vault")
	assert_eq(HSRooms.room_at(-3, c.x, c.y), "UVL", "over the chamber")
	for corner: Vector2 in [HSMineBreach.BREACH.position, HSMineBreach.BREACH.end]:
		assert_eq(HSRooms.room_at(-2, corner.x, corner.y), "VLT", "the whole hole in the vault")
	assert_true(HSMineBreach.BREACH in HSLinks.holes_on(-2), "a real opening in the vault's floor")
	assert_true(HSMineBreach.PLATFORM.encloses(HSMineBreach.BREACH), "the crates under the whole hole")


func test_no_way_back_to_the_old_hatch() -> void:
	for d: Array in HSRooms.DOORS:
		assert_false(d[1] == "CST" or d[2] == "CST", "no door to the old coal store: %s" % [d])
		for code: String in MINE:
			if d[1] == code or d[2] == code:
				var other: String = d[2] if d[1] == code else d[1]
				assert_true(other in MINE or other == "MIN", "the mine joins only itself and the workings: %s" % [d])
	for l: Dictionary in HSLinks.LADDERS:
		assert_ne(str(l.id), "CoalHatchLadder", "the coal store's hatch ladder is gone")
	for s: Array in HSLinks.SHAFTS:
		var r: Rect2 = s[1]
		assert_ne(HSRooms.room_at(int(s[0]) - 1, r.get_center().x, r.get_center().y), "VLB", "no hole down into the vault lobby")
	assert_null(lvl.find_child("CoalHatchLadder", true, false), "nothing built for it")
	var cafe: Dictionary = {}
	for a: Dictionary in HSWaysIn.approaches():
		if a.id == "cafe":
			cafe = a
	assert_false(cafe.is_empty())
	assert_true(HSVaultFloor.ID in cafe.gates, "the café's way ends up through the vault's floor")
	assert_false("vault_door" in cafe.gates or "timelock_gate" in cafe.gates, "not through the time lock or the vault door")


func test_every_mine_room_has_a_role() -> void:
	for code: String in MINE + ["MIN", "CEL"]:
		assert_true(HSRoomRoles.ROWS.has(code), "%s has a role row" % code)
		assert_false((HSRoomRoles.ROWS[code].roles as Array).is_empty(), "%s has a role" % code)
	assert_true(HSRoomRoles.ROLE_VAULT in HSRoomRoles.ROWS.UVL.roles, "under the vault is the way into it")
	assert_false(HSRoomRoles.ROWS.has("CST"), "no row for the old coal store")
	assert_true("DRF" in HSRoomRoles.CUTTER_ROOMS, "the builders' cutters some nights")


func test_the_floor_is_a_long_drill_job_from_the_crates() -> void:
	heist.start_heist()
	var plug := _plug()
	assert_eq(heist.get_drill_heat().work_of(HSVaultFloor.ID), HSVaultFloor.WORK, "the job's own length")
	assert_eq(heist.get_drill_heat().work_of("vault_thermal"), DrillHeat.WORK, "others keep theirs")
	assert_gt(HSVaultFloor.WORK, DrillHeat.WORK * 3.0, "far longer than the thermal lock")
	me.global_position = _w(Vector3(-11.0, Storey.y(-3), -29.0))
	_hold("drill")
	assert_false(plug.in_reach(me.global_position), "off the crates, out of reach")
	assert_true(plug.get_interaction(HSVaultFloor.ID, _id()).get("info_only", false), "it says to climb up")
	me.global_position = _platform_top()
	assert_true(plug.in_reach(me.global_position), "on the crates, right under it")
	assert_true(str(plug.get_interaction(HSVaultFloor.ID, _id()).get("hold_action", "")).begins_with("drill:"),
		"the drill's hold job")
	me.global_position = _w(Vector3(-11.0, Storey.y(-2), -26.0))
	assert_true(plug.get_interaction(HSVaultFloor.ID, _id()).is_empty(), "from the vault it's just floor")
	me.global_position = _platform_top()
	_drill_for(DrillHeat.WORK * 1.5)
	assert_false(plug.open, "where the thermal lock would be through, the floor isn't")
	_drill_for(HSVaultFloor.WORK * 2.0)
	assert_true(plug.open, "through in the end")
	_hold("")


func test_drilling_is_heard_upstairs_and_the_rumble_rings_the_alarm() -> void:
	# The pure meter: quiet with nobody listening, slow cool, fast in the red, falls at rest.
	assert_eq(HSVaultFloor.rumble_step(0.3, true, false, false, 1.0), 0.3, "nobody near: no rumble")
	assert_almost_eq(HSVaultFloor.rumble_step(0.0, true, false, true, 1.0), HSVaultFloor.RUMBLE_HUM, 1e-6)
	assert_gt(HSVaultFloor.rumble_step(0.0, true, true, true, 1.0), HSVaultFloor.RUMBLE_HUM * 5.0, "the red's loud")
	assert_lt(HSVaultFloor.rumble_step(0.5, false, false, true, 1.0), 0.5, "rest and it fades")
	assert_lt(HSVaultFloor.WORK * HSVaultFloor.RUMBLE_HUM, 1.0, "a careful driller can finish with a guard upstairs")
	# The noise reaches the rounds: the vault lobby's guard hears it bucking, the archive's hears it run.
	var top := Vector3(HSMineBreach.BREACH.get_center().x, Storey.y(-2), HSMineBreach.BREACH.get_center().y)
	assert_true(Storey.hears(top, Vector3(4, Storey.y(-2), -24), HSVaultFloor.ABOVE_RED_RADIUS), "the vault lobby hears it buck")
	assert_true(Storey.hears(top, Vector3(-14, Storey.y(-1), -28), HSVaultFloor.ABOVE_HUM_RADIUS), "the archive hears it run")
	heist.start_heist()
	var plug := _plug()
	var noises: Array = []
	var on_noise := func(at: Vector3, radius: float, _walls: bool) -> void: noises.append([at, radius])
	heist.noise_made.connect(on_noise)
	me.global_position = _platform_top()
	_hold("drill")
	plug.request_action_start("drill:" + HSVaultFloor.ID, 0)
	for i in 30:
		heist.get_drill_heat().host_step(0.05)
		plug._physics_process(0.05)
	plug.request_action_end()
	heist.noise_made.disconnect(on_noise)
	var above := 0
	for nz: Array in noises:
		if absf((nz[0] as Vector3).y - plug.floor_y) < 0.01:
			above += 1
	assert_gt(above, 0, "drilling rings on the vault's floor, upstairs")
	# A full rumble while somebody drills: the alarm.
	assert_false(heist.is_alarm())
	plug.rumble = 1.0
	heist.get_drill_heat().jobs[HSVaultFloor.ID] = {"by": _id(), "h": 0.0, "p": 0.0}
	plug._physics_process(0.05)
	assert_true(heist.is_alarm(), "they heard it upstairs")
	heist.get_drill_heat().jobs.clear()
	_hold("")


func test_through_it_leaves_a_hole_a_ladder_and_play_again_shuts_it() -> void:
	heist.start_heist()
	var plug := _plug()
	plug.rumble = 0.4
	plug._open()
	plug._process(0.0)
	assert_true(plug.open)
	assert_eq(plug.collision_layer, 0, "no collision: a real hole")
	assert_true(plug.ladder.box.has_volume(), "the rope ladder's live")
	for n in plug.shown_open:
		assert_true(n.visible, "%s shows" % n.name)
	var names := {}
	for n in plug.shown_open:
		names[str(n.name).rstrip("0123456789")] = true
	for kind in ["BreachRim", "BreachRubble", "RopeLadder"]:
		assert_true(names.has(kind), "%s built" % kind)
	var box := plug.ladder.box
	assert_almost_eq(box.position.y, Storey.y(-3) + HSMineBreach.PLATFORM_H, 0.01, "from the crates")
	assert_gt(box.end.y, Storey.y(-2), "up past the vault's floor")
	# Synced for clients and late joiners: the hole (open) and the rumble.
	var synced: Array[String] = []
	for c in plug.get_children():
		if c is MultiplayerSynchronizer:
			for p in (c as MultiplayerSynchronizer).replication_config.get_properties():
				synced.append(str(p))
	assert_true(".:open" in synced, "the hole is synced")
	assert_true(".:rumble" in synced, "the rumble is synced")
	heist.reset_state()
	plug._process(0.0)
	assert_false(plug.open, "Play again: the floor's whole")
	assert_eq(plug.rumble, 0.0, "and quiet")
	assert_false(plug.ladder.box.has_volume(), "no ladder")
	for n in plug.shown_open:
		assert_false(n.visible, "%s hidden" % n.name)


func test_a_bag_dropped_down_the_hole_lands_on_the_crates() -> void:
	heist.start_heist()
	var plug := _plug()
	plug._open()
	plug._process(0.0)
	await wait_physics_frames(3)
	var bag: Node3D = null
	for b in heist.get_bags():
		if b.get("kind") != "gold" and not b.get("bonus"):
			bag = b
			break
	heist._drop_item(bag, plug.top_point() + Vector3(0, 0.3, 0))
	var y := lvl.to_local(bag.global_position).y
	assert_almost_eq(y, Storey.y(-3) + HSMineBreach.PLATFORM_H + 0.25, 0.1, "down the hole onto the crates")
	heist.reset_state()
	plug._process(0.0)
	await wait_physics_frames(3)
	heist._drop_item(bag, plug.top_point() + Vector3(0, 0.3, 0))
	assert_almost_eq(lvl.to_local(bag.global_position).y, Storey.y(-2) + 0.25, 0.1, "shut: it lands on the vault's floor")


func test_the_coal_hoist_takes_cash_not_gold() -> void:
	heist.start_heist()
	var hoist := lvl.coal_hoist
	assert_eq(hoist.lift_name, HSMineBreach.HOIST_ID)
	assert_false(hoist.physical, "loot only, never people")
	assert_eq(hoist.at_stop(), 0, "waiting in the workings")
	var panel: LiftPanel = lvl.obstacles[HSMineBreach.HOIST_ID + "_0"]
	var bottom := lvl.to_local(panel.global_position)
	assert_eq(HSRooms.room_at(-1, -bottom.x if lvl.mirrored else bottom.x, bottom.z), "MIN", "its panel's in the workings")
	var top := lvl.to_local((lvl.obstacles[HSMineBreach.HOIST_ID + "_1"] as Node3D).global_position)
	assert_eq(HSRooms.room_at(0, -top.x if lvl.mirrored else top.x, top.z), "BIN", "and in the bin yard")
	var gold: Node3D = null
	var cash: Node3D = null
	for b in heist.get_bags():
		if b.get("kind") == "gold" and gold == null:
			gold = b
		elif b.get("kind") != "gold" and not b.get("bonus") and cash == null:
			cash = b
	me.global_position = panel.global_position + Vector3(-0.6, -1.1, 0.9)
	if gold != null:
		gold.carried_by = _id()
		var o := panel.get_interaction(panel.interact_id, _id())
		assert_true(o.get("info_only", false), "gold's too heavy")
		assert_string_contains(str(o.prompt), "too heavy")
		gold.carried_by = 0
	cash.carried_by = _id()
	panel.request_interact(panel.interact_id)
	assert_true(str(cash.name) in hoist.inside, "cash goes in")
	heist.reset_state()
	assert_eq(hoist.at_stop(), 0, "Play again: back down in the workings")
	assert_true(hoist.inside.is_empty())


func test_the_walk_from_the_boards_to_the_crates() -> void:
	# The boards' doorway (-28, -26) to the platform's top, along the ways-in path (ApproachCheck's points).
	# (#863: west of the barrier, onto the haulage road, along it to the squeeze, the incline, the trestle.)
	var b1 := Storey.y(-1)
	var path: Array = [Vector3(-28, b1, -26.8), Vector3(-27.4, b1, -30.3), Vector3(HSMineshaft.MAIN_X, b1, -31.3),
		Vector3(HSMineshaft.MAIN_X, b1, -34.6), [Vector3(-22.8, b1, HSMineshaft.SQUEEZE_Z), "crouch"]]
	path.append_array(HSMineBreach.walk_down(Vector3(-21.2, b1, HSMineshaft.SQUEEZE_Z)))
	var total := 0.0
	var crawl := 0.0
	for i in range(1, path.size()):
		var a: Vector3 = ApproachCheck.point_of(path[i - 1])
		var b: Vector3 = ApproachCheck.point_of(path[i])
		total += a.distance_to(b)
		if ApproachCheck.is_crouch(path[i]):
			crawl += a.distance_to(b)
	gut.p("the boards to the crates: %.1f m (%.1f m crouched)" % [total, crawl])
	assert_between(total, 45.0, 70.0, "a real trek down, not a step")
	var end: Vector3 = ApproachCheck.point_of(path[-1])
	assert_almost_eq(end.y, Storey.y(-3) + HSMineBreach.PLATFORM_H, 0.01, "ends on the crates")


## Clipping (owner's rule, 2026-12-06): nothing placed for the mine pokes more than 2 cm into a wall,
## the vault's slab, an incline or another piece; a base resting on a floor or a top touching a ceiling is fine.
const CLIP := 0.02


func _mine_pieces() -> Array:
	var out: Array = HSMineBreach.pieces()
	# #863: the mineshaft's solid things (the square ones: the tipped tub lies askew), but not the stockpile,
	# which lies under the trestle by design (its own test below).
	for p: Array in HSMineshaft.SOLIDS:
		if float(p[3]) == 0.0 and p[0] != "CoalStockpile":
			out.append([p[0], p[1], p[2]])
	return out


func test_the_stockpile_lies_under_the_trestle() -> void:
	var n := 0
	for p: Array in HSMineshaft.SOLIDS:
		if p[0] != "CoalStockpile":
			continue
		n += 1
		var c: Vector3 = p[1]
		var s: Vector3 = p[2]
		assert_lt(c.y + s.y / 2.0, HSMineshaft.deck_y(c.x + s.x / 2.0) + 0.001, "the stockpile at x %.1f stays under the deck" % c.x)
		assert_almost_eq(c.y - s.y / 2.0, Storey.y(-3), 0.001, "on the drift's floor")
	assert_gt(n, 0)


func test_the_galleries_are_lined_smooth() -> void:
	# Every lining is a plain box off a wall of a mine room, inside that room, never thicker than the deep
	# family's 0.55 m; along the haulage road the two sides stand 2.6 m apart (the sets' posts flush with them).
	for r: Dictionary in HSMineshaft.linings():
		var box := HSMineshaft.lining_box(r)
		assert_gt(box.size.x, 0.0)
		assert_gt(box.size.z, 0.0)
		assert_gt(box.size.y, 1.0, "a lining is a wall's height")
		assert_lte(minf(box.size.x, box.size.z), 0.55 + 0.001)
		var mid := box.get_center()
		var found := false
		for k: int in [-1, -2, -3]:
			found = found or HSRooms.room_at(k, mid.x, mid.z) in ["MIN", "TUN", "HED", "INC", "DRF", "UVL"]
		assert_true(found, "the lining at (%.1f, %.1f) is in the mine" % [mid.x, mid.z])
	var clear := (4.0 - Level.WALL_T) - 2.0 * float(HSMineshaft.DEPTH.deep)
	assert_almost_eq(clear, 2.6, 0.001, "a 4 m room lined both sides is a 2.6 m gallery")
	assert_almost_eq(2.0 * HSMineshaft.POST_X - HSMineshaft.POST_T, clear, 0.001, "and a set's posts stand flush with its linings")
	# the squeeze: lining to fall, room for one at a crouch and no more
	var fall: Array = []
	for p: Array in HSMineshaft.SOLIDS:
		if p[0] == "MineRoofFall":
			fall = p
	var gap: float = (float(fall[1].z) - float(fall[2].z) / 2.0) - (-38.0 + Level.WALL_T / 2.0 + float(HSMineshaft.DEPTH.low))
	assert_between(gap, 1.2, 1.6, "the squeeze is %.2f m wide" % gap)
	assert_eq(HSRooms.room("TUN").kind, HSRooms.CRAWL, "and a crawl high")


func test_nothing_clips_into_the_walls_or_the_slab() -> void:
	var t := Level.WALL_T / 2.0 - CLIP
	for p: Array in _mine_pieces():
		var c: Vector3 = p[1]
		var s: Vector3 = p[2]
		var k := Storey.of(c.y - s.y / 2.0 + 0.05)
		var lo := Vector2(c.x - s.x / 2.0 + CLIP, c.z - s.z / 2.0 + CLIP)
		var hi := Vector2(c.x + s.x / 2.0 - CLIP, c.z + s.z / 2.0 - CLIP)
		var bad := ""
		var x := lo.x
		while x <= hi.x + 1e-4 and bad == "":
			var z := lo.y
			while z <= hi.y + 1e-4 and bad == "":
				var code := HSRooms.room_at(k, x, z)
				if code == "":
					bad = "outside every room at (%.2f, %.2f)" % [x, z]
				for d: Vector2 in [Vector2(t, 0), Vector2(-t, 0), Vector2(0, t), Vector2(0, -t)]:
					if bad == "" and HSRooms.room_at(k, x + d.x, z + d.y) != code:
						bad = "in a wall at (%.2f, %.2f)" % [x, z]
				z = minf(z + 0.1, hi.y) if z < hi.y else z + 1.0
			x = minf(x + 0.1, hi.x) if x < hi.x else x + 1.0
		assert_eq(bad, "", "%s (storey %d) %s" % [p[0], k, bad])
		var top := c.y + s.y / 2.0
		var code := HSRooms.room_at(k, c.x, c.z)
		if code == "UVL":
			assert_lte(top, HSMineBreach.UNDERSIDE_Y + CLIP, "%s under the vault's underside" % p[0])
		elif code == "TUN":
			assert_lte(top, Storey.y(-1) + 1.3 + CLIP, "%s under the crawl's lid" % p[0])
		for inc: Array in HSMineBreach.INCLINES:
			var low: Vector3 = inc[2]
			var high: Vector3 = inc[1]
			var foot := Rect2(high.x, low.z - float(inc[3]) / 2.0, low.x - high.x, float(inc[3]))
			var r := Rect2(Vector2(c.x - s.x / 2.0, c.z - s.z / 2.0), Vector2(s.x, s.z)).grow(-CLIP)
			var band := c.y - s.y / 2.0 < high.y + 0.5 and c.y + s.y / 2.0 > low.y
			assert_false(band and foot.intersects(r), "%s clear of %s" % [p[0], inc[0]])


func test_no_piece_clips_into_another() -> void:
	var all := _mine_pieces()
	for i in all.size():
		for j in range(i + 1, all.size()):
			var a := AABB(all[i][1] - all[i][2] / 2.0, all[i][2])
			var b := AABB(all[j][1] - all[j][2] / 2.0, all[j][2])
			var o := a.intersection(b)
			var deep := o.size.x > CLIP and o.size.y > CLIP and o.size.z > CLIP
			assert_false(deep, "%s and %s overlap by %s" % [all[i][0], all[j][0], o.size])


func test_the_rim_and_rubble_touch_nothing_once_through() -> void:
	# On the built level (vault shelves, cash, the cage, the cart...): the shown-once-through pieces,
	# shrunk by CLIP and lifted CLIP off what they rest on, hit no collider or item.
	_plug()._open()
	_plug()._process(0.0)
	await wait_physics_frames(3)
	var space: PhysicsDirectSpaceState3D = lvl.get_world_3d().direct_space_state
	for p: Array in HSMineBreach.pieces():
		if not str(p[0]) in ["BreachRim", "BreachRubble", "ChamberRailA", "ChamberRailB", "CoalTrail"]:
			continue
		var s: Vector3 = p[2]
		var box := BoxShape3D.new()
		box.size = Vector3(maxf(s.x - 2 * CLIP, 0.01), maxf(s.y - CLIP, 0.005), maxf(s.z - 2 * CLIP, 0.01))
		var q := PhysicsShapeQueryParameters3D.new()
		q.shape = box
		q.collide_with_areas = true
		q.collision_mask = 0xFFFFFFFF
		var at: Vector3 = p[1] + Vector3(0, CLIP / 2.0, 0)
		q.transform = Transform3D(Basis.IDENTITY, lvl.to_global(lvl._m(at)))
		var hits := space.intersect_shape(q, 4)
		var names: Array = []
		for h: Dictionary in hits:
			names.append(str((h.collider as Node).name))
		assert_eq(names, [], "%s at %s touches %s" % [p[0], at, names])
	heist.reset_state()
	_plug()._process(0.0)


func test_no_two_neighbouring_rock_modules_match() -> void:
	# #870: a module is never the kind beside it or the kind under it, whatever the pick.
	for fam: String in ["deep", "thin", "bulge", "low"]:
		var kinds: Array = HSMineshaft.WALLS[fam]
		assert_gt(kinds.size(), 2, "%s: enough kinds to tell three neighbours apart" % fam)
		for pick in kinds.size() * 2:
			for beside: String in kinds:
				for below: String in kinds:
					var kind := HSMineshaft.varied(kinds, pick, beside, below)
					assert_true(kind != beside and kind != below, "%s: %s beside %s over %s" % [fam, kind, beside, below])
	assert_eq(HSMineshaft.varied(["only"], 3, "only", ""), "only", "one kind: that one")
	assert_gt(HSMineshaft.ROOFS.size(), 4, "and the roofs have five to turn about")


func test_the_seam_is_worked_back_in_every_part_of_the_mine() -> void:
	# #870: the worked-back spots (an undercut on a sprag, cut coal heaped under it) sit on a deep or a
	# bulging lining's foot, one at least on each level, and nowhere else is a wall cut.
	var levels := {}
	for c: Array in HSMineshaft.CUTS:
		var found := false
		for r: Dictionary in HSMineshaft.linings():
			if float(c[2]) > float(r.a) and float(c[2]) < float(r.b) and HSMineshaft.cut_at(r, float(c[2]), 2.0) == c[4]:
				found = true
				assert_true(r.fam in ["deep", "bulge"], "%s is cut into a deep wall" % c[4])
		assert_true(found, "the cut at %s %.1f, %.1f has its lining" % [c[0], float(c[1]), float(c[2])])
		levels[c[3]] = true
	assert_eq(levels.size(), 3, "the pit bottom's level, the landing's and the deep one")
	for r: Dictionary in HSMineshaft.linings():
		if r.fam in ["thin", "concrete", "low"]:
			assert_eq(HSMineshaft.cut_at(r, (float(r.a) + float(r.b)) / 2.0, 2.0), "", "a thin wall is never worked back")


func test_the_chamber_under_the_vault_has_deep_rock_between_its_props() -> void:
	# #870: UVL's walls were 0.15 m of rock (flat shelves). The south wall between its props and the west
	# end now bulge 0.55 m, to under the corbel; the props stand clear of them and the rails keep their side.
	var bulges: Array[AABB] = []
	for r: Dictionary in HSMineshaft.linings():
		if r.fam == "bulge":
			bulges.append(HSMineshaft.lining_box(r))
	assert_gte(bulges.size(), 4, "three bays of the south wall and the west end")
	for box in bulges:
		assert_eq(HSRooms.room_at(-3, box.get_center().x, box.get_center().z), "UVL")
		assert_almost_eq(box.position.y, Storey.y(-3), 0.001)
		assert_almost_eq(box.size.y, HSMineshaft.BULGE_H, 0.001, "to under the vault's corbel")
		assert_lte(box.end.y, HSMineBreach.UNDERSIDE_Y)
		for p: Array in HSMineshaft.PROPS:
			if p[0] != "ms_post":
				continue
			var at: Vector3 = p[1]
			var post := AABB(Vector3(at.x - 0.12, at.y, at.z - 0.12), Vector3(0.24, 2.0, 0.24))
			var o := box.intersection(post)
			assert_false(o.size.x > CLIP and o.size.y > CLIP and o.size.z > CLIP, "the prop at x %.1f stands clear of the rock" % at.x)
		for t: Array in HSMineshaft.TRACK:
			var at: Vector3 = t[1]
			assert_false(box.grow(0.3).has_point(at + Vector3(0, 0.1, 0)), "the rails keep clear of the bulge")


func test_the_roof_hangs_heavy_but_never_into_a_set_or_a_head() -> void:
	# #870: the rock hangs to ROOF_HANG between the caps; over a set, a pack or a prop it stops at its head.
	assert_gt(HSMineshaft.ROOF_HANG, 0.6, "a roof module hangs well down")
	assert_lt(HSMineshaft.ROOF_MIN, 0.3)
	assert_eq(HSMineshaft.stands_under(Rect2(60, 60, 2, 2)), -INF, "nothing stands out there")
	var sets := 0
	for f: Array in HSMineshaft.FRAMES:
		if f[0] in ["ms_frame_a", "ms_frame_b"]:
			var at: Vector3 = f[1]
			assert_gt(HSMineshaft.stands_under(Rect2(at.x - 0.5, at.z - 0.5, 1.0, 1.0)), at.y + 2.6, "a set's head is under its bay")
			sets += 1
	assert_gt(sets, 3)
	for at: Vector2 in HSMineshaft.SAGS:
		var found := false
		for k: int in [-1, -2, -3]:
			found = found or HSRooms.room_at(k, at.x, at.y) in ["MIN", "HED", "INC", "DRF", "UVL"]
		assert_true(found, "the sagging bay at %s is in the mine" % at)
		assert_ne(HSRooms.room_at(-1, at.x, at.y), "TUN", "never over the squeeze: its head room stays a crouch")


func test_the_seam_is_one_band_from_the_pit_bottom_to_the_chamber() -> void:
	# #872: the seam is its own strip along the foot of every rock lining: level along a gallery's floor, dipping
	# with the road down the two inclines, so its height never steps between two rooms.
	var level := 0
	var dips := {}
	for r: Dictionary in HSMineshaft.linings():
		if r.fam == "concrete":
			assert_eq(r.seam, "", "no coal in the bank's concrete")
			continue
		match r.seam:
			"level":
				level += 1
				var y0: float = r.y0
				assert_true(is_equal_approx(y0, HSMineshaft.B1) or is_equal_approx(y0, HSMineshaft.B2) or is_equal_approx(y0, HSMineshaft.B3),
					"a level seam runs along a gallery's floor (y %.2f)" % y0)
			"upper":
				dips[r.seam] = int(dips.get(r.seam, 0)) + 1
				assert_almost_eq(float(r.a), -18.0, 0.001, "the upper incline's sides, from its head")
				assert_almost_eq(float(r.b), -10.0, 0.001, "to its foot")
			"lower":
				dips[r.seam] = int(dips.get(r.seam, 0)) + 1
				assert_almost_eq(float(r.a), -8.0, 0.001, "the stope's sides, from the trestle's head")
			_:
				assert_eq(r.seam, "", "level, dipping or none")
	assert_gt(level, 20, "the seam runs through the galleries")
	assert_eq(dips, {"upper": 2, "lower": 2}, "and down both sides of both inclines")
	assert_almost_eq(HSMineshaft.road_y(-18.0), HSMineshaft.B1, 0.001, "the dip leaves the pit bottom's level")
	assert_almost_eq(HSMineshaft.road_y(-10.0), HSMineshaft.B2, 0.001, "and meets the landing's")
	assert_almost_eq(HSMineshaft.deck_y(-8.0), HSMineshaft.B2, 0.001, "the second leaves the landing's")
	assert_almost_eq(HSMineshaft.deck_y(0.0), HSMineshaft.B3, 0.001, "and meets the drift's")
	if HSMineshaft.has(HSMineshaft.SEAM) and HSMineshaft.has(HSMineshaft.SEAM_THIN):
		assert_lt(HSMineBreachArt.bounds(HSMineshaft.SEAM).end.z, float(HSMineshaft.DEPTH.deep), "the strip stands inside its lining")
		assert_lt(HSMineBreachArt.bounds(HSMineshaft.SEAM_THIN).end.z, float(HSMineshaft.DEPTH.thin), "a thin one too")
		for kind: String in HSMineshaft.WALLS.deep:
			assert_lt(HSMineBreachArt.bounds(kind).end.z, HSMineBreachArt.bounds(HSMineshaft.SEAM).end.z, "%s: no rock stands in front of the seam" % kind)


func test_the_timber_holds_the_roof() -> void:
	# #872: every set stands on its road and its cap is tight under the rock (its boards between); every prop,
	# stub cap and pack carries rock on its head: the roof, or (under the vault) what is left of the old one.
	# Plan space: the same on every seed, mirrored or not.
	for f: Array in HSMineshaft.FRAMES:
		var at: Vector3 = f[1]
		var road := HSMineshaft.road_y(at.x) if at.x < -10.0 else (HSMineshaft.B2 if at.x < -8.0 else HSMineshaft.B3)
		assert_almost_eq(at.y, road, 0.001, "%s at %s stands on its road" % [f[0], at])
		var head: float = at.y + float(HSMineshaft.SET_RISE[f[0]]) + HSMineshaft.BOARD
		assert_almost_eq(HSMineshaft.roof_over(at), head, 0.03, "%s at %s: the rock sits on its cap" % [f[0], at])
	var lips: Array = HSMineshaft.PROPS.filter(func(p: Array) -> bool: return p[0] == "ms_roof_lip")
	var held := 0
	for p: Array in HSMineshaft.PROPS:
		var rise := 0.0
		match p[0]:
			"ms_post":
				rise = 2.6
			"ms_stub_cap":
				rise = 2.56
			"ms_crib_tall":
				rise = 2.3
			_:
				continue
		var at: Vector3 = p[1]
		var head: float = at.y + rise * (p[3] as Vector3).y
		var roof := HSMineshaft.roof_over(at)
		if roof == INF:  # under the vault: a lip of the old roof, or the rock bench under the vault's footing
			roof = -INF
			for lip: Array in lips:
				var l: Vector3 = lip[1]
				if Vector2(l.x - at.x, l.z - at.z).length() < 1.3:
					roof = maxf(roof, l.y - 0.45 * (lip[3] as Vector3).y)
		assert_almost_eq(roof, head, 0.06, "%s at %s carries rock on its head" % [p[0], at])
		held += 1
	assert_gt(held, 10)
	for g: Array in HSMineshaft.LAGGING:
		var span := (g[1] as Vector3) - (g[0] as Vector3)
		assert_lt(Vector2(span.x, span.z).length(), 4.0, "lagging runs from one set to the next, under 4 m")
		for end: Vector3 in [g[0], g[1]]:
			assert_true(HSMineshaft.FRAMES.any(func(f: Array) -> bool: return (f[1] as Vector3).is_equal_approx(end)), "and each end lies on a set's cap")
