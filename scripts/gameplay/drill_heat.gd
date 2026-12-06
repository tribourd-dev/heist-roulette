class_name DrillHeat
extends Node
## The thermal drill misbehaves (tools with personality). A child of heist.gd.
##
## Drilling the vault door or a thin wall (DrillWall) is a hold the host runs
## ("hold_action": the player's machine only says "I started" and "I let go").
## While it runs the drill heats up (HEAT_RATE a second, on a 0..1 meter);
## let go and it cools (COOL_RATE). From RED up it bucks: the driller's view
## shakes, sparks fly and guards hear it from further off (RED_RADIUS instead
## of HUM_RADIUS). Kept in the red for RED_LIMIT seconds it jumps off the
## work: a clatter (CLATTER_RADIUS), the drill lands a couple of metres away
## to be picked up again, and the job loses JUMP_PENALTY seconds. Progress is
## otherwise kept, per target, until Play again.
##
## A teammate can brace it: holding E on the same target while someone drills
## makes it heat BRACE_FACTOR as fast.
##
## A job is WORK seconds of drilling. Easing off in time, that is about 9 s;
## holding E through two jump-offs, about 17 s with the walks to fetch it.
##
## Host-authoritative: progress, heat and the jump-off are worked out here on
## the host, every tick, from who really stands there with the drill. `jobs`
## is synced so every peer can draw the meter, the sparks and the shake.
## Scripted actors (dev runs, the tutorial's bots) have no screen to watch the
## meter on: they drill straight through with a plain request_interact.
##
## A target may set its own job length (`drill_work`, seconds: High Street's
## vault floor, #830) and its own reach (its `_in_range`, as Obstacle's: the
## same 4.5 m on the same floor unless it says otherwise).

const NetUtil := preload("res://scripts/net_util.gd")

const WORK := 7.5            # seconds of drilling for one job
const HEAT_RATE := 0.25      # heat per second while drilling (red after 3 s)
const BRACE_FACTOR := 0.5    # braced by a teammate: heats this many times as fast
const COOL_RATE := 0.8       # heat lost per second while nobody drills
const RED := 0.75            # the red zone starts here
const RED_LIMIT := 1.5       # seconds of drilling in the red before it jumps off
const JUMP_PENALTY := 2.0    # seconds of progress a jump-off costs
const HUM_RADIUS := 4.0      # guards hear a running drill this close (walls muffle it)
const RED_RADIUS := 12.0     # ... and a bucking one from here, through walls
const CLATTER_RADIUS := 14.0 # the jump-off
const NOISE_EVERY := 1.0     # seconds between a running drill's noises
const JUMP_SPEED := 4.0      # how hard it skitters off (lands about 2 m away)
const JUMP_LIFT := 3.0
const RANGE := 4.5           # heist.gd's INTERACT_RANGE + 1
const PUBLISH_EVERY := 0.1   # seconds between syncs of a running job
const SPARK_EVERY := 0.18    # seconds between spark bursts in the red

var heist: Node

## Synced: target -> {p: seconds drilled, h: heat 0..1, by: the driller's peer
## id (0 = nobody), brace: the bracer's (0 = nobody)}.
var jobs := {}

## Host: target -> {p, h, red_t, by, brace, noise_t}.
var _state := {}
var _publish_t := 0.0
var _spark_t := 0.0
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	NetUtil.add_sync(self, [".:jobs"])


## Host: a fresh heist.
func reset() -> void:
	_state.clear()
	jobs = {}


# --- Pure rules (unit-tested) -------------------------------------------------------

