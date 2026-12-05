extends GutTest
## High Street's cameras and the security console (#616): eleven cameras; the
## staff side (the tellers' line, the staff corridor) and the vault stair (its
## head and its foot) each seen by a camera somewhere in its sweep, through the
## real walls, on layouts 0 and 1 (mirrored); every camera's own spot in the
## room it watches; the security room's panel and tapes; the operator (down, a
## camera warns but nobody calls it in); the breaker's blackout blinds them all.

const HeistScript := preload("res://scripts/gameplay/heist.gd")
const CameraScript := preload("res://scripts/gameplay/security_camera.gd")
## Points that must be on camera: [what, unmirrored point at head height].
const WATCHED := [
	["the tellers' line", Vector3(-10, 1.2, -15)],
	["the staff corridor", Vector3(-10, 1.2, -20)],
	["the vault stair's head", Vector3(6.5, 1.2, -21.4)],
	["the vault stair's foot", Vector3(6.5, -3.7 + 1.2, -30.5)],
]
## Sweep samples either side of a camera's centre.
const STEPS := 16


func test_eleven_cameras_on_the_spec() -> void:
	assert_eq(HSPopulation.CAMERAS.size(), 11, "eleven cameras (spec section 1)")
	for cam: Array in HSPopulation.CAMERAS:
		var at: Vector3 = cam[1]
		assert_ne(HSRooms.room_at(Storey.of(at.y - 3.0), at.x, at.z), "", "%s inside the building" % cam[0])


func test_the_staff_side_and_the_vault_stair_on_camera() -> void:
	for s in [0, 1]:
		var heist = _build(s)
		var lvl: HighStreetLevel = heist.level
		await wait_physics_frames(3)
		assert_eq(lvl.cameras.size(), 11, "seed %d: eleven built" % s)
		for w: Array in WATCHED:
			var p := lvl.to_global(lvl._m(w[1]))
			var by := ""
			for c in lvl.cameras:
				if _sweep_sees(c, p):
					by = str(c.name)
					break
			assert_ne(by, "", "seed %d: %s on camera" % [s, w[0]])
		# And through the walls nobody sees: the vault and the break room are off camera.
		for q: Vector3 in [Vector3(-14, -7.4 + 1.2, -26), Vector3(-10, 1.2, -28)]:
			var off := lvl.to_global(lvl._m(q))
			for c in lvl.cameras:
				assert_false(_sweep_sees(c, off), "seed %d: %s doesn't see %s" % [s, c.name, q])
		await _free(heist)


func test_the_security_room_has_the_panel_and_the_tapes() -> void:
	var heist = _build(0)
	var lvl: HighStreetLevel = heist.level
	assert_true(lvl.obstacles.has("panel"), "the camera panel (a laptop turns them off)")
	var panel: Node3D = lvl.obstacles["panel"]
	var at := lvl.to_local(panel.global_position)
	assert_eq(HSRooms.room_at(Storey.of(at.y - 1.3), at.x, at.z), "SEC", "the panel in the security room")
	var tapes := 0
	for o in lvl.obstacles.values():
		if is_instance_valid(o) and o.get_script() == load("res://scripts/gameplay/obstacles/tape_recorder.gd"):
			tapes += 1
			var t := lvl.to_local(o.global_position)
			assert_eq(HSRooms.room_at(Storey.of(t.y - 0.6), t.x, t.z), "SEC", "the tapes in the security room")
	assert_eq(tapes, 1, "one tape recorder")
	await _free(heist)


func test_the_operator_watches_the_cameras() -> void:
	var heist = _build(0)
	var lvl: HighStreetLevel = heist.level
	assert_eq(str(lvl.population.operator.name), HSPopulation.OPERATOR)
	assert_true(lvl.cameras_watched(), "the operator at his console")
	lvl.population.operator.surrendered = true
	assert_false(lvl.cameras_watched(), "held up: nobody calls it in")
	lvl.population.operator.surrendered = false
	lvl.population.operator.retire()
	assert_false(lvl.cameras_watched(), "off duty: nobody at the console")
	await _free(heist)


func test_the_breaker_blacks_them_out() -> void:
	var heist = _build(0)
	var lvl: HighStreetLevel = heist.level
	GBLever.blind_cameras(lvl, 60.0)
	for c in lvl.cameras:
		assert_true(c.is_jammed(), "%s dark" % c.name)
	await _free(heist)


## Does camera `c` see `p` (global) anywhere in its sweep?
func _sweep_sees(c: Node3D, p: Vector3) -> bool:
	for i in STEPS + 1:
		var a := deg_to_rad(CameraScript.SWEEP) * (2.0 * i / STEPS - 1.0)
		c.rotation.y = c.base_yaw + a
		c.force_update_transform()
		if c.sees_point(p):
			return true
	return false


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
