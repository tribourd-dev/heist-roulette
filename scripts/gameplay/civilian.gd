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
## Temperaments (Phase 6): how a civilian reacts, picked per layout seed so each
## heist's crowd differs but every peer agrees. Unmasked crew can read them while
## casing (crowd_read.gd).
##   calm:    as always: a full meter runs to a guard or a phone.
##   nervous: the meter fills faster, but a full meter makes them scream and
##            cower (guards within SCREAM_RADIUS come to look) instead of reporting.
##   bold:    the meter fills faster and they run to report faster.
##   nosy:    walks over to look at loud noises (NOSY_MIN_RADIUS and up).
## Tells (#276), so a casing crew can read them without the prompt: calm sip
## coffee or just stand; nervous shake their heads, hug themselves and glance
## over their shoulders; bold lean on things and stride; nosy peer at things
## and turn to watch an unmasked crew member nearby. Glances and looks turn the
## body model only (look_yaw), not their facing: what they see is unchanged.
const TEMPERAMENTS: Array[String] = ["calm", "nervous", "bold", "nosy"]
const SCREAM_RADIUS := 9.0
const NOSY_MIN_RADIUS := 5.0  # a walk (3 m) isn't interesting; a sprint (9 m) or a door is
const NOSY_LOOK_TIME := 5.0
## A scream: cowering this long, then back to normal (without an alarm).
const SCREAM_RECOVER := 9.0
const SCREAM_ALARM_TEXT := "A screaming customer alerted a guard!"
const WATCH_RANGE := 4.0
## Temperament tells (#276): what a casing crew can see without the read prompt.
## Each temperament's idle poses (ACTIVITIES) and behaviour (BEHAVIOUR_TELLS)
## are its own; no two share one (tells()).
const BEHAVIOUR_TELLS := {
	"calm": [],
	"nervous": ["glances"],  # looks over a shoulder every few seconds while standing
	"bold": ["brisk_walk"],  # walks BOLD_WALK times as fast between stops
	"nosy": ["watches_crew"],  # turns to watch the nearest unmasked crew member
}
const BOLD_WALK := 1.25
const GLANCE_EVERY := Vector2(2.0, 3.5)  # nervous: seconds between glances
const GLANCE_TIME := 0.7
const GLANCE_ANGLE := 1.1  # radians over the shoulder, either way
const NOSY_WATCH_RANGE := 7.0
const NOSY_WATCH_EVERY := Vector2(3.0, 5.0)  # nosy: seconds between looks
const NOSY_WATCH_TIME := 2.0
const LOOK_LIMIT := 1.6  # radians: the body turns at most this far for a look
const LOOK_EASE := 9.0

