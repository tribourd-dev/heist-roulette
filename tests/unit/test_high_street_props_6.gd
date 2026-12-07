extends GutTest
## High Street's sixth props file (#856: the stand-ins layout pass 2, the mine under
## the vault and the deposit hall left): the kinds come from the kit inside their
## boxes; the hall's columns and stair base, the balcony's fascia, the staff doors'
## overpanels, the cameras, the security wall, the vault's underside, the hole, the
## coal hoist and the deposit hall wear them; and no collider, id or place changes.

const HeistScript := preload("res://scripts/gameplay/heist.gd")
## Kind -> the box it stays in: [min, max] (as the builder's BOXES).
const BOXES := {
	"hall_column": [Vector3(-0.29, 0.0, -0.29), Vector3(0.29, 3.5, 0.29)],
	"stair_base_side": [Vector3(0.0, 0.0, 0.0), Vector3(10.0, 3.446, 0.06)],
	"stair_base_back": [Vector3(-1.5, 0.0, 0.0), Vector3(1.5, 3.446, 0.105)],
	"stair_base_top": [Vector3(-0.5, -0.004, -0.5), Vector3(0.5, 0.0, 0.5)],
	"mezz_fascia": [Vector3(-0.5, -0.44, 0.0), Vector3(0.5, 0.0, 0.075)],
	"mezz_fascia_wall": [Vector3(-0.5, -0.2, 0.0), Vector3(0.5, 0.0, 0.24)],
	"mezz_fascia_corner": [Vector3(0.0, -0.46, 0.0), Vector3(0.09, 0.0, 0.09)],
	"door_transom": [Vector3(-1.0, 0.0, -0.07), Vector3(1.0, 0.31, 0.07)],
	"door_transom_steel": [Vector3(-1.0, 0.0, -0.075), Vector3(1.0, 0.31, 0.075)],
	"blind_window": [Vector3(-0.72, 0.94, 0.0), Vector3(0.72, 2.46, 0.11)],
	"cam_mount": [Vector3(-0.1, 0.0, -0.1), Vector3(0.1, 0.5, 0.1)],
	"cam_head": [Vector3(-0.17, -0.14, -0.34), Vector3(0.17, 0.15, 0.3)],
	"vault_soffit": [Vector3(-1.0, -0.05, -1.0), Vector3(1.0, 0.0, 1.0)],
	"vault_soffit_spalled": [Vector3(-1.0, -0.05, -1.0), Vector3(1.0, 0.0, 1.0)],
	"vault_soffit_plate": [Vector3(-1.0, -0.05, -1.0), Vector3(1.0, 0.0, 1.0)],
	"vault_girder": [Vector3(-0.16, -0.36, -3.0), Vector3(0.16, 0.0, 3.0)],
	"vault_corbel": [Vector3(-0.5, -0.5, 0.0), Vector3(0.5, 0.0, 0.43)],
	"breach_shaft": [Vector3(-0.81, -1.08, -0.81), Vector3(0.81, 0.0, 0.81)],
	"breach_rim_top": [Vector3(-1.08, 0.0, -1.08), Vector3(1.08, 0.1, 1.08)],
	"hoist_panel": [Vector3(-0.3, 0.0, -0.05), Vector3(0.3, 0.505, 0.13)],
	"hoist_post": [Vector3(-0.11, 0.0, -0.11), Vector3(0.11, 0.86, 0.11)],
	"crate_step": [Vector3(-0.4, 0.0, -0.5), Vector3(0.4, 0.3, 0.51)],
	"dep_pillar": [Vector3(-0.4, 0.0, -0.4), Vector3(0.4, 3.185, 0.4)],
	"wall_bench": [Vector3(-1.5, 0.0, -0.276), Vector3(1.5, 0.97, 0.276)],
	"queue_rail": [Vector3(-0.16, 0.0, -1.16), Vector3(0.16, 0.99, 1.16)],
	"booth_partition": [Vector3(-0.045, 0.0, -1.06), Vector3(0.045, 2.3, 1.06)],
	"booth_header": [Vector3(-3.545, 0.0, -0.055), Vector3(3.545, 0.25, 0.055)],
	"booth_curtain": [Vector3(-0.36, 0.0, -0.06), Vector3(0.36, 1.98, 0.06)],
	"booth_table": [Vector3(-0.56, 0.0, -0.285), Vector3(0.56, 1.06, 0.285)],
	"booth_chair": [Vector3(-0.235, 0.0, -0.24), Vector3(0.235, 1.03, 0.235)],
	"box_tray": [Vector3(-0.17, 0.0, -0.25), Vector3(0.17, 0.21, 0.25)],
	"day_grille": [Vector3(-0.1, 0.0, -0.16), Vector3(0.1, 2.3, 0.16)],
	"guard_lectern": [Vector3(-0.26, 0.0, -0.21), Vector3(0.26, 1.2, 0.23)],
	"box_bank": [Vector3(-0.5, 0.0, -0.225), Vector3(0.5, 2.1, 0.245)],
	"box_bank_low": [Vector3(-0.5, 0.0, -0.225), Vector3(0.5, 1.4, 0.245)],
}
## The art bar's guide for one piece; a flat sheet of two triangles is the stair base's top.
const GUIDE_DEFAULT := 1500
const FLAT := ["stair_base_top"]
## The kinds painted from the cellar and mine's sheet.
const MINE_KINDS := ["vault_soffit", "vault_soffit_spalled", "vault_soffit_plate", "vault_girder", "vault_corbel", "breach_shaft", "breach_rim_top",
	"hoist_panel", "hoist_post", "crate_step"]


