class_name Civilian
extends CharacterBody3D
## A civilian (#54): a customer, a clerk, a window-shopper. Simulated on the
## host; everyone else sees the synced position, facing, state and witness meter.
## Rules: docs/superpowers/specs/2026-11-28-levels-hostages-design.md
##
## IDLE:    wander between the level's points, pausing now and then.
## WITNESS: a crew member is *acting* in view (heist.is_acting: carrying a tool or
##          loot, restraining someone, escorting staff). The "!" meter fills over
##          WITNESS_TIME; out of sight it drains, back to IDLE at zero.
## RUN:     full meter: run to the nearer of an awake guard and a working pay
##          phone (#186). Reaching a guard raises the alarm. Grabbing them on
##          the way stops it (#55).
## CALL:    at the phone, calling the police for PayPhone.CALL_TIME. Grab them or
##          take them down to stop it; cutting the line sends them to a guard.
##          A phone carrier (#205) calls on their mobile instead, right where
##          they are, and sneaks a call while tied up and unwatched (SNEAK_DELAY)
##          unless someone frisked them.
## PANIC:   once the alarm is on, from any free state: cower where they are.
## RELEASED: let go to the police during the alarm (#204). Gone until Play again.
## HELD / TIED: hostages (#55). They can't witness or report. Let go during
##          CASING they run to report; during the alarm they panic.
## Guards and cameras ignore civilians. Only while CASING do they witness.

const NetUtil := preload("res://scripts/net_util.gd")

enum CState { IDLE, WITNESS, RUN, PANIC, HELD, TIED, OUT, CALL, RELEASED }

const VIEW_RANGE := 9.0
const VIEW_HALF_ANGLE := 35.0
const WITNESS_TIME := 1.5
const DRAIN_RATE := 0.5   # meter per second, out of sight
const WALK_SPEED := 1.6
const RUN_SPEED := 4.0
const REPORT_RANGE := 1.5
const PHONE_RANGE := 1.6
const PAUSE_MIN := 3.0
const PAUSE_MAX := 8.0
const ALARM_TEXT := "A civilian alerted security!"
## Mobile phones (#205).
const MOBILE_ALARM_TEXT := "Someone called the police on a mobile phone!"
const SNEAK_DELAY := 12.0
const WATCH_RANGE := 4.0

var heist: Node
## Points to wander between (the spawn point is home and the first stop).
var wander: Array[Vector3] = []
var color := Color(0.55, 0.45, 0.35)
## What players call them: "Grab the customer".
var role_name := "civilian"
## Staff carry keycards: the keycard cloner can copy theirs (M9).
var staff := false
## Out cold after a takedown (#184): seconds left (synced through cstate OUT).
var down_left := 0.0
## Weapons: held up at gunpoint (synced; the OUT state with hands up).
var surrendered := false
var _body_seen := false  # host: a body in view this tick (#185)
## Host: seconds left on the phone (#186).
var call_left := 0.0
## Mobile phones (#205): carrying one now; the layout gave them one; host
## timers for a call on it and for being left unwatched while tied.
var has_phone := false
var _phone_start := false
var _on_mobile := false
var _unwatched := 0.0

## A training mannequin (#151): can be grabbed, tied and dragged, but never
## notices, reports or panics.
var inert := false

# --- Synced (host -> everyone) -----------------------------------------------------
var cstate: int = CState.IDLE
var witness := 0.0
var net_position := Vector3.ZERO
var net_yaw := 0.0
## Host: the crew member they saw (for the reveal only; never shown in play).
var reporting_on := 0
## Mobile phones (#205): searched by the crew; whether they gave up a phone;
## calling from where they lie, tied up.
var frisked := false
var phone_taken := false
var sneaking_call := false

var _interp := NetInterp.new()
var _home := Vector3.ZERO
var _wp := 0
var _pause := 0.0
var _agent: NavigationAgent3D
var _body: MeshInstance3D
var _label: Label3D
var _rng := RandomNumberGenerator.new()
var _noticed: Array[int] = []  # host: crew members this civilian has half-noticed


