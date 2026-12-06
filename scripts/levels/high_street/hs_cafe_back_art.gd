class_name HSCafeBackArt
extends RefCounted
## The café's back at the art bar: the working kitchen, the walk-in freezer and
## the bin yard that HSCafeBack builds as greybox boxes (#823) get their models
## (tools/blender/build_hs_cafe_back.py -> hs_cafe_back.glb, read by HSArtProps
## on the café back's own swatch sheet, hs_cafe_back_paint.png).
##
## Visual only: every collider, the navmesh, every id and every behaviour is as
## HSCafeBack left it.
## - A greybox piece named in ART is drawn by its kind instead: a solid piece
##   keeps its body and loses only its box mesh (the bin yard's boxes stay as
##   one shadow caster under the sun); a visual one goes. A room's pieces are
##   one mesh a material (the sheet, the lit lamps, the strip curtain's PVC).
## - EXTRAS adds what had no box: the wall shelf over the sinks, the walls'
##   board, clock and aprons, the back door pinned open, the freezer's strip
##   curtain and the hatch's rim, the yard's drain, and what fills the floor
##   along the walls (a trolley, the cleaner's corner, sacks; bags, pallets
##   and crates in the yard: no collider, each tucked beside a solid piece);
##   the freezer's walls are lined with insulated panels (panel_runs) and the
##   yard's wall is HSYardArt's fence.
## - The hatch's leaf and the boxes of peas are bodies that move: their own
##   mesh is swapped (HSArtProps.dress; crate_mesh for HSCafeCrate), so what
##   lifts or carries the box lifts or carries this.
## Without the file (a checkout without LFS) everything stays greybox.

const KIT := "res://assets/models/high_street/hs_cafe_back.glb"
const SHEET := "hs_cafe_back_paint"
const ORM := "hs_cafe_back_paint_orm"
## The kit's mesh keys beside HSArtProps.LAMP: the café back's sheet, and see-through PVC.
const CAFE := "cafe"
const CLEAR := "clear"
## How much of the sheet's painted value the material keeps (as HSArtProps.VALUE).
const VALUE := 0.74
const PVC := Color(0.62, 0.82, 0.95, 0.17)

