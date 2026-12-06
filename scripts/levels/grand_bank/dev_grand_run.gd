extends Node
## --dev-grand-run[=CREW] (Grand Bank stage 6, #356): a scripted full run of the
## Head Office at the players' real speeds, by a crew of CREW (default 3; the
## host's player plus tutorial-style bots), to measure how long a careful run
## takes and what it takes home.
##
## What it plays (heist time, not wall time; Engine.time_scale is left alone):
## 1. Casing (CASE_S): everyone walks in through the revolving door as a
##    customer, round the hall and up to the mezzanine, and back to the van.
## 2. The way in: the planner (plan()) picks tonight's cheapest of the twelve
##    ways in from the layout (shortcuts left open, the renovation, the
##    night...), and the crew walks its path at walking, crawling, climbing
##    and dropping speeds. At every gate on it (its own and the vault's six
##    layers) the first one there holds for the gate's answer (GATE_S); the
##    time lock waits for its window (or, if the next is more than
##    TIMELOCK_WAIT s off or never, the drill on the gate: 14 s); the man-trap
##    is jammed for a minute at a time; the vault door takes its lock's answer
##    and then the wheel, two-handed if two are there (4 s) or alone (12 s).
## 3. The vault: the cage opened, then trips: each crew member takes one piece
##    (a bag or a bar, $5,000) out of the vault by the long way out (the front
##    path, backwards: stairs, no ladders with loot) at carrying speed, into
##    the van, and walks back in. They keep going until the take is over the
##    score line and the bank has closed (minute 12: the night guards come on),
##    or the vault's empty; solo, until the solo line plus a piece.
## 4. Everyone in the van: it leaves.
##
## The guards walk their rounds (#429): the crew is careful (the "Careful"
## section below). It starts unmasked as customers and masks up out of sight at
## its first gate; it waits in cover for a guard who'd see the way on, backs
## off from one who can see it, throws a coin past one who keeps it in view,
## then stalks him and takes him down from behind (tied and dragged out of
## every round's sight), and after that slips past when his back's turned. A
## bot can't sneak like a person, so the guards' own sight and body rules
## skip the crew and its stashed bodies ("dev_unseen"); the run watches with
## their eyes instead and counts close calls (someone in a guard's view for
## CLOSE_CALL_S). Staff, customers and cameras stay parked. Tools are not
## fetched: a gate's hold time stands for its answer. Prints "[grand-run] ..." lines and ends
## "[grand-run] done: crew N, way in X, M:SS heist time, take $T, line $L, met=..",
## then quits when headless.

const PlayerScript := preload("res://scripts/gameplay/player.gd")
const HeistScript := preload("res://scripts/gameplay/heist.gd")
const GuardScript := preload("res://scripts/gameplay/guard.gd")
const DevWalkRun := preload("res://scripts/gameplay/dev_walk_run.gd")
const BOTS: Array[int] = [9101, 9102, 9103]
const BOT_NAMES := {9101: "Rook", 9102: "Ace", 9103: "Mouse"}
const CASE_ROUTE: Array[Vector3] = [Vector3(0, 0, 3), Vector3(0, 0, 1), Vector3(0, 0, -2), Vector3(-3, 0, -8), Vector3(-6.8, 0, -13),
	Vector3(-6.8, 3.7, -2), Vector3(0, 3.7, -2), Vector3(6.8, 3.7, -2), Vector3(6.8, 0, -13), Vector3(3, 0, -8), Vector3(0, 0, -2),
	Vector3(0, 0, 1), Vector3(0, 0, 4.6)]
## Seconds an answer takes at each gate (the layers' and the ways in's own
## holds, from their scripts); unlisted: DEFAULT_GATE_S.
const GATE_S := {
	"teller_gate_e": 4.0, "day_gate": 6.0, "mantrap_out": 3.0, "mantrap_in": 0.0, "bullion_cage": 2.0,
	"deposit_grille": AppointmentGrille.APPOINTMENT_TIME, "cellar_hatch": 1.5, "cellar_wall": 14.0, "mail_door": 4.0, "kitchen_door": 2.0,
	"staff_door": 3.0, "roller_door": 8.0, "hoist_gate": 2.0, "dock_door": 4.0, "escape_flight": 0.6,
	"escape_window": 3.0, "skylight_trd": 3.0, "bulkhead": 3.0, "stair_a_chain": 2.0, "kiosk_gate": 2.0,
	"tunnel_grille": 2.0, "timelock_gate": 14.0,
}
const DEFAULT_GATE_S := 4.0
const LOCK_S := {"dial": 10.0, "thermal": 14.0, "keys": 6.0}
const WHEEL_TWO := 4.0
const WHEEL_ALONE := 12.0
const TIMELOCK_WAIT := 120.0
const CLOSING_AT := 720.0  # BankClock: minute 12
const PIECE := 5000
const ONE := 3.7

