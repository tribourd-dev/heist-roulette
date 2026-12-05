class_name PrepBoard
extends Control
## The prep board on the HUD (vault routes, #464; spec section 4), on a level
## with vault layers (Level.vault_layers(): the Grand Bank's six, #606), from
## casing on: a pip under the stat chips per vault layer:
## grey with no answer in hand, gold with at least one, green with a tick once
## the crew is past it. Hold `prep_board` (B; rebindable) for the full board:
## each layer's name, the answers the crew holds now by name ("a staff badge",
## "the breaker: 41 s") and "passed". It lists only what the crew holds, never
## the answers still out there: it rewards errands, it doesn't spoil the search.
##
## "An answer in hand": the keyring holds a key or a note that answers the
## layer (Level.layer_answers), a crew member carries a tool that does, or
## a lever for it is in its window. Every peer computes it from synced state
## (Level.held_answers, the tools, the levers, Level.layers_passed), REFRESH_HZ times a
## second. Built in code; hud.gd adds it with one line.

const REFRESH_HZ := 4.0
const PIP := 18.0
const PIP_GAP := 4.0
const PANEL_W := 420.0
const GREY := Color(0.38, 0.38, 0.4, 0.85)
const GOLD := Color(0.95, 0.76, 0.2)
const GREEN := Color(0.3, 0.78, 0.38)
const TITLE_TEXT := "THE VAULT, LAYER BY LAYER"
const NOTHING_TEXT := "nothing yet"
const PASSED_TEXT := "passed"
const MAX_PIPS := 8  # pips built; a level shows as many as it has layers

var _pips: Array[ColorRect] = []
var _pip_row: HBoxContainer
var _panel: PanelContainer
var _rows: VBoxContainer
var _acc := 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pip_row = HBoxContainer.new()
	_pip_row.name = "Pips"
	_pip_row.add_theme_constant_override("separation", int(PIP_GAP))
	_pip_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_pip_row)
	for i in MAX_PIPS:
		var pip := ColorRect.new()
		pip.custom_minimum_size = Vector2(PIP, PIP)
		pip.color = GREY
		pip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var l := Label.new()
		l.text = str(i + 1)
		l.set_anchors_preset(Control.PRESET_FULL_RECT)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		l.add_theme_font_size_override("font_size", 12)
		l.add_theme_color_override("font_color", Color(0.08, 0.08, 0.1))
		pip.add_child(l)
		_pip_row.add_child(pip)
		_pips.append(pip)
	_panel = PanelContainer.new()
	_panel.name = "Board"
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_panel)
	_rows = VBoxContainer.new()
	_panel.add_child(_rows)
	_pip_row.hide()
	_panel.hide()


func _process(delta: float) -> void:
	_acc += delta
	if _acc < 1.0 / REFRESH_HZ:
		return
	_acc = 0.0
	refresh()


## Read the synced state and redraw (tests call it; `open` forces the full board).
func refresh(open := false) -> void:
	var heist := get_tree().get_first_node_in_group("heist") if is_inside_tree() else null
	var st := state_of(heist)
	var on := not st.is_empty()
	_pip_row.visible = on
	_panel.visible = on and (open or (InputMap.has_action("prep_board") and Input.is_action_pressed("prep_board")))
	if not on:
		return
	var states := pip_states(st)
	for i in MAX_PIPS:
		_pips[i].visible = i < states.size()
		if i >= states.size():
			continue
		_pips[i].color = {"grey": GREY, "gold": GOLD, "passed": GREEN}[states[i]]
		(_pips[i].get_child(0) as Label).text = "✓" if states[i] == "passed" else str(i + 1)
	if _panel.visible:
		_fill(rows(st))
	_place(mini(states.size(), MAX_PIPS))


## Is it showing (the pips)? For tests.
func showing() -> bool:
	return _pip_row.visible


func board_text() -> String:
	var out: Array[String] = []
	for c in _rows.get_children():
		if c is Label:
			out.append((c as Label).text)
	return "\n".join(out)


## Under the HUD's stat chips (top right).
func _place(n := 6) -> void:
	var hud := get_parent()
	var top := 120.0
	if hud != null and hud.has_method("stat_chips"):
		var chips: Control = hud.stat_chips()
		top = chips.offset_bottom + 6.0
	var w := n * PIP + (n - 1) * PIP_GAP
	var screen := size if size.x > 0.0 else get_viewport_rect().size
	_pip_row.position = Vector2(screen.x - 16.0 - w, top)
	_pip_row.size = Vector2(w, PIP)
	# The full board: centre right, PANEL_W wide.
	_panel.size = Vector2(PANEL_W, 0.0)
	_panel.reset_size()
	_panel.position = Vector2(screen.x - PANEL_W - 24.0, maxf(top + PIP + 12.0, (screen.y - _panel.size.y) / 2.0))


