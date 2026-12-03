class_name DebugOverlay
extends CanvasLayer
## Developer overlay (Phase 3): F3 toggles it, `--debug-overlay` starts with it on.
## Only exists in debug builds (editor and dev runs): game.gd never adds it to a
## release export (OS.is_debug_build() is false there).
##
## Shows frame and physics times, memory, node counts, every NPC's state (with a
## stuck flag), the heist's state, timers, seed and level, and the last errors.
## Above each NPC in the world it puts a small label with the same state.

const STUCK_TIME := 3.0  # seconds without moving while it should be walking
const STUCK_DIST := 0.25

var heist: Node = null
var _label: Label
var _world_labels := {}  # NPC -> Label3D
var _last_pos := {}  # NPC -> [position, seconds still]
var _logger: OverlayLogger = null
var _tick := 0.0


static func install(parent: Node, level: Node, visible_at_start: bool) -> DebugOverlay:
	var o := DebugOverlay.new()
	o.name = "DebugOverlay"
	o.heist = level
	o.layer = 90
	o.visible = visible_at_start
	o.process_mode = Node.PROCESS_MODE_ALWAYS
	parent.add_child(o)
	if DisplayServer.get_name() != "headless":
		FiniteWatch.install(o, parent)  # names any visual whose transform goes NaN/INF (#383 playtest 6)
	return o


func _ready() -> void:
	_label = Label.new()
	# Top right, under nothing: the HUD's status line and banner own the top left and centre.
	_label.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	_label.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_label.offset_right = -8
	_label.offset_top = 150
	_label.add_theme_font_size_override("font_size", 13)
	_label.add_theme_color_override("font_outline_color", Color.BLACK)
	_label.add_theme_constant_override("outline_size", 4)
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_label)
	visibility_changed.connect(_on_visibility_changed)
	_on_visibility_changed()


func _exit_tree() -> void:
	if _logger != null:
		OS.remove_logger(_logger)
	for l in _world_labels.values():
		if is_instance_valid(l):
			l.queue_free()


## The error logger and stuck tracking only run while the overlay is shown, so
## a hidden overlay costs nothing in --perf runs.
func _on_visibility_changed() -> void:
	if visible and _logger == null:
		_logger = OverlayLogger.new()
		OS.add_logger(_logger)
	if not visible:
		_last_pos.clear()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F3:
		visible = not visible
		if not visible:
			_clear_world_labels()


func _process(delta: float) -> void:
	if not visible:
		return
	_track_stuck(delta)
	_tick -= delta
	if _tick > 0.0:
		return
	_tick = 0.25
	_label.text = "\n".join(lines())
	_update_world_labels()


## The overlay text (pure enough to test: reads only the engine and `heist`).
func lines() -> PackedStringArray:
	var out := PackedStringArray()
	out.append("DEV  F3  %d fps  frame %.1f ms  process %.2f ms  physics %.2f ms" % [
		Engine.get_frames_per_second(), 1000.0 / maxf(1.0, Engine.get_frames_per_second()),
		Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0,
		Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0])
	out.append("memory %.1f MB  nodes %d  objects %d  draw calls %d  bodies awake %d" % [
		Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0,
		Performance.get_monitor(Performance.OBJECT_NODE_COUNT),
		Performance.get_monitor(Performance.OBJECT_COUNT),
		Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
		Performance.get_monitor(Performance.PHYSICS_3D_ACTIVE_OBJECTS)])
	if heist == null:
		return out
	out.append("heist %s  level %s  seed %d  difficulty %s  alarm %s  police %.0f s  cash $%d" % [
		_state_name(), heist.level_id, heist.layout_seed, heist.get("difficulty"),
		heist.alarm_reason if heist.alarm_reason != "" else "-", heist.time_left, heist.cash])
	var npcs := npc_states()
	out.append("NPCs %d" % npcs.size())
	for n in npcs:
		out.append("  %s" % n)
	var recent: Array[String] = []
	if _logger != null:
		recent = _logger.snapshot()
	if not recent.is_empty():
		out.append("recent errors:")
		for e in recent:
			out.append("  " + e)
	return out