var _heist: Node
var _lvl: GrandBankLevel
var crew := 3
var ids: Array[int] = []
var _busy := {}  # gate id -> who's opening it
var _done_gates := {}
var _walked := {}  # id -> metres
var _trips := 0
var _claimed := {}
var _approach := {}
var _finished := 0


static func start(parent: Node, heist: Node, crew_size: int) -> void:
	var run: Node = load("res://scripts/levels/grand_bank/dev_grand_run.gd").new()
	run.name = "DevGrandRun"
	run._heist = heist
	run.crew = clampi(crew_size, 1, 4)
	parent.add_child(run)
	run._run.call_deferred()


func _now() -> float:
	return float(_heist.heist_seconds)


func _wait(seconds: float) -> void:
	var until := _now() + seconds
	while _now() < until:
		await get_tree().physics_frame


func _say(id: int, text: String) -> void:
	var t := int(_now())
	@warning_ignore("integer_division")
	print("[grand-run] %d:%02d %s %s" % [t / 60, t % 60, BOT_NAMES.get(id, "Host"), text])


func _run() -> void:
	for i in 10:
		await get_tree().physics_frame
	if _heist.level_id != "grand_bank":
		print("[grand-run] done: not the Grand Bank (use --level=grand_bank)")
		return
	ids = [1]
	var game := get_parent()
	for k in crew - 1:
		var id := BOTS[k]
		Network.bot_ids.append(id)
		Network.bot_names[id] = BOT_NAMES[id]
		if game.has_method("spawn_bot"):
			game.spawn_bot(id)
		ids.append(id)
	for i in 10:
		await get_tree().physics_frame
	_heist.casing_enabled = true  # bare faces as customers, masks on at the first gate (a real run's rules)
	_heist.start_heist()  # builds the target first: on the ride only the van is built (#555)
	_lvl = _heist.level as GrandBankLevel
	for n in _heist.get_civilians() + _heist._cameras:
		n.process_mode = Node.PROCESS_MODE_DISABLED  # the guards walk their rounds (#429); staff and cameras stay parked
	while not _heist.is_active():
		await get_tree().physics_frame
	for id in ids:
		_body(id).global_position = _lvl._m(Vector3(-1.5 + ids.find(id) * 1.0, 0.1, 4.6))
		_body(id).set_physics_process(false)  # the run moves them (the host's own physics would push back off every pillar)
		_body(id).set_meta("dev_unseen", true)  # the guards' eyes are this run's own (_careful.close_calls), not the alarm's
	var plan := plan(_lvl, crew)
	_approach = plan.best
	_careful = DevCarefulCrew.new()
	_careful.name = "Careful"
	add_child(_careful)
	_careful.setup(_heist, _lvl, ids, "grand-run", _say, _walked)
	_careful.watching = true
	print("[grand-run] crew %d, layout %d, night %s, lock %s, way in: %s (planner: %s)" % [crew, _lvl.built_seed, _night_id(), _lvl.vault_door.lock,
		_approach.id, ", ".join(plan.ranked)])
	for id in ids:
		_member(id)  # each runs on its own; they meet at the gates
	while _finished < ids.size():
		await get_tree().physics_frame
		if not _heist.is_active() or _heist.is_alarm():
			var e := int(_now())
			@warning_ignore("integer_division")
			print("[grand-run] done: crew %d, way in %s, FAILED at %d:%02d, state=%s, alarm=%s: %s" % [crew, _approach.id, e / 60, e % 60,
				HeistScript.State.keys()[_heist.state], _careful.alarm_at, _heist.result_text])
			if DisplayServer.get_name() == "headless":
				get_tree().quit()
			return
	# Everyone's in the van: it leaves.
	var take: int = _heist.cash
	var line: int = _heist.score_line()
	_heist.request_interact("van")
	await get_tree().create_timer(0.5).timeout  # (heist time stops once they're away)
	var t := _now()
	var walked := PackedStringArray()
	for id in ids:
		walked.append("%s %.0f m" % [BOT_NAMES.get(id, "Host"), float(_walked.get(id, 0.0))])
	var hid := 0.0
	for id in ids:
		hid += float(_careful.hidden.get(id, 0.0))
	@warning_ignore("integer_division")
	print("[grand-run] done: crew %d, way in %s, %d:%02d heist time, take $%d, line $%d, met=%s, trips %d, state=%s, alarm=%s, hid %d s each, distractions %d, takedowns %d, slipped past %d, close calls %d (%d s in view) (walked: %s)" % [
		crew, _approach.id, int(t) / 60, int(t) % 60, take, line, take >= line, _trips, HeistScript.State.keys()[_heist.state],
		_careful.alarm_at, int(hid / maxf(1.0, ids.size())), _careful.distractions, _careful.takedowns, _careful.slips, _careful.close_calls, int(_careful.exposed), ", ".join(walked)])
	if DisplayServer.get_name() == "headless":
		await get_tree().create_timer(1.0).timeout
		get_tree().quit()  # a measurement: done is done (windowed, the results screen stays up)


