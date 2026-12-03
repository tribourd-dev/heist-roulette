extends GutTest
## First impression (the brief): the staging banner wraps inside the screen,
## and the full brief panel by the van fits the safe area, right of the
## centred prompt (K1), on 1920, 1280 and 800 px wide windows and at UI scale
## 1.5 (1280x720 / 1.5 = 853x480 px of layout).

const HeistScript := preload("res://scripts/gameplay/heist.gd")
const HudScript := preload("res://scripts/ui/hud.gd")

## The bank's real brief and job line, read once (one level built per file:
## several in one navigation map log edge errors).
var _lines := PackedStringArray()
var _job := ""
var _ways := 0


func before_all() -> void:
	var h: Node = HeistScript.new()
	add_child(h)
	_lines = h.brief_panel_lines()
	_job = h.job_brief_line()
	_ways = h.ways_in_count()
	remove_child(h)
	h.free()


func test_banner_half_keeps_a_margin() -> void:
	assert_eq(Hud.banner_half(1920.0), Hud.BANNER_HALF)
	assert_eq(Hud.banner_half(853.0), Hud.BANNER_HALF, "an 800 px banner fits 853 px")
	assert_eq(Hud.banner_half(700.0), 700.0 / 2.0 - 16.0)


func test_panel_columns_stay_clear_of_the_prompt() -> void:
	for w in [1920.0, 1280.0, 853.0, 800.0]:
		var col := BriefPanel.columns(w)
		assert_lte(col.x + col.y, w - BriefPanel.EDGE + 0.01, "%d: inside the right edge" % w)
		assert_gte(col.x, w / 2.0 + BriefPanel.PROMPT_HALF - 0.01, "%d: right of the prompt" % w)
		assert_gte(col.y, BriefPanel.MIN_WIDTH, "%d: wide enough to read" % w)


func test_full_brief_lists_everything_but_the_job() -> void:
	assert_string_starts_with(_lines[0], "THE JOB")
	var all := "\n".join(_lines)
	for b in BankLevel.BRIEF:
		assert_string_contains(all, b)
	assert_string_contains(all, "WAYS IN")
	assert_false(all.contains("MAIN JOB"), "the banner above shows the main job")
	assert_ne(_job, "", "the bank has a main job")
	assert_gt(_ways, 2)


func test_at_the_van_the_banner_drops_its_pointer() -> void:
	var text := HeistScript.staging_banner(true, _job, _ways, true)
	assert_eq(text.split("\n").size(), 2)
	assert_false(text.contains("Ways in"))


func test_reads_brief_by_the_van_not_at_spawn() -> void:
	for sp in HeistScript.SPAWN_POINTS:
		assert_false(HeistScript.reads_brief(sp), "spawn %s shows the short banner" % sp)
	assert_true(HeistScript.reads_brief(Vector3(0, 0.1, 5.5)), "in the van zone")
	# In the dispatch van (#395): the rack's aisle and the bulkhead's board.
	assert_true(HeistScript.reads_brief(Vector3(HeistScript.rack_aisle_x(), 0.1, HeistScript.RACK_Z0)), "at the tool rack")
	assert_true(HeistScript.reads_brief(Vector3(0, 0.1, 12.6)), "at the brief board")


## At `size`, the HUD's banner and brief panel (as by the van) stay on screen,
## the panel under the banner, the whole brief readable.
func _check_at(size: Vector2i) -> void:
	var vp := SubViewport.new()
	vp.size = size
	add_child_autofree(vp)
	var hud: Hud = HudScript.new()
	vp.add_child(hud)
	hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hud.set_banner(HeistScript.staging_banner(true, _job, _ways, true))
	hud.set_brief(_lines)
	await wait_process_frames(4)
	var screen := Rect2(Vector2.ZERO, Vector2(size))
	var banner := hud.banner_label().get_global_rect()
	var panel := hud.brief_panel().get_global_rect()
	assert_true(screen.encloses(banner), "%s: banner %s on screen" % [size, banner])
	assert_true(screen.encloses(panel), "%s: brief panel %s on screen" % [size, panel])
	assert_gte(panel.position.y, banner.end.y, "%s: the panel is under the banner" % size)
	assert_lte(hud.banner_label().get_line_count(), 4, "%s: the banner stays short" % size)
	assert_false(hud.brief_panel().overflows(), "%s: the whole brief fits" % size)


func test_layout_fits_every_window() -> void:
	for s in [Vector2i(1920, 1080), Vector2i(1280, 720), Vector2i(853, 480), Vector2i(853, 640), Vector2i(800, 600)]:
		await _check_at(s)


func test_the_panel_doesnt_flicker_on_its_edge() -> void:
	var edge := Vector3(0, 0.1, HeistScript.BRIEF_ZONE.position.z - 0.2)  # 0.2 m short of it
	assert_false(HeistScript.reads_brief(edge), "not yet in")
	assert_true(HeistScript.reads_brief(edge, true), "once in, a step back keeps it")
	var out := Vector3(0, 0.1, HeistScript.BRIEF_ZONE.position.z - HeistScript.BRIEF_MARGIN - 0.1)
	assert_false(HeistScript.reads_brief(out, true), "further back hides it")


func _hud_at(size: Vector2i) -> Hud:
	var vp := SubViewport.new()
	vp.size = size
	add_child_autofree(vp)
	var hud: Hud = HudScript.new()
	vp.add_child(hud)
	hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hud.set_banner(HeistScript.staging_banner(true, _job, _ways, true))
	hud.set_brief(_lines)
	return hud


func test_the_prompt_always_wins() -> void:
	# K1: on a narrow layout (1152x648 at UI scale 1.5) a long prompt hides the panel.
	var hud := _hud_at(Vector2i(768, 432))
	await wait_process_frames(3)
	hud.set_prompt("Hold E — Start the heist (everyone in the van zone comes along)")
	assert_false(hud.brief_panel().visible, "a long prompt over it hides it")
	hud.set_prompt("")
	assert_true(hud.brief_panel().visible, "back once the prompt goes")
	# At 1280 a usual prompt leaves it alone.
	var wide := _hud_at(Vector2i(1280, 720))
	await wait_process_frames(3)
	wide.set_prompt("Hold E — Start the heist")
	assert_true(wide.brief_panel().visible)
	assert_false(wide.prompt_rect().intersects(wide.brief_panel().get_global_rect()))


func test_the_panel_stays_above_captions() -> void:
	var hud := _hud_at(Vector2i(853, 480))
	var cap := Captions.new()
	hud.get_viewport().add_child(cap)  # same screen as the HUD
	cap.add_line("[Footsteps]")
	cap.add_line("[Sirens getting closer]")
	await wait_process_frames(4)
	assert_lte(hud.brief_panel().get_global_rect().end.y, cap.get_global_rect().position.y,
		"captions %s stay clear of the panel %s" % [cap.get_global_rect(), hud.brief_panel().get_global_rect()])
