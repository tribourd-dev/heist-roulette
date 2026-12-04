class_name WorldSign
extends Node3D
## A sign that is a thing in the world (#574): a board with its text printed on
## it, instead of a label floating in the air. Four mountings:
## - flat(): on a wall or an object's face, one-sided, facing +z after `yaw`;
## - standing(): two-sided, on a post down to the floor (a lobby sign, a stand);
## - hanging(): two-sided, on two rods up to a ceiling height;
## - lying(): face up on a surface (a desk, a parcel's lid), read from above.
## The text is set through `text` (both faces follow). Placeholder art: a box
## board and Label3D text (docs/ASSET_MANIFEST.md lists the real signage).

const DEPTH := 0.03
const MARGIN := 0.06
const POST_R := 0.025
const ROD_R := 0.012
## Text width per character, as a share of its height (a rough average).
const CHAR_W := 0.62

var text := "":
	set(v):
		text = v
		for l in _faces:
			l.text = v
		_fit()
var _faces: Array[Label3D] = []
var _board: MeshInstance3D
var _font_size := 32
var _pixel := 0.005
var _min_w := 0.0
## on_wall(): physics frames left before it looks for its wall, how far, its floor.
var _seek := 0
var _reach := 1.2
var _floor_y := 0.0


## A board with `txt` on its front (+z) and, if `two_sided`, its back. Centred
## on its origin; not yet in the tree.
static func make(txt: String, font_size := 32, ink := Color(0.12, 0.1, 0.08), paint := Color(0.92, 0.88, 0.76),
		two_sided := true, pixel_size := 0.005, min_width := 0.0) -> WorldSign:
	var s := WorldSign.new()
	s.name = "Sign"
	s._font_size = font_size
	s._pixel = pixel_size
	s._min_w = min_width
	s._board = MeshInstance3D.new()
	s._board.name = "Board"
	var bm := BoxMesh.new()
	var mat := StandardMaterial3D.new()
	mat.albedo_color = paint
	bm.material = mat
	s._board.mesh = bm
	s._board.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	s.add_child(s._board)
	for side in (2 if two_sided else 1):
		var l := Label3D.new()
		l.name = "Face%d" % side
		l.font_size = font_size
		l.pixel_size = pixel_size
		l.modulate = ink
		l.outline_size = 0
		l.double_sided = false
		l.position = Vector3(0, 0, (DEPTH / 2.0 + 0.002) * (1 if side == 0 else -1))
		l.rotation.y = 0.0 if side == 0 else PI
		l.visibility_range_end = 25.0
		s.add_child(l)
		s._faces.append(l)
	s.text = txt
	return s


## Board size from the text (a rough fit: lines and characters).
func _fit() -> void:
	if _board == null:
		return
	var lines := text.split("\n")
	var longest := 1
	for ln in lines:
		longest = maxi(longest, ln.length())
	var h := _font_size * _pixel
	var w := maxf(_min_w, longest * h * CHAR_W + MARGIN * 2.0)
	(_board.mesh as BoxMesh).size = Vector3(w, h * lines.size() * 1.15 + MARGIN * 2.0, DEPTH)


func size() -> Vector3:
	return (_board.mesh as BoxMesh).size


## One-sided, flat on a surface: its back against the surface, facing +z turned
## by `yaw`. `at` is where the surface is (the board's back).
static func flat(parent: Node, node_name: String, txt: String, at: Vector3, yaw := 0.0, font_size := 32,
		ink := Color(0.12, 0.1, 0.08), paint := Color(0.92, 0.88, 0.76), pixel_size := 0.005) -> WorldSign:
	var s := make(txt, font_size, ink, paint, false, pixel_size)
	s.name = node_name
	s.rotation.y = yaw
	s.position = at + Basis(Vector3.UP, yaw) * Vector3(0, 0, DEPTH / 2.0 + 0.005)
	parent.add_child(s, true)
	return s


## Two-sided, on a post from its bottom edge down to `floor_y` (parent space).
static func standing(parent: Node, node_name: String, txt: String, at: Vector3, floor_y: float, yaw := 0.0,
		font_size := 32, ink := Color(0.12, 0.1, 0.08), paint := Color(0.92, 0.88, 0.76), pixel_size := 0.005) -> WorldSign:
	var s := make(txt, font_size, ink, paint, true, pixel_size)
	s.name = node_name
	s.rotation.y = yaw
	s.position = at
	var bottom := at.y - s.size().y / 2.0
	if bottom - floor_y > 0.02:
		s._rod("Post", Vector3(0, -s.size().y / 2.0 - (bottom - floor_y) / 2.0, 0), bottom - floor_y, POST_R)  # i18n-ignore (node name)
		var foot := MeshInstance3D.new()
		foot.name = "Foot"
		var fm := CylinderMesh.new()
		fm.top_radius = 0.16
		fm.bottom_radius = 0.18
		fm.height = 0.03
		foot.mesh = fm
		foot.position = Vector3(0, floor_y - at.y + 0.015, 0)
		s.add_child(foot)
	parent.add_child(s, true)
	return s