var heist: Node
## Points to wander between (the spawn point is home and the first stop).
var wander: Array[Vector3] = []
var color := Color(0.55, 0.45, 0.35)
## What players call them: "Grab the customer".
var role_name := "civilian"
## Staff carry keycards: the keycard cloner can copy theirs (M9).
var staff := false
## Which way they face at home (radians): staff at a post, like the concierge (#383).
var home_yaw := 0.0
## Out cold after a takedown (#184): seconds left (synced through cstate OUT).
var down_left := 0.0
## Weapons: held up at gunpoint (synced; the OUT state with hands up).
var surrendered := false
## Synced (#267): surrendered on the floor ("Everybody on the floor!"), not hands up.
var floored := false
## Host (#383): the crew member they surrendered to (a hold-up or a spoken order),
## 0 for nobody. A guard who finds them reports a hostage situation, not an orphan surrender.
var captor := 0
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
## Knocked flat by something thrown (#335, Bonk): on the floor for a moment.
## Not out cold (no body for guards to find), just down. Synced.
var tumbled := false
var _tumble_left := 0.0  # host
var _flop_t := INF  # every peer: seconds into going down (Bonk.flop_roll)
var _was_down := false  # every peer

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
var _skip_to := -1  # host: path index steer_point moved on to (K11)
var _skip_goal := Vector3.INF
var _skip_point := Vector3.INF  # the point _skip_to named: a repath can renumber them
var _body: MeshInstance3D
var _label: Label3D
var _rng := RandomNumberGenerator.new()
var _noticed: Array[int] = []  # host: crew members this civilian has half-noticed
## Synced (set by the host from the layout seed): one of TEMPERAMENTS.
var temperament := "calm"
## The cartoon body (ToonNpc, #333); the capsule hides when it builds.
var npc_body: ToonNpc
## Synced: what they do while standing about (activity_for), "talk" in a chat.
var activity := ""
## Host: chatting with another civilian (NpcTalk).
var chat_left := 0.0
var _chat_face := Vector3.ZERO
## Idle activities by temperament (ToonNpc poses; "" = just stand). The phone
## isn't one: on a phone always means calling the police.
## Disjoint since #276: a pose names the temperament.
const ACTIVITIES := {
	"calm": ["", "coffee"],
	"nervous": ["no", "arms_folded"],
	"bold": ["lean"],
	"nosy": ["interact"],
}
var _curious_point = null  # host: a noise a nosy civilian is going to look at
var _curious_left := 0.0
var _scream_left := 0.0  # host: cowering after a scream (no alarm), then back to IDLE
var _look_wait := 0.0  # host: seconds to the next glance or look (#276)
var _look_left := 0.0  # host: seconds left of the current one
var _look_yaw := 0.0  # host: the current glance's turn (radians)
var _look_goal := 0.0  # host: where a tell wants look_yaw this frame (0 = straight)
## Synced (#276): the body model's turn from their facing, for the nervous
## glance and the nosy look. Visual only: sight uses the civilian's facing.
var look_yaw := 0.0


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

	npc_body = ToonNpc.for_role("staff" if staff else "civilian", name, color)
	add_child(npc_body)
	_body.visible = not npc_body.is_built()

	net_position = position
	_pick_temperament()
	var sync := NetUtil.add_sync(self, [".:net_position", ".:net_yaw", ".:cstate", ".:witness", ".:surrendered",
		".:frisked", ".:phone_taken", ".:sneaking_call", ".:temperament", ".:activity", ".:floored", ".:look_yaw", ".:tumbled"], NetUtil.MOVE_EVERY)
	net_seen_ms = Time.get_ticks_msec()
	sync.synchronized.connect(func() -> void:
		if is_stale():
			_interp = NetInterp.new()  # back in earshot: no slide from where they were last heard of
		net_seen_ms = Time.get_ticks_msec()
		if not multiplayer.is_server():
			_interp.push(Time.get_ticks_msec() + Network.dev_net_delay_ms, net_position, net_yaw))


# --- Sleep, leaving and relevance (the Grand Bank, #353) ------------------------------------
# Far from every player a calm civilian sleeps: stands where they are and
# thinks about nothing until a player comes near (GBDistricts). One who
# `evacuates` runs for `exit_point` when the alarm goes and is gone once there
# (released); leave() walks them out at closing time the same way. A client
# that stops hearing about them hides them (is_stale).

## A client hides a civilian it has heard nothing about for this long (ms).
const STALE_MS := 1000
## How close to the exit counts as gone.
const EXIT_RANGE := 1.5
## Host: asleep (GBDistricts.step_host).
var sleeping := false
## Every peer: anyone can see them (GBDistricts; false on a headless host).
var drawn := true
## Set by the level: how often a calm civilian thinks (0: every tick).
var think_hz := 0.0
var _think_acc := 0.0
var _step_k := 1.0
## Set by the level: where they leave by (INF: they don't). `evacuates`: they
## run for it in the alarm, instead of cowering.
var exit_point := Vector3.INF
var evacuates := false
## Host: walking out (closing time).
var leaving := false
## Every peer: when their state last arrived (or was made, on the host).
var net_seen_ms := 0
## Set by the level (GBDistricts.filter_syncs): its updates stop when out of a
## peer's relevance, so a long silence means "hide". False elsewhere: a
## network hiccup on the small maps hides nobody.
var relevance_managed := false


## Host: nothing on their mind, so they may sleep. Not on an errand (the Grand
## Bank's lunch bell, GBErrands): asleep, nobody walks, and they'd never get there.
func can_sleep() -> bool:
	return cstate == CState.IDLE and witness <= 0.0 and chat_left <= 0.0 and _curious_point == null \
		and not leaving and not inert and heist != null and not heist.is_alarm() and not _on_errand()


