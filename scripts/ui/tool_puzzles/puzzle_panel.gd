class_name PuzzlePanel
extends CanvasLayer
## The tool puzzle panel (#628, spec #627), the local player's own: a 2D panel
## over the middle of the screen (at most WIDTH of it), the world live around
## it, the camera still. Opened by a press on an offer with a "puzzle" key;
## the mouse is freed while it is open and captured again when it closes.
##
## Closes on interact, Esc, a movement key, being grabbed, tied, cuffed,
## knocked or staggered (player.puzzle_free), the alarm going off, walking
## (or being pushed) past HoldGate.MOVE_LIMIT, or the target no longer offering
## this puzzle (opened by someone else, the tool dropped). A guard's warning
## nearby pauses its clock (#379) without closing it.
##
## Discrete progress (wires connected) is kept per target until Play again,
## with the time it has been open there: the host wants the puzzle's minimum
## open in all (PuzzleHost.solve_ok), so a solve waits out what is left, then
## is sent (again each RESEND s until the target stops offering the puzzle,
## which is how we know it took). A refused opening closes it at once.

const WIDTH := 0.42
const REOPEN_GAP_MS := 250
const SHAKE := 8.0
## The puzzle area's least height; a taller view (pins, password) gets its own.
const SLOT_MIN := 260.0
const RESEND := 1.0

var player: Node

var last_close := ""  # why it last closed (tests, scenarios)

var _open := false
var _provider: Node
var _target := ""
var _info := {}
var _puzzle := ""
var _view: Control
var _progress := {}  # target -> {"state": rules state, "spent": s open}, until Play again
var _progress_seed := -1
var _clock := 0.0
var _need := 0.0
var _lock := 0.0
var _sent_steps := 0
var _spent_before := 0.0  # s this target's puzzle was open before this opening
var _solving := -1.0  # s until the solve is sent (again); -1: not solved yet
var _open_pos := Vector3.ZERO
var _alarm_at_open := false
var _closed_ms := -100000
var _was_captured := false
var _shake := 0.0
var _pad_held := {}
var _stick := Vector2.ZERO

var _root: Control
var _box: PanelContainer
var _title: Label
var _help: Label
var _slot: Control
var _foot: Label


func _ready() -> void:
	layer = 5
	add_to_group("puzzle_panels")  # the pause menu closes it (game.gd)
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP  # clicks stay in the puzzle, not "back into the game"
	add_child(_root)
	_box = PanelContainer.new()
	var style := StyleBoxFlat.new()  # solid: nothing behind (the role card) shows through
	style.bg_color = Color(0.09, 0.1, 0.12, 0.97)
	style.set_corner_radius_all(8)
	style.set_content_margin_all(12)
	style.border_color = Color(1, 1, 1, 0.15)
	style.set_border_width_all(1)
	_box.add_theme_stylebox_override("panel", style)
	_root.add_child(_box)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	_box.add_child(v)
	_title = Label.new()
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title.add_theme_font_size_override("font_size", 22)
	v.add_child(_title)
	_help = Label.new()
	_help.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_help.modulate = Color(1, 1, 1, 0.8)
	_help.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART  # a long line wraps: the panel keeps its width (#632)
	v.add_child(_help)
	_slot = Control.new()
	_slot.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_slot.custom_minimum_size = Vector2(0, SLOT_MIN)
	v.add_child(_slot)
	_foot = Label.new()
	_foot.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_foot.modulate = Color(1, 1, 1, 0.6)
	_foot.add_theme_font_size_override("font_size", 13)
	v.add_child(_foot)
	visible = false


## Freed with the player (left, despawned) while open: just shut. The mouse
## stays free; the game captures it again when you click back in (game.gd).
func _exit_tree() -> void:
	_open = false


func is_open() -> bool:
	return _open


func target() -> String:
	return _target if _open else ""


## Just closed (so the press that closed it doesn't open it again).
func just_closed() -> bool:
	return Time.get_ticks_msec() - _closed_ms < REOPEN_GAP_MS


