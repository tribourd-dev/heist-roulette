extends RefCounted
## Face-plate masks built from primitives (Codex, 2026-12): Copper Owl, Night
## Courier, Tin Grin and Domino Jester, the four starter masks in Unlocks whose
## look has a "design" instead of a generated "model". make() returns the plate
## in head space (+Z forward, a 0.30 m head) with an elastic band round the back
## of the head; MaskModels.apply() puts it on a mask node, and ToonKit fits it to
## the cartoon head without hiding the head (the ears and hair stay on show).
## Placeholder art until ComfyUI models exist (docs/ASSET_MANIFEST.md).

## The head radius the plates are drawn for; ToonKit scales from it.
const HEAD_RADIUS := 0.30


## The mask `id` ("copper_owl"...) as a new node, or null for an unknown id.
static func make(id: String) -> Node3D:
	var model := Node3D.new()
	match id:
		"copper_owl":
			var copper := Color("#ab5b39")
			var brass := Color("#e7af5b")
			_oval(model, Vector3(0, 0.04, 0.225), Vector3(0.61, 0.48, 0.25), copper)
			for side: float in [-1.0, 1.0]:
				_oval(model, Vector3(side * 0.195, 0.186, 0.232), Vector3(0.18, 0.22, 0.16), copper, -side * 0.48)
				_oval(model, Vector3(side * 0.123, 0.044, 0.300), Vector3(0.236, 0.226, 0.125), brass)
				_oval(model, Vector3(side * 0.123, 0.048, 0.358), Vector3(0.145, 0.141, 0.044), Color("#231c27"))
				_oval(model, Vector3(side * 0.113, 0.053, 0.378), Vector3(0.032, 0.075, 0.010), Color("#ffd786"))
			_wedge(model, Vector3(0, -0.063, 0.338), Vector3(0.108, 0.12, 0.15), brass, PI)
		"night_courier":
			_oval(model, Vector3(0, 0.04, 0.225), Vector3(0.62, 0.46, 0.25), Color("#22544e"))
			_oval(model, Vector3(0, 0.054, 0.280), Vector3(0.58, 0.24, 0.192), Color("#10212c"))
			_oval(model, Vector3(0, 0.095, 0.352), Vector3(0.42, 0.017, 0.045), Color("#70bcc9"), -0.035)
			_oval(model, Vector3(0, -0.134, 0.264), Vector3(0.39, 0.13, 0.112), Color("#173934"))
			for side: float in [-1.0, 1.0]:
				_oval(model, Vector3(side * 0.272, 0.075, 0.186), Vector3(0.072, 0.15, 0.15), Color("#d99140"))
		"tin_grin":
			_oval(model, Vector3(0, 0.04, 0.225), Vector3(0.48, 0.46, 0.22), Color("#475469"))
			_box(model, Vector3(0, 0.033, 0.255), Vector3(0.51, 0.40, 0.188), Color("#b3bac4"))
			for side: float in [-1.0, 1.0]:
				_box(model, Vector3(side * 0.126, 0.093, 0.356), Vector3(0.172, 0.073, 0.028), Color("#222936"), side * 0.09)
				_box(model, Vector3(side * 0.126, 0.093, 0.374), Vector3(0.099, 0.026, 0.011), Color("#aada77"), side * 0.09)
				_oval(model, Vector3(side * 0.218, -0.15, 0.354), Vector3(0.036, 0.036, 0.024), Color("#4e5c71"))
			_box(model, Vector3(0, -0.077, 0.356), Vector3(0.33, 0.075, 0.025), Color("#222936"))
			for i in 6:
				_box(model, Vector3((i - 2.5) * 0.047, -0.066, 0.372), Vector3(0.032, 0.043, 0.013), Color("#e3ddcf"))
		"domino_jester":
			var ivory := Color("#ead8bd")
			var wine := Color("#552443")
			_oval(model, Vector3(0, 0.04, 0.225), Vector3(0.60, 0.48, 0.25), ivory)
			for side: float in [-1.0, 1.0]:
				var accent := wine if side < 0.0 else Color("#28526b")
				_oval(model, Vector3(side * 0.172, 0.189, 0.22), Vector3(0.17, 0.246, 0.17), accent, -side * 0.54)
				_oval(model, Vector3(side * 0.235, 0.282, 0.22), Vector3.ONE * 0.074, Color("#efb765"))
				_oval(model, Vector3(side * 0.119, 0.06, 0.304), Vector3(0.148, 0.22, 0.092), accent, side * 0.26)
				_oval(model, Vector3(side * 0.119, 0.064, 0.350), Vector3(0.094, 0.050, 0.021), Color("#201d28"), side * 0.26)
			_oval(model, Vector3(0, -0.104, 0.329), Vector3(0.171, 0.053, 0.043), wine, -0.19)
		_:
			model.free()
			return null
	# Keep the lower edge above the collar on the shortest head option.
	var face_fit := Transform3D(Basis.from_scale(Vector3(1, 0.82, 1)), Vector3(0, 0.018, 0))
	for piece: Node3D in model.get_children():
		piece.transform = face_fit * piece.transform
	_band(model)
	return model


## Wrap from temple to temple across the back, leaving the face open for the plate.
static func _band(model: Node3D) -> void:
	var strapping := SurfaceTool.new()
	strapping.begin(Mesh.PRIMITIVE_TRIANGLES)
	var fabric := StandardMaterial3D.new()
	fabric.albedo_color = Color("#313642")
	fabric.roughness = 0.96
	fabric.cull_mode = BaseMaterial3D.CULL_DISABLED
	strapping.set_material(fabric)
	for i in 40:
		var angle := lerpf(0.80, TAU - 0.80, i / 40.0)
		var next := lerpf(0.80, TAU - 0.80, (i + 1) / 40.0)
		for corner: Vector2 in [Vector2(angle, 0.078), Vector2(next, 0.078), Vector2(next, 0.11),
				Vector2(angle, 0.078), Vector2(next, 0.11), Vector2(angle, 0.11)]:
			var normal := Vector3(sin(corner.x), 0, cos(corner.x))
			var radius := sqrt(HEAD_RADIUS * HEAD_RADIUS - corner.y * corner.y) + 0.010
			# At the temples the ends turn forward to meet the face plate.
			var end_distance := minf(corner.x - 0.80, TAU - 0.80 - corner.x)
			var tab := 0.044 * (1.0 - smoothstep(0.0, 0.38, end_distance))
			strapping.set_normal(normal)
			strapping.add_vertex(normal * radius + Vector3(0, corner.y, tab))
	var band := MeshInstance3D.new()
	band.name = "RetentionBand"
	band.mesh = strapping.commit()
	model.add_child(band)


static func _oval(model: Node3D, at: Vector3, size: Vector3, color: Color, roll := 0.0) -> void:
	var mesh := SphereMesh.new()
	mesh.radial_segments = 24
	mesh.rings = 12
	_piece(model, mesh, at, size, color, roll)


static func _box(model: Node3D, at: Vector3, size: Vector3, color: Color, roll := 0.0) -> void:
	_piece(model, BoxMesh.new(), at, size, color, roll)


static func _wedge(model: Node3D, at: Vector3, size: Vector3, color: Color, roll: float) -> void:
	_piece(model, PrismMesh.new(), at, size, color, roll)


static func _piece(model: Node3D, mesh: PrimitiveMesh, at: Vector3, size: Vector3, color: Color, roll: float) -> void:
	var part := MeshInstance3D.new()
	part.mesh = mesh
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.62
	part.material_override = material
	part.position = at
	part.scale = size
	part.rotation.z = roll
	model.add_child(part)
