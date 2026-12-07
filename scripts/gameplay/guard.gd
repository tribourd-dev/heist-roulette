extends CharacterBody3D
## A security guard. Simulated only on the host; everyone else sees the synced
## position, facing, suspicion and alert state.
##
## Calm: walks its patrol route. If it sees a player, it stops, stares and
##   builds suspicion ("?"), faster when they're close. Full suspicion = alarm.
## Lost sight (#224): walks to where it last saw them and searches for
##   SEARCH_TIME seconds before going back to its route. Halfway to the alarm
##   (CALL_AT), it calls guards within CALL_RADIUS over to look too.
## Alarm: chases the nearest free player it can see at a jog (CHASE_SPEED);
##   seeing nobody, heads for the nearest at HUNT_SPEED, but only after a
##   moment to react (alarm_delay(), longer the further he is: K5, #874), so the
##   guards arrive one after another. Reaching someone, he
##   lunges and grabs them (GuardCatch): GRABBING, he stands and cuffs them over
##   a few seconds while they wriggle and the crew can rescue them; wriggled
##   free or bonked, he's dizzy for a moment (pinwheeling, `dizzy`). With nobody
##   left to chase, he piles on a teammate's grab (faster cuffs).
## Anything thrown that hits him (Bonk, #335) staggers him: a step back and a
##   second of seeing stars, not a takedown. Out cold, he flops sideways first.
## Assault (#226): police officers are guards with `police` set (built by
##   Police): alerted from the start, no patrol. During the assault every guard
##   chases only players it can see (_can_track: walls, smoke and open-door
##   panels block it); one it loses, it hunts where it last saw them; with
##   nobody known it goes to the latest sighting any of them had (Police), or
##   sweeps between the police entries, never camping the van.
## On a rail (the tutorial's cardboard guard, #152): spots and shows its tells
##   like a real guard, but its "?" fills at a steady RAIL_RATE (about 4 s, near
##   or far), so a learner has time to react; never leaves its rail (doesn't
##   chase or check out noises) and never catches anyone.

const NetUtil := preload("res://scripts/net_util.gd")

const WALK_SPEED := 2.2
## Chase speeds (loud balance, docs/DECISIONS.md 2026-11-30): with someone in
## sight a guard or officer jogs at CHASE_SPEED, faster than a walk (4.5) and a
## loot carrier (3.4) but well under a sprint (7.0). With nobody in sight (a
## corner, a wall, smoke, past TRACK_RANGE) he drops to HUNT_SPEED, under a
## walk: before the assault he still heads for the nearest player, during it he
## hunts where he lost them. Patrols and searches are unchanged.
const CHASE_SPEED := 5.4
## How long a guard paths to the nearest reachable point of an unreachable goal (s), and how far the goal may move meanwhile (m).
const UNREACHABLE_HOLD := 1.0
const UNREACHABLE_NEAR := 1.0
const HUNT_SPEED := 4.0
## An easier bank (K5, #874): when the alarm goes off, a guard who can't see
## anyone waits ALARM_DELAY_BASE + ALARM_DELAY_PER_M s a metre from the nearest
## player (at most ALARM_DELAY_MAX) before he heads for the crew, so the guards
## arrive one after another instead of all within about 3 s. One who sees
## someone chases at once. Scaled by the tier's "alarm_delay" (none on Hard).
const ALARM_DELAY_BASE := 0.5
const ALARM_DELAY_PER_M := 0.2
const ALARM_DELAY_MAX := 5.0
## Seconds between a chasing guard's checks of whom he can see (pre-assault).
const SIGHT_RECHECK := 0.15
const VIEW_RANGE := 11.0
## A crouched player is seen from only this share of VIEW_RANGE (audit P1).
const CROUCH_VIEW := 0.6
## A new noise this close to the one he is checking doesn't re-aim him.
const REAIM_DISTANCE := 2.0
const VIEW_HALF_ANGLE := 40.0
const CATCH_RANGE := 1.2
## NPCs fall off ledges (multi-storey maps): m/s².
const FALL_GRAVITY := 20.0
## A rail guard's suspicion per second while it sees you (full = alarm).
const RAIL_RATE := 0.25

var heist  # heist.gd, set by the level builder
## How far he sees, as a fraction of VIEW_RANGE (bank nights: by torch in a
## power cut). Set on every peer from synced state; his flashlight shows it.
var view_scale := 1.0
var waypoints: Array[Vector3] = []
## Training (#152): a cardboard guard on a rail. Set by the level builder.
var on_rail := false
## A police officer in the assault (#226). Set by Police before it's added.
var police := false
## How far an officer or chasing guard keeps track of someone in the assault.
const TRACK_RANGE := 18.0
var _hunt_point = null  # Vector3 or null: the last place it saw someone (assault)
## Host, the alarm before the assault (_chase): the nearest player he can see
## (null = nobody), rechecked when _sight_left runs out.
var _sight_target: Node3D = null
var _sight_left := 0.0
var _hunt_left := 0.0
var _hunt_walk := 0.0
var _sweep_i := 0  # which police entry it's sweeping towards

# Synced
var suspicion := 0.0
## Playtest 2026-11-29: spotting used to be instant (0.4 s up close) and so was
## the alarm. Now the meter fills over NOTICE_CLOSE / NOTICE_FAR, then the guard
## WARNS ("Hey! Stop right there!"): the alarm only goes off if he keeps you in
## sight for CONFIRM_TIME more. Break line of sight and he searches instead.
## Synced: 0..1 of the warning.
var warning := 0.0
## Suspicion per second (× difficulty) within / beyond 4 m: ~1.1 s / ~2.2 s on Normal.
const NOTICE_CLOSE := 0.9
const NOTICE_FAR := 0.45
## Seconds he must keep you in sight after warning before he raises the alarm
## (÷ difficulty), and how fast the warning fades once you're out of sight.
const CONFIRM_TIME := 3.0
const CONFIRM_DECAY := 0.5
## The warning holds (doesn't fade) while suspicion is still this high: peeking
## in and out of view doesn't beat it. And he shouts once until he calms below it.
const WARN_HOLD := 0.5
## Host: he has shouted for this sighting (cleared once suspicion < WARN_HOLD).
var _warned := false
## Host: seconds he's been looking at a body (he notices it after BODY_TIME, its own clock).
var _body_t := 0.0
## Seconds of looking at someone out cold or tied before he notices (÷ difficulty).
## Then, like a sighting, he warns ("!?") and walks over: the alarm only goes off
## once his body warning fills (CONFIRM_TIME ÷ difficulty) with the body in view.
const BODY_TIME := 0.6
## Host: 0..1, the warning about a body. Its own clock, so a recent warning about
## a player doesn't make a body an instant alarm; shown through `warning`.
var _body_warn := 0.0
## Host: he has shouted about this body (cleared once he calms below WARN_HOLD).
var _body_warned := false
## Host: where he last saw a body (Vector3 or null): dragged out of sight, he searches there.
var _body_seen_at = null
## How close he walks to a body before stopping to stare at it.
const BODY_APPROACH := 1.8
## Seconds a warned guard keeps heading for a body he lost sight of (rounding a
## counter on the way) before his warning starts to fade and he searches.
const BODY_GRACE := 1.0
var _body_lost_t := 0.0
## Host: 0..1, how suspicious the body has made him (the "?" while he notices it).
var _body_sus := 0.0
## Host: while a body has him on edge, `suspicion` and `warning` (synced, what
## everyone sees) show the larger of the body's and the crew sighting's; the
## crew sighting keeps its own values here, so a body never gives it a head start.
var _body_shown := false
var _own_sus := 0.0
var _own_warn := 0.0
var alerted := false
## Host -> clients: where the guard is. Clients render through NetInterp (#60).
var net_position := Vector3.ZERO
var net_yaw := 0.0
var _interp := NetInterp.new()

var _wp := 0
var _home := Vector3.ZERO
var _agent: NavigationAgent3D
var _skip_to := -1  # host: path index steer_point moved on to (K11)
var _skip_goal := Vector3.INF
var _skip_point := Vector3.INF  # the point _skip_to named: a repath can renumber them
## Host: a goal the navmesh can't reach (a player on a roof ledge with no way
## up) and the nearest point it can, held for UNREACHABLE_HOLD s: the agent
## paths to that instead, so it doesn't ask the engine for an unreachable path
## every frame (each one logs an error; gb-grand's full test: 500+ in a minute,
## frames crawled).
var _unreachable_goal := Vector3.INF
var _reachable_proxy := Vector3.INF
var _unreachable_until := 0.0
var _label: Label3D
var _light: SpotLight3D