func _on_errand() -> bool:
	var lvl = heist.get("level") if heist != null else null
	var errands = lvl.get("errands") if lvl != null and is_instance_valid(lvl) else null
	return errands != null and errands.on_errand(self)


func set_sleeping(on: bool) -> void:
	sleeping = on and can_sleep()
	if sleeping:
		velocity = Vector3.ZERO
	set_physics_process(not sleeping)  # asleep, no tick at all: GBDistricts wakes them
	_agent.process_mode = Node.PROCESS_MODE_DISABLED if sleeping else Node.PROCESS_MODE_INHERIT


## Host: closing time: walk out by the exit.
func leave() -> void:
	if exit_point != Vector3.INF and cstate in [CState.IDLE, CState.WITNESS]:
		leaving = true
		set_sleeping(false)


## Host: towards the exit at `speed`; there, gone (released).
func _step_leave(delta: float, speed: float) -> void:
	if Vector2(global_position.x - exit_point.x, global_position.z - exit_point.z).length() < EXIT_RANGE:
		leaving = false
		release()
		return
	_move_to(exit_point, speed, delta)


## Every peer: a client that hasn't heard about them lately (out of relevance).
func is_stale() -> bool:
	return relevance_managed and not multiplayer.is_server() and Time.get_ticks_msec() - net_seen_ms > STALE_MS


## Back home, calm, nobody holding them.
func reset() -> void:
	if is_limp() and heist != null and heist.get_limp_bodies() != null:
		heist.get_limp_bodies().wake(self, false)  # back on their feet (#409); home below
	sleeping = false
	set_physics_process(true)
	leaving = false
	position = _home
	rotation = Vector3(0, home_yaw, 0)
	velocity = Vector3.ZERO
	cstate = CState.IDLE
	witness = 0.0
	reporting_on = 0
	down_left = 0.0
	surrendered = false
	floored = false
	captor = 0
	tumbled = false
	_tumble_left = 0.0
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
	_curious_point = null
	_scream_left = 0.0
	activity = ""
	chat_left = 0.0
	_look_wait = 0.0
	_look_left = 0.0
	_look_yaw = 0.0
	_look_goal = 0.0
	look_yaw = 0.0
	_pick_temperament()


## Host: this layout's temperament (on creation, since a new layout builds new
## civilians, and on every reset).
func _pick_temperament() -> void:
	if heist != null and multiplayer.is_server() and not staff:
		temperament = temperament_for(int(heist.get("layout_seed")), name)


## Pure: the temperament of civilian `who` in layout `layout_seed`. Seed 0 (the
## original layout: tests, scripted dev runs) keeps everyone calm, as drill jams do.
static func temperament_for(layout_seed: int, who: String) -> String:
	if layout_seed == 0:
		return "calm"
	return TEMPERAMENTS[absi(hash("%s:%d" % [who, layout_seed])) % TEMPERAMENTS.size()]


## Running to report: bold people are quicker.
func run_speed() -> float:
	return RUN_SPEED * (1.3 if temperament == "bold" else 1.0)


## Pure: how much faster (< 1) or slower the witness meter fills.
static func witness_factor(t: String) -> float:
	match t:
		"nervous":
			return 0.6
		"bold":
			return 0.75
	return 1.0


## Host, from heist.make_noise: a nosy civilian goes to have a look. Like the
## guards, `through_walls` false means a wall in between muffles it.
func hear(point: Vector3, radius: float, through_walls := true) -> void:
	if temperament != "nosy" or radius < NOSY_MIN_RADIUS or cstate != CState.IDLE:
		return
	if not Storey.hears(point, global_position, radius):
		return
	if not through_walls and is_inside_tree():
		var q := PhysicsRayQueryParameters3D.create(point + Vector3(0, 1.0, 0), global_position + Vector3(0, 1.0, 0), DoorSwing.SIGHT_MASK)
		if not get_world_3d().direct_space_state.intersect_ray(q).is_empty():
			return
	_curious_point = point
	_curious_left = NOSY_LOOK_TIME


## Host: a bang right by them (a popped balloon, bank nights): anyone idle
## turns and goes to look for `seconds`, whatever their temperament.
func startle(point: Vector3, seconds: float) -> void:
	if cstate != CState.IDLE or is_restrained() or inert:
		return
	_curious_point = point
	_curious_left = seconds