func _ready() -> void:
	_home = position
	collision_layer = 2  # like players: the interact ray finds them (hostages, #55)
	collision_mask = 1
	set_meta("interact_id", "civ:" + name)
	_rng.seed = hash(name)

	var shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.35
	capsule.height = 1.7
	shape.shape = capsule
	shape.position.y = 0.85
	add_child(shape)

	_body = MeshInstance3D.new()
	var mesh := CapsuleMesh.new()
	mesh.radius = 0.35
	mesh.height = 1.7
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mesh.material = mat
	_body.mesh = mesh
	_body.position.y = 0.85
	add_child(_body)

	_label = Label3D.new()
	_label.position.y = 2.2
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.font_size = 112
	_label.outline_size = 20
	_label.no_depth_test = true
	add_child(_label)

	_agent = NavigationAgent3D.new()
	_agent.path_desired_distance = 0.5
	_agent.target_desired_distance = 0.5
	_agent.radius = 0.4
	add_child(_agent)

	net_position = position
	var sync := NetUtil.add_sync(self, [".:net_position", ".:net_yaw", ".:cstate", ".:witness", ".:surrendered",
		".:frisked", ".:phone_taken", ".:sneaking_call"])
	sync.synchronized.connect(func() -> void:
		if not multiplayer.is_server():
			_interp.push(Time.get_ticks_msec() + Network.dev_net_delay_ms, net_position, net_yaw))


## Back home, calm, nobody holding them.
func reset() -> void:
	position = _home
	rotation = Vector3.ZERO
	velocity = Vector3.ZERO
	cstate = CState.IDLE
	witness = 0.0
	reporting_on = 0
	down_left = 0.0
	surrendered = false
	call_left = 0.0
	has_phone = _phone_start
	frisked = false
	phone_taken = false
	sneaking_call = false
	_on_mobile = false
	_unwatched = 0.0
	_noticed.clear()
	_wp = 0
	_pause = 0.0


# --- Hostage hooks (#55) -------------------------------------------------------------

## Seconds to fill the meter: WITNESS_TIME on Normal, per the tier otherwise.
func witness_time() -> float:
	return float(Difficulty.value(Difficulty.of(heist), "witness"))


## Host: `by` grabbed them (0 = let go).
func set_held(by: int) -> void:
	_on_mobile = false
	if by != 0:
		if cstate != CState.TIED:
			cstate = CState.HELD
		witness = 0.0
	elif cstate == CState.HELD:
		_let_go()


## Host: tied up (true) or untied (false).
func set_tied(tied: bool) -> void:
	if tied:
		cstate = CState.TIED
		witness = 0.0
	elif cstate == CState.TIED:
		_let_go()


## Host: walk toward `leader`, stopping FOLLOW_DISTANCE short (held or dragged).
func follow(leader: Vector3, delta: float) -> void:
	var step := Hostages.follow_step(global_position, leader, delta)
	if step == Vector3.ZERO:
		return
	rotation.y = atan2(-step.x, -step.z)
	if is_inside_tree() and can_process() and delta > 0.0:
		# move_and_slide() moves velocity × the engine's frame time, not `delta`
		# (tests step us with their own): scale so it moves exactly `step` (T1, #211).
		var frame := get_physics_process_delta_time() if Engine.is_in_physics_frame() else get_process_delta_time()
		velocity = step / maxf(frame, 0.0001)
		move_and_slide()
		velocity = Vector3.ZERO
	else:
		global_position += step


## Host: knocked out for `seconds`. Out cold, they can't witness or report.
func knock_out(seconds: float) -> void:
	_on_mobile = false
	sneaking_call = false
	cstate = CState.OUT
	down_left = seconds
	surrendered = false
	witness = 0.0
	velocity = Vector3.ZERO


## Host: held up at gunpoint for `seconds` (Weapons). Tie them to keep them.
func surrender(seconds: float) -> void:
	knock_out(seconds)
	surrendered = true


## Level build (#205): this civilian carries a mobile phone.
func give_phone() -> void:
	has_phone = true
	_phone_start = true


