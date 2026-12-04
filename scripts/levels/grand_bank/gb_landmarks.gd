class_name GBLandmarks
extends RefCounted
## The Grand Bank's landmarks and wayfinding (the owner's decoration pack,
## 2026-12-02; docs/ASSET_MANIFEST.md): art-deco plaques and signs on the walls,
## a marble medallion in the hall and paving at the steps, the portico's frieze
## with the bank's name, brass and jade trim, the chandelier's look (since stage
## 5 it is the one you can ride and drop: Chandelier builds it), the
## storeys' floor signs and a few warm lights. First-time crews learn the
## building by its landmarks ("meet at the Iron Ox"). The owner's Codex work
## (2026-12-02) added the teller stations, the hall's skirting and pilasters, the
## forecourt's curb and four animated working machines (_working_machines).
## Visual only, except the machines' two work cabinets and the tube dispatch's
## footprint: small solids against walls, clear of every door and route. Every
## position is unmirrored and goes through Level._m(); plaques (textured quads)
## are merged into one mesh per picture and district area, with no shadow.
## Everything here is culled like the rest of the level by stage 3's district
## visibility (GBDistricts.track_static tags each node by the areas its box
## touches), and plaques and small signs also stop drawing beyond DRAW_RANGE.
## Player-facing words are Label3D translation keys.

const DECO := "res://assets/textures/grand_bank/deco_%s.jpg"
const BRASS := Color(0.69, 0.47, 0.20)
const STONE := Color(0.83, 0.78, 0.67)
const DARK := Color(0.10, 0.17, 0.17)
## The frieze's lettering: the pack's gold on its jade.
const GOLD := Color("#ffdf94")
const JADE := Color("#19463f")
const WALNUT := Color("#563827")

## The bank's name on the frieze (the key the small bank's sign uses too, so it
## is translated already; shown in capitals).
const FRIEZE_TEXT := "The Prosperous & Unassailable Bank"
const RESERVE_TEXT := "BULLION RESERVE"
## The storeys' signs by the stairs, -2 (B2) to 3 (the roof); 0 has none.
const B2_TEXT := "B2  BULLION"
const B1_TEXT := "B1  CASH SERVICES"
const G_TEXT := "G  GRAND HALL"
const F1_TEXT := "01  TRADING"
const F2_TEXT := "02  EXECUTIVE"
const ROOF_TEXT := "R  ROOF"
const LEVELS: Array[String] = [B2_TEXT, B1_TEXT, G_TEXT, F1_TEXT, F2_TEXT, ROOF_TEXT]

## The frieze's jade panel (unmirrored centre and size; its face is at z + size.z / 2).
const FRIEZE_AT := Vector3(0, 7.35, 3.56)
const FRIEZE_SIZE := Vector3(16.65, 1.39, 0.48)
## The lettering's box (m): the panel's upper band, clear of the column capitals
## (they rise to 7.4 m, into the panel's lower half), centred at FRIEZE_TEXT_Y.
const FRIEZE_TEXT_W := 15.4
const FRIEZE_TEXT_H := 0.44
const FRIEZE_TEXT_Y := 7.74

## The wall plaques: [picture, x, y, z, yaw in degrees] (2.92 x 0.85 m), one per
## district entrance or landmark room, named after its badge.
const WAYMARKS := [
	["gold_clock", 4, 2.8, 0.17, 0], ["blue_key", 20, 2.99, 0.17, 0],
	["air_mail", -28.17, 3, -30, -90], ["soup_bell", -19.5, 3, -48.17, 180], ["green_umbrella", 28.17, 3, -18, 90],
	["iron_ox", 22.17, 3, -37.25, 90], ["parcel_crane", 16.6, 3, -48.17, 180], ["red_ladder", 28.17, 6.6, -19.6, 90],
	["paint_pail", -28.17, 3.1, -37, -90], ["weathercock", -20.17, 9.6, -26, -90],
]
## How far plaques and the small signs are drawn (m, plus a plaque group's half size).
const DRAW_RANGE := 55.0  # the polish pass: was 30
const LIGHT := Color("#ffe0a8")
## The warm lights (unmirrored): the teller wall (two), the portico (the
## chandelier's rides with it: Chandelier). Each with its range (m), short
## enough not to light the storey under its slab (the lights have no shadows,
## so they would shine through floors).
const LIGHTS := [[Vector3(-4, 2.8, -20.9), 3.6], [Vector3(4, 2.8, -20.9), 3.6], [Vector3(0, 3.05, 1.5), 5.0]]
## The vault door's rotunda face (GBLayers.VAULT_DOOR: 3 m wide, 0.4 m deep at
## z -24; the rotunda is on its -z side, and the leaf swings into the vault).
const VESTIBULE_Z := -24.2