## A new route to wander (bank nights: the party's guests, the fire drill's
## crowd and back), starting at its first point. `move_in`: they live there
## now (their home, where Play again puts them). Host for the walking; every
## peer when a level is built with it.
func send_to(route: Array[Vector3], move_in := false) -> void:
	if route.is_empty():
		return
	wander = route
	_wp = 0
	_pause = 0.0
	if move_in:
		position = route[0]
		net_position = position
		_home = position


## Host: a nervous civilian's full meter: a scream. A guard who can see them
## raises the alarm at once; otherwise guards in earshot come to look, and the
## civilian cowers for SCREAM_RECOVER before calming down.
func _scream() -> void:
	cstate = CState.PANIC
	witness = 0.0
	velocity = Vector3.ZERO
	_scream_left = SCREAM_RECOVER
	heist.heist_event.emit("civilian_screamed", {"civilian": str(name)})
	for g in heist.get_guards():
		if is_instance_valid(g) and not g.is_down() \
				and g.global_position.distance_to(global_position) <= SCREAM_RADIUS \
				and g.sees(global_position + Vector3(0, 1.2, 0)):
			heist.raise_alarm(SCREAM_ALARM_TEXT)
			return
	heist.make_noise(global_position, SCREAM_RADIUS)


# --- Hostage hooks (#55) -------------------------------------------------------------

## Seconds to fill the meter: WITNESS_TIME on Normal, per the tier otherwise,
## and quicker for nervous and bold people.
func witness_time() -> float:
	return float(Difficulty.value(Difficulty.of(heist), "witness")) * witness_factor(temperament)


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
	if tied and is_limp() and heist != null and heist.get_limp_bodies() != null:
		heist.get_limp_bodies().wake(self, false)  # tied right where the body lay (#409)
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
		Storey.settle(self, delta)  # dragged over an edge: down to the floor
	else:
		global_position += step


## Every peer: the LimpBody standing in for them while they're limp (#409), or null.
var limp_body: Node3D = null


## Lying limp (#409): out cold or tumbling; LimpBodies keeps them where the body lies.
func is_limp() -> bool:
	return limp_body != null and is_instance_valid(limp_body)


## Host (LimpBodies): they get up at `point`.
func wake_at(point: Vector3) -> void:
	global_position = point
	velocity = Vector3.ZERO


func _go_limp(push: Vector3, seconds := -1.0) -> void:
	var lb = heist.get_limp_bodies() if heist != null and heist.has_method("get_limp_bodies") else null
	if lb != null:
		lb.go_limp(self, push, seconds)


## Host (KnockDownWatch, #416): up again after a knock-down: rattled, they run
## for help (or panic in the alarm), as after being let go.
func wake_from_knock_down(_from: Vector3) -> void:
	if cstate in [CState.IDLE, CState.WITNESS, CState.CALL] and not inert:
		_let_go()


## Host: knocked out for `seconds`, limp (#409), pushed by `push` (a velocity).
## Out cold, they can't witness or report.
func knock_out(seconds: float, push := Vector3.ZERO) -> void:
	_knock(seconds)
	_go_limp(push)


func _knock(seconds: float) -> void:
	_on_mobile = false
	sneaking_call = false
	cstate = CState.OUT
	down_left = seconds
	surrendered = false
	floored = false
	captor = 0
	witness = 0.0
	velocity = Vector3.ZERO


## Host: held up at gunpoint for `seconds` (Weapons). Tie them to keep them.
func surrender(seconds: float) -> void:
	_knock(seconds)  # hands up: not limp
	surrendered = true


