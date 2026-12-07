class_name ScenarioRunner
extends Node
## Input-driven end-to-end scenarios (Phase 3): `--scenario=NAME [--report=PATH]`.
##
## A scenario plays the real game through the same input path a player uses:
## InputEventAction presses go through Input.parse_input_event, looking is
## InputEventMouseMotion, menus are clicked with InputEventMouseButton at the
## button's position. Nothing here sets objectives or state directly; steps that
## do (only for setup or component checks) are labelled "component" in the report.
##
## At the end it writes a JSON report (see docs/TESTING.md) and quits with
## exit code 0 (pass) or 1 (fail). Scenarios live in scenarios.gd.

const REPORT_DIR := "user://reports"

var scenario := ""
var report_path := ""
var game: Node = null
var started_ms := 0
var checks: Array[Dictionary] = []
var inputs: Array[Dictionary] = []
var screenshots: Array[String] = []
var kind := "end_to_end_input"  # or "component" when a scenario pokes state
var notes: Array[String] = []
var events: Array[Dictionary] = []  # heist_event, for softlock and failure diagnosis
var _hooked: Node = null
var _logger: ScenarioLogger = null
var _frame_ms: Array[float] = []
var _last_tick := 0


## Starts `name` under `parent` (the game scene). Called by game.gd.
static func start(parent: Node, which: String, report: String) -> ScenarioRunner:
	var r := ScenarioRunner.new()
	r.name = "ScenarioRunner"
	r.scenario = which
	r.report_path = report
	r.game = parent
	r.process_mode = Node.PROCESS_MODE_ALWAYS
	r._logger = ScenarioLogger.new()  # now, so errors during set-up count too
	OS.add_logger(r._logger)
	parent.add_child(r)
	r._begin.call_deferred()
	return r


func _begin() -> void:
	started_ms = Time.get_ticks_msec()
	_last_tick = Time.get_ticks_usec()
	if scenario == "list":
		print("[scenario] available: " + ", ".join(Scenarios.names()))
		get_tree().quit(0)
		return
	if not Scenarios.has(scenario):
		print("[scenario] unknown: %s (try --scenario=list)" % scenario)
		get_tree().quit(2)
		return
	print("[scenario] start %s" % scenario)
	var ok := true
	var timeout := Scenarios.timeout_of(scenario)
	var done := [false]
	_run_body(done)
	var t := 0.0
	# Simulation time, like every wait inside the scenarios: a loaded machine
	# runs physics slower than the wall clock, and that's not a failure.
	while not done[0] and t < timeout:
		await get_tree().physics_frame
		t += get_physics_process_delta_time()
	if not done[0]:
		check("finished within %ds" % int(timeout), true, false)
	finish()


func _run_body(done: Array) -> void:
	await Scenarios.run(scenario, self)
	done[0] = true


func _process(_delta: float) -> void:
	var h := heist()
	if h != null and h != _hooked:
		_hooked = h
		h.heist_event.connect(_on_heist_event)
	var now := Time.get_ticks_usec()
	_frame_ms.append((now - _last_tick) / 1000.0)
	_last_tick = now


# --- Input (the same path a player's devices use) -------------------------------

func press(action: String) -> void:
	_action(action, true)


func release(action: String) -> void:
	_action(action, false)


func tap(action: String) -> void:
	press(action)
	# Whole rendered frames, so a poll (is_action_just_pressed) can't miss it when
	# several physics steps run in one frame.
	for i in 2:
		await get_tree().process_frame
	await get_tree().physics_frame
	release(action)
	await get_tree().process_frame
	await get_tree().physics_frame


## A key press and release, straight into the viewport (number keys for the
## hold-up lines, #267): headless has no window to route Input events to.
func key(keycode: Key) -> void:
	for pressed in [true, false]:
		var ev := InputEventKey.new()
		ev.physical_keycode = keycode
		ev.keycode = keycode
		ev.pressed = pressed
		get_viewport().push_input(ev, true)
		await frames(2)
	inputs.append({"t": _now(), "key": OS.get_keycode_string(keycode)})