## The working machines (the owner's Codex work, 2026-12-02; rebuilt by
## tools/build_grand_bank_machines.py): each GLB loops one clip.
const LAUNDRY_WASHER := preload("res://assets/models/grand_bank/laundry_washer.glb")
const BUNDLE_BANDER := preload("res://assets/models/grand_bank/bundle_bander.glb")
const BILL_COUNTER := preload("res://assets/models/grand_bank/bill_counter.glb")
const POST_PRESS := preload("res://assets/models/grand_bank/post_press.glb")
const TUBE_DISPATCH := preload("res://assets/models/grand_bank/tube_dispatch.glb")
## The back-room work cabinets under the bill counter and the date press
## (unmirrored floor points; 1.42 x 0.76 m, against a north wall) and the tube
## dispatch's footprint on the Tube Exchange's north wall (a collider, so nobody
## walks through the switchboard).
const COUNT_DESK := Vector3(24.4, -3.7, -39.43)
const MAIL_DESK := Vector3(-25.5, 0, -35.43)
const DESK_SIZE := Vector3(1.42, 0.88, 0.76)
const TUBE_AT := Vector3(-25.5, 3.7, -35.71)
const TUBE_SIZE := Vector3(0.78, 2.4, 0.56)
## The teller stations' outer bays (x, unmirrored; the middle one is at 0).
const TELLER_BAY_X := 6.6


## The hall trim's brass (shared: the grand stair's handrails batch with it).
static func trim_brass() -> StandardMaterial3D:
	return Arch.mat(Color("#d4a454"), 0.4, 0.17)


## Walnut: the teller stations' tops and the grand stair's handrails.
static func walnut() -> StandardMaterial3D:
	return Arch.mat(WALNUT, 0.52)


static func build(lvl: Level) -> void:
	_working_machines(lvl)
	var quads := {}
	_deco(lvl, quads)
	_frieze(lvl)
	# The vault door gets a dark surround with brass edges on the rotunda side,
	# where the crew comes from, clear of the leaf (|x| <= 1.5) and its swing.
	var z := VESTIBULE_Z - 0.09
	for x in [-1.64, 1.64]:
		lvl._visual_box(lvl, Vector3(x, -6.15, z), Vector3(0.28, 2.48, 0.18), DARK).set_meta("storey", -2)
		lvl._visual_box(lvl, Vector3(signf(x) * 1.525, -6.15, z - 0.1), Vector3(0.045, 2.46, 0.04), BRASS).set_meta("storey", -2)
	lvl._visual_box(lvl, Vector3(0, -4.78, z), Vector3(3.56, 0.26, 0.18), DARK).set_meta("storey", -2)
	var reserve := add_sign(lvl, RESERVE_TEXT, Vector3(0, -4.78, z - 0.1), 0.0045, BRASS)
	reserve.rotation.y = PI  # it faces the rotunda (-z)
	reserve.set_meta("storey", -2)
	for k: int in range(-2, 4):
		if k == 0:
			continue
		var at: Vector3 = GrandBankRooms.STOREY_POINTS[k]
		# On the wall by the stairs (#574: it used to float, turning to face you).
		WorldSign.on_wall(lvl, "LevelSign", LEVELS[k + 2], lvl._m(at + Vector3(0, 2.28, -1.8)), at.y, 2.0, 54, STONE, DARK,
			0.004).set_meta("storey", k)
	_emit_quads(lvl, quads)
	for l: Array in LIGHTS:
		var light := OmniLight3D.new()
		light.name = "LandmarkLight"
		light.position = lvl._m(l[0])
		light.light_color = LIGHT
		light.light_energy = 1.65
		light.omni_range = l[1]
		light.set_meta("tour_light", true)
		lvl.add_child(light, true)