## Host: something thrown knocked them over (#335): flat on the floor for
## `seconds`, then up again, carrying on as they were. Limp meanwhile (#409).
func tumble(seconds: float, push := Vector3.ZERO) -> void:
	if cstate == CState.RELEASED or is_out() or is_restrained() or inert:
		return
	_tumble_left = maxf(_tumble_left, seconds)
	tumbled = true
	velocity = Vector3.ZERO
	end_chat()
	_go_limp(push, seconds)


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
## The training mannequin only when Field training gave it a phone (#280).
func can_frisk() -> bool:
	return not frisked and (not inert or has_phone) and (is_restrained() or is_out())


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
	var agent_mode := Node.PROCESS_MODE_DISABLED if sleeping else Node.PROCESS_MODE_INHERIT
	if _agent.process_mode != agent_mode:
		_agent.process_mode = agent_mode  # asleep, the navigation agent rests too
	if sleeping:
		if can_sleep():
			return  # nobody near: nothing to see or do (#353)
		sleeping = false
	# Before the alarm, a free civilian thinks think_hz times a second (the
	# Grand Bank's crowd); each step covers the time since the last.
	_step_k = 1.0
	if think_hz > 0.0 and not drawn and not heist.is_alarm() and cstate == CState.IDLE and witness <= 0.0 and _curious_point == null:
		_think_acc += delta
		if _think_acc < 1.0 / think_hz:
			return
		_step_k = _think_acc / maxf(get_physics_process_delta_time(), 0.0001)
		delta = _think_acc
		_think_acc = 0.0
	var seen := _seen_acting_player()
	_body_seen = seen == 0 and _sees_body()
	_think(delta, seen)


## One host tick, given who (if anyone) they can see acting right now.
func _think(delta: float, seen: int) -> void:
	_ease_look(delta)  # last frame's tell goal (#276)
	if cstate == CState.RELEASED:
		return
	if chat_left > 0.0 and cstate != CState.IDLE:
		end_chat()  # held up, tied, witnessing, running…: the chat's over
	if cstate == CState.OUT:
		down_left = maxf(0.0, down_left - delta)
		if down_left <= 0.0:
			surrendered = false
			floored = false
			captor = 0
			_let_go()  # comes round: runs for help (or panics in the alarm)
		return
	if is_limp():
		# Lying limp (#409): the tumble's clock runs; LimpBodies has the body.
		_tumble_left = maxf(0.0, _tumble_left - delta)
		tumbled = _tumble_left > 0.0
		velocity = Vector3.ZERO
		return
	if heist.level != null and global_position.y < heist.level.lowest_floor() - 10.0:
		position = _home  # fell off the map (storeys)
	if _tumble_left > 0.0 or tumbled:
		_tumble_left = maxf(0.0, _tumble_left - delta)  # flat on the floor (#335)
		tumbled = _tumble_left > 0.0 and not is_restrained()
		velocity = Vector3.ZERO
		Storey.settle(self, delta)
		if tumbled:
			return
		_tumble_left = 0.0
	if is_restrained() or inert:
		velocity = Vector3.ZERO
		Storey.settle(self, delta)
		if cstate == CState.TIED and not inert:
			_step_sneak_call(delta)
		return
	if heist.is_alarm() and evacuates and exit_point != Vector3.INF:
		cstate = CState.RUN  # out to the street, then gone (the Grand Bank, #353)
		witness = 0.0
		_step_leave(delta, RUN_SPEED)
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
				var cool: float = Perks.COOL_HEAD if Perks.has(heist.get_player(seen), "perk_cool_head") else 1.0
				witness = minf(1.0, witness + delta / (witness_time() * cool))
				if witness >= 0.5 and not seen in _noticed:  # once per crew member per heist
					_noticed.append(seen)
					heist.heist_event.emit("witnessed", {"civilian": str(name), "on": seen})
				_face(heist.get_player(seen).global_position, delta)
				if witness >= 1.0:
					_meter_full()
				return
			if _body_seen:  # someone out cold or tied up (#185)
				cstate = CState.WITNESS
				witness = minf(1.0, witness + delta / witness_time())
				if witness >= 1.0:
					_meter_full()
				return
			if cstate == CState.WITNESS:
				witness = maxf(0.0, witness - delta * DRAIN_RATE)
				if witness <= 0.0:
					cstate = CState.IDLE
				return
			if chat_left > 0.0:
				chat_left -= delta
				activity = "talk" if chat_left > 0.0 else ""
				velocity = Vector3.ZERO
				_face(_chat_face, delta)
				return
			if _curious_point != null:
				activity = ""
				_step_curious(delta)
				return
			if leaving:
				activity = ""
				_step_leave(delta, walk_speed_for(temperament))  # closing time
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
			if _scream_left > 0.0:  # cowering after a scream; the alarm case returned above
				_scream_left -= delta
				if _scream_left <= 0.0:
					cstate = CState.IDLE


