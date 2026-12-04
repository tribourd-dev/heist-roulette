extends GutTest
## The Lineup's ballot as a mugshot line-up (#376 + #424): the suspects stand
## against the height chart with name placards (the crew photo's stage), you
## vote by clicking one or their button, an arrow marks your pick, you can't
## pick yourself, and it fits on screen at 1280x720 and 853x480.
## Each suspect wears their own saved look; a tucked crew photo stands still.

const ME := 1
const ACE := 2
const ROOK := 3
const MOUSE := 4


func _suspects() -> Array:
	return [
		{"id": ROOK, "name": "Rook", "outfit": "", "mask": ""},
		{"id": ME, "name": "Me", "outfit": "", "mask": ""},
		{"id": MOUSE, "name": "Mouse", "outfit": "outfit_x", "mask": "mask_clown"},
		{"id": ACE, "name": "Ace"},
	]


# --- The line-up (pure) ------------------------------------------------------------

func test_the_mugshots_give_nothing_away() -> void:
	var photo := CrewPhoto.lineup_photo(_suspects())
	assert_eq(photo.mood, CrewPhoto.BUSTED, "the height chart")
	var ids: Array = photo.crew.map(func(c: Dictionary) -> int: return int(c.id))
	assert_eq(ids, [ME, ACE, ROOK, MOUSE], "in id order, like the photo")
	for c: Dictionary in photo.crew:
		assert_eq(c.props, ["placard"], "%d: a placard, no phone, no cuffs" % c.id)
		assert_ne(c.pose, "phone")
		assert_false(c.singed)
	assert_eq([photo.crew[3].outfit, photo.crew[3].mask], ["outfit_x", "mask_clown"], "their own look")
	assert_eq(photo.crew[1].outfit, "", "a suspect without a look is fine")
	assert_lt(var_to_bytes(_suspects()).size(), 1024, "the RPC stays small")


