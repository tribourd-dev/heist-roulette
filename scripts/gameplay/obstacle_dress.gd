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
const TOP_AT := {"kit_bank_desk": 0.53, "kit_cafe_table": 0.82}
## How far past the box's face a wall still counts as "behind it" (metres).
const WALL_REACH := 0.35

var model_id := ""
## Stretch the model to fill the box exactly (FILL ids, and every dressed
## furniture box: what you see is what you bump into).
var fill := false
var _done := false


## Adds a dresser to `body` if `interact_id` has a model. Returns it (or null).
static func attach(body: Node3D, interact_id: String) -> ObstacleDress:
	var id: String = MODELS.get(interact_id, "")
	if id == "" or not ItemModels.has_model(id):
		return null
	return attach_model(body, id, id in FILL)


## Dresses any box body (a level's furniture `_box`, a Prop) with model `id`
## (an ItemModels key). Returns the dresser, or null without the model.
static func attach_model(body: Node3D, id: String, fill_box := true) -> ObstacleDress:
	if not ItemModels.has_model(id):
		return null
	var d := ObstacleDress.new()
	d.name = "Dress"
	d.model_id = id
	d.fill = fill_box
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
	model.scale = Vector3(sx, sy, sd)
	var c := b.get_center()
	model.position = Vector3(-c.x * sx, -b.position.y * sy - size.y / 2.0, -c.z * sd)
	mi.mesh = null  # the box is no longer drawn; its node still hides and swings
	mi.add_child(holder)
	for extra in body.get_children():  # placeholder details the model replaces (the vault's wheel)
		if extra is MeshInstance3D and extra.has_meta("dress_hides"):
			(extra as MeshInstance3D).mesh = null
	_done = true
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