## Every tell of temperament `temper` (#276): its idle poses ("pose:<name>",
## "pose:stand" for just standing) and its behaviour tells. Pure.
static func tells(temper: String) -> Array[String]:
	var out: Array[String] = []
	for a: String in ACTIVITIES.get(temper, []):
		out.append("pose:" + (a if a != "" else "stand"))
	for b: String in BEHAVIOUR_TELLS.get(temper, []):
		out.append(b)
	return out


## Walking speed between stops: bold people stride (#276). Pure.
static func walk_speed_for(temper: String) -> float:
	return WALK_SPEED * (BOLD_WALK if temper == "bold" else 1.0)


## Host, standing about: a nervous glance over the shoulder, or a nosy look at
## the nearest unmasked crew member in sight (#276). Cosmetic: it turns the
## body model (look_yaw, synced), never the civilian's facing, so what they
## see (the witness cone) is unchanged by a tell.
func _idle_look(delta: float) -> void:
	if not temperament in ["nervous", "nosy"]:
		return
	if _look_left > 0.0:
		_look_left -= delta
		if temperament == "nosy":
			var who := _nosy_target()
			if who == null:
				_look_left = 0.0
				return
			_look_goal = clampf(_yaw_to(who.global_position), -LOOK_LIMIT, LOOK_LIMIT)
		else:
			_look_goal = _look_yaw
		return
	_look_wait -= delta
	if _look_wait > 0.0:
		return
	if temperament == "nervous":
		_look_wait = _rng.randf_range(GLANCE_EVERY.x, GLANCE_EVERY.y)
		_look_left = GLANCE_TIME
		_look_yaw = GLANCE_ANGLE if _rng.randf() < 0.5 else -GLANCE_ANGLE
	else:
		_look_wait = _rng.randf_range(NOSY_WATCH_EVERY.x, NOSY_WATCH_EVERY.y)
		_look_left = NOSY_WATCH_TIME if _nosy_target() != null else 0.0


## Host: ease look_yaw toward this frame's goal (0 unless a tell set one), so
## a look ends by turning back, and any other state turns it back too.
func _ease_look(delta: float) -> void:
	var goal := _look_goal
	_look_goal = 0.0
	if goal == 0.0 and _look_left > 0.0 and not (cstate == CState.IDLE and _pause > 0.0):
		_look_left = 0.0  # left standing about mid-look (walking, a chat, a witness…): drop it
	look_yaw = lerp_angle(look_yaw, goal, 1.0 - exp(-LOOK_EASE * delta))
	if absf(look_yaw) < 0.001:
		look_yaw = 0.0


## The yaw from our facing to `point` (radians, + = to our left).
func _yaw_to(point: Vector3) -> float:
	var d := point - global_position
	return angle_difference(rotation.y, atan2(-d.x, -d.z))


## The nearest unmasked crew member within NOSY_WATCH_RANGE, on our floor and in
## plain sight, or null. Masked crew don't draw a look (that's the witness
## meter's business).
func _nosy_target() -> Node3D:
	if heist == null or not heist.has_method("get_visible_players"):
		return null
	var best: Node3D = null
	var best_d := NOSY_WATCH_RANGE
	var eye := global_position + Vector3(0, 1.6, 0)
	for p: Node3D in heist.get_visible_players():
		if not heist.is_unmasked(p.name.to_int()) or absf(p.global_position.y - global_position.y) > 1.5:
			continue
		var d := _flat_dist(p.global_position)
		if d >= best_d:
			continue
		var q := PhysicsRayQueryParameters3D.create(eye, p.global_position + Vector3(0, 1.2, 0), DoorSwing.SIGHT_MASK)
		if get_world_3d().direct_space_state.intersect_ray(q).is_empty():
			best = p
			best_d = d
	return best


## A standing-about activity for `temperament`, from a 0..1 roll. Pure.
static func activity_for(temper: String, roll: float) -> String:
	var options: Array = ACTIVITIES.get(temper, ACTIVITIES.calm)
	return options[mini(int(roll * options.size()), options.size() - 1)]


