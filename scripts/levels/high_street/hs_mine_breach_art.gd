class_name HSMineBreachArt
extends RefCounted
## The mine under the vault (#830) in the cellar kit's art (hs_cellar_mine.glb, the
## kinds made for the chamber): drawn by HSCellarArt.build after HSMineBreach has
## built its stand-ins, and only where a kind's look can follow its stand-in.
##
## Fixed pieces are fitted onto their box (the kind's bounds mapped onto the box's,
## so the art fills exactly the space the clipping check holds the box to) and the
## box's mesh goes; its body and collider stay: the crate platform, the bank's pier
## and footing, the chamber's rail, the coal trails and the coal heap. Pieces that
## show or hide with the hole get a mesh of their own in their stand-in's place, so
## they still show and hide with it: the drill's mark under the plug, the rope
## ladder and the rubble on the crates.
##
## Round 9 (#856; hs_public_props_6.glb, painted from the same sheet) finishes it:
## - the chamber's roof reads as the vault's underside: board-marked concrete bays
##   hung under the slab (cut round the hole and the pier; a spalled bay with its
##   bars showing, a bay with a plate of the vault's lining), riveted girders
##   across it and the vault's footing stepping out of the south wall under them;
##   the plug's underside is a bay of the same;
## - the hole, once through: its four broken faces (screed, the lining's torn
##   edge, a metre of concrete, cut bars), and a rim of heaved floor that fits
##   its 1.6 m, in the stand-in rim's place; the lump on the chamber's floor is
##   the kit's rubble;
## - the crate to step up by, and the coal hoist's two controls and the yard
##   one's post (HSMineBreach's blue panels).
## Visual only: no collider, name or navmesh change.

## Fixed stand-ins drawn from the kit: [node name (or prefix, under the navmesh's parse or the level), kind].
const FITTED := [["CratePlatform", "crate_platform"], ["CratePlatformStep", "crate_step"], ["BankPier", "bank_pier"], ["BankFooting", "bank_footing"],
	["ChamberRail", "mine_track"], ["CoalTrail", "coal_trail"], ["CoalHeapChamber", "coal_heap"]]
## The chamber's rail: its two stand-in rails a track piece spans (the kit's track is a pair of rails on sleepers).
const RAIL_GAUGE := 0.7


## The roof (#856). A bay is modelled 2 m square; the girders run north-south at these x (clear of the hole,
## the pier and the lamps), from the footing on the south wall to the north wall's face.
const SOFFIT := "vault_soffit"
const SOFFIT_SPALLED := "vault_soffit_spalled"
const SOFFIT_PLATE := "vault_soffit_plate"
const GIRDER := "vault_girder"
const CORBEL := "vault_corbel"
const BAY := 2.0
const GIRDERS: Array[float] = [-13.2, -8.9, -5.2, -2.2]
const GIRDER_LEN := 6.0
const GIRDER_HALF := 0.2
## The footing stands this far out of the south wall; the girders hang this far under the slab (under the bays' face).
const CORBEL_DEPTH := 0.43
const GIRDER_DROP := 0.012
## The plug's underside: a bay squeezed this thin, so the drill's mark still shows under it.
const PLUG_BAY_THIN := 0.5
## The hole's art and the hoist's.
const SHAFT := "breach_shaft"
const RIM := "breach_rim_top"
const HOIST_PANEL := "hoist_panel"
const HOIST_POST := "hoist_post"


## Draws the chamber's pieces. `counts` is HSCellarArt's.
static func build(lvl: HighStreetLevel, counts: Dictionary) -> void:
	_fixed(lvl, counts)
	_roof(lvl, counts)
	_hoist(lvl, counts)
	if lvl.vault_floor != null:
		_shown(lvl, lvl.vault_floor, counts)


## The chamber's clear plan between its walls' faces.
static func chamber() -> Rect2:
	var room: Rect2 = (HSRooms.room("UVL").rects as Array)[0]
	return room.grow(-Level.WALL_T / 2.0 - (HSMineshaft.DEPTH.thin if HSMineshaft.on() else 0.0))  # (#863: inside the rock's lining)