## Host: the crew searched them (#205). Returns whether they had a phone.
func frisk() -> bool:
	var found := has_phone
	has_phone = false
	frisked = true
	phone_taken = found
	if sneaking_call:
		sneaking_call = false
		call_left = 0.0
	if _on_mobile:
		_on_mobile = false
		cstate = CState.PANIC if heist != null and heist.is_alarm() else CState.RUN
	return found


## Can the crew search them? (Held, tied or out cold, and not searched yet.)
func can_frisk() -> bool:
	return not frisked and not inert and (is_restrained() or is_out())


## Host: released to the police (#204). They walk out of the level: hidden,
## and far below it so nothing can aim at them, until Play again.
func release() -> void:
	cstate = CState.RELEASED
	witness = 0.0
	velocity = Vector3.ZERO
	position = Vector3(_home.x, -40.0, _home.z)


func is_released() -> bool:
	return cstate == CState.RELEASED


func is_out() -> bool:
	return cstate == CState.OUT


func is_restrained() -> bool:
	return cstate == CState.HELD or cstate == CState.TIED


func _let_go() -> void:
	if heist != null and heist.is_alarm():
		cstate = CState.PANIC
	else:
		cstate = CState.RUN  # straight to a guard to tell them


# --- Host simulation -------------------------------------------------------------------

func _physics_process(delta: float) -> void:
	if heist == null or not multiplayer.is_server() or not heist.is_active() or cstate == CState.RELEASED:
		return
	var seen := _seen_acting_player()
	_body_seen = seen == 0 and _sees_body()
	_think(delta, seen)


## One host tick, given who (if anyone) they can see acting right now.
func _think(delta: float, seen: int) -> void:
	if cstate == CState.RELEASED:
		return
	if cstate == CState.OUT:
		down_left = maxf(0.0, down_left - delta)
		if down_left <= 0.0:
			surrendered = false
			_let_go()  # comes round: runs for help (or panics in the alarm)
		return
	if is_restrained() or inert:
		velocity = Vector3.ZERO
		if cstate == CState.TIED and not inert:
			_step_sneak_call(delta)
		return
	if heist.is_alarm():
		if cstate != CState.PANIC:
			cstate = CState.PANIC
			witness = 0.0
		velocity = Vector3.ZERO
		return
	match cstate:
		CState.IDLE, CState.WITNESS:
			if seen != 0:
				cstate = CState.WITNESS
				reporting_on = seen
				witness = minf(1.0, witness + delta / witness_time())
				if witness >= 0.5 and not seen in _noticed:  # once per crew member per heist
					_noticed.append(seen)
					heist.heist_event.emit("witnessed", {"civilian": str(name), "on": seen})
				_face(heist.get_player(seen).global_position, delta)
				if witness >= 1.0:
					cstate = CState.RUN
				return
			if _body_seen:  # someone out cold or tied up (#185)
				cstate = CState.WITNESS
				witness = minf(1.0, witness + delta / witness_time())
				if witness >= 1.0:
					cstate = CState.RUN
				return
			if cstate == CState.WITNESS:
				witness = maxf(0.0, witness - delta * DRAIN_RATE)
				if witness <= 0.0:
					cstate = CState.IDLE
				return
			_wander(delta)
		CState.RUN:
			if has_phone:
				_start_mobile_call()  # no need to find a phone (#205)
			else:
				_run_to_guard(delta)
		CState.CALL:
			_step_call(delta)
		CState.PANIC:
			velocity = Vector3.ZERO


func _wander(delta: float) -> void:
	if wander.is_empty():
		return
	if _pause > 0.0:
		_pause -= delta
		return
	var goal: Vector3 = wander[_wp]
	if Vector2(global_position.x - goal.x, global_position.z - goal.z).length() < 0.5:
		_wp = (_wp + 1) % wander.size()
		_pause = _rng.randf_range(PAUSE_MIN, PAUSE_MAX)
		return
	_move_to(goal, WALK_SPEED, delta)


