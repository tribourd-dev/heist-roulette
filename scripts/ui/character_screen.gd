class_name CharacterScreen
extends ColorRect
## The Character screen (docs/art/toon-kit.md): build your crew member from the
## toon character kit. A live preview you can turn, the three presets and a
## shuffle, every option, slider and colour of the kit, and buttons that play
## the test beats on the face you made. Saves a bounded appearance to the local
## profile (`toon_look`), alongside equipped cosmetics shared with the
## Locker. Built in code like the other menu screens.
##
## Earned cosmetics (#443): the hats and accessories a crew award unlocks
## (AwardRewards) sit in the same lists, marked with how to earn them until you
## have. A locked one can be tried on in the preview, but Save takes it off.

signal closed

const PRESET_IDS: Array[String] = ["blinker", "foreman", "gulper", "mix"]
const BEAT_IDS: Array[String] = ["side_eye", "caught", "fake_confidence"]
## Tab -> the option slots it holds, and the slider prefixes that belong with them.
const TAB_SLOTS := [
	[["torso", "mitts", "shoes", "belt_strap", "belt_buckle"], []],
	[["head", "hair", "headwear"], ["head_", "headwear_"]],
	[["brows"], ["eye_", "lid_", "pupil_", "brow_"]],
	[["nose", "mouth_shape", "teeth"], ["nose_", "mouth_"]],
]
## The tabs' ids, in order (`--customize=awards` opens on one).
const TAB_IDS: Array[String] = ["body", "head", "eyes", "mouth", "extras", "awards"]
## Colours the Locker's outfit decides, so they are not offered here.
const OUTFIT_COLORS: Array[String] = ["body", "gloves"]
const BELT := Color(1.0, 0.78, 0.25)

var kit: ToonKit
var _app := {}
var _masked := false
var _equipment := {}
var _equipment_picks := {}
var _mask_toggle: CheckButton
var _status: Label
var _controls := {}  # "options/torso" etc -> Control, to refresh after a preset
var _filling := false
var _dragging := false
var _first: Button
var _preset_buttons: Array[Button] = []  # in PRESET_IDS order; the loaded one shows pressed
var _preset_group := ButtonGroup.new()
var _tabs: TabContainer
var _award_rows := {}  # award id -> the Awards tab's Label


## The saved look from profile data `d` (the kit's default when there is none). Pure.
static func saved_look(d: Dictionary) -> Dictionary:
	var look = d.get("toon_look", {})
	return AwardRewards.strip_locked(ToonKit.sanitize(look if look is Dictionary else {}), d)


## A human name for an option or slider id: "round_bean" -> "Round bean".
static func preset_names() -> Array[String]:
	return [I18n.t("The Blinker"), I18n.t("The Foreman"), I18n.t("The Gulper"), I18n.t("The Mix-up")]


static func beat_names() -> Array[String]:
	return [I18n.t("Side-eye"), I18n.t("Caught"), I18n.t("Bluff")]


static func tab_names() -> Array[String]:
	return [I18n.t("Body"), I18n.t("Head"), I18n.t("Eyes"), I18n.t("Mouth"), I18n.t("Extras"), I18n.t("Awards")]


## What a list shows for `id` of `slot` on profile `d`: its name, and how to earn
## it while it is locked ("Butter hat — Win Butterfingers"). Pure.
static func option_label(d: Dictionary, slot: String, id: String) -> String:
	if AwardRewards.award_for_item(slot, id) == "":
		return option_name(id)
	if AwardRewards.is_earned(d, slot, id):
		return AwardRewards.item_name(id)
	return "%s — %s" % [AwardRewards.item_name(id), AwardRewards.how_to_earn(slot, id)]  # i18n-ignore (both translated)


## The Awards tab's line for `award` on profile `d`. Pure.
static func award_line(d: Dictionary, award: String) -> String:
	var it: Dictionary = AwardRewards.items()[award]
	var won: int = AwardRewards.wins(d)[award]
	if won <= 0:
		return option_label(d, it.slot, it.item)
	return I18n.t("%s — earned (%s × %d)") % [AwardRewards.item_name(it.item), I18n.t(AwardRewards.title_of(award)), won]


