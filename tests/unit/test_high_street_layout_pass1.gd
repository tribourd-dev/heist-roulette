extends GutTest
## High Street's layout fixes, pass 1 (#827): every flight's sign says where it
## really comes out; the first floor's office corridor runs unbroken past the
## light-well; the routes walk the building in order; mirror twins (an odd seed
## and its even one) make the same room choices; the staff gate is clear of the
## grand stair's newel on both layouts; signs hang at the decision points.

const HeistScript := preload("res://scripts/gameplay/heist.gd")
const ONE := 3.7
## Each flight's sign (foot = up, head = down) and where it comes out (#827).
const SIGNS := {
	"FireEscape": ["UP TO THE ROOF", "DOWN TO THE YARD"],
	"StaffStairG": ["UP TO 01  OFFICES", "DOWN TO G  LOADING DOCK"],
	"StaffStairB1": ["UP TO G  LOADING DOCK", "DOWN TO B1  CASH SERVICES"],
	"VaultStairG": ["UP TO G  ANTECHAMBER", "DOWN TO B1  CHECKPOINT"],
	"VaultStairB1": ["UP TO B1  CHECKPOINT", "DOWN TO B2  THE VAULT"],
	"DepositStair": ["UP TO G  LOANS", "DOWN TO B1  DEPOSIT HALL"],
}


func test_every_flight_says_where_it_comes_out() -> void:
	for s: Dictionary in HSLinks.STAIRS:
		if s.id == HSDressing.HALL_STAIR:
			continue
		for up: bool in [true, false]:
			var t := HSDressing.stair_sign(s.id, up)
			assert_ne(t, "", "%s has a sign at its %s" % [s.id, "foot" if up else "head"])
			assert_false(t.contains("\n"), "%s: one line (a landing's two boards share a post)" % s.id)
			assert_true(t.begins_with("UP TO") if up else t.begins_with("DOWN TO"), t)
	for id: String in SIGNS:
		assert_eq(HSDressing.stair_sign(id, true), SIGNS[id][0], "%s's foot" % id)
		assert_eq(HSDressing.stair_sign(id, false), SIGNS[id][1], "%s's head" % id)


func test_the_corridor_is_one_room_past_the_light_well() -> void:
	assert_eq(HSRooms.room_at(1, 8, -19), "COR1", "the gallery past the light-well is the corridor")
	assert_eq(HSRooms.room_at(1, 8, -21), "LWL", "the light-well stays, narrower")
	assert_eq(HSShell.edge_kind(1, "COR1", "LWL"), "railing", "a railing between them")
	assert_true(HSRooms.room("LWL").rects[0] in HSShell.voids_over(0), "it still lights the antechamber")


func test_mirror_twins_make_the_same_choices() -> void:
	for s in range(0, 40, 2):
		assert_eq(HSRoomRoles.choices_for_seed(s + 1), HSRoomRoles.choices_for_seed(s), "seeds %d and %d" % [s, s + 1])
		var a := HSVaultRoutes.routes_for_seed(s)
		var b := HSVaultRoutes.routes_for_seed(s + 1)
		for i in 3:
			assert_eq(GBVaultRoutes.ids(b[i]), GBVaultRoutes.ids(a[i]), "seeds %d/%d %s: the same steps" % [s, s + 1, a[i].id])


## A layer's errands come before the step that passes it (or the tracker would
## skip them), the storeys the steps' rooms cross stay down (the review's 10 and
## 20 storey changes came from doubling back), and the texts promise only what's built.
func test_routes_walk_the_building_in_order() -> void:
	var most := {"customer": 4, "night_shift": 6, "fire_drill": 6}
	var compass := RegEx.create_from_string("(?i)\\b(north|south|east|west)")
	for s in range(0, 20):
		for r: Dictionary in HSVaultRoutes.routes_for_seed(s):
			var steps: Array = r.steps
			for i in steps.size():
				var st: Dictionary = steps[i]
				if st.get("prep", false):
					continue
				for j in range(i + 1, steps.size()):
					var later: Dictionary = steps[j]
					assert_false(later.get("prep", false) and int(later.layer) == int(st.layer) and int(st.layer) in range(1, 6),
						"seed %d %s: %s (layer %d) is an errand after %s passes it" % [s, r.id, later.id, int(st.layer), st.id])
			var crossed := 0
			for i in range(1, steps.size()):
				crossed += absi(int(HSRooms.room(steps[i].room).k) - int(HSRooms.room(steps[i - 1].room).k))
			assert_lte(crossed, int(most[r.id]), "seed %d %s: %d storeys crossed" % [s, r.id, crossed])
			for st: Dictionary in steps:
				for bad: String in ["revolving", "skylight", "fire escape", "dumbwaiter takes", "lane into"]:
					assert_false(String(st.long).to_lower().contains(bad), "%s promises %s" % [st.id, bad])
				assert_null(compass.search(st.long), "%s: no compass point (an odd seed mirrors)" % st.id)
	var c: Array = HSVaultRoutes.routes_for_seed(0)[0].steps
	assert_eq(GBVaultRoutes.ids(HSVaultRoutes.routes_for_seed(0)[0]).slice(0, 3), ["cu_rota", "cu_front", "cu_teller"], "the rota before the door")
	assert_eq(c[-1].room, "YRD")
	var fd: Array = HSVaultRoutes.routes_for_seed(0)[2].steps
	assert_eq([fd[-2].id, fd[-1].id], ["fd_news", "fd_out"], "the news van on the way out the front")
	assert_eq(fd[-1].room, fd[-2].room, "no detour round the alley after the news van")


