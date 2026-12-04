class_name PhotoStage
extends Node3D
## The little world a crew photo is taken in (#424): backdrop, light, camera
## and the crew as posed ToonBody stand-ins with their props. The crew photo
## (crew_photo_view.gd) and the Lineup's mugshot ballot (lineup_screen.gd)
## both draw through it, so the vote and the photo are the same line-up.
##
## Put it in a SubViewport with its own world, then build(photo). It keeps
## the bodies breathing and a clean run's bills falling while it's visible.
## Headless builds no meshes (ToonBody's own rule); the nodes and data still
## exist, so tests run.

const PlayerScript := preload("res://scripts/gameplay/player.gd")
## Between two players in the line-up (m), and the camera.
const SPACING := 1.2
const CAM_POS := Vector3(0, 1.25, 5.0)
const CAM_LOOK := Vector3(0, 0.95, 0)
const CAM_FOV := 38.0
## The longest step the bodies' animation takes at once (s).
const STEP := 1.0 / 30.0
## The backdrop per mood: wall, floor.
const BACKDROPS := {
	"clean": [Color(0.98, 0.78, 0.3), Color(0.45, 0.3, 0.2)],
	"loud": [Color(0.55, 0.42, 0.36), Color(0.25, 0.22, 0.22)],
	"busted": [Color(0.72, 0.76, 0.8), Color(0.3, 0.32, 0.36)],
}
const CASH := Color(0.35, 0.75, 0.35)
const GOLD := Color(0.96, 0.74, 0.2)
## Where a member's head is, above their feet (m): what a click aims at.
const HEAD_Y := 1.3

var camera: Camera3D
## Off: the bodies and bills stand still (whoever shows the stage turns it off
## while it's hidden: a Node3D under a SubViewport is always "visible").
var active := true
var _bodies: Array[ToonBody] = []
var _roots := {}  # id -> the member's root (feet)
## Falling bills in a clean run's photo: [node, speed].
var _bills: Array = []


func _ready() -> void:
	name = "Stage"  # i18n-ignore (a node name)


## Pure: where each of `n` players stands (x, m), centred.
static func line_up(n: int) -> Array[float]:
	var out: Array[float] = []
	for i in n:
		out.append((i - (n - 1) / 2.0) * SPACING)
	return out


## Builds the scene for `photo` ({mood, crew: [{id, name, pose, props, singed, outfit, mask}]}).
func build(photo: Dictionary) -> void:
	var mood := str(photo.get("mood", "clean"))
	var colors: Array = BACKDROPS.get(mood, BACKDROPS.clean)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = colors[0]
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(1, 1, 1)
	env.ambient_light_energy = 0.55
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.light_energy = 1.1
	sun.shadow_enabled = true
	sun.rotation = Vector3(deg_to_rad(-40), deg_to_rad(20), 0)
	add_child(sun)
	camera = Camera3D.new()
	camera.fov = CAM_FOV
	camera.position = CAM_POS
	add_child(camera)
	camera.look_at_from_position(CAM_POS, CAM_LOOK, Vector3.UP)
	camera.current = true
	box(self, Vector3(14, 0.2, 8), Vector3(0, -0.1, 1), colors[1])  # floor
	box(self, Vector3(14, 6, 0.2), Vector3(0, 3, -1.4), colors[0])  # wall
	match mood:
		"busted":
			_height_chart()
		"loud":
			for i in 7:
				var puff := sphere(self, 0.35 + 0.1 * (i % 3), Vector3(-3.2 + i * 1.05, 2.3 + 0.3 * sin(i * 1.7), -1.1),
					Color(0.3, 0.3, 0.3, 0.55))
				puff.scale.y = 0.7
		_:
			_bills_fall()
	var crew: Array = photo.get("crew", [])
	var xs := line_up(crew.size())
	for i in crew.size():
		_add_member(crew[i], xs[i])


## The member `id`'s root (their feet), or null.
func member(id: int) -> Node3D:
	return _roots.get(id)


func bodies() -> Array[ToonBody]:
	return _bodies