func _state_name() -> String:
	var keys: Array = heist.State.keys()
	return keys[heist.state] if heist.state < keys.size() else str(heist.state)


## "GuardHall PATROL sus 0.20 (3.1, -4.0)" for each guard, civilian and the teller.
func npc_states() -> PackedStringArray:
	var out := PackedStringArray()
	for n in _npcs():
		var tag := " STUCK" if is_stuck(n) else ""
		var temper: String = " " + n.temperament if n.get("temperament") != null else ""
		out.append("%s %s%s%s (%.1f, %.1f)%s" % [n.name, state_of(n), temper,
			" sus %.2f" % n.suspicion if n.get("suspicion") != null else "",
			n.global_position.x, n.global_position.z, tag])
	return out


func _npcs() -> Array:
	var out: Array = []
	if heist == null:
		return out
	out.append_array(heist.get_guards())
	out.append_array(heist.get_civilians())
	return out.filter(func(n) -> bool: return is_instance_valid(n) and n.is_inside_tree())


## Readable state of a guard or civilian, from its public fields only.
static func state_of(n: Node) -> String:
	if n.get("cstate") != null:
		return Civilian.CState.keys()[n.cstate]
	if n.get("tied") == true:
		return "TIED"
	if n.has_method("is_down") and n.is_down():
		return "OUT"
	if n.get("surrendered") == true:
		return "HANDS_UP"
	if n.get("alerted") == true:
		return "CHASE"
	if n.get("warning") != null and float(n.warning) > 0.0:
		return "WARNING"
	if n.has_method("is_investigating") and n.is_investigating():
		return "INVESTIGATE"
	if n.get("suspicion") != null and n.suspicion > 0.0:
		return "SUSPICIOUS"
	return "PATROL"


func is_stuck(n: Node) -> bool:
	var e: Array = _last_pos.get(n, [])
	return not e.is_empty() and e[1] >= STUCK_TIME


## An NPC that should be walking (patrol, chase, investigate, run) but hasn't moved.
func _track_stuck(delta: float) -> void:
	for k in _last_pos.keys():
		if not is_instance_valid(k):
			_last_pos.erase(k)
	for n in _npcs():
		var moving_state := state_of(n) in ["PATROL", "CHASE", "INVESTIGATE", "RUN", "SUSPICIOUS"]
		var e: Array = _last_pos.get(n, [n.global_position, 0.0])
		if not moving_state or n.global_position.distance_to(e[0]) > STUCK_DIST:
			_last_pos[n] = [n.global_position, 0.0]
		else:
			_last_pos[n] = [e[0], e[1] + delta]


func _update_world_labels() -> void:
	for n in _npcs():
		var l: Label3D = _world_labels.get(n)
		if l == null or not is_instance_valid(l):
			l = Label3D.new()
			l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
			l.font_size = 28
			l.pixel_size = 0.004
			l.no_depth_test = true
			l.position = Vector3(0, 2.4, 0)
			n.add_child(l)
			_world_labels[n] = l
		l.text = state_of(n) + (" STUCK" if is_stuck(n) else "")
		l.modulate = Color.RED if is_stuck(n) else Color(1, 1, 0.4)


func _clear_world_labels() -> void:
	for l in _world_labels.values():
		if is_instance_valid(l):
			l.queue_free()
	_world_labels.clear()


## Keeps the last 5 errors for the overlay.
class OverlayLogger extends Logger:
	var recent: Array[String] = []
	var _mutex := Mutex.new()

	func _log_error(function: String, file: String, line: int, code: String, rationale: String,
			_editor_notify: bool, error_type: int, _script_backtrace: Array[ScriptBacktrace]) -> void:
		if error_type == ERROR_TYPE_WARNING:
			return
		_mutex.lock()
		recent.append("%s:%d %s %s" % [file.get_file(), line, function, rationale if rationale != "" else code])
		if recent.size() > 5:
			recent.pop_front()
		_mutex.unlock()

	func _log_message(_message: String, _error: bool) -> void:
		pass

	func snapshot() -> Array[String]:
		_mutex.lock()
		var copy: Array[String] = []
		copy.assign(recent)
		_mutex.unlock()
		return copy