## Working machines (the owner's Codex work, 2026-12-02): a bill counter on the
## counter beside teller 02, seen from the public side; another on a cabinet in
## the counting room (B1); a date press on a cabinet in the mail room; and the
## tube dispatch on the Tube Exchange's wall (1). The cabinets and the tube's
## footprint are solid (on the navmesh, against a wall, clear of every door);
## the machines themselves are visual.
static func _working_machines(lvl: Level) -> void:
	var washer := _place_machine(lvl, LAUNDRY_WASHER, "LaundryWasher", Vector3(-7.515, -3.7, -38.3), 0.65)
	washer.scale.z = 0.72
	washer.rotation.y = -PI / 2.0 if lvl.mirrored else PI / 2.0
	_place_machine(lvl, BILL_COUNTER, "TellerBillCounter", Vector3(-1.15, GrandBankRooms.COUNTER_H + 0.07, -20), 0.0)
	for desk: Vector3 in [COUNT_DESK, MAIL_DESK]:
		lvl._box(lvl._nav, "WorkCabinet", desk + Vector3.UP * DESK_SIZE.y / 2.0, DESK_SIZE, JADE)
		lvl._visual_box(lvl, desk + Vector3.UP * 0.91, Vector3(1.46, 0.06, 0.79), WALNUT)
		for y in [0.34, 0.69]:
			lvl._visual_box(lvl, desk + Vector3(0, y, 0.385), Vector3(0.36, 0.035, 0.04), BRASS)
	_place_machine(lvl, BILL_COUNTER, "BackOfficeBillCounter", COUNT_DESK + Vector3(-0.33, 0.94, 0), 0.33)
	_place_machine(lvl, BUNDLE_BANDER, "CountingRoomBander", COUNT_DESK + Vector3(0.30, 0.94, 0), 0.18)
	_place_machine(lvl, BUNDLE_BANDER, "CashOfficeBander", Vector3(4.2, 0.76, -30.65), 1.1)
	_place_machine(lvl, POST_PRESS, "MailDatePress", MAIL_DESK + Vector3.UP * 0.94, 0.16)
	_place_machine(lvl, TUBE_DISPATCH, "TubeDispatch", TUBE_AT + Vector3.UP * 0.92, 0.0)
	var tube := StaticBody3D.new()
	tube.name = "TubeDispatchBody"
	tube.position = lvl._m(TUBE_AT + Vector3(0, TUBE_SIZE.y / 2.0, 0.09))
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	(shape.shape as BoxShape3D).size = TUBE_SIZE - Vector3(0, 0, 0.1)
	tube.add_child(shape)
	lvl._nav.add_child(tube, true)


