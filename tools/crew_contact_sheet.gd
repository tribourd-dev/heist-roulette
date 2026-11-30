extends SceneTree
## Dev tool: renders crew bodies (#68) side by side, one per locker mask, in
## different outfits and player colours, facing the camera, to check how masks
## sit on the head and that crew read apart. Needs a window (not --headless):
##   "$(godot_bin)" --path . --resolution 1600x900 --script res://tools/crew_contact_sheet.gd \
##       -- --out=.smoke/crew_sheet.png [--zoom]
## --zoom frames the heads only.

const COLS := 5
const PEER_COLORS: Array[Color] = [Color(1, 0.4, 0.1), Color(0.2, 0.7, 1), Color(0.6, 1, 0.2), Color(1, 0.3, 0.8), Color(1, 0.9, 0.2)]

var _frames := 0
var _out := ".smoke/crew_sheet.png"


## A stand-in player: the capsule parts CrewBody hides and the state it reads.
class Sheet:
	extends CharacterBody3D
	var state := {}
	var color := Color.WHITE

	func body_state() -> Dictionary:
		return state

	func color_for_peer(_id: int) -> Color:
		return color


var _zoom := false


func _init() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.get_slice("=", 1)
		elif a == "--zoom":
			_zoom = true


## Built on the first frame, once the tree is running.
func _build() -> void:
	var zoom := _zoom
	var masks := Unlocks.ids_of("mask")
	var outfits := Unlocks.ids_of("outfit")
	var root := Node3D.new()
	get_root().add_child(root)
	var rows := ceili(masks.size() / float(COLS))
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	var cols := masks.size() if zoom else COLS  # zoom: one row, heads close together
	var step := 0.6 if zoom else 1.2
	if zoom:
		cam.size = cols * step * 9.0 / 16.0
		cam.position = Vector3((cols - 1) * step / 2.0, 1.5, 6.0)
	else:
		cam.size = maxf(2.4 * rows, 2.4 * COLS * 9.0 / 16.0)
		cam.position = Vector3((COLS - 1) * step / 2.0, 1.0 - (rows - 1) * 2.4 / 2.0, 6.0)
	root.add_child(cam)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-40, 35, 0)
	root.add_child(sun)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.28, 0.3, 0.33)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.55, 0.55, 0.6)
	root.add_child(env)
	for i in masks.size():
		var p := Sheet.new()
		p.name = str(i + 2)
		p.color = PEER_COLORS[i % PEER_COLORS.size()]
		var outfit: Dictionary = Unlocks.get_def(outfits[i % outfits.size()])
		p.state = {"masked": true, "mask_look": Unlocks.get_def(masks[i]).look, "outfit_color": outfit.look.color}
		p.position = Vector3((i % cols) * step, -(i / cols) * 2.4, 0)
		p.rotation_degrees.y = 180 + 20  # crew face -Z; turn them to the camera
		p.set_multiplayer_authority(999)  # a remote copy: it gets a crew body
		root.add_child(p)
		var b := CrewBody.attach(p, true)
		var label := Label3D.new()
		label.text = str(Unlocks.get_def(masks[i]).get("name", masks[i]))
		label.font_size = 20 if zoom else 28
		label.outline_size = 8
		label.position = p.position + Vector3(0, 1.05 if zoom else -0.25, 0.5)
		root.add_child(label)


func _process(_d: float) -> bool:
	_frames += 1
	if _frames == 1:
		_build()
	if _frames == 40:
		get_root().get_texture().get_image().save_png(_out)
		print("[sheet] saved ", _out)
		return true
	return false