## Which member a point in the viewport's pixels (`at`) is on: the one whose
## head is nearest across, within half a SPACING; 0 for none.
func member_at(at: Vector2) -> int:
	if camera == null:
		return 0
	var best := 0
	var best_d := INF
	var reach := absf(_screen_x(Vector3(SPACING, HEAD_Y, 0)) - _screen_x(Vector3(0, HEAD_Y, 0))) / 2.0
	for id: int in _roots:
		var feet: Vector3 = (_roots[id] as Node3D).position
		var head := camera.unproject_position(feet + Vector3(0, HEAD_Y, 0))
		var floor_y := camera.unproject_position(feet).y
		if at.y < head.y - reach or at.y > floor_y:
			continue  # above their head or below their feet
		var d := absf(at.x - head.x)
		if d <= reach and d < best_d:
			best = id
			best_d = d
	return best


func _screen_x(p: Vector3) -> float:
	return camera.unproject_position(p).x


func _process(delta: float) -> void:
	if not active:
		return
	for b in _bodies:
		b.apply_state(b.get_meta("photo_state"), minf(delta, STEP))  # a hitch mustn't blow up the spring
	if float(Settings.get_value("camera_motion")) > 0.0:
		for bill: Array in _bills:
			var n: Node3D = bill[0]
			n.position.y -= float(bill[1]) * delta
			n.rotation.y += delta * 2.0
			if n.position.y < 0.05:
				n.position.y = 3.0


func _add_member(c: Dictionary, x: float) -> void:
	var root := Node3D.new()
	root.name = "Member%d" % int(c.id)
	root.position = Vector3(x, 0, 0.3 if c.pose == "tied" else 0.0)
	root.rotation.y = PI + (0.5 if c.pose == "tied" else 0.0)  # face the camera (a ToonBody faces -Z)
	add_child(root)
	_roots[int(c.id)] = root
	var t := ToonBody.new()
	t.force_build = DisplayServer.get_name() != "headless"
	root.add_child(t)
	var outfit := Unlocks.get_def(str(c.get("outfit", "")))
	var look: Dictionary = (outfit.look if not outfit.is_empty() else {"color": Color(0.2, 0.2, 0.22)}).duplicate()
	if c.get("singed", false):
		look["color"] = (look.get("color", Color(0.2, 0.2, 0.22)) as Color).darkened(0.45)
	var mask := Unlocks.get_def(str(c.get("mask", "")))
	t.set_look(look, PlayerScript.color_for_peer(int(c.id)), mask.look if not mask.is_empty() else {})
	t.set_meta("photo_state", {"npc_pose": str(c.pose), "masked": false})  # masks off for the camera: faces
	for i in 30:  # settle into the pose (small steps: the squash spring is explicit)
		t.apply_state(t.get_meta("photo_state"), STEP)
	_bodies.append(t)
	if t.built:
		var before := t.find_children("*", "MeshInstance3D", true, false)
		for p: String in c.get("props", []):
			_prop(t, p, c)
		for mi: MeshInstance3D in t.find_children("*", "MeshInstance3D", true, false):
			if not mi in before:
				mi.set_meta(ToonKitSkin.KEEP_META, true)  # a prop: the kit draws the body, not this
		var skin := ToonKitSkin.attach(t, int(c.id))  # the crew's toon kit look (#423)
		if skin != null and c.get("look") is Dictionary and not c.look.is_empty():
			skin.set_appearance(c.look)  # their own saved face, as in the heist
			t.apply_state(t.get_meta("photo_state"), STEP)