func _level(seed_value: int) -> HighStreetLevel:
	var h: Node = HeistScript.new()
	h.layout_seed = seed_value
	add_child_autofree(h)
	h.players_root = Node3D.new()
	add_child_autofree(h.players_root)
	h._swap_level("high_street")
	return h.level


func _has_kit() -> bool:
	return HSArtProps.available() and HSArtProps.has("hall_column") and HSCellarArt.available()


func _collider_size(body: Node) -> Vector3:
	for c in body.get_children():
		if c is CollisionShape3D and (c as CollisionShape3D).shape is BoxShape3D:
			return ((c as CollisionShape3D).shape as BoxShape3D).size
	return Vector3.ZERO


func _named(parent: Node, prefix: String) -> Array[Node]:
	var out: Array[Node] = []
	for c in parent.get_children():
		if str(c.name).lstrip("@").begins_with(prefix):
			out.append(c)
	return out


func test_the_kinds_stay_inside_their_boxes() -> void:
	if not _has_kit():
		pass_test("no kit in this checkout (LFS): the stand-ins stay")
		return
	var total := 0
	for kind: String in BOXES:
		assert_true(HSArtProps.has(kind), "%s is in the kit" % kind)
		if not HSArtProps.has(kind):
			continue
		var lo: Vector3 = BOXES[kind][0] - Vector3.ONE * 0.002
		var hi: Vector3 = BOXES[kind][1] + Vector3.ONE * 0.002
		var outside := 0
		for key: String in HSArtProps._kit[kind]:
			var keys: Array = [HSCellarArt.PAINT] if kind in MINE_KINDS else [HSArtProps.PAINT, HSArtProps.LAMP]
			assert_true(key in keys, "%s: key %s" % [kind, key])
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
		total += tris
		assert_between(tris, 2 if kind in FLAT else 80, GUIDE_DEFAULT, "%s: %d triangles" % [kind, tris])
	assert_lt(total, 24000, "the file stays under the props files' guide: %d triangles" % total)


