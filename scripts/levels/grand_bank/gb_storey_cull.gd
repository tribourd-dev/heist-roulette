class_name GBStoreyCull
extends Node
## A stopgap for stage 3's district visibility (Grand Bank stage 2, #352; spec
## section 8, "Draw calls"): nothing culls through floors yet, so from the hall
## the whole vault two storeys down is drawn. Every peer with a camera hides
## stage 2's meshes and labels (the layers' machines, the loot) on storeys the
## camera can't see into:
## - above ground, the atrium joins the ground floor and every storey over it;
## - otherwise only the camera's own storey and the ones next to it (a stair).
## It hides by render layers (`layers` = 0), so no gameplay rule notices.
## Each one's storey is from where it is now (a carried bag goes with you).

const EVERY := 0.2

var _geos: Array[GeometryInstance3D] = []
var _layers: Array[int] = []
var _shown: Array[bool] = []
var _t := 0.0


## Every mesh and label under `node` is culled by storey from now on.
func track(node: Node) -> void:
	for c in node.find_children("*", "GeometryInstance3D", true, false):
		var g := c as GeometryInstance3D
		_geos.append(g)
		_layers.append(g.layers)
		_shown.append(true)


## Can a camera on storey `cam` see into storey `k`? Pure.
static func sees(cam: int, k: int) -> bool:
	return (cam >= 0 and k >= 0) or absi(k - cam) <= 1


## The storey a point at height `y` is on (anything up to a storey's ceiling). Pure.
static func storey_of(y: float) -> int:
	return floori((y + 0.3) / Storey.HEIGHT)


func _process(delta: float) -> void:
	_t -= delta
	if _t > 0.0 or _geos.is_empty():
		return
	_t = EVERY
	var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
	if cam == null:
		return
	var c := storey_of(cam.global_position.y - 1.5)
	for i in _geos.size():
		var g := _geos[i]
		if not is_instance_valid(g):
			continue
		var show := sees(c, storey_of(g.global_position.y))
		if show != _shown[i]:
			_shown[i] = show
			g.layers = _layers[i] if show else 0
