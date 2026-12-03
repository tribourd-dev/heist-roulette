class_name ObstacleDress
extends Node
## Dresses an obstacle's box with its generated model (#271): the pay phone, the
## tape recorder, the security panel, the safe and the bank vault door. Only the
## look changes. The collision box, the interact id and the open/swing logic stay
## exactly as they were: the model hangs under the box's own MeshInstance3D (whose
## box mesh is removed), so obstacle.gd hiding "Mesh" when open, and DoorSwing
## swinging the vault door's mesh, move the model too.
##
## The model fits the box's front face (uniform scale; FILL models fill the box), is flattened only in depth
## if it is deeper than the box, rests on the box's bottom and faces away from the
## wall it stands against (found with two short rays along the box's thin axis).

## Obstacle interact id -> model id (ItemModels.FILES).
const MODELS := {
	"phone": "pay_phone",
	"tapes": "tape_recorder",
	"panel": "security_panel",
	"safe": "safe",
	"vault": "vault_door",
}
## Models stretched to fill their box exactly: the safe hides the loot inside its
## box, so a narrower model would show the bags (and the vault door fills its doorway).
const FILL: Array[String] = ["safe", "vault_door"]
## A model narrower than its box is widened up to this much (the rest of the box
## stays solid but empty: docs/KNOWN_ISSUES.md).
const MAX_WIDEN := 1.4
## Furniture whose working surface isn't its top (a desk's monitor and lamp, a
## table's cups): the fraction of the model's height where that surface is. It
## lands on the box's top (where loot and items sit); what stands on it rises
## above the box.
const TOP_AT := {"kit_bank_desk": 0.53, "kit_cafe_table": 0.82, "kit_cash_cart": 0.65, "kit_card_table": 0.8}
## How far past the box's face a wall still counts as "behind it" (metres).
const WALL_REACH := 0.35

var model_id := ""
## Stretch the model to fill the box exactly (FILL ids, and every dressed
## furniture box: what you see is what you bump into).
var fill := false
## A mirrored layout (odd seeds): the model is mirrored too, so what sits on it
## (loot on a desk) keeps its place relative to the model on every seed.
## (Reflecting a placement Rot(yaw) gives Rot(-yaw) times a flip of the model's
## own x, and the wall rays already find -yaw: so flipping x is always right.)
var mirror := false
## A facing chosen by the level (radians, unmirrored), or NAN to find it from walls.
var yaw_override := NAN
## Once dressed, bake the model into the box's own mesh node and drop the model's
## nodes and this dresser (the Grand Bank's knock-over props: about four nodes
## each, K40). The node that hides and swings is the same, so is the look. Only
## for a model of plain meshes; anything else stays as it is.
var flatten := false
var _done := false


## Adds a dresser to `body` if `interact_id` has a model. Returns it (or null).
static func attach(body: Node3D, interact_id: String, mirrored := false) -> ObstacleDress:
	var id: String = MODELS.get(interact_id, "")
	if id == "" or not ItemModels.has_model(id):
		return null
	return attach_model(body, id, id in FILL, mirrored)


## Dresses any box body (a level's furniture `_box`, a Prop) with model `id`
## (an ItemModels key). Returns the dresser, or null without the model.
static func attach_model(body: Node3D, id: String, fill_box := true, mirrored := false, yaw := NAN) -> ObstacleDress:
	if not ItemModels.has_model(id):
		return null
	var d := ObstacleDress.new()
	d.name = "Dress"
	d.model_id = id
	d.fill = fill_box
	d.mirror = mirrored
	d.yaw_override = yaw
	body.add_child(d)
	return d


func _ready() -> void:
	# Walls must be in the physics space for the facing test: wait for physics.
	# The level can be swapped out meanwhile (Play again): then just stop.
	var tree := get_tree()
	for i in 2:
		await tree.physics_frame
		if not is_inside_tree():
			return
	dress()


func dressed() -> bool:
	return _done