## Takedowns (#184): seconds left out cold (0 = awake), and tied up for good.
## Synced. An out or tied guard doesn't patrol, spot or chase.
var down_left := 0.0
var tied := false
const WAKE_ALARM_TEXT := "A guard came round and called it in!"
const UNTIED_ALARM_TEXT := "An untied guard raised the alarm!"
## Bodies (#185): what the alarm says, by what he found.
const BODY_OUT_COLD_ALARM_TEXT := "A guard found someone napping on the floor and called it in!"
const BODY_TIED_ALARM_TEXT := "A guard found someone tied up like a parcel and called it in!"
## Someone held up at gunpoint (#267) is out of the game too, but not out cold.
const BODY_HANDS_UP_ALARM_TEXT := "A guard found someone surrendering to nobody in particular and called it in!"
## The same, when someone from the crew made them surrender (a hold-up or a spoken order, #383).
const BODY_HOSTAGE_ALARM_TEXT := "A guard found the crew's hostages and called it in!"
const HELD_UP_ALARM_TEXT := "A guard you held up raised the alarm!"
## Weapons: held up at gunpoint (hands up, out of the game like out cold). Synced.
var surrendered := false
## Synced: dazed after being shaken off or bonked (GuardCatch): spins, does nothing.
var dizzy := false
var _dizzy_left := 0.0  # host
## Every knock-out during the alarm lasts at most this long (a rescue takedown
## or hold-up on a busy guard; the taser's chase time is the same).
const ALARM_OUT_MAX := 10.0
## A grabbing guard lunges to this far from who he grabbed.
const GRAB_LUNGE := 0.6
## How close a guard piling on stands to a nabbed player.
const PILE_STAND := 1.0
var _spin := 0.0  # every peer: the dizzy pinwheel
var _flop_t := INF  # every peer: seconds into going out cold (Bonk.flop_roll, #335)
var _was_down := false  # every peer
## Host: seconds left taking cover from a warning shot (chasing guards stop).
var cover_left := 0.0
## Host: seconds left reacting to the alarm before he hunts (alarm_delay()).
var alarm_wait := 0.0
## Host: this alarm's wait has been set (cleared when the alarm ends).
var _alarm_heard := false

var _visuals: Array[Node3D] = []
## The cartoon body (ToonNpc, #333); the capsule meshes hide when it builds.
var npc_body: ToonNpc

# Chatting with another guard (NpcTalk): stops, faces them, and notices less.
## Host: seconds of chat left. `chatting` is synced for the body's pose.
var chat_left := 0.0
var chatting := false
var _chat_face := Vector3.ZERO
## A chatting guard's suspicion grows this much slower ("distracted").
const CHAT_FOCUS := 0.5
## Suspicion that breaks off a chat.
const CHAT_BREAK := 0.25


func _ready() -> void:
	add_to_group("quality_listeners")  # graphics quality (Phase 9): flashlight shadows
	# "guards" (8), plus 2 so the player's interact ray can aim at them (takedowns).
	# Players only collide with the world, so this doesn't make guards solid to them.
	collision_layer = 8 | 2
	set_meta("interact_id", "guard:" + name)
	collision_mask = 1   # world only: guards walk through players
	_home = position

	var shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.4
	capsule.height = 1.8
	shape.shape = capsule
	shape.position.y = 0.9
	add_child(shape)

	var body := MeshInstance3D.new()
	var body_mesh := CapsuleMesh.new()
	body_mesh.radius = 0.4
	body_mesh.height = 1.8
	body_mesh.material = _mat(Color(0.04, 0.04, 0.05) if police else Color(0.12, 0.16, 0.32))
	body.mesh = body_mesh
	body.position.y = 0.9
	add_child(body)
	_visuals.append(body)

	var cap := MeshInstance3D.new()
	var cap_mesh := BoxMesh.new()
	cap_mesh.size = Vector3(0.55, 0.12, 0.7)
	cap_mesh.material = _mat(Color(0.05, 0.05, 0.1))
	cap.mesh = cap_mesh
	cap.position = Vector3(0, 1.82, -0.08)
	add_child(cap)
	_visuals.append(cap)

	# Flashlight = their vision cone, so players can read where guards are looking.
	_light = SpotLight3D.new()
	_light.position = Vector3(0, 1.6, -0.3)
	_light.rotation.x = deg_to_rad(-12)
	_light.spot_angle = VIEW_HALF_ANGLE
	_light.spot_range = VIEW_RANGE
	_light.light_energy = 3.0
	_light.shadow_enabled = true
	add_child(_light)

	if police:
		alerted = true  # storming in: no suspicion meter, no patrol
		# Officers read apart from guards: black, a hi-vis band, a POLICE tag (#226).
		var band := MeshInstance3D.new()
		var band_mesh := CylinderMesh.new()
		band_mesh.top_radius = 0.42
		band_mesh.bottom_radius = 0.42
		band_mesh.height = 0.16
		band_mesh.material = _mat(Color(0.95, 0.85, 0.1))
		band.mesh = band_mesh
		band.position.y = 1.15
		add_child(band)

	_label = Label3D.new()
	_label.position.y = 2.4
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.font_size = 128
	_label.outline_size = 24
	_label.no_depth_test = true
	add_child(_label)

	_agent = NavigationAgent3D.new()
	_agent.path_desired_distance = 0.5
	_agent.target_desired_distance = 0.5
	_agent.radius = 0.45
	add_child(_agent)

	npc_body = ToonNpc.for_role("police" if police else "guard", name)
	add_child(npc_body)
	if npc_body.is_built():
		for c in get_children():
			if c is MeshInstance3D:
				c.visible = false  # the capsule, cap and police band

	net_position = position
	var sync := NetUtil.add_sync(self, [".:net_position", ".:net_yaw", ".:suspicion", ".:alerted", ".:down_left", ".:tied", ".:surrendered", ".:searching", ".:chatting", ".:warning", ".:dizzy", ".:curious", ".:off_duty", ".:key_taken"], NetUtil.MOVE_EVERY)
	# Guards exist before anyone connects, so decide host/client per update, not here.
	net_seen_ms = Time.get_ticks_msec()
	sync.synchronized.connect(func() -> void:
		if is_stale():
			_interp = NetInterp.new()  # back in earshot: no slide from where it was last heard of (QA)
		net_seen_ms = Time.get_ticks_msec()
		if not multiplayer.is_server():
			_interp.push(Time.get_ticks_msec() + Network.dev_net_delay_ms, net_position, net_yaw))


# --- Sleep, duty and relevance (the Grand Bank, #353) --------------------------------------
# A guard far from every player sleeps on his rail (GBDistricts decides): he
# walks his patrol's navmesh path 4 times a second, with no navigation agent and
# no sight checks, and wakes the moment a player comes into the next district,
# a noise reaches him or anything at all is on his mind. Off duty (crew-size
# scaling, a night guard before closing time), he's out of the game: parked
# under the map, hidden, skipped by every rule (is_out). A client that stops
# hearing about him (network relevance) hides him instead of showing a frozen
# guard (is_stale): what the HUD shows is only ever what he knows now.

## Every peer: anyone can see him (GBDistricts clears it for a district out of
## sight, and on a headless host); not drawn, his pose and tells aren't updated.
var drawn := true
## Set by the level: how often a calm guard thinks (0: every tick).
var think_hz := 0.0
var _think_acc := 0.0
var _step_k := 1.0
## Seconds between a sleeping guard's steps along his rail.
const SLEEP_TICK := 0.25
## A client hides a guard it has heard nothing about for this long (ms).
const STALE_MS := 1000
## Host: asleep on his rail (GBDistricts.step_host).
var sleeping := false
## Synced: the key he carries (meta "carries") has been frisked off him (the Grand Bank).
var key_taken := false
## Synced: off duty (sent home by crew size, or not on shift yet).
var off_duty := false
## Set by the level: a night guard, off duty until closing time.
var reserve := false
## Every peer: when this guard's state last arrived (or was made, on the host).
var net_seen_ms := 0
## Set by the level (GBDistricts.filter_syncs): its updates stop when out of a
## peer's relevance, so a long silence means "hide". False elsewhere: a
## network hiccup on the small maps hides nobody.
var relevance_managed := false
var _rail := PackedVector3Array()
var _rail_wp := PackedInt32Array()
var _rail_rough := false
var _rail_i := 0
var _sleep_t := 0.0