## The open puzzle's view (tests and scenarios drive it), or null.
func view() -> Control:
	return _view if _open else null


## The kept rules state for `target` (tests), or {}.
func progress(t: String) -> Dictionary:
	return _progress.get(t, {}).get("state", {})


## The host took our solve of `t` (PuzzleHost.solve_accepted): close, and
## forget it even if we closed first (a kept solved state would send again).
func accepted(t: String) -> void:
	if _open and t == _target and _view != null and solved_state(_puzzle, _view.state):
		close("solved")
	_progress.erase(t)


## Someone else's solve of `t` went through (PuzzleHost.solved_by_other):
## what we had there is for a target that has changed (the cameras now off).
func taken(t: String) -> void:
	if _open and t == _target:
		close("taken")
	_progress.erase(t)


## The tool the open puzzle is worked with ("" when closed): its sound loop plays (#630).
func tool() -> String:
	return str(_info.get("tool", "")) if _open else ""


## The host refused our opening of `target` (PuzzleHost.open_refused).
func refused(t: String) -> void:
	if _open and t == _target:
		close("refused")


func open(provider: Node, target_id: String, info: Dictionary, layout_seed: int) -> void:
	if _open or not ToolPuzzles.is_puzzle(info):
		return
	_forget_old(layout_seed)
	_provider = provider
	_target = target_id
	_info = info.duplicate()
	_puzzle = str(info.puzzle)
	var kept: Dictionary = _progress.get(target_id, {})
	var rev := int(info.get("rev", 0))
	var state := kept_state(kept, _puzzle, Time.get_ticks_msec(), rev)
	if state.is_empty():
		state = make_state(_puzzle, target_id, layout_seed, rev)
	_spent_before = float(kept.get("spent", 0.0)) if not kept_state(kept, _puzzle, Time.get_ticks_msec(), rev).is_empty() else 0.0
	_solving = -1.0
	var easy: bool = Settings.get_value("easy_timing")
	if _puzzle == "pins":
		state = PuzzlePins.settle(state, easy)  # nothing half-pushed, tonight's band
	_view = make_view(_puzzle)
	_view.setup(state, easy)
	_view.mistake.connect(_on_mistake)
	_slot.custom_minimum_size = Vector2(0, maxf(SLOT_MIN, _view.custom_minimum_size.y))  # each view its height
	_slot.add_child(_view)
	_view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)  # the whole width, whatever its least size (#633)
	_sent_steps = steps_of(_puzzle, state)
	_need = ToolPuzzles.need(_puzzle, _spent_before)
	_clock = 0.0
	_lock = 0.0
	_shake = 0.0
	_pad_held = {}
	_stick = Vector2.ZERO
	_open_pos = (player as Node3D).global_position if player is Node3D else Vector3.ZERO
	var heist = player.get("_heist") if player != null else null
	_alarm_at_open = heist != null and heist.is_alarm()
	_title.text = tr(str(info.get("prompt", "")))
	_help.visible = not ToolPuzzles.seen(Profile.data, _puzzle)
	_help.text = tr(ToolPuzzles.HELP.get(_puzzle, ""))
	if _help.visible:
		var seen: Array = Profile.data.get("puzzles_seen", [])
		seen.append(_puzzle)
		Profile.data.puzzles_seen = seen
		Profile.save_profile()
	_foot.text = Glyphs.fill(tr("{interact} or Esc: step away"))
	_layout()
	visible = true
	_open = true
	_was_captured = Input.mouse_mode == Input.MOUSE_MODE_CAPTURED or Network.dev_virtual_capture
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	Network.dev_virtual_capture = false
	if heist != null and heist.get_puzzles() != null:
		heist.get_puzzles().request_open.rpc_id(1, target_id)


