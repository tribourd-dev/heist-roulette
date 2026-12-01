class_name GBStoreyCull
extends Node
## A stopgap for stage 3's district visibility (Grand Bank stage 2, #352; spec
## section 8, "Draw calls"): nothing culls through floors yet, so from the hall
## the whole vault two storeys down is drawn. Every peer with a camera hides
## stage 2's meshes and labels (the layers' machines, the loot) on storeys the
## camera can't see into:
## - above ground, the atrium joins the ground floor and every storey over it,
##   and the basements are hidden;
## - in a basement, only that storey (things pop in halfway down a stair).
## It hides by render layers (`layers` = 0), so no gameplay rule notices.
## Each one's storey is from where it is now (a carried bag goes with you).
##
## Stage 2b (#373) adds the shell's own batches (track_shell), each tagged with
## its storey, under a looser rule (sees_shell), since a stair or shaft shows
## the next storey's walls: from above the ground floor no basement is drawn,
## from the ground floor not the vault level, and from a basement nothing above
## the first floor's slab (seen up a stair). The street's own slab is the
## ground floor's (Arch._storey_of), so it never goes.

const EVERY := 0.2

var _geos: Array[GeometryInstance3D] = []
var _layers: Array[int] = []
var _shown: Array[bool] = []
## The shell's batches: their storey is fixed (meta "storey").
var _fixed: Array[GeometryInstance3D] = []
var _fixed_k: Array[int] = []
var _fixed_layers: Array[int] = []
var _fixed_shown: Array[bool] = []
var _t := 0.0


## Every mesh and label under `node` is culled by storey from now on.
func track(node: Node) -> void:
	for c in node.find_children("*", "GeometryInstance3D", true, false):
		var g := c as GeometryInstance3D
		_geos.append(g)
		_layers.append(g.layers)
		_shown.append(true)


## Every mesh directly under `lvl` with a "storey" meta (the batches
## Arch.batch_static made by storey) is culled by sees_shell from now on.
func track_shell(lvl: Node) -> void:
	for c in lvl.get_children():
		if c is GeometryInstance3D and c.has_meta("storey"):
			_fixed.append(c)
			_fixed_k.append(int(c.get_meta("storey")))
			_fixed_layers.append((c as GeometryInstance3D).layers)
			_fixed_shown.append(true)


## Can a camera on storey `cam` see into storey `k`? Pure. Below ground only
## stairs join the storeys, so a basement camera draws its own storey only.
static func sees(cam: int, k: int) -> bool:
	return k >= 0 if cam >= 0 else k == cam


## The shell's rule: walls and floors show through a stair hole or a shaft, so
## a storey's neighbours are kept. Pure.
static func sees_shell(cam: int, k: int) -> bool:
	if cam >= 1:
		return k >= 0
	if cam == 0:
		return k >= -1
	return k <= 1


## The storey a camera at height `y` is on: the nearer floor, so on a stair
## the next storey shows halfway down. Pure.
static func camera_storey(y: float) -> int:
	return roundi((y - 1.5) / Storey.HEIGHT)


## The storey a point at height `y` is on (anything up to a storey's ceiling). Pure.
static func storey_of(y: float) -> int:
	return floori((y + 0.3) / Storey.HEIGHT)


func _process(delta: float) -> void:
	_t -= delta
	if _t > 0.0 or (_geos.is_empty() and _fixed.is_empty()):
		return
	_t = EVERY
	var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
	if cam == null:
		return
	var c := camera_storey(cam.global_position.y)
	for i in _geos.size():
		var g := _geos[i]
		if not is_instance_valid(g):
			continue
		var show := sees(c, storey_of(g.global_position.y))
		if show != _shown[i]:
			_shown[i] = show
			g.layers = _layers[i] if show else 0
	for i in _fixed.size():
		var g := _fixed[i]
		if not is_instance_valid(g):
			continue
		var show := sees_shell(c, _fixed_k[i])
		if show != _fixed_shown[i]:
			_fixed_shown[i] = show
			g.layers = _fixed_layers[i] if show else 0
