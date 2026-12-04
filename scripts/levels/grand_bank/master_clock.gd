class_name MasterClock
extends Obstacle
## The master clock on the mezzanine's north wall, over the hall (Grand Bank;
## stage 2, #352; spec section 5, set piece 8). Crank its hands forward (hold E,
## WIND_TIME, in full view of the hall) and every clock in the bank jumps
## (BankClock.wind): the time-lock gate opens 90 s later (BankClock.WIND_DELAY,
## #429: the works catch up), and closing time comes sooner. Once a heist. The guards' reaction (stage 4, #354): any guard who
## can see you at it as the hands jump warns at once, and for WATCH_TIME every
## guard is sharper (a clock that jumped is on everyone's mind: guard_focus).

const WIND_TIME := 8.0
const WATCH_TIME := 60.0
const WATCH_FOCUS := 1.5

var clock: BankClock
var _wound_at := -INF  # host: heist seconds when it was wound


var _hands: Array[Node3D] = []
var _crank: Node3D
var _dial_time := 0.0
var _wind_pose := 0.0


func build_face(lvl: Level) -> void:
	var disk := CylinderMesh.new()
	disk.top_radius = 0.746
	disk.bottom_radius = 0.746
	disk.height = 0.035
	disk.material = Arch.mat(Color("#ead9ab"), 0.60)
	var face := MeshInstance3D.new()
	face.mesh = disk
	face.rotation.x = PI / 2.0
	face.position.z = 0.122
	add_child(face)
	var trim := Arch.buf(lvl)
	for i in 60:
		var angle := TAU * i / 60
		var radial := Vector3(cos(angle), sin(angle), 0)
		trim.box(radial * 0.66 + Vector3(0, 0, 0.145),
			Vector3(0.095 if i % 5 == 0 else 0.037, 0.022 if i % 5 == 0 else 0.012, 0.017), Basis(Vector3.BACK, angle))
	_attach(trim, self, Color("#634633"))
	for i in 2:
		var hand := Node3D.new()
		hand.position.z = 0.18 + i * 0.019
		add_child(hand)
		_hands.append(hand)
		var shape := Arch.buf(lvl)
		var length := 0.43 if i == 0 else 0.59
		shape.box(Vector3(0, length / 2.0 - 0.027, 0), Vector3(0.049 - i * 0.014, length, 0.028))
		_attach(shape, hand, Color("#293232"))
	_crank = Node3D.new()
	_crank.position = Vector3(0.48, -0.47, 0.19)
	add_child(_crank)
	var bar := Arch.buf(lvl)
	bar.box(Vector3(0, 0.062, 0.035), Vector3(0.037, 0.18, 0.052))
	bar.box(Vector3(0, 0.128, 0.085), Vector3(0.062, 0.063, 0.12))
	_attach(bar, _crank, Color("#a77838"))
	_dial_time = BankClock.dial_minutes(clock.bank_time())


func _attach(geometry: Arch.Buf, parent: Node3D, tint: Color) -> void:
	var mesh := MeshInstance3D.new()
	mesh.mesh = geometry.to_mesh(Arch.mat(tint, 0.42, 0.35))
	parent.add_child(mesh)


func reset() -> void:
	super.reset()
	_wound_at = -INF
	_dial_time = BankClock.dial_minutes(0.0)
	_wind_pose = 0.0


## Host (GrandBankLevel.guard_focus): how sharp the guards are now. Pure over the clock.
static func focus_at(wound_at: float, now: float) -> float:
	return WATCH_FOCUS if now - wound_at < WATCH_TIME else 1.0


func focus() -> float:
	return focus_at(_wound_at, float(heist.heist_seconds)) if heist != null else 1.0


func _offer(_peer: int) -> Dictionary:
	if clock == null or clock.was_wound():
		return {}
	return {"prompt": "Wind the master clock forward", "time": WIND_TIME, "hint": "Every clock in the bank jumps: the time lock opens 90 s later"}


func _use(peer: int) -> void:
	if clock != null and clock.wind(peer):
		how = "wound"
		open = true  # done: nothing more to offer (still drawn, still solid)
		_wound_at = float(heist.heist_seconds)
		var p: Node3D = heist.get_player(peer)
		for g in heist.get_guards():
			if p != null and is_instance_valid(g) and not g.is_out() and g.can_spot(p):
				g.suspicion = 1.0  # caught at it: he warns at once
				print("[setpiece] %s saw %d at the master clock" % [g.name, peer])


func _process(delta: float) -> void:
	collision_layer = 1
	if _hands.is_empty():
		return
	var minutes := float(BankClock.dial_minutes(clock.bank_time()))
	_dial_time = lerpf(_dial_time, minutes, 1.0 - exp(-delta * 8.0))
	_hands[0].rotation.z = -_dial_time * TAU / 720.0
	_hands[1].rotation.z = -_dial_time * TAU / 60.0
	_wind_pose = move_toward(_wind_pose, 1.0 if clock.was_wound() else 0.0, delta / 0.82)
	_crank.rotation.z = -TAU * 2.0 * smoothstep(0.0, 1.0, _wind_pose)
