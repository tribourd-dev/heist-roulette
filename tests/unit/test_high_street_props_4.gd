extends GutTest
## High Street's fourth props file (#706 desk with drawers, #705 fern, #731 filing
## cabinet, #719 records shelf, #761 parcel cage, #758 serving counter, and the
## ceiling pieces #779 to #784): the kinds come from the painted kit with normals
## and UVs, stay inside the boxes their stand-ins filled, keep the colliders the
## dressing plans, and the ceiling pieces still hang clear of every head.

const HeistScript := preload("res://scripts/gameplay/heist.gd")
## Floor kind -> the box it stays in: [min, max] (as the builder's BOXES). The desk's lamp stands above its
## top and the fern's fronds arch out past its pot, as their stand-ins' did; the collider is HSDressing's size.
const BOXES := {
	"desk_drawers": [Vector3(-0.80, 0.0, -0.40), Vector3(0.80, 1.25, 0.40)],
	"plant_fern": [Vector3(-0.46, 0.0, -0.46), Vector3(0.46, 1.40, 0.46)],
	"filing_cabinet": [Vector3(-0.25, 0.0, -0.30), Vector3(0.25, 1.30, 0.30)],
	"records_shelf": [Vector3(-0.60, 0.0, -0.20), Vector3(0.60, 2.30, 0.20)],
	"parcel_cage": [Vector3(-0.60, 0.0, -0.45), Vector3(0.60, 1.70, 0.45)],
	"serving_counter": [Vector3(-1.50, 0.0, -0.425), Vector3(1.50, 1.20, 0.425)],
}
## The ceiling kinds drawn from the painted kit (HSOverheads.KINDS' names).
const HUNG := ["pendant", "lantern", "vent", "bulkhead", "sprinkler", "cable_tray"]
## The art bar's guide for one prop; a desk with its lamp and telephone, a bay of two dozen files and a
## three-metre servery get a little more.
const GUIDE := {"desk_drawers": 2000, "records_shelf": 2000, "serving_counter": 1900, "plant_fern": 1600}
const GUIDE_DEFAULT := 1500


func _level(seed_value: int) -> HighStreetLevel:
	var h: Node = HeistScript.new()
	h.layout_seed = seed_value
	add_child_autofree(h)
	h.players_root = Node3D.new()
	add_child_autofree(h.players_root)
	h._swap_level("high_street")
	return h.level


func _has_kit() -> bool:
	return HSArtProps.available() and HSArtProps.has("desk_drawers")


func _outside(kind: String, lo: Vector3, hi: Vector3) -> int:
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
	return outside


func test_the_floor_kinds_stay_inside_their_boxes() -> void:
	if not _has_kit():
		pass_test("no kit in this checkout (LFS): the stand-ins stay")
		return
	for kind: String in BOXES:
		assert_true(HSArtProps.has(kind), "%s is in the kit" % kind)
		var tris := HSArtProps.triangles(kind)
		assert_gt(tris, 300, "%s is modelled (%d triangles)" % [kind, tris])
		assert_lte(tris, int(GUIDE.get(kind, GUIDE_DEFAULT)), "%s: %d triangles, within the guide" % [kind, tris])
		var tol := Vector3.ONE * 0.005
		assert_eq(_outside(kind, BOXES[kind][0] - tol, BOXES[kind][1] + tol), 0, "%s stays inside its box, its UVs on the sheet" % kind)
		var s := HSDressing._size(kind)
		assert_true(HSDressing._solid(kind), "%s keeps its collider" % kind)
		var box: Vector3 = BOXES[kind][1] - BOXES[kind][0]
		assert_gte(box.x + 0.001, s.x, "%s: no narrower than the collider the dressing plans" % kind)
		assert_lte(box.x, s.x + 0.33, "%s: at most a frond past it" % kind)
	assert_true(HSArtProps._kit["desk_drawers"].has(HSArtProps.LAMP), "the desk's banker's lamp is lit")
	assert_true(HSArtProps._kit["serving_counter"].has(HSArtProps.LAMP), "the servery's heat lamps are lit")


## The ceiling pieces hang from the ceiling (their origin) inside HSOverheads' boxes, so the head-height
## rule the plan keeps (test_high_street_dressing) holds for the painted pieces too.
func test_the_ceiling_kinds_hang_inside_the_overheads_boxes() -> void:
	if not _has_kit():
		pass_test("no kit in this checkout (LFS)")
		return
	for kind: String in HUNG:
		var name := HSOverheads.ART + kind
		assert_true(HSArtProps.has(name), "%s is in the kit" % name)
		var tris := HSArtProps.triangles(name)
		assert_gt(tris, 100, "%s is modelled (%d triangles)" % [name, tris])
		assert_lte(tris, 600, "%s: %d triangles (it repeats across a ceiling)" % [name, tris])
		var s: Vector3 = HSOverheads.KINDS[kind].size
		var tol := Vector3.ONE * 0.005
		assert_eq(_outside(name, Vector3(-s.x / 2.0, -s.y, -s.z / 2.0) - tol, Vector3(s.x / 2.0, 0.0, s.z / 2.0) + tol), 0,
			"%s hangs inside %s under the ceiling" % [name, s])
	for kind: String in ["pendant", "lantern", "bulkhead"]:
		assert_true(HSArtProps._kit[HSOverheads.ART + kind].has(HSArtProps.LAMP), "the %s is lit" % kind)