## One tick of a job. `p` seconds drilled, `h` heat, `red_t` seconds spent
## drilling in the red. Returns {p, h, red_t, jumped, done}.
## `stuck`: a lemon drill stuck at full heat doesn't cool (#336).
static func step(p: float, h: float, red_t: float, drilling: bool, braced: bool, delta: float, stuck := false, work := WORK) -> Dictionary:
	var out := {"p": p, "h": h, "red_t": red_t, "jumped": false, "done": false}
	if not drilling:
		out.h = h if stuck else maxf(0.0, h - COOL_RATE * delta)
		out.red_t = maxf(0.0, red_t - 2.0 * delta)
		return out
	out.p = p + delta
	out.h = minf(1.0, h + HEAT_RATE * (BRACE_FACTOR if braced else 1.0) * delta)
	if out.p >= work:
		out.done = true
		return out
	if out.h >= RED:
		out.red_t = red_t + delta
		if out.red_t >= RED_LIMIT:
			out.jumped = true
			out.p = maxf(0.0, out.p - JUMP_PENALTY)
			out.red_t = 0.0
	else:
		out.red_t = maxf(0.0, red_t - 2.0 * delta)
	return out


static func in_red(h: float) -> bool:
	return h >= RED


## Seconds a job takes for someone who holds for `hold` seconds and rests for
## `rest`, over and over, with `fetch` seconds lost to each jump-off (tests,
## tuning). Gives up after 120 s.
static func time_for(hold: float, rest: float, fetch: float, braced := false) -> float:
	var s := {"p": 0.0, "h": 0.0, "red_t": 0.0}
	var t := 0.0
	var phase := 0.0
	var away := 0.0
	var dt := 1.0 / 60.0
	while t < 120.0:
		var drilling := away <= 0.0 and (rest <= 0.0 or fmod(phase, hold + rest) < hold)
		var r := step(s.p, s.h, s.red_t, drilling, braced, dt)
		s = {"p": r.p, "h": r.h, "red_t": r.red_t}
		t += dt
		if away > 0.0:
			away -= dt
		else:
			phase += dt
		if r.done:
			return t
		if r.jumped:
			away = fetch
			phase = 0.0
	return t


# --- Offers (every peer) ------------------------------------------------------------

## Is `target` something this module drills, and still shut?
func is_target(target: String) -> bool:
	if heist == null or heist.level == null:
		return false
	var o = heist.level.obstacles.get(target)
	if o == null:
		return false
	if target == "vault":
		return not heist.vault_open
	return o is DrillWall and not o.open


## Seconds of drilling `target` takes: its own `drill_work`, else WORK.
func work_of(target: String) -> float:
	var o = heist.level.obstacles.get(target) if heist != null and heist.level != null else null
	var w = o.get("drill_work") if o != null else null
	return float(w) if w != null and float(w) > 0.0 else WORK


## What holding E on `target` offers `peer` ({} = not a drill job, or done).
func offer(target: String, peer: int) -> Dictionary:
	if not is_target(target):
		return {}
	var vault := target == "vault"
	var driller := int(jobs.get(target, {}).get("by", 0))
	if driller != 0 and driller != peer:
		return {"prompt": "Brace the drill (it heats slower)", "time": 1.0, "hold_action": "brace:" + target}
	if heist.carried_tool(peer) != "drill":
		if vault:
			return {"prompt": "Needs a thermal drill", "time": 0.0, "info_only": true}
		return {"prompt": "A thin wall: a thermal drill would get through", "time": 0.0, "info_only": true}
	var out := {"prompt": "Drill through the wall", "time": work_of(target), "hold_action": "drill:" + target, "tool": "drill",
		"hint": "It runs hot: ease off before it bucks"}
	if vault:
		out.merge({"prompt": "Drill the vault door"}, true)
	return out


## What the HUD shows `peer` while their hold runs: {} when it isn't running
## (refused, finished, jumped off), else {prompt, progress, gauge, [tool]}.
func hold_status(peer: int) -> Dictionary:
	for target: String in jobs:
		var j: Dictionary = jobs[target]
		var drilling: bool = int(j.get("by", 0)) == peer
		if not drilling and int(j.get("brace", 0)) != peer:
			continue
		var h := float(j.get("h", 0.0))
		var out := {"prompt": "Bracing the drill…", "progress": clampf(float(j.get("p", 0.0)) / work_of(target), 0.0, 1.0),
			"gauge": {"needle": h, "lo": RED, "hi": 1.0, "hot": true}}
		if drilling:
			out.merge({"prompt": "Drilling… watch the heat", "tool": "drill"}, true)
			if in_red(h):
				out.merge({"prompt": "It's bucking! Ease off!"}, true)
		return out
	return {}