func test_the_hall_wears_its_columns_base_and_fascia() -> void:
	if not _has_kit():
		pass_test("no kit in this checkout (LFS)")
		return
	for seed_value: int in [0, 1]:
		var lvl := _level(seed_value)
		var columns := _named(lvl, "HallColumn")
		assert_eq(columns.size(), HSHall.COLUMNS.size(), "seed %d: a look per column" % seed_value)
		for c in columns:
			var mi := c as MeshInstance3D
			assert_true(mi.mesh is ArrayMesh, "seed %d: a column wears the kit's pillar" % seed_value)
			var box := mi.transform * mi.mesh.get_aabb()
			assert_almost_eq(box.position.y, 0.0, 0.01, "seed %d: a column stands on the floor" % seed_value)
			assert_almost_eq(box.end.y, Level.WALL_H, 0.01, "seed %d: a column reaches the ceiling" % seed_value)
		var solids := _named(lvl._nav, "HallColumnSolid")
		assert_eq(solids.size(), HSHall.COLUMNS.size(), "seed %d: the columns keep their colliders" % seed_value)
		for s in solids:
			assert_almost_eq(_collider_size(s), Vector3(HSHall.COLUMN_W, Level.WALL_H, HSHall.COLUMN_W), Vector3.ONE * 0.001, "seed %d: a column's collider" % seed_value)
		# The stair's base: the kit's panels on the same node, inside the wedge its collider fills (a knob proud of its back).
		var base := lvl.get_node_or_null("HallStairBase") as MeshInstance3D
		assert_not_null(base, "seed %d: the stair's base" % seed_value)
		assert_true(base.mesh is ArrayMesh and base.mesh.get_surface_count() >= 4, "seed %d: the base is the kit's four panels" % seed_value)
		var wedge := AABB(lvl._m(HSHall.base_points()[0]), Vector3.ZERO)
		for p in HSHall.base_points():
			wedge = wedge.expand(lvl._m(p))
		assert_true(wedge.grow(0.11).encloses(base.mesh.get_aabb()), "seed %d: the base's look stays on its wedge: %s in %s" % [seed_value, base.mesh.get_aabb(), wedge])
		assert_gt(base.mesh.get_aabb().size.y, wedge.size.y - 0.01, "seed %d: the base's look is as tall as its wedge" % seed_value)
		assert_not_null(lvl._nav.get_node_or_null("StairBaseSolid"), "seed %d: the base keeps its collider" % seed_value)
		# The fascia: along every railed edge of the atrium, on the slab's edge, facing the void; none across the stair's top.
		var pieces := HSHallArt.fascia_pieces(lvl)
		assert_gt(pieces.size(), 50, "seed %d: the balcony's edge is dressed all round (%d pieces)" % [seed_value, pieces.size()])
		var kinds := {}
		for piece: Array in pieces:
			kinds[piece[0]] = int(kinds.get(piece[0], 0)) + 1
			var xf: Transform3D = piece[1]
			assert_almost_eq(xf.origin.y, Storey.y(1), 0.001, "seed %d: a piece hangs from the walk's floor" % seed_value)
			if piece[0] == HSHallArt.CORNER:
				continue
			var out := lvl._m(xf.origin + xf.basis.z * 0.5)
			var back := lvl._m(xf.origin - xf.basis.z * 0.5)
			assert_eq(HSRooms.room_at(1, out.x, out.z), "ATR", "seed %d: a piece faces the atrium" % seed_value)
			assert_ne(HSRooms.room_at(1, back.x, back.z), "ATR", "seed %d: a piece hangs on a walk's edge" % seed_value)
			var plan := lvl._m(xf.origin)
			assert_false(absf(plan.x + 19.0) < 0.05 and plan.z > -10.0 and plan.z < -6.0, "seed %d: none across the stair's top" % seed_value)
		assert_gt(int(kinds.get(HSHallArt.COPING, 0)), 10, "seed %d: a coping over the tellers' wall" % seed_value)
		assert_eq(int(kinds.get(HSHallArt.CORNER, 0)), 2, "seed %d: a block at each outside corner of the stair's notch" % seed_value)
		assert_gt(_named(lvl, "HallArt").size(), 0, "seed %d: the fascia is drawn" % seed_value)