func _night_id() -> String:
	var n = _heist.get_nights() if _heist.has_method("get_nights") else null
	return n.night_id() if n != null and n.night_id() != "" else "none"


func _body(id: int) -> Node3D:
	return _heist.get_player(id)


func _act(id: int, f: Callable) -> void:
	if id == 1:
		f.call()
	else:
		Network.act_as_bot(id, f)


# --- One crew member ---------------------------------------------------------------------------

func _member(id: int) -> void:
	var stagger := ids.find(id) * 1.2
	await _wait(stagger)
	# 1. Casing.
	await _walk(id, CASE_ROUTE, PlayerScript.WALK_SPEED)
	if id == 1:
		_say(id, "cased the hall and the mezzanine")
	# 2. The way in.
	await _walk_approach(id, _approach.path)
	if id == 1:
		_say(id, "in the vault by way of %s" % _approach.id)
	# The cage.
	await _open_gate(id, "bullion_cage")
	# 3. Trips.
	var out_path := _exit_path()
	while true:
		var enough: bool = _heist.cash >= _heist.score_line() + (PIECE if crew == 1 else 0) and (crew == 1 or _now() >= CLOSING_AT)
		if enough:
			break
		var piece := _claim(id)
		if piece == null:
			break
		await _walk(id, [Vector3(piece.global_position.x + 0.7, -7.4, piece.global_position.z)], PlayerScript.WALK_SPEED, false, true)
		_act(id, func() -> void: _heist.request_interact("item:" + piece.name))
		if _heist.carried_item(id) != piece:
			continue
		await _walk_path(id, out_path, true)
		_trips += 1
		_say(id, "secured %s: take $%d" % [piece.name, _heist.cash])
		enough = _heist.cash >= _heist.score_line() + (PIECE if crew == 1 else 0) and (crew == 1 or _now() >= CLOSING_AT)
		if enough:
			break
		var back := out_path.duplicate()
		back.reverse()
		await _walk_path(id, back, false)
	# 4. To the van and in.
	var p := _body(id).global_position
	if not _heist.in_van_zone(p):
		var back := _exit_path_from(id)
		await _walk_path(id, back, false)
	_finished += 1


## The next unclaimed piece in the vault: bags first, then the bars.
func _claim(id: int) -> Node3D:
	var best: Node3D = null
	for b in _lvl.bags:
		if not is_instance_valid(b) or b in _claimed or b.secured or b.carried_by != 0 or b.get("locked"):
			continue
		var n := String(b.name)
		if not (n.begins_with("VaultCash") or n.begins_with("GoldBar")):
			continue
		if best == null or (n.begins_with("VaultCash") and not String(best.name).begins_with("VaultCash")):
			best = b
	if best != null:
		_claimed[best] = id
	return best


# --- Walking ------------------------------------------------------------------------------------

## The way out with loot: the front path backwards (stairs, never a ladder),
## from the vault to the van zone.
func _exit_path() -> Array:
	var front: Array = []
	for a in _lvl.approaches():
		if a.id == "front":
			front = a.path.duplicate()
	front.reverse()
	front.append(Vector3(0, 0, 4.8))
	return front


