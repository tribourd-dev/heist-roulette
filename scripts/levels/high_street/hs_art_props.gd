class_name HSArtProps
extends RefCounted
## High Street's painted public-room props (#707 lounge set, #708 tall palm,
## #709 café table set, #710 leather armchair, #711 display plinth, #712 marble
## bust, #713 vending machine, #717 umbrella stand): the art-bar builds of eight
## dressing kinds, from tools/blender/build_hs_public_props.py
## (assets/models/high_street/hs_public_props.glb).
##
## HSDressing plans and collides them exactly as before (same kinds, footprints
## and origins); where this kit has a kind, its mesh is drawn instead of the
## dressing kit's flat boxes. Unlike those, these meshes carry normals and UVs:
## every kind is painted from ONE swatch atlas (hs_props_paint.png, with a small
## roughness / metallic picture), so a room's props are one mesh and one draw,
## plus one for a vending machine's lit front (hs_vending_panel.png, emissive).
## Visual only: no collider, nothing on the navmesh, no shadow (as the rest of
## the dressing). Without the kit (a checkout without LFS) the old boxes stand in.
##
## Round 4 adds the office and back-room kinds from tools/blender/hs_back_room_props.py
## (#722 drinks cabinet, #723 trophy case, #724 counting table, #730 archive box
## stack, #732 cash trolley, #733 coat stand, #734 money pallet), drawn the same
## way, and two scripted obstacles that were boxes drawn in code: the deposit
## hall clerk's desk (#718) and the tellers' gate (#726). dress() swaps such an
## obstacle's box mesh for the kit's, on the same node: its collider, its script
## and what hides or swings it are untouched.
##
## Round 5 adds a second file (tools/blender/build_hs_public_props_2.py): the wall
## pieces (#785 to #789, #791, #792, #794), the drum (#755) and the water cooler
## (#737). Two more keys: "art", a picture from the wall pieces' own sheet
## (hs_wall_art.png), and "lamp", a sconce's lit globe. A kind with several looks
## (kit__<kind>_v1__...) gets one by where it stands (variant()).
##
## Round 6 adds a third file (tools/blender/build_hs_public_props_3.py): the notice
## board (#790, three looks, hung at eye height instead of standing on the floor)
## and nine office and back-room kinds (#735, #736, #738 to #741, #745, #756, #757).
## The floor lamp's shade and a few of the server cabinet's pilot lamps are "lamp".
##
## Round 8 adds a fourth file (tools/blender/build_hs_public_props_4.py): the four
## kinds that were still the room props kit's flat-coloured boxes (#706 desk, #705
## fern, #731 filing cabinet, #719 records shelf), the parcel cage (#761), the
## serving counter (#758) and six ceiling pieces (ovh_<kind>, #779 to #784), which
## HSOverheads places from here instead of its own kit when the kind is in the build.

const KIT := "res://assets/models/high_street/hs_public_props.glb"
## Every file read for kinds (those in the build): the props, their second file (the first has a triangle guide,
## test_asset_budgets), and the railings' and stair flights' pieces (HSRailings, #727, #751).
const KITS: Array[String] = [KIT, "res://assets/models/high_street/hs_public_props_2.glb", "res://assets/models/high_street/hs_public_props_3.glb",
	"res://assets/models/high_street/hs_public_props_4.glb",
	"res://assets/models/high_street/hs_public_props_5.glb",
	"res://assets/models/high_street/hs_public_props_6.glb",  # round 9 (#856): the hall's columns, stair base and fascia, the transoms, the mine and the deposit hall
	"res://assets/models/high_street/hs_cafe_back.glb",  # the café's kitchen, freezer and bin yard (HSCafeBackArt)
	"res://assets/models/high_street/hs_railings.glb",
	"res://assets/models/high_street/hs_cellar_mine.glb",
	"res://assets/models/high_street/hs_mineshaft.glb"]  # #863: the mine's timbering, rock, rails and lamps (HSMineshaft)
