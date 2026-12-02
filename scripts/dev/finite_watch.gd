class_name FiniteWatch
extends Node
## Debug builds only (#383 playtest 6): the renderer says "Condition !v.is_finite()"
## from instance_set_transform without naming the node. This watches every
## VisualInstance3D in the game a few times a second and prints the first time
## each one's transform goes non-finite: the node, its parent chain and the
## first ancestor that went bad. A child of the DebugOverlay (windowed debug runs).

## Frames between scans (a scan is a tree walk: cheap, but not every frame).
const EVERY := 20

var root: Node
var reported := {}
var _frame := 0


static func install(parent: Node, watch_root: Node) -> FiniteWatch:
	var w := FiniteWatch.new()
	w.name = "FiniteWatch"
	w.root = watch_root
	w.process_mode = Node.PROCESS_MODE_ALWAYS
	parent.add_child(w)
	return w


func _process(_delta: float) -> void:
	_frame += 1
	if _frame % EVERY != 0 or root == null or not is_instance_valid(root):
		return
	scan(root)


## Report non-finite visuals under `n`. Returns how many new ones it found.
func scan(n: Node) -> int:
	var found := 0
	if n is VisualInstance3D and n.is_inside_tree():
		var g: Transform3D = (n as Node3D).global_transform
		if not finite(g):
			var key := str(n.get_path())
			if not reported.has(key):
				reported[key] = true
				found += 1
				print("[finite] NON-FINITE %s global=%s first_bad=%s" % [key, g.origin, first_bad(n)])
	for c in n.get_children():
		found += scan(c)
	return found


## Is every number in `t` finite? Pure.
static func finite(t: Transform3D) -> bool:
	return t.origin.is_finite() and t.basis.x.is_finite() and t.basis.y.is_finite() and t.basis.z.is_finite()


## The highest ancestor (from the top) whose own local transform is bad, with its script.
static func first_bad(n: Node) -> String:
	var chain: Array[Node] = []
	var at := n
	while at != null:
		chain.push_front(at)
		at = at.get_parent()
	for a in chain:
		if a is Node3D and not finite((a as Node3D).transform):
			var s: Script = a.get_script()
			return "%s (%s) local=%s rot=%s scale=%s" % [a.get_path(), s.resource_path if s != null else a.get_class(),
				(a as Node3D).position, (a as Node3D).rotation, (a as Node3D).scale]
	return "none (a parent scale overflowed?)"