static func label_for(id: String) -> String:
	return id.replace("_", " ").capitalize().substr(0, 1) + id.replace("_", " ").substr(1)


func _ready() -> void:
	color = Color(0.03, 0.03, 0.04, 0.97)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_load_saved()
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 28)
	add_child(margin)
	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 24)
	margin.add_child(cols)
	cols.add_child(_build_preview())
	cols.add_child(_build_editor())
	_fill_controls()
	_show()
	_mark_locks()
	visibility_changed.connect(_mark_locks)  # back from a heist: something may be earned now
	Profile.changed.connect(_mark_locks)
	var tab := str(Network.parse_dev_args(OS.get_cmdline_user_args()).customize_tab)  # --customize=TAB
	if TAB_IDS.has(tab):
		_tabs.current_tab = TAB_IDS.find(tab)
	var loaded := loaded_preset(_app)
	(_preset_buttons[loaded] if loaded >= 0 else _first).grab_focus.call_deferred()  # gamepads (K13)


# --- The preview ------------------------------------------------------------------------

func _build_preview() -> Control:
	var col := VBoxContainer.new()
	col.custom_minimum_size.x = 470
	col.add_theme_constant_override("separation", 8)
	var title := Label.new()
	title.text = "CHARACTER"
	title.add_theme_font_size_override("font_size", 28)
	col.add_child(title)
	var holder := SubViewportContainer.new()
	holder.stretch = true
	holder.size_flags_vertical = Control.SIZE_EXPAND_FILL
	holder.tooltip_text = "Drag to turn"
	holder.gui_input.connect(_on_preview_input)
	col.add_child(holder)
	var vp := SubViewport.new()
	vp.own_world_3d = true
	vp.msaa_3d = Viewport.MSAA_4X
	holder.add_child(vp)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.13, 0.15, 0.22)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color.WHITE
	env.environment.ambient_light_energy = 0.7
	vp.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-40, 150, 0)
	vp.add_child(sun)
	var cam := Camera3D.new()
	cam.fov = 26
	vp.add_child(cam)
	cam.look_at_from_position(Vector3(0, 1.25, -5.7), Vector3(0, 1.0, 0))  # the kit faces -Z; room for a tall hat (#443)
	kit = ToonKit.create()
	if kit != null:
		vp.add_child(kit)
		kit.rotation.y = -0.35
		kit.anim.animation_finished.connect(func(_clip: StringName) -> void: _rest())
	var beats := HBoxContainer.new()
	beats.add_theme_constant_override("separation", 6)
	col.add_child(beats)
	for i in BEAT_IDS.size():
		var btn := Button.new()
		btn.text = beat_names()[i]
		btn.tooltip_text = "Play this beat on your character"
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.pressed.connect(_play.bind(BEAT_IDS[i]))
		beats.add_child(btn)
	var mask := CheckButton.new()
	_mask_toggle = mask
	mask.text = "Mask"
	mask.tooltip_text = "Show the selected mask"
	mask.toggled.connect(func(on: bool) -> void:
		_masked = on
		_show())
	beats.add_child(mask)
	return col


func _on_preview_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		_dragging = e.pressed
	elif e is InputEventMouseMotion and _dragging and kit != null:
		kit.rotation.y += e.relative.x * 0.01


func _process(delta: float) -> void:
	if kit == null or not visible:
		return
	var turn := Input.get_axis("ui_page_up", "ui_page_down") if has_focus() else 0.0
	kit.rotation.y += turn * delta * 2.0


func _play(clip: String) -> void:
	if kit != null:
		kit.neutral()
		kit.play(clip)


func _rest() -> void:
	if kit != null:
		kit.neutral()
		kit.play("idle")


## Puts the edited look on the preview: the Locker's outfit colour, and its mask if asked.
func _show() -> void:
	if kit == null:
		return
	var shown := _app.duplicate(true)
	var outfit := Unlocks.get_def(_equipment.get("outfit", ""))
	var body: Color = outfit.look.color if not outfit.is_empty() else Color(0.2, 0.2, 0.22)
	shown.colors.body = "#" + body.to_html(false)
	shown.colors.gloves = "#" + body.darkened(0.42).to_html(false)
	kit.apply(shown, BELT)
	if _masked:
		var mask := Unlocks.get_def(_equipment.get("mask", ""))
		kit.set_masked(true, mask.look if not mask.is_empty() else ToonKit.DEFAULT_MASK)
	if not kit.anim.is_playing():
		kit.play("idle")