## Back to the van from wherever `id` stands: in the vault, the way out; else straight.
func _exit_path_from(id: int) -> Array:
	var p := _body(id).global_position
	if p.y < -1.0:
		return _exit_path()
	return [Vector3(0, 0, 4.8)]


## Walk a declared path (unmirrored points, with "crouch"/"climb"/"drop" marks),
## opening the gates on it on the way in.
func _walk_approach(id: int, path: Array) -> void:
	var gates_at := _gates_on(path, _approach.get("gates", []) + _approach.get("layers", []))
	for i in range(1, path.size()):
		for g: String in gates_at.get(i, []):
			await _mask_up(id)  # the first gate: masks on, out of sight
			await _up_to(id, path[i - 1], path[i], g)
			await _open_gate(id, g)
		await _leg(id, path[i - 1], path[i], false)


## The way out and back in (the front path): its gates (the staff line and
## the vault's layers), opened on the way if they're shut.
func _walk_path(id: int, path: Array, carrying: bool) -> void:
	var front: Dictionary = {}
	for a in _lvl.approaches():
		if a.id == "front":
			front = a
	var gates_at := _gates_on(path, front.get("gates", []) + front.get("layers", []))
	for i in range(1, path.size()):
		for g: String in gates_at.get(i, []):
			if not _gate_open(g):
				await _up_to(id, path[i - 1], path[i], g)
				await _open_gate(id, g)
		await _leg(id, path[i - 1], path[i], carrying)


## Along the leg from `a` to `b` to just short of gate `g` (where you'd stand to open it).
func _up_to(id: int, a_item, b_item, g: String) -> void:
	var o = _lvl.obstacles.get(g)
	if o == null:
		return
	var a := _lvl._m(ApproachCheck.point_of(a_item))
	var b := _lvl._m(ApproachCheck.point_of(b_item))
	var at: Vector3 = (o as Node3D).global_position
	var ab := Vector2(b.x - a.x, b.z - a.z)
	var len := ab.length()
	if len < 0.1 or ApproachCheck.is_climb(b_item) or ApproachCheck.is_drop(b_item):
		return
	var t := clampf(Vector2(at.x - a.x, at.z - a.z).dot(ab) / len - 1.2, 0.0, len)
	if t < 0.3:
		return
	var stop := a.lerp(b, t / len)
	var crouch := ApproachCheck.is_crouch(a_item) or ApproachCheck.is_crouch(b_item)
	await _walk(id, [stop], PlayerScript.CROUCH_SPEED if crouch else PlayerScript.WALK_SPEED, false, true)


## Which gates (ids) stand on which leg of `path`: leg i runs from point i-1 to i.
func _gates_on(path: Array, gate_ids: Array) -> Dictionary:
	var out := {}
	for g: String in gate_ids:
		var o = _lvl.obstacles.get(g)
		if o == null or not o is Node3D:
			continue
		var at: Vector3 = (o as Node3D).global_position
		var best := -1
		var best_d := 1.6
		for i in range(1, path.size()):
			var a := _lvl._m(ApproachCheck.point_of(path[i - 1]))
			var b := _lvl._m(ApproachCheck.point_of(path[i]))
			var floor_y := at.y - 1.3  # a gate stands on its floor, its centre about 1.2-1.3 m up (a hatch lies in it)
			if absf(floor_y - a.y) > 1.4 and absf(floor_y - b.y) > 1.4 and absf(at.y - a.y) > 0.6 and absf(at.y - b.y) > 0.6:
				continue
			var d := _seg_dist(Vector2(at.x, at.z), Vector2(a.x, a.z), Vector2(b.x, b.z))
			if d < best_d:
				best_d = d
				best = i
		if best >= 0:
			(out.get_or_add(best, []) as Array).append(g)
	return out


static func _seg_dist(p: Vector2, a: Vector2, b: Vector2) -> float:
	var ab := b - a
	var t := clampf((p - a).dot(ab) / maxf(ab.length_squared(), 0.0001), 0.0, 1.0)
	return p.distance_to(a + ab * t)


