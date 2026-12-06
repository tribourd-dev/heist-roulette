extends GutTest
## The High Street Branch's street front and lighting rig (#620): the fascia over
## the frontage, the café's awning over its door, the yard's loading canopy and
## the street lamps are visual only (no collider, nothing under a player's reach,
## the lamps off the doors' approaches); the rig's lights are shadowless, sit under
## their ceilings and stay within the budget; the kits are in the repo and imported.

const HeistScript := preload("res://scripts/gameplay/heist.gd")

var heist
var lvl: Level


func _load(seed: int) -> void:
	if heist != null:
		_unload()
		await wait_physics_frames(2)
	heist = HeistScript.new()
	add_child(heist)
	var players := Node3D.new()
	add_child(players)
	heist.players_root = players
	heist.layout_seed = seed
	heist._swap_level("high_street")
	lvl = heist.level
	await wait_physics_frames(3)


func _unload() -> void:
	var players: Node = heist.players_root
	remove_child(heist)
	heist.free()
	players.free()
	heist = null


func after_all() -> void:
	if heist != null:
		_unload()
	await wait_physics_frames(2)


# --- Pure rules -------------------------------------------------------------------------

func test_the_fascia_runs_the_frontage() -> void:
	var bays := HSStreet.fascia_centres()
	assert_eq(bays.size(), HSStreet.FASCIA_BAYS)
	for c in bays:
		assert_eq(c.z, 0.0, "on the frontage's line")
		assert_gt(c.x - HSStreet.BAY_W / 2.0, -22.0 - 0.01, "from the hall's west wall")
		assert_lt(c.x + HSStreet.BAY_W / 2.0, 12.0 + 0.01, "to the hall's east wall")
		assert_gt(c.y, 3.0, "above the ground floor's doors")


func test_the_fascia_frames_the_front_door() -> void:
	# #686: eight bays are the hall's whole frontage, a seam (a console) over the middle of the door.
	assert_almost_eq(HSStreet.FASCIA_FROM + HSStreet.BAY_W * HSStreet.FASCIA_BAYS, 12.0, 0.001, "to the hall's east wall")
	var door_x := -5.0  # HSRooms.DOORS: the hall's front door
	var seam := (door_x - HSStreet.FASCIA_FROM) / HSStreet.BAY_W
	assert_almost_eq(seam, roundf(seam), 0.001, "a seam over the door's middle")
	for i in HSStreet.FASCIA_NAME_BAYS:
		var c := HSStreet.fascia_centres()[i]
		assert_gt(absf(c.x - door_x), HSStreet.BAY_W, "the name is not on the door's own bays (the name board's, #690)")
		assert_true(HSStreet.LAMP_XS.any(func(x: float) -> bool: return absf(x - c.x) < 0.01), "a lamp under the name at x %s" % c.x)
	assert_almost_eq(fposmod(HSStreet.FLAG_X - HSStreet.FASCIA_FROM, HSStreet.BAY_W), 0.0, 0.001, "the flagpole runs up a seam")


func test_the_front_kits_glow_and_hang_clear() -> void:
	# The kits themselves: the size the level expects, nothing under a player's head, lit parts above the bloom threshold.
	var expect := {
		HSStreet.FASCIA: {"w": HSStreet.BAY_W, "low": 0.0, "out": 0.8},
		HSStreet.FASCIA_NAME: {"w": HSStreet.BAY_W, "low": 0.0, "out": 0.8},
		HSStreet.AWNING: {"w": HSStreet.AWNING_HALF_W * 2.0, "low": 2.0, "out": 1.7},
	}
	for piece: String in expect:
		var node := (load(HSStreet.model_path(piece)) as PackedScene).instantiate() as Node3D
		var box := AABB()
		var first := true
		var glow := 0.0
		for mi: MeshInstance3D in node.find_children("*", "MeshInstance3D", true, false):
			box = mi.transform * mi.get_aabb() if first else box.merge(mi.transform * mi.get_aabb())
			first = false
			for i in mi.mesh.get_surface_count():
				var mat := mi.mesh.surface_get_material(i) as BaseMaterial3D
				if mat != null and mat.emission_enabled:
					glow = maxf(glow, mat.emission_energy_multiplier)
		var e: Dictionary = expect[piece]
		assert_almost_eq(box.size.x, float(e.w), 0.3, "%s is as wide as the level places it" % piece)
		assert_gte(box.position.y, float(e.low) - 0.001, "%s hangs clear of a player's head" % piece)
		assert_lt(box.end.z, float(e.out), "%s stays over the pavement" % piece)
		assert_gt(box.position.z, -0.01, "%s stands proud of the wall, not in it" % piece)
		assert_gt(glow, 1.2, "%s has a lit part that blooms" % piece)
		node.free()


