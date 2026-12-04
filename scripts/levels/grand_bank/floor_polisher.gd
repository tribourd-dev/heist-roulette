class_name FloorPolisher
extends GBSetPiece
## The floor polisher (Grand Bank set piece 3; stage 4, #354; spec section 5),
## parked in the grand hall's north-west corner. Switch it on and hold on: it
## pulls you along at SPEED and steers badly (it heads roughly where you look,
## late, with a wobble). Its drone is expected noise: within DRONE_RANGE it
## covers footsteps and picks (heist.make_noise asks masks_noise()).
##
## The price: it leaves a wet trail for WET_TIME. Anyone sprinting on it slips,
## tumbles and drops what they carry (players through SlipTrip, guards here).
## Let go and it wanders off by itself for RUNAWAY_TIME, then cuts out.
##
## Blooper events: `polisher_runaway` (let go while it runs), `slipped`.
##
## Host-authoritative: the machine's position, heading, who holds it and the
## wet points are synced; the holder's own peer moves its body after the
## handle (GBShove.drag).

const PARK := Vector3(-10.4, 0, -18.4)
const PARK_FACING := Vector3(1, 0, 0)
const SPEED := 3.5
const TURN_RATE := 70.0      # degrees a second towards where the holder looks
const WOBBLE := 35.0         # degrees of wobble either side
const WOBBLE_HZ := 0.37
const RUNAWAY_TIME := 20.0
const WET_TIME := 20.0
const WET_EVERY := 0.6       # m between wet points
const WET_R := 0.6
const MAX_WET := 48
const DRONE_RANGE := 8.0
## Noises this big or smaller are covered by the drone (footsteps, picks).
const DRONE_COVERS := 9.0
## The holder stands this far behind the machine's centre (machine space).
const HANDLE := Vector3(0, 0, 1.0)
const LET_GO_RANGE := 2.6
const GUARD_SLIP_SPEED := 4.0
const SLIP_COOLDOWN := 3.0

# Synced
var on := false
var holder := 0
var wet := PackedVector3Array()

var machine: CharacterBody3D
var _wet_age := PackedFloat32Array()   # host
var _heading := 0.0                    # host: yaw (radians)
var _t := 0.0
var _run_left := 0.0
var _since_wet := 0.0
var _slipped := {}                      # host: guard instance id -> clock of their slip
var _puddles: MultiMeshInstance3D


func _ready() -> void:
	super._ready()
	NetUtil.add_sync(self, [".:on", ".:holder", ".:wet"])
	if machine != null:
		NetUtil.add_sync(machine, [".:position", ".:rotation"], NetUtil.SMOOTH_EVERY)


func reset() -> void:
	if holder != 0 and shove != null:
		shove.undrag(holder)
	on = false
	holder = 0
	wet = PackedVector3Array()
	_wet_age = PackedFloat32Array()
	_run_left = 0.0
	if machine != null:
		machine.position = m(PARK)
		var f := PARK_FACING
		if mirrored:
			f.x = -f.x
		_heading = atan2(-f.x, -f.z)
		machine.rotation = Vector3(0, _heading, 0)


