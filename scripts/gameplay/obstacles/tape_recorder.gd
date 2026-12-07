class_name TapeRecorder
extends Obstacle
## The security tape recorder (#203), by the security panel on every real
## target. While it runs, cameras record the faces of unmasked players
## (heist.record_face). Taking the tapes (tonight's tape off a shelf, #634;
## quiet) clears them and
## stops the recording for the rest of the heist. `open` means "taken".
## Rules: docs/superpowers/specs/2026-11-29-robbery-extras-design.md

const TAKE_TIME := 2.5

var _label: Label3D


func _ready() -> void:
	super()
	_label = Label3D.new()
	_label.position = Vector3(0, 0.9, 0)
	_label.font_size = 28
	_label.outline_size = 6
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	add_child(_label)


## Still recording (nobody took the tapes)?
func recording() -> bool:
	return not open


func _offer(_peer: int) -> Dictionary:
	# Find tonight's tape on the shelf (#634; was an eject on the gold gauge, #279).
	return {"prompt": "Take the security tapes", "time": TAKE_TIME, "puzzle": "tapes"}


func _use(peer: int) -> void:
	print("[heist] tapes taken")
	heist.take_tapes(peer)
	_open()


## Host: a wrong tape ejected (#634, PuzzleHost checked it): a silly clip on
## the monitor and a clunk, no noise a guard hears.
func puzzle_mistake(peer: int, puzzle: String, kind: String) -> void:
	if puzzle == "tapes" and kind == "wrong":
		heist.heist_event.emit("tape_wrong", {"by": peer})


## Host: taken without a fuss (the tutorial clears it so tapes stay Advanced training's lesson).
func take_quietly() -> void:
	_open()


## Taken or not, the deck stays where it is.
func _process(_delta: float) -> void:
	collision_layer = 1
	if _label:
		_label.text = tr("TAPES TAKEN") if open else tr("SECURITY TAPES")
		_label.modulate = Color(0.7, 0.7, 0.7) if open else Color(1, 0.5, 0.5)