# --- The editor -------------------------------------------------------------------------

func _build_editor() -> Control:
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", 8)
	var presets := HBoxContainer.new()
	presets.add_theme_constant_override("separation", 6)
	col.add_child(presets)
	for i in PRESET_IDS.size():
		var btn := Button.new()
		btn.text = preset_names()[i]
		btn.tooltip_text = "Start from this character"
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.toggle_mode = true
		btn.button_group = _preset_group
		_preset_group.allow_unpress = true
		btn.pressed.connect(_use_preset.bind(PRESET_IDS[i]))
		presets.add_child(btn)
		_preset_buttons.append(btn)
		if _first == null:
			_first = btn
	var shuffle := Button.new()
	shuffle.text = "Shuffle"
	shuffle.tooltip_text = "Mix every part at random"
	shuffle.pressed.connect(_shuffle)
	presets.add_child(shuffle)

	var spec: Dictionary = ToonKitSpec.DATA
	var tabs := TabContainer.new()
	_tabs = tabs
	tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(tabs)
	var placed: Array[String] = []
	for ti in TAB_SLOTS.size():
		var t: Array = TAB_SLOTS[ti]
		var list := _tab(tabs, tab_names()[ti])
		for slot: String in t[0]:
			list.add_child(_option_row(slot, spec.options[slot].keys()))
		if ti == 0:
			list.add_child(_cosmetic_row("outfit"))
			list.add_child(_option_row("top", ToonKit.TOP_STYLES))
			list.add_child(_option_row("trousers", ToonKit.TROUSER_STYLES))
		if ti == 1:
			list.add_child(_cosmetic_row("mask"))
		for s: String in spec.sliders:
			for prefix: String in t[1]:
				if s.begins_with(prefix) and not s in placed:
					placed.append(s)
					list.add_child(_slider_row(s, spec.sliders[s]))
	var extras := _tab(tabs, tab_names()[4])
	for s: String in spec.sliders:
		if not s in placed:
			extras.add_child(_slider_row(s, spec.sliders[s]))
	for a: String in spec.options.accessories:
		var box := CheckBox.new()
		box.text = label_for(a)
		box.toggled.connect(_on_accessory.bind(a))
		extras.add_child(box)
		_controls["accessories/" + a] = box
	for c: String in spec.colors:
		if c in OUTFIT_COLORS:
			continue
		extras.add_child(_color_row(c))
	_build_awards(_tab(tabs, tab_names()[5]))

	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 8)
	col.add_child(foot)
	var save := Button.new()
	save.text = "Save"
	save.pressed.connect(_save)
	foot.add_child(save)
	var reset := Button.new()
	reset.text = "Undo changes"
	reset.tooltip_text = "Back to the character you last saved"
	reset.pressed.connect(func() -> void:
		_load_saved()
		_fill_controls()
		_show()
		_say(""))
	foot.add_child(reset)
	var close := Button.new()
	close.text = "Back"
	close.pressed.connect(func() -> void:
		hide()
		closed.emit())
	foot.add_child(close)
	_status = Label.new()
	_status.modulate = UiTheme.ACCENT
	_status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_status.clip_text = true  # a long note never pushes the buttons off the screen
	_status.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	foot.add_child(_status)
	return col


## The Awards tab (#443): the eight crew awards, what each unlocks and whether
## you have it yet, with a button to try it on.
func _build_awards(list: VBoxContainer) -> void:
	var intro := Label.new()
	intro.text = "Each crew award on the results screen unlocks one of these, the first time you win it."
	intro.modulate = UiTheme.TEXT_DIM
	intro.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	list.add_child(intro)
	var its := AwardRewards.items()
	for a: Dictionary in BlooperReel.AWARDS:
		if not its.has(a.id):
			continue
		var row := HBoxContainer.new()
		var l := Label.new()
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		l.clip_text = true
		row.add_child(l)
		_award_rows[a.id] = l
		var btn := Button.new()
		btn.text = "Try it on"
		btn.pressed.connect(_try_on.bind(its[a.id].slot, its[a.id].item))
		row.add_child(btn)
		list.add_child(row)