## Host: nothing on his mind, so he may sleep.
func can_sleep() -> bool:
	return not police and not on_rail and not alerted and not is_out() and not dizzy and holding() == 0 \
		and suspicion <= 0.05 and warning <= 0.0 and _investigate_point == null and not searching \
		and chat_left <= 0.0 and _body_seen_at == null and not _body_warned and _body_sus <= 0.05 \
		and cover_left <= 0.0 and waypoints.size() >= 2


## Host: asleep on his rail, or awake. Waking, he heads for the waypoint the
## rail was taking him to.
func set_sleeping(on: bool) -> void:
	on = on and can_sleep()
	if on and is_inside_tree() and not NavReady.ready_at(self, global_position):
		on = false  # no navmesh for this level yet (or still the last one's, #550): no rail to walk
	if on == sleeping:
		return
	sleeping = on
	if on:
		_build_rail()
		_rail_i = _nearest_rail_point()
		_sleep_t = 0.0
		velocity = Vector3.ZERO
	else:
		if _rail_i < _rail_wp.size():
			_wp = _rail_wp[_rail_i]
		_stuck_for = 0.0
	set_physics_process(not sleeping)  # asleep, GBDistricts walks his rail (sleep_tick)
	_agent.process_mode = Node.PROCESS_MODE_DISABLED if sleeping else Node.PROCESS_MODE_INHERIT


## The patrol as the navmesh's own path between waypoints, built once.
func _build_rail() -> void:
	if _rail_rough:
		_rail = PackedVector3Array()
		_rail_wp = PackedInt32Array()
		_rail_rough = false
	if not _rail.is_empty() or not is_inside_tree():
		return
	var map := get_world_3d().navigation_map
	var nav_ok := NavReady.ready(map, global_position)  # not a freed level's paths (#550)
	var n := waypoints.size()
	for i in n:
		var a := waypoints[i]
		var b := waypoints[(i + 1) % n]
		var path := NavigationServer3D.map_get_path(map, a, b, true) if nav_ok else PackedVector3Array()
		if path.size() < 2:
			path = PackedVector3Array([a, b])
			_rail_rough = true  # no navmesh path for this leg (yet): rebuilt next time (QA)
		for j in path.size() - 1:  # the next leg starts where this one ends
			_rail.append(path[j])
			_rail_wp.append((i + 1) % n)


func _nearest_rail_point() -> int:
	var best := 0
	for i in _rail.size():
		if _rail[i].distance_squared_to(global_position) < _rail[best].distance_squared_to(global_position):
			best = i
	return best


## Host (GBDistricts, a few times a second): asleep, his physics tick is off;
## this walks him `dt` along his rail instead.
func sleep_tick(dt: float) -> void:
	if not sleeping:
		return
	if not can_sleep() or heist == null or not heist.is_active():
		set_sleeping(false)
		return
	_step_sleep(dt)


## Host: a sleeping step: along the rail at a walk, SLEEP_TICK at a time.
func _step_sleep(delta: float) -> void:
	_sleep_t += delta
	if _sleep_t < SLEEP_TICK or _rail.size() < 2:
		return
	var step := WALK_SPEED * _sleep_t
	_sleep_t = 0.0
	velocity = Vector3.ZERO
	var hops := _rail.size() + 1
	while step > 0.0 and hops > 0:
		hops -= 1
		var nxt := (_rail_i + 1) % _rail.size()
		var to := _rail[nxt] - global_position
		var d := to.length()
		if d > 0.01:
			rotation.y = atan2(-to.x, -to.z)
		if d <= step:
			global_position = _rail[nxt]
			_rail_i = nxt
			step -= d
		else:
			global_position += to / d * step
			step = 0.0


## Host: sent home (crew size) or not on shift yet: out of the game.
func retire() -> void:
	off_duty = true
	sleeping = false
	set_physics_process(true)
	end_chat()
	velocity = Vector3.ZERO
	position = Vector3(_home.x, -40.0, _home.z)


## Host: on shift at `at` (a night guard at closing time), patrolling from there.
func report_for_duty(at: Vector3) -> void:
	off_duty = false
	position = at
	velocity = Vector3.ZERO
	_wp = 0


## Every peer: a client that hasn't heard about him lately (out of relevance).
func is_stale() -> bool:
	return relevance_managed and not multiplayer.is_server() and Time.get_ticks_msec() - net_seen_ms > STALE_MS


const INVESTIGATE_SPEED := 3.0
const INVESTIGATE_LOOK_TIME := 8.0
## Search (#224): how long a guard sweeps the spot it last saw someone.
const SEARCH_TIME := 8.0
## Suspicion at which a guard calls nearby guards over, and how far it carries.
const CALL_AT := 0.5
const CALL_RADIUS := 15.0
## A glimpse below this much suspicion isn't worth a search.
const SEARCH_MIN := 0.15
## Seconds of walking towards a spot before a guard gives up getting closer and
## looks around where it is (an unreachable spot can't strand it).
const WALK_GIVE_UP := 10.0
## How far a spot may be snapped onto the walkable floor (navmesh).
const SNAP_MAX := 3.0
## Seconds of patrolling without getting anywhere before skipping the waypoint.
const STUCK_TIME := 3.0

# Host only: walking to a noise (e.g. the office door being broken), then
# looking around there for a while before going back to the patrol route.
var _investigate_point = null  # Vector3 or null
var _investigate_left := 0.0
var _last_seen = null  # Vector3 or null: where it last saw a player
var _called := false   # already called the others for this sighting
## Synced: searching where it last saw someone (#224), so every peer can show
## the tell, not just the host.
var searching := false
## Synced: walking over to look at a noise (a shout, footsteps; #340): a dim "?".
var curious := false
var _walk_left := 0.0  # host: seconds left to reach the spot before looking around anyway
var _stuck_for := 0.0  # host: seconds patrolling without moving


func reset() -> void:
	if is_limp() and heist != null and heist.get_limp_bodies() != null:
		heist.get_limp_bodies().wake(self, false)  # back on his feet (#409); home below
	_stuck_for = 0.0
	_unreachable_until = 0.0
	_unreachable_goal = Vector3.INF
	_reachable_proxy = Vector3.INF
	_sight_target = null
	_sight_left = 0.0
	_skip_to = -1
	down_left = 0.0
	tied = false
	surrendered = false
	dizzy = false
	_dizzy_left = 0.0
	cover_left = 0.0
	alarm_wait = 0.0
	_alarm_heard = false
	position = _home
	rotation = Vector3.ZERO
	velocity = Vector3.ZERO
	suspicion = 0.0
	warning = 0.0
	_warned = false
	_clear_body_warning()
	alerted = false
	_wp = 0
	_investigate_point = null
	_last_seen = null
	_called = false
	searching = false
	_hunt_point = null
	end_chat()
	sleeping = false
	set_physics_process(true)
	_rail_i = 0
	off_duty = false
	key_taken = false
	if reserve:
		retire()  # a night guard: not on shift until closing time


## Host: go and check out a noise at `point`. Only while the heist is quiet
## (during the alarm guards are already chasing).
func investigate(point: Vector3) -> void:
	if (heist != null and heist.is_alarm()) or is_out() or on_rail:
		return
	# Already checking out a spot close by: keep going there (footsteps arrive
	# four times a second; re-aiming each time would home in on the player).
	if _investigate_point != null and (_investigate_point as Vector3).distance_to(point) < REAIM_DISTANCE:
		return
	set_sleeping(false)  # a noise wakes him
	_investigate_point = _snap(point)
	_investigate_left = INVESTIGATE_LOOK_TIME
	_walk_left = WALK_GIVE_UP
	searching = false


# --- Takedowns (#184) ---------------------------------------------------------------------

func is_down() -> bool:
	return down_left > 0.0


## Out of the game for now: out cold, lying limp (#409: up to 3 s past his
## knock-out, until the body is at rest) or tied (or off duty, or, on a client,
## not heard about lately: is_stale).
func is_out() -> bool:
	return is_down() or tied or off_duty or is_stale() or is_limp()


## Every peer: the LimpBody standing in for him while he's out cold (#409), or null.
var limp_body: Node3D = null


## Lying limp (#409): his brain is parked; LimpBodies keeps him where the body lies.
func is_limp() -> bool:
	return limp_body != null and is_instance_valid(limp_body)