## The body's pose for these synced states ("" = walk/run/idle by speed). Pure.
static func pose_for(state: int, is_surrendered: bool, what: String, calling: bool) -> String:
	match state:
		CState.IDLE:
			return what
		CState.WITNESS:
			return "shocked"
		CState.PANIC:
			return "cower"
		CState.HELD:
			return "hands_up"
		CState.TIED:
			return "phone" if calling else "tied"
		CState.OUT:
			return "hands_up" if is_surrendered else "out"
		CState.CALL:
			return "phone"
	return ""  # RUN: sprint by speed


## Host: free to stop for a chat (calm, standing about, nothing on their mind).
func can_chat() -> bool:
	return cstate == CState.IDLE and not inert and not sleeping and _pause > 0.0 and _curious_point == null 		and chat_left <= 0.0 and heist != null and not heist.is_alarm()


## Host: chat for `seconds`, facing `face` (the other person).
func start_chat(face: Vector3, seconds: float) -> void:
	_chat_face = face
	chat_left = seconds  # stays put meanwhile (the chat step runs before wandering)
	activity = "talk"


func end_chat() -> void:
	chat_left = 0.0
	if activity == "talk":
		activity = ""


## A full witness meter: report it, or (nervous) scream.
func _meter_full() -> void:
	if temperament == "nervous":
		_scream()
	else:
		cstate = CState.RUN


## Nosy: walk over to the noise, look around, then carry on.
func _step_curious(delta: float) -> void:
	var p: Vector3 = _curious_point
	if Vector2(global_position.x - p.x, global_position.z - p.z).length() > 1.5:
		_move_to(p, WALK_SPEED, delta)
		_curious_left -= delta * 0.25  # don't walk forever towards somewhere unreachable
	else:
		velocity = Vector3.ZERO
		rotation.y += delta * 0.9
		_curious_left -= delta
	if _curious_left <= 0.0:
		_curious_point = null


func _wander(delta: float) -> void:
	if wander.is_empty():
		return
	if _pause > 0.0:
		_pause -= delta
		_idle_look(delta)
		return
	var goal: Vector3 = wander[_wp]
	if Vector2(global_position.x - goal.x, global_position.z - goal.z).length() < 0.5:
		_wp = (_wp + 1) % wander.size()
		_pause = _rng.randf_range(PAUSE_MIN, PAUSE_MAX)
		activity = activity_for(temperament, _rng.randf())
		return
	activity = ""
	_move_to(goal, walk_speed_for(temperament), delta)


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
		if Storey.near(global_position, phone.global_position, PHONE_RANGE):
			cstate = CState.CALL
			call_left = phone.CALL_TIME
			velocity = Vector3.ZERO
			return
		_move_to(phone.global_position, run_speed(), delta)
		return
	if guard == null and any_guards:
		cstate = CState.PANIC  # nobody left to tell
		return
	if guard == null or Vector2(global_position.x - guard.global_position.x,
			global_position.z - guard.global_position.z).length() <= REPORT_RANGE \
				and Storey.same(global_position, guard.global_position):
		heist.heist_event.emit("civilian_reported", {"civilian": str(name), "on": reporting_on})
		heist.raise_alarm(ALARM_TEXT, reporting_on)
		cstate = CState.PANIC
		return
	_move_to(guard.global_position, run_speed(), delta)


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
	if not goal.is_finite():
		velocity = Vector3.ZERO  # never walk at INF/NaN (a missing aim point, #383 playtest 6)
		return
	_agent.target_position = goal
	# Once we've stepped past a point, keep heading for the one after it until
	# the agent catches up (else at the 0.1 m edge we'd flip back and forth).
	var agent_next := _agent.get_next_path_position()  # also (re)computes the path
	var path := _agent.get_current_navigation_path()
	var idx := maxi(_agent.get_current_navigation_path_index(), resume_index(path, _skip_to, _skip_point) if _skip_goal == goal else -1)
	var next := steer_point(global_position, path[idx] if idx < path.size() else agent_next, path, idx)
	for i in range(idx, path.size()):
		if path[i] == next:
			_skip_to = i
			_skip_point = path[i]
			_skip_goal = goal
			break
	var dir := next - global_position
	dir.y = 0.0
	if dir.length() < 0.05:  # navmesh not ready yet: head straight there
		dir = goal - global_position
		dir.y = 0.0
	dir = dir.normalized()
	var fall := 0.0 if is_on_floor() else velocity.y - 20.0 * delta  # storeys: off an edge, they fall
	velocity = dir * speed
	velocity.y = fall
	if is_inside_tree():
		velocity *= _step_k  # a step covering several ticks (think_hz)
		move_and_slide()
		velocity /= _step_k
	if dir.length_squared() > 0.01:
		_face(global_position + dir, delta)



