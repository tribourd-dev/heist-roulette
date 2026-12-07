class_name HSSignage
extends RefCounted
## High Street's signage (#690): the branch's name board over the tellers' line,
## the blade sign hung out over the pavement by the front door, and a lit Open
## sign by the bank's door and by the café's. The signs are Blender's
## (tools/blender/build_hs_signage.py -> assets/models/high_street/hs_name_board,
## hs_blade_sign, hs_open_sign .glb: enamel, brass, lit hoods and tubes); the
## wording is printed on their faces here, so it is translated like any text.
##
## Visual only: no collider, nothing under 2 m over the pavement, the wall signs
## 0.14 m proud at most. A warm light with no shadow sits by each lit sign.
## Positions are unmirrored and go through Level._m(); a missing model leaves
## its sign out (the wording too).

const MODELS := "res://assets/models/high_street/"
const NAME_BOARD := "hs_name_board"
const BLADE := "hs_blade_sign"
const OPEN := "hs_open_sign"
## The enamel faces' picture (the meshes named <sign>__enamel carry its UVs) and how much of its value they keep.
const ENAMEL := "res://assets/textures/high_street/hs_sign_enamel.png"
const ENAMEL_VALUE := 0.85

## The wording (translated where shown). The bank's street name is the fascia's (HSStreet, #686): High Street Savings.
const NAME_TEXT := "HIGH STREET SAVINGS"
const BRANCH_TEXT := "A BRANCH OF THE PROSPEROUS & UNASSAILABLE BANK"
const BLADE_TEXT := "HIGH ST.\nSAVINGS"
const OPEN_TEXT := "OPEN"

## The name board: on the hall's side of the tellers' wall (HSHall.COUNTER_WALL_Z), on the beam over the staff gate (HSWalls' head,
## 0.135 m proud of the wall), facing the front door across the hall.
const NAME_AT := Vector3(-3.0, 3.0, HSHall.COUNTER_WALL_Z + Level.WALL_T / 2.0 + 0.14)
## The blade sign: on the bank's front (z 0), east of the front door, its arm under the fascia.
const BLADE_AT := Vector3(-2.4, 2.95, Level.WALL_T / 2.0 + 0.03)
## The Open signs: west of the bank's front door and east of the café's, at eye level.
const OPEN_AT: Array[Vector3] = [Vector3(-7.8, 1.8, Level.WALL_T / 2.0 + 0.03), Vector3(-25.2, 1.8, Level.WALL_T / 2.0 + 0.03)]

const GOLD := Color(1.0, 0.84, 0.42)
const INK := Color(0.02, 0.12, 0.1)
const WARM := Color(1.0, 0.82, 0.55)

static var last_counts := {}
static var _enamel: StandardMaterial3D


static func has_model(file: String) -> bool:
	return ResourceLoader.exists(MODELS + file + ".glb")


## Places the signs on `lvl`. Returns {signs, labels, lights}.
static func build(lvl: Level) -> Dictionary:
	var root := Node3D.new()
	root.name = "Signage"  # i18n-ignore (a node name)
	lvl.add_child(root, true)
	var counts := {"signs": 0, "labels": 0, "lights": 0}
	var board := _sign(lvl, root, NAME_BOARD, "NameBoard", NAME_AT)  # i18n-ignore (a node name)
	if board != null:
		_label(board, I18n.t(NAME_TEXT), Vector3(0, 0.1, 0.089), 0.0, 0.34, GOLD, counts)
		_label(board, I18n.t(BRANCH_TEXT), Vector3(0, -0.24, 0.089), 0.0, 0.105, Color(0.95, 0.9, 0.74), counts)
		_light(board, Vector3(0, 0.3, 0.9), 5.0, 0.9, counts)
		counts.signs += 1
	var blade := _sign(lvl, root, BLADE, "BladeSign", BLADE_AT)  # i18n-ignore (a node name)
	if blade != null:
		for sx: float in [-1.0, 1.0]:
			_label(blade, I18n.t(BLADE_TEXT), Vector3(sx * 0.049, -0.62, 0.86), sx * PI / 2.0, 0.17, GOLD, counts)
		_light(blade, Vector3(0, -0.2, 1.42), 4.0, 1.0, counts)
		counts.signs += 1
	for i in OPEN_AT.size():
		var open := _sign(lvl, root, OPEN, "OpenSign%d" % i, OPEN_AT[i])  # i18n-ignore (a node name)
		if open != null:
			var word := _label(open, I18n.t(OPEN_TEXT), Vector3(0, 0.0, 0.128), 0.0, 0.24, INK, counts)
			word.outline_size = 10  # heavier strokes: the lit face behind it blooms
			word.outline_modulate = INK
			_light(open, Vector3(0, 0.0, 0.5), 2.5, 0.35, counts)
			counts.signs += 1
	last_counts = counts
	return counts


## The model `file` at `at` (unmirrored), or null without it. The signs are symmetric across x, so a
## mirrored layout only moves them.
static func _sign(lvl: Level, root: Node3D, file: String, n: String, at: Vector3) -> Node3D:
	if not has_model(file):
		return null
	var packed := load(MODELS + file + ".glb") as PackedScene
	if packed == null:
		return null
	var node := packed.instantiate() as Node3D
	node.name = n
	node.position = lvl._m(at)
	for mi: MeshInstance3D in node.find_children("*", "MeshInstance3D", true, false):
		mi.set_meta("no_batch", true)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if String(mi.name).ends_with("enamel"):
			mi.material_override = enamel()
	root.add_child(node, true)
	return node


## The enamel faces' material, made once.
static func enamel() -> StandardMaterial3D:
	if _enamel == null:
		_enamel = StandardMaterial3D.new()
		_enamel.roughness = 0.3
		_enamel.albedo_color = Color(ENAMEL_VALUE, ENAMEL_VALUE, ENAMEL_VALUE)
		if ResourceLoader.exists(ENAMEL):
			_enamel.albedo_texture = load(ENAMEL)
		else:
			_enamel.albedo_color = Color(0.12, 0.35, 0.29)
	return _enamel


## Wording on a sign's face: `height` is a capital's line height (m); it faces +z turned by `yaw`.
static func _label(parent: Node3D, text: String, at: Vector3, yaw: float, height: float, ink: Color, counts: Dictionary) -> Label3D:
	var l := Label3D.new()
	l.name = "Wording"  # i18n-ignore (a node name)
	l.text = text
	l.font_size = 96
	l.pixel_size = height / 96.0
	l.outline_size = 0
	l.modulate = ink
	l.shaded = false
	l.double_sided = false
	l.line_spacing = -8.0
	l.position = at
	l.rotation.y = yaw
	l.visibility_range_end = 60.0
	parent.add_child(l, true)
	counts.labels += 1
	return l


static func _light(parent: Node3D, at: Vector3, reach: float, energy: float, counts: Dictionary) -> void:
	var o := OmniLight3D.new()
	o.name = "Glow"  # i18n-ignore (a node name)
	o.position = at
	o.omni_range = reach
	o.light_energy = energy
	o.light_color = WARM
	o.shadow_enabled = false
	parent.add_child(o, true)
	counts.lights += 1