## Builds prop `p` on toon `t` (body space: -Z is the front).
func _prop(t: ToonBody, p: String, c: Dictionary) -> void:
	match p:
		"cash":
			for i in 3:
				var b := box(t.part("mitt_r"), Vector3(0.2, 0.02, 0.1), Vector3(0.05 * i - 0.05, 0.1 + 0.02 * i, -0.05), CASH)
				b.rotation.y = 0.35 * (i - 1)
			box(t, Vector3(0.36, 0.16, 0.22), Vector3(-0.55, 0.08, -0.2), CASH)  # a stack at their feet
		"bag":
			var bag := ItemModels.make("bag")
			if bag != null:
				t.add_child(bag)
				bag.position = Vector3(0, 0.55, -0.5)
			else:
				sphere(t, 0.3, Vector3(0, 0.85, -0.5), Color(0.35, 0.25, 0.15))
		"statue":
			var s := Node3D.new()
			s.position = Vector3(0, 0.95, -0.55)
			t.add_child(s)
			var bodyc := CapsuleMesh.new()
			bodyc.radius = 0.16
			bodyc.height = 1.9
			var mi := mesh_in(s, bodyc, GOLD, true)
			mi.rotation.z = PI / 2.0
			sphere(s, 0.2, Vector3(1.05, 0.05, 0), GOLD)
			box(s, Vector3(0.1, 0.5, 0.1), Vector3(0.75, 0.3, 0), GOLD).rotation.z = -0.5  # a heroic arm
		"cuffs":
			for side in ["mitt_l", "mitt_r"]:
				var tor := TorusMesh.new()
				tor.inner_radius = 0.09
				tor.outer_radius = 0.13
				var cuff := mesh_in(t.part(side), tor, Color(0.75, 0.77, 0.8), false)
				cuff.position.y = -0.12
		"rope":
			for y in [-0.3, 0.0, 0.25]:
				var tor := TorusMesh.new()
				tor.inner_radius = 0.37
				tor.outer_radius = 0.43
				var r := mesh_in(t.part("body"), tor, Color(0.62, 0.48, 0.3), false)
				r.position.y = y
		"phone":
			box(t.part("mitt_r"), Vector3(0.07, 0.16, 0.03), Vector3(-0.05, 0.05, 0), Color(0.08, 0.08, 0.1))
		"placard":
			var board := box(t, Vector3(0.62, 0.3, 0.03), Vector3(0, 0.75 if c.pose == "cower" else 0.95, -0.62), Color(0.08, 0.08, 0.1))
			var l := Label3D.new()
			l.text = str(c.get("name", ""))  # i18n-ignore (a player's name)
			l.font_size = placard_font(l.text, l.font if l.font != null else ThemeDB.fallback_font)
			l.pixel_size = 0.004
			l.outline_size = 0
			l.modulate = Color(0.95, 0.95, 0.9)
			l.position = Vector3(0, 0, -0.02)
			l.rotation.y = PI  # read from the front
			board.add_child(l)
		"soot":
			for i in 3:
				sphere(t.part("head"), 0.08 + 0.03 * i, Vector3(-0.12 + 0.12 * i, 0.42 + 0.1 * i, 0), Color(0.25, 0.25, 0.25, 0.7))


## The font size that fits `text` on a placard (0.62 m at 0.004 m a pixel:
## ~150 px), measured in `font` so wide scripts (CJK) fit too: 40 for a short
## name, down to 16.
const PLACARD_PX := 150.0
static func placard_font(text: String, font: Font) -> int:
	var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 40).x if font != null else 0.0
	if w <= PLACARD_PX:
		return 40
	return clampi(int(40.0 * PLACARD_PX / w), 16, 40)


func _height_chart() -> void:
	for i in 5:
		var y := 0.5 + 0.4 * i
		box(self, Vector3(9, 0.025, 0.01), Vector3(0, y, -1.28), Color(0.15, 0.15, 0.18))
		var l := Label3D.new()
		l.text = str(4 + i)  # a height mark
		l.font_size = 48
		l.pixel_size = 0.004
		l.modulate = Color(0.15, 0.15, 0.18)
		l.outline_size = 0
		l.position = Vector3(-3.6, y + 0.1, -1.27)
		add_child(l)


func _bills_fall() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 424  # the same bills on every peer
	for i in 18:
		var b := box(self, Vector3(0.2, 0.01, 0.1), Vector3(rng.randf_range(-3.6, 3.6), rng.randf_range(0.3, 3.0),
			rng.randf_range(-1.0, 1.4)), CASH)
		b.rotation = Vector3(rng.randf_range(-0.6, 0.6), rng.randf(), rng.randf_range(-0.6, 0.6))
		_bills.append([b, rng.randf_range(0.25, 0.5)])


static func mat(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 0.7
	if c.a < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return m


static func mesh_in(parent: Node3D, mesh: Mesh, c: Color, shiny: bool) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	var m := mat(c)
	if shiny:
		m.metallic = 0.8
		m.roughness = 0.3
	mi.material_override = m
	parent.add_child(mi)
	return mi


static func box(parent: Node3D, size: Vector3, pos: Vector3, c: Color) -> MeshInstance3D:
	var bm := BoxMesh.new()
	bm.size = size
	var mi := mesh_in(parent, bm, c, false)
	mi.position = pos
	return mi


static func sphere(parent: Node3D, r: float, pos: Vector3, c: Color) -> MeshInstance3D:
	var sm := SphereMesh.new()
	sm.radius = r
	sm.height = r * 2.0
	var mi := mesh_in(parent, sm, c, false)
	mi.position = pos
	return mi
