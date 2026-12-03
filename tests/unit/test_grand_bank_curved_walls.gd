extends GutTest
## The Grand Bank's curved and angled walls, dressed (#431, GBCurvedWalls):
## every non-axis face of the outline (the round corner on G, 1 and 2, the
## chamfers, the angled side) and the drum round the atrium gets the bands and
## the mood's wall pieces; the bands follow the curve (every chord on the
## face), the pieces sit flush on their facets, the walls' doors and windows
## stay clear, and the benches keep the solids' rules. On both layouts.

const HeistScript := preload("res://scripts/gameplay/heist.gd")


func _build(seed_value: int) -> GrandBankLevel:
	var h: Node = HeistScript.new()
	h.layout_seed = seed_value
	add_child_autofree(h)
	h.players_root = Node3D.new()
	add_child_autofree(h.players_root)
	h._swap_level("grand_bank")
	return h.level


## How far `p` (unmirrored floor point) is from face `f`'s inner surface, and
## how far along it: Vector2(off the face, t).
func _off_face(f: Dictionary, p: Vector2) -> Vector2:
	var s: Dictionary = f.seg
	if s.get("drum", false):
		var v := p - (s.c as Vector2)
		var ang := fposmod(atan2(v.y, v.x), TAU)
		return Vector2(absf(v.length() - (float(s.r) - float(s.thick) / 2.0 - GBCurvedWalls.FACE_IN)), ang * float(s.r))
	var fr := GrandBankRooms.seg_frame(s, p)
	return Vector2(absf(absf(fr.x) - float(s.thick) / 2.0 - GBCurvedWalls.FACE_IN), fr.y)


func _face_of(k: int, p: Vector2) -> Dictionary:
	var best := {}
	var best_d := 0.12
	for f in GBCurvedWalls.faces():
		if int(f.k) != k:
			continue
		var o := _off_face(f, p)
		if o.x < best_d and o.y >= -0.05 and o.y <= float(f.length) + 0.05:
			best = f
			best_d = o.x
	return best


func test_every_curved_and_angled_wall_is_dressed() -> void:
	for seed_value in [0, 1]:
		_build(seed_value)
		var rows: Array = GBCurvedWalls.last_rows
		assert_gt(rows.size(), 30, "seed %d: pieces on the curved and angled walls (%d)" % [seed_value, rows.size()])
		assert_gt(GBCurvedWalls.last_chords.size(), 150, "seed %d: band chords (%d)" % [seed_value, GBCurvedWalls.last_chords.size()])
		var kinds := {}
		var where := {}
		for r: Array in rows:
			kinds[r[1]] = int(kinds.get(r[1], 0)) + 1
			var f := _face_of(int(r[0]), Vector2((r[2] as Vector3).x, (r[2] as Vector3).z))
			assert_false(f.is_empty(), "seed %d: %s at %s sits on a curved or angled face" % [seed_value, r[1], r[2]])
			if f.is_empty():
				continue
			var key: String = "drum" if (f.seg as Dictionary).get("drum", false) else ("%d:%s" % [f.k, f.seg.kind])
			where[key] = int(where.get(key, 0)) + 1
		for k in ["sconce", "radiator"]:
			assert_gt(int(kinds.get(k, 0)), 0, "seed %d: %s" % [seed_value, k])
		assert_gt(int(kinds.get("bench", 0)), 0, "seed %d: a bench or two" % seed_value)
		assert_gt(int(kinds.get("noticeboard", 0)), 0, "seed %d: a noticeboard" % seed_value)
		for key in ["0:arc", "1:arc", "0:line", "1:line", "drum"]:
			assert_gt(int(where.get(key, 0)), 0, "seed %d: something on %s (%s)" % [seed_value, key, where])
		var by_k := {}
		for c: Array in GBCurvedWalls.last_chords:
			by_k[c[0]] = int(by_k.get(c[0], 0)) + 1
		gut.p("seed %d chords by storey %s" % [seed_value, by_k])
		gut.p("seed %d: %s, by face %s, chords %d" % [seed_value, kinds, where, GBCurvedWalls.last_chords.size()])


func test_the_bands_follow_the_curve() -> void:
	_build(0)
	for c: Array in GBCurvedWalls.last_chords:
		for p: Vector3 in [c[1], c[2]]:
			var f := _face_of(int(c[0]), Vector2(p.x, p.z))
			assert_false(f.is_empty(), "chord end %s is on a face" % p)


func test_doors_and_windows_stay_clear() -> void:
	_build(0)
	for r: Array in GBCurvedWalls.last_rows:
		var p := Vector2((r[2] as Vector3).x, (r[2] as Vector3).z)
		var f := _face_of(int(r[0]), p)
		if f.is_empty():
			continue
		var t := _off_face(f, p).y
		var half := 0.9 if r[1] == "bench" else 0.6
		for g: Vector2 in f.gaps:
			assert_false(t + half > g.x and t - half < g.y, "%s at %s clear of the gap %s" % [r[1], r[2], g])


func test_benches_keep_the_solids_rules_and_are_solid() -> void:
	var lvl := _build(0)
	var benches := 0
	for r: Array in GBCurvedWalls.last_rows:
		if r[1] != "bench":
			continue
		benches += 1
		var inward: Vector3 = r[4]
		var size: Vector3 = GBFurniture.KINDS.bench.size
		var c: Vector3 = (r[2] as Vector3) + inward * (size.z / 2.0 + GBCurvedWalls.BENCH_GAP)
		var box := GBCurvedWalls._box("bench", r[2], Vector2(inward.x, inward.z))
		assert_true(GBPolish.clear([int(r[0]), "", "bench", c.x, c.z, 0.0, ""], box), "the bench at %s keeps clear of routes" % c)
	var shapes := 0
	for b in lvl._nav.get_children():
		if String(b.name).begins_with("CurvedWallSolids"):
			shapes += b.get_child_count()
	assert_eq(shapes, benches, "a collider per bench, under the navmesh region")
