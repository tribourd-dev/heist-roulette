class_name TalkInput
extends CanvasLayer
## Talking to NPCs, the speaker's side (#383, spec §5.2). A child of the heist.
## - Tap `talk_to_npc` (Y by default; T is already "take"): a text box. Enter
##   sends to the NPC under the crosshair within TARGET_RANGE (direct) or, with
##   none, to everyone nearby (group). Shift + the key opens it in group mode.
##   Esc cancels. While the box is open the mouse is released, so the player
##   doesn't walk or look while typing (player.gd needs a captured mouse).
## - Hold it (> HOLD_S): push-to-talk. The microphone records while held and
##   whisper.cpp transcribes on release (SttWhisper); the text goes the same way.
## - A small hint shows "Listening…" / "Thinking…" and what was heard.
## Text goes to the host through TalkNet.say; the host's director answers.

const HOLD_S := 0.3
const TARGET_RANGE := 4.0
## How far off the crosshair an NPC's head may be and still be the one addressed.
const TARGET_ANGLE_DEG := 15.0
const HINT_SECS := 2.5
## "Thinking…" waits this long at most for the NPC to react.
const THINK_TIMEOUT_MS := 8000

var heist: Node

var _root: Control
var _panel: PanelContainer
var _to: Label
var _edit: LineEdit
var _hint: Label
var _stt: SttWhisper

var _open := false
var _press_ms := -1
var _ptt := false
var _group := false
var _target: Node3D
var _was_captured := false
var _hint_left := 0.0
var _thinking_since := -1


func _ready() -> void:
	layer = 6
	_stt = SttWhisper.new()
	_stt.name = "Stt"
	add_child(_stt)
	_stt.transcribed.connect(_on_transcribed)
	_stt.failed.connect(_on_stt_failed)
	_build()
	_connect_net.call_deferred()
	_dev_stt_file.call_deferred()


func _build() -> void:
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)
	_panel = PanelContainer.new()
	_panel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_panel.custom_minimum_size = Vector2(520, 0)
	_panel.position = Vector2(-260, -190)
	_panel.visible = false
	_root.add_child(_panel)
	var box := VBoxContainer.new()
	_panel.add_child(box)
	_to = Label.new()
	box.add_child(_to)
	_edit = LineEdit.new()
	_edit.max_length = TalkNet.MAX_TEXT
	_edit.placeholder_text = "Say something…"
	_edit.custom_minimum_size = Vector2(500, 0)
	_edit.text_submitted.connect(_on_submit)
	_edit.gui_input.connect(_on_edit_input)
	box.add_child(_edit)
	var keys := Label.new()
	keys.text = "Enter: send · Esc: cancel"
	keys.modulate = Color(1, 1, 1, 0.7)
	box.add_child(keys)
	_hint = Label.new()
	_hint.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_hint.position = Vector2(-200, -230)
	_hint.custom_minimum_size = Vector2(400, 0)
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_hint.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	_hint.add_theme_constant_override("outline_size", 6)
	_hint.visible = false
	_root.add_child(_hint)


func _connect_net() -> void:
	var net := _net()
	if net != null:
		net.ack_received.connect(func(_p: NodePath, peer: int, _b: String) -> void: _reacted(peer))
		net.line_received.connect(func(_u: int, _p: NodePath, _v: String, _t: String, _a: String, _g: String) -> void: _reacted(-1))
		net.unheard.connect(func(reason: String) -> void:
			_show_hint(tr("Nobody heard you.") if reason == "nobody" else tr("Too far away: nobody heard you.")))


func _net() -> TalkNet:
	return heist.get_node_or_null("TalkNet") as TalkNet if heist != null else null


# --- Pure rules (unit-tested) ---------------------------------------------------

## The index of the head nearest the crosshair within `max_dist` and `max_angle`
## degrees of `forward`, or -1. Ties go to the smaller angle.
static func pick_target(eye: Vector3, forward: Vector3, heads: Array[Vector3], max_dist: float = TARGET_RANGE,
		max_angle: float = TARGET_ANGLE_DEG) -> int:
	var best := -1
	var best_angle := deg_to_rad(max_angle)
	var fwd := forward.normalized()
	for i in heads.size():
		var to := heads[i] - eye
		var d := to.length()
		if d > max_dist or d < 0.05:
			continue
		var a := fwd.angle_to(to / d)
		if a <= best_angle:
			best = i
			best_angle = a
	return best


## Tap or hold: what a release after `held_ms` means.
static func is_hold(held_ms: int) -> bool:
	return held_ms > int(HOLD_S * 1000.0)


# --- Input ---------------------------------------------------------------------------

func _unhandled_input(event: InputEvent) -> void:
	if _open or _press_ms >= 0 or not event.is_action_pressed("talk_to_npc") or event.is_echo():
		return
	if not _can_talk():
		return
	_press_ms = Time.get_ticks_msec()
	_ptt = false
	_group = Input.is_physical_key_pressed(KEY_SHIFT) or (event is InputEventKey and (event as InputEventKey).shift_pressed)
	_target = null if _group else _find_target()
	get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	if _press_ms >= 0:
		var held := Input.is_action_pressed("talk_to_npc")
		var ms := Time.get_ticks_msec() - _press_ms
		if held and not _ptt and is_hold(ms):
			_ptt = true
			if not SttWhisper.available():
				_show_hint(tr("Speaking to NPCs needs the offline voice files. Tap to type instead."))
			elif _stt.start_recording():
				_show_hint(tr("Listening…"), 999.0)
		elif not held:
			_press_ms = -1
			if not _ptt:
				open_box(_group, _target)
			elif _stt.is_recording():
				_stt.stop_recording()
				_show_hint(tr("Thinking…"), 999.0)
	if _open and DisplayServer.get_name() != "headless" and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		close_box()  # clicked back into the game
	if _thinking_since >= 0 and Time.get_ticks_msec() - _thinking_since > THINK_TIMEOUT_MS:
		_thinking_since = -1
		_hint.visible = false
	if _hint.visible and _hint_left < 900.0:
		_hint_left -= delta
		if _hint_left <= 0.0:
			_hint.visible = false