## One leg at the right speed: walking (carrying), crawling, climbing, dropping.
func _leg(id: int, from_item, to_item, carrying: bool) -> void:
	var a := _lvl._m(ApproachCheck.point_of(from_item))
	var b := _lvl._m(ApproachCheck.point_of(to_item))
	if ApproachCheck.is_drop(to_item) and b.y < a.y - 1.0:
		await _wait(0.9)
		_place(id, b)
		return
	var speed := PlayerScript.CARRY_SPEED if carrying else PlayerScript.WALK_SPEED
	if ApproachCheck.is_crouch(from_item) or ApproachCheck.is_crouch(to_item):
		speed = PlayerScript.CROUCH_SPEED
	if ApproachCheck.is_climb(to_item) and absf(b.y - a.y) > 0.5:
		await _wait(absf(b.y - a.y) / Ladder.CLIMB_SPEED)
		_place(id, b)
		return
	await _walk(id, [b], speed, false, true)


## Walk `id` to level point `to` along the guards' navmesh (stairs included;
## doors aren't in it, so the path goes through them), at a walk.
func _nav_walk(id: int, to: Vector3) -> void:
	var map := _lvl.get_world_3d().navigation_map
	var from := NavigationServer3D.map_get_closest_point(map, _body(id).global_position)
	var path := NavigationServer3D.map_get_path(map, from, NavigationServer3D.map_get_closest_point(map, to), true)
	if path.is_empty():
		path = PackedVector3Array([to])
	if path.is_empty() or path[path.size() - 1].distance_to(to) > 2.0:
		# No navmesh path (a stand-off the mesh doesn't reach): the time a walk
		# round would take (1.4 times as the crow flies), then there.
		var d := _body(id).global_position.distance_to(to)
		_walked[id] = float(_walked.get(id, 0.0)) + d * 1.4
		await _wait(d * 1.4 / PlayerScript.WALK_SPEED)
		_place(id, to)
		return
	var pts: Array = []
	for p in path:
		pts.append(p)
	pts.append(to)
	await _walk(id, pts, PlayerScript.WALK_SPEED, false, true)


func _place(id: int, at: Vector3) -> void:
	var me := _body(id)
	if me != null:
		me.global_position = at + Vector3(0, 0.05, 0)


## The careful walking (#429) lives in DevCarefulCrew (shared with the High
## Street crew run since #621); these hand it on.
var _careful: DevCarefulCrew


func _walk(id: int, points: Array, speed: float, carry := false, mirrored_already := false) -> void:
	await _careful.walk(id, points, speed, carry, mirrored_already)


func _hold(id: int, seconds: float, as_masked := false) -> void:
	await _careful.hold(id, seconds, as_masked)


func _lurk(id: int) -> void:
	await _careful.lurk(id)


func _mask_up(id: int) -> void:
	await _careful.mask_up(id)


# --- Gates -------------------------------------------------------------------------------------

## The first one at gate `g` opens it (its answer's hold); the others wait.
func _open_gate(id: int, g: String) -> void:
	var o = _lvl.obstacles.get(g)
	if o == null or _gate_open(g):
		return
	if _busy.has(g):
		while not _gate_open(g) and _busy.has(g):
			await _lurk(id)
		if _gate_open(g):
			return
	_busy[g] = id
	match g:
		"timelock_gate":
			var gate := o as TimeLockGate
			var wait := _lvl.clock.seconds_to_window()
			if wait <= TIMELOCK_WAIT:
				_say(id, "waits %d s for the time lock's window" % int(wait))
				var until := _now() + wait + 3.0
				while not gate.open and _now() < until:
					await _lurk(id)
			elif not _lvl.clock.was_wound():
				# Nobody waits minutes: one of the crew goes up and winds the master clock.
				var winder := id  # the one at the gate goes; the others wait there
				_say(winder, "goes up to wind the master clock (the window's %s off)" % ("never" if is_inf(wait) else "%d s" % int(wait)))
				var back := _body(winder).global_position
				await _nav_walk(winder, _lvl._m(Vector3(-4, ONE + 0.05, -22.6)))
				await _hold(winder, MasterClock.WIND_TIME)
				_act(winder, func() -> void: _lvl.obstacles.master_clock.request_interact("master_clock"))
				_say(winder, "winds the master clock: the time lock opens in 90 s")
				await _nav_walk(winder, back)
				var opens := _now() + _lvl.clock.seconds_to_window() + 3.0  # the works catch up (#429)
				while not gate.open and _now() < opens:
					await _lurk(id)
			if not gate.open:
				_say(id, "drills the time-lock gate (no window soon)")
				await _hold(id, float(GATE_S.timelock_gate))
			gate.open = true
			gate.forced = true  # held open (the inside release) for the trips
			gate.how = "drilled" if gate.how == "" else gate.how
		"mantrap_out", "mantrap_in":
			await _hold(id, float(GATE_S.mantrap_out))
			_lvl.man_trap.hold_both("jammer", id)
			_say(id, "jams the man-trap: both doors for a minute")
		"vault_door":
			var door := _lvl.vault_door
			await _hold(id, float(LOCK_S.get(door.lock, 10.0)))
			door.unlock("dev")
			var hands := 0
			for other in ids:
				if _body(other).global_position.distance_to(door.global_position) < 6.0:
					hands += 1
			await _hold(id, WHEEL_TWO if hands >= 2 else WHEEL_ALONE)
			door._swing("wheel" if hands >= 2 else "wheel_solo", id)
			_say(id, "the vault door: %s, then the wheel %s" % [door.lock, "two-handed" if hands >= 2 else "alone"])
		_:
			await _hold(id, float(GATE_S.get(g, DEFAULT_GATE_S)))
			ApproachCheck.open_gates(_lvl, {"gates": [g]}, true)
			if g == "bullion_cage":
				_lvl.cage._open()
			_say(id, "opens %s" % g)
	_done_gates[g] = true
	_busy.erase(g)  # a door that shuts behind them is someone's to open again