## Host (LimpBodies): he gets up at `point`.
func wake_at(point: Vector3) -> void:
	global_position = point
	velocity = Vector3.ZERO
	_stuck_for = 0.0


## Host (KnockDownWatch, #416): up again after a knock-down. He keeps what he
## knew (suspicion, the alarm) and, in the quiet, goes to look where it came from.
func wake_from_knock_down(from: Vector3) -> void:
	if heist != null and not heist.is_alarm() and from.is_finite():
		investigate(from)


## Host: knocked out for `seconds` (in the alarm, at most ALARM_OUT_MAX), and
## goes limp (#409), pushed by `push` (a velocity: a punch's direction).
func knock_out(seconds: float, push := Vector3.ZERO) -> void:
	var was := velocity
	_knock(seconds)
	var lb = heist.get_limp_bodies() if heist != null and heist.has_method("get_limp_bodies") else null
	if lb != null:
		lb.go_limp(self, push + was)


func _knock(seconds: float) -> void:
	if heist != null and heist.is_alarm():
		seconds = minf(seconds, ALARM_OUT_MAX)
	down_left = seconds
	surrendered = false
	dizzy = false
	_dizzy_left = 0.0
	end_chat()
	suspicion = 0.0
	warning = 0.0
	_clear_body_warning()
	velocity = Vector3.ZERO
	_investigate_point = null
	searching = false
	_last_seen = null
	_called = false


## Host: tied up (true) or untied (false). Untied and awake, he raises the alarm.
func set_tied(t: bool) -> void:
	if t and is_limp() and heist != null and heist.get_limp_bodies() != null:
		heist.get_limp_bodies().wake(self, false)  # tied: right where his body lay (#409)
	tied = t
	end_chat()
	if t:
		return
	down_left = 0.0
	if heist != null and heist.state == heist.State.CASING:
		heist.raise_alarm(UNTIED_ALARM_TEXT)


## Host, while out: count down; waking up untied calls it in.
func _step_out(delta: float) -> void:
	velocity = Vector3.ZERO
	if not is_limp():
		Storey.settle(self, delta)  # out cold mid-fall: down to the floor
	alerted = false
	if tied or down_left <= 0.0:
		return
	down_left = maxf(0.0, down_left - delta)
	if down_left > 0.0:
		return
	var was_held_up := surrendered
	surrendered = false
	if heist.state == heist.State.CASING:
		heist.raise_alarm(HELD_UP_ALARM_TEXT if was_held_up else WAKE_ALARM_TEXT)


## Host: held up at gunpoint for `seconds` (Weapons). Tie him to keep him.
func surrender(seconds: float) -> void:
	_knock(seconds)  # hands up on his knees: not limp
	surrendered = true


# --- The catch (GuardCatch) ---------------------------------------------------------------

## The peer this guard is holding (cuffs closing), or 0. Every peer (synced grabs).
func holding() -> int:
	var c = heist.get_guard_catch() if heist != null and heist.has_method("get_guard_catch") else null
	return c.holding(str(name)) if c != null else 0


## Busy cuffing someone: his hands are full, so the crew can take him down or
## hold him up even during the alarm (a rescue).
func is_busy() -> bool:
	return not is_out() and holding() != 0


## Host: he just grabbed `p`: a lunge to arm's length, facing them.
func on_grab(p: Node3D) -> void:
	velocity = Vector3.ZERO
	end_chat()
	if p == null:
		return
	var away := _flat(global_position) - _flat(p.global_position)
	if away.length() > GRAB_LUNGE:
		var to := _flat(p.global_position) + away.normalized() * GRAB_LUNGE
		global_position = Vector3(to.x, global_position.y, to.y)
	var at := Vector3(p.global_position.x, global_position.y, p.global_position.z)
	if at.distance_to(global_position) > 0.05:
		look_at(at, Vector3.UP)


## Host: dazed for `seconds` (bonked, or shaken off): spins on the spot.
func daze(seconds: float) -> void:
	_dizzy_left = maxf(_dizzy_left, seconds)
	dizzy = true
	velocity = Vector3.ZERO
	end_chat()


## Host: the player at `from` wriggled free: he's shoved `shove` m back and
## pinwheels, dizzy for `seconds`.
func shake_off(from: Vector3, seconds: float, shove: float) -> void:
	daze(seconds)
	var away := _flat(global_position) - _flat(from)
	if away.length() < 0.01:
		away = _flat(global_basis.z)
	var push := away.normalized() * shove
	if is_inside_tree() and PhysicsServer3D.body_get_space(get_rid()).is_valid():
		move_and_collide(Vector3(push.x, 0.0, push.y))  # the world stops him; players don't


## Host, dizzy: count down, stand (spin) on the spot.
func _step_dizzy(delta: float) -> void:
	velocity = Vector3.ZERO
	Storey.settle(self, delta)
	_dizzy_left = maxf(0.0, _dizzy_left - delta)
	if _dizzy_left <= 0.0:
		dizzy = false


## Host, GRABBING: stand still and face who he's cuffing (GuardCatch runs the clock).
func _hold_grab(peer: int, delta: float) -> void:
	velocity = Vector3.ZERO
	var p: Node3D = heist.get_player(peer)
	if p != null:
		_face(p.global_position, delta)


## Pure: the cuff bar over a grabbing guard's head, e.g. "[###-----]".
static func cuff_bar(progress: float, width := 8) -> String:
	var n := clampi(int(round(clampf(progress, 0.0, 1.0) * width)), 0, width)
	return "[" + "#".repeat(n) + "-".repeat(width - n) + "]"


## The body's pose for these synced states ("" = walk/run/idle by speed). Pure.
static func pose_for(is_tied: bool, is_surrendered: bool, down: bool, is_chatting: bool) -> String:
	if is_tied:
		return "tied"
	if is_surrendered:
		return "hands_up"
	if down:
		return "out"
	if is_chatting:
		return "talk"
	return ""


## How fast suspicion grows: slower mid-conversation (distracted). Pure.
static func noticing_rate(rate: float, is_chatting: bool) -> float:
	return rate * CHAT_FOCUS if is_chatting else rate


## Does a chatting guard who glimpses someone keep talking? Until he's
## suspicious enough (CHAT_BREAK). Pure.
static func keeps_chatting(is_chatting: bool, sus: float) -> bool:
	return is_chatting and sus < CHAT_BREAK


## The warning after `delta` out of sight: it holds while he's still on edge
## (suspicion >= WARN_HOLD), then fades. Pure.
static func warning_after_unseen(w: float, sus: float, delta: float) -> float:
	return w if sus >= WARN_HOLD else maxf(0.0, w - delta * CONFIRM_DECAY)


## Bodies alarm on their own clock, so a recent warning about a player doesn't
## make a body an instant alarm. Pure: seconds needed for `detect`.
static func body_time(detect: float, rail: bool) -> float:
	return BODY_TIME / detect * (4.0 if rail else 1.0)


## What he found in `body`: "tied" (a guard or a customer), "hands_up" (held up
## at gunpoint: hands up or on the floor) or "out" (out cold: knocked out, tased). Pure.
static func body_kind(body: Node3D) -> String:
	if body.get("tied") == true or (body is Civilian and (body as Civilian).cstate == Civilian.CState.TIED):
		return "tied"
	if body.get("surrendered") == true:
		return "hands_up"  # a customer or a guard held up at gunpoint
	return "out"


## Who has `body` surrendering (Civilian.captor), 0 for nobody or not surrendering. Pure.
static func captor_of(body: Node3D) -> int:
	return int(body.get("captor")) if body.get("captor") != null and body_kind(body) == "hands_up" else 0


## The alarm text for finding `body`, by body_kind(). Pure.
static func body_alarm_text(body: Node3D) -> String:
	match body_kind(body):
		"tied":
			return BODY_TIED_ALARM_TEXT
		"hands_up":
			return BODY_HOSTAGE_ALARM_TEXT if captor_of(body) != 0 else BODY_HANDS_UP_ALARM_TEXT
	return BODY_OUT_COLD_ALARM_TEXT


## The body warning after `delta` with no body in view: it fades (no hold, unlike
## a sighting: the crew dragged it away, he goes to look where it was). Pure.
static func body_warning_after_unseen(w: float, delta: float) -> float:
	return maxf(0.0, w - delta * CONFIRM_DECAY)