## The overheads' plan is untouched; the painted kinds are drawn once each, one mesh per room and material,
## without a shadow or a collider, and the old kit draws only what the painted one lacks.
func test_the_overheads_draw_the_painted_pieces_in_place() -> void:
	if not _has_kit():
		pass_test("no kit in this checkout (LFS)")
		return
	for seed_value in [0, 1]:
		var lvl := _level(seed_value)
		var want_tris := 0
		var want_meshes := {}
		var old := 0
		for p: Dictionary in lvl.overheads.placed:
			var name := HSOverheads.ART + str(p.kind)
			if not HSArtProps.has(name):
				old += 1
				continue
			want_tris += HSArtProps.triangles(name)
			for key: String in HSArtProps._kit[name]:
				want_meshes["%d:%s:%s" % [p.k, p.room, key]] = true
		assert_gt(want_tris, 0, "painted ceiling pieces are placed (seed %d)" % seed_value)
		var got_tris := 0
		var meshes := 0
		var old_meshes := 0
		for c in lvl.get_children():
			if not c is MeshInstance3D:
				continue
			if str(c.name).begins_with("OverheadsArt"):
				meshes += 1
				var mi := c as MeshInstance3D
				assert_eq(mi.cast_shadow, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, "no shadow")
				assert_true(mi.has_meta("storey"), "tagged with its storey")
				assert_eq(mi.get_child_count(), 0, "no collider")
				got_tris += (mi.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() / 3
			elif str(c.name).begins_with("Overheads"):
				old_meshes += 1
		assert_eq(meshes, want_meshes.size(), "one mesh per room and material (seed %d)" % seed_value)
		assert_eq(got_tris, want_tris, "every painted piece drawn once (seed %d)" % seed_value)
		assert_eq(old_meshes > 0, old > 0, "the old kit draws only the kinds the painted one lacks (seed %d)" % seed_value)
		assert_true(HSArtProps._pending.is_empty(), "nothing left over")


## The six floor kinds are placed where the dressing planned them, drawn from the painted kit.
func test_the_dressing_places_the_floor_kinds() -> void:
	if not _has_kit():
		pass_test("no kit in this checkout (LFS)")
		return
	var lvl := _level(0)
	var seen := {}
	for p: Dictionary in lvl.dressing.placed:
		if BOXES.has(p.kind):
			seen[p.kind] = int(seen.get(p.kind, 0)) + 1
	for kind: String in ["desk_drawers", "plant_fern", "filing_cabinet", "records_shelf"]:
		assert_gte(int(seen.get(kind, 0)), 5, "%s is placed about the branch: %d" % [kind, int(seen.get(kind, 0))])
	for kind: String in ["parcel_cage", "serving_counter"]:
		assert_gte(int(seen.get(kind, 0)), 1, "%s is placed" % kind)


## A fern's footprint this near two walls of its room's line (m) stands in their corner (the wall's half
## thickness and a hand).
const CORNER := 0.4


## The placement rule: a shelf or a cabinet stands against a wall with its back to it, never in the middle of
## a floor; a tall shelf never under a room's name plate; a fern stands in a corner.
func test_shelves_and_cabinets_stand_against_walls_and_ferns_in_corners() -> void:
	for seed_value: int in [0, 1]:
		var lvl := _level(seed_value)
		var walled := 0
		var cornered := 0
		var ferns := 0
		for p: Dictionary in lvl.dressing.placed:
			var rects: Array[Rect2] = []
			if p.kind in HSDressing.PROPS_WALL or p.kind in HSDressing.PROPS_CORNER:
				rects.assign(HSRooms.room(p.room).rects)
			if p.kind in HSDressing.PROPS_WALL:
				assert_true(p.wall, "seed %d: %s in %s is against a wall" % [seed_value, p.kind, p.room])
				walled += 1
				var fp: Rect2 = p.fp
				var gap := INF
				for r in rects:
					gap = minf(gap, minf(minf(fp.position.x - r.position.x, r.end.x - fp.end.x), minf(fp.position.y - r.position.y, r.end.y - fp.end.y)))
				# A wall straddles the room's edge: its face is half its thickness inside (no clipping into it).
				assert_between(gap, Level.WALL_T / 2.0, 0.3, "seed %d: %s in %s has its back to the wall, not in it" % [seed_value, p.kind, p.room])
				if p.kind in HSDressing.PROPS_TALL:
					for spot: Rect2 in HSDressing._under_plates(rects):
						assert_false(spot.intersects(fp), "seed %d: a shelf in %s is not under the room's plate" % [seed_value, p.room])
			elif p.kind in HSDressing.PROPS_CORNER:
				ferns += 1
				# In a corner: within CORNER of two walls of its room (#855: the grid's corner pieces stand in the real
				# corners now, and the hand-placed rooms' ferns too), or on the grid's inset corner where none is free.
				var fp: Rect2 = p.fp
				var in_corner := false
				for r in rects:
					var dx := minf(fp.position.x - r.position.x, r.end.x - fp.end.x)
					var dz := minf(fp.position.y - r.position.y, r.end.y - fp.end.y)
					in_corner = in_corner or (r.grow(0.01).encloses(fp) and dx <= CORNER and dz <= CORNER)
				for c in HSDressing._corner_points(HSDressing._interior(rects)):
					in_corner = in_corner or c.distance_to(p.at) < 0.01
				if in_corner:
					cornered += 1
		assert_gte(walled, 8, "seed %d: shelves and cabinets are placed" % seed_value)
		assert_gte(cornered, ferns - 1, "seed %d: the ferns stand in corners (%d of %d)" % [seed_value, cornered, ferns])
