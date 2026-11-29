class_name PayPhone
extends Obstacle
## A pay phone (#186), one per target. A civilian running for help heads for
## whichever is nearer, a working phone or an awake guard, and calls the police
## from here (Civilian.CState.CALL, CALL_TIME). A finished call raises the alarm
## with the police already on their way (HEAD_START seconds off the timer).
##
## The crew can cut the line first: quietly with bolt cutters, or by ripping
## the handset out, which guards within NOISE_RADIUS hear. `open` means "cut";
## a cut phone stays on the wall, dead, until Play again.

const CUT_TIME := 1.0
const RIP_TIME := 2.5
const NOISE_RADIUS := 8.0
const CALL_TIME := 4.0
const HEAD_START := 20.0
const CALLED_ALARM_TEXT := "A civilian called the police!"

var _label: Label3D
var _cord: MeshInstance3D


func _ready() -> void:
	super()
	_label = Label3D.new()
	_label.position = Vector3(0, 0.65, 0)
	_label.font_size = 28
	_label.outline_size = 6
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	add_child(_label)
	_cord = MeshInstance3D.new()
	var m := BoxMesh.new()
	m.size = Vector3(0.04, 0.6, 0.04)
	_cord.mesh = m
	_cord.position = Vector3(0, -0.6, 0)  # dangling under it
	add_child(_cord)


## Working: nobody has cut it.
func works() -> bool:
	return not open


func _offer(peer: int) -> Dictionary:
	if heist.carried_tool(peer) == "bolt_cutters":
		return {"prompt": "Cut the phone line", "time": CUT_TIME}
	return {"prompt": "Rip out the phone (loud)", "time": RIP_TIME, "hint": "Bolt cutters cut the line quietly"}


func _use(peer: int) -> void:
	var quiet: bool = heist.carried_tool(peer) == "bolt_cutters"
	print("[heist] phone line %s" % ("cut" if quiet else "ripped out"))
	if not quiet:
		heist.make_noise(global_position, NOISE_RADIUS)
	heist.heist_event.emit("phone_cut", {"by": peer, "loud": not quiet})
	_open()


## Host: `civ` finished a call.
func complete_call(civ: Node3D) -> void:
	if open or heist == null:
		return
	heist.police_called(str(civ.name), int(civ.get("reporting_on")), HEAD_START, CALLED_ALARM_TEXT)


## Cut or not, the phone stays on the wall.
func _process(_delta: float) -> void:
	collision_layer = 1
	if _cord:
		_cord.visible = open
	if _label:
		_label.text = tr("LINE CUT") if open else tr("PAY PHONE")
		_label.modulate = Color(0.7, 0.7, 0.7) if open else Color(0.9, 0.9, 1.0)