## Host: forget any body he was looking at.
func _clear_body_warning() -> void:
	_body_t = 0.0
	_body_warn = 0.0
	_body_warned = false
	_body_seen_at = null
	_body_lost_t = 0.0
	_body_sus = 0.0
	_body_shown = false


## How fast the warning fills while he keeps you in sight (per second). Pure.
static func confirm_rate(detect: float, rail: bool) -> float:
	return (1.0 / CONFIRM_TIME) * detect * (0.5 if rail else 1.0)


## Host: the warning shout, over his head and in the captions (NpcTalk).
## `body`: he found someone instead of the crew, a body_kind() ("out", "tied", "hands_up").
func _warn(trespass: bool, body := "") -> void:
	var lines: Array = NpcLines.GUARD_WARN_TRESPASS if trespass else NpcLines.GUARD_WARN
	match body:
		"tied":
			lines = NpcLines.GUARD_WARN_TIED
		"hands_up":
			lines = NpcLines.GUARD_WARN_HANDS_UP
		"hostage":
			lines = NpcLines.GUARD_WARN_HOSTAGE
		"out":
			lines = NpcLines.GUARD_WARN_OUT_COLD
	var line: String = lines[absi(hash(name + str(Time.get_ticks_msec()))) % lines.size()]
	heist.heist_event.emit("guard_warning", {"guard": str(name), "trespass": trespass, "body": body})
	var talk = heist.get_node_or_null("NpcTalk")
	if talk != null:
		talk.say(self, I18n.pack(line), 2.5)


## Host: free to stop for a chat (calm, on patrol, not police, not out).
func can_chat() -> bool:
	return not police and not on_rail and not alerted and not searching and not is_out() and chat_left <= 0.0 		and suspicion <= 0.05 and _investigate_point == null and cover_left <= 0.0 and not sleeping


## Host: chat for `seconds`, facing `face` (the other guard).
func start_chat(face: Vector3, seconds: float) -> void:
	_chat_face = face
	chat_left = seconds
	chatting = true


func end_chat() -> void:
	chat_left = 0.0
	chatting = false


## Host: a warning shot nearby: a chasing guard stops for `seconds`.
func take_cover(seconds: float) -> void:
	cover_left = maxf(cover_left, seconds)


func is_investigating() -> bool:
	return _investigate_point != null


## Host: search `point` for SEARCH_TIME seconds (where it last saw someone).
## Unlike investigate(), this always re-aims: it's this guard's own lead.
func search(point: Vector3) -> void:
	if (heist != null and heist.is_alarm()) or is_out() or on_rail:
		return
	_investigate_point = _snap(point)
	_investigate_left = SEARCH_TIME
	_walk_left = WALK_GIVE_UP
	searching = true
	set_sleeping(false)


## `point` moved onto the walkable floor (a player may have stood on a counter),
## unless the navmesh isn't ready or the nearest floor is too far.
func _snap(point: Vector3) -> Vector3:
	if not is_inside_tree():
		return point
	var map := get_world_3d().navigation_map
	if not NavReady.ready(map, point):
		return point
	var p := NavigationServer3D.map_get_closest_point(map, point)
	return p if p.distance_to(point) <= SNAP_MAX else point

## Host: what this guard is doing, for the --log trace.
func activity() -> String:
	if is_out():
		return "out"
	if alerted:
		return "rail-alert" if on_rail else "chasing"
	if suspicion > 0.05 and _last_seen != null:
		return "suspicious"
	if _investigate_point != null:
		return "searching" if searching else "investigating"
	return "patrol"


## Host: guards within CALL_RADIUS of this one come to look at `point`.
## Returns how many were called.
func call_nearby(point: Vector3) -> int:
	var n := 0
	for g in heist.get_guards():
		if g == self or not is_instance_valid(g) or g.is_out():
			continue
		if g.searching or g._last_seen != null:
			continue  # busy with its own lead: don't pull it off
		if g.global_position.distance_to(global_position) <= CALL_RADIUS:
			g.investigate(point)
			if g.is_investigating():
				n += 1
	return n


## Walk to the noise; once there, look around until the time is up.
func _step_investigate(delta: float) -> void:
	var point: Vector3 = _investigate_point
	if _walk_left > 0.0 and not Storey.near(global_position, point, 1.0):
		_walk_left -= delta
		_move_to(point, INVESTIGATE_SPEED, delta)
		return
	_walk_left = 0.0  # arrived (or gave up getting closer): look around here
	rotation.y += delta * 1.2  # look around
	_investigate_left -= delta
	if _investigate_left <= 0.0:
		_investigate_point = null
		searching = false


func _process(delta: float) -> void:
	visible = not off_duty and not is_stale()  # off duty, or out of this client's earshot (#353)
	if multiplayer.is_server():
		net_position = position
		net_yaw = rotation.y
		net_seen_ms = Time.get_ticks_msec()
	else:
		var s := _interp.sample(Time.get_ticks_msec())
		if not s.is_empty():
			position = s.pos
			rotation.y = s.yaw
	if not drawn:
		_light.visible = false
		_label.visible = false
		return  # nobody can see him (a district out of sight, a headless host): no pose, no tell
	_label.visible = true
	LabelFit.fit(_label, holding() != 0)  # capped on screen up close, but not the cuff bar a rescuer reads (#343)
	_light.visible = not is_out()
	_light.spot_range = VIEW_RANGE * view_scale
	# Going out cold (#335): a short sideways flop before the pose.
	var down := is_down() and not surrendered and not tied
	if down and not _was_down:
		_flop_t = 0.0
	_was_down = down
	_flop_t += delta
	var flopping := down and _flop_t < Bonk.FLOP_TIME
	var roll := Bonk.flop_roll(_flop_t) if down else 0.0
	if npc_body != null:
		npc_body.set_pose(pose_for(tied, surrendered, (is_down() or is_limp()) and not flopping, chatting))  # limp: knocked down too (#416)
	# Lying on the floor while out: the body flat, the cap at its head end.
	if _visuals.size() == 2:
		var lying := is_out() and not surrendered and not flopping
		var kneel := 0.5 if surrendered and not tied else 0.0  # on his knees, hands up
		_visuals[0].rotation.x = deg_to_rad(-90) if lying else 0.0
		_visuals[0].position = Vector3(0, 0.4, 0) if lying else Vector3(0, 0.9 - kneel, 0)
		_visuals[1].rotation.x = deg_to_rad(-90) if lying else 0.0
		_visuals[1].position = Vector3(0, 0.4, -0.95) if lying else Vector3(0, 1.82 - kneel, -0.08)
	var nabbed := holding() if not is_out() else 0
	# Slapstick tells (guard-catch): a bear-hug lean while cuffing, a pinwheel while dizzy.
	var lean := deg_to_rad(-18.0) if nabbed != 0 else 0.0
	_spin = fmod(_spin + delta * 14.0, TAU) if dizzy else 0.0
	if npc_body != null:
		npc_body.rotation = Vector3(lean, _spin, roll)
	if _visuals.size() == 2 and (not is_out() or flopping):
		_visuals[0].rotation = Vector3(lean, _spin, roll)
	if tied:
		_label.text = "TIED"
		_label.modulate = Color(1, 0.6, 0.3)
	elif nabbed != 0 and nabbed == multiplayer.get_unique_id():
		_label.text = ""  # an arm's length from your face: your own prompt says it (screenshot review)
	elif nabbed != 0:
		var c = heist.get_guard_catch()
		_label.text = tr("GOTCHA!") + "\n" + cuff_bar(c.cuff_progress(nabbed) if c != null else 0.0)
		_label.modulate = Palette.danger(Palette.enabled())
	elif dizzy:
		_label.text = "@#$%!"
		_label.modulate = Color(1, 0.9, 0.3)
	elif surrendered:
		_label.text = tr("HANDS UP")
		_label.modulate = Color(1, 0.8, 0.4)
	elif is_down():
		_label.text = "Zzz"
		_label.modulate = Color(0.8, 0.85, 1.0)
	elif warning > 0.0 and not alerted:
		_label.text = "!?"  # warning: get out of sight (not a chase yet)
		_label.modulate = Color(1, 0.6, 0.1)
		_light.light_color = Color(1, 0.6, 0.2)
	elif alerted:
		_label.text = "!"
		_label.modulate = Palette.danger(Palette.enabled())
		_light.light_color = Palette.danger(Palette.enabled())
	elif suspicion > 0.05:
		_label.text = "?"
		_label.modulate = Color(1, 0.85, 0.2).lerp(Color(1, 0.3, 0.1), suspicion)
		_light.light_color = Color(1, 0.9, 0.5)
	elif searching or curious:
		# Searching where it last saw someone (#224), or going to look at a
		# noise (#340): a dim "?" that stays up.
		_label.text = "?"
		_label.modulate = Color(1, 0.85, 0.2, 0.55)
		_light.light_color = Color(1, 0.9, 0.5)
	else:
		_label.text = ""
		_light.light_color = Color(1, 0.97, 0.88)


