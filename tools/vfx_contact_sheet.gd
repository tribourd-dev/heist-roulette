extends SceneTree
## Dev tool: every heist visual effect (#119, #289), one after another, saved
## as one contact sheet. Needs a window (not --headless):
##   "$(godot_bin)" --path . --resolution 1280x720 --script res://tools/vfx_contact_sheet.gd \
##       -- --out=.smoke/vfx_sheet.png
## Each cell is the effect a moment after it fires, on a floor in front of a wall.

## Loaded at run time: preloading would compile it before the autoloads it uses.
const VFX := "res://scripts/vfx/vfx.gd"
const EFFECTS: Array[String] = ["sparks", "shards", "glint", "splinters", "chain", "static",
	"dust", "screen", "smoke", "loot_pop"]
const COLS := 5
const WAIT := 12  # frames between firing and the picture (~0.2 s)
const STEP := WAIT * 4 + 2  # frames per effect; the last one is cleared first

var _out := ".smoke/vfx_sheet.png"
var _frames := 0
var _i := 0
var _cells: Array[Image] = []
var _vfx: Node


func _init() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.get_slice("=", 1)


func _build() -> void:
	var root := Node3D.new()
	get_root().add_child(root)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.3, 0.32, 0.36)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.5, 0.5, 0.52)
	root.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, 30, 0)
	root.add_child(sun)
	var floor_mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(8, 8)
	floor_mi.mesh = pm
	root.add_child(floor_mi)
	var wall := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(8, 4, 0.2)
	wall.mesh = bm
	wall.position = Vector3(0, 2, -1.5)
	root.add_child(wall)
	var cam := Camera3D.new()
	cam.fov = 60.0
	cam.position = Vector3(0, 1.3, 2.6)
	root.add_child(cam)
	cam.look_at(Vector3(0, 0.6, 0))
	cam.make_current()
	var stub := Node.new()  # stands in for heist.gd: no events, no synced effects
	root.add_child(stub)
	_vfx = load(VFX).new()
	_vfx.heist = stub
	stub.add_child(_vfx)


func _process(_d: float) -> bool:
	_frames += 1
	if _frames == 1:
		_build()
		return false
	var step := (_frames - 2) % STEP
	if step == 0:
		if _i >= EFFECTS.size():
			_save()
			return true
		for c in _vfx.get_children():
			c.free()  # one effect per cell
		var e := EFFECTS[_i]
		var at := Vector3(0, 0.6, -1.3) if e == "screen" else Vector3(0, 0.15, 0)
		_vfx.spawn(e, at, "+$12,500" if e == "loot_pop" else "")
	elif step == WAIT * (4 if EFFECTS[_i] == "smoke" else 1):
		var img := get_root().get_texture().get_image()
		var w := img.get_width()
		var h := img.get_height()
		_cells.append(img.get_region(Rect2i(w / 4, h / 8, w / 2, h * 3 / 4)))
		_i += 1
		_frames += STEP - step - 1  # straight on to the next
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
