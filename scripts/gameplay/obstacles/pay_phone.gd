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
##
## Once the alarm rings, the saboteur can call in a tip from a working phone
## (SaboteurLevers): cutting the line early takes that lever away too.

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
	_label.double_sided = false
	add_child(_label)
	_cord = MeshInstance3D.new()
	var m := BoxMesh.new()
	m.size = Vector3(0.04, 0.6, 0.04)
	_cord.mesh = m
	_cord.position = Vector3(0, -0.6, 0)  # dangling under it
	add_child(_cord)
	_place_label()


## A sign on the wall above the phone, facing the room. (A billboard swung half
## into the wall when seen at an angle and read "PAY PH".) Walls must be in the
## physics space to find the wall: wait for physics, like ObstacleDress.
func _place_label() -> void:
	for i in 2:
		await get_tree().physics_frame
		if not is_inside_tree():
			return
	var size := Vector3(0.3, 0.8, 0.5)
	for c in get_children():
		if c is CollisionShape3D and (c as CollisionShape3D).shape is BoxShape3D:
			size = ((c as CollisionShape3D).shape as BoxShape3D).size
	var yaw := ObstacleDress.facing_yaw(self, size)
	var out := Vector3(sin(yaw), 0, cos(yaw))  # the front, away from the wall (local)
	var depth := absf(out.x) * size.x + absf(out.z) * size.z
	_label.rotation.y = yaw
	_label.position = Vector3(0, 0.65, 0) + out * (depth / 2.0 + 0.02)


## The label (for tests).
func label() -> Label3D:
	return _label


## Working: nobody has cut it.
func works() -> bool:
	return not open


func _offer(peer: int) -> Dictionary:
	var levers = heist.get_levers() if heist.has_method("get_levers") else null
	if levers != null and heist.is_alarm() and levers.is_saboteur(peer):
		# After the alarm the saboteur's phone is for tips only: never a cut by
		# mistake when the next tip isn't ready (the cooldown is synced).
		if levers.can_tip(peer):
			return {"prompt": tr("Call in a tip on the crew"), "time": levers.TIP_HOLD}
		return {"prompt": tr("No tip right now (%d left; one every %d s)") % [levers.TIPS_MAX - levers.tips_used,
			int(levers.TIP_COOLDOWN)], "time": 0.0, "info_only": true}
	if heist.carried_tool(peer) == "bolt_cutters":
		return {"prompt": "Cut the phone line", "time": CUT_TIME, "tool": "bolt_cutters"}
	return {"prompt": "Rip out the phone (loud)", "time": RIP_TIME, "hint": "Bolt cutters cut the line quietly"}


func _use(peer: int) -> void:
	var levers = heist.get_levers() if heist.has_method("get_levers") else null
	if levers != null and heist.is_alarm() and levers.is_saboteur(peer):
		levers.tip(peer)  # the line stays connected: that's the point (tip() re-checks)
		return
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
		var levers = heist.get_levers() if heist != null and heist.has_method("get_levers") else null
		var warm: bool = not open and levers != null and levers.phone_warm()
		_label.text = tr("LINE CUT") if open else tr("PAY PHONE")
		if warm:
			_label.text += "\n" + tr("(the receiver's still warm)")
		_label.modulate = Color(0.7, 0.7, 0.7) if open else (Color(1, 0.6, 0.3) if warm else Color(0.9, 0.9, 1.0))