func _physics_process(delta: float) -> void:
	if heist == null or not multiplayer.is_server() or not heist.is_active():
		return
	# Asleep or off duty, his navigation agent rests too: it would otherwise
	# re-plan every tick as the rail moves him (most of a sleeper's cost).
	var agent_mode := Node.PROCESS_MODE_DISABLED if sleeping or off_duty else Node.PROCESS_MODE_INHERIT
	if _agent.process_mode != agent_mode:
		_agent.process_mode = agent_mode
	if off_duty:
		return  # parked under the map until his shift (#353)
	if is_limp():
		_step_out(delta)  # lying limp (#409): the clock runs, LimpBodies has his body
		return
	# The Grand Bank (#353): a calm guard nobody on this machine can see thinks
	# think_hz times a second, not every tick (thirty NPCs on one host); each
	# step covers the time since the last. Suspicious, in the alarm, holding
	# someone or in view of the host's own camera: every tick.
	_step_k = 1.0
	if think_hz > 0.0 and not drawn and not heist.is_alarm() and not police and holding() == 0 and suspicion <= 0.05 \
			and warning <= 0.0 and _investigate_point == null and not searching and not _body_warned and _body_sus <= 0.05:
		_think_acc += delta
		if _think_acc < 1.0 / think_hz:
			return
		_step_k = _think_acc / maxf(get_physics_process_delta_time(), 0.0001)
		delta = _think_acc
		_think_acc = 0.0
	curious = _investigate_point != null and not searching  # synced: the "?" on every peer (#340)
	if heist.level != null and global_position.y < heist.level.lowest_floor() - 10.0:
		position = _home  # fell off the map (storeys)
		velocity = Vector3.ZERO
	_hear_alarm(delta)
	if is_out():
		_step_out(delta)
		return
	alerted = heist.is_alarm() or police
	if alerted and chat_left > 0.0:
		end_chat()  # the alarm ends any small talk
	if alerted:
		warning = 0.0  # the warning's done its job (or a chase is on)
		_warned = false
		_clear_body_warning()
	if alerted and searching:
		searching = false  # the alarm turns any search into a chase
		_investigate_point = null
	if sleeping:
		if can_sleep():
			_step_sleep(delta)  # far from everyone: along his rail (#353)
			return
		set_sleeping(false)
	if dizzy:
		_step_dizzy(delta)  # shaken off or bonked: seeing stars
		return
	var nabbed := holding()
	if nabbed != 0:
		_hold_grab(nabbed, delta)  # GRABBING: the cuffs are closing
		return
	if alerted and cover_left > 0.0:
		cover_left = maxf(0.0, cover_left - delta)  # ducking from a warning shot
		velocity = Vector3.ZERO
	elif alerted and on_rail:
		_hold_on_rail(delta, heist.get_visible_players())
	elif heist.is_assault():
		_assault_chase(delta)
	elif alerted:
		# Chase and catch only players who can actually run (not held or tied).
		_chase(delta, heist.get_catchable_players())
	else:
		# Spot anyone who isn't already caught, tied-up players included.
		_patrol(delta, heist.get_visible_players())


func _patrol(delta: float, free_players: Array[Node3D]) -> void:
	if _body_shown:  # the crew sighting runs on its own values (see _show_body)
		suspicion = _own_sus
		warning = _own_warn
	var seen := _visible_player(free_players)
	if seen:
		_step_sighting(seen, delta)
		_show_body()
		return
	warning = warning_after_unseen(warning, suspicion, delta)  # out of sight: it fades once he calms
	if suspicion < WARN_HOLD:
		_warned = false
	# Lost sight of someone it was suspicious of: go and search where they were.
	if _last_seen != null:
		var lost: Vector3 = _last_seen
		_last_seen = null
		if suspicion >= SEARCH_MIN:
			search(lost)
	# Bodies (#185): someone out cold, tied or held up. He notices (the "?"), warns
	# ("!?") and walks over; the alarm only if the body stays in view while the
	# warning fills. Drag it out of sight in that window (a takedown now is a loud
	# one: he's on edge).
	var body := _visible_body()
	if body:
		_step_body(body, delta)
		_show_body()
		return
	if _body_warned and _body_seen_at != null and _body_lost_t < BODY_GRACE and not on_rail:
		_body_lost_t += delta  # lost it rounding something on the way over: keep going a moment
		var at: Vector3 = _body_seen_at
		if _flat(global_position).distance_to(_flat(at)) > BODY_APPROACH:
			_move_to(at, WALK_SPEED, delta)
		else:
			velocity = Vector3.ZERO
		_show_body()
		return
	_body_t = 0.0
	_body_sus = maxf(0.0, _body_sus - delta * 0.35)
	_body_warn = body_warning_after_unseen(_body_warn, delta)
	if _body_seen_at != null:
		var where: Vector3 = _body_seen_at
		_body_seen_at = null
		if _body_warned:
			print("[guard] %s lost sight of the body: searching where it was" % name)
		if maxf(suspicion, _body_sus) >= SEARCH_MIN:
			search(where)  # it was right there a moment ago...
	if _body_sus < WARN_HOLD:
		_body_warned = false

	suspicion = maxf(0.0, suspicion - delta * 0.35)
	if suspicion <= 0.05:
		_called = false  # calmed down: a new sighting may call again
	_show_body()
	if _investigate_point != null:
		end_chat()
		_stuck_for = 0.0
		_step_investigate(delta)
		return
	if chat_left > 0.0:
		chat_left -= delta
		chatting = chat_left > 0.0
		velocity = Vector3.ZERO
		_face(_chat_face, delta)
		_stuck_for = 0.0
		return
	if waypoints.is_empty():
		return
	if _flat(global_position).distance_to(_flat(waypoints[_wp])) < 0.6 and Storey.same(global_position, waypoints[_wp]):  # a storey apart is not there (#353)
		_wp = (_wp + 1) % waypoints.size()
	# Stuck safety net (Phase 6): no progress for STUCK_TIME (a prop or a body
	# in the way) moves on to the next waypoint instead of pushing forever.
	var before := global_position
	_move_to(waypoints[_wp], WALK_SPEED, delta)
	_stuck_for = _stuck_for + delta if _flat(global_position).distance_to(_flat(before)) < WALK_SPEED * delta * 0.2 else 0.0
	if _stuck_for >= STUCK_TIME:
		_stuck_for = 0.0
		_wp = (_wp + 1) % waypoints.size()


## Host: he can see player `seen`: suspicion fills, then the warning, then the alarm.
func _step_sighting(seen: Node3D, delta: float) -> void:
	var close := global_position.distance_to(seen.global_position) < 4.0
	var factor: float = heist.spot_factor(seen)  # casing: unmasked trespassers, half as fast
	var focus: float = heist.guard_focus() if heist.has_method("guard_focus") else 1.0  # shift change (#207)
	var detect := float(Difficulty.value(Difficulty.of(heist), "detect"))
	var rate := (NOTICE_CLOSE if close else NOTICE_FAR) * detect * factor * focus
	if on_rail:
		rate = RAIL_RATE * factor
	var distracted := chat_left > 0.0
	rate = noticing_rate(rate, distracted)
	suspicion = minf(1.0, suspicion + delta * rate)
	_last_seen = seen.global_position
	if not on_rail and not _called and suspicion >= CALL_AT:
		_called = true
		call_nearby(seen.global_position)
	if keeps_chatting(distracted, suspicion):
		_face(_chat_face, delta)  # still talking, half an eye on you
		velocity = Vector3.ZERO
		return
	if distracted:
		end_chat()
	_face(seen.global_position, delta)
	velocity = Vector3.ZERO  # stops and stares
	_stuck_for = 0.0
	if suspicion >= 1.0:
		if not _warned:
			_warned = true
			_warn(factor < 1.0)
		warning = minf(1.0, warning + delta * confirm_rate(detect, on_rail))
		if warning >= 1.0:
			heist.raise_alarm("A guard spotted the crew!" if factor >= 1.0 else heist.SNOOPING_ALARM_TEXT, seen.name.to_int())