## A menu action (ui_up, ui_accept, ui_cancel...) pressed and released, straight
## into the viewport the way a key or pad button reaches the GUI.
func ui(action: String) -> void:
	for pressed in [true, false]:
		var ev := InputEventAction.new()
		ev.action = action
		ev.pressed = pressed
		ev.strength = 1.0 if pressed else 0.0
		get_viewport().push_input(ev, true)
		await frames(2)
	inputs.append({"t": _now(), "ui": action})


## One mouse-wheel notch (down = true), straight into the viewport.
func wheel(down: bool) -> void:
	for pressed in [true, false]:
		var ev := InputEventMouseButton.new()
		ev.button_index = MOUSE_BUTTON_WHEEL_DOWN if down else MOUSE_BUTTON_WHEEL_UP
		ev.pressed = pressed
		ev.position = get_viewport().get_visible_rect().get_center()
		get_viewport().push_input(ev, true)
		await frames(2)
	inputs.append({"t": _now(), "wheel": "down" if down else "up"})


## Holds `action` until `until` returns true or `max_s` passes. Returns whether `until` held.
func hold(action: String, until: Callable, max_s: float) -> bool:
	press(action)
	var t := 0.0
	var ok := false
	while t < max_s:
		await get_tree().physics_frame
		t += get_physics_process_delta_time()
		if until.call():
			ok = true
			break
	release(action)
	await frames(2)
	return ok


func _action(action: String, pressed: bool) -> void:
	var ev := InputEventAction.new()
	ev.action = action
	ev.pressed = pressed
	ev.strength = 1.0 if pressed else 0.0
	Input.parse_input_event(ev)
	inputs.append({"t": _now(), "action": action, "pressed": pressed})


## Mouse look by (yaw, pitch) radians, converted to mouse counts with the current settings.
func look(yaw: float, pitch: float) -> void:
	var sens: float = Settings.get_value("mouse_sensitivity")
	var scale := Settings.BASE_MOUSE * sens
	var rel := Vector2(-yaw / scale, -pitch / scale)
	if Settings.get_value("invert_y"):
		rel.y = -rel.y
	var ev := InputEventMouseMotion.new()
	ev.relative = rel
	ev.position = get_viewport().get_visible_rect().get_center()
	# Straight into the viewport: headless has no window to route Input events to.
	get_viewport().push_input(ev, true)
	inputs.append({"t": _now(), "mouse": [snappedf(rel.x, 0.1), snappedf(rel.y, 0.1)]})


## Turn the camera to look at `point` (yaw and pitch).
func aim_at(point: Vector3) -> void:
	var cam := get_viewport().get_camera_3d()
	var me := player()
	if cam == null or me == null:
		return
	var to := point - cam.global_position
	var want_yaw := atan2(-to.x, -to.z)
	var dyaw := wrapf(want_yaw - me.global_rotation.y, -PI, PI)
	var want_pitch := atan2(to.y, Vector2(to.x, to.z).length())
	var dpitch := want_pitch - cam.global_rotation.x
	look(dyaw, dpitch)
	await frames(2)


## Walks to `goal` with W and mouse steering, through `via` waypoints first.
## Returns whether it arrived within `tolerance` metres before `max_s`.
func walk_to(goal: Vector3, via: Array = [], tolerance := 0.6, max_s := 20.0, sprint := false) -> bool:
	for p in via + [goal]:
		if not await _walk_leg(p, tolerance if p == goal else 0.8, max_s, sprint):
			return false
	return true