func test_the_staff_doors_wear_their_overpanels() -> void:
	if not _has_kit():
		pass_test("no kit in this checkout (LFS)")
		return
	var lvl := _level(0)
	var panels := _named(lvl, "DoorTransom")
	assert_eq(panels.size(), HSDoors.transom_doors().size(), "a panel over each staff door")
	var h := HSDoors.HEAD_BOTTOM - HSLayers.DOOR_H - 2.0 * HSDoors.TRANSOM_GAP
	for p in panels:
		var mi := p as MeshInstance3D
		assert_true(mi.mesh is ArrayMesh, "an overpanel is the kit's, not a white box")
		var box := mi.mesh.get_aabb()
		assert_almost_eq(box.size.y, h, 0.005, "an overpanel fills the strip over the leaves")
		assert_lt(minf(box.size.x, box.size.z), HSDoors.TRANSOM_T + 0.001, "an overpanel is no thicker than its stand-in")
		assert_gt(maxf(box.size.x, box.size.z), 1.5, "an overpanel spans its doorway")


func test_the_cameras_and_the_security_wall() -> void:
	if not _has_kit():
		pass_test("no kit in this checkout (LFS)")
		return
	assert_eq(HSWalls.style(1, "LWL", "SEC"), "staff", "the security room's wall is a staff wall on the light-well's side")
	assert_eq(HSWalls.style(1, "ATR", "MEZ"), "", "any other void's side stays bare")
	for seed_value: int in [0, 1]:
		var lvl := _level(seed_value)
		await wait_frames(2)
		var brackets := _named(lvl, "CamBracket")
		assert_eq(brackets.size(), lvl.cameras.size(), "seed %d: a bracket per camera" % seed_value)
		for cam: Node3D in lvl.cameras:
			var head := cam.get_node_or_null("Head")
			assert_not_null(head.get_node_or_null("Housing"), "seed %d: %s wears its housing" % [seed_value, cam.name])
			for n in cam.get_children() + head.get_children():
				if n is MeshInstance3D and (n as MeshInstance3D).mesh is BoxMesh:
					assert_false((n as MeshInstance3D).visible, "seed %d: %s's white boxes are hidden" % [seed_value, cam.name])
			var plan := lvl._m(cam.position)
			if HSSecurityArt.hangs_from(plan) != Vector3.UP:
				continue
			var found := false
			for b in brackets:
				var mi := b as MeshInstance3D
				if mi.position.distance_to(cam.position) < 0.01:
					found = true
					var top: float = (mi.transform * mi.mesh.get_aabb()).end.y
					assert_almost_eq(top, HSSecurityArt.ceiling_over(plan), 0.005, "seed %d: %s's bracket reaches its ceiling" % [seed_value, cam.name])
			assert_true(found, "seed %d: %s has its bracket" % [seed_value, cam.name])
		assert_eq(int(HSSecurityArt.last_counts.windows), 1, "seed %d: the blind window on the security room's wall" % seed_value)


