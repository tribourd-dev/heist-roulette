class_name HSVaultDoorArt
extends Node3D
## High Street's vault door set at the art bar (#763 the door, #764 its wheel
## handles, #765 the combination dial, #766 the thermal lock), from
## tools/blender/build_hs_vault_door.py (assets/models/high_street/hs_vault_door.glb).
## High Street only: the other maps keep the shared big_vault_door.glb.
##
## Only the look changes. HSLayers builds the door, the handles, the dial and
## the thermal lock exactly as before (their scripts, colliders, interact ids
## and places); this hangs the models where their boxes were drawn:
## - the leaf, its wheel, its four locking bars: under the door's own "Mesh"
##   node, so DoorSwing swings them. The wheel is GBVaultDoor.wheel_visual and
##   the bars are its face_bolts: the door's script turns and draws them as it
##   does the Grand Bank's;
## - each handle, the dial and the thermal lock: under their own "Mesh" nodes,
##   which their scripts hide once the door is open, the dial cracked, the lock
##   drilled, as they hid the boxes;
## - the lamps (three over the door, one on each lock): GBVaultDoor.lock_lamps,
##   amber while it is locked and green once it is unlocked;
## - the surround (jambs, the head and its VAULT plate, the locks' wall plates):
##   fixed, under this node. No collider: the doorway's gap is the wall's.
## This node itself only spins the two handles with the wheel's turn.
##
## The models are painted from the public props' swatch atlas (HSArtProps'
## material, shared) and one small picture of their own (the dial's numbers,
## the plate, the stripes, the gauge). A mirrored layout mirrors the models and
## reads that picture's other half (each picture mirrored), so the letters still read.
## Without the file (a checkout without LFS) HSLayers keeps what it had.

const KIT := "res://assets/models/high_street/hs_vault_door.glb"
const DETAILS := "res://assets/textures/high_street/hs_vault_details.png"
## The kit's mesh keys (vault__<piece>__<key>).
const PAINT := "paint"
const DETAIL := "detail"
const LAMP := "lamp"
## As build_hs_vault_door.py places them (the leaf's space: its middle on the
## floor, +z the gate hall): the hub, the bars' lines either side of it, the
## bars' origin (where GBVaultDoor holds a bar shot home), the lamps.
const HUB := Vector3(0, 1.3, 0.083)
const BOLT_Y := 0.5
const BOLT_HOME := 1.28
const LAMPS: Array[Vector3] = [Vector3(-0.46, 2.985, 0.325), Vector3(0, 2.985, 0.325), Vector3(0.46, 2.985, 0.325)]
## The lamp on the dial and on the thermal lock (about their boxes' middles), and its size.
const DIAL_LAMP := Vector3(0, 0.16, 0.0075)
const DIAL_LAMP_SCALE := 0.7
const THERMAL_LAMP := Vector3(0.15, 0.17, 0.01)
const THERMAL_LAMP_SCALE := 0.9
## A lamp's light, bright enough to glow under the art profile's bloom. The lens is metallic, so the room's
## light adds no pale wash to it and its colour reads: amber locked, green unlocked.
const LAMP_GLOW := 1.3
const LOCKED := Color("#d9864a")
## Turns of a handle for the wheel's whole turn.
const HANDLE_TURNS := 3.0

## piece -> {key: Mesh}, read once.
static var _kit: Dictionary = {}
static var _kit_read := false
static var _detail_materials: Dictionary = {}

var door: GBVaultDoor
var _spinners: Array[Node3D] = []


## Whether the kit, its picture and the props' atlas are in the build.
static func available() -> bool:
	return ResourceLoader.exists(KIT) and ResourceLoader.exists(DETAILS) and HSArtProps.available()


## The kit's pieces.
static func pieces() -> Array:
	_read_kit()
	return _kit.keys()