func _walk_leg(goal: Vector3, tolerance: float, max_s: float, sprint: bool) -> bool:
	if player() == null:
		return false
	press("move_up")
	if sprint:
		press("sprint")
	var t := 0.0
	var arrived := false
	while t < max_s:
		var me := player()  # re-fetched: a restart frees and respawns the body
		if me == null:
			break
		var flat := (goal - me.global_position) * Vector3(1, 0, 1)
		if flat.length() < tolerance:
			arrived = true
			break
		var want_yaw := atan2(-flat.x, -flat.z)
		var dyaw := wrapf(want_yaw - me.global_rotation.y, -PI, PI)
		if absf(dyaw) > 0.02:
			look(clampf(dyaw, -0.25, 0.25), 0.0)
		await get_tree().physics_frame
		t += get_physics_process_delta_time()
	release("move_up")
	if sprint:
		release("sprint")
	await frames(3)
	return arrived


## Left-click a visible Button whose text is `text` (a real mouse event at its centre).
func click_button(text: String) -> bool:
	var b := _find_button(get_tree().root, text)
	if b == null:
		return false
	await click_control(b, text)
	return true


## Left-click the centre of `b` (a real mouse event), logged as `label`.
func click_control(b: Control, label: String) -> void:
	var at := b.get_global_rect().get_center()  # canvas coordinates, pushed as local below
	# Hover first, then press and release back to back: in a window the real
	# mouse can send motion in between and pull the hover off the button.
	var vp := b.get_viewport()
	# A dialog embedded in the game window (the first-launch offers) takes its
	# input through the main viewport, at the dialog's position.
	if vp is Window and vp != get_tree().root and (vp as Window).is_embedded():
		at += Vector2((vp as Window).position)
		vp = get_tree().root
	var move := InputEventMouseMotion.new()
	move.position = at
	move.global_position = at
	vp.push_input(move, true)
	for pressed in [true, false]:
		var ev := InputEventMouseButton.new()
		ev.button_index = MOUSE_BUTTON_LEFT
		ev.pressed = pressed
		ev.position = at
		ev.global_position = at
		vp.push_input(ev, true)
	inputs.append({"t": _now(), "click": label})
	await frames(2)


## Left-click the game window at `at` (canvas coordinates; a real mouse event), logged as `label`.
func click_at(at: Vector2, label: String) -> void:
	var vp := get_tree().root
	var move := InputEventMouseMotion.new()
	move.position = at
	move.global_position = at
	vp.push_input(move, true)
	for pressed in [true, false]:
		var ev := InputEventMouseButton.new()
		ev.button_index = MOUSE_BUTTON_LEFT
		ev.pressed = pressed
		ev.position = at
		ev.global_position = at
		vp.push_input(ev, true)
	inputs.append({"t": _now(), "click": label})
	await frames(2)


## A left-button drag from `from` to `to` (canvas coordinates; real mouse
## events, moved in steps), logged as `label` (the tool puzzles, #628).
func drag(from: Vector2, to: Vector2, label: String) -> void:
	var vp := get_tree().root
	var move := InputEventMouseMotion.new()
	move.position = from
	move.global_position = from
	vp.push_input(move, true)
	var down := InputEventMouseButton.new()
	down.button_index = MOUSE_BUTTON_LEFT
	down.pressed = true
	down.position = from
	down.global_position = from
	vp.push_input(down, true)
	await frames(1)
	for i in 6:
		var at := from.lerp(to, float(i + 1) / 6.0)
		var m := InputEventMouseMotion.new()
		m.position = at
		m.global_position = at
		m.relative = (to - from) / 6.0
		m.button_mask = MOUSE_BUTTON_MASK_LEFT
		vp.push_input(m, true)
		await frames(1)
	var up := InputEventMouseButton.new()
	up.button_index = MOUSE_BUTTON_LEFT
	up.pressed = false
	up.position = to
	up.global_position = to
	vp.push_input(up, true)
	inputs.append({"t": _now(), "drag": label})
	await frames(2)


