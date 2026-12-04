class_name BodyMotionScenario
extends RefCounted
## The `body_motion` scenario (the jiggle, 2026-12-03): measures how much the
## cartoon bodies squash and jiggle in the real game. A stand-in crew member is
## moved the way a remote player's copy is (snapshots at the network's send
## rate through its NetInterp): up and down the staff stairs, a jump, a walk
## with stops, guards and cameras on hold. Then the guards are let go and every
## guard and civilian is watched going about the bank from the public hall.
## Squash = the squash spring's depth (0.2 = the torso a fifth shorter than its
## pose wants; windowed it's exactly the torso's scale over its eased scale).

const NetUtil := preload("res://scripts/net_util.gd")
const HeistScript := preload("res://scripts/gameplay/heist.gd")
const BOT := 4243
## The worst squash a landing may give (the spring's design: about 0.13).
const LAND_MAX := 0.2
## A stop's little jiggle, at most (the spring's design: about 0.04).
const STOP_MAX := 0.06


static func run(r: ScenarioRunner) -> void:
	if not await Scenarios.host_from_menu(r):
		return
	Network.bot_ids.append(BOT)
	r.get_tree().current_scene.spawn_bot(BOT)
	await r.wait(0.3)
	var ok := await Scenarios.start_heist_at_van(r)
	if ok:
		await _measure(r)
	Network.bot_ids.erase(BOT)


static func _measure(r: ScenarioRunner) -> void:
	var h := r.heist()
	for n: Node in h.level.guards + h.level.cameras:
		n.process_mode = Node.PROCESS_MODE_DISABLED
	var bot := r.player().get_parent().get_node_or_null(str(BOT)) as Node3D
	var crew := bot.get_node_or_null("ToonCrew") as ToonCrew if bot != null else null
	r.check("the stand-in crew member has a cartoon body", true, crew != null)
	if crew == null:
		return
	var body := crew.toon
	var up := Scenarios._mx(r, Vector3(BankLevel.STAIR_UP_X, 0.05, -13.2))
	var foot := Scenarios._mx(r, Vector3(BankLevel.STAIR_UP_X, 0.05, -14.6))
	var top := Scenarios._mx(r, Vector3(BankLevel.STAIR_UP_X, BankLevel.UP + 0.05, -19.8))
	# Watch from the foot of the stairs, so the kit poses every frame (ToonKitSkin.NEAR).
	r.player().global_position = Scenarios._mx(r, Vector3(BankLevel.STAIR_UP_X + 0.4, 0.1, -11.0))
	await r.aim_at(foot + Vector3(0, 1.5, 0))
	r.note("frame rate: %d fps (%s)" % [Engine.get_frames_per_second(), DisplayServer.get_name()])
	var w := Watch.new(bot, body)
	await w.teleport(r, up)
	# Stairs: up at a walk (4.5 m/s), down at a sprint (7 m/s), each pausing at the end.
	var before := body.landings
	await w.go(r, [foot, top], 4.5)
	var climb := w.take()
	await w.hold(r, 0.8)
	w.take()  # the stop at the top
	await w.go(r, [foot, up], 7.0)
	var descent := w.take()
	await w.hold(r, 0.8)
	var stairs_landings := body.landings - before
	r.note("stairs: squash on the way up %.3f, on the way down %.3f, landings %d" % [climb, descent, stairs_landings])
	r.check("up and down the stairs: no landing", 0, stairs_landings)
	r.check("on the stairs: no squash", "<0.01", snappedf(maxf(climb, descent), 0.001), maxf(climb, descent) < 0.01)
	await r.shot("stairs")
	# A jump in place (the player's JUMP_VELOCITY and GRAVITY), and the landing.
	before = body.landings
	w.take()
	await w.jump(r, up)
	await w.hold(r, 0.07)  # about the deepest of the squash
	await r.shot("landing")
	await w.hold(r, 0.8)
	var land := w.take()
	r.note("jump: landing squash %.3f" % land)
	r.check("a jump: one landing", 1, body.landings - before)
	r.check("a landing squashes, but not flat", "0.05..%.2f" % LAND_MAX, snappedf(land, 0.001), land > 0.05 and land <= LAND_MAX)
	# Walk 3 m and stop, three times.
	var at := up
	var worst_stop := 0.0
	for i in 3:
		var to := at + Vector3(3.0 if i % 2 == 0 else -3.0, 0, 0)
		await w.go(r, [to], 4.5)
		w.take()
		await w.hold(r, 1.0)
		worst_stop = maxf(worst_stop, w.take())
		at = to
	r.note("stops: worst squash %.3f" % worst_stop)
	r.check("stopping is a little jiggle", "<=%.2f" % STOP_MAX, snappedf(worst_stop, 0.001), worst_stop <= STOP_MAX)
	# Every guard and civilian going about the bank for a while (cameras still
	# off), watched from the public hall.
	r.player().global_position = Vector3(0, 0.1, -2.0)
	await w.teleport(r, Vector3(1.2, 0.05, -2.0))  # the stand-in too: nobody left in the staff area
	for g: Node in h.level.guards:
		g.process_mode = Node.PROCESS_MODE_INHERIT
	var npcs: Array[ToonBody] = []
	for n in h.get_guards() + h.get_civilians():
		if n.get("npc_body") is ToonBody:
			npcs.append(n.npc_body)
	var npc_worst := 0.0
	var kicks := 0
	var was := {}
	var t := 0.0
	while t < 12.0:
		await r.get_tree().process_frame
		t += r.get_process_delta_time()
		for b in npcs:
			if not is_instance_valid(b):
				continue
			npc_worst = maxf(npc_worst, Watch.depth(b))
			var kicked := absf(b.juice()) > 0.0
			if kicked and not was.get(b, false):
				kicks += 1
			was[b] = kicked
	var per_min := kicks / maxf(npcs.size(), 1) * 60.0 / 12.0
	r.note("NPCs: %d watched 12 s, worst squash %.3f, %d squash kicks (%.1f per body per minute)" % [npcs.size(), npc_worst, kicks, per_min])
	r.check("guards and civilians going about: worst squash", "<=%.2f" % STOP_MAX, snappedf(npc_worst, 0.001), npc_worst <= STOP_MAX)
	r.check("the heist is still quiet (what was watched was a calm bank)", true, h.state == HeistScript.State.CASING)