func test_the_vault_underside_the_hole_and_the_hoist() -> void:
	if not _has_kit():
		pass_test("no kit in this checkout (LFS)")
		return
	# The roof's bays cover the chamber between its walls, short of the footing, round the hole and the pier.
	var bays := HSMineBreachArt.roof_bays()
	var area := 0.0
	var special := 0
	for b: Array in bays:
		var c: Vector2 = b[1]
		var size := Vector2(float(b[2]), float(b[3])) * HSMineBreachArt.BAY
		area += size.x * size.y
		var rect := Rect2(c - size / 2.0, size)
		assert_false(rect.grow(-0.01).intersects(HSMineBreach.BREACH), "no bay across the hole")
		assert_true(HSMineBreachArt.chamber().grow(0.001).encloses(rect), "a bay stays between the chamber's walls")
		if b[0] != HSMineBreachArt.SOFFIT:
			special += 1
			for g in HSMineBreachArt.GIRDERS:
				assert_gt(absf(g - c.x), size.x / 2.0, "a spalled or plated bay is clear of the girders")
	var inside := HSMineBreachArt.chamber()
	var want := inside.size.x * (inside.size.y - HSMineBreachArt.CORBEL_DEPTH) - HSMineBreach.BREACH.get_area() - 1.1 * 2.0
	assert_almost_eq(area, want, 0.01, "the bays cover the roof (the pier and the hole aside)")
	assert_gt(special, 0, "some bays show their bars or the vault's lining")
	for g in HSMineBreachArt.GIRDERS:
		assert_false(g + HSMineBreachArt.GIRDER_HALF > HSMineBreach.BREACH.position.x and g - HSMineBreachArt.GIRDER_HALF < HSMineBreach.BREACH.end.x, "no girder across the hole")
	for seed_value: int in [0, 1]:
		var lvl := _level(seed_value)
		var f := lvl.vault_floor
		assert_not_null(f.get_node("Mesh").get_node_or_null("PlugSoffit"), "seed %d: the plug's underside is a bay of the roof" % seed_value)
		var shown := {}
		for n in f.shown_open:
			var mi := n as MeshInstance3D
			var key := str(n.name).lstrip("@").rstrip("0123456789")
			shown[key] = int(shown.get(key, 0)) + 1
			assert_false(mi.visible, "seed %d: %s is hidden until the floor is through" % [seed_value, n.name])
			if key in ["BreachRim", "BreachShaft", "BreachRubble"]:
				assert_true(mi.mesh is ArrayMesh, "seed %d: %s is the kit's" % [seed_value, n.name])
		assert_eq(int(shown.get("BreachRim", 0)), 1, "seed %d: one rim that fits the hole" % seed_value)
		assert_eq(int(shown.get("BreachShaft", 0)), 1, "seed %d: the hole's broken faces" % seed_value)
		var rim: MeshInstance3D = null
		for n in f.shown_open:
			if str(n.name).lstrip("@").begins_with("BreachRim"):
				rim = n
		var c := HSMineBreach.BREACH.get_center()
		assert_almost_eq(rim.position, lvl._m(Vector3(c.x, HSMineBreach.B2, c.y)), Vector3.ONE * 0.001, "seed %d: the rim lies round the hole on the vault's floor" % seed_value)
		assert_gt(rim.mesh.get_aabb().size.x, HSMineBreach.BREACH.size.x + 0.3, "seed %d: the rim is wider than the hole" % seed_value)
		# The hoist's controls: the kit's panel on each obstacle, its collider as it was; the post's collider kept.
		for i in HSMineBreach.PANEL_AT.size():
			var body := lvl.obstacles.get("%s_%d" % [HSMineBreach.HOIST_ID, i]) as Node3D
			assert_not_null(body, "seed %d: hoist panel %d" % [seed_value, i])
			assert_almost_eq(_collider_size(body), Vector3(0.1, 0.5, 0.6), Vector3.ONE * 0.001, "seed %d: panel %d keeps its collider" % [seed_value, i])
			var mi := body.get_node_or_null("Mesh") as MeshInstance3D
			assert_true(mi != null and mi.mesh is ArrayMesh, "seed %d: panel %d wears the kit's" % [seed_value, i])
			var look := mi.mesh.get_aabb()
			assert_almost_eq(look.size.z, 0.6, 0.01, "seed %d: panel %d is as wide as its stand-in" % [seed_value, i])
			assert_lt(look.size.x, 0.2, "seed %d: panel %d lies flat on its wall or post" % [seed_value, i])
		var post := lvl._nav.get_node_or_null("CoalHoistPost")
		assert_almost_eq(_collider_size(post), Vector3(0.12, 0.86, 0.12), Vector3.ONE * 0.001, "seed %d: the post keeps its collider" % seed_value)
		assert_almost_eq(_collider_size(lvl._nav.get_node_or_null("CratePlatformStep")), Vector3(0.8, 0.3, 1.0), Vector3.ONE * 0.001, "seed %d: the step keeps its collider" % seed_value)


