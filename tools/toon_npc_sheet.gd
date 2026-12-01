extends SceneTree
## Renders the cartoon NPCs (#333) and saves user://toon_npc_sheet.png: the top
## row is every role standing about (guard, police, staff, three civilians), the
## bottom row every NPC pose on a civilian, each labelled. Needs a window:
##   "$(godot_bin)" --path . --resolution 1800x900 --script res://tools/toon_npc_sheet.gd

const ROLES := [["guard", "GuardHall", Color.WHITE], ["police", "Officer1", Color.WHITE],
	["staff", "Teller", Color(0.25, 0.4, 0.7)], ["civilian", "Customer1", Color(0.75, 0.3, 0.3)],
	["civilian", "Customer2", Color(0.3, 0.6, 0.35)], ["civilian", "Customer7", Color(0.8, 0.65, 0.2)]]
const POSES := ["talk", "work", "shocked", "cower", "phone", "coffee", "no", "arms_folded", "lean",
	"interact", "hands_up", "tied", "out"]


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
	var gap := 1.45
	var n_top := ROLES.size()
	for i in n_top:
		var r: Array = ROLES[i]
		_add(root3d, ToonNpc.for_role(r[0], r[1], r[2]), Vector3(-gap * (n_top - 1) / 2.0 + gap * i, 2.6, 0), "", r[0])
	for i in POSES.size():
		var b := ToonNpc.for_role("civilian", "Customer4", Color(0.55, 0.45, 0.75))
		_add(root3d, b, Vector3(-gap * (POSES.size() - 1) / 2.0 + gap * i, 0, 0), POSES[i], POSES[i])
	var cam := Camera3D.new()
	cam.position = Vector3(0, 2.2, 15.5)
	cam.fov = 42
	root3d.add_child(cam)
	cam.look_at(Vector3(0, 2.0, 0))
	for f in 90:
		await process_frame
	await RenderingServer.frame_post_draw
	var path := "user://toon_npc_sheet.png"
	root.get_texture().get_image().save_png(path)
	print("[toon] saved ", ProjectSettings.globalize_path(path))
	quit()


func _add(parent: Node3D, b: ToonNpc, pos: Vector3, pose: String, text: String) -> void:
	b.force_build = true
	parent.add_child(b)
	b.position = pos
	b.rotation.y = PI * 0.85  # three-quarter view toward the camera
	b.set_pose(pose)
	var label := Label3D.new()
	label.text = text
	label.font_size = 40
	label.outline_size = 8
	label.position = pos + Vector3(0, 2.25, 0)
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	parent.add_child(label)