const TEXTURES := "res://assets/textures/high_street/"
const ATLAS := "hs_props_paint"
const ORM := "hs_props_paint_orm"
const PANEL := "hs_vending_panel"
## The kit's mesh keys (kit__<kind>__<key>): the painted body, and a lit panel.
const PAINT := "paint"
const GLOW := "glow"
## Round 5's keys (hs_public_props_2.glb): a picture from the wall pieces' own sheet, and a lit lamp globe.
const ART := "art"
const LAMP := "lamp"
const ART_SHEET := "hs_wall_art"
## The pictures' painted value: prints and oils hang a notch under the props (they face the lamps flat on).
const ART_VALUE := 0.68
## How much of the atlas's painted value the material keeps: a notch above the public walls' (HSWalls.VALUE,
## 0.72), as the art bible asks of props; higher and the profile's exposure bleaches the leather and the jade.
const VALUE := 0.8
## The lit panel: its picture dimmed as a surface (PANEL_VALUE) and added as light (PANEL_GLOW), so the shelves read
## and only the whites reach the profile's bloom threshold (1.2).
const PANEL_VALUE := 0.3
const PANEL_GLOW := 1.05

## kind -> {key: {"v": PackedVector3Array, "n": PackedVector3Array, "uv": PackedVector2Array}}, triangle corners.
static var _kit: Dictionary = {}
static var _kit_read := false
static var _materials: Dictionary = {}
## What place() has gathered since the last emit(): "storey:room" -> {key: {"v", "n", "uv"}}.
static var _pending: Dictionary = {}
## The clip audit's notes (tools/hs_clip_audit.gd): while this is an Array, every piece placed or dressed is
## appended to it ({kind, area, tris: its triangles' corners in level space} or {kind, node}). Null in play.
static var audit: Variant = null


## Whether the kit and its atlas are in the build.
static func available() -> bool:
	return ResourceLoader.exists(KIT) and ResourceLoader.exists(TEXTURES + ATLAS + ".png")


## Whether `kind` is drawn from this kit.
static func has(kind: String) -> bool:
	_read_kit()
	return _kit.has(kind)


## The kinds in the kit.
static func kinds() -> Array:
	_read_kit()
	return _kit.keys()


## A kind's triangle count (all its keys).
static func triangles(kind: String) -> int:
	_read_kit()
	var n := 0
	for key: String in _kit.get(kind, {}):
		n += (_kit[kind][key].v as PackedVector3Array).size() / 3
	return n


## Adds `kind` at `xf` (level space, already mirrored) to room `area` ("storey:room"). On a mirrored
## layout the piece itself is mirrored in x, as the dressing kit's are (Arch.Buf).
static func place(area: String, kind: String, xf: Transform3D, mirrored: bool) -> void:
	_read_kit()
	kind = variant(kind, xf.origin)
	if not _pending.has(area):
		_pending[area] = {}
	var turn := xf.basis
	if audit != null:
		note(kind, area, xf, mirrored)
	for key: String in _kit[kind]:
		if not _pending[area].has(key):
			_pending[area][key] = {"v": PackedVector3Array(), "n": PackedVector3Array(), "uv": PackedVector2Array()}
		var src: Dictionary = _kit[kind][key]
		var v: PackedVector3Array = src.v
		var n: PackedVector3Array = src.n
		var uv: PackedVector2Array = src.uv
		# typed locals, put back below: a packed array taken out of a Dictionary is a copy
		var out_v: PackedVector3Array = _pending[area][key].v
		var out_n: PackedVector3Array = _pending[area][key].n
		var out_uv: PackedVector2Array = _pending[area][key].uv
		for t in range(0, v.size(), 3):
			# a mirrored triangle is wound the other way: swap two corners
			for c: int in ([0, 2, 1] if mirrored else [0, 1, 2]):
				var p := v[t + c]
				var q := n[t + c]
				if mirrored:
					p.x = -p.x
					q.x = -q.x
				out_v.append(xf * p)
				out_n.append(turn * q)
				out_uv.append(uv[t + c])
		_pending[area][key] = {"v": out_v, "n": out_n, "uv": out_uv}