## A machine at unmirrored `at`, looping its one clip from `offset` seconds (so
## the two bill counters don't flip in step). Its meshes cast no shadow (desk
## props indoors) and never batch (the clip moves them). A headless peer, which
## draws nothing, doesn't animate it.
static func _place_machine(lvl: Level, scene: PackedScene, id: String, at: Vector3, offset: float) -> Node3D:
	var machine := scene.instantiate() as Node3D
	machine.name = id
	machine.position = lvl._m(at)
	machine.set_meta("no_batch", true)
	for g in machine.find_children("*", "GeometryInstance3D", true, false):
		(g as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	lvl.add_child(machine, true)
	var player := machine.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if player != null and DisplayServer.get_name() != "headless":
		start_clip(player, offset)
	return machine


## Loops `player`'s one clip (the first that isn't RESET) from `offset` seconds.
## Returns the clip's name, or "" if it has none.
static func start_clip(player: AnimationPlayer, offset: float) -> String:
	for clip in player.get_animation_list():
		if clip != "RESET":
			player.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
			player.play(clip)
			player.seek(offset, true)
			return clip
	return ""


## A Label3D sign (a translation key) at unmirrored `at`, facing the street (+z).
static func add_sign(lvl: Level, text: String, at: Vector3, scale: float, tint: Color, billboard := false) -> Label3D:
	var label := Label3D.new()
	label.name = "LandmarkSign"
	label.position = lvl._m(at)
	label.text = text
	label.pixel_size = scale
	label.font_size = 54
	label.outline_size = 8
	label.outline_modulate = DARK
	label.modulate = tint
	if billboard:
		label.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	label.visibility_range_end = DRAW_RANGE
	label.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	lvl.add_child(label, true)
	return label


## Queues a textured quad of picture `art` (DECO) at unmirrored `pos`, facing +z
## turned by `yaw` (or lying face up with `floor_panel`), into `quads`.
static func plaque(lvl: Level, quads: Dictionary, art: String, pos: Vector3, size: Vector2, yaw := 0.0, floor_panel := false) -> void:
	var b := Basis(Vector3.UP, -yaw if lvl.mirrored else yaw)
	if floor_panel:
		b = b * Basis(Vector3.RIGHT, -PI / 2)
	var at := lvl._m(pos)
	# One mesh per picture and district area (GBDistricts: a district on one
	# storey, or OUT), so a plaque hides with its district and none spans two.
	var k := GBDistricts.storey_of(pos.y)
	var area := GBDistricts.area_at(k, pos.x, pos.z)
	if area.is_empty():  # in a wall's thickness at the block's edge: by 16 m cell
		area = "%d:%d,%d" % [k, floori(at.x / Arch.BATCH_CELL), floori(at.z / Arch.BATCH_CELL)]
	var key := "%s|%s" % [art, area]
	if not quads.has(key):
		quads[key] = {"art": art, "k": k, "v": PackedVector3Array(), "uv": PackedVector2Array(), "t": PackedFloat32Array()}
	var q: Dictionary = quads[key]
	var v: PackedVector3Array = q.v
	var uv: PackedVector2Array = q.uv
	var t: PackedFloat32Array = q.t
	var hx := b.x * size.x / 2.0
	var hy := b.y * size.y / 2.0
	# Two triangles, clockwise seen from the front (Godot's front faces).
	var corners := [at - hx + hy, at + hx + hy, at + hx - hy, at - hx - hy]
	var uvs := [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]
	for i in [0, 1, 2, 0, 2, 3]:
		v.append(corners[i])
		uv.append(uvs[i])
		t.append_array([b.x.x, b.x.y, b.x.z, 1.0])  # u runs along b.x on both triangles
	q.v = v
	q.uv = uv
	q.t = t


## One mesh per picture and area (a draw call each, when in sight): no shadows,
## culled by district (GBDistricts) and by distance (DRAW_RANGE).
static func _emit_quads(lvl: Level, quads: Dictionary) -> void:
	var mats := {}
	for key: String in quads:
		var q: Dictionary = quads[key]
		var art: String = q.art
		if not mats.has(art):
			var mat := StandardMaterial3D.new()
			mat.resource_name = "Deco_" + art
			mat.albedo_texture = load(DECO % art)
			mat.roughness = 0.52
			mats[art] = mat
		var v: PackedVector3Array = q.v
		var box := AABB(v[0], Vector3.ZERO)
		for p in v:
			box = box.expand(p)
		var centre := box.get_center()
		for i in v.size():
			v[i] -= centre  # the node sits at the centre: its visibility range is measured from there
		var n := PackedVector3Array()
		for i in range(0, v.size(), 3):
			var normal := (v[i + 2] - v[i]).cross(v[i + 1] - v[i]).normalized()
			for _j in 3:
				n.append(normal)
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = v
		arrays[Mesh.ARRAY_NORMAL] = n
		arrays[Mesh.ARRAY_TANGENT] = q.t
		arrays[Mesh.ARRAY_TEX_UV] = q.uv
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		mesh.surface_set_material(0, mats[art])
		var mi := MeshInstance3D.new()
		mi.name = "Deco_" + art
		mi.mesh = mesh
		mi.position = centre
		mi.visibility_range_end = DRAW_RANGE + box.size.length() / 2.0
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.set_meta("storey", int(q.k))
		mi.set_meta("deco", art)
		lvl.add_child(mi, true)


## The portico's frieze: a jade panel with the bank's name in the pack's gold
## (a Label3D by design, owner 2026-12-02), under the treasurer's roundel.
static func _frieze(lvl: Level) -> void:
	var parts := {}
	Arch.part(lvl, parts, Arch.mat(JADE, 0.48)).box(FRIEZE_AT, FRIEZE_SIZE)
	Arch.emit(lvl, "FriezePanel", parts, false)
	var face := FRIEZE_AT.z + FRIEZE_SIZE.z / 2.0
	var label := add_sign(lvl, FRIEZE_TEXT, Vector3(0, FRIEZE_TEXT_Y, face + 0.02), 0.01, GOLD)
	label.name = "FriezeName"
	label.visibility_range_end = 0.0  # the street's landmark: always drawn
	label.uppercase = true
	label.font_size = 128
	label.outline_size = 0
	label.double_sided = false
	label.shaded = true
	var font := FontVariation.new()
	font.base_font = ThemeDB.fallback_font
	font.variation_embolden = 0.55
	font.spacing_glyph = 10
	label.font = font
	label.pixel_size = frieze_pixel_size(font, TranslationServer.translate(FRIEZE_TEXT).to_upper(), label.font_size)


## The pixel size that fits `text` into the frieze's lettering box. Pure.
static func frieze_pixel_size(font: Font, text: String, font_size: int) -> float:
	var px := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size)
	var cap := font.get_ascent(font_size) * 0.72  # capitals only: no descenders
	return minf(FRIEZE_TEXT_W / maxf(px.x, 1.0), FRIEZE_TEXT_H / maxf(cap, 1.0))


