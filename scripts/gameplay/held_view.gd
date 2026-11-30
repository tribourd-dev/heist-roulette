class_name HeldView
extends Node3D
## What you carry, drawn small in the lower right of your own first-person view
## (#262, a first step towards #69: a static pose, no hands yet). Lives under the
## local player's camera only; other players see the item itself (carryable.gd).
##
## Kept inside the player's capsule (closer than its 0.4 m radius) so it never
## pokes through a wall, and away from the screen centre so it never covers the
## crosshair or the interaction prompt.

## Where the item sits at the default FOV, in camera space (metres): right,
## down, forward. At other FOVs it keeps its place on screen at the same distance.
const OFFSET := Vector3(0.14, -0.13, -0.22)
const BASE_FOV := 80.0
## The item's longest side is shown at this size (metres), whatever its real size.
const SIZE := 0.13
## A little turn so it doesn't face the camera flat-on: yaw, pitch (degrees).
const TURN := Vector3(-12.0, -35.0, 0.0)
## Per-item turns where the model's long side would point at the camera.
const ITEM_TURN := {"lockpicks": Vector3(50.0, -35.0, 0.0), "glass_cutter": Vector3(-12.0, 145.0, 0.0), "emp": Vector3(40.0, -35.0, 0.0)}
## Seconds to raise a newly picked-up item into view.
const RAISE_TIME := 0.18

var heist: Node
var peer := 0
var _shown := ""  # model id on screen, "" for none
var _model: Node3D
var _raise := 1.0


var _rest := OFFSET


func _ready() -> void:
	name = "HeldView"
	position = OFFSET


## OFFSET moved for a camera of vertical `fov`: the same distance, the angles
## off the view centre scaled with the FOV (so it stays in the lower right corner).
static func offset_for(fov: float) -> Vector3:
	var k := fov / BASE_FOV
	var ax := atan2(OFFSET.x, -OFFSET.z) * k
	var ay := atan2(-OFFSET.y, -OFFSET.z) * k
	return Vector3(tan(ax), -tan(ay), -1.0).normalized() * OFFSET.length()


func _process(delta: float) -> void:
	if heist == null:
		heist = get_tree().get_first_node_in_group("heist")
	var id := held_model_id()
	if id != _shown:
		var item = heist.carried_item(peer) if id != "" else null
		_show(id, item.model_material() if item != null and item.has_method("model_material") else null)
	var cam := get_parent() as Camera3D
	_rest = offset_for(cam.fov) if cam != null else OFFSET
	if _model != null and _raise < 1.0:
		_raise = minf(1.0, _raise + delta / RAISE_TIME)
	position = _rest + Vector3(0.0, -0.12 * (1.0 - _raise) * (1.0 - _raise), 0.0)


## The model id (ItemModels.FILES key) of what `peer` carries, or "" for nothing
## or an item without a model.
func held_model_id() -> String:
	if heist == null or peer == 0 or not heist.has_method("carried_item"):
		return ""
	var item = heist.carried_item(peer)
	if item == null:
		return ""
	var id: String = item.model_id() if item.has_method("model_id") else str(item.get("tool_id"))
	return id if ItemModels.has_model(id) else ""


func shown() -> String:
	return _shown


func _show(id: String, material: Material = null) -> void:
	if _model != null:
		_model.queue_free()
		_model = null
	_shown = id
	if id == "":
		return
	var holder := Node3D.new()
	var model := ItemModels.make(id, material)
	if model == null:
		_shown = ""
		holder.free()
		return
	holder.add_child(model)
	ItemModels.set_shadows(model, false)
	var box := ItemModels.bounds(model)
	model.position = -box.get_center()
	var longest := maxf(box.size.x, maxf(box.size.y, box.size.z))
	holder.scale = Vector3.ONE * (SIZE / maxf(longest, 0.01))
	var t: Vector3 = ITEM_TURN.get(id, TURN)
	holder.rotation_degrees = Vector3(t.x, t.y, t.z)
	add_child(holder)
	_model = holder
	_raise = 0.0
