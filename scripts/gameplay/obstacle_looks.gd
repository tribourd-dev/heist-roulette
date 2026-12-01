class_name ObstacleLooks
extends RefCounted
## How an opened obstacle looks, by the way it was opened (#118): the jewelry
## store's gate, display cases and safe. Visual only, built in code from
## primitives (an art pass can swap the meshes behind the same node names).
## Every peer builds the look the first time it sees the obstacle open (from the
## synced `open` and `how`), and hides it again when Play again closes it.
##
## Looks hang under a plain Node3D "Looks" on the obstacle body, so DoorSwing
## (which moves the body's MeshInstance3D children) never swings them.

const STEEL := Color(0.3, 0.32, 0.36)
const DARK := Color(0.05, 0.05, 0.06)
const CHAIN := Color(0.8, 0.75, 0.2)
const GLASS := Color(0.75, 0.9, 1.0, 0.55)
const SCORCH := Color(0.12, 0.08, 0.05)


## Every peer, from the obstacle's _process: show the look for `how` while it's
## open, build it the first time. Returns the look node (null when shut).
static func update(body: Node3D, how: String, open: bool, size: Vector3) -> Node3D:
	var looks := body.get_node_or_null("Looks") as Node3D
	if not open or how == "":
		if looks != null:
			looks.visible = false
		return null
	var turn := _model_turn(body)
	if looks != null and (looks.get_meta("how", "") != how or looks.get_meta("turn", Vector2.ZERO) != turn):
		looks.free()  # opened another way after a Play again, or the model was dressed since
		looks = null
	if looks == null:
		looks = Node3D.new()
		looks.name = "Looks"
		looks.set_meta("how", how)
		looks.set_meta("turn", turn)
		body.add_child(looks)
		_build(looks, body, how, size)
	looks.visible = true
	return looks


static func _build(looks: Node3D, body: Node3D, how: String, size: Vector3) -> void:
	match how:
		"case_cut":
			# A neat disc cut from the lid: a dark ring where the glass came out.
			var ring := TorusMesh.new()
			ring.inner_radius = 0.17
			ring.outer_radius = 0.2
			ring.material = _mat(DARK)
			_add(looks, "CutRing", ring, Vector3(0, size.y / 2.0 + 0.005, 0))
			var disc := CylinderMesh.new()  # the cut-out disc, lying on the lid beside the hole
			disc.top_radius = 0.17
			disc.bottom_radius = 0.17
			disc.height = 0.01
			disc.material = _mat(GLASS)
			_add(looks, "CutDisc", disc, Vector3(size.x * 0.3, size.y / 2.0 + 0.01, size.z * 0.15))
		"case_smashed":
			# Glass gone; shards lie on the base.
			var rng := RandomNumberGenerator.new()
			rng.seed = hash(body.name)
			for i in 9:
				var shard := BoxMesh.new()
				shard.size = Vector3(rng.randf_range(0.05, 0.14), 0.01, rng.randf_range(0.03, 0.09))
				shard.material = _mat(GLASS)
				var s := _add(looks, "Shard%d" % i, shard, Vector3(rng.randf_range(-0.45, 0.45) * size.x,
					-size.y / 2.0 + 0.01, rng.randf_range(-0.4, 0.4) * size.z))
				s.rotation.y = rng.randf_range(0.0, TAU)
		"gate_cut":
			# The chain cut through: both ends on the ground and the padlock beside them.
			var y := -size.y / 2.0 + 0.03
			for i in 2:
				var piece := BoxMesh.new()
				piece.size = Vector3(0.3, 0.04, 0.05)
				piece.material = _mat(CHAIN)
				var p := _add(looks, "ChainEnd%d" % i, piece, Vector3(-0.15 + i * 0.35, y, 0.25 + i * 0.08))
				p.rotation.y = 0.5 - i * 0.9
			_padlock(looks, Vector3(0.05, y + 0.03, 0.4), false)
		"gate_forced":
			# Forced: the padlock held, the hasp snapped. The lock lies there, still shut.
			_padlock(looks, Vector3(0.1, -size.y / 2.0 + 0.06, 0.35), true)
		"safe_drilled", "safe_keyholder", "safe_cracked":
			_open_safe(looks, body, size, how == "safe_drilled")