## Is `peer` a scripted actor (a dev run's host, a tutorial bot)? They drill
## straight through with request_interact: nobody is watching a meter.
func scripted(peer: int) -> bool:
	if Network.is_bot(peer):
		return true
	var dev: bool = Network.dev_heist_run or Network.dev_tools_run or Network.dev_stealth_run \
		or Network.dev_tutorial_run or Network.dev_job_run or Network.dev_route_run or Network.dev_assault_run
	return dev and peer == multiplayer.get_unique_id()


# --- Host ---------------------------------------------------------------------------

## Host: `peer` started holding E ("drill:<target>" or "brace:<target>").
func start(peer: int, kind: String) -> void:
	if not multiplayer.is_server() or heist == null or not heist.is_active():
		return
	var parts := kind.split(":", true, 1)
	if parts.size() != 2:
		return
	var target := parts[1]
	stop(peer)  # one hold at a time
	if offer(target, peer).get("hold_action", "") != kind or not _can_reach(peer, target):
		return
	var st: Dictionary = _state_of(target)
	if parts[0] == "drill":
		if not heist.carried_tool(peer) == "drill" or int(st.by) != 0:
			return
		st.by = peer
	elif int(st.by) != 0:
		st.brace = peer
	_publish()


## Host: `peer` let go.
func stop(peer: int) -> void:
	var changed := false
	for target: String in _state:
		var st: Dictionary = _state[target]
		if int(st.by) == peer:
			st.by = 0
			st.brace = 0
			changed = true
		elif int(st.brace) == peer:
			st.brace = 0
			changed = true
	if changed:
		_publish()


## Host: a scripted actor drills `target` straight through. False if they may not.
func finish_scripted(target: String, peer: int) -> bool:
	if not multiplayer.is_server() or not scripted(peer) or not is_target(target):
		return false
	if heist.carried_tool(peer) != "drill" or not _can_reach(peer, target):
		return false
	_finish(target, peer)
	return true


func _state_of(target: String) -> Dictionary:
	if not _state.has(target):
		_state[target] = {"p": 0.0, "h": 0.0, "red_t": 0.0, "by": 0, "brace": 0, "noise_t": 0.0}
	return _state[target]


func _target_pos(target: String) -> Vector3:
	return (heist.level.obstacles[target] as Node3D).global_position


func _can_reach(peer: int, target: String) -> bool:
	var p: Node3D = heist.get_player(peer)
	if p == null or not heist.can_act(peer) or not heist.move_ok(peer):
		return false
	var o = heist.level.obstacles.get(target)
	if o != null and o.has_method("_in_range"):
		return o._in_range(p.global_position)  # Obstacle's: the same RANGE on the same floor, unless the target says
	return Storey.near(p.global_position, _target_pos(target), RANGE)


func _physics_process(delta: float) -> void:
	if heist == null or not multiplayer.is_server():
		return
	if not heist.is_active():
		if not _state.is_empty():
			for st: Dictionary in _state.values():
				st.by = 0
				st.brace = 0
			_publish()
		return
	host_step(delta)


## Host: one tick of every job (public for tests).
func host_step(delta: float) -> void:
	var changed := false
	var running := false
	for target: String in _state.keys():
		var st: Dictionary = _state[target]
		if not is_target(target):
			_state.erase(target)  # opened some other way (the teller, a keyholder)
			changed = true
			continue
		if int(st.by) != 0 and (heist.carried_tool(int(st.by)) != "drill" or not _can_reach(int(st.by), target) 				or _no_power()):
			st.by = 0
			changed = true
		if int(st.brace) != 0 and (int(st.by) == 0 or not _can_reach(int(st.brace), target)):
			st.brace = 0
			changed = true
		var drilling: bool = int(st.by) != 0
		if not drilling and float(st.h) <= 0.0:
			continue
		running = true
		var lemons = heist.get_lemons() if heist.has_method("get_lemons") else null
		var stuck: bool = lemons != null and lemons.drill_stuck(target, float(st.h), delta, drilling)
		var r := step(st.p, st.h, st.red_t, drilling, int(st.brace) != 0, delta, stuck, work_of(target))
		st.p = r.p
		st.h = r.h
		st.red_t = r.red_t
		if drilling:
			st.noise_t = float(st.noise_t) - delta
			if st.noise_t <= 0.0:
				st.noise_t = NOISE_EVERY
				var red := in_red(st.h)
				heist.make_noise(_target_pos(target), RED_RADIUS if red else HUM_RADIUS, red)
		if r.done:
			_finish(target, int(st.by))
			changed = true
		elif r.jumped:
			_jump(target, st)
			changed = true
	_publish_t += delta
	if changed or (running and _publish_t >= PUBLISH_EVERY):
		_publish()