## A gamepad: the left stick pushed one way and let go (`axis`, -1 or 1).
func joy_flick(axis: JoyAxis, value: float) -> void:
	for v in [value, 0.0]:
		var ev := InputEventJoypadMotion.new()
		ev.axis = axis
		ev.axis_value = v
		Input.parse_input_event(ev)
		await frames(2)
	inputs.append({"t": _now(), "joy_axis": axis, "value": value})


## A gamepad button pressed and released.
func joy_button(button: JoyButton) -> void:
	for pressed in [true, false]:
		var ev := InputEventJoypadButton.new()
		ev.button_index = button
		ev.pressed = pressed
		ev.pressure = 1.0 if pressed else 0.0
		Input.parse_input_event(ev)
		await frames(2)
	inputs.append({"t": _now(), "joy_button": button})


func _find_button(n: Node, text: String) -> Button:
	if n is Button and n.is_visible_in_tree() and n.text == text:
		return n
	for c in n.get_children(true):  # with internal children: a dialog's own buttons
		var b := _find_button(c, text)
		if b != null:
			return b
	return null


# --- Observation ---------------------------------------------------------------

func player() -> Node3D:
	if game == null or not multiplayer.has_multiplayer_peer():
		return null
	return game.get_node_or_null("Players/%d" % multiplayer.get_unique_id())


func heist() -> Node:
	return get_tree().get_first_node_in_group("heist")


func frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


## Waits until `cond` is true (or `max_s`). Returns whether it became true.
func wait_for(cond: Callable, max_s: float) -> bool:
	var t := 0.0
	while t < max_s:
		if cond.call():
			return true
		await get_tree().physics_frame
		t += get_physics_process_delta_time()
	return cond.call()


## Records a check: `expected` and `actual` are what the report shows.
func check(what: String, expected, actual, passed = null) -> bool:
	var ok: bool = (expected == actual) if passed == null else bool(passed)
	checks.append({"check": what, "expected": str(expected), "actual": str(actual), "pass": ok})
	print("[scenario] %s %s (expected %s, got %s)" % ["PASS" if ok else "FAIL", what, expected, actual])
	return ok


func note(text: String) -> void:
	notes.append(text)
	print("[scenario] note: " + text)


## Saves a screenshot when there is a window; headless runs note it as skipped.
func shot(label: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	var path := "%s/%s_%s.png" % [REPORT_DIR, scenario, label]
	DirAccess.make_dir_recursive_absolute(REPORT_DIR)
	get_viewport().get_texture().get_image().save_png(path)
	screenshots.append(ProjectSettings.globalize_path(path))


func _now() -> float:
	return snappedf((Time.get_ticks_msec() - started_ms) / 1000.0, 0.01)


func _on_heist_event(kind: String, data: Dictionary) -> void:
	events.append({"t": _now(), "kind": kind, "data": str(data)})
	if kind in ["alarm", "alarm_raised", "caught", "witnessed"]:
		var h := heist()
		var me := player()
		var where := "me (%.1f, %.1f)" % [me.global_position.x, me.global_position.z] if me != null else ""
		for g in h.get_guards():
			where += "; %s (%.1f, %.1f) yaw %d" % [g.name, g.global_position.x, g.global_position.z, int(rad_to_deg(g.global_rotation.y))]
		for c in h.get_civilians():  # who saw it, and from where (#843)
			if str(c.name) == str(data.get("civilian", "")):
				where += "; %s (%.1f, %.1f) yaw %d" % [c.name, c.global_position.x, c.global_position.z, int(rad_to_deg(c.global_rotation.y))]
		note("%s: %s" % [kind, where])


# --- Report ----------------------------------------------------------------------

func finish() -> void:
	var errors: Array = _logger.snapshot() if _logger != null else []
	var status := status_of(checks, errors)
	var h := heist()
	var report := {
		"scenario": scenario,
		"kind": kind,
		"status": status,
		"game_version": str(ProjectSettings.get_setting("application/config/version", "")),
		"commit": commit_id(),
		"godot": Engine.get_version_info().string,
		"seed": h.layout_seed if h != null else -1,
		"level": h.level_id if h != null else "",
		"duration_s": _now(),
		"checks": checks,
		"inputs": inputs,
		"errors": errors,
		"notes": notes,
		"events": events,
		"performance": perf_summary(_frame_ms),
		"screenshots": screenshots,
	}
	var path := report_path if report_path != "" else "%s/%s.json" % [REPORT_DIR, scenario]
	if not path.begins_with("user://") and not path.begins_with("res://") and not path.is_absolute_path():
		path = ProjectSettings.globalize_path("res://").path_join(path)
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(report, "\t"))
		f.close()
	print("[scenario] done %s: %s (%d checks, %d errors) report=%s" % [
		scenario, status.to_upper(), checks.size(), errors.size(), path])
	for e in errors:
		print("[scenario] error: " + str(e))
	if _logger != null:
		OS.remove_logger(_logger)
	get_tree().quit(0 if status == "pass" else 1)


