extends GutTest
## The Grand Bank isn't a box (stage 2b, #373; docs/superpowers/specs/2026-12-01-grand-bank-silhouette.md
## section 8, "Acceptance criteria"): the outline's axis-aligned share, the
## roofed share, the cut corners, the skyline, the courts and who looks into
## them; and the rules that keep it playable (no gate in a skew wall, drops,
## hump slopes, the colonnade's gaps, no unwalled step in the outline). Pure
## but for the gate check, which builds the level.

const R := preload("res://scripts/levels/grand_bank/grand_bank_rooms.gd")
const HeistScript := preload("res://scripts/gameplay/heist.gd")


func test_most_of_the_outline_is_not_axis_aligned() -> void:
	var share := R.axis_share()
	assert_lte(share.x, 0.70, "at most 70 % of the outline runs along x or z (the addendum planned 79.4 %; stage 1: 100 %)")
	assert_between(share.y, 180.0, 200.0, "the perimeter (stage 1: 208 m)")


func test_the_block_is_not_all_roofed() -> void:
	var g := R.grid(0)
	var roofed := 0
	for cell: Vector2i in g:
		if R.BLOCK.has_point(Vector2(cell) + Vector2(0.5, 0.5)) and R.rooms()[g[cell]].kind != R.WELL:
			roofed += 1
	assert_lte(roofed / R.BLOCK.get_area(), 0.93, "the roofed share of the 56 x 48 m rectangle")


func test_three_corners_are_not_square() -> void:
	var cut := 0
	for p in [Vector2(-27.5, -0.5), Vector2(27.5, -0.5), Vector2(27.5, -47.5), Vector2(-27.5, -47.5)]:
		if not R.in_outline(p.x, p.y):
			cut += 1
	assert_gte(cut, 3, "the round south-west, the cut north-east, the chamfered north-west (and south-east)")


func test_the_skyline_has_five_heights() -> void:
	var tops: Array[float] = [
		Storey.y(2) + Level.EDGE_H,  # the screen wall's balustrade
		Storey.y(3) + Level.EDGE_H,  # storey 2's parapet, set back
		GBSilhouette.DRUM_TOP,  # the great drum
		Storey.y(3) + GBSilhouette.PAV_DRUM_H + GBSilhouette.PAV_DOME_H + 1.0,  # the pavilion's lantern
		GBSilhouette.DRUM_TOP + GBSilhouette.DOME_H + GBSilhouette.LANTERN_H,  # the great lantern
	]
	tops.sort()
	for i in range(1, tops.size()):
		assert_gte(tops[i] - tops[i - 1], 0.5, "skyline heights %.2f and %.2f are distinct" % [tops[i - 1], tops[i]])
	assert_almost_eq(tops[-1], 20.6, 0.01, "the great lantern")


## The rooms with a door or window gap onto `court` (a WELL's code, or "YARD":
## outdoors inside the old block's rectangle), on any storey. Pure.
func _rooms_onto(court: String) -> Dictionary:
	var out := {}
	for d: Array in R.DOORS:
		var k := int(d[0])
		var n := Vector2(0, 0.6) if d[4] == "x" else Vector2(0.6, 0)
		var sides: Array[String] = []
		var yard := false
		for s in [-1.0, 1.0]:
			var p := Vector2(float(d[1]) + n.x * s, float(d[2]) + n.y * s)
			var code := R.room_at(k, p.x, p.y)
			sides.append(code)
			if code == "OUT" and R.BLOCK.has_point(p) and p.x > 18.0 and p.y < -21.0:
				yard = true
		for i in 2:
			var other := sides[1 - i]
			var room_kind := ""
			for r in R.rooms_on(k):
				if r.code == other:
					room_kind = r.kind
			if room_kind != R.ROOM:
				continue
			if sides[i] == court or (court == "YARD" and yard):
				out["%d:%s" % [k, other]] = true
	return out


func test_three_courts_each_overlooked() -> void:
	var all := {}
	for c in ["PGC", "STC", "YARD"]:
		var rooms := _rooms_onto(c)
		var codes := {}
		for n: String in rooms:
			codes[n.split(":")[1]] = true
			all[n] = true
		assert_gte(codes.size(), 2, "%s has gaps from at least two indoor rooms: %s" % [c, rooms.keys()])
	assert_gte(all.size(), 8, "rooms with a gap onto a court or the yard: %s" % [all.keys()])


func test_designed_drops_are_at_most_4_8_m() -> void:
	for l: Dictionary in R.LINKS:
		if l.kind != "drop":
			continue
		var h := Storey.y(int(l.a[0])) - Storey.y(int(l.b[0]))
		if String(l.id).begins_with("lantern_"):
			h += GBLinks.CROWN  # the glass is on the vault's crown
		assert_lte(h, 4.8, "%s drops %.1f m" % [l.id, h])


func test_humps_are_walkable() -> void:
	for h: Dictionary in GBSilhouette.HUMPS:
		var r: Rect2 = h.rect
		assert_lte(GBSilhouette.edge_slope(r.size.x, h.rise), 30.0, "%s's vault" % h.id)
	assert_lte(GBSilhouette.edge_slope(GBSilhouette.SAUCER_R * 2.0, GBSilhouette.SAUCER_RISE), 30.0, "the lounge's saucer")
	assert_lte(GBSilhouette.edge_slope(8.0, 1.0), 28.1, "the addendum's 28° for an 8 m span")