func _can_talk() -> bool:
	if heist == null or not heist.has_method("get_player") or heist.get_player(multiplayer.get_unique_id()) == null:
		return false
	if _stt.is_busy() or _stt.is_recording():
		return false
	var f := get_viewport().gui_get_focus_owner()
	if f != null and f.is_visible_in_tree():
		return false  # a menu has the keyboard
	return Input.mouse_mode == Input.MOUSE_MODE_CAPTURED or Network.dev_virtual_capture


## The NPC under the crosshair, close enough to address, in plain sight.
func _find_target() -> Node3D:
	var cam := get_viewport().get_camera_3d()
	if cam == null or heist == null or heist.get("level") == null:
		return null
	var npcs: Array[Node3D] = []
	var heads: Array[Vector3] = []
	var level: Node = heist.level
	var all: Array = heist.get_civilians().duplicate()
	all.append_array(level.get("guards") if level.get("guards") != null else [])
	if level.get("keyholder") != null:
		all.append(level.keyholder)
	for n in all:
		if n is Node3D and is_instance_valid(n) and not n in npcs:
			npcs.append(n)
			heads.append((n as Node3D).global_position + Vector3(0, NpcVoice.HEAD_Y, 0))
	var eye := cam.global_position
	var i := pick_target(eye, -cam.global_basis.z, heads)
	if i < 0:
		return null
	var q := PhysicsRayQueryParameters3D.create(eye, heads[i], DoorSwing.SIGHT_MASK)
	var skip: Array[RID] = []
	var me: Node = heist.get_player(multiplayer.get_unique_id())
	for n: Node in [npcs[i], me]:
		if n is CollisionObject3D:
			skip.append((n as CollisionObject3D).get_rid())
	q.exclude = skip
	if not cam.get_world_3d().direct_space_state.intersect_ray(q).is_empty():
		return null
	return npcs[i]


func _npc_label(npc: Node3D) -> String:
	var role: String = str(npc.get("role_name")) if npc.get("role_name") != null else ""
	return tr(NpcTalk.speaker_name(NpcTalk.kind_of(npc), role))


# --- The text box --------------------------------------------------------------------

func open_box(group: bool, target: Node3D) -> void:
	_open = true
	_group = group or target == null
	_target = target
	_to.text = tr("To everyone nearby:") if _group else tr("To the %s:") % _npc_label(target)
	_was_captured = Input.mouse_mode == Input.MOUSE_MODE_CAPTURED or Network.dev_virtual_capture
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	Network.dev_virtual_capture = false
	_panel.visible = true
	_edit.clear()
	_edit.grab_focus()


func close_box() -> void:
	if not _open:
		return
	_open = false
	_panel.visible = false
	_edit.release_focus()
	if _was_captured:
		if DisplayServer.get_name() != "headless":
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		else:
			Network.dev_virtual_capture = true


func is_open() -> bool:
	return _open


func _on_edit_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		close_box()
		_edit.accept_event()


func _on_submit(text: String) -> void:
	var target := _target
	var group := _group
	close_box()
	send(text, target, group)


## Sends `text` to `target` (direct) or to everyone nearby (group / no target).
func send(text: String, target: Node3D, group: bool, delivery := "neutral") -> void:
	var net := _net()
	var clean := TalkNet.sanitise(text)
	if net == null or clean.is_empty():
		return
	var direct := not group and target != null and is_instance_valid(target)
	var path := heist.get_path_to(target) if direct else NodePath()
	net.say(clean, path, TalkNet.MODE_DIRECT if direct else TalkNet.MODE_GROUP, Vector3.INF, delivery)
	print("[talk-input] said \"%s\" to %s" % [clean, str(target.name) if direct else "group"])
	_show_hint(tr("Thinking…"), 999.0)
	_thinking_since = Time.get_ticks_msec()


func _reacted(_peer: int) -> void:
	if _thinking_since >= 0:
		_thinking_since = -1
		_hint.visible = false


func _show_hint(text: String, secs: float = HINT_SECS) -> void:
	_hint.text = text
	_hint.visible = true
	_hint_left = secs


# --- Push-to-talk results ---------------------------------------------------------------

func _on_transcribed(text: String) -> void:
	send(text, _target, _group, _stt.delivery)
	_show_hint(tr("You: \"%s\"") % TalkNet.sanitise(text), HINT_SECS)
	_thinking_since = Time.get_ticks_msec()


func _on_stt_failed(_reason: String) -> void:
	_thinking_since = -1
	_show_hint(tr("Didn't catch that."))


## --dev-stt-file=PATH: once in the heist with a body, feed the WAV through the
## push-to-talk path (to everyone nearby).
func _dev_stt_file() -> void:
	if Network.dev_stt_file == "":
		return
	while heist == null or not heist.is_active() or heist.get_player(multiplayer.get_unique_id()) == null:
		await get_tree().create_timer(0.5).timeout
	await get_tree().create_timer(1.0).timeout
	_group = true
	_target = null
	print("[stt] dev: transcribing %s (whisper %s)" % [Network.dev_stt_file, "found" if SttWhisper.available() else "missing"])
	_stt.transcribe_file(Network.dev_stt_file)