## Greybox piece -> the kind drawn in its place ("" = part of another piece's kind: just not drawn).
const ART := {
	"KitchenRange": "kitchen_range", "KitchenHobTop": "", "KitchenFryer": "kitchen_fryer", "KitchenLineCounter": "kitchen_line_counter",
	"ExtractorHood": "extractor_hood", "PrepIsland": "prep_island", "PansRack": "pans_rack", "PanHanging1": "", "PanHanging2": "", "PanHanging3": "",
	"SinkRun": "sink_run", "SinkBasin1": "", "SinkBasin2": "", "KitchenFridge": "kitchen_fridge", "ServingPass": "serving_pass", "PassHeatLamp": "",
	"KitchenSwingDoor": "kitchen_swing_door", "DryStoreShelving": "dry_store_shelving", "EmptyCrates": "empty_crates",
	"FreezerShelvingEast": "freezer_shelving_east", "FreezerShelvingWest": "freezer_shelving_west", "FreezerDoor": "freezer_door",
	"FreezerFrostNorth": "freezer_frost_north", "FreezerFrostFloor": "freezer_frost_floor", "FreezerLamp": "freezer_lamp",
	"WheelieBin1": "wheelie_bin", "WheelieBin2": "wheelie_bin_full", "WheelieBin3": "wheelie_bin_grey", "GreaseDrum": "grease_drum",
	"BinYardCrates": "bin_yard_crates",
}
## What had no box: [kind, room, plan (x, z)].
const EXTRAS := [
	["kitchen_wall_shelf", "CAK", Vector2(-22.45, -19.5)],  # over the sink run, at its centre
	["kitchen_wall_board", "CAK", Vector2(-31.85, -15.7)],  # on the west wall's face, between the fryer and the pass
	["kitchen_wall_clock", "CAK", Vector2(-22.15, -17.0)],  # on the east wall's face, between the fridge and the sinks
	["kitchen_aprons", "CAK", Vector2(-23.9, -14.15)],  # on the café wall's face, east of the swing door
	# filling the floor along the walls, out of every walkway (no collider: tucked between or beside solid pieces)
	["kitchen_trolley", "CAK", Vector2(-22.45, -17.05)],  # against the east wall, between the fridge and the sinks
	["kitchen_mop_corner", "CAK", Vector2(-31.57, -22.2)],  # against the west wall, between the line counter and the dry store
	["kitchen_sacks", "CAK", Vector2(-25.45, -23.6)],  # against the freezer's wall in the back passage
	["bin_yard_bags", "BIN", Vector2(-22.57, -26.85)],  # against the bank's wall, in the corner north of the grease drum
	["bin_yard_pallets", "BIN", Vector2(-24.4, -26.68)],  # leaning on the freezer's back wall
	["bin_yard_stack", "BIN", Vector2(-31.6, -30.6)],  # by the fence
	["kitchen_back_door", "BIN", Vector2(-27.45, -26.27)],  # open flat on the yard's side of the wall, hinged at the doorway (x -28.2)
	["freezer_strip_curtain", "FRZ", Vector2(-24.0, -22.0)],  # in the freezer's doorway
	["freezer_hatch_rim", "FRZ", Vector2(-23.5, -25.2)],  # round the hatch's hole
	["bin_yard_drain", "BIN", Vector2(-27.0, -30.6)],
]
const HATCH := "freezer_hatch"
const PANEL := "freezer_panel"
const FENCE_BOX := "BinYardFence"
## The freezer's doorway on its south wall (HSRooms' CAK-FRZ door): its centre x and its width.
const FREEZER_DOOR := Vector2(-24.0, 1.2)
## A panel is about this long (m); a run is cut into whole panels.
const PANEL_LEN := 0.95
## The kitchen's light with the art in: warmer than the greybox's.
const KITCHEN_GLOW := Color(1.0, 0.86, 0.66)

## The last build's counts (tests, the level's log).
static var last_counts := {}
## Tests: leave the greybox as HSCafeBack made it.
static var greybox_only := false
static var _materials_made := false


static func available() -> bool:
	return not greybox_only and ResourceLoader.exists(KIT) and ResourceLoader.exists(HSArtProps.TEXTURES + SHEET + ".png")


## Whether `kind` is drawn from the kit.
static func has(kind: String) -> bool:
	return available() and HSArtProps.has(kind)


## The room a greybox table's pieces stand in.
static func _groups() -> Array:
	return [[HSCafeBack.KITCHEN, "CAK"], [HSCafeBack.FREEZER, "FRZ"], [HSCafeBack.BIN_YARD, "BIN"]]