func _fill(list: Array[Dictionary]) -> void:
	for c in _rows.get_children():
		c.queue_free()
		_rows.remove_child(c)
	var title := Label.new()
	title.text = tr(TITLE_TEXT)
	title.add_theme_font_size_override("font_size", 18)
	_rows.add_child(title)
	for r: Dictionary in list:
		var l := Label.new()
		var answers: String = ", ".join(r.answers) if not r.answers.is_empty() else tr(NOTHING_TEXT)
		l.text = "%d %s: %s" % [r.layer, r.name, tr(PASSED_TEXT) if r.passed else answers]
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size.x = PANEL_W - 16.0
		l.add_theme_color_override("font_color", GREEN if r.passed else (GOLD if not r.answers.is_empty() else Color(0.85, 0.85, 0.85)))
		_rows.add_child(l)


# --- Pure (tested) --------------------------------------------------------------------------

## The board's state from synced nodes, or {} when there's no board (a level
## without vault layers, not casing or later): {keys, notes, tools, levers:
## {id: s}, passed, layers: {layer: {name}}, answers: {layer: [ids]}}.
## `layers` and `answers` come from the level (#606); without them the pure
## functions below fall back to the Grand Bank's table.
static func state_of(heist: Node) -> Dictionary:
	if heist == null or not heist.is_active():
		return {}
	var lvl = heist.get("level")
	if not lvl is Level or not (lvl as Level).has_route_state() or (lvl as Level).vault_layers().is_empty():
		return {}
	var g := lvl as Level
	var tools: Array[String] = []
	for p in heist.get_players():
		var t: String = heist.carried_tool(p.name.to_int())
		if t != "" and not t in tools:
			tools.append(t)
	var levers := {}
	for n in g.get_tree().get_nodes_in_group("gb_levers") if g.is_inside_tree() else []:
		if n is GBLever and (n as GBLever).active():
			levers[(n as GBLever).lever_id] = (n as GBLever).seconds_left()
	var held := g.held_answers()
	var layers := g.vault_layers()
	var answers := {}
	for layer: int in layers:
		answers[layer] = g.layer_answers(layer)
	var st := {"keys": held.get("keys", []), "notes": held.get("notes", []), "tools": tools, "levers": levers,
		"passed": g.layers_passed(), "layers": layers, "answers": answers, "level": g}
	if g.has_meta("inspection_at"):
		st["inspection_at"] = float(g.get_meta("inspection_at"))  # the president's diary (roles/scy_diary.gd, #479)
	return st


## The layer numbers on the board, in order (the Grand Bank's 1-6 by default).
static func layers_of(st: Dictionary) -> Array[int]:
	var out: Array[int] = []
	out.assign(st.get("layers", GBRoomRoles.LAYER_NAMES).keys())
	out.sort()
	return out


## "grey", "gold" or "passed" for each layer.
static func pip_states(st: Dictionary) -> Array[String]:
	var out: Array[String] = []
	for layer in layers_of(st):
		if layer in st.get("passed", []):
			out.append("passed")
		elif not held(st, layer).is_empty():
			out.append("gold")
		else:
			out.append("grey")
	return out


## The ids the crew holds now that answer `layer`, in table order.
static func held(st: Dictionary, layer: int) -> Array[String]:
	var out: Array[String] = []
	var have: Array = st.get("keys", []) + st.get("notes", []) + st.get("tools", []) + st.get("levers", {}).keys()
	var ids: Array = st.answers.get(layer, []) if st.has("answers") else GBRoomRoles.answers_for(layer)
	for id: String in ids:
		if id in have and not id in out:
			out.append(id)
	return out


## One row per layer: {layer, name, answers (display names), passed}.
static func rows(st: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var levers: Dictionary = st.get("levers", {})
	var names: Dictionary = st.get("layers", GBRoomRoles.LAYER_NAMES)
	for layer in layers_of(st):
		var answers: Array[String] = []
		for id in held(st, layer):
			var text := answer_name(id, st.get("level"))
			if levers.has(id):
				text = I18n.t("%s: %d s") % [text, int(levers[id])]
			elif id == "inspection_time" and st.has("inspection_at"):
				text = I18n.t("Inspection at %s") % BankClock.face(float(st.inspection_at))
			if not text in answers:
				answers.append(text)
		out.append({"layer": layer, "name": I18n.t(names[layer].name), "answers": answers,
			"passed": layer in st.get("passed", [])})
	return out


## What players call an answer id (a key, a note, a lever or a tool): the
## level's own name for it (Level.answer_name; the Grand Bank's by default),
## else a van tool's.
static func answer_name(id: String, lvl: Variant = null) -> String:
	var own: String = (lvl as Level).answer_name(id) if lvl is Level else _grand_bank_name(id)
	if own != "":
		return own
	if Tools.DEFS.has(id):
		return I18n.t(Tools.DEFS[id].name)
	return id


static func _grand_bank_name(id: String) -> String:
	if GBKeyring.NAMES.has(id):
		return GBKeyring.name_of(id)
	if GBKeyring.NOTES.has(id):
		return GBKeyring.note_name(id)
	if GBRoomRoles.LEVER_NAMES.has(id):
		return I18n.t(GBRoomRoles.LEVER_NAMES[id].name)
	if id == BullionCart.JACK_ID:
		return I18n.t(GBPlsJack.NAME_TEXT)
	return ""