## The cafe's sign (the Copper Penny), hung off the round corner on a brass bar
## like a pub sign: double-sided, so the curve's facets never clip it.
const CAFE_WALL := Vector3(-20.17, 3.35, 0.01)
## Out from the round corner at the cafe's sign (unit, unmirrored).
const CAFE_OUT := Vector3(-0.309, 0, 0.951)


static func _hanging_sign(lvl: Level, quads: Dictionary, trim: Dictionary) -> void:
	var jade: Arch.Buf = trim.jade
	var brass: Arch.Buf = trim.brass
	var yaw := atan2(CAFE_OUT.z, -CAFE_OUT.x)  # the board's faces look along the wall
	var b := Basis(Vector3.UP, yaw)
	var centre := CAFE_WALL + CAFE_OUT * 0.83
	jade.box(centre, Vector3(1.5, 0.48, 0.06), b)
	brass.box(CAFE_WALL + CAFE_OUT * 0.8 + Vector3(0, 0.29, 0), Vector3(1.6, 0.05, 0.05), b)
	for k in [0.3, 1.36]:
		brass.box(CAFE_WALL + CAFE_OUT * k + Vector3(0, 0.27, 0), Vector3(0.03, 0.04, 0.03), b)
	for side in [1.0, -1.0]:
		plaque(lvl, quads, "copper_penny", centre + b.z * 0.035 * side, Vector2(1.44, 0.42), yaw if side > 0 else yaw + PI)


## The trim's buffers for one area ({parts, brass, jade, stone, lamp}): each area
## is its own mesh per material, so the batcher keeps them in their own cells and
## the camera culls a far area (one mesh spanning the portico and the hall can't be).
static func _trim(lvl: Level, areas: Dictionary, area: String) -> Dictionary:
	if not areas.has(area):
		var parts := {}
		areas[area] = {"parts": parts,
			"brass": Arch.part(lvl, parts, trim_brass()),
			"jade": Arch.part(lvl, parts, Arch.mat(JADE, 0.48)),
			"stone": Arch.part(lvl, parts, Arch.mat(Color("#dbccb1"), 0.8)),
			"lamp": Arch.part(lvl, parts, Arch.mat(Color("#ffdc95"), 0.35, 0, 1.25))}
	return areas[area]


## The curb and drainage seam distinguish the forecourt from the road.
## The centre of the apron stays flush on the approach from the van.
static func _forecourt(lvl: Level, areas: Dictionary) -> void:
	var parts: Dictionary = _trim(lvl, areas, "forecourt").parts
	var granite := Arch.part(lvl, parts, Arch.mat(Color("#ada595"), 0.9))
	var drain := Arch.part(lvl, parts, Arch.mat(Color("#474c50"), 0.88))
	for side in [-1.0, 1.0]:
		for i in 8:
			granite.box(Vector3(side * (4.75 + i * 1.42), 0.035, 7.89), Vector3(1.394, 0.07, 0.18))
		drain.box(Vector3(side * 9.72, 0.008, 8.04), Vector3(11.25, 0.012, 0.08))
		for x in [5.5, 13.4]:
			drain.box(Vector3(side * x, 0.012, 8.08), Vector3(0.5, 0.012, 0.24))
			for slot in 6:
				granite.box(Vector3(side * x - 0.19 + slot * 0.076, 0.022, 8.08), Vector3(0.024, 0.016, 0.21))


