extends SceneTree
## Dev tool: what you hold in first person (#262, #69 hands), one item after
## another, saved as one contact sheet. Needs a window (not --headless):
##   "$(godot_bin)" --path . --resolution 1280x720 --script res://tools/held_contact_sheet.gd \
##       -- --out=.smoke/held_sheet.png [--fov=80]
## Each cell is the lower right of the view (from just left of centre), where
## items are held and aimed.

## Loaded at run time: preloading would compile them before the autoloads
## (Profile, Settings) they use exist.
const TOOL_ITEM := "res://scripts/gameplay/tool_item.gd"
const LOOT_BAG := "res://scripts/gameplay/loot_bag.gd"
const HELD_VIEW := "res://scripts/gameplay/held_view.gd"
const ITEMS: Array[String] = ["drill", "laptop", "lockpicks", "bolt_cutters", "glass_cutter", "jammer",
	"keycard_cloner", "spreader", "emp", "smoke", "pistol", "pistol:aim", "taser", "bag", "crate", "cash_box"]
const COLS := 4

var _out := ".smoke/held_sheet.png"
var _fov := 80.0
var _frames := 0
var _i := 0
var _cells: Array[Image] = []
var _heist: Node
var _view: Node3D
var _cam: Camera3D


## Stands in for heist.gd: hands HeldView the item we "carry".
class Stub:
	extends Node
	var item: Node = null

	func carried_item(_p: int):
		return item


func _init() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.get_slice("=", 1)
		elif a.begins_with("--fov="):
			_fov = float(a.get_slice("=", 1))


func _build() -> void:
	var root := Node3D.new()
	get_root().add_child(root)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.45, 0.47, 0.5)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.6, 0.6, 0.62)
	root.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, 30, 0)
	root.add_child(sun)
	_heist = Stub.new()
	root.add_child(_heist)
	_cam = Camera3D.new()
	_cam.fov = _fov
	_cam.near = 0.05
	root.add_child(_cam)
	_cam.make_current()
	_view = load(HELD_VIEW).new()
	_view.heist = _heist
	_view.peer = 1
	_cam.add_child(_view)


func _item(spec: String) -> Node:
	var id := spec.get_slice(":", 0)
	var it: Node
	if id in ["bag", "crate", "cash_box"]:
		var b: Node = load(LOOT_BAG).new()
		b.kind = {"bag": "vault", "crate": "crate", "cash_box": "count"}[id]
		it = b
	else:
		var t: Node = load(TOOL_ITEM).new()
		t.tool_id = id
		it = t
	it.position = Vector3(0, -50, 0)  # out of the way
	get_root().add_child(it)
	return it


func _process(_d: float) -> bool:
	_frames += 1
	if _frames == 1:
		_build()
		return false
	# Each item: set it, wait for the raise to finish, grab the lower right.
	var step := (_frames - 2) % 30
	if step == 0:
		if _i >= ITEMS.size():
			_save()
			return true
		if _heist.item != null:
			_heist.item.queue_free()
		_heist.item = _item(ITEMS[_i])
		_view.aiming = ITEMS[_i].ends_with(":aim")
	elif step == 29:
		var img := get_root().get_texture().get_image()
		var w := img.get_width()
		var h := img.get_height()
		_cells.append(img.get_region(Rect2i(w * 3 / 10, h * 3 / 8, w * 7 / 10, h * 5 / 8)))
		_i += 1
	return false


func _save() -> void:
	var cw := _cells[0].get_width()
	var ch := _cells[0].get_height()
	var rows := ceili(_cells.size() / float(COLS))
	var sheet := Image.create(cw * COLS, ch * rows, false, _cells[0].get_format())
	for i in _cells.size():
		sheet.blit_rect(_cells[i], Rect2i(Vector2i.ZERO, Vector2i(cw, ch)), Vector2i((i % COLS) * cw, (i / COLS) * ch))
	sheet.save_png(_out)
	print("[sheet] saved ", _out)