## Every peer: the machine (a placeholder box on a disc), its handle and the puddles.
func build_look() -> void:
	machine = CharacterBody3D.new()
	machine.name = "Polisher"
	machine.collision_layer = 0
	machine.collision_mask = 1
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = Vector3(0.7, 0.5, 0.7)
	cs.shape = sh
	cs.position = Vector3(0, 0.35, 0)
	machine.add_child(cs)
	add_child(machine, true)
	# Stage 5 (#355): a round housing with a motor on top, a steel handle tube
	# raked back with rubber grips and a coil of flex (was a box on a disc).
	var shell := Arch.Buf.new(mirrored)
	shell.cylinder(Vector3(0, 0.08, 0), 0.4, 0.37, 0.2, 16, true)
	shell.cylinder(Vector3(0, 0.28, -0.05), 0.2, 0.17, 0.22, 12, true)
	mesh_of("Body", shell, Color(0.8, 0.22, 0.14), false, 30.0, machine)  # i18n-ignore (node names)
	var steel := Arch.Buf.new(mirrored)
	steel.cylinder(Vector3(0, 0.5, -0.05), 0.1, 0.1, 0.04, 10, true)
	steel.box(Vector3(0, 0.755, 0.39), Vector3(0.05, 1.0, 0.05), Basis(Vector3.RIGHT, 0.62))  # up and back, to the holder
	steel.box(Vector3(0, 1.16, 0.68), Vector3(0.56, 0.04, 0.04))
	mesh_with("Handle", steel, Arch.mat(Color(0.62, 0.64, 0.66), 0.35, 0.7), 30.0, machine)  # i18n-ignore (node names)
	var b := Arch.Buf.new(mirrored)
	b.cylinder(Vector3(0, 0.0, 0), 0.42, 0.42, 0.08, 12)
	for x: float in [-0.24, 0.24]:
		b.box(Vector3(x, 1.16, 0.68), Vector3(0.12, 0.06, 0.06))
	b.cylinder(Vector3(0, 0.56, 0.24), 0.1, 0.1, 0.07, 10, true, true)  # the flex, coiled on the handle
	mesh_of("Pad", b, Color(0.12, 0.12, 0.13), false, 30.0, machine)  # i18n-ignore (node names)
	var t := target_body("polisher", "PolisherHandle", Vector3.ZERO, Vector3(0.9, 1.2, 1.4))
	remove_child(t)
	machine.add_child(t)
	t.position = Vector3(0, 0.6, 0.2)
	var l := label("PolisherLabel", I18n.t("FLOOR POLISHER"), Vector3.ZERO, 20)
	remove_child(l)
	machine.add_child(l)
	l.position = Vector3(0, 1.45, 0)
	_puddles = MultiMeshInstance3D.new()
	_puddles.name = "WetTrail"
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	var disc := CylinderMesh.new()
	disc.top_radius = WET_R
	disc.bottom_radius = WET_R
	disc.height = 0.01
	disc.radial_segments = 12
	disc.material = material(Color(0.3, 0.55, 0.85, 0.6), true)
	mm.mesh = disc
	mm.instance_count = MAX_WET
	mm.visible_instance_count = 0
	_puddles.multimesh = mm
	_puddles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_puddles.visibility_range_end = 40.0
	add_child(_puddles, true)
	reset()


# --- Pure (tested) ---------------------------------------------------------------------

## The heading after `delta` s steering towards `want` (radians) at TURN_RATE,
## plus the wobble at clock `t`. Pure.
static func steer(heading: float, want: float, t: float, delta: float) -> float:
	var wobbly := want + deg_to_rad(WOBBLE) * sin(t * TAU * WOBBLE_HZ) * 1.0
	var d := wrapf(wobbly - heading, -PI, PI)
	var step := deg_to_rad(TURN_RATE) * delta
	return wrapf(heading + clampf(d, -step, step), -PI, PI)


## Does the drone cover a noise of `radius` at `point`, the polisher running at
## `machine_at`? Pure.
static func covers(on_now: bool, machine_at: Vector3, point: Vector3, radius: float) -> bool:
	return on_now and radius <= DRONE_COVERS and near(point, machine_at, DRONE_RANGE)


## The wet points still wet after `delta`: [points, ages]. Pure.
static func dry(points: PackedVector3Array, ages: PackedFloat32Array, delta: float) -> Array:
	var p := PackedVector3Array()
	var a := PackedFloat32Array()
	for i in points.size():
		var age := ages[i] + delta
		if age < WET_TIME:
			p.append(points[i])
			a.append(age)
	return [p, a]


## Does a guard moving at `speed` on a wet point slip? Pure.
static func guard_slips(speed: float, since_last: float) -> bool:
	return speed >= GUARD_SLIP_SPEED and since_last >= SLIP_COOLDOWN


# --- Interaction ---------------------------------------------------------------------------

func _offer(_target: String, peer: int) -> Dictionary:
	if holder == peer:
		return {"prompt": "Let go of the polisher", "time": 0.0}
	if holder != 0:
		return {"prompt": "Someone's riding the polisher", "time": 0.0, "info_only": true}
	if heist.carried_item(peer) != null and heist.carrying_heavy(peer):
		return {"prompt": "Hands full: put it down first", "time": 0.0, "info_only": true}
	if on:
		return {"prompt": "Grab the runaway polisher", "time": 0.3}
	return {"prompt": "Switch on the floor polisher and hold on", "time": 0.6,
		"hint": "It pulls hard and steers badly. It leaves the floor wet"}