func _run_to_guard(delta: float) -> void:
	# A working pay phone, if it's nearer than the nearest awake guard (#186).
	var phone = heist.get_pay_phone() if heist.has_method("get_pay_phone") else null
	if phone != null and not phone.works():
		phone = null
	var guard: Node3D = null
	var best := INF
	var any_guards := false
	for g in heist.level.guards:
		any_guards = true
		if g.has_method("is_out") and g.is_out():
			continue  # out cold or tied: no help
		var d: float = global_position.distance_to(g.global_position)
		if d < best:
			best = d
			guard = g
	if phone != null and (guard == null or _flat_dist(phone.global_position) < best):
		if _flat_dist(phone.global_position) <= PHONE_RANGE:
			cstate = CState.CALL
			call_left = phone.CALL_TIME
			velocity = Vector3.ZERO
			return
		_move_to(phone.global_position, RUN_SPEED, delta)
		return
	if guard == null and any_guards:
		cstate = CState.PANIC  # nobody left to tell
		return
	if guard == null or Vector2(global_position.x - guard.global_position.x,
			global_position.z - guard.global_position.z).length() <= REPORT_RANGE:
		heist.heist_event.emit("civilian_reported", {"civilian": str(name), "on": reporting_on})
		heist.raise_alarm(ALARM_TEXT, reporting_on)
		cstate = CState.PANIC
		return
	_move_to(guard.global_position, RUN_SPEED, delta)


func _start_mobile_call() -> void:
	cstate = CState.CALL
	_on_mobile = true
	call_left = PayPhone.CALL_TIME
	velocity = Vector3.ZERO


## Host, tied up with a phone in their pocket (#205): once nobody from the crew
## has been within WATCH_RANGE for SNEAK_DELAY, they call (CALL_TIME).
func _step_sneak_call(delta: float) -> void:
	if not has_phone or heist.is_alarm():
		sneaking_call = false
		return
	if sneaking_call:
		call_left = maxf(0.0, call_left - delta)
		if call_left <= 0.0:
			sneaking_call = false
			has_phone = false
			heist.police_called(str(name), reporting_on, PayPhone.HEAD_START, MOBILE_ALARM_TEXT)
		return
	var watched := false
	for p in heist.get_free_players():
		if _flat_dist(p.global_position) <= WATCH_RANGE:
			watched = true
			break
	_unwatched = 0.0 if watched else _unwatched + delta
	if _unwatched >= SNEAK_DELAY:
		sneaking_call = true
		call_left = PayPhone.CALL_TIME


## Host, on the phone: count down; a cut line sends them looking for a guard.
func _step_call(delta: float) -> void:
	velocity = Vector3.ZERO
	if _on_mobile:
		call_left = maxf(0.0, call_left - delta)
		if call_left <= 0.0:
			_on_mobile = false
			cstate = CState.PANIC
			heist.police_called(str(name), reporting_on, PayPhone.HEAD_START, MOBILE_ALARM_TEXT)
		return
	var phone = heist.get_pay_phone()
	if phone == null or not phone.works():
		cstate = CState.RUN
		return
	_face(phone.global_position, delta)
	call_left = maxf(0.0, call_left - delta)
	if call_left <= 0.0:
		cstate = CState.PANIC
		phone.complete_call(self)


func _flat_dist(p: Vector3) -> float:
	return Vector2(global_position.x - p.x, global_position.z - p.z).length()


func _move_to(goal: Vector3, speed: float, delta: float) -> void:
	_agent.target_position = goal
	var next := _agent.get_next_path_position()
	var dir := next - global_position
	dir.y = 0.0
	if dir.length() < 0.05:  # navmesh not ready yet: head straight there
		dir = goal - global_position
		dir.y = 0.0
	dir = dir.normalized()
	velocity = dir * speed
	if is_inside_tree():
		move_and_slide()
	if dir.length_squared() > 0.01:
		_face(global_position + dir, delta)


func _face(point: Vector3, delta: float) -> void:
	var d := point - global_position
	if Vector2(d.x, d.z).length() < 0.01:
		return
	rotation.y = lerp_angle(rotation.y, atan2(-d.x, -d.z), 1.0 - exp(-8.0 * delta))


