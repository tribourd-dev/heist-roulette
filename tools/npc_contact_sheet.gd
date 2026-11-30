extends SceneTree
## Dev tool: renders NPC animation clips side by side into one screenshot, to pick
## clips and check the retargeting (both bodies share the humanoid profile).
## Needs a window (not --headless):
##   "$(godot_bin)" --path . --resolution 1600x900 --script res://tools/npc_contact_sheet.gd \
##       -- --out=.smoke/npc_sheet.png --clips=Idle,Walk,Sprint --at=0.5
## Each clip is posed at --at (0..1 of its length). Odd columns use the female body.

const COLS := 6
var _frames := 0
var _out := ".smoke/npc_sheet.png"
var _todo: Array = []  # [body, clip, at]: posed once the bodies are ready


func _init() -> void:
	var clips: PackedStringArray = ["Idle", "Walk_Formal", "Sprint", "Crouch_Idle", "Sitting_Idle", "Death01"]
	var at := 0.5
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.get_slice("=", 1)
		elif a.begins_with("--clips="):
			clips = a.get_slice("=", 1).split(",")
		elif a.begins_with("--at="):
			at = float(a.get_slice("=", 1))
	var root := Node3D.new()
	get_root().add_child(root)
	var rows := ceili(clips.size() / float(COLS))
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = maxf(2.6 * rows, 2.6 * COLS * 9.0 / 16.0)
	cam.position = Vector3((COLS - 1) * 1.6 / 2.0, 1.0 - (rows - 1) * 2.6 / 2.0, 6.0)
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
	for i in clips.size():
		var body := NpcBody.new()
		body.force_build = true
		body.female = i % 2 == 1
		body.position = Vector3((i % COLS) * 1.6, -(i / COLS) * 2.6, 0)
		body.rotation_degrees.y = 180 + 25  # NPCs face -Z; turn them to the camera
		root.add_child(body)
		_todo.append([body, clips[i], at])
		var label := Label3D.new()
		label.text = clips[i]
		label.font_size = 28
		label.outline_size = 8
		label.position = body.position + Vector3(0, -0.25, 0.5)
		root.add_child(label)


func _process(_d: float) -> bool:
	_frames += 1
	if _frames == 2:
		for t in _todo:
			t[0].pose_at(t[1], t[2])
	if _frames == 30:
		get_root().get_texture().get_image().save_png(_out)
		print("[sheet] saved ", _out)
		return true
	return false