## Puts the model on. Safe to call more than once (the first call wins).
func dress() -> bool:
	if _done:
		return true
	var body := get_parent() as Node3D
	var mi := box_mesh_of(body)
	if mi == null:
		return false
	var size: Vector3 = (mi.mesh as BoxMesh).size
	var model := ItemModels.make(model_id)
	if model == null:
		return false
	var yaw := facing_yaw(body, size)
	if not is_nan(yaw_override):
		yaw = -yaw_override if mirror else yaw_override
	var holder := Node3D.new()
	holder.name = "Model"
	holder.add_child(model)
	holder.rotation.y = yaw
	var b := ItemModels.bounds(model)  # the model's own space: front +Z, pivot bottom centre
	var quarter := absi(roundi(yaw / (PI / 2.0))) % 2 == 1
	var box_w := size.z if quarter else size.x  # box extent along the model's x
	var box_d := size.x if quarter else size.z  # ... and along its depth (z)
	var sx := minf(box_w / maxf(b.size.x, 0.001), size.y / maxf(b.size.y, 0.001))
	var sy := sx
	var sd := minf(sx, box_d / maxf(b.size.z, 0.001))
	sx = minf(sx * MAX_WIDEN, maxf(sx, box_w / maxf(b.size.x, 0.001)))  # closer to the box's width
	if fill:
		sx = box_w / maxf(b.size.x, 0.001)
		sy = size.y / maxf(b.size.y * float(TOP_AT.get(model_id, 1.0)), 0.001)
		sd = box_d / maxf(b.size.z, 0.001)
	if mirror:
		sx = -sx  # the position below uses sx, so it stays centred
	model.scale = Vector3(sx, sy, sd)
	var c := b.get_center()
	model.position = Vector3(-c.x * sx, -b.position.y * sy - size.y / 2.0, -c.z * sd)
	mi.mesh = null  # the box is no longer drawn; its node still hides and swings
	mi.add_child(holder)
	for extra in body.get_children():  # placeholder details the model replaces (the vault's wheel)
		if extra is MeshInstance3D and extra.has_meta("dress_hides"):
			(extra as MeshInstance3D).mesh = null
	_done = true
	if flatten and bake_into(mi, holder):
		queue_free()
	return true


