class_name Hatch
extends ChainedGate
## A padlocked hatch lying flat in a floor or a roof (big maps, #259: the
## jewellers' roof hatch and the rear lane's cellar hatch). Like a chained gate:
## bolt cutters take the padlock off quietly, or anyone can force it (heard
## within NOISE_RADIUS; same events). Shut, you can walk over it; open, the leaf
## stands up on its hinge (the box's -z edge) and the stairs under it are clear.
## It works from either side: from above, or from the stairs just under the lid.

const OPEN_ANGLE := deg_to_rad(105.0)
const SWING_TIME := 0.6


func _offer(peer: int) -> Dictionary:
	if heist.carried_tool(peer) == "bolt_cutters":
		return {"prompt": "Cut the hatch's padlock", "time": CUT_TIME, "tool": "bolt_cutters", "puzzle": "pump"}
	return {"prompt": "Force the hatch (loud)", "time": FORCE_TIME, "hint": "Bolt cutters open it quietly"}


## Host: within reach in 3D, from above or from the stairs below (a standing
## player's feet are about 2 m under the lid there: too far for the per-floor check).
func _in_range(pos: Vector3) -> bool:
	return pos.distance_to(global_position) <= INTERACT_RANGE + 1.0


## Every peer: lift the leaf (no ObstacleLooks: the open leaf says it all).
func _process(delta: float) -> void:
	collision_layer = 0 if open else 1
	var mesh := get_node_or_null("Mesh") as Node3D
	if mesh == null:
		return
	var t: float = get_meta("lift_t", 0.0)
	var target := 1.0 if open else 0.0
	if is_equal_approx(t, target) and has_meta("lift_t"):
		return
	t = move_toward(t, target, delta / SWING_TIME)
	set_meta("lift_t", t)
	mesh.transform = lift(_size(), OPEN_ANGLE * ease(t, 0.4))


## The leaf's transform lifted by `angle` round its hinge: the -z edge of a
## box of `size` centred on the body. Pure.
static func lift(size: Vector3, angle: float) -> Transform3D:
	var hinge := Vector3(0, size.y / 2.0, -size.z / 2.0)
	var b := Basis(Vector3.RIGHT, -angle)  # the far (+z) edge goes up
	return Transform3D(b, hinge - b * hinge)


func _size() -> Vector3:
	for c in get_children():
		if c is CollisionShape3D and c.shape is BoxShape3D:
			return (c.shape as BoxShape3D).size
	return Vector3(1, 0.12, 1)