func _try_on(slot: String, item: String) -> void:
	if slot == "accessories":
		if not item in _app.options.accessories:
			_app.options.accessories.append(item)
	else:
		_app.options[slot] = item
	_changed()
	_fill_controls()


## Every reward item's label says whether it is still locked, and how to earn it.
func _mark_locks() -> void:
	var d: Dictionary = Profile.data
	for key: String in _controls:
		var slot := key.get_slice("/", 1)
		var c: Control = _controls[key]
		if key == "options/headwear":
			var pick := c as OptionButton
			for i in pick.item_count:
				pick.set_item_text(i, option_label(d, slot, pick.get_item_metadata(i)))
		elif key.begins_with("accessories/"):
			(c as CheckBox).text = option_label(d, "accessories", slot)
	for award: String in _award_rows:
		var l: Label = _award_rows[award]
		l.text = award_line(d, award)
		l.modulate = UiTheme.ACCENT if int(AwardRewards.wins(d)[award]) > 0 else UiTheme.TEXT_DIM


func _tab(tabs: TabContainer, title: String) -> VBoxContainer:
	var scroll := ScrollContainer.new()
	scroll.name = title
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	tabs.add_child(scroll)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 6)
	scroll.add_child(list)
	return list


func _row(title: String, control: Control) -> HBoxContainer:
	var row := HBoxContainer.new()
	var l := Label.new()
	l.text = title
	l.custom_minimum_size.x = 170
	row.add_child(l)
	control.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(control)
	return row


func _load_saved() -> void:
	_app = saved_look(Profile.data).duplicate(true)
	_equipment = Profile.data.equipped.duplicate()


func _cosmetic_row(kind: String) -> Control:
	var pick := OptionButton.new()
	for id in Unlocks.ids_of(kind):
		if id in Profile.data.owned:
			pick.add_item(tr(Unlocks.get_def(id).name))
			pick.set_item_metadata(pick.item_count - 1, id)
	pick.item_selected.connect(func(index: int) -> void:
		_equipment[kind] = pick.get_item_metadata(index)
		if kind == "mask":
			_masked = true
			_mask_toggle.set_pressed_no_signal(true)
		_changed())
	_equipment_picks[kind] = pick
	return _row(tr("Mask") if kind == "mask" else tr("Outfit"), pick)


## The list name for a kit option id: the wardrobe's own names, else label_for(). Pure.
static func option_name(id: String) -> String:
	match id:
		"parcel_cap": return I18n.t("Baseball cap")
		"jacket": return I18n.t("Jacket")
		"crew_neck": return I18n.t("Crew neck")
		"zip_hoodie": return I18n.t("Zip hoodie")
		"charcoal": return I18n.t("Charcoal")
		"denim": return I18n.t("Denim")
		"khaki": return I18n.t("Khaki")
	return label_for(id)


func _option_row(slot: String, ids: Array) -> Control:
	var pick := OptionButton.new()
	for id: String in ids:
		pick.add_item(option_name(id))
		pick.set_item_metadata(pick.item_count - 1, id)
	pick.item_selected.connect(func(i: int) -> void:
		if not _filling:
			_app.options[slot] = pick.get_item_metadata(i)
			_changed())
	_controls["options/" + slot] = pick
	var title := tr("Top") if slot == "top" else (tr("Trousers") if slot == "trousers" else label_for(slot))
	return _row(title, pick)


func _slider_row(id: String, bounds: Array) -> Control:
	var s := HSlider.new()
	s.min_value = bounds[0]
	s.max_value = bounds[1]
	s.step = (float(bounds[1]) - float(bounds[0])) / 100.0
	s.value_changed.connect(func(v: float) -> void:
		if not _filling:
			_app.sliders[id] = v
			_changed())
	_controls["sliders/" + id] = s
	return _row(label_for(id), s)


func _color_row(id: String) -> Control:
	var c := ColorPickerButton.new()
	c.edit_alpha = false
	c.custom_minimum_size.y = 28
	c.color_changed.connect(func(v: Color) -> void:
		if not _filling:
			_app.colors[id] = "#" + v.to_html(false)
			_changed())
	_controls["colors/" + id] = c
	return _row(label_for(id), c)


