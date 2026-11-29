class_name DispatchBoard
extends Obstacle
## The Depot's dispatch board (M9): read it (E, READ_TIME) and it lights up with
## today's loaded truck, for everyone. Reading is quiet; it just takes time in
## the office. `open` means "read". Play again blanks it.

const READ_TIME := 2.0

## The loaded truck's label ("A", "B" or "C"), set by the level.
var answer := ""

var _label: Label3D


func _ready() -> void:
	super()
	_label = Label3D.new()
	_label.position = Vector3(0, 0.6, 0.15)
	_label.font_size = 40
	_label.outline_size = 8
	_label.modulate = Color(1, 0.9, 0.3)
	add_child(_label)


func _offer(_peer: int) -> Dictionary:
	return {"prompt": "Read the dispatch board", "time": READ_TIME}


func _use(peer: int) -> void:
	heist.heist_event.emit("dispatch_read", {"by": peer})
	_open()


## Reading doesn't remove the board: keep it solid and visible.
func _process(_delta: float) -> void:
	collision_layer = 1
	if _label:
		_label.text = tr("DISPATCH\nToday: TRUCK %s") % answer if open else tr("DISPATCH\n(hold E to read)")