func test_the_deposit_hall_wears_the_kit() -> void:
	if not _has_kit():
		pass_test("no kit in this checkout (LFS)")
		return
	var count := {}
	for p: Array in HSDepositArt.pieces():
		count[p[0]] = int(count.get(p[0], 0)) + 1
		assert_true(HSArtProps.has(p[0]), "%s is in the kit" % p[0])
	assert_eq(int(count.get("dep_pillar", 0)), HSDepositHall.PILLARS.size(), "a pillar each")
	assert_eq(int(count.get("queue_rail", 0)), HSDepositHall.RAILS.size(), "a rail each side of the queue")
	assert_eq(int(count.get("booth_partition", 0)), 3, "three partitions")
	assert_eq(int(count.get("booth_header", 0)), 1, "one header")
	for kind: String in ["booth_curtain", "booth_table", "booth_chair"]:
		assert_eq(int(count.get(kind, 0)), 3, "a %s per booth" % kind)
	assert_eq(int(count.get("box_tray", 0)), 1, "a box out in booth 2")
	assert_eq(int(count.get("day_grille", 0)), 2, "the gate folded on both jambs")
	assert_eq(int(count.get("guard_lectern", 0)), 1, "the guard's lectern")
	assert_eq(int(count.get("wall_bench", 0)), 2, "two wall benches")
	assert_gt(int(count.get("box_bank", 0)), 30, "the strongroom's walls of boxes")
	assert_eq(int(count.get("box_bank_low", 0)), 8, "the island's two sides")
	# Every piece stands inside the box of the plan row it replaces (its group's solid), give or take a moulding.
	var plan := HSDepositHall.plan()
	for p: Array in HSDepositArt.pieces():
		var xf: Transform3D = p[1]
		var inside := false
		for row: Dictionary in plan:
			if (row.box as AABB).grow(0.12).has_point(xf.origin + Vector3(0, 0.05, 0)):
				inside = true
		assert_true(inside, "%s at %s stands where the plan has a piece" % [p[0], xf.origin])
	# What is covered is not drawn twice; the rugs, the rods and the island's top stay.
	var covered := 0
	for row: Dictionary in plan:
		if HSDepositArt.covers(row):
			covered += 1
			assert_ne(String(row.mat), "", "%s: only a drawn box is covered" % row.name)
		elif String(row.name).begins_with("Rug") or row.name in ["BoothCurtainRod", "IslandTop", "GuardPointInlay"]:
			assert_ne(String(row.mat), "", "%s stays drawn" % row.name)
	assert_gt(covered, 500, "the greyboxes the kit replaces (%d rows)" % covered)
	for seed_value: int in [0, 1]:
		var lvl := _level(seed_value)
		var solids := 0
		for row: Dictionary in plan:
			if row.solid:
				solids += 1
		assert_eq(lvl._nav.get_node("DepositHallSolids").get_child_count(), solids, "seed %d: every collider as planned" % seed_value)
		assert_eq(int(lvl.deposit_hall.kit.pieces), HSDepositArt.pieces().size(), "seed %d: every piece laid" % seed_value)
		for code in HSDepositArt.CEILED:
			var panels := _named(lvl, "%sHallCeiling" % code)
			assert_gt(panels.size(), 0, "seed %d: %s has its plaster ceiling" % [seed_value, code])
			for panel in panels:
				var mi := panel as MeshInstance3D
				assert_almost_eq(mi.position.y + (mi.mesh as BoxMesh).size.y / 2.0, -0.5, 0.001, "seed %d: %s's ceiling hangs on the ground's underside" % [seed_value, code])
		# The bust no longer stands before the staff door's notice.
		var notice := lvl.get_node_or_null("Wayfind_deposit_staff") as WorldSign
		assert_not_null(notice, "seed %d: the staff door's notice" % seed_value)
		for row: Dictionary in plan:
			if row.name == "Bust" and notice != null:
				var at := lvl._m((row.box as AABB).get_center())
				var gap := Vector2(at.x - notice.position.x, at.z - notice.position.z).length()
				assert_gt(gap, notice.size().x / 2.0 + 1.0, "seed %d: the bust stands clear of the notice (%.1f m)" % [seed_value, gap])
