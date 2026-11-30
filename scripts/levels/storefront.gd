class_name Storefront
extends RefCounted
## A shop front on a building's outside wall (#118, the jewelry store): a
## striped awning over the door, a name board above it and a display window.
## Visual only: meshes and a Label3D, no collision, nothing on the navmesh.
## The name is a translation key: the Label3D translates it itself, so it
## follows a language change mid-heist (like the level's HOSTAGES label).
## Built in code from primitives like the rest of the greybox, mirrored with the
## layout (Level._m); an art pass can swap the meshes behind the node names.

const AWNING_A := Color(0.55, 0.1, 0.18)  # deep red
const AWNING_B := Color(0.93, 0.88, 0.76)  # cream
const BOARD := Color(0.08, 0.1, 0.16)
const GOLD := Color(1.0, 0.8, 0.3)
const GLASS := Color(0.3, 0.45, 0.6, 0.45)
const FRAME := Color(0.2, 0.17, 0.14)
const STRIPES := 6


## The awning and the name board over a door. `door` is the door's centre on
## the wall line at floor height, `out` the wall's outward normal (unmirrored),
## `width` the door's width.
static func add_entrance(level: Level, door: Vector3, out: Vector3, width: float, title: String) -> Node3D:
	var root := _root(level, "Storefront", door, out)  # i18n-ignore (a node name)
	var face := Level.WALL_T / 2.0
	# Awning: stripes across the door, sloping down and away from the wall.
	var w := width + 1.2
	for i in STRIPES:
		var stripe := _box(root, "Awning%d" % i, Vector3(w / STRIPES, 0.06, 0.95), AWNING_A if i % 2 == 0 else AWNING_B, true)
		stripe.position = Vector3(-w / 2.0 + (i + 0.5) * w / STRIPES, 2.75, face + 0.45)
		stripe.rotation.x = deg_to_rad(14.0)  # the outer edge lower
	var valance := _box(root, "Valance", Vector3(w, 0.18, 0.04), AWNING_A)
	valance.position = Vector3(0, 2.58, face + 0.92)
	# The name board above the awning, and the name in gold.
	var board := _box(root, "Board", Vector3(w + 0.4, 0.5, 0.06), BOARD)
	board.position = Vector3(0, 3.2, face + 0.03)
	var label := Label3D.new()
	label.name = "Name"
	label.text = title
	label.font_size = 64
	label.outline_size = 10
	label.pixel_size = 0.004
	label.modulate = GOLD
	label.position = Vector3(0, 3.2, face + 0.07)
	root.add_child(label)
	return root


## A display window on the outside wall, centred at `center` (wall line, floor
## height): a framed glass pane with a few jewels on a velvet shelf behind it.
static func add_window(level: Level, center: Vector3, out: Vector3, width: float) -> Node3D:
	var root := _root(level, "ShopWindow", center, out)
	var face := Level.WALL_T / 2.0
	var shelf := _box(root, "Shelf", Vector3(width, 0.06, 0.16), Color(0.35, 0.12, 0.4))
	shelf.position = Vector3(0, 1.0, face + 0.08)
	var back := _box(root, "Backing", Vector3(width, 1.2, 0.01), Color(0.12, 0.1, 0.14))
	back.position = Vector3(0, 1.6, face + 0.005)
	for i in 5:
		var gem := MeshInstance3D.new()
		gem.name = "Jewel%d" % i
		var sm := SphereMesh.new()
		sm.radius = 0.05
		sm.height = 0.1
		sm.radial_segments = 6
		sm.rings = 3
		sm.material = _mat(GOLD if i % 2 == 0 else Color(0.55, 0.85, 1.0))
		gem.mesh = sm
		gem.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		gem.position = Vector3(-width / 2.0 + (i + 0.5) * width / 5.0, 1.08, face + 0.08)
		root.add_child(gem)
	var pane := _box(root, "Glass", Vector3(width, 1.3, 0.02), GLASS)
	pane.position = Vector3(0, 1.6, face + 0.17)
	for side in [-1.0, 1.0]:
		var post := _box(root, "Frame", Vector3(0.08, 1.46, 0.2), FRAME)
		post.position = Vector3(side * (width / 2.0 + 0.04), 1.6, face + 0.1)
	for y in [0.91, 2.29]:
		var bar := _box(root, "Frame", Vector3(width + 0.16, 0.08, 0.2), FRAME)
		bar.position = Vector3(0, y, face + 0.1)
	return root


## A node on the wall at `at`, its +Z along the outward normal (mirrored with the layout).
static func _root(level: Level, node_name: String, at: Vector3, out: Vector3) -> Node3D:
	var root := Node3D.new()
	root.name = node_name
	root.position = level._m(at)
	var o := Vector3(-out.x, 0, out.z) if level.mirrored else Vector3(out.x, 0, out.z)
	root.rotation.y = atan2(o.x, o.z)
	level.add_child(root, true)
	return root


static func _box(parent: Node3D, node_name: String, size: Vector3, color: Color, shadow := false) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	if not shadow:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var bm := BoxMesh.new()
	bm.size = size
	bm.material = _mat(color)
	mi.mesh = bm
	parent.add_child(mi, true)
	return mi


static var _materials := {}


static func _mat(color: Color) -> StandardMaterial3D:
	if not _materials.has(color):
		var m := StandardMaterial3D.new()
		m.albedo_color = color
		if color.a < 1.0:
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_materials[color] = m
	return _materials[color]