## The safe standing open: a hollow steel box with its door swung wide (the
## loot inside shows), and for a drilled one a scorched hole at the lock. Built
## facing +Z, then turned (and on odd seeds mirrored) like the dressed model.
static func _open_safe(looks: Node3D, body: Node3D, size: Vector3, drilled: bool) -> void:
	var turn := _model_turn(body)
	if absi(roundi(turn.x / (PI / 2.0))) % 2 == 1:
		size = Vector3(size.z, size.y, size.x)  # turned a quarter: the box's sides swap
	var t := 0.08  # wall thickness
	var hx := size.x / 2.0
	var hy := size.y / 2.0
	var hz := size.z / 2.0
	var walls := [
		["Back", Vector3(0, 0, -hz + t / 2.0), Vector3(size.x, size.y, t)],  # i18n-ignore (node names)
		["Left", Vector3(-hx + t / 2.0, 0, 0), Vector3(t, size.y, size.z)],  # i18n-ignore (node names)
		["Right", Vector3(hx - t / 2.0, 0, 0), Vector3(t, size.y, size.z)],  # i18n-ignore (node names)
		["Top", Vector3(0, hy - t / 2.0, 0), Vector3(size.x, t, size.z)],  # i18n-ignore (node names)
		["Bottom", Vector3(0, -hy + t / 2.0, 0), Vector3(size.x, t, size.z)],  # i18n-ignore (node names)
	]
	for w: Array in walls:
		var m := BoxMesh.new()
		m.size = w[2]
		m.material = _mat(STEEL)
		_add(looks, w[0], m, w[1])
	var inside := BoxMesh.new()  # the dark inside, just in front of the back wall
	inside.size = Vector3(size.x - 2.0 * t, size.y - 2.0 * t, 0.01)
	inside.material = _mat(DARK)
	_add(looks, "Inside", inside, Vector3(0, 0, -hz + t + 0.01))  # i18n-ignore (node names)
	# The door: hinged on the left front edge, swung open about 110 degrees.
	var hinge := Node3D.new()
	hinge.name = "Hinge"
	hinge.position = Vector3(-hx, 0, hz)
	hinge.rotation.y = deg_to_rad(-110.0)
	looks.add_child(hinge)
	var door := BoxMesh.new()
	door.size = Vector3(size.x, size.y, t)
	door.material = _mat(STEEL.lightened(0.1))
	_add(hinge, "Door", door, Vector3(hx, 0, t / 2.0))  # i18n-ignore (node names)
	var dial := CylinderMesh.new()
	dial.top_radius = 0.09
	dial.bottom_radius = 0.09
	dial.height = 0.04
	dial.material = _mat(DARK if drilled else CHAIN)
	var d := _add(hinge, "Dial", dial, Vector3(hx * 1.3, 0.1, t + 0.02))  # i18n-ignore (node names)
	d.rotation.x = PI / 2.0
	if drilled:
		var burn := TorusMesh.new()  # the scorch ring the thermal drill left round the lock
		burn.inner_radius = 0.1
		burn.outer_radius = 0.2
		burn.material = _mat(SCORCH)
		var b := _add(hinge, "Scorch", burn, Vector3(hx * 1.3, 0.1, t + 0.01))  # i18n-ignore (node names)
		b.rotation.x = PI / 2.0
	looks.rotation.y = turn.x
	looks.scale.x = turn.y  # -1 on mirrored seeds: the hinge on the model's side


## How ObstacleDress turned the model under the body's Mesh: (yaw, x sign; -1 =
## mirrored). (0, 1) before it's dressed (two physics frames after _ready).
static func _model_turn(body: Node3D) -> Vector2:
	var holder := body.get_node_or_null("Mesh/Model") as Node3D
	if holder == null or holder.get_child_count() == 0:
		return Vector2(0.0, 1.0)
	var model := holder.get_child(0) as Node3D
	return Vector2(holder.rotation.y, -1.0 if model != null and model.scale.x < 0.0 else 1.0)


static func _padlock(parent: Node3D, pos: Vector3, shut: bool) -> void:
	var body := BoxMesh.new()
	body.size = Vector3(0.1, 0.11, 0.05)
	body.material = _mat(CHAIN)
	var lock := _add(parent, "Padlock", body, pos)  # i18n-ignore (node names)
	lock.rotation = Vector3(PI / 2.0, 0.4, 0)  # lying on its back
	var shackle := TorusMesh.new()
	shackle.inner_radius = 0.025
	shackle.outer_radius = 0.04
	shackle.material = _mat(STEEL)
	var s := _add(lock, "Shackle", shackle, Vector3(0, 0.07, 0) if shut else Vector3(0.03, 0.08, 0))  # i18n-ignore (node names)
	s.rotation.x = PI / 2.0


static func _add(parent: Node3D, node_name: String, mesh: Mesh, pos: Vector3) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = mesh
	mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


static var _materials := {}


static func _mat(color: Color) -> StandardMaterial3D:
	if not _materials.has(color):
		var m := StandardMaterial3D.new()
		m.albedo_color = color
		if color.a < 1.0:
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_materials[color] = m
	return _materials[color]


## The obstacle's box size, from its collision shape (`fallback` if none).
static func box_size(body: Node, fallback: Vector3) -> Vector3:
	for c in body.get_children():
		if c is CollisionShape3D and (c as CollisionShape3D).shape is BoxShape3D:
			return ((c as CollisionShape3D).shape as BoxShape3D).size
	return fallback