## The index we'd skipped on to, only if it still names the same point: the
## agent repaths as we move, and a new path numbers its points differently (a
## stale index jittered a guard in a doorway, found building the big bank, #259).
static func resume_index(path: PackedVector3Array, skip_to: int, skip_point: Vector3) -> int:
	if skip_to >= 0 and skip_to < path.size() and path[skip_to].is_equal_approx(skip_point):
		return skip_to
	return -1


## Pure: where to steer, from the agent's next path point. The agent only moves
## past a point once within path_desired_distance in 3D, and path points sit
## about 0.5 m above our feet, so standing on one it can still report it as
## "next" (K11). Then steer for the point after it instead of straight at the
## goal, which walks into walls. `index` is the current path index.
static func steer_point(pos: Vector3, next: Vector3, path: PackedVector3Array, index: int) -> Vector3:
	if Vector2(next.x - pos.x, next.z - pos.z).length() >= 0.1:
		return next
	for i in range(index + 1, path.size()):
		var p := path[i]
		if Vector2(p.x - pos.x, p.z - pos.z).length() >= 0.1:
			return p
	return next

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
	if to.length() > VIEW_RANGE or rad_to_deg(forward.angle_to(Vector3(to.x, 0, to.z))) > VIEW_HALF_ANGLE \
			or not Storey.in_vertical_view(eye, point):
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
		if not Storey.in_vertical_view(eye, target):
			continue  # straight up or down an atrium
		if heist.smoke_blocks(eye, target):
			continue
		if space.intersect_ray(PhysicsRayQueryParameters3D.create(eye, target, DoorSwing.SIGHT_MASK)).is_empty():
			return id
	return 0


# --- Every peer: visuals ---------------------------------------------------------------

func _process(delta: float) -> void:
	if multiplayer.is_server():
		net_position = position
		net_yaw = rotation.y
		net_seen_ms = Time.get_ticks_msec()
	else:
		var s := _interp.sample(Time.get_ticks_msec())
		if not s.is_empty():
			position = s.pos
			rotation.y = s.yaw
	visible = cstate != CState.RELEASED and not is_stale()
	collision_layer = 0 if cstate == CState.RELEASED else 2
	_label.visible = drawn
	if not drawn:
		return  # nobody can see them (GBDistricts, a headless host): no pose, no tell
	LabelFit.fit(_label)  # capped on screen up close (#343)
	# Going down (out cold or tumbling, #335): a short sideways flop first.
	var down := tumbled or (cstate == CState.OUT and not surrendered)
	if down and not _was_down:
		_flop_t = 0.0
	_was_down = down
	_flop_t += delta
	var flopping := down and _flop_t < Bonk.FLOP_TIME
	var cower := not flopping and (cstate == CState.PANIC or cstate == CState.TIED or cstate == CState.OUT or tumbled)
	if npc_body != null:
		npc_body.rotation.y = look_yaw  # a tell's look (#276): the body only
		npc_body.rotation.z = Bonk.flop_roll(_flop_t) if down else 0.0
		if flopping:
			npc_body.set_pose("shocked")
		elif tumbled or is_limp():
			npc_body.set_pose("out")  # flat, seeing stars (a tumble, a knock-down: #416)
		else:
			npc_body.set_pose("cower" if floored and cstate == CState.OUT else pose_for(cstate, surrendered, activity, sneaking_call))
	_body.rotation.z = Bonk.flop_roll(_flop_t) if down else 0.0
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
			_label.text = (tr("ON THE FLOOR") if floored else tr("HANDS UP")) if surrendered else "Zzz"  # i18n-ignore (a sound, not a word)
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
	if tumbled:
		_label.text = "@#$%!"  # knocked flat (#335)
		_label.modulate = Color(1, 0.9, 0.3)