func _use(_target: String, peer: int) -> void:
	if holder == peer:
		_let_go("let_go")
		return
	if holder != 0:
		return
	holder = peer
	on = true
	_run_left = 0.0
	if shove != null:
		shove.drag(peer, machine, HANDLE)
	print("[setpiece] %d holds on to the floor polisher" % peer)


func _let_go(why: String) -> void:
	var who := holder
	if who != 0 and shove != null:
		shove.undrag(who)
	holder = 0
	if on:
		_run_left = RUNAWAY_TIME
		print("[setpiece] the floor polisher runs away (%s, %d)" % [why, who])
		heist.heist_event.emit("polisher_runaway", {"by": who, "why": why})


## Host (heist.make_noise via the level): is this noise drowned out?
func masks(point: Vector3, radius: float) -> bool:
	return machine != null and covers(on, machine.global_position, point, radius)


## The wet trail as SlipTrip hazards (every peer).
func hazards() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for p in wet:
		out.append({"kind": "wet", "pos": lvl.to_global(p) if lvl != null else p, "r": WET_R, "prop": "polisher"})
	return out


# --- Host ----------------------------------------------------------------------------------

func _physics_process(delta: float) -> void:
	if not multiplayer.is_server() or machine == null:
		return
	_t += delta
	if not wet.is_empty():
		var d := dry(wet, _wet_age, delta)
		if (d[0] as PackedVector3Array).size() != wet.size():
			wet = d[0]
		_wet_age = d[1]
	if heist == null or not heist.is_active():
		return
	_slip_guards()
	if not on:
		return
	if holder != 0:
		var p: Node3D = heist.get_player(holder)
		var handle := machine.global_transform * HANDLE
		if p == null or not heist.can_act(holder) or Vector2(p.global_position.x - handle.x, p.global_position.z - handle.z).length() > LET_GO_RANGE:
			_let_go("shaken_off")
		else:
			_heading = steer(_heading, p.global_rotation.y, _t, delta)
	else:
		_run_left -= delta
		if _run_left <= 0.0:
			on = false
			print("[setpiece] the floor polisher cut out")
			return
		_heading = steer(_heading, _heading + sin(_t * 0.9) * 1.2, _t, delta)
	machine.rotation = Vector3(0, _heading, 0)
	var fwd := -machine.global_basis.z
	machine.velocity = Vector3(fwd.x, 0, fwd.z) * SPEED
	var before := machine.global_position
	machine.move_and_slide()
	if machine.get_slide_collision_count() > 0:
		_heading += PI * 0.6  # bounced off a wall: off it goes another way
	_since_wet += machine.global_position.distance_to(before)
	if _since_wet >= WET_EVERY:
		_since_wet = 0.0
		var w := wet.duplicate()
		var a := _wet_age.duplicate()
		w.append(lvl.to_local(machine.global_position) if lvl != null else machine.global_position)
		a.append(0.0)
		while w.size() > MAX_WET:
			w.remove_at(0)
			a.remove_at(0)
		wet = w
		_wet_age = a


## Guards (and officers) running over the wet slip: dizzy, shoved, a blooper.
func _slip_guards() -> void:
	if wet.is_empty():
		return
	for g in heist.get_guards():
		if not is_instance_valid(g) or g.is_out():
			continue
		var speed: float = Vector2(g.velocity.x, g.velocity.z).length()
		var key: int = g.get_instance_id()
		if not guard_slips(speed, _t - float(_slipped.get(key, -INF))):
			continue
		for h in hazards():
			if near(g.global_position, h.pos, WET_R):
				_slipped[key] = _t
				g.shake_off(g.global_position - g.velocity.normalized(), 1.5, 0.3)
				print("[setpiece] %s slipped on the wet floor" % g.name)
				heist.heist_event.emit("slipped", {"guard": str(g.name), "on": "wet"})
				break


# --- Every peer: the puddles ------------------------------------------------------------------

func _process(_delta: float) -> void:
	if _puddles == null:
		return
	var mm := _puddles.multimesh
	var n := mini(wet.size(), MAX_WET)
	mm.visible_instance_count = n
	for i in n:
		mm.set_instance_transform(i, Transform3D(Basis.IDENTITY, wet[i] + Vector3(0, 0.04, 0)))