func test_long_names_fit_the_placard() -> void:
	var f := ThemeDB.fallback_font
	assert_eq(PhotoStage.placard_font("Mo", f), 40)
	for name in ["Crew 4242", "x".repeat(BlooperReel.NAME_MAX), "W".repeat(BlooperReel.NAME_MAX), "银行大劫案的老鼠"]:
		var size := PhotoStage.placard_font(name, f)
		assert_lt(size, 40, "%s: smaller than a short name" % name)
		assert_gte(size, 16, "%s: never too small to read" % name)
		if size > 16:
			assert_lte(f.get_string_size(name, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x, PhotoStage.PLACARD_PX + 1.0, "%s fits the board" % name)


func test_each_suspect_brings_their_own_face() -> void:
	var look := {"preset": "blinker"}
	var s := Roles.suspect_for(7, "Mo", {"outfit": "outfit_x", "mask": "mask_clown", "toon_look": look})
	assert_eq([s.id, s.name, s.outfit, s.mask], [7, "Mo", "outfit_x", "mask_clown"])
	assert_eq(s.look, ToonKit.sanitize(look), "their saved Character-screen look, bounded")
	for prof in [null, {}, {"rank": 3}, {"toon_look": "junk"}]:
		var b := Roles.suspect_for(4242, "Crew 4242", prof)
		assert_eq([b.outfit, b.mask, b.look], ["", "", {}], "%s: a bot or a peer with no profile: drawn from their id" % [prof])
	var photo := CrewPhoto.lineup_photo([s])
	assert_eq(photo.crew[0].look, s.look, "the mugshot wears it")


# --- On screen -----------------------------------------------------------------------

var _picks: Array = []


func _screen_at(size: Vector2i) -> LineupScreen:
	var vp := SubViewport.new()
	vp.size = size
	add_child_autofree(vp)
	var s := LineupScreen.new()
	s.setup(_suspects(), Lineup.LINEUP_TIME, 3, ME)
	_picks = []
	s.picked.connect(func(p: int) -> void: _picks.append(p))
	vp.add_child(s)
	await wait_process_frames(4)
	return s


func _click(s: LineupScreen, at: Vector2) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = true
	e.position = at
	s.picture().gui_input.emit(e)


func test_it_fits_and_never_covers_the_buttons() -> void:
	for size in [Vector2i(1280, 720), Vector2i(853, 480)]:
		var s := await _screen_at(size)
		var pic := s.picture().get_global_rect()
		var screen := Rect2(Vector2.ZERO, Vector2(size))
		assert_true(screen.encloses(pic), "%s: the line-up %s on screen" % [size, pic])
		assert_gt(pic.size.y, size.y * 0.35, "%s: big enough to see faces (%s)" % [size, pic.size])
		for id in [ACE, ROOK, MOUSE, Lineup.NOBODY]:
			var b: Button = s._buttons[id]
			assert_true(screen.encloses(b.get_global_rect()), "%s: button %d on screen" % [size, id])
			assert_false(pic.intersects(b.get_global_rect()), "%s: button %d clear of the line-up" % [size, id])
		assert_false(s._buttons.has(ME), "no button for yourself")


func test_clicking_a_suspect_votes_for_them() -> void:
	var s := await _screen_at(Vector2i(1280, 720))
	for id in [ACE, ROOK, MOUSE]:
		var at := s.point_of(id)
		assert_eq(s.suspect_at(at), id, "the click lands on %d" % id)
		_click(s, at)
		assert_eq(s.current_pick(), id)
		assert_true(s.arrow_shown(), "an arrow over %d" % id)
	assert_eq(_picks, [ACE, ROOK, MOUSE], "each click told the host")


func test_left_to_right_in_id_order() -> void:
	var s := await _screen_at(Vector2i(1280, 720))
	var xs: Array = [ME, ACE, ROOK, MOUSE].map(func(id: int) -> float: return s.point_of(id).x)
	var sorted := xs.duplicate()
	sorted.sort()
	assert_eq(xs, sorted)


func test_not_yourself_and_not_the_wall() -> void:
	var s := await _screen_at(Vector2i(1280, 720))
	_click(s, s.point_of(ME))
	assert_eq(s.current_pick(), -1, "you can't point at yourself")
	_click(s, Vector2(2, 2))
	assert_eq(s.current_pick(), -1, "the wall is nobody")
	s.choose(ME)
	assert_eq(s.current_pick(), -1, "not by script either")
	assert_eq(_picks, [])


func test_the_buttons_still_vote_and_no_saboteur_drops_the_arrow() -> void:
	var s := await _screen_at(Vector2i(853, 480))
	(s._buttons[ROOK] as Button).pressed.emit()
	assert_eq(s.current_pick(), ROOK)
	assert_true(s.arrow_shown())
	(s._buttons[Lineup.NOBODY] as Button).pressed.emit()
	assert_eq(s.current_pick(), Lineup.NOBODY)
	assert_false(s.arrow_shown(), "nobody to point at")
	assert_eq(_picks, [ROOK, Lineup.NOBODY])


func test_the_host_builds_suspects_with_their_looks() -> void:
	assert_string_contains(FileAccess.get_file_as_string("res://scripts/gameplay/roles.gd"), "suspects.append(suspect_for(")


## The picture letterboxed (a frame that isn't 16:9): clicks still land on the
## right person. Checked against the image's drawn rect worked out here, not
## through the screen's own mapping.
func test_clicks_land_when_letterboxed() -> void:
	var s := await _screen_at(Vector2i(853, 480))
	var pic := s.picture()
	var holder := Control.new()  # out of the layout, so the shape we give it sticks
	s.add_child(holder)
	pic.reparent(holder, false)
	for shape in [Vector2(700, 200), Vector2(300, 300)]:
		pic.custom_minimum_size = Vector2.ZERO
		pic.position = Vector2.ZERO
		pic.size = shape
		await wait_process_frames(2)
		assert_eq(pic.size, shape)
		var k := minf(shape.x / 960.0, shape.y / 540.0)
		var drawn := Rect2((shape - Vector2(960, 540) * k) / 2.0, Vector2(960, 540) * k)
		var last := -INF
		for id in [ME, ACE, ROOK, MOUSE]:
			var at := s.point_of(id)
			assert_true(drawn.has_point(at), "%s: %d at %s inside the drawn picture %s" % [shape, id, at, drawn])
			assert_gt(at.x, last, "%s: left to right" % shape)
			last = at.x
			if id != ME:
				assert_eq(s.suspect_at(at), id, "%s: the click lands on %d" % [shape, id])
		assert_eq(s.suspect_at(drawn.position - Vector2(1, 1)), 0, "%s: the bars are nobody" % shape)


func test_member_at_fixed_points() -> void:
	var s := await _screen_at(Vector2i(1280, 720))
	var stage: PhotoStage = s._stage
	# 4 people, 1.2 m apart, centred: ME at x=-1.8 is left of centre, MOUSE at 1.8 right of it.
	assert_eq(stage.member_at(Vector2(480, 30)), 0, "the wall above their heads")
	assert_eq(stage.member_at(Vector2(30, 300)), 0, "the far left edge")
	assert_eq(stage.member_at(Vector2(380, 300)), ACE, "left of centre is ACE")
	assert_eq(stage.member_at(Vector2(580, 300)), ROOK, "right of centre is ROOK")


## The crew photo tucked away: its bodies stop (a Node3D under a SubViewport
## is always "visible", so the view tells the stage).
func test_a_tucked_photo_stops_animating() -> void:
	var view := CrewPhotoView.new()
	add_child_autofree(view)
	view.develop(CrewPhoto.lineup_photo(_suspects()))
	var stage: PhotoStage = view._stage
	assert_not_null(stage)
	assert_true(stage.active, "up: moving")
	view.tuck()
	assert_false(stage.active, "tucked: still")
	view.open()
	assert_true(stage.active)