## Host: what everyone sees is the larger of the crew sighting (`suspicion`,
## `warning` on entry) and the body's; the crew sighting's own values are kept
## for the next frame. Called at the end of every _patrol path.
func _show_body() -> void:
	_body_shown = _body_sus > 0.0 or _body_warn > 0.0
	if not _body_shown:
		return
	_own_sus = suspicion
	_own_warn = warning
	suspicion = maxf(suspicion, _body_sus)
	warning = maxf(warning, _body_warn)


## Host, patrolling: looking at `body` holds him (staring, then walking over);
## raises the alarm once his body warning fills.
func _step_body(body: Node3D, delta: float) -> void:
	end_chat()  # a body ends any small talk
	_body_seen_at = body.global_position
	_body_lost_t = 0.0
	var detect := float(Difficulty.value(Difficulty.of(heist), "detect"))
	var bt := body_time(detect, on_rail)
	_body_t += delta
	_body_sus = maxf(_body_sus, minf(1.0, _body_t / bt))  # the ? shows it
	_stuck_for = 0.0
	if _body_t >= bt:
		if not _body_warned:
			_body_warned = true
			var found := "hostage" if captor_of(body) != 0 else body_kind(body)
			print("[guard] %s found %s (%s): warning, alarm in %.1f s if it stays in view" % [
				name, body.name, found, 1.0 / confirm_rate(detect, on_rail)])
			_warn(false, found)
		_body_warn = minf(1.0, _body_warn + delta * confirm_rate(detect, on_rail))  # the "!?" over his head
		if _body_warn >= 1.0:
			heist.raise_alarm(body_alarm_text(body), captor_of(body))  # a hostage: the alarm is on their captor
			return
		if not on_rail and _flat(global_position).distance_to(_flat(body.global_position)) > BODY_APPROACH:
			_move_to(body.global_position, WALK_SPEED, delta)  # goes over for a closer look
			_face(body.global_position, delta)
			return
	_face(body.global_position, delta)
	velocity = Vector3.ZERO  # stops and stares


## The assault (#226): chase the nearest catchable player it can see; lose them
## and hunt where it last saw them; nobody known: head for the van.
func _assault_chase(delta: float) -> void:
	var target: Node3D = null
	var best := INF
	for p in heist.get_catchable_players():
		if _can_track(p):
			var d := global_position.distance_to(p.global_position)
			if d < best:
				best = d
				target = p
	if target != null:
		_last_seen = target.global_position
		_hunt_point = null
		if heist.get_police():
			heist.get_police().note_sighting(target.global_position)
		if Storey.near(global_position, target.global_position, CATCH_RANGE) and heist.guard_grab(target.name.to_int(), self):
			return  # grabbed: the cuffs close over time (GuardCatch)
		_move_to(target.global_position, chase_speed(true), delta)  # chosen because it can see them
		return
	if _pile_on(delta):
		return
	if _last_seen != null:
		_hunt_point = _last_seen
		_last_seen = null
		_hunt_left = SEARCH_TIME
		_hunt_walk = WALK_GIVE_UP
	if _hunt_point != null:
		var point: Vector3 = _hunt_point
		if _hunt_walk > 0.0 and _flat(global_position).distance_to(_flat(point)) > 1.0:
			_hunt_walk -= delta
			_move_to(point, chase_speed(false), delta)  # lost them: hunting, not jogging
			return
		rotation.y += delta * 1.5  # looking around where it lost them
		_hunt_left -= delta
		if _hunt_left <= 0.0:
			_hunt_point = null
		return
	var idle := _idle_target()
	if _flat(global_position).distance_to(_flat(idle)) < 1.5:
		_sweep_i += 1  # reached that entry: on to the next
	_move_to(idle, WALK_SPEED, delta)


## Where to go in the assault with nobody in view and no lead of its own: the
## latest sighting anyone had, else the next police entry (a sweep through
## the building). Never the van: the way out stays a dash, not a trap.
func _idle_target() -> Vector3:
	var police_node = heist.get_police()
	if police_node:
		var s = police_node.recent_sighting()
		if s != null:
			return s
	var entries: Array[Vector3] = heist.level.police_entries() if heist.level else ([] as Array[Vector3])
	if entries.is_empty():
		return global_position
	return entries[_sweep_i % entries.size()]


## Can it keep track of player `p` in the assault: close enough, in the open,
## no smoke or wall (or open-door panel) between? No view cone: they're looking.
func _can_track(p: Node3D) -> bool:
	if not is_inside_tree():
		return false
	var eye := global_position + Vector3(0, 1.6, 0)
	var target := p.global_position + Vector3(0, 0.7 if p.get("crouching") == true else 1.2, 0)
	if eye.distance_to(target) > TRACK_RANGE or heist.smoke_blocks(eye, target):
		return false
	var q := PhysicsRayQueryParameters3D.create(eye, target, DoorSwing.SIGHT_MASK)
	return get_world_3d().direct_space_state.intersect_ray(q).is_empty()


## A rail guard during the alarm: stays put and stares at whoever it can see.
func _hold_on_rail(delta: float, players: Array[Node3D]) -> void:
	velocity = Vector3.ZERO
	var seen := _visible_player(players)
	if seen:
		_face(seen.global_position, delta)


## The alarm before the assault: he jogs after the nearest player he can see;
## seeing nobody, he heads for the nearest one at HUNT_SPEED (he heard the
## alarm, so he keeps coming, but slower than a walk). Who he can see is
## rechecked every SIGHT_RECHECK s (a ray per player, nearest first).
func _chase(delta: float, free_players: Array[Node3D]) -> void:
	_sight_left -= delta
	if _sight_left <= 0.0 or not (_sight_target in free_players):
		_sight_left = SIGHT_RECHECK
		_sight_target = _nearest_seen(free_players)
	var target: Node3D = _sight_target
	var in_sight := target != null
	if target == null:
		var best := INF
		for p in free_players:
			var d := global_position.distance_to(p.global_position)
			if d < best:
				best = d
				target = p
	if target == null:
		_pile_on(delta)  # nobody left running: help cuff a teammate's catch
		return
	if in_sight:
		alarm_wait = 0.0  # someone in view: no more waiting
	elif alarm_wait > 0.0:  # still taking in the alarm (_hear_alarm counts it down)
		velocity = Vector3.ZERO
		_face(target.global_position, delta)
		return
	if Storey.near(global_position, target.global_position, CATCH_RANGE) and _can_track(target) \
			and heist.guard_grab(target.name.to_int(), self):
		return  # in reach, nothing solid between (a vent's side, #259): grabbed
	_move_to(target.global_position, chase_speed(in_sight), delta)


## Host: with nobody to chase, go and pile on the nearest player another guard
## is cuffing that he can track (GuardCatch.PILE_ON). False if there's none.
func _pile_on(delta: float) -> bool:
	var c = heist.get_guard_catch() if heist.has_method("get_guard_catch") else null
	if c == null or c.grabs.is_empty():
		return false
	var best: Node3D = null
	var best_d := INF
	for peer: int in c.grabs:
		var p: Node3D = heist.get_player(peer)
		if p == null or not _can_track(p):
			continue
		var d := global_position.distance_to(p.global_position)
		if d < best_d:
			best_d = d
			best = p
	if best == null:
		return false
	if Storey.near(global_position, best.global_position, PILE_STAND):
		velocity = Vector3.ZERO
		_face(best.global_position, delta)
	else:
		_move_to(best.global_position, chase_speed(true), delta)
	return true


## The nearest of `players` he can track (_can_track), or null. Nearest first,
## so usually one ray.
func _nearest_seen(players: Array[Node3D]) -> Node3D:
	var by_dist := players.duplicate()
	by_dist.sort_custom(func(a: Node3D, b: Node3D) -> bool:
		return global_position.distance_squared_to(a.global_position) < global_position.distance_squared_to(b.global_position))
	for p in by_dist:
		if _can_track(p):
			return p
	return null