func close(reason: String) -> void:
	if not _open:
		return
	_open = false
	last_close = reason
	_closed_ms = Time.get_ticks_msec()
	if _view != null:
		if reason == "solved":
			_progress.erase(_target)
		else:  # discrete steps stay, and the time spent; a gesture for KEEP_CONTINUOUS s (kept_state)
			_progress[_target] = {"state": _view.state, "spent": _spent_before + _clock, "closed_ms": _closed_ms, "puzzle": _puzzle}
		_view.queue_free()
		_view = null
	visible = false
	var heist = player.get("_heist") if player != null else null
	if heist != null and heist.get_puzzles() != null and reason != "solved":
		heist.get_puzzles().request_close.rpc_id(1, _target)
	# The mouse goes back into the game only if we're still playing: not for the
	# results screen (the heist ended), nor the pause menu, nor if it already is.
	var playing: bool = heist != null and heist.is_active() and reason not in ["paused", "game"]
	if _was_captured and playing:
		if DisplayServer.get_name() != "headless":
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		else:
			Network.dev_virtual_capture = true


## A fresh rules state for `puzzle` at `target` tonight, after the target's
## `rev`th repair (the phone, #633: each repair is fresh wiring).
static func make_state(puzzle: String, target_id: String, layout_seed: int, rev := 0) -> Dictionary:
	match puzzle:
		"wires":
			var w := PuzzleWires.make(target_id if rev == 0 else "%s#%d" % [target_id, rev], layout_seed)
			w.rev = rev
			return w
		"tangle":
			return PuzzleTangle.make(target_id, layout_seed, rev)
		"rewire":
			return PuzzleRewire.make(target_id, layout_seed, rev)
		"tapes":
			return PuzzleTapes.make(target_id, layout_seed)
		"wave":
			return PuzzleWave.make(target_id, layout_seed)
		"rock":
			return PuzzleRock.make(target_id, layout_seed)
		"pins":
			return PuzzlePins.make(target_id, layout_seed)
		"password":
			return PuzzlePassword.make(target_id, layout_seed)
		"circle":
			return PuzzleCircle.make(target_id, layout_seed)
		"pump":
			return PuzzlePump.make(target_id, layout_seed)
	return {}


static func make_view(puzzle: String) -> Control:
	match puzzle:
		"wires":
			return WiresView.new()
		"pins":
			return PinsView.new()
		"password":
			return PasswordView.new()
		"circle":
			return CircleView.new()
		"pump":
			return PumpView.new()
		"tangle":
			return TangleView.new()
		"rewire":
			return RewireView.new()
		"tapes":
			return TapesView.new()
		"wave":
			return WaveView.new()
		"rock":
			return RockView.new()
	return null


static func steps_of(puzzle: String, state: Dictionary) -> int:
	match puzzle:
		"wires":
			return PuzzleWires.steps(state)
		"pins":
			return PuzzlePins.steps(state)
		"password":
			return PuzzlePassword.steps(state)
		"circle":
			return PuzzleCircle.steps(state)
		"pump":
			return PuzzlePump.steps(state)
		"tangle":
			return PuzzleTangle.steps(state)
		"rewire":
			return PuzzleRewire.steps(state)
		"tapes":
			return PuzzleTapes.steps(state)
		"wave":
			return PuzzleWave.steps(state)
		"rock":
			return PuzzleRock.steps(state)
	return 0


static func solved_state(puzzle: String, state: Dictionary) -> bool:
	match puzzle:
		"wires":
			return PuzzleWires.solved(state)
		"pins":
			return PuzzlePins.solved(state)
		"password":
			return PuzzlePassword.solved(state)
		"circle":
			return PuzzleCircle.solved(state)
		"pump":
			return PuzzlePump.solved(state)
		"tangle":
			return PuzzleTangle.solved(state)
		"rewire":
			return PuzzleRewire.solved(state)
		"tapes":
			return PuzzleTapes.solved(state)
		"wave":
			return PuzzleWave.solved(state)
		"rock":
			return PuzzleRock.solved(state)
	return false