func _on_accessory(on: bool, id: String) -> void:
	if _filling:
		return
	var acc: Array = _app.options.accessories
	if on and not id in acc:
		acc.append(id)
	elif not on:
		acc.erase(id)
	_changed()


## Every control shows what `_app` holds (after a preset, a shuffle or an undo).
## Which preset `app` was started from (its index in PRESET_IDS), or -1 (a shuffle,
## the kit's default). Pure.
static func loaded_preset(app: Dictionary) -> int:
	return PRESET_IDS.find(str(app.get("id", "")))


## The preset the shown look started from shows pressed; none for a shuffle (#423).
func _mark_preset() -> void:
	var loaded := loaded_preset(_app)
	for i in _preset_buttons.size():
		_preset_buttons[i].set_pressed_no_signal(i == loaded)


func _fill_controls() -> void:
	_mark_preset()
	for kind in _equipment_picks:
		var pick: OptionButton = _equipment_picks[kind]
		for i in pick.item_count:
			if pick.get_item_metadata(i) == _equipment.get(kind):
				pick.select(i)
				break
	_filling = true
	for key: String in _controls:
		var group := key.get_slice("/", 0)
		var id := key.get_slice("/", 1)
		var c: Control = _controls[key]
		match group:
			"options":
				var pick := c as OptionButton
				for i in pick.item_count:
					if pick.get_item_metadata(i) == _app.options[id]:
						pick.select(i)
			"sliders":
				(c as HSlider).value = _app.sliders[id]
			"accessories":
				(c as CheckBox).button_pressed = id in _app.options.accessories
			"colors":
				var hex: String = _app.colors[id]
				(c as ColorPickerButton).color = Color(hex) if hex != "" else Color(_app.colors.skin).darkened(0.12)
	_filling = false


func _changed() -> void:
	_app = ToonKit.sanitize(_app).duplicate(true)
	_show()
	var locked := AwardRewards.locked_in(_app, Profile.data)
	if locked.is_empty():
		_say(I18n.t("Not saved yet"))
	else:
		_say(I18n.t("Preview only: %s") % AwardRewards.how_to_earn(locked[0][0], locked[0][1]))


func _say(text: String) -> void:
	if _status != null:
		_status.text = text


func _use_preset(id: String) -> void:
	_app = ToonKit.sanitize(JSON.parse_string(FileAccess.get_file_as_string(ToonKitSkin.APPEARANCES % id))).duplicate(true)
	_fill_controls()
	_show()
	_say(I18n.t("Not saved yet"))


func _shuffle() -> void:
	# appearance_for() remixes every part for seeds past the presets.
	var n := ToonKitSkin.PRESETS.size()
	_app = ToonKitSkin.appearance_for((randi() % 100000) * (n + 3) + n + randi() % 3).duplicate(true)
	_app.options.top = ToonKit.TOP_STYLES.pick_random()
	_app.options.trousers = ToonKit.TROUSER_STYLES.pick_random()
	_fill_controls()
	_show()
	_say(I18n.t("Not saved yet"))


## Saves the look. Reward items that aren't earned yet are taken off first (#443):
## the preview and the lists then show what was really saved.
func _save() -> void:
	var before := Profile.data.duplicate(true)
	var locked := AwardRewards.locked_in(_app, Profile.data)
	var look := AwardRewards.strip_locked(ToonKit.sanitize(_app), Profile.data)
	Profile.data["toon_look"] = look
	for kind: String in _equipment_picks:
		var id: String = _equipment.get(kind, "")
		if id in Profile.data.owned and Unlocks.get_def(id).get("kind") == kind:
			Profile.data.equipped[kind] = id
	var ok := Profile.save_profile()
	if not ok:
		Profile.data = before
		_say(I18n.t("Couldn't save"))
		return
	Profile.changed.emit()
	if not locked.is_empty():
		_app = look.duplicate(true)
		_fill_controls()
		_show()
	if locked.is_empty():
		_say(I18n.t("Saved"))
	else:
		_say(I18n.t("Saved without the locked items: %s") % AwardRewards.how_to_earn(locked[0][0], locked[0][1]))
