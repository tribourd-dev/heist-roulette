class_name CageSlot
extends Obstacle
## The goofy way into the bullion cage (Grand Bank layer 6; stage 2, #352):
## reach through the bars and work a bar out, one at a time, hand to hand.
## Hold E for WORK_TIME: the next locked piece inside the cage (a gold bar, or
## the bond plate) comes out through the bars and lands at your feet, free to
## carry. Slow, quiet, no tool. Once the cage is open it offers nothing.

const WORK_TIME := 3.0

var cage: BullionCage
## Where a piece lands outside the bars (level space, mirrored).
var out_at := Vector3.ZERO


func _offer(_peer: int) -> Dictionary:
	if cage == null or cage.open or _next() == null:
		return {}
	return {"prompt": "Work a bar out through the bars", "time": WORK_TIME, "hint": "One at a time: no tool needed"}


func _use(peer: int) -> void:
	var b = _next()
	if b == null or cage.open:
		return
	b.locked = false
	b.global_position = out_at
	print("[heist] a bar came out through the cage's bars (%s)" % b.name)
	heist.heist_event.emit("bar_through_bars", {"by": peer, "bag": str(b.name)})


## The next piece still locked in the cage, or null. Bars first, nearest the slot.
func _next():
	if cage == null:
		return null
	var best = null
	var best_d := INF
	for b in cage.locked_bags:
		if not is_instance_valid(b) or not b.locked or b.carried_by != 0:
			continue
		var d: float = (b.global_position - global_position).length() + (0.0 if b.get("job") != true else 100.0)
		if d < best_d:
			best_d = d
			best = b
	return best


## A slot in the bars: never solid (layer 4: only the interact ray finds it),
## never "opens".
func _process(_delta: float) -> void:
	collision_layer = 4
	var mesh := get_node_or_null("Mesh") as Node3D
	if mesh:
		mesh.visible = cage != null and not cage.open