## Can they see `point` right now (in their cone and range, nothing solid or
## smoky in the way)? Host. Used for takedowns they'd witness and bodies.
func can_see_point(point: Vector3) -> bool:
	if not is_inside_tree():
		return false
	var eye := global_position + Vector3(0, 1.6, 0)
	var forward := -global_basis.z
	forward.y = 0.0
	var to: Vector3 = point - eye
	if to.length() > VIEW_RANGE or rad_to_deg(forward.angle_to(Vector3(to.x, 0, to.z))) > VIEW_HALF_ANGLE:
		return false
	if heist != null and heist.smoke_blocks(eye, point):
		return false
	return get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(eye, point, DoorSwing.SIGHT_MASK)).is_empty()


## Peer id of a crew member acting in their view cone, with nothing solid in the way; 0 if none.
## Host: can they see a body (#185)? Only while casing.
func _sees_body() -> bool:
	if heist == null or heist.state != heist.State.CASING:
		return false
	for b in heist.get_bodies():
		if b != self and can_see_point(b.global_position + Vector3(0, 0.4, 0)):
			return true
	return false


func _seen_acting_player() -> int:
	if heist == null or heist.state != heist.State.CASING:
		return 0
	var eye := global_position + Vector3(0, 1.6, 0)
	var forward := -global_basis.z
	forward.y = 0.0
	var space := get_world_3d().direct_space_state
	for p: Node3D in heist.get_visible_players():
		var id: int = p.name.to_int()
		if not heist.is_acting(id):
			continue
		var target: Vector3 = p.global_position + Vector3(0, 1.2, 0)
		var to: Vector3 = target - eye
		if to.length() > VIEW_RANGE:
			continue
		if rad_to_deg(forward.angle_to(Vector3(to.x, 0, to.z))) > VIEW_HALF_ANGLE:
			continue
		if heist.smoke_blocks(eye, target):
			continue
		if space.intersect_ray(PhysicsRayQueryParameters3D.create(eye, target, DoorSwing.SIGHT_MASK)).is_empty():
			return id
	return 0


# --- Every peer: visuals ---------------------------------------------------------------

func _process(_delta: float) -> void:
	if multiplayer.is_server():
		net_position = position
		net_yaw = rotation.y
	else:
		var s := _interp.sample(Time.get_ticks_msec())
		if not s.is_empty():
			position = s.pos
			rotation.y = s.yaw
	visible = cstate != CState.RELEASED
	collision_layer = 0 if cstate == CState.RELEASED else 2
	var cower := cstate == CState.PANIC or cstate == CState.TIED or cstate == CState.OUT
	_body.scale.y = 0.6 if cower else 1.0
	_body.position.y = 0.85 * _body.scale.y
	match cstate:
		CState.WITNESS:
			_label.text = "!"
			_label.modulate = Color(1, 0.85, 0.2).lerp(Color(1, 0.3, 0.1), witness)
		CState.RUN:
			_label.text = "!!"
			_label.modulate = Color(1, 0.2, 0.2)
		CState.CALL:
			_label.text = tr("CALLING…")
			_label.modulate = Color(1, 0.4, 0.2)
		CState.PANIC:
			_label.text = "×"
			_label.modulate = Color(0.8, 0.8, 1.0)
		CState.OUT:
			_label.text = tr("HANDS UP") if surrendered else "Zzz"  # i18n-ignore (a sound, not a word)
			_label.modulate = Color(1, 0.8, 0.4) if surrendered else Color(0.8, 0.85, 1.0)
		CState.TIED:
			if sneaking_call:
				_label.text = tr("CALLING…")
				_label.modulate = Color(1, 0.4, 0.2)
			elif phone_taken:
				_label.text = tr("TIED · PHONE TAKEN")
				_label.modulate = Color(1, 0.6, 0.3)
			elif frisked:
				_label.text = tr("TIED · FRISKED")
				_label.modulate = Color(1, 0.6, 0.3)
			else:
				_label.text = tr("TIED")
				_label.modulate = Color(1, 0.6, 0.3)
		_:
			_label.text = ""