## What is kept of a puzzle at a target when it is opened again at `now_ms`:
## discrete steps always; a continuous gesture (a half-traced circle) only for
## ToolPuzzles.KEEP_CONTINUOUS s after it was closed; nothing once the target
## was repaired since (`rev`, the offer's: a phone cut, mended and cut again,
## #633) or it was another puzzle there (`kept.puzzle`). {} = start fresh. Pure.
static func kept_state(kept: Dictionary, puzzle: String, now_ms: int, rev := 0) -> Dictionary:
	var state: Dictionary = kept.get("state", {})
	if int(state.get("rev", 0)) != rev or str(kept.get("puzzle", puzzle)) != puzzle:
		return {}  # repaired since, or another puzzle at the same target (the phone's tangle, then its splice)
	if puzzle == "wave" and not state.is_empty():
		var away := (now_ms - int(kept.get("closed_ms", now_ms))) / 1000.0
		if PuzzleWave.over(state):
			if away > ToolPuzzles.KEEP_CONTINUOUS:
				return {}  # whined or jammed (#636), and recharged since: the next charge is a fresh try
			# Back within moments: the host may have refused that whine or jam (moved,
			# its rate cap): at the brink again, so a whine comes straight back (#638 review).
			var again := state.duplicate(true)
			again.whined = false
			again.done = false
			again.held = 0.0
			return again
		return PuzzleWave.rested(state, away)  # stepping away buys little time
	if puzzle in ToolPuzzles.CONTINUOUS and not state.is_empty() and 			now_ms - int(kept.get("closed_ms", now_ms)) > int(ToolPuzzles.KEEP_CONTINUOUS * 1000.0):
		return {}
	return state


## Why an open puzzle must close now, or "" (pure: the tests walk it).
static func close_reason(free: bool, alarm_now: bool, alarm_at_open: bool, still_offered: bool, moved: float) -> String:
	if not free:
		return "caught"
	if alarm_now and not alarm_at_open:
		return "alarm"
	if not still_offered:
		return "gone"
	if moved > HoldGate.MOVE_LIMIT:
		return "moved"
	return ""


## Progress lasts until Play again: a new night forgets it.
func _forget_old(layout_seed: int) -> void:
	if layout_seed != _progress_seed:
		_progress.clear()
		_progress_seed = layout_seed


func _process(delta: float) -> void:
	var heist = player.get("_heist") if player != null else null
	if heist != null and not heist.is_active() and not _progress.is_empty() and not _open:
		_progress.clear()  # staging after Play again: everything starts fresh
	if not _open:
		return
	if heist == null or not heist.is_active():
		close("gone")
		return
	if DisplayServer.get_name() != "headless" and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		close("game")  # paused and back, or clicked into the game some other way
		return
	var me: int = player.name.to_int()
	var offer: Dictionary = _provider.get_interaction(_target, me) if is_instance_valid(_provider) else {}
	var moved := Vector2((player as Node3D).global_position.x - _open_pos.x, (player as Node3D).global_position.z - _open_pos.z).length()
	var why := close_reason(bool(player.get("puzzle_free")), heist.is_alarm(), _alarm_at_open,
		str(offer.get("puzzle", "")) == _puzzle, moved)
	if why == "gone" and _solving >= 0.0:
		why = "solved"  # our solve took: the target offers no puzzle any more
	if why != "":
		close(why)
		return
	if offer.get("live_title", false):
		_title.text = tr(str(offer.prompt))  # a live prompt: the drill jam's countdown (#637)
	var paused: bool = player.has_method("_hold_paused") and player._hold_paused()
	if not paused:
		_clock += delta  # a guard's warning nearby: the clock waits (#379)
	_view.set("paused", paused)  # and so does a view's own clock (the jammer's whine, #636)
	_lock = maxf(0.0, _lock - delta)
	_view.locked = _lock > 0.0
	var state: Dictionary = _view.state
	var steps := steps_of(_puzzle, state)
	if steps < _sent_steps:
		_sent_steps = steps  # the pump's bite slipped: the next bite is news again (#632)
	if steps > _sent_steps:
		_sent_steps = steps
		heist.get_puzzles().request_step.rpc_id(1, _target, steps)
	if solved_state(_puzzle, state):
		_foot.text = tr("Working…")
		if _clock >= _need:
			if _solving < 0.0:
				_solving = 0.0
			_solving -= delta
			if _solving <= 0.0:
				_solving = RESEND
				_provider.request_interact.rpc_id(1, _target)
	if _shake > 0.0:
		_shake = maxf(0.0, _shake - delta * 4.0)
	_layout()