## Dresses the café's back on `lvl`, after HSCafeBack.build (`built`: what it returned). Returns the counts.
static func build(lvl: Level, built: Dictionary) -> Dictionary:
	var counts := {"pieces": 0, "extras": 0, "panels": 0, "meshes": 0, "triangles": 0, "hatch": false}
	last_counts = counts
	if not available():
		return counts
	materials()
	var k := Storey.of(0.0)
	var casters: Array[MeshInstance3D] = []
	for group: Array in _groups():
		var area := "%d:%s" % [k, group[1]]
		for p: Array in group[0]:
			var piece := String(p[0])
			if not ART.has(piece):
				continue
			var kind := String(ART[piece])
			if kind != "" and not HSArtProps.has(kind):
				continue
			var box := _box_mesh(lvl, piece, p[4])
			if box == null:
				continue
			if group[1] == "BIN" and p[4]:
				casters.append(box)  # under the sun: it still throws its shadow
			else:
				box.free()
			if kind != "":
				HSArtProps.place(area, kind, Transform3D(Basis.IDENTITY, lvl._m(Vector3(p[1].x, 0.0, p[1].z))), lvl.mirrored)
				counts.pieces += 1
	for e: Array in EXTRAS:
		if HSArtProps.has(e[0]):
			HSArtProps.place("%d:%s" % [k, e[1]], e[0], Transform3D(Basis.IDENTITY, lvl._m(Vector3(e[2].x, 0.0, e[2].y))), lvl.mirrored)
			counts.extras += 1
	if HSArtProps.has(PANEL):
		for run: Array in panel_runs():
			_panels(lvl, "%d:FRZ" % k, run)
			counts.panels += panels_in(run)
	_fence(lvl, "%d:BIN" % k, casters)
	_merge_casters(lvl, casters)
	for mi in HSArtProps.emit(lvl):
		mi.name = "CafeBackArt"  # i18n-ignore (a node name)
		mi.set_meta("no_batch", true)
		counts.meshes += 1
		counts.triangles += (mi.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() / 3
	var warm := lvl.find_child("KitchenLight", true, false) as OmniLight3D  # i18n-ignore (a node name)
	if warm != null:
		warm.light_color = KITCHEN_GLOW  # tungsten over the range, against the freezer's cold blue next door
	var hatch: Node3D = built.get("hatch")
	if hatch != null and HSArtProps.has(HATCH):
		counts.hatch = HSArtProps.dress(hatch, HATCH, Basis.IDENTITY, lvl.mirrored) != null
	return counts


## The mesh for a movable (HSCafeCrate) of `kind`, about its body's centre (`size`: its box), or null
## for one the kits don't have (its box stays).
static func crate_mesh(kind: String, size: Vector3) -> ArrayMesh:
	if not has(kind):
		return null
	materials()
	return HSArtProps.mesh_of(kind, Transform3D(Basis.IDENTITY, Vector3(0, -size.y / 2.0, 0)))


## The kit's own materials, handed to HSArtProps under their keys (made once).
static func materials() -> void:
	if _materials_made and HSArtProps._materials.has(CAFE):
		return
	_materials_made = true
	var m := StandardMaterial3D.new()
	m.albedo_texture = HSArtProps._texture(SHEET)
	m.albedo_color = Color(VALUE, VALUE, VALUE)
	var orm := HSArtProps._texture(ORM)
	if orm != null:
		m.roughness = 1.0
		m.roughness_texture = orm
		m.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN
		m.metallic = 1.0
		m.metallic_texture = orm
		m.metallic_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_BLUE
	else:
		m.roughness = 0.55
	HSArtProps._materials[CAFE] = m
	var pvc := StandardMaterial3D.new()
	pvc.albedo_color = PVC
	pvc.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	pvc.cull_mode = BaseMaterial3D.CULL_DISABLED
	pvc.roughness = 0.25
	HSArtProps._materials[CLEAR] = pvc


## The freezer's inside wall faces to line: [from, to] in plan space (x, z), walked clockwise seen from
## above (north, east, south, west), so the room is always on the same hand. Pure.
static func panel_runs() -> Array:
	var r: Rect2 = HSRooms.room("FRZ").rects[0]
	var t := Level.WALL_T / 2.0
	var x0 := r.position.x + t
	var x1 := r.end.x - t
	var z0 := r.position.y + t
	var z1 := r.end.y - t
	var d0 := FREEZER_DOOR.x - FREEZER_DOOR.y / 2.0
	var d1 := FREEZER_DOOR.x + FREEZER_DOOR.y / 2.0
	return [
		[Vector2(x0, z0), Vector2(x1, z0)],  # north: looks south (+z)
		[Vector2(x1, z0), Vector2(x1, z1)],  # east: looks west
		[Vector2(x1, z1), Vector2(d1, z1)],  # south, east of the door: looks north
		[Vector2(d0, z1), Vector2(x0, z1)],  # south, west of the door
		[Vector2(x0, z1), Vector2(x0, z0)],  # west: looks east
	]


## How many panels line a run. Pure.
static func panels_in(run: Array) -> int:
	return maxi(1, roundi((run[0] as Vector2).distance_to(run[1]) / PANEL_LEN))


static func _panels(lvl: Level, area: String, run: Array) -> void:
	var a: Vector2 = run[0]
	var b: Vector2 = run[1]
	var n := panels_in(run)
	var step := a.distance_to(b) / float(n)
	var along := Vector3(b.x - a.x, 0.0, b.y - a.y).normalized()
	var out := along.cross(Vector3.UP)  # the room's side of the wall
	for i in n:
		var at := a.lerp(b, (float(i) + 0.5) / float(n))
		var plan := Transform3D(Basis(along * step, Vector3.UP, out), Vector3(at.x, 0.0, at.y))
		HSArtProps.place(area, PANEL, _in_level(lvl, plan), lvl.mirrored)


## A plan-space transform as HSArtProps.place wants it on `lvl` (place mirrors the piece itself in x first).
static func _in_level(lvl: Level, plan: Transform3D) -> Transform3D:
	if not lvl.mirrored:
		return plan
	var b := plan.basis
	var flip := Vector3(-1, 1, 1)
	return Transform3D(Basis(-(b.x * flip), b.y * flip, b.z * flip), plan.origin * flip)


## The yard's wall to the café's side passage: HSYardArt's fence over the greybox slab, which stays as its shadow.
static func _fence(lvl: Level, area: String, casters: Array[MeshInstance3D]) -> void:
	if not (HSArtProps.has(HSYardArt.FENCE) and HSArtProps.has(HSYardArt.POST)):
		return
	var box := _box_mesh(lvl, FENCE_BOX, true)
	if box == null:
		return
	var row := piece_row(FENCE_BOX)
	var half := float(row[2].z) / 2.0
	var a := lvl._m(Vector3(row[1].x, 0.0, row[1].z - half))
	var b := lvl._m(Vector3(row[1].x, 0.0, row[1].z + half))
	var along := (b - a).normalized()
	var turn := Basis(along, Vector3.UP, along.cross(Vector3.UP))
	for i in HSYardArt.bays(Vector2(a.x, a.z), Vector2(b.x, b.z)):
		HSArtProps.place(area, HSYardArt.FENCE, Transform3D(turn, a + along * (HSYardArt.BAY * (float(i) + 0.5))), false)
	HSArtProps.place(area, HSYardArt.POST, Transform3D(turn, b), false)
	casters.append(box)


## HSCafeBack's row for a greybox piece ([] if it is gone). Pure.
static func piece_row(piece: String) -> Array:
	for group: Array in _groups():
		for p: Array in group[0]:
			if String(p[0]) == piece:
				return p
	return []


## A greybox piece's box mesh: a solid one's is its body's child (under the navmesh's region), a visual one is the node.
static func _box_mesh(lvl: Level, piece: String, solid: bool) -> MeshInstance3D:
	if not solid:
		var mi := lvl.get_node_or_null(piece) as MeshInstance3D
		return mi if mi != null and mi.mesh is BoxMesh else null
	var body := lvl._nav.get_node_or_null(piece)
	return null if body == null else ObstacleDress.box_mesh_of(body)


## The yard's boxes as ONE mesh that only throws shadows (a draw a shadow pass, not one a box).
static func _merge_casters(lvl: Level, casters: Array[MeshInstance3D]) -> void:
	if casters.is_empty():
		return
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for box in casters:
		var xf := box.transform
		var n := box.get_parent() as Node3D
		while n != null and n != lvl:
			xf = n.transform * xf
			n = n.get_parent() as Node3D
		st.append_from(box.mesh, 0, xf)
		box.free()
	var mi := MeshInstance3D.new()
	mi.name = "CafeBackShadows"  # i18n-ignore (a node name)
	mi.mesh = st.commit()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	mi.set_meta("storey", Storey.of(0.0))
	lvl.add_child(mi, true)