## Built: the signs read right, the wayfinding hangs, the corridor's short and the
## staff gate joins the hall, on the original layout and its mirror.
func test_built_both_layouts() -> void:
	for s in [0, 1]:
		var heist = _build(s)
		var lvl: Level = heist.level
		for id: String in SIGNS:
			var foot := lvl.get_node_or_null("Sign%sFoot" % id) as WorldSign
			var head := lvl.get_node_or_null("Sign%sHead" % id) as WorldSign
			assert_not_null(foot, "seed %d: %s's foot sign" % [s, id])
			assert_not_null(head, "seed %d: %s's head sign" % [s, id])
			if foot != null and head != null:
				assert_eq(foot.text, SIGNS[id][0])
				assert_eq(head.text, SIGNS[id][1])
		for row: Array in HSWayfinding.SIGNS:
			var w := lvl.get_node_or_null("Wayfind_%s" % row[0]) as WorldSign
			assert_not_null(w, "seed %d: the %s sign hangs on a wall" % [s, row[0]])
			if w != null:
				assert_eq(w.text, HSWayfinding.text_of(row[0]))
		var map: RID = await NavSettle.own_map(lvl)
		var at := func(p: Vector3) -> Vector3: return lvl.to_global(lvl._m(p))
		var hub: Vector3 = at.call(Vector3(-10, 0, 12))
		for i in 300:
			if NavigationServer3D.map_get_iteration_id(map) > 0 and NavigationServer3D.map_get_closest_point(map, hub).distance_to(hub) < 1.0:
				break
			await get_tree().physics_frame
		# The manager's office door to the security room's: 18 m apart along the corridor.
		var corridor := _walk(map, at.call(Vector3(-7, ONE, -20)), at.call(Vector3(11, ONE, -20)))
		assert_lt(corridor, 22.0, "seed %d: the manager's office to the security room along the corridor (%.1f m)" % [s, corridor])
		# In front of the staff gate to the grand stair's foot: a couple of metres, not round the staff side.
		var gate := _walk(map, at.call(Vector3(-3, 0, -10.8)), at.call(Vector3(-3.5, 0, -8.5)))
		assert_lt(gate, 6.0, "seed %d: the staff gate to the stair foot (%.1f m)" % [s, gate])
		await _free(heist)
		NavigationServer3D.free_rid(map)


## The navmesh path's length from a to b, INF when it doesn't get there.
func _walk(map: RID, a: Vector3, b: Vector3) -> float:
	var p := NavigationServer3D.map_get_path(map, NavigationServer3D.map_get_closest_point(map, a),
		NavigationServer3D.map_get_closest_point(map, b), true)
	if p.is_empty() or p[-1].distance_to(NavigationServer3D.map_get_closest_point(map, b)) > 0.6:
		return INF
	var n := 0.0
	for i in range(1, p.size()):
		n += p[i - 1].distance_to(p[i])
	return n


func _build(layout_seed: int):
	var heist = HeistScript.new()
	heist.layout_seed = layout_seed
	add_child(heist)
	var players := Node3D.new()
	add_child(players)
	heist.players_root = players
	heist._swap_level("high_street")
	return heist


func _free(heist) -> void:
	var players: Node = heist.players_root
	remove_child(heist)
	heist.free()
	players.free()
	await wait_physics_frames(2)