## Number plates and deposit slip trays sit on the counter between the gates.
static func _teller_stations(lvl: Level, hall: Dictionary) -> void:
	var brass: Arch.Buf = hall.brass
	var wood := Arch.part(lvl, hall.parts, walnut())
	var paper: Arch.Buf = hall.stone  # the slips in the trim's pale stone: no extra batch
	var cap := GrandBankRooms.COUNTER_H
	wood.box(Vector3(0, cap + 0.035, -20), Vector3(19.65, 0.07, GBShell.COUNTER_T + 0.075))
	# The outer bays stand clear of the mezzanine's two drops onto the counter
	# (x 4..6 each side, GrandBankRooms.DOORS' low rails): the crew lands on bare
	# wood, and each tray sits on the plate's far side from the drop.
	for bay in 3:
		var x := (bay - 1) * TELLER_BAY_X
		var tray := x + (0.65 if bay == 1 else signf(x) * 0.65)
		wood.box(Vector3(x, cap + 0.2, -20.02), Vector3(0.43, 0.24, 0.115))
		brass.box(Vector3(x, cap + 0.2, -19.955), Vector3(0.35, 0.175, 0.022))
		var number := add_sign(lvl, "%02d" % (bay + 1), Vector3(x, cap + 0.2, -19.94), 0.0027, DARK)
		number.outline_size = 0
		number.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED  # a number, not a key
		wood.box(Vector3(tray, cap + 0.085, -19.99), Vector3(0.33, 0.03, 0.27))
		paper.box(Vector3(tray, cap + 0.105, -19.99), Vector3(0.25, 0.015, 0.2))
		brass.box(Vector3(tray + 0.13, cap + 0.12, -19.99), Vector3(0.018, 0.018, 0.17))