## Two-sided, on two rods from its top edge up to `ceiling_y` (parent space).
static func hanging(parent: Node, node_name: String, txt: String, at: Vector3, ceiling_y: float, yaw := 0.0,
		font_size := 32, ink := Color(0.12, 0.1, 0.08), paint := Color(0.92, 0.88, 0.76), pixel_size := 0.005) -> WorldSign:
	var s := make(txt, font_size, ink, paint, true, pixel_size)
	s.name = node_name
	s.rotation.y = yaw
	s.position = at
	var top := at.y + s.size().y / 2.0
	if ceiling_y - top > 0.02:
		for x in [-1.0, 1.0]:
			s._rod("Rod", Vector3(x * (s.size().x / 2.0 - 0.05), s.size().y / 2.0 + (ceiling_y - top) / 2.0, 0),  # i18n-ignore (node name)
				ceiling_y - top, ROD_R)
	parent.add_child(s, true)
	return s


## Face up on a surface at height `at.y` (a desk, a lid): read from above.
static func lying(parent: Node, node_name: String, txt: String, at: Vector3, yaw := 0.0, font_size := 24,
		ink := Color(0.12, 0.1, 0.08), paint := Color(0.92, 0.88, 0.76), pixel_size := 0.004) -> WorldSign:
	var s := make(txt, font_size, ink, paint, false, pixel_size)
	s.name = node_name
	s.rotation = Vector3(-PI / 2.0, yaw, 0)
	s.position = at + Vector3(0, DEPTH / 2.0 + 0.003, 0)
	parent.add_child(s, true)
	return s


## On the nearest wall within `reach` m of `at` (parent space), found once
## the level's colliders are in (a couple of physics frames after it's added):
## flat on it, facing out. No wall in reach: it stands on a post down to
## `floor_y`. Two-sided until then. For signs whose wall side isn't known
## when they're built (a wall clock, a storey sign).
static func on_wall(parent: Node, node_name: String, txt: String, at: Vector3, floor_y: float, reach := 1.2,
		font_size := 32, ink := Color(0.12, 0.1, 0.08), paint := Color(0.92, 0.88, 0.76), pixel_size := 0.005) -> WorldSign:
	var s := make(txt, font_size, ink, paint, true, pixel_size)
	s.name = node_name
	s.position = at
	s._seek = 3
	s._reach = reach
	s._floor_y = floor_y
	parent.add_child(s, true)
	return s


func _physics_process(_delta: float) -> void:
	if _seek <= 0:
		set_physics_process(false)
		return
	_seek -= 1
	if _seek > 0:
		return
	var space := get_world_3d().direct_space_state if is_inside_tree() else null
	var from := global_position
	var best := {}
	for d: Vector3 in [Vector3.FORWARD, Vector3.BACK, Vector3.LEFT, Vector3.RIGHT]:
		if space == null:
			break
		var q := PhysicsRayQueryParameters3D.create(from, from + d * _reach)
		q.collision_mask = 1
		var hit := space.intersect_ray(q)
		if not hit.is_empty() and from.distance_to(hit.position) < 0.02:
			continue  # it starts inside something: not a wall to hang on
		if not hit.is_empty() and (best.is_empty() or from.distance_to(hit.position) < from.distance_to(best.position)):
			best = hit
	if best.is_empty():
		_post_or_hang(space, from)
		return
	var n: Vector3 = best.normal
	n.y = 0.0
	if not n.is_finite() or n.length() < 0.01:
		n = Vector3(from.x - best.position.x, 0.0, from.z - best.position.z)
	n = n.normalized()
	global_basis = Basis(Vector3.UP, atan2(n.x, n.z))
	global_position = Vector3(best.position.x, from.y, best.position.z) + n * (DEPTH / 2.0 + 0.005)
	if _faces.size() > 1:
		_faces[1].queue_free()  # its back is on the wall
		_faces.resize(1)


## No wall in reach: a post down to the floor under it (up to 3 m), else rods up
## to the ceiling over it (a sign in a wide arch), else a post to `_floor_y`.
func _post_or_hang(space: PhysicsDirectSpaceState3D, from: Vector3) -> void:
	var half := size().y / 2.0
	var down := space.intersect_ray(PhysicsRayQueryParameters3D.create(from + Vector3.DOWN * half, from + Vector3.DOWN * 3.0))
	if not down.is_empty():
		var drop: float = from.y - half - down.position.y
		_rod("Post", Vector3(0, -half - drop / 2.0, 0), drop, POST_R)  # i18n-ignore (node name)
		return
	var up := space.intersect_ray(PhysicsRayQueryParameters3D.create(from + Vector3.UP * half, from + Vector3.UP * 6.0))
	if not up.is_empty():
		var rise: float = up.position.y - from.y - half
		for x in [-1.0, 1.0]:
			_rod("Rod", Vector3(x * (size().x / 2.0 - 0.05), half + rise / 2.0, 0), rise, ROD_R)  # i18n-ignore (node name)
		return
	_rod("Post", Vector3(0, -half - (position.y - half - _floor_y) / 2.0, 0), position.y - half - _floor_y, POST_R)  # i18n-ignore (node name)


func _rod(n: String, at: Vector3, length: float, r: float) -> void:
	if length < 0.01:
		return
	var rod := MeshInstance3D.new()
	rod.name = n
	var cm := CylinderMesh.new()
	cm.top_radius = r
	cm.bottom_radius = r
	cm.height = length
	rod.mesh = cm
	rod.position = at
	rod.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(rod)