## The roof's bays: [kind, centre (plan x/z), scale x, scale z], cut round the hole and the pier and short of the
## footing; a bay a girder crosses is plain, of the rest every third is spalled or plated. Pure.
static func roof_bays() -> Array:
	var inside := chamber()
	inside.size.y -= CORBEL_DEPTH  # the footing on the south (smaller z) wall
	inside.position.y += CORBEL_DEPTH
	var holes: Array[Rect2] = [HSMineBreach.BREACH]
	for p: Array in HSMineBreach.PIECES:
		if p[0] == "BankPier":
			holes.append(Rect2(p[1].x - p[2].x / 2.0, p[1].z - p[2].z / 2.0, p[2].x, p[2].z))
	var out: Array = []
	var free := 0
	for part in Level.cut_rects(inside, holes):
		var nx := maxi(1, roundi(part.size.x / BAY))
		var nz := maxi(1, roundi(part.size.y / BAY))
		var w := part.size.x / nx
		var d := part.size.y / nz
		for i in nx:
			for j in nz:
				var c := Vector2(part.position.x + (i + 0.5) * w, part.position.y + (j + 0.5) * d)
				var kind := SOFFIT
				var crossed := false
				for g in GIRDERS:
					crossed = crossed or absf(g - c.x) < w / 2.0 + GIRDER_HALF
				if not crossed and w > BAY * 0.7 and d > BAY * 0.7:
					free += 1
					if free % 3 == 1:
						kind = SOFFIT_SPALLED if free % 2 == 1 else SOFFIT_PLATE
				out.append([kind, c, w / BAY, d / BAY])
	return out


## The vault's underside over the chamber: the bays, the girders, the footing.
static func _roof(lvl: Level, counts: Dictionary) -> void:
	if not (HSCellarArt.has(SOFFIT) and HSCellarArt.has(SOFFIT_SPALLED) and HSCellarArt.has(SOFFIT_PLATE)):
		return
	var y := HSMineBreach.UNDERSIDE_Y
	var area := HSCellarArt._area(Vector3(0, y - 0.1, 0))
	for b: Array in roof_bays():
		var c: Vector2 = b[1]
		HSCellarArt._put(area, lvl, b[0], Vector3(c.x, y, c.y), 0.0, Vector3(b[2], 1, b[3]), counts)
	var inside := chamber()
	if HSCellarArt.has(GIRDER):
		var z0 := inside.position.y + CORBEL_DEPTH
		var z1 := inside.end.y
		for x in GIRDERS:
			HSCellarArt._put(area, lvl, GIRDER, Vector3(x, y - GIRDER_DROP, (z0 + z1) / 2.0), 0.0, Vector3(1, 1, (z1 - z0) / GIRDER_LEN), counts)
	if HSCellarArt.has(CORBEL):
		var n := roundi(inside.size.x)
		var w := inside.size.x / n
		for i in n:
			HSCellarArt._put(area, lvl, CORBEL, Vector3(inside.position.x + (i + 0.5) * w, y, inside.position.y), 0.0, Vector3(w, 1, 1), counts)


## The coal hoist's two controls (HSMineBreach's blue panels: their look only) and the yard one's post.
static func _hoist(lvl: Level, counts: Dictionary) -> void:
	if HSCellarArt.has(HOIST_PANEL):
		for i in HSMineBreach.PANEL_AT.size():
			var body := lvl.obstacles.get("%s_%d" % [HSMineBreach.HOIST_ID, i]) as Node3D
			# Its face to the west (plan): into the workings off the bank's wall, into the yard off its post.
			if body != null and HSArtProps.dress(body, HOIST_PANEL, Basis(Vector3.UP, PI / 2.0 if lvl.mirrored else -PI / 2.0), lvl.mirrored) != null:
				counts.swapped += 1
	var post := lvl._nav.get_node_or_null("CoalHoistPost")
	if post != null and HSCellarArt.has(HOIST_POST):
		# In the yard, on the ground storey: on its own body's mesh, not in the cellar's batches.
		var h := HSCellarArt._collider(post).y
		for c in post.get_children():
			var mi := c as MeshInstance3D
			if mi != null and mi.mesh is BoxMesh:
				mi.mesh = HSArtProps.mesh_of(HOIST_POST, Transform3D(Basis.IDENTITY, Vector3(0, -h / 2.0, 0)), lvl.mirrored)
				mi.material_override = null
				mi.set_meta("no_batch", true)
				if HSArtProps.audit != null:
					(HSArtProps.audit as Array).append({"kind": HOIST_POST, "node": mi})
				counts.swapped += 1


