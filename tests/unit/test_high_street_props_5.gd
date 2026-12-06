extends GutTest
## High Street's fifth props file (#749 staff door, #750 side door, #773 key hooks,
## #721 digit spots, #746 safe book, #720 security console, #767 time-lock gate,
## #768 day gate and lobby door, #769 bullion cage, #771 safe-deposit boxes, #748
## breaker, #725 fire alarm call point): the kinds come from the painted kit inside
## their boxes, HSVaultArt swaps each scripted obstacle's box for its kind, and no
## collider, id or place changes.

const HeistScript := preload("res://scripts/gameplay/heist.gd")
## Kind -> the box it stays in: [min, max] (as the builder's BOXES): the obstacle's box, and a handle, a
## hinge or a flange a few centimetres proud of it.
const BOXES := {
	"staff_door": [Vector3(-1.00, 0.0, -0.11), Vector3(1.00, 2.40, 0.11)],
	"side_door": [Vector3(-1.00, 0.0, -0.14), Vector3(1.00, 2.40, 0.14)],
	"key_hook": [Vector3(-0.15, 0.0, -0.15), Vector3(0.15, 0.30, 0.15)],
	"digit_spot": [Vector3(-0.60, 0.0, -0.30), Vector3(0.60, 1.00, 0.30)],
	"safe_book": [Vector3(-0.40, 0.0, -0.25), Vector3(0.40, 1.00, 0.28)],
	"security_console": [Vector3(-0.80, 0.0, -0.35), Vector3(0.80, 1.20, 0.35)],
	"timelock_gate": [Vector3(-1.00, 0.0, -0.11), Vector3(1.00, 2.40, 0.11)],
	"day_gate": [Vector3(-1.31, 0.0, -0.08), Vector3(1.31, 2.40, 0.08)],
	"lobby_door": [Vector3(-1.00, 0.0, -0.08), Vector3(1.00, 2.40, 0.08)],
	"bullion_cage": [Vector3(-0.90, 0.0, -0.085), Vector3(0.90, 2.40, 0.085)],
	"cage_bars": [Vector3(-0.50, 0.0, -0.05), Vector3(0.50, 2.40, 0.05)],
	"deposit_box": [Vector3(-0.25, -0.03, -0.125), Vector3(0.25, 0.47, 0.145)],
	"breaker": [Vector3(-0.45, 0.0, -0.14), Vector3(0.45, 1.80, 0.35)],
	"fire_alarm": [Vector3(-0.15, 1.24, -0.05), Vector3(0.15, 1.61, 0.09)],
}
## The art bar's guide for one prop; the double gate, the time lock with its clock and the console with its
## keys and monitors, and the doors of two leaves, get a little more.
const GUIDE := {"day_gate": 2100, "lobby_door": 2000, "timelock_gate": 2100, "security_console": 2000, "staff_door": 2200, "side_door": 2100}
const GUIDE_DEFAULT := 1500
## Obstacle id -> [kind, its collider's size] on layout 0 (HSLayers' and HSLoot's boxes, as they were).
const DRESSED := {
	"staff_door": ["staff_door", Vector3(0.15, 2.4, 2.0)],
	"side_door": ["side_door", Vector3(2.0, 2.4, 0.15)],
	"day_gate": ["day_gate", Vector3(2.62, 2.4, 0.15)],
	"lobby_door": ["lobby_door", Vector3(0.15, 2.4, 2.0)],
	"timelock_gate": ["timelock_gate", Vector3(0.2, 2.4, 2.0)],
	"bullion_cage": ["bullion_cage", Vector3(0.1, 2.4, 1.8)],
	"badge_hook": ["key_hook", Vector3(0.3, 0.3, 0.3)],
	"cage_key_hook": ["key_hook", Vector3(0.3, 0.3, 0.3)],
	"security_console": ["security_console", Vector3(1.6, 1.2, 0.7)],
	"safe_book": ["safe_book", Vector3(0.8, 1.0, 0.5)],
	"digit_1_spot": ["digit_spot", Vector3(1.2, 1.0, 0.6)],
	"digit_2_spot": ["digit_spot", Vector3(1.2, 1.0, 0.6)],
	"digit_3_spot": ["digit_spot", Vector3(1.2, 1.0, 0.6)],
	"hs_box_1": ["deposit_box", Vector3(0.44, 0.44, 0.25)],
	"hs_box_12": ["deposit_box", Vector3(0.44, 0.44, 0.25)],
}


func _level(seed_value: int) -> HighStreetLevel:
	var h: Node = HeistScript.new()
	h.layout_seed = seed_value
	add_child_autofree(h)
	h.players_root = Node3D.new()
	add_child_autofree(h.players_root)
	h._swap_level("high_street")
	return h.level


func _has_kit() -> bool:
	return HSArtProps.available() and HSArtProps.has("timelock_gate")


func _collider_size(body: Node) -> Vector3:
	for c in body.get_children():
		if c is CollisionShape3D and (c as CollisionShape3D).shape is BoxShape3D:
			return ((c as CollisionShape3D).shape as BoxShape3D).size
	return Vector3.ZERO


func _mesh_box(mi: MeshInstance3D) -> AABB:
	return mi.transform * mi.mesh.get_aabb()