## Notes `kind` at `xf` for the clip audit (every key's triangles, as place() lays them).
static func note(kind: String, area: String, xf: Transform3D, mirrored: bool) -> void:
	var tris := PackedVector3Array()
	for key: String in _kit[kind]:
		for p: Vector3 in (_kit[kind][key].v as PackedVector3Array):
			tris.append(xf * (Vector3(-p.x, p.y, p.z) if mirrored else p))
	(audit as Array).append({"kind": kind, "area": area, "tris": tris})


## How many looks `kind` has in the kit: itself, then <kind>_v1, _v2...
static func variants(kind: String) -> int:
	_read_kit()
	var n := 1
	while _kit.has("%s_v%d" % [kind, n]):
		n += 1
	return n


## The look of `kind` that stands at `at`: always the same one for a place, so every peer and every
## rebuild of a layout hangs the same picture on the same nail.
static func variant(kind: String, at: Vector3) -> String:
	var n := variants(kind)
	if n <= 1:
		return kind
	var pick := posmod((roundi(at.x * 3.0) * 73856093) ^ (roundi(at.z * 3.0) * 19349663) ^ (roundi(at.y) * 83492791), n)
	return kind if pick == 0 else "%s_v%d" % [kind, pick]


## `kind` as a mesh of its own (a surface per key), moved by `xf` and mirrored in x first if asked.
## Null without the kind.
static func mesh_of(kind: String, xf := Transform3D.IDENTITY, mirrored := false) -> ArrayMesh:
	_read_kit()
	if not _kit.has(kind):
		return null
	var mesh := ArrayMesh.new()
	for key: String in _kit[kind]:
		var src: Dictionary = _kit[kind][key]
		var v: PackedVector3Array = src.v
		var n: PackedVector3Array = src.n
		var uv: PackedVector2Array = src.uv
		var out_v := PackedVector3Array()
		var out_n := PackedVector3Array()
		var out_uv := PackedVector2Array()
		for t in range(0, v.size(), 3):
			for c: int in ([0, 2, 1] if mirrored else [0, 1, 2]):
				var p := v[t + c]
				var q := n[t + c]
				if mirrored:
					p.x = -p.x
					q.x = -q.x
				out_v.append(xf * p)
				out_n.append(xf.basis * q)
				out_uv.append(uv[t + c])
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = out_v
		arrays[Mesh.ARRAY_NORMAL] = out_n
		arrays[Mesh.ARRAY_TEX_UV] = out_uv
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		mesh.surface_set_material(mesh.get_surface_count() - 1, material(key))
	return mesh


## Draws `kind` in place of a scripted obstacle's box (Level._add_scripted_obstacle's "Mesh"): the same node
## gets the kit's mesh, standing on the box's bottom and turned by `turn`, so whatever hid or swung the box
## (Obstacle, DoorSwing) hides and swings this. The collider is not touched. Returns the node, or null (and
## the box stays) without the kind.
static func dress(body: Node3D, kind: String, turn := Basis.IDENTITY, mirrored := false) -> MeshInstance3D:
	var mi := ObstacleDress.box_mesh_of(body)
	if mi == null or not has(kind):
		return null
	var size: Vector3 = (mi.mesh as BoxMesh).size
	mi.mesh = mesh_of(kind, Transform3D(turn, Vector3(0, -size.y / 2.0, 0)), mirrored)
	mi.set_meta("no_batch", true)
	if audit != null:
		(audit as Array).append({"kind": kind, "node": mi})
	return mi


## One mesh per room and key from what place() gathered, under `lvl`, named `named`. Returns the nodes.
static func emit(lvl: Level, named := "DressingArt") -> Array[MeshInstance3D]:
	var made: Array[MeshInstance3D] = []
	for area: String in _pending:
		for key: String in _pending[area]:
			var part: Dictionary = _pending[area][key]
			if (part.v as PackedVector3Array).is_empty():
				continue
			var arrays := []
			arrays.resize(Mesh.ARRAY_MAX)
			arrays[Mesh.ARRAY_VERTEX] = part.v
			arrays[Mesh.ARRAY_NORMAL] = part.n
			arrays[Mesh.ARRAY_TEX_UV] = part.uv
			var mesh := ArrayMesh.new()
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
			mesh.surface_set_material(0, material(key))
			var mi := MeshInstance3D.new()
			mi.name = named
			mi.mesh = mesh
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF  # as the dressing kit's (Arch.emit, no shadow)
			mi.set_meta("storey", int(area.get_slice(":", 0)))
			lvl.add_child(mi, true)
			made.append(mi)
	_pending = {}
	return made