static func _fixed(lvl: Level, counts: Dictionary) -> void:
	for p: Array in HSMineBreach.pieces():
		var kind := _kind_of(str(p[0]))
		if kind == "" or not HSCellarArt.has(kind):
			continue
		if str(p[0]) == "BankFooting" and HSMineshaft.has(HSMineshaft.FOOTING):
			continue  # #870: the mineshaft's kit draws the footing on this box (HSMineshaft.dress); its body is stripped below
		var centre: Vector3 = p[1]
		var size: Vector3 = p[2]
		if kind == "mine_track":
			if not str(p[0]).ends_with("A"):
				continue  # one track over each A/B pair, laid from the A rail's row
			centre.z += RAIL_GAUGE / 2.0
			size = Vector3(size.x, 0.25, 1.0)
			centre.y = Storey.y(-3) + size.y / 2.0
		var along_x := size.x > size.z and kind in ["mine_track", "coal_trail"]  # both modelled along z
		fit(lvl, HSCellarArt._area(centre), kind, centre, size, 90.0 if along_x else 0.0, counts)
	for prefix: String in ["CratePlatform", "CratePlatformStep", "BankPier", "BankFooting", "CoalHeapChamber"]:
		var body := lvl._nav.get_node_or_null(prefix)
		if body != null and HSCellarArt.has(_kind_of(prefix)):
			HSCellarArt._strip_body(body)
			counts.swapped += 1
	for prefix: String in ["ChamberRail", "CoalTrail"]:
		if HSCellarArt.has(_kind_of(prefix)):
			for n in HSCellarArt._named(lvl, prefix):
				HSCellarArt._free(n)
				counts.swapped += 1


## The kind a stand-in is drawn as ("" if none). Pure.
static func _kind_of(node: String) -> String:
	for f: Array in FITTED:
		if node == f[0] or (node.begins_with(f[0]) and f[0] in ["ChamberRail", "CoalTrail"]):
			return f[1]
	return ""


## Draws `kind` filling the box (centre, size; plan) turned `yaw` (0 or 90): the kind's bounds mapped onto
## the box's, its base on the box's floor. A flat box (a mark on the floor) keeps the kind's own height.
static func fit(lvl: Level, area: String, kind: String, centre: Vector3, size: Vector3, yaw: float, counts: Dictionary) -> void:
	var b := bounds(kind)
	var want := Vector3(size.z, size.y, size.x) if absf(yaw) > 45.0 else size  # in the kind's own axes
	var s := Vector3(want.x / b.size.x, want.y / b.size.y if size.y >= 0.05 else 1.0, want.z / b.size.z)
	var mid := Basis(Vector3.UP, deg_to_rad(yaw)) * Vector3(b.get_center().x * s.x, 0, b.get_center().z * s.z)
	var foot := Vector3(centre.x - mid.x, centre.y - size.y / 2.0 - (b.position.y * s.y if size.y >= 0.05 else 0.0), centre.z - mid.z)
	HSCellarArt._put(area, lvl, kind, foot, yaw, s, counts)


## A kind's bounds as modelled (pivot space).
static func bounds(kind: String) -> AABB:
	var m := HSArtProps.mesh_of(kind)
	return m.get_aabb() if m != null else AABB()