## A piece's triangle count (all its keys).
static func triangles(piece: String) -> int:
	_read_kit()
	var n := 0
	for key: String in _kit.get(piece, {}):
		var mesh: Mesh = _kit[piece][key]
		for s in mesh.get_surface_count():
			var arrays := mesh.surface_get_arrays(s)
			var index = arrays[Mesh.ARRAY_INDEX]
			n += ((index as PackedInt32Array).size() if index != null else (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()) / 3
	return n


## A piece's box in its own space (all its keys).
static func bounds(piece: String) -> AABB:
	_read_kit()
	var box := AABB()
	var first := true
	for key: String in _kit.get(piece, {}):
		var b: AABB = (_kit[piece][key] as Mesh).get_aabb()
		box = b if first else box.merge(b)
		first = false
	return box


## Dresses the door `vault_door` (floor point `at`, unmirrored; `front`: the
## unit vector from it into the gate hall, unmirrored), its `handles`, `dial`
## and `thermal`. Returns the node, or null without the kit (nothing is touched).
static func build(lvl: Level, vault_door: GBVaultDoor, at: Vector3, front: Vector3, handles: Array, dial: Node3D, thermal: Node3D) -> HSVaultDoorArt:
	if not available():
		return null
	_read_kit()
	if not _kit.has("leaf"):
		return null
	var turn := Basis(Vector3.UP, atan2(front.x, front.z))
	if lvl.mirrored:
		turn = Basis.FLIP_X * turn
	var art := HSVaultDoorArt.new()
	art.name = "VaultDoorArt"
	art.door = vault_door
	art.transform = Transform3D(turn, lvl._m(at))
	lvl.add_child(art, true)
	_put(art, "surround", lvl.mirrored)
	for spot: Vector3 in LAMPS:
		art._lamp(art, spot, 1.0)
	# The leaf, where the door's box was drawn: the node DoorSwing swings.
	var leaf := _model_under(vault_door, turn)
	if leaf != null:
		leaf.position.y = -DoorSwing._size_of(vault_door).y / 2.0  # the box is centred; the leaf stands on the floor
		_put(leaf, "leaf", lvl.mirrored)
		var axle := Node3D.new()
		axle.name = "Wheel"
		axle.position = HUB
		leaf.add_child(axle)
		_put(axle, "wheel", lvl.mirrored)
		vault_door.wheel_visual = axle
		vault_door.face_bolts.clear()
		for side: float in [-1.0, 1.0]:  # GBVaultDoor: the first two slide on -x, the last two on +x
			for y: float in [BOLT_Y, -BOLT_Y]:
				var bar := _put(leaf, "bolt_n" if side < 0.0 else "bolt_p", lvl.mirrored)
				bar.position = Vector3(side * BOLT_HOME, HUB.y + y, 0)
				vault_door.face_bolts.append(bar)
	for h: Node3D in handles:
		var model := _model_under(h, turn)
		if model == null:
			continue
		var spin := Node3D.new()
		spin.name = "Spin"
		model.add_child(spin)
		_put(spin, "handle", lvl.mirrored)
		art._spinners.append(spin)
	var dial_model := _model_under(dial, turn)
	if dial_model != null:
		_put(dial_model, "dial", lvl.mirrored)
		art._lamp(dial_model, DIAL_LAMP, DIAL_LAMP_SCALE)
	var thermal_model := _model_under(thermal, turn)
	if thermal_model != null:
		_put(thermal_model, "thermal", lvl.mirrored)
		art._lamp(thermal_model, THERMAL_LAMP, THERMAL_LAMP_SCALE)
	return art


## Every peer: the handles turn with the wheel.
func _process(delta: float) -> void:
	if not is_instance_valid(door):
		return
	var target := door.wheel * TAU * HANDLE_TURNS
	for i in _spinners.size():
		var spin := _spinners[i]
		var want := target if i % 2 == 0 else -target  # the pair turn against each other, as geared wheels do
		spin.rotation.z = lerpf(spin.rotation.z, want, 1.0 - exp(-delta * 18.0))


## The material for a key: the props' painted atlas (shared with HSArtProps), or this set's own picture.
static func material(key: String, mirrored := false) -> StandardMaterial3D:
	if key == PAINT:
		return HSArtProps.material(HSArtProps.PAINT)
	if _detail_materials.has(mirrored):
		return _detail_materials[mirrored]
	var m := StandardMaterial3D.new()
	m.albedo_texture = load(DETAILS) as Texture2D
	m.albedo_color = Color(HSArtProps.VALUE, HSArtProps.VALUE, HSArtProps.VALUE)
	m.roughness = 0.45
	if mirrored:  # the sheet's right half holds each picture mirrored in place: the mirrored model shows it the right way round
		m.uv1_offset = Vector3(0.5, 0, 0)
	_detail_materials[mirrored] = m
	return m


## A lamp's lens under `parent`: its own material, which GBVaultDoor tints.
func _lamp(parent: Node3D, at: Vector3, size: float) -> void:
	if not _kit.has("lamp"):
		return
	var lens := MeshInstance3D.new()
	lens.name = "Lamp"
	lens.mesh = _kit["lamp"][LAMP]
	lens.position = at
	lens.scale = Vector3.ONE * size
	var m := StandardMaterial3D.new()
	m.albedo_color = LOCKED
	m.metallic = 1.0
	m.roughness = 0.7
	m.emission_enabled = true
	m.emission = LOCKED
	m.emission_energy_multiplier = LAMP_GLOW
	lens.material_override = m
	lens.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	lens.set_meta("no_batch", true)  # its colour changes
	parent.add_child(lens)
	door.lock_lamps.append(lens)


## The piece's meshes under `parent` (its first one is returned; the picture's hangs under it).
static func _put(parent: Node3D, piece: String, mirrored: bool) -> MeshInstance3D:
	var first: MeshInstance3D = null
	for key: String in [PAINT, DETAIL]:
		if not _kit.get(piece, {}).has(key):
			continue
		var mi := MeshInstance3D.new()
		mi.name = piece.capitalize().replace(" ", "") + ("" if key == PAINT else "Detail")
		mi.mesh = _kit[piece][key]
		mi.material_override = material(key, mirrored)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.set_meta("no_batch", true)
		if first == null:
			parent.add_child(mi)
			first = mi
		else:
			first.add_child(mi)
	return first


## A "Model" node turned `turn` under `body`'s box mesh, which is no longer drawn (the node still hides and
## swings with its obstacle). Null if the body has no box to dress.
static func _model_under(body: Node3D, turn: Basis) -> Node3D:
	var mi := ObstacleDress.box_mesh_of(body) if body != null else null
	if mi == null:
		return null
	mi.mesh = null
	var model := Node3D.new()
	model.name = "Model"
	model.basis = turn
	mi.add_child(model)
	return model


## Reads the kit once: the vault__<piece>__<key> meshes, as imported.
static func _read_kit() -> void:
	if _kit_read:
		return
	_kit_read = true
	if not ResourceLoader.exists(KIT):
		return
	var packed := load(KIT) as PackedScene
	if packed == null:
		return
	var root: Node = packed.instantiate()
	for mi: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		var bits := mi.name.split("__")
		if bits.size() != 3 or bits[0] != "vault" or mi.mesh == null:
			continue
		if not _kit.has(bits[1]):
			_kit[bits[1]] = {}
		_kit[bits[1]][bits[2]] = mi.mesh
	root.free()