func test_the_lamps_keep_off_the_doors_and_the_kerb() -> void:
	for x in HSStreet.LAMP_XS:
		assert_lt(HSStreet.LAMP_Z, 0.5, "on the pavement, short of the kerb strip")
		for d: Array in HSRooms.DOORS:
			if d[0] != 0 or (d[2] as String) != "":
				continue
			var at: Vector2 = d[3]
			if absf(at.y) > 0.01:
				continue  # not on the frontage
			var half := float(d[4]) / 2.0
			assert_gt(absf(x - at.x), half + 0.5, "lamp at x %s clear of the door at %s" % [x, at.x])


func test_the_flagpole_shows_over_the_parapet_from_the_pavement() -> void:
	assert_gt(HSStreet.FLAG_TOP, 7.4 + 1.0, "above the hall's parapet (its roof is at 7.4 m)")
	assert_gt(HSStreet.FLAG_X, -22.0, "on the hall's frontage, not the café's")
	assert_lt(HSStreet.FLAG_X, 12.0, "on the hall's frontage")
	assert_gt(HSStreet.FLAG_Z, 0.74 + 0.06, "on the pavement, in front of the fascia's cornice: the pole runs up past it, not through it")
	for d: Array in HSRooms.DOORS:
		if d[0] == 0 and (d[2] as String) == "" and absf((d[3] as Vector2).y) < 0.01:
			var half := float(d[4]) / 2.0
			assert_gt(absf(HSStreet.FLAG_X - (d[3] as Vector2).x), half, "clear of the door at %s" % (d[3] as Vector2).x)


func test_the_awning_is_over_the_cafe_door() -> void:
	var door := Vector2(-27.0, 0.0)
	assert_eq(HSStreet.AWNING_AT.x, door.x, "centred on the café door")
	assert_eq(HSStreet.AWNING_AT.z, door.y, "on the frontage")
	var door_half := 2.0 / 2.0  # HSRooms.DOORS: the café's front door is 2 m wide
	assert_gt(HSStreet.AWNING_HALF_W, door_half + 0.5, "a metre or more past each side of the door")
	for x in HSStreet.LAMP_XS:
		assert_gt(absf(x - door.x), HSStreet.AWNING_HALF_W + HSStreet.LAMP_ARM_X + 0.5, "the lamp at x %s hangs clear of the awning's end" % x)


func test_the_rig_lights_are_budgeted() -> void:
	var n := HSLighting.room_light_count([-2, -1, 0, 1, 2])
	assert_gt(n, 20, "a bank's worth of room lights")
	assert_lt(n, 60, "not more than the Grand Bank's density per room")


func test_cells_are_one_per_eight_metres() -> void:
	assert_eq(HSLighting.cells(Rect2(0, 0, 34, 12)).size(), 8, "4 x 2 cells")
	assert_eq(HSLighting.cells(Rect2(0, 0, 10, 6)).size(), 1, "a small room gets one light")
	var c := HSLighting.cells(Rect2(0, 0, 10, 6))[0]
	assert_eq(c, Vector2(5, 3), "at its centre")


func test_the_kits_are_in_the_repo() -> void:
	for piece in [HSStreet.FASCIA, HSStreet.FASCIA_NAME, HSStreet.AWNING, HSStreet.CANOPY, HSStreet.FLOOD, HSStreet.LAMP]:
		assert_true(HSStreet.has_kit(piece), "%s.glb is imported" % piece)
	assert_false(HSStreet.has_kit("hs_no_such_kit"), "a missing kit is not there")


func test_the_lamp_hangs_two_lanterns_between_head_and_fascia() -> void:
	# #685: the twin-lantern standard. Its glow hangs over a player's head and under the fascia.
	assert_gt(HSStreet.LANTERN_Y, 2.3, "the glow hangs over a player's head")
	assert_lt(HSStreet.LAMP_TOP, HSStreet.FASCIA_Y, "the whole lamp is under the fascia")
	var pts := HSStreet.lantern_points()
	assert_eq(pts.size(), HSStreet.LAMP_XS.size() * 2, "two lanterns a lamp")
	for p in pts:
		assert_almost_eq(p.y, HSStreet.LANTERN_Y, 0.001)
		assert_almost_eq(p.z, HSStreet.LAMP_Z, 0.001, "along the frontage, not over the kerb")
	assert_almost_eq(pts[1].x - pts[0].x, HSStreet.LAMP_ARM_X * 2.0, 0.001, "an arm each side of the column")