func _is_ui_dir(event: InputEvent) -> bool:
	for a in ["ui_up", "ui_down", "ui_left", "ui_right"]:
		if event.is_action_pressed(a):
			return true
	return false


func _layout() -> void:
	var vp := get_viewport().get_visible_rect().size if get_viewport() != null else Vector2(1280, 720)
	var w := vp.x * WIDTH
	_box.size = Vector2(w, 0)
	_box.custom_minimum_size = Vector2(w, 0)
	var jitter := Vector2(sin(Time.get_ticks_msec() * 0.07), 0) * SHAKE * _shake
	_box.position = Vector2((vp.x - w) / 2.0, vp.y * 0.18) + jitter


func _on_mistake(kind: String) -> void:
	var heist = player.get("_heist") if player != null else null
	if heist != null and heist.get_puzzles() != null:
		heist.get_puzzles().request_mistake.rpc_id(1, _target, kind)
	_lock = ToolPuzzles.lock_after(_puzzle, bool(Settings.get_value("easy_timing")))
	_shake = 1.0


func _input(event: InputEvent) -> void:
	if not _open:
		return
	if event.is_echo():
		return
	if event.is_action_pressed("ui_cancel") or event.is_action_pressed("interact"):
		close("esc" if event.is_action_pressed("ui_cancel") else "interact")
		get_viewport().set_input_as_handled()
		return
	if event is InputEventKey and event.pressed and not _is_ui_dir(event):  # the arrows are also move keys: they work the puzzle (#636 review)
		for a in ["move_up", "move_down", "move_left", "move_right"]:
			if event.is_action_pressed(a):
				close("move")
				get_viewport().set_input_as_handled()
				return
	# A pad: the stick (or D-pad / arrow keys) snaps between targets, A picks, B backs off.
	var dirs := {"ui_up": Vector2i(0, -1), "ui_down": Vector2i(0, 1), "ui_left": Vector2i(-1, 0), "ui_right": Vector2i(1, 0)}
	if event is InputEventJoypadMotion:
		var m := event as InputEventJoypadMotion
		if m.axis == JOY_AXIS_TRIGGER_RIGHT and _view.has_method("pad_axis"):
			_view.pad_axis(m.axis_value)  # the lockpicks: how far it's pulled is how high (#629)
			get_viewport().set_input_as_handled()
			return
		if (m.axis == JOY_AXIS_LEFT_X or m.axis == JOY_AXIS_LEFT_Y) and _view.has_method("pad_stick"):
			if m.axis == JOY_AXIS_LEFT_X:  # the glass cutter: the stick goes round (#631)
				_stick.x = m.axis_value
			else:
				_stick.y = m.axis_value
			_view.pad_stick(_stick)
			get_viewport().set_input_as_handled()
			return
		if m.axis == JOY_AXIS_LEFT_X or m.axis == JOY_AXIS_LEFT_Y:
			var k := "x" if m.axis == JOY_AXIS_LEFT_X else "y"
			var on := absf(m.axis_value) > 0.6
			if on and not _pad_held.get(k, false):
				_view.pad_move(Vector2i(signi(int(signf(m.axis_value))), 0) if k == "x" else Vector2i(0, int(signf(m.axis_value))))
			_pad_held[k] = on
			get_viewport().set_input_as_handled()
		return
	for a in dirs:
		if event.is_action_pressed(a):
			_view.pad_move(dirs[a])
			get_viewport().set_input_as_handled()
			return
	if event.is_action_pressed("jump") or event.is_action_pressed("ui_accept"):
		_view.pad_pick()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("drop"):
		_view.pad_back()
		get_viewport().set_input_as_handled()