func test_colonnade_and_portico_gaps_fit_a_guard() -> void:
	var r := GBSilhouette.COLUMN_R * 1.2  # the collider
	var free: Array[Vector3] = []
	for c in GBSilhouette.columns():
		if c.scale >= 1.0:
			free.append(c.at)
	var nc := GBSilhouette.COLONNADE_DEG.size()
	assert_eq(free.size(), nc + 4, "the colonnade's columns and the portico's four")
	for i in range(1, nc):
		assert_gte(free[i].distance_to(free[i - 1]) - r * 2.0, 1.8, "the colonnade's gap %d" % i)
	for i in range(1, 4):
		assert_gte(free[nc + i].distance_to(free[nc + i - 1]) - r * 2.0, 1.8, "the portico's gap %d" % i)
	var walk := GBSilhouette.COLONNADE_R - r - (R.CORNER_R + R.CURVE_T / 2.0)
	assert_gte(walk, 1.8, "the walk between the corner's wall and the columns")
	for c in free.slice(0, nc):
		var kiosk := Rect2(-22, 2, 2, 6)
		var d := Vector2(clampf(c.x, kiosk.position.x, kiosk.end.x), clampf(c.z, kiosk.position.y, kiosk.end.y)).distance_to(Vector2(c.x, c.z))
		assert_gte(d, 2.0, "the street mouth stays open: a column %.1f m from the kiosk" % d)


func test_no_stepped_outline_edge_is_left_unwalled() -> void:
	for k in R.OUTLINE_KS:
		var g := R.grid(k)
		var runs := GBShell.edge_runs(k)
		var bad := PackedStringArray()
		for cell: Vector2i in g:
			for nb in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				if g.has(cell + nb):
					continue
				# The edge between `cell` and the outside: its two ends.
				var a := Vector2(cell) + (Vector2(1, 0) if nb == Vector2i(1, 0) else Vector2.ZERO) + (Vector2(0, 1) if nb == Vector2i(0, 1) else Vector2.ZERO)
				var b := a + (Vector2(0, 1) if nb.x != 0 else Vector2(1, 0))
				if not R.band_at(a).is_empty() and not R.band_at(b).is_empty():
					continue  # inside a thick wall: its solid stands there
				var along := "z" if nb.x != 0 else "x"
				var line := a.x if along == "z" else a.y
				var lo := minf(a.y, b.y) if along == "z" else minf(a.x, b.x)
				var walled := runs.any(func(r: Dictionary) -> bool:
					return r.along == along and is_equal_approx(r.line, line) and r.from <= lo + 0.01 and r.to >= lo + 0.99)
				if not walled:
					bad.append("%d %s-%s" % [k, a, b])
		assert_eq(bad.size(), 0, "outline edges with no wall: %s" % ", ".join(bad))


func test_band_gaps_are_where_the_doors_say() -> void:
	var n := 0
	for d: Array in R.DOORS:
		if not R.door_options(d).get("band", false):
			continue
		var s := R.band_at(Vector2(d[1], d[2]), 0.0)
		assert_false(s.is_empty(), "%s sits on a thick wall's centre line" % [d])
		if not s.is_empty():
			assert_lt(absf(R.seg_frame(s, Vector2(d[1], d[2])).x), 0.05, "%s: on its centre line" % [d])
			n += GBShell.band_gaps(int(d[0]), s).size()
	assert_gte(n, 3, "the cafe's door, the break room's window, the gangway's gap")


func test_no_gate_stands_in_a_skew_or_curved_wall() -> void:
	var h: Node = HeistScript.new()
	h.layout_seed = 0
	add_child_autofree(h)
	h.players_root = Node3D.new()
	add_child_autofree(h.players_root)
	h._swap_level("grand_bank")
	var lvl: Level = h.level
	var bad := PackedStringArray()
	for id: String in lvl.obstacles:
		var p: Vector3 = lvl._m((lvl.obstacles[id] as Node3D).global_position)
		if p.y < -0.5 or p.y > Storey.y(3):
			continue
		var s := R.band_at(Vector2(p.x, p.z), 0.0)
		if not s.is_empty() and absf(R.seg_frame(s, Vector2(p.x, p.z)).x) < float(s.thick) / 2.0:
			bad.append("%s at %s" % [id, p])
	assert_eq(bad.size(), 0, "gates in a thick angled or curved wall: %s" % ", ".join(bad))


func test_storey_cull_hides_the_shell_out_of_sight() -> void:
	# Stage 2b's draw-call stopgap: the shell's batches by storey (GBStoreyCull.sees_shell).
	assert_false(GBStoreyCull.sees_shell(0, -2), "from the street: not the vault level")
	assert_true(GBStoreyCull.sees_shell(0, -1), "down the marble stair: B1")
	assert_false(GBStoreyCull.sees_shell(1, -1), "from upstairs: no basement")
	assert_true(GBStoreyCull.sees_shell(3, 0), "from the roof: the ground floor (the courts)")
	assert_true(GBStoreyCull.sees_shell(-1, 0), "up the stair from B1: the ground floor")
	assert_true(GBStoreyCull.sees_shell(-1, 1), "and the slab over it")
	assert_false(GBStoreyCull.sees_shell(-2, 2), "from the vault: nothing upstairs")
	# The street's slab reaches the street (y 0): it is the ground floor's, not a basement's (QA, stage 2b).
	assert_eq(Arch._storey_of(AABB(Vector3(-52, -0.5, -66), Vector3(104, 0.5, 86))), 0, "the ground's slab")
	assert_eq(Arch._storey_of(AABB(Vector3(0, -3.7, 0), Vector3(1, 3.5, 1))), -1, "a B1 wall")