static func _deco(lvl: Level, quads: Dictionary) -> void:
	var areas := {}
	var portico := _trim(lvl, areas, "portico")
	var hall := _trim(lvl, areas, "hall")
	var brass: Arch.Buf = portico.brass
	var jade: Arch.Buf = portico.jade
	var stone: Arch.Buf = portico.stone
	plaque(lvl, quads, "rotunda_marble", Vector3(0, 0.041, -10), Vector2(23.6, 19.8), 0, true)
	plaque(lvl, quads, "paving", Vector3(0, 0.025, 4.0), Vector2(31, 7.9), 0, true)
	_forecourt(lvl, areas)
	# The portico's bands above and below the frieze (FRIEZE_AT).
	for y in [6.61, 8.09, 10.77]:
		stone.box(Vector3(0, y, 3.54), Vector3(17.1, 0.16, 0.85))
		brass.box(Vector3(0, y + 0.09, 3.83), Vector3(17.18, 0.065, 0.4))
	for x in [-7.6, -2.4, 2.4, 7.6]:
		for y in [0.08, 0.56, 5.98, 6.29, 6.52]:
			brass.cylinder(Vector3(x, y, 3.55), 0.40, 0.40, 0.10, 12)
		for i in 12:
			var a := TAU * i / 12.0
			var at := Vector3(x + cos(a) * 0.34, 0.64, 3.55 + sin(a) * 0.34)
			jade.cylinder(at, 0.038, 0.038, 5.32, 6)
	for x in [-5.0, 5.0]:
		plaque(lvl, quads, "sun_grille", Vector3(x, 5.25, 3.275), Vector2(1.72, 2.55))
		plaque(lvl, quads, "sun_grille", Vector3(x, 9.35, 3.255), Vector2(1.58, 2.28))
	plaque(lvl, quads, "treasurer", Vector3(0, 9.38, 3.19), Vector2(2.4, 2.4))
	for side in [-1, 1]:
		for i in 4:
			brass.box(Vector3(side * (1.25 + (2.6 - i * 0.37) / 2), 9.75 - i * 0.20, 3.24), Vector3(2.6 - i * 0.37, 0.09, 0.12))
	for x in [-3.5, 3.5]:
		plaque(lvl, quads, "sun_grille", Vector3(x, 1.66, 0.17), Vector2(1.35, 2.68))
	for x in [-10.2, 10.2, 14.0]:
		plaque(lvl, quads, "sun_grille", Vector3(x, 2.82, 0.19), Vector2(2.08, 3.45))
	plaque(lvl, quads, "entrance", Vector3(0, 2.98, 0.17), Vector2(4.0, 0.96))
	# Inset panels and edge lighting on the counter's face and the teller wall.
	brass = hall.brass
	jade = hall.jade
	var lamp: Arch.Buf = hall.lamp
	var hall_stone: Arch.Buf = hall.stone
	# The teller wall gets a skirting and pilasters. The light bars sit in
	# shallow brass housings instead of appearing painted onto the masonry.
	hall_stone.box(Vector3(0, 0.13, -23.79), Vector3(18.16, 0.26, 0.14))
	for x in [-11.35, -8.6, 8.6, 11.35]:
		hall_stone.box(Vector3(x, 1.73, -23.81), Vector3(0.32, 3.45, 0.17))
		jade.box(Vector3(x, 0.17, -23.72), Vector3(0.44, 0.34, 0.15))
		brass.box(Vector3(x, 3.23, -23.72), Vector3(0.45, 0.08, 0.15))
	for x in [-7.8, -5.2, -2.6, 0, 2.6, 5.2, 7.8]:
		plaque(lvl, quads, "millwork", Vector3(x, 0.50, -19.738), Vector2(2.57, 0.88))
	jade.box(Vector3(0, 0.93, -19.74), Vector3(19.65, 0.095, 0.055))
	brass.box(Vector3(0, 0.98, -19.74), Vector3(19.65, 0.034, 0.06))
	_teller_stations(lvl, hall)
	plaque(lvl, quads, "clock", Vector3(0, 2.1, -23.83), Vector2(2.92, 2.92))
	for side in [-1, 1]:
		plaque(lvl, quads, "tellers", Vector3(side * 4.7, 2.12, -23.83), Vector2(4.5, 1.72))
		for x in [1.64, 7.45, 8.0]:
			brass.box(Vector3(side * x, 2.05, -23.80), Vector3(0.14, 2.44, 0.09))
			lamp.box(Vector3(side * x, 2.05, -23.744), Vector3(0.062, 2.28, 0.04))
		for z in [-2.4, -10.8, -18.7]:
			plaque(lvl, quads, "sun_grille", Vector3(side * 11.83, 1.82, z), Vector2(1.92, 2.95), -side * PI / 2)
		for z in [-6.0, -16.0]:
			plaque(lvl, quads, "copper_penny" if side < 0 else "blue_key", Vector3(side * 11.83, 2.99, z), Vector2(3.12, 0.91), -side * PI / 2)
	# The pack's chandelier is the one you can ride and drop (stage 5): Chandelier wears its look.
	for row: Array in WAYMARKS:
		plaque(lvl, quads, row[0], Vector3(row[1], row[2], row[3]), Vector2(2.92, 0.85), deg_to_rad(row[4]))
	_hanging_sign(lvl, quads, _trim(lvl, areas, "cafe"))
	# The old tunnel's sign: a board standing on the subway kiosk's canopy (GBOutdoors._kiosk,
	# top at 2.9 m), read from the street and from the bank's front alike.
	(_trim(lvl, areas, "kiosk").jade as Arch.Buf).box(Vector3(-21, 3.375, 4.95), Vector3(3.06, 0.95, 0.08))
	plaque(lvl, quads, "last_train", Vector3(-21, 3.375, 5.005), Vector2(2.92, 0.85))
	plaque(lvl, quads, "last_train", Vector3(-21, 3.375, 4.895), Vector2(2.92, 0.85), PI)
	# No shadows: a shadow pass is a draw call too, for every caster in the sun's view.
	# Not batched: the portico's fluting and bands rise through two storeys, and a
	# batch must stay within one. Each area's mesh is culled by the districts its
	# box touches (GBDistricts.track_static) instead.
	for area: String in areas:
		for mi in Arch.emit(lvl, "DecoStonework", areas[area].parts, false):
			mi.set_meta("no_batch", true)
			mi.set_meta("storey", Arch._storey_of(mi.mesh.get_aabb()))
