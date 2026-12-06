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
## Left as greybox: `vault_underside` (the slab is cut into four round the hole; the
## kit's is a 2 m tile) and `breach_rim` (the kit's ring is 1.25 m across, the hole
## 1.6 m). Visual only: no collider, name or navmesh change.

## Fixed stand-ins drawn from the kit: [node name (or prefix, under the navmesh's parse or the level), kind].
const FITTED := [["CratePlatform", "crate_platform"], ["BankPier", "bank_pier"], ["BankFooting", "bank_footing"],
	["ChamberRail", "mine_track"], ["CoalTrail", "coal_trail"], ["CoalHeapChamber", "coal_heap"]]
## The chamber's rail: its two stand-in rails a track piece spans (the kit's track is a pair of rails on sleepers).
const RAIL_GAUGE := 0.7


## Draws the chamber's pieces. `counts` is HSCellarArt's.
static func build(lvl: HighStreetLevel, counts: Dictionary) -> void:
	_fixed(lvl, counts)
	if lvl.vault_floor != null:
		_shown(lvl, lvl.vault_floor, counts)


static func _fixed(lvl: Level, counts: Dictionary) -> void:
	for p: Array in HSMineBreach.pieces():
		var kind := _kind_of(str(p[0]))
		if kind == "" or not HSCellarArt.has(kind):
			continue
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
	for prefix: String in ["CratePlatform", "BankPier", "BankFooting", "CoalHeapChamber"]:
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