func _gate_open(g: String) -> bool:
	if g in ["mantrap_out", "mantrap_in"]:
		return _lvl.man_trap.hold_left > 1.0
	var o = _lvl.obstacles.get(g)
	return o == null or bool(o.open)


# --- The planner ---------------------------------------------------------------------------------

## Tonight's ways in by cost (seconds; lower is better): the path's time at a
## player's speeds, each gate's hold (none for a shortcut left open), a loud
## way's risk (LOUD_RISK s), a social way's cover for a crew of customers, and
## the night's say. Pure over the built level. {best, ranked (ids: cost)}.
const LOUD_RISK := 90.0
const SOCIAL_COVER := -20.0
static func plan(lvl: GrandBankLevel, crew_size: int) -> Dictionary:
	var night := ""
	var nights = lvl.heist.get_nights() if lvl.heist != null and lvl.heist.has_method("get_nights") else null
	if nights != null:
		night = nights.night_id()
	var scored: Array = []
	for a in lvl.approaches():
		var cost: float = DevWalkRun.approach_time(a.path).seconds
		for g: String in a.gates + a.get("layers", []):
			var o = lvl.obstacles.get(g)
			if o != null and o.open:
				continue  # left open tonight
			cost += float(GATE_S.get(g, DEFAULT_GATE_S)) if g != "vault_door" else 0.0  # the vault door: every way's the same
			if g in ["cellar_wall", "roller_door"]:
				cost += 30.0  # a drill or a burn: loud, guards come to look
		match a.kind:
			"loud":
				cost += LOUD_RISK
			"social":
				cost += SOCIAL_COVER if crew_size > 1 else 0.0
		cost += exposure(lvl, a.path, crew_size, a.gates + a.get("layers", [])) * EXPOSED_S_PER_M
		cost += _night_bonus(night, a.id, lvl)
		cost += _variant_bonus(lvl.variants, a.id)
		scored.append([cost, a])
	scored.sort_custom(func(x: Array, y: Array) -> bool: return x[0] < y[0])
	var ranked: Array[String] = []
	for s: Array in scored.slice(0, 4):
		ranked.append("%s %.0f" % [s[1].id, s[0]])
	return {"best": scored[0][1], "ranked": ranked, "costs": scored}


## Seconds a crew spends per metre of a way in that a guard's round or a working
## camera can see (waiting for backs to turn, ducking): the risk, in time.
const EXPOSED_S_PER_M := 1.0
const SAMPLE_M := 1.5
const GUARD_SEES := 10.0
const CAMERA_SEES := 12.0