## The material for a key, made once: the painted atlas, or the lit panel.
static func material(key: String) -> StandardMaterial3D:
	if _materials.has(key):
		return _materials[key]
	if key == LAMP:  # the walls' own lamp glow, so a sconce is lit as the wall kit's lamps are
		_materials[key] = HSWalls.material(HSWalls.GLOW)
		return _materials[key]
	var m := StandardMaterial3D.new()
	if key == ART:
		m.albedo_texture = _texture(ART_SHEET)
		m.albedo_color = Color(ART_VALUE, ART_VALUE, ART_VALUE)
		m.roughness = 0.62
	elif key == GLOW:
		var panel := _texture(PANEL)
		m.albedo_texture = panel
		m.albedo_color = Color(PANEL_VALUE, PANEL_VALUE, PANEL_VALUE)
		m.roughness = 0.25
		m.emission_enabled = true
		m.emission_texture = panel
		m.emission = Color.BLACK  # the picture alone
		m.emission_operator = BaseMaterial3D.EMISSION_OP_ADD
		m.emission_energy_multiplier = PANEL_GLOW
	else:
		m.albedo_texture = _texture(ATLAS)
		m.albedo_color = Color(VALUE, VALUE, VALUE)
		var orm := _texture(ORM)
		if orm != null:
			m.roughness = 1.0
			m.roughness_texture = orm
			m.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN
			m.metallic = 1.0
			m.metallic_texture = orm
			m.metallic_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_BLUE
		else:
			m.roughness = 0.55
	_materials[key] = m
	return m


static func _texture(file: String) -> Texture2D:
	var path := TEXTURES + file + ".png"
	return load(path) as Texture2D if ResourceLoader.exists(path) else null


## The street and yard props' file (HSYardArt, tools/blender/build_hs_street_props.py): read with KITS.
const STREET_KIT := "res://assets/models/high_street/hs_street_props.glb"


## Reads the kits once: kit__<kind>__<key> meshes, as imported, to triangle corners.
static func _read_kit() -> void:
	if _kit_read:
		return
	_kit_read = true
	if not ResourceLoader.exists(TEXTURES + ATLAS + ".png"):
		return
	for path: String in KITS:
		if ResourceLoader.exists(path):
			_read_file(path)
	if ResourceLoader.exists(STREET_KIT):
		_read_file(STREET_KIT)


## One kit file's kit__<kind>__<key> meshes into _kit.
static func _read_file(path: String) -> void:
	var packed := load(path) as PackedScene
	if packed == null:
		return
	var root: Node = packed.instantiate()
	for mi: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		var bits := mi.name.split("__")
		if bits.size() != 3 or bits[0] != "kit" or mi.mesh == null:
			continue
		var out_v := PackedVector3Array()
		var out_n := PackedVector3Array()
		var out_uv := PackedVector2Array()
		for s in mi.mesh.get_surface_count():
			var arrays: Array = mi.mesh.surface_get_arrays(s)
			var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			if arrays[Mesh.ARRAY_NORMAL] == null or arrays[Mesh.ARRAY_TEX_UV] == null:
				continue
			var norms: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
			var uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
			var index = arrays[Mesh.ARRAY_INDEX]
			var count: int = verts.size() if index == null else (index as PackedInt32Array).size()
			for i in count:
				var at: int = i if index == null else (index as PackedInt32Array)[i]
				out_v.append(verts[at])
				out_n.append(norms[at])
				out_uv.append(uvs[at])
		if out_v.is_empty():
			continue
		if not _kit.has(bits[1]):
			_kit[bits[1]] = {}
		_kit[bits[1]][bits[2]] = {"v": out_v, "n": out_n, "uv": out_uv}
	root.free()