func test_the_kinds_stay_inside_their_boxes() -> void:
	if not _has_kit():
		pass_test("no kit in this checkout (LFS): the boxes stay")
		return
	for kind: String in BOXES:
		assert_true(HSArtProps.has(kind), "%s is in the kit" % kind)
		if not HSArtProps.has(kind):
			continue
		var lo: Vector3 = BOXES[kind][0] - Vector3.ONE * 0.002
		var hi: Vector3 = BOXES[kind][1] + Vector3.ONE * 0.002
		var outside := 0
		for key: String in HSArtProps._kit[kind]:
			assert_true(key in [HSArtProps.PAINT, HSArtProps.LAMP], "%s: key %s" % [kind, key])
			var part: Dictionary = HSArtProps._kit[kind][key]
			assert_eq(part.v.size(), part.n.size(), "%s: a normal per corner" % kind)
			assert_eq(part.v.size(), part.uv.size(), "%s: a UV per corner" % kind)
			for v: Vector3 in part.v:
				if v.x < lo.x or v.y < lo.y or v.z < lo.z or v.x > hi.x or v.y > hi.y or v.z > hi.z:
					outside += 1
			for uv: Vector2 in part.uv:
				if uv.x < 0.0 or uv.x > 1.0 or uv.y < 0.0 or uv.y > 1.0:
					outside += 1
		assert_eq(outside, 0, "%s stays inside its box, its UVs on the sheet" % kind)
		var tris := HSArtProps.triangles(kind)
		assert_between(tris, 100, int(GUIDE.get(kind, GUIDE_DEFAULT)), "%s: %d triangles" % [kind, tris])


func test_the_scripted_props_wear_their_kinds_and_keep_their_colliders() -> void:
	if not _has_kit():
		pass_test("no kit in this checkout (LFS)")
		return
	for seed_value: int in [0, 1]:
		var lvl := _level(seed_value)
		for id: String in DRESSED:
			var body := lvl.obstacles.get(id) as Node3D
			assert_not_null(body, "seed %d: %s is on the level" % [seed_value, id])
			if body == null:
				continue
			var size: Vector3 = DRESSED[id][1]
			assert_almost_eq(_collider_size(body), size, Vector3.ONE * 0.01, "seed %d: %s keeps its collider" % [seed_value, id])
			var mi := body.get_node_or_null("Mesh") as MeshInstance3D
			assert_not_null(mi, "seed %d: %s has its Mesh" % [seed_value, id])
			if mi == null:
				continue
			assert_true(mi.mesh is ArrayMesh, "seed %d: %s wears the kit's mesh, not a box" % [seed_value, id])
			if not mi.mesh is ArrayMesh:
				continue
			# The look fills the box it replaced: within a hand's width of it on every side, and most of its height.
			var look := _mesh_box(mi)
			var box := AABB(-size / 2.0, size).grow(0.09)
			assert_true(box.encloses(look), "seed %d: %s's look stays by its box: %s in %s" % [seed_value, id, look, box])
			assert_gt(look.size.y, size.y * 0.9, "seed %d: %s's look stands as tall as its box" % [seed_value, id])
			assert_almost_eq(look.position.y, -size.y / 2.0, 0.05, "seed %d: %s stands on its box's bottom" % [seed_value, id])


func test_the_cage_sides_are_bars_end_to_end() -> void:
	if not _has_kit():
		pass_test("no kit in this checkout (LFS)")
		return
	var lvl := _level(0)
	var slabs := 0
	for c in lvl._nav.get_children():
		if not str(c.name).begins_with(HSVaultArt.BARS_NODE):
			continue
		slabs += 1
		var size := _collider_size(c)
		var mi: MeshInstance3D = null
		for m in c.get_children():
			if m is MeshInstance3D:
				mi = m
		assert_not_null(mi, "a cage side has its mesh")
		if mi == null:
			continue
		assert_true(mi.mesh is ArrayMesh, "a cage side is bars, not a slab")
		var look := _mesh_box(mi)
		# The bars run the slab's length, less where its end is inside a wall or passes another side at the corner.
		var slab := AABB(-size / 2.0, size)
		assert_true(slab.grow(0.04).encloses(look), "the bars stay in their slab: %s in %s" % [look, slab])
		assert_gt(maxf(look.size.x, look.size.z), maxf(size.x, size.z) - 0.3, "the bars run the slab's length")
	assert_eq(slabs, 3, "the cage has its three fixed sides")


func test_the_breaker_wears_its_kind() -> void:
	if not _has_kit():
		pass_test("no kit in this checkout (LFS)")
		return
	var lvl := _level(0)
	assert_not_null(lvl.breaker, "the breaker is on the roof")
	var look := lvl.breaker.get_node_or_null("BreakerBox") as MeshInstance3D
	assert_not_null(look, "the breaker has its look")
	if look != null:
		assert_true(look.mesh is ArrayMesh and look.mesh.get_surface_count() >= 2, "the painted cabinet and its lit tell-tale")
	assert_null(lvl.breaker.get_node_or_null("BreakerHandle"), "the handle is part of the kit's cabinet")
	assert_true(lvl.breaker.targets.has("plt_breaker"), "the breaker's target is as it was")


func test_the_fire_alarm_wears_its_kind() -> void:
	if not _has_kit():
		pass_test("no kit in this checkout (LFS)")
		return
	var lvl := _level(0)
	assert_not_null(lvl.fire_alarm, "the call point is on the level")
	var look := lvl.fire_alarm.get_node_or_null("CallPoint") as MeshInstance3D
	assert_not_null(look, "the call point has its look")
	if look != null:
		assert_true(look.mesh is ArrayMesh, "the painted call point, not two boxes")
		var box := look.mesh.get_aabb()
		assert_almost_eq(box.get_center().y, 1.4, 0.05, "at hand height, where its target is")
	assert_null(lvl.fire_alarm.get_node_or_null("CallPointGlass"), "the glass is part of the kit's call point")
	assert_true(lvl.fire_alarm.targets.has("fire_alarm"), "the call point's target is as it was")