## Host: it bucked itself off the work: the drill flies a couple of metres.
func _jump(target: String, st: Dictionary) -> void:
	var by := int(st.by)
	st.by = 0
	st.brace = 0
	var p: Node3D = heist.get_player(by)
	var item = heist.carried_item(by)
	var at := _target_pos(target)
	print("[heist] the drill jumped off %s (%.1f s of %.1f kept)" % [target, st.p, work_of(target)])
	if p != null and item != null:
		var away := p.global_position - at
		away.y = 0.0
		away = away.normalized() if away.length() > 0.05 else Vector3.BACK
		away = away.rotated(Vector3.UP, _rng.randf_range(-1.0, 1.0))
		item.launch(p.global_position + Vector3(0, 1.0, 0), away * JUMP_SPEED + Vector3.UP * JUMP_LIFT)
	heist.heist_event.emit("drill_jumped", {"by": by, "target": target})
	heist.make_noise(at, CLATTER_RADIUS)


func _finish(target: String, by: int) -> void:
	_state.erase(target)
	if target == "vault":
		heist.vault_open = true
		print("[heist] vault cracked")
		heist.heist_event.emit("vault_cracked", {"by": by})
	else:
		(heist.level.obstacles[target] as DrillWall).drilled_through(by)
	_publish()


func _publish() -> void:
	_publish_t = 0.0
	var out := {}
	for target: String in _state:
		var st: Dictionary = _state[target]
		out[target] = {"p": snappedf(st.p, 0.05), "h": snappedf(st.h, 0.01), "by": int(st.by), "brace": int(st.brace)}
	if out != jobs:
		jobs = out


# --- Every peer: sparks and the shake ------------------------------------------------

func _process(delta: float) -> void:
	if heist == null or jobs.is_empty() or heist.level == null:
		return
	_spark_t -= delta
	var me := multiplayer.get_unique_id()
	for target: String in jobs:
		var j: Dictionary = jobs[target]
		var by := int(j.get("by", 0))
		if by == 0 or not in_red(float(j.get("h", 0.0))) or not heist.level.obstacles.has(target):
			continue
		var level := inverse_lerp(RED, 1.0, float(j.h))
		if by == me or int(j.get("brace", 0)) == me:
			_shake(me, 0.5 + 0.5 * level)
		if _spark_t <= 0.0:
			_sparks(target, by)
	if _spark_t <= 0.0:
		_spark_t = SPARK_EVERY


func _shake(peer: int, amount: float) -> void:
	var p: Node = heist.get_player(peer)
	var feel := p.get_node_or_null("CameraFeel") as CameraFeel if p != null else null
	if feel != null:
		feel.drill_shake = maxf(feel.drill_shake, amount)


func _sparks(target: String, by: int) -> void:
	var vfx := heist.get_node_or_null("Vfx") as Vfx
	var p: Node3D = heist.get_player(by)
	if vfx == null or p == null:
		return
	var at := _target_pos(target)
	var flat := p.global_position - at
	flat.y = 0.0
	var pos := at + flat.normalized() * 0.4 if flat.length() > 0.05 else at
	pos.y = p.global_position.y + 1.1
	vfx.burst("sparks", pos)


## A power cut (bank nights) stops the drill mid-hold, like any electric tool.
func _no_power() -> bool:
	return heist.has_method("powered") and bool(heist.powered({"prompt": "drill", "tool": "drill"}).get("info_only", false))