func test_the_lamp_kit_glows_and_fits() -> void:
	# The kit itself: lit glass above the bloom threshold (the art bible's 1.2), and the size the level expects.
	var lamp := (load(HSStreet.model_path(HSStreet.LAMP)) as PackedScene).instantiate() as Node3D
	var box := AABB()
	var glow := 0.0
	var surfaces := 0
	for mi: MeshInstance3D in lamp.find_children("*", "MeshInstance3D", true, false):
		box = box.merge(mi.transform * mi.get_aabb()) if surfaces > 0 else mi.transform * mi.get_aabb()
		for i in mi.mesh.get_surface_count():
			surfaces += 1
			var mat := mi.mesh.surface_get_material(i) as BaseMaterial3D
			if mat != null and mat.emission_enabled:
				glow = maxf(glow, mat.emission_energy_multiplier)
				assert_not_null(mat.emission_texture, "the glass's painted glow came through the import")
	assert_gt(glow, 1.2, "the lanterns bloom")
	assert_almost_eq(box.end.y, HSStreet.LAMP_TOP, 0.02, "the kit's height")
	assert_almost_eq(box.position.y, 0.0, 0.01, "it stands on the pavement")
	assert_almost_eq(box.size.x / 2.0, HSStreet.LAMP_ARM_X + 0.26, 0.03, "the lanterns hang where the lights are")
	assert_lt(box.end.z + HSStreet.LAMP_Z, 0.55, "short of the kerb strip")
	assert_lt(surfaces, 8, "a material per part, not per face")
	lamp.free()


func test_the_greybox_is_local_and_visible() -> void:
	var lvl_stub := HighStreetLevel.new()
	var g := HSStreet._greybox(lvl_stub, HSStreet.LAMP, HSStreet.C_IRON)
	assert_eq(g.get_child_count(), 3, "a column and two lanterns")
	for mi in g.get_children():
		assert_true(mi is MeshInstance3D)
		assert_lte(absf((mi as MeshInstance3D).position.x), HSStreet.LAMP_ARM_X + 0.001, "about the lamp's own axis")
	g.free()
	lvl_stub.free()


# --- The built level --------------------------------------------------------------------

func test_the_street_front_is_visual_only() -> void:
	await _load(0)
	var front := lvl.get_node_or_null("StreetFront")
	assert_not_null(front, "the street front is built")
	var pole := 0 if HSYardArt.has(HSYardArt.FLAGPOLE) else 1  # #798: the art-bar pole is HSYardArt's merged mesh; this one is its stand-in
	assert_eq(front.get_child_count(), HSStreet.FASCIA_BAYS + 3 + HSStreet.LAMP_XS.size() + pole, "bays, awning, canopy, floodlight, lamps and the stand-in flagpole")
	assert_eq(front.find_children("*", "CollisionObject3D", true, false).size(), 0, "no collider on the street front")


func test_the_rig_is_shadowless_and_under_the_ceiling() -> void:
	await _load(0)
	var rig := lvl.get_node_or_null("Lighting")
	assert_not_null(rig, "the rig is built")
	var rooms := 0
	var lamps := 0
	for l: Light3D in rig.find_children("*", "Light3D", false, false):
		assert_false(l.shadow_enabled, "%s has no shadow" % l.name)
		if l is OmniLight3D:
			assert_gt((l as OmniLight3D).omni_range, 0.0)
		var kind := str(l.get_meta("light_kind", ""))
		if kind == "RoomLight":
			rooms += 1
			assert_lt(l.position.y, Storey.y(int(l.get_meta("storey"))) + Level.WALL_H, "under its ceiling")
		if kind == "StreetLamp":
			lamps += 1
	assert_gt(rooms, 20, "room lights placed")
	assert_eq(lamps, HSStreet.LAMP_XS.size() * 2, "one in each lantern")
	assert_lt(rooms, 60, "within the budget")