## The hole's pieces: own meshes in their stand-ins' places, shown and hidden with the plug as theirs were.
static func _shown(lvl: Level, f: HSVaultFloor, counts: Dictionary) -> void:
	var c := HSMineBreach.BREACH.get_center()
	# The drill's mark: the kit's (painted on its top) turned face down onto the plug's underside.
	if HSCellarArt.has("drill_target"):
		var mesh := f.get_node("Mesh") as Node3D
		var marks := HSCellarArt._named(mesh, "DrillTarget")
		if not marks.is_empty():
			var at := (marks[0] as Node3D).position
			for m in marks:
				HSCellarArt._free(m)
			var mark := MeshInstance3D.new()
			mark.name = "DrillTarget"
			mark.mesh = HSArtProps.mesh_of("drill_target", Transform3D(Basis(Vector3.RIGHT, PI), Vector3.ZERO), lvl.mirrored)
			mark.position = at
			mark.set_meta("no_batch", true)
			mesh.add_child(mark)
			counts.swapped += 1
	# The rope ladder: hooked over the hole's north rim, down to the crates.
	if HSCellarArt.has("rope_ladder"):
		var b := bounds("rope_ladder")
		var drop := HSMineBreach.B2 - (HSMineBreach.B3 + HSMineBreach.PLATFORM_H)
		var line := HSMineBreach.LADDER.position.y + 0.06
		_replace(lvl, f, "RopeLadder", "rope_ladder", Vector3(HSMineBreach.LADDER.get_center().x, HSMineBreach.B2, line),
			Vector3(1, drop / b.size.y, 1), counts)
	# The rubble that fell on the crates (the one on the chamber's floor stays a lump).
	if HSCellarArt.has("breach_rubble"):
		var top := HSMineBreach.B3 + HSMineBreach.PLATFORM_H
		var rubble: Array[MeshInstance3D] = []
		for n in f.shown_open:
			if str(n.name).lstrip("@").begins_with("BreachRubble") and lvl._m((n as Node3D).position).y > top:
				rubble.append(n as MeshInstance3D)
		for n in rubble:
			f.shown_open.erase(n)
			HSCellarArt._free(n)
		if not rubble.is_empty():
			_add_shown(lvl, f, "BreachRubble", "breach_rubble", Vector3(c.x, top + 0.035, c.y), Vector3.ONE, counts)  # its base dips 3.4 cm under its pivot
		# The lump on the chamber's floor: the same rubble fitted to its stand-in.
		var b := bounds("breach_rubble")
		for r: Array in HSMineBreach.rubble_boxes():
			var at: Vector3 = r[0]
			var size: Vector3 = r[1]
			if at.y > top:
				continue
			var lumps: Array[Node3D] = []
			for n in f.shown_open:
				if str(n.name).lstrip("@").begins_with("BreachRubble") and (n as MeshInstance3D) != null and (n as MeshInstance3D).mesh is BoxMesh:
					lumps.append(n)
			for n in lumps:
				f.shown_open.erase(n)
				HSCellarArt._free(n)
			var s := Vector3(size.x / b.size.x, size.y / b.size.y, size.z / b.size.z)
			_add_shown(lvl, f, "BreachRubble", "breach_rubble",
				Vector3(at.x - b.get_center().x * s.x, at.y - size.y / 2.0 - b.position.y * s.y, at.z - b.get_center().z * s.z), s, counts)
	# The hole itself (#856): its broken faces through the metre of floor, and the rim of heaved floor round it.
	if HSCellarArt.has(SHAFT):
		_add_shown(lvl, f, "BreachShaft", SHAFT, Vector3(c.x, HSMineBreach.B2, c.y), Vector3.ONE, counts)
	if HSCellarArt.has(RIM):
		_replace(lvl, f, "BreachRim", RIM, Vector3(c.x, HSMineBreach.B2, c.y), Vector3.ONE, counts)
	# The plug's underside: a bay of the roof's concrete, the drill's mark on it (hides with the plug).
	if HSCellarArt.has(SOFFIT):
		var mesh := f.get_node("Mesh") as Node3D
		var drop: float = (HSMineBreach.B2 - HSMineBreach.UNDERSIDE_Y) / 2.0
		var bay := MeshInstance3D.new()
		bay.name = "PlugSoffit"
		bay.mesh = HSArtProps.mesh_of(SOFFIT, Transform3D(Basis.from_scale(Vector3(HSMineBreach.BREACH.size.x / BAY, PLUG_BAY_THIN, HSMineBreach.BREACH.size.y / BAY)), Vector3.ZERO), lvl.mirrored)
		bay.position = Vector3(0, -drop, 0)
		bay.set_meta("no_batch", true)
		mesh.add_child(bay)
		counts.placed += 1


## Swaps every shown box named `prefix` for one mesh of `kind` at plan point `at`.
static func _replace(lvl: Level, f: HSVaultFloor, prefix: String, kind: String, at: Vector3, scale: Vector3, counts: Dictionary) -> void:
	var gone: Array[Node3D] = []
	for n in f.shown_open:
		if str(n.name).lstrip("@").begins_with(prefix) and (n as MeshInstance3D) != null and (n as MeshInstance3D).mesh is BoxMesh:
			gone.append(n)
	if gone.is_empty():
		return
	for n in gone:
		f.shown_open.erase(n)
		HSCellarArt._free(n)
	_add_shown(lvl, f, prefix, kind, at, scale, counts)


static func _add_shown(lvl: Level, f: HSVaultFloor, n: String, kind: String, at: Vector3, scale: Vector3, counts: Dictionary) -> void:
	var mi := MeshInstance3D.new()
	mi.name = n
	mi.mesh = HSArtProps.mesh_of(kind, Transform3D(Basis.from_scale(scale), Vector3.ZERO), lvl.mirrored)
	mi.position = lvl._m(at)
	mi.set_meta("no_batch", true)
	mi.visible = f.open
	lvl.add_child(mi, true)
	f.shown_open.append(mi)
	counts.swapped += 1
