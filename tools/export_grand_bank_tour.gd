extends SceneTree
## Dev tool (never shipped): exports the Grand Bank (layout seed 0, with the
## texture pack's finishes) as OUTPUT_DIR/bank.glb plus bank.json (box colliders,
## rooms, signs, lights) for tools/grand_bank_tour/, the shareable walkthrough.
## Run after importing the project:
##   godot --headless --path . --script tools/export_grand_bank_tour.gd -- OUTPUT_DIR
## Everything game-side is loaded at run time (load(), untyped): a --script is
## compiled before the autoloads exist, so naming a game class here would fail.

var export_root := Node3D.new()
var boxes: Array = []
var signs: Array = []
var gates: Array = []
var lights: Array = []


func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	var dir := OS.get_cmdline_user_args()[0]
	var game: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	var heist := get_first_node_in_group("heist")
	heist.set_level("grand_bank")
	heist.set_seed(0)
	var bank: Node = heist.level
	if DisplayServer.get_name() == "headless":
		bank.apply_surface_finishes()
	var plan: GDScript = load("res://scripts/levels/grand_bank/grand_bank_rooms.gd")
	gates = bank.obstacles.values()
	root.add_child(export_root)
	collect(bank)
	var vault: Node3D = bank.obstacles.get("vault_door")
	if vault != null:
		collect(vault, false, Vector3(3.3, 0, 0))
	var state := GLTFState.new()
	var document := GLTFDocument.new()
	var err := document.append_from_scene(export_root, state)
	if err == OK:
		err = document.write_to_filesystem(state, dir.path_join("bank.glb"))
	var points: Array = []
	for k: int in range(-2, 4):
		points.append(xyz(plan.STOREY_POINTS[k]))
	var rooms: Array = []
	for room: Dictionary in plan.rooms():
		var rects: Array = []
		for rect: Rect2 in room.rects:
			rects.append([rect.position.x, rect.position.y, rect.size.x, rect.size.y])
		rooms.append([room.k, room.name, room.kind, rects])
	var file := FileAccess.open(dir.path_join("bank.json"), FileAccess.WRITE)
	file.store_string(JSON.stringify({"boxes": boxes, "signs": signs, "points": points,
		"rooms": rooms, "lights": lights, "spawn": xyz(Vector3(8, 0, 18.2))}))
	file.close()
	print("Grand Bank: %d meshes, %d box colliders, GLB status %d" % [export_root.get_child_count(), boxes.size(), err])
	game.free()
	export_root.free()
	quit(err)


func collect(node: Node, gate := false, offset := Vector3.ZERO) -> void:
	gate = gate or (offset == Vector3.ZERO and node in gates)
	if node is MeshInstance3D and node.mesh != null and node.visible and not gate:
		var mi := MeshInstance3D.new()
		mi.name = node.name
		mi.mesh = node.mesh
		mi.material_override = node.material_override
		for i in node.mesh.get_surface_count():
			mi.set_surface_override_material(i, node.get_surface_override_material(i))
		mi.transform = node.global_transform
		mi.position += offset
		export_root.add_child(mi, true)
	elif node is MultiMeshInstance3D and node.multimesh != null and not gate:
		var mm: MultiMesh = node.multimesh
		var count := mm.visible_instance_count if mm.visible_instance_count >= 0 else mm.instance_count
		for i in count:
			var piece := MeshInstance3D.new()
			piece.mesh = mm.mesh
			piece.transform = node.global_transform * mm.get_instance_transform(i)
			export_root.add_child(piece, true)
	elif node is OmniLight3D and node.has_meta("tour_light"):
		lights.append([xyz(node.global_position), node.light_color.to_html(false), node.light_energy, node.omni_range])
	elif node is CollisionShape3D and not gate and offset == Vector3.ZERO and not node.disabled and node.shape is BoxShape3D:
		var body := node.get_parent() as StaticBody3D
		if body != null and body.collision_layer & 1:
			var t: Transform3D = node.global_transform
			boxes.append([xyz(t.origin), xyz(node.shape.size), t.basis.get_euler().y])
	elif node is Label3D and String(node.name).begins_with("LandmarkSign"):
		signs.append([node.text, xyz(node.global_position), node.pixel_size, node.billboard != 0])
	elif node is Label3D and String(node.name) == "FriezeName":
		# The tour draws a sign size * 590 m wide (at most 8 m): the frieze's full 8 m.
		signs.append([node.text.to_upper(), xyz(node.global_position), 8.0 / 590.0, false])
	for child in node.get_children():
		collect(child, gate, offset)


static func xyz(p: Vector3) -> Array[float]:
	return [p.x, p.y, p.z]