## Metres of `path` (unmirrored) a guard on duty (within GUARD_SEES of his
## round) or a working camera (within CAMERA_SEES) on the same storey could see,
## where being seen matters: in staff-only rooms, and anywhere from the first
## gate on (the crew masks up to open it: a mask is news in a public hall too).
## `gates`: the way's gate ids. Pure over the built level.
static func exposure(lvl: GrandBankLevel, path: Array, crew_size := 3, gates: Array = []) -> float:
	var masked_from := path.size()
	for g: String in gates:
		var o = lvl.obstacles.get(g)
		if o == null or o.open:
			continue
		var at: Vector3 = o.global_position if o.is_inside_tree() else o.position
		for i in range(1, path.size()):
			var a := lvl._m(ApproachCheck.point_of(path[i - 1]))
			var b := lvl._m(ApproachCheck.point_of(path[i]))
			if (Storey.same(a, at - Vector3(0, 1.2, 0)) or Storey.same(b, at - Vector3(0, 1.2, 0))) 					and _seg_dist(Vector2(at.x, at.z), Vector2(a.x, a.z), Vector2(b.x, b.z)) < 1.6:
				masked_from = mini(masked_from, i)
				break
	var rounds: Array = []  # [a, b] segments, level space
	var crew_min: Dictionary = lvl.population.crew_min if lvl.population != null else {}
	for g in lvl.guards:
		if not is_instance_valid(g) or g.get("reserve") == true or g.get("off_duty") == true or g.waypoints.is_empty():
			continue
		if int(crew_min.get(str(g.name), 1)) > crew_size:
			continue  # stays home for a crew this size
		var w: Array = g.waypoints
		for i in w.size():
			rounds.append([w[i], w[(i + 1) % w.size()]])
	var cams: Array = []
	for c in lvl.cameras:
		if not c.get("broken"):
			cams.append(c.global_position if c.is_inside_tree() else c.position)
	var out := 0.0
	for i in range(1, path.size()):
		var a := lvl._m(ApproachCheck.point_of(path[i - 1]))
		var b := lvl._m(ApproachCheck.point_of(path[i]))
		var n := maxi(1, int(a.distance_to(b) / SAMPLE_M))
		for k in n:
			var p := a.lerp(b, (k + 0.5) / n)
			if i < masked_from and not lvl.is_restricted(p):
				continue
			var seen := false
			for c: Vector3 in cams:
				if Storey.same(c - Vector3(0, 2.5, 0), p) and Vector2(c.x - p.x, c.z - p.z).length() < CAMERA_SEES:
					seen = true
					break
			if not seen:
				for r: Array in rounds:
					var ra: Vector3 = r[0]
					if Storey.same(ra, p) and _seg_dist(Vector2(p.x, p.z), Vector2(ra.x, ra.z), Vector2((r[1] as Vector3).x, (r[1] as Vector3).z)) < GUARD_SEES:
						seen = true
						break
			if seen:
				out += a.distance_to(b) / n
	return out


## What tonight's night does to way in `id` (seconds; less is better).
static func _night_bonus(night: String, id: String, lvl: GrandBankLevel) -> float:
	match night:
		"armoured_car":
			return -60.0 if id == "bay" else 0.0  # the roller door goes up by itself
		"fire_drill":
			# The building empties and the guards are on the stairs; the street's full of witnesses.
			return -40.0 if id in ["dock", "kitchen", "mail", "bay", "cellar"] else (20.0 if id in ["front", "staff", "deposit"] else 0.0)
		"founders_day":
			return -25.0 if id == "front" else (20.0 if id in ["roof", "scaffold"] else 0.0)  # the crowd's in the hall
		"night_shift":
			var wing: String = lvl.variants.get("reno", "north_west")
			if wing == "north_west" and id in ["scaffold", "roof", "kitchen"]:
				return -45.0  # the scaffolding's lit and the tools cover you
			if wing == "deposit_hall" and id == "deposit":
				return -20.0
			return 0.0
		"audit":
			return 0.0
		"mail_day":
			return -30.0 if id == "mail" else 0.0  # the driver's card
		"president_in":
			return 25.0 if id in ["roof", "scaffold", "escape"] else 0.0  # the top floor's busy
		"pest_control":
			return -50.0 if id in ["staff", "dock", "bay"] else 0.0  # a dead zone
	return 0.0


## What tonight's layout does to way in `id`.
static func _variant_bonus(v: Dictionary, id: String) -> float:
	var out := 0.0
	if not v.get("tunnel_open", true) and id == "subway":
		out += 20.0  # the spur's gone: one answer fewer at the vault
	if v.get("reno", "") == "vice_presidents" and id == "escape":
		out -= 20.0  # the tarp: in through the control room's skylight
	for s: String in v.get("shortcuts", []):
		match s:
			"bulkhead", "stair_a_chain":
				out -= 15.0 if id == "roof" else 0.0
			"kitchen_door":
				out -= 10.0 if id == "kitchen" else 0.0
			"escape_door":
				out -= 10.0 if id == "escape" else 0.0
	return out