func test_the_canopy_stands_clear_of_the_fire_escape() -> void:
	# #691: the flight climbs along the yard wall over the dock door; the canopy and the floodlight keep off it.
	var flight: Dictionary = {}
	for st: Dictionary in HSLinks.STAIRS:
		if st.id == "FireEscape":
			flight = st
	assert_false(flight.is_empty(), "the fire escape is a stair of the level")
	var flight_out := (flight.low as Vector3).x + float(flight.w) / 2.0 - HSStreet.CANOPY_AT.x
	assert_gt(HSStreet.CANOPY_IN, flight_out, "the canopy starts beyond the flight's outer edge")
	assert_gt(HSStreet.CANOPY_POST_X - HSStreet.CANOPY_POST.x / 2.0, flight_out, "and so do its posts")
	var door_half := 2.4 / 2.0  # HSRooms.DOORS: the loading dock
	assert_gt(HSStreet.CANOPY_POST_Z - HSStreet.CANOPY_POST.z / 2.0, door_half + 0.15, "the posts stand either side of the door's way")
	assert_lt(HSStreet.CANOPY_AT.x + HSStreet.CANOPY_OUT, 32.0 - 4.0, "the canopy leaves the yard's east side open")
	for piece: String in [HSStreet.CANOPY, HSStreet.FLOOD]:
		var node := (load(HSStreet.model_path(piece)) as PackedScene).instantiate() as Node3D
		var box := AABB()
		var first := true
		var glow := 0.0
		for mi: MeshInstance3D in node.find_children("*", "MeshInstance3D", true, false):
			box = mi.transform * mi.get_aabb() if first else box.merge(mi.transform * mi.get_aabb())
			first = false
			for i in mi.mesh.get_surface_count():
				var mat := mi.mesh.surface_get_material(i) as BaseMaterial3D
				if mat != null and mat.emission_enabled:
					glow = maxf(glow, mat.emission_energy_multiplier)
		assert_gte(box.position.x, HSStreet.CANOPY_IN - 0.01, "%s keeps off the flight" % piece)
		assert_lte(box.end.x, HSStreet.CANOPY_OUT + 0.01, "%s stays inside the canopy's reach" % piece)
		assert_almost_eq(box.position.z + box.end.z, 0.0, 0.02, "%s is the same both sides of the door (a mirrored layout turns it)" % piece)
		assert_lte(box.end.z, HSStreet.CANOPY_HALF_W + 0.11, "%s is as wide as the level expects" % piece)
		assert_gt(glow, 1.2, "%s has a lit part that blooms" % piece)
		if piece == HSStreet.FLOOD:
			assert_true(box.grow(0.05).has_point(HSLighting.YARD_HEAD), "the spot sits in the fixture")
			assert_gt(box.position.y, 3.0, "the floodlight is up on the canopy")
		node.free()


func test_the_canopy_posts_are_solid_and_the_floodlight_looks_into_the_yard() -> void:
	for seed in [0, 1]:
		await _load(seed)
		var posts := lvl.get_node_or_null("CanopyPosts") as StaticBody3D
		assert_not_null(posts, "the posts have a body (layout %d)" % seed)
		assert_eq(posts.get_child_count(), 2, "one shape a post")
		var want := HSStreet.canopy_post_points()
		for i in posts.get_child_count():
			var shape := posts.get_child(i) as CollisionShape3D
			assert_almost_eq(shape.position.x, lvl._m(want[i]).x, 0.001, "post %d under its kit's post" % i)
			assert_almost_eq(shape.position.z, want[i].z, 0.001)
			assert_almost_eq(shape.position.y, HSStreet.CANOPY_POST.y / 2.0, 0.001, "standing on the yard")
		var spot: SpotLight3D = null
		var dock := 0
		for l: Light3D in lvl.get_node("Lighting").find_children("*", "Light3D", false, false):
			if str(l.get_meta("light_kind", "")) == "YardFloodlight":
				spot = l as SpotLight3D
			if str(l.get_meta("light_kind", "")) == "DockLight":
				dock += 1
		assert_not_null(spot, "the floodlight's spot")
		assert_eq(dock, 1, "one light under the canopy")
		var out_sign := -1.0 if lvl.mirrored else 1.0
		assert_gt(spot.position.x * out_sign, absf(HSStreet.CANOPY_AT.x) + HSStreet.CANOPY_POST_X, "out on the canopy's yard side")
		var aim := -spot.basis.z
		assert_gt(aim.x * out_sign, 0.5, "looking out into the yard")
		assert_lt(aim.y, -0.4, "and down")
		assert_false(spot.shadow_enabled)


func test_the_canopy_turns_with_the_layout() -> void:
	await _load(1)
	var canopy := lvl.get_node("StreetFront/loading_canopy") as Node3D
	assert_not_null(canopy)
	assert_almost_eq(absf(canopy.rotation.y), PI if lvl.mirrored else 0.0, 0.001, "yaw flips on a mirrored layout")
	var at := canopy.global_position
	assert_eq(signf(at.x) < 0.0, lvl.mirrored, "on the yard's side of the layout")
