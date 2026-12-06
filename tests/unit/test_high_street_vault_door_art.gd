extends GutTest
## High Street's vault door set (#763 the door, #764 the wheel handles, #765 the
## dial, #766 the thermal lock): the models hang where the boxes were drawn, fit
## the colliders they dress, leave the doorway clear, and hook into the door's
## own script (its wheel, its bars, its lamps). The colliders, the interact ids
## and the door's behaviour are HSLayers', unchanged; the other maps keep the
## shared vault door.

const HeistScript := preload("res://scripts/gameplay/heist.gd")
## The art bar's guides: the door is a big_ piece, each control a kit_ piece.
const DOOR_GUIDE := 5500
const CONTROL_GUIDE := 1500
const BOXES := {"vault_door": Vector3(0.4, 2.6, 2.0), "vault_wheel_w": Vector3(0.3, 0.3, 0.3), "vault_wheel_e": Vector3(0.3, 0.3, 0.3),
	"vault_dial": Vector3(0.2, 0.4, 0.4), "vault_thermal": Vector3(0.25, 0.6, 0.5)}


func _level(seed_value: int) -> HighStreetLevel:
	var h: Node = HeistScript.new()
	h.layout_seed = seed_value
	add_child_autofree(h)
	h.players_root = Node3D.new()
	add_child_autofree(h.players_root)
	h._swap_level("high_street")
	return h.level


func _art(lvl: Level) -> HSVaultDoorArt:
	return lvl.get_node_or_null("VaultDoorArt") as HSVaultDoorArt


func _box_of(body: Node) -> Vector3:
	for c in body.get_children():
		if c is CollisionShape3D and (c as CollisionShape3D).shape is BoxShape3D:
			return ((c as CollisionShape3D).shape as BoxShape3D).size
	return Vector3.ZERO


func test_the_kit_holds_the_set_inside_the_boxes_it_dresses() -> void:
	if not HSVaultDoorArt.available():
		pass_test("no kit in this checkout (LFS): the shared vault door stands in")
		return
	for piece: String in ["leaf", "wheel", "bolt_p", "bolt_n", "surround", "handle", "dial", "thermal", "lamp"]:
		assert_true(piece in HSVaultDoorArt.pieces(), "%s is in the kit" % piece)
		assert_gt(HSVaultDoorArt.triangles(piece), 10, "%s is modelled" % piece)
	# The leaf with its wheel and its bars shot home: inside the door's collider (2.0 x 2.6 x 0.4), but for the
	# inside release's lever, a hand's width off its back.
	var leaf := HSVaultDoorArt.bounds("leaf")
	var wheel := HSVaultDoorArt.bounds("wheel")
	wheel.position += HSVaultDoorArt.HUB
	for side: float in [-1.0, 1.0]:
		var bar := HSVaultDoorArt.bounds("bolt_n" if side < 0.0 else "bolt_p")
		bar.position += Vector3(side * HSVaultDoorArt.BOLT_HOME, HSVaultDoorArt.HUB.y, 0)
		leaf = leaf.merge(bar)
	leaf = leaf.merge(wheel)
	assert_gte(leaf.position.x, -1.001, "the leaf: inside the doorway (-x)")
	assert_lte(leaf.end.x, 1.001, "the leaf: inside the doorway (+x)")
	assert_gte(leaf.position.y, 0.0, "the leaf stands on the floor")
	assert_lte(leaf.end.y, 2.6, "the leaf: under the head")
	assert_lte(leaf.end.z, 0.2, "nothing of the leaf stands proud of its collider's front")
	assert_gte(leaf.position.z, -0.3, "the inside release: at most 10 cm off the collider's back")
	for piece: String in ["handle", "dial", "thermal"]:
		var b := HSVaultDoorArt.bounds(piece)
		# the pieces look +z; their boxes are thin along the level's x (the wall's normal)
		var box: Vector3 = BOXES[{"handle": "vault_wheel_w", "dial": "vault_dial", "thermal": "vault_thermal"}[piece]]
		var fit := Vector3(box.z, box.y, box.x) / 2.0 + Vector3.ONE * 0.003
		assert_true(absf(b.position.x) <= fit.x and absf(b.end.x) <= fit.x and absf(b.position.y) <= fit.y and absf(b.end.y) <= fit.y
			and absf(b.position.z) <= fit.z and absf(b.end.z) <= fit.z, "%s fits its box %s (it spans %s)" % [piece, box, b])
		assert_lte(HSVaultDoorArt.triangles(piece), CONTROL_GUIDE, "%s: %d triangles, within the guide" % [piece, HSVaultDoorArt.triangles(piece)])
	var door := HSVaultDoorArt.triangles("leaf") + HSVaultDoorArt.triangles("wheel") + HSVaultDoorArt.triangles("surround") \
		+ 2 * (HSVaultDoorArt.triangles("bolt_p") + HSVaultDoorArt.triangles("bolt_n")) + 3 * HSVaultDoorArt.triangles("lamp")
	assert_lte(door, DOOR_GUIDE, "the door as placed: %d triangles, about the big_ guide (5,000)" % door)
	gut.p("the vault door as placed: %d triangles" % door)