## Pure: where to path instead of `goal` for a while (Vector3.INF: path to the
## goal). A path that ends more than UNREACHABLE_NEAR short of the goal: its
## end (a path that stops a few decimetres off, K11's raised points, counts as
## reaching it). No path at all (the engine found no way: the goal's on an
## island of navmesh): `here`, so the agent stops asking and the guard heads
## straight for the goal meanwhile, as he does while a map syncs. Never the
## end a failed query reports (the origin), and nothing on a map that isn't
## ready yet.
static func reach_proxy(path: PackedVector3Array, reachable: bool, final: Vector3, goal: Vector3, here: Vector3, map_ready: bool) -> Vector3:
	if reachable:
		return Vector3.INF
	if path.is_empty():
		return here if map_ready else Vector3.INF
	if final.distance_to(goal) <= UNREACHABLE_NEAR:
		return Vector3.INF
	return final


## Pure: seconds a guard `distance` metres from the nearest player waits when
## the alarm goes off before he hunts (K5, #874).
static func alarm_delay(distance: float) -> float:
	if not is_finite(distance):
		return ALARM_DELAY_MAX
	return clampf(ALARM_DELAY_BASE + ALARM_DELAY_PER_M * maxf(0.0, distance), 0.0, ALARM_DELAY_MAX)


## Host, every step: the alarm's reaction wait. Set once, on the step this
## alarm starts (not when he gets up during it: knocked out, tied, tased or
## held up, he wakes with no new wait), scaled by the tier ("alarm_delay": 0 on
## Hard), and counted down on every step of the alarm whatever he's doing
## (cover, pile-on, dizzy), so the waits never stack.
func _hear_alarm(delta: float) -> void:
	if not heist.is_alarm():
		_alarm_heard = false
		alarm_wait = 0.0
		return
	if not _alarm_heard:
		_alarm_heard = true
		alarm_wait = 0.0
		if not police and not on_rail and not is_out():
			alarm_wait = alarm_delay(_nearest_distance(heist.get_catchable_players())) 				* float(Difficulty.value(Difficulty.of(heist), "alarm_delay"))
		return
	alarm_wait = maxf(0.0, alarm_wait - delta)


## The distance to the nearest of `players`, INF with none.
func _nearest_distance(players: Array[Node3D]) -> float:
	var best := INF
	for p in players:
		best = minf(best, global_position.distance_to(p.global_position))
	return best


## Pure: how fast a chasing guard moves: a jog with someone in sight, a
## hunting walk (under a walk) without.
static func chase_speed(in_sight: bool) -> float:
	return CHASE_SPEED if in_sight else HUNT_SPEED


func _move_to(goal: Vector3, speed: float, delta: float) -> void:
	var now := Time.get_ticks_msec() / 1000.0
	var proxied := now < _unreachable_until and goal.distance_to(_unreachable_goal) < UNREACHABLE_NEAR
	_agent.target_position = _reachable_proxy if proxied else goal
	# Once we've stepped past a point, keep heading for the one after it until
	# the agent catches up (else at the 0.1 m edge we'd flip back and forth).
	var agent_next := _agent.get_next_path_position()  # also (re)computes the path
	var path := _agent.get_current_navigation_path()
	var ready := NavReady.ready(_agent.get_navigation_map(), global_position)
	if not ready:  # the map may still answer with the last level's paths (#550): straight there
		agent_next = global_position
		path = PackedVector3Array()
	elif not proxied:
		var proxy := reach_proxy(path, _agent.is_target_reachable(), _agent.get_final_position(), goal, global_position, ready)
		if proxy != Vector3.INF:
			_unreachable_goal = goal
			_reachable_proxy = proxy
			_unreachable_until = now + UNREACHABLE_HOLD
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
	var fall := 0.0 if is_on_floor() else velocity.y - FALL_GRAVITY * delta  # storeys: off an edge, he falls
	velocity = dir * speed
	velocity.y = fall
	velocity *= _step_k  # a step that covers several ticks (think_hz) goes that much further
	move_and_slide()
	velocity /= _step_k
	if dir.length_squared() > 0.01:
		_face(global_position + dir, delta)



## Pure: where to steer, from the agent's next path point. The agent only moves
## past a point once within path_desired_distance in 3D, and path points sit
## about 0.5 m above our feet, so standing on one it can still report it as
## "next" (K11). Then steer for the point after it instead of straight at the
## goal, which walks into walls. `index` is the current path index.
## The index we'd skipped on to, only if it still names the same point: the
## agent repaths as we move, and a new path numbers its points differently (a
## stale index jittered a guard in a doorway, found building the big bank, #259).
static func resume_index(path: PackedVector3Array, skip_to: int, skip_point: Vector3) -> int:
	if skip_to >= 0 and skip_to < path.size() and path[skip_to].is_equal_approx(skip_point):
		return skip_to
	return -1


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


## First free player inside the vision cone with nothing solid in the way.
func _visible_player(free_players: Array[Node3D]) -> Node3D:
	for p in free_players:
		if can_spot(p):
			return p
	return null


## Could this guard spot player `p` right now (and so fill its meter on them)?
## The same rules on every peer, so the HUD's detection arcs (#225) match:
## casing customers in public don't count, crouching shortens the range, and
## walls and smoke block the view.
func can_spot(p: Node3D) -> bool:
	if not is_inside_tree() or heist.spot_factor(p) <= 0.0:
		return false  # casing: an unmasked customer in public
	var eye := global_position + Vector3(0, 1.6, 0)
	var forward := -global_basis.z
	forward.y = 0.0
	# Stealth movement (audit P1): crouched you're lower and harder to pick out.
	var low: bool = p.get("crouching") == true
	var target := p.global_position + Vector3(0, 0.7 if low else 1.2, 0)
	var to := target - eye
	var reach: float = heist.level.spot_reach(p) if heist.level != null and heist.level.has_method("spot_reach") else 1.0  # a dye pack; a hiding place (Grand Bank)
	if to.length() > _view_range() * (CROUCH_VIEW if low else 1.0) * reach:
		return false
	if rad_to_deg(forward.angle_to(Vector3(to.x, 0, to.z))) > VIEW_HALF_ANGLE:
		return false
	if not Storey.in_vertical_view(eye, target):
		return false  # straight up or down an atrium: out of his view
	if heist.smoke_blocks(eye, target):
		return false
	var query := PhysicsRayQueryParameters3D.create(eye, target, DoorSwing.SIGHT_MASK)
	return get_world_3d().direct_space_state.intersect_ray(query).is_empty()


## First body (out cold or tied, not this guard) in the cone with a clear view.
func _visible_body() -> Node3D:
	for b in heist.get_bodies():
		var at: Vector3 = heist.body_position(b) if heist.has_method("body_position") else b.global_position
		if b != self and sees(at + Vector3(0, 0.4, 0)):  # a limp body where it lies (#409)
			return b
	return null


## His view's reach (m): his own scale, and on his toes after a guard found
## Heisting for Dummies (heist.guard_view_boost, #470).
func _view_range() -> float:
	return VIEW_RANGE * view_scale * (heist.guard_view_boost() if heist != null and heist.has_method("guard_view_boost") else 1.0)


## Can this guard see `point` (cone, range, no smoke or wall in the way)?
func sees(point: Vector3) -> bool:
	if not is_inside_tree():
		return false
	var eye := global_position + Vector3(0, 1.6, 0)
	var forward := -global_basis.z
	forward.y = 0.0
	var to := point - eye
	if to.length() > _view_range() or rad_to_deg(forward.angle_to(Vector3(to.x, 0, to.z))) > VIEW_HALF_ANGLE:
		return false
	if not Storey.in_vertical_view(eye, point):
		return false
	if heist.smoke_blocks(eye, point):
		return false
	return get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(eye, point, DoorSwing.SIGHT_MASK)).is_empty()


static func _flat(v: Vector3) -> Vector2:
	return Vector2(v.x, v.z)


static func _mat(color: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	return m


## Settings > graphics quality (Phase 9): Low turns the flashlight's shadow off.
func apply_quality(q: Dictionary) -> void:
	torch_shadow_ok = q.get("sun_shadows", true)
	if _light != null:
		_light.shadow_enabled = torch_shadow_ok and _torch_near


## The quality setting allows the torch's shadow; and (the Grand Bank's
## GBDistricts, #353) this guard is one of the few nearest the camera: every
## shadowed torch redraws the walls round it, and thirty of them don't fit.
var torch_shadow_ok := true
var _torch_near := true


func set_torch_shadow(near: bool) -> void:
	_torch_near = near
	if _light != null:
		_light.shadow_enabled = torch_shadow_ok and near