## Drives the stand-in's position the way the network does (snapshots at the
## send rate into its NetInterp, rendered 100 ms behind) and records the
## deepest squash since the last take().
class Watch:
	var bot: Node3D
	var body: ToonBody
	var pos := Vector3.ZERO
	var worst := 0.0
	var _send_in := 0.0

	func _init(b: Node3D, tb: ToonBody) -> void:
		bot = b
		body = tb

	## How deep the squash is (0..1): the torso this far below its eased height.
	static func depth(b: ToonBody) -> float:
		return maxf(b.juice(), 0.0)

	func take() -> float:
		var x := worst
		worst = 0.0
		return x

	func _step(r: ScenarioRunner, dt: float) -> void:
		_send_in -= dt
		if _send_in <= 0.0:
			_send_in += NetUtil.MOVE_EVERY
			bot.set("net_position", pos)
			bot.call("_on_synchronized_at", float(Time.get_ticks_msec()))
		await r.get_tree().process_frame
		worst = maxf(worst, depth(body))

	func teleport(r: ScenarioRunner, to: Vector3) -> void:
		pos = to
		bot.global_position = to
		await hold(r, 1.0)
		take()

	func hold(r: ScenarioRunner, seconds: float) -> void:
		var t := 0.0
		while t < seconds:
			var dt := r.get_process_delta_time()
			await _step(r, dt)
			t += dt

	func go(r: ScenarioRunner, points: Array, speed: float) -> void:
		for p: Vector3 in points:
			while pos.distance_to(p) > 0.01:
				var dt := r.get_process_delta_time()
				pos = pos.move_toward(p, speed * dt)
				await _step(r, dt)

	func jump(r: ScenarioRunner, at: Vector3) -> void:
		var vy: float = load("res://scripts/gameplay/player.gd").JUMP_VELOCITY
		var g: float = load("res://scripts/gameplay/player.gd").GRAVITY
		pos = at
		var y := 0.0
		while true:
			var dt := r.get_process_delta_time()
			vy -= g * dt
			y += vy * dt
			if y <= 0.0:
				break
			pos = at + Vector3(0, y, 0)
			await _step(r, dt)
		pos = at
