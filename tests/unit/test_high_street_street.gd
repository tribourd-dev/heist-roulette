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
	assert_eq(HSStreet.LAMP_Z, 0.25, "on the pavement (z > 0), off the roof")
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
	for piece in [HSStreet.FASCIA, HSStreet.AWNING, HSStreet.CANOPY, HSStreet.LAMP]:
		assert_true(HSStreet.has_kit(piece), "%s.glb is imported" % piece)
	assert_false(HSStreet.has_kit("hs_no_such_kit"), "a missing kit is not there")


func test_the_lamp_candidate_is_opt_in() -> void:
	# #685's A/B candidates: today's lamp unless HS_LAMP_VARIANT names a candidate whose kit is there.
	var was := OS.get_environment(HSStreet.LAMP_VARIANT_ENV)
	OS.set_environment(HSStreet.LAMP_VARIANT_ENV, "")
	assert_eq(HSStreet.lamp_piece(), HSStreet.LAMP, "today's lamp by default")
	assert_eq(HSStreet.lantern_y(), HSStreet.LANTERN_Y)
	OS.set_environment(HSStreet.LAMP_VARIANT_ENV, "no_such_model")
	assert_eq(HSStreet.lamp_piece(), HSStreet.LAMP, "an unknown candidate falls back")
	for variant: String in HSStreet.LAMP_VARIANT_Y:
		OS.set_environment(HSStreet.LAMP_VARIANT_ENV, variant)
		assert_true(HSStreet.has_kit(HSStreet.LAMP + "_" + variant), "%s's kit is imported" % variant)
		assert_eq(HSStreet.lamp_piece(), HSStreet.LAMP + "_" + variant)
		assert_gt(HSStreet.lantern_y(), 2.3, "the glow hangs over a player's head")
		assert_lt(HSStreet.lantern_y(), HSStreet.FASCIA_Y, "and under the fascia")
	OS.set_environment(HSStreet.LAMP_VARIANT_ENV, was)


func test_the_greybox_is_local_and_visible() -> void:
	var lvl_stub := HighStreetLevel.new()
	var g := HSStreet._greybox(lvl_stub, HSStreet.LAMP, HSStreet.C_IRON)
	assert_gte(g.get_child_count(), 2, "a column and a lantern")
	for mi in g.get_children():
		assert_true(mi is MeshInstance3D)
		assert_eq((mi as MeshInstance3D).position.x, 0.0, "centred on the lamp's own axis")
	g.free()
	lvl_stub.free()


# --- The built level --------------------------------------------------------------------

func test_the_street_front_is_visual_only() -> void:
	await _load(0)
	var front := lvl.get_node_or_null("StreetFront")
	assert_not_null(front, "the street front is built")
	assert_eq(front.get_child_count(), HSStreet.FASCIA_BAYS + 2 + HSStreet.LAMP_XS.size() + 1, "bays, awning, canopy, lamps and the flagpole")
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
	assert_eq(lamps, HSStreet.LAMP_XS.size(), "one under each lantern")
	assert_lt(rooms, 60, "within the budget")


func test_the_canopy_turns_with_the_layout() -> void:
	await _load(1)
	var canopy := lvl.get_node("StreetFront/loading_canopy") as Node3D
	assert_not_null(canopy)
	assert_almost_eq(absf(canopy.rotation.y), PI if lvl.mirrored else 0.0, 0.001, "yaw flips on a mirrored layout")
	var at := canopy.global_position
	assert_eq(signf(at.x) < 0.0, lvl.mirrored, "on the yard's side of the layout")