func test_the_surround_leaves_the_doorway_clear() -> void:
	if not HSVaultDoorArt.available():
		pass_test("no kit in this checkout")
		return
	HSVaultDoorArt._read_kit()
	var nearest := 9.0
	for key: String in HSVaultDoorArt._kit["surround"]:
		var mesh: Mesh = HSVaultDoorArt._kit["surround"][key]
		for s in mesh.get_surface_count():
			for v: Vector3 in mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX]:
				if v.y < 2.58 and absf(v.z) < 0.4:
					nearest = minf(nearest, absf(v.x))
	assert_gte(nearest, 0.9, "nothing of the frame within 0.9 m of the doorway's middle (the 2 m gap; the hinge barrels' half apart)")


func test_the_set_is_dressed_and_the_colliders_are_as_they_were() -> void:
	for seed_value: int in [0, 1]:
		var lvl := _level(seed_value)
		for id: String in BOXES:
			assert_true(lvl.obstacles.has(id), "seed %d: %s is there" % [seed_value, id])
			assert_almost_eq(_box_of(lvl.obstacles[id]), BOXES[id], Vector3.ONE * 0.001, "seed %d: %s keeps its collider" % [seed_value, id])
		var door := lvl.obstacles["vault_door"] as GBVaultDoor
		assert_eq(door.handles.size(), 2, "two handles")
		if not HSVaultDoorArt.available():
			continue
		var art := _art(lvl)
		assert_not_null(art, "seed %d: the set's node" % seed_value)
		if art == null:
			continue
		for id: String in BOXES:
			var mesh := lvl.obstacles[id].get_node_or_null("Mesh") as MeshInstance3D
			assert_not_null(mesh, "%s keeps the node its script hides and swings" % id)
			assert_null(mesh.mesh, "%s: the box is no longer drawn" % id)
			assert_not_null(mesh.get_node_or_null("Model"), "%s: its model hangs under it" % id)
		assert_true(is_instance_valid(door.wheel_visual), "the door turns the model's wheel")
		assert_eq(door.face_bolts.size(), 4, "the door draws the model's four bars")
		assert_eq(door.lock_lamps.size(), 5, "three lamps over the door, one on each lock")
		for lamp in door.lock_lamps:
			assert_true(lamp.material_override is StandardMaterial3D, "a lamp the door can tint")
		# The show side faces the gate hall, on either layout.
		var front: Vector3 = art.global_transform.basis.z
		var probe: Vector3 = art.global_position + front * 1.5
		var x := -probe.x if lvl.mirrored else probe.x
		assert_eq(HSRooms.room_at(-2, x, probe.z), "GTH", "seed %d: the door's face looks into the gate hall" % seed_value)
		assert_almost_eq(art.global_transform.basis.determinant(), -1.0 if lvl.mirrored else 1.0, 0.001, "mirrored with its layout")
		assert_true(lvl.obstacles["vault_dial"].get_node("Mesh/Model/Dial/DialDetail").material_override
			== HSVaultDoorArt.material(HSVaultDoorArt.DETAIL, lvl.mirrored), "the dial's face reads the right way round on this layout")


func test_the_doors_script_drives_the_bars_the_wheel_and_the_lamps() -> void:
	if not HSVaultDoorArt.available():
		pass_test("no kit in this checkout")
		return
	var lvl := _level(0)
	var door := lvl.obstacles["vault_door"] as GBVaultDoor
	var art := _art(lvl)
	for i in 4:
		assert_almost_eq(absf(door.face_bolts[i].position.x), HSVaultDoorArt.BOLT_HOME, 0.001, "locked: bar %d is shot home" % i)
	door.unlocked = true
	door.wheel = 1.0
	for i in 40:
		door._process(0.1)
		art._process(0.1)
	for i in 4:
		assert_almost_eq(absf(door.face_bolts[i].position.x), 1.035, 0.001, "the wheel turned: bar %d is drawn" % i)
		assert_eq(signf(door.face_bolts[i].position.x), -1.0 if i < 2 else 1.0, "bar %d stays on its side" % i)
	assert_almost_eq(door.wheel_visual.rotation.z, TAU, 0.01, "the wheel has turned once")
	assert_almost_eq(absf(art._spinners[0].rotation.z), TAU * HSVaultDoorArt.HANDLE_TURNS, 0.05, "the handles turned with it")
	var lamp := door.lock_lamps[0].material_override as StandardMaterial3D
	assert_eq(lamp.emission, Color("#84db91"), "unlocked: the lamps are green")


func test_the_other_maps_keep_the_shared_vault_door() -> void:
	assert_eq(ItemModels.FILES["vault_door"], "big_vault_door.glb", "the shared model is untouched")
	assert_eq(ObstacleDress.MODELS["vault"], "vault_door", "and still dresses the other maps' vaults")
	assert_true(HSVaultDoorArt.KIT.begins_with("res://assets/models/high_street/"), "High Street's is its own file")
	assert_false(HSWalls.cased([-2, "GTH", "VLT", Vector2(-6, -28), 2.0]), "the vault door keeps its own surround: no wall casing over it")