## Bakes every mesh under `holder` (a child of `mi`) into one mesh on `mi`, a
## surface per source surface with its material, and frees `holder`. False (and
## nothing changed) when `holder` holds anything but plain meshes.
static func bake_into(mi: MeshInstance3D, holder: Node3D) -> bool:
	var parts: Array = []  # [MeshInstance3D, transform relative to mi]
	for n in holder.find_children("*", "", true, false):
		if n is MeshInstance3D:
			if (n as MeshInstance3D).mesh == null or (n as MeshInstance3D).skeleton != NodePath("") and (n as MeshInstance3D).skin != null:
				return false
			var xf := Transform3D.IDENTITY
			var up: Node = n
			while up != mi:
				xf = (up as Node3D).transform * xf
				up = up.get_parent()
			parts.append([n, xf])
		elif n.get_class() != "Node3D":
			return false
	var mesh := ArrayMesh.new()
	for part: Array in parts:
		var src: MeshInstance3D = part[0]
		var xf: Transform3D = part[1]
		var nb := xf.basis.inverse().transposed()
		var flip := xf.basis.determinant() < 0.0
		for s in src.mesh.get_surface_count():
			if src.mesh is ArrayMesh and (src.mesh as ArrayMesh).surface_get_primitive_type(s) != Mesh.PRIMITIVE_TRIANGLES:
				return false
			var arrays := src.mesh.surface_get_arrays(s)
			arrays[Mesh.ARRAY_VERTEX] = xf * (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array)
			if arrays[Mesh.ARRAY_NORMAL] != null:
				var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
				for i in normals.size():
					normals[i] = (nb * normals[i]).normalized()
				arrays[Mesh.ARRAY_NORMAL] = normals
			if arrays[Mesh.ARRAY_TANGENT] != null:
				var t: PackedFloat32Array = arrays[Mesh.ARRAY_TANGENT]
				for i in range(0, t.size(), 4):
					var v := (xf.basis * Vector3(t[i], t[i + 1], t[i + 2])).normalized()
					t[i] = v.x
					t[i + 1] = v.y
					t[i + 2] = v.z
					if flip:
						t[i + 3] = -t[i + 3]
				arrays[Mesh.ARRAY_TANGENT] = t
			if flip:  # a mirrored model: keep its front faces in front
				var idx: PackedInt32Array = arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
				if idx.is_empty():
					idx.resize((arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size())
					for i in idx.size():
						idx[i] = i
				for i in range(0, idx.size() - 2, 3):
					var b := idx[i + 1]
					idx[i + 1] = idx[i + 2]
					idx[i + 2] = b
				arrays[Mesh.ARRAY_INDEX] = idx
			for slot in [Mesh.ARRAY_BONES, Mesh.ARRAY_WEIGHTS]:
				arrays[slot] = null
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
			mesh.surface_set_material(mesh.get_surface_count() - 1, src.get_active_material(s))
	if mesh.get_surface_count() == 0:
		return false
	mi.mesh = mesh
	mi.remove_child(holder)
	holder.queue_free()
	return true


## The box mesh that stands for the obstacle: the child named "Mesh", else the
## first MeshInstance3D child with a BoxMesh.
static func box_mesh_of(body: Node) -> MeshInstance3D:
	var named := body.get_node_or_null("Mesh") as MeshInstance3D
	if named != null and named.mesh is BoxMesh:
		return named
	for c in body.get_children():
		if c is MeshInstance3D and (c as MeshInstance3D).mesh is BoxMesh:
			return c
	return null


## Yaw (radians) that turns the model's front (+Z) away from the wall behind the
## box. Looks along the box's thinner horizontal axis (both for a square one), at
## static world geometry of its own level only; 0 when nothing is
## there (a free-standing door: its front then faces +Z, e.g. the bank's hall).
static func facing_yaw(body: Node3D, size: Vector3) -> float:
	if not body.is_inside_tree():
		return 0.0
	# The thin axis; a square footprint looks along both.
	var axes: Array[bool] = []  # true = local x
	if absf(size.x - size.z) < 0.05:
		axes = [true, false]
	else:
		axes = [size.x < size.z]
	var space := body.get_world_3d().direct_space_state
	var level := body.get_parent()
	var best := INF
	# No wall found: still lay the model's width along the box's long side (a
	# counter in a 1 x 7 m box turns a quarter), front toward +X or +Z.
	var yaw := PI / 2.0 if axes.size() == 1 and axes[0] else 0.0
	for along_x in axes:
		var axis := (body.global_basis.x if along_x else body.global_basis.z).normalized()
		var half := (size.x if along_x else size.z) / 2.0
		for sign: float in [1.0, -1.0]:
			var from := body.global_position
			var q := PhysicsRayQueryParameters3D.create(from, from + axis * sign * (half + WALL_REACH))
			q.collision_mask = 1  # world geometry: not guards, civilians, loot or props
			if body is CollisionObject3D:
				q.exclude = [(body as CollisionObject3D).get_rid()]
			var hit := space.intersect_ray(q)
			# Only this level's static walls: a level being swapped out can linger a frame.
			if hit.is_empty() or not hit.collider is StaticBody3D:
				continue
			if level != null and not level.is_ancestor_of(hit.collider):
				continue
			var d := from.distance_to(hit.position)
			if d < best:
				best = d
				# Front points away from the wall (local axes; the body's own yaw on top).
				if along_x:
					yaw = -PI / 2.0 if sign > 0.0 else PI / 2.0
				else:
					yaw = PI if sign > 0.0 else 0.0
	return yaw


## The highest point of the dressed model straight above/below world point
## `p` (x, z), or -INF where the model isn't. For checks that loot sits on a
## visible surface (tests, tools).
static func surface_height_at(body: Node3D, p: Vector3) -> float:
	var best := -INF
	for mi: MeshInstance3D in body.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh == null or mi.mesh is BoxMesh:
			continue
		var t := mi.global_transform
		for s in mi.mesh.get_surface_count():
			var arrays := mi.mesh.surface_get_arrays(s)
			var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var idx = arrays[Mesh.ARRAY_INDEX]
			var count: int = idx.size() if idx != null and idx.size() > 0 else verts.size()
			for i in range(0, count, 3):
				var a := t * verts[idx[i] if idx != null and idx.size() > 0 else i]
				var b := t * verts[idx[i + 1] if idx != null and idx.size() > 0 else i + 1]
				var c := t * verts[idx[i + 2] if idx != null and idx.size() > 0 else i + 2]
				var y := _tri_height(Vector2(p.x, p.z), a, b, c)
				if y > best:
					best = y
	return best


static func _tri_height(q: Vector2, a: Vector3, b: Vector3, c: Vector3) -> float:
	var v0 := Vector2(b.x - a.x, b.z - a.z)
	var v1 := Vector2(c.x - a.x, c.z - a.z)
	var v2 := q - Vector2(a.x, a.z)
	var den := v0.x * v1.y - v1.x * v0.y
	if absf(den) < 1e-9:
		return -INF
	var u := (v2.x * v1.y - v1.x * v2.y) / den
	var v := (v0.x * v2.y - v2.x * v0.y) / den
	if u < 0.0 or v < 0.0 or u + v > 1.0:
		return -INF
	return a.y + u * (b.y - a.y) + v * (c.y - a.y)
