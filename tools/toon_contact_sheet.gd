extends SceneTree
## Renders every cartoon-body pose (#332) side by side, labelled, and saves
## user://toon_contact_sheet.png. Needs a window:
##   "$(godot_bin)" --path . --resolution 1800x700 --script res://tools/toon_contact_sheet.gd
## Optional: -- --mask=mask_fox to wear a locker mask on every body.

const POSES := [
	["idle", {}], ["walk", {"speed": 1.6}], ["run", {"speed": 5.5}], ["crouch", {"crouching": true}],
	["crouch_walk", {"crouching": true, "speed": 1.0}], ["carry", {"carrying": true}], ["aim", {"aiming": true}],
	["punch", {"punching": true}], ["hands_up", {"cuffed": true}], ["grabbed", {"held": true}],
	["stagger", {"staggered": true}], ["tied", {"tied": true}], ["dragged", {"dragged": true}],
	["ko", {"knocked_out": true}],
]


func _initialize() -> void:
	var root3d := Node3D.new()
	root.add_child(root3d)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.82, 0.85, 0.9)
	env.environment.ambient_light_color = Color.WHITE
	env.environment.ambient_light_energy = 0.6
	root3d.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, -30, 0)
	root3d.add_child(sun)
	var mask := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--mask="):
			mask = a.get_slice("=", 1)
	var bodies: Array = []
	var gap := 1.5
	var x0 := -gap * (POSES.size() - 1) / 2.0
	for i in POSES.size():
		var b := ToonBody.new()
		b.force_build = true
		root3d.add_child(b)
		b.position = Vector3(x0 + gap * i, 0, 0)
		b.rotation.y = PI * 0.85  # three-quarter view, facing the camera
		var col := Color.from_hsv(float(i) / POSES.size(), 0.6, 0.85)
		b.set_look({"color": col}, Color(1, 0.85, 0.1), Unlocks.get_def(mask).look if mask != "" else {})
		var label := Label3D.new()
		label.text = POSES[i][0]
		label.font_size = 48
		label.outline_size = 8
		label.position = b.position + Vector3(0, 2.3, 0)
		label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		root3d.add_child(label)
		bodies.append(b)
	var cam := Camera3D.new()
	cam.position = Vector3(0, 1.4, 13.0)
	cam.fov = 38
	root3d.add_child(cam)
	cam.look_at(Vector3(0, 0.9, 0))
	for f in 90:
		for i in bodies.size():
			var s: Dictionary = (POSES[i][1] as Dictionary).duplicate()
			s["masked"] = mask != ""
			if POSES[i][0] == "punch" and f % 30 == 20:
				bodies[i].punch_now()
			bodies[i].apply_state(s, 1.0 / 60.0)
		await process_frame
	await RenderingServer.frame_post_draw
	var path := "user://toon_contact_sheet.png"
	root.get_texture().get_image().save_png(path)
	print("[toon] saved ", ProjectSettings.globalize_path(path))
	quit()