## Pure: "fail" if a check failed or an error was logged; "unverified" with no checks.
static func status_of(results: Array, errors: Array) -> String:
	if results.any(func(c: Dictionary) -> bool: return not c.pass) or not errors.is_empty():
		return "fail"
	return "pass" if not results.is_empty() else "unverified"


## Pure: {frames, avg_ms, p95_ms, worst_ms} of frame times.
static func perf_summary(ms: Array) -> Dictionary:
	if ms.is_empty():
		return {"frames": 0}
	var s := ms.duplicate()
	s.sort()
	var total := 0.0
	for v in s:
		total += v
	return {"frames": s.size(), "avg_ms": snappedf(total / s.size(), 0.01),
		"p95_ms": snappedf(s[int(s.size() * 0.95) - 1 if s.size() > 1 else 0], 0.01),
		"worst_ms": snappedf(s[-1], 0.01)}


## The checked-out commit, read from .git (dev checkouts only; "" in exports).
static func commit_id() -> String:
	var git := ProjectSettings.globalize_path("res://").path_join(".git")
	if FileAccess.file_exists(git):  # a worktree: .git is a file "gitdir: <path>"
		var line := _read(git)
		if not line.begins_with("gitdir: "):
			return ""
		git = line.substr(8)
	var head := _read(git.path_join("HEAD"))
	if not head.begins_with("ref: "):
		return head.left(12)
	var ref := head.substr(5)
	# Branch refs live in the common dir (the main .git) for worktrees.
	var common := git
	var c := _read(git.path_join("commondir"))
	if c != "":
		common = c if c.is_absolute_path() else git.path_join(c).simplify_path()
	var sha := _read(common.path_join(ref))
	if sha == "":
		for l in _read(common.path_join("packed-refs")).split("\n"):
			if l.ends_with(" " + ref):
				sha = l.get_slice(" ", 0)
	return sha.left(12)


static func _read(path: String) -> String:
	if not FileAccess.file_exists(path):
		return ""
	return FileAccess.get_file_as_string(path).strip_edges()


## Collects engine and script errors while a scenario runs.
class ScenarioLogger extends Logger:
	var errors: Array[String] = []
	var _mutex := Mutex.new()

	func _log_error(function: String, file: String, line: int, code: String, rationale: String,
			_editor_notify: bool, error_type: int, _script_backtrace: Array[ScriptBacktrace]) -> void:
		if error_type == ERROR_TYPE_WARNING:
			return
		_mutex.lock()
		errors.append("%s:%d %s %s" % [file, line, function, rationale if rationale != "" else code])
		_mutex.unlock()

	func _log_message(_message: String, _error: bool) -> void:
		pass

	func snapshot() -> Array[String]:
		_mutex.lock()
		var copy: Array[String] = []
		copy.assign(errors)
		_mutex.unlock()
		return copy
