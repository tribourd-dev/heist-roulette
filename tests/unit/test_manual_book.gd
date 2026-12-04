extends GutTest
## Heisting for Dummies as a book (#571): the pages, the polaroids' camera and
## the scribbled notes (ManualView, ManualPhotos, ManualNotes).

const TEMPLATES := [GBVaultRoutes.SOCIAL, GBVaultRoutes.QUIET, GBVaultRoutes.LOUD]


## Every candidate step of every route template, and the van.
func _all_steps() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for t: Array in TEMPLATES:
		for slot: Array in t:
			for s: Dictionary in slot:
				out.append(s)
	out.append(GBVaultRoutes.VAN)
	return out


func _view() -> ManualView:
	var v := ManualView.new()
	add_child_autofree(v)
	v.set_process(false)  # no heist here: refresh() would shut the book
	v.show()
	return v


func test_spreads() -> void:
	assert_eq(ManualView.spread_count(0), 1, "no route: the title and contents only")
	assert_eq(ManualView.spread_count(14), 5, "4 steps a spread, after the title")
	assert_eq(ManualView.spread_count(8), 3)
	assert_eq(ManualView.spread_of(0), 1)
	assert_eq(ManualView.spread_of(3), 1)
	assert_eq(ManualView.spread_of(4), 2)
	assert_eq(ManualView.spread_of(13), 4)
	assert_eq(ManualView.steps_on_page(0, 14), [] as Array[int], "the title page")
	assert_eq(ManualView.steps_on_page(1, 14), [] as Array[int], "the contents")
	assert_eq(ManualView.steps_on_page(2, 14), [0, 1] as Array[int])
	assert_eq(ManualView.steps_on_page(8, 14), [12, 13] as Array[int])
	assert_eq(ManualView.steps_on_page(9, 14), [] as Array[int], "past the end: the end page")
	for n in [8, 9, 13, 14]:
		var seen := 0
		for p in ManualView.spread_count(n) * 2:
			for i in ManualView.steps_on_page(p, n):
				assert_eq(ManualView.spread_of(i), p / 2, "step %d of %d is on the spread spread_of() says" % [i, n])
				seen += 1
		assert_eq(seen, n, "every step of %d is on a page once" % n)


func test_status() -> void:
	var done := PackedInt32Array([0, 1])
	var skipped := PackedInt32Array([2])
	assert_eq(ManualView.status_of(0, done, skipped, 3), "done")
	assert_eq(ManualView.status_of(2, done, skipped, 3), "skipped")
	assert_eq(ManualView.status_of(3, done, skipped, 3), "current")
	assert_eq(ManualView.status_of(4, done, skipped, 3), "todo")


func test_every_step_has_a_note_and_a_room() -> void:
	for s in _all_steps():
		assert_true(ManualNotes.NOTES.has(s.id), "a margin note for %s" % s.id)
		assert_false(ManualPhotos.room_of(String(s.room)).is_empty(), "a room to photograph for %s (%s)" % [s.id, s.room])
	assert_eq(ManualNotes.note_for("no_such_step"), ManualNotes.FALLBACK)
	for id: String in ManualNotes.NOTES:
		assert_lt((ManualNotes.NOTES[id] as String).length(), 60, "%s's note fits two lines of handwriting" % id)


func test_camera_stands_in_the_room() -> void:
	for code in ["HAL", "LOK", "VLT", "MTR", "PRS", "CEL", "TUN", "HST"]:
		var room := ManualPhotos.room_of(code)
		var r: Rect2 = room.rect
		var p := ManualPhotos.pose(room, false)
		var eye: Vector3 = p[0]
		assert_true(r.has_point(Vector2(eye.x, eye.z)), "%s: the camera stands inside the room" % code)
		assert_true(r.has_point(Vector2((p[1] as Vector3).x, (p[1] as Vector3).z)), "%s: and looks across it" % code)
		assert_almost_eq(eye.y, Storey.y(room.k) + ManualPhotos.EYE, 0.01, "%s: at eye height on its storey" % code)
		var m := ManualPhotos.pose(room, true)
		assert_almost_eq((m[0] as Vector3).x, -eye.x, 0.001, "%s: mirrored layouts mirror the camera" % code)
	assert_eq(ManualPhotos.pose({}, false), [], "no room, no photo")
	assert_true(ManualPhotos.room_of("XXX").is_empty())


func test_no_photos_headless() -> void:
	var v := _view()
	var lvl := Node3D.new()
	add_child_autofree(lvl)
	assert_false(ManualPhotos.can_take(), "the unit tests run headless")
	assert_null(v.photos().photo(lvl, "HAL"), "no renderer: an empty frame")
	assert_eq(v.photos().taken, 0)


## Every step's words fit beside its polaroid, on every page of a book made of
## all the candidate steps (the longest texts in every chapter), current or not.
func test_every_step_fits_its_page() -> void:
	var steps := _all_steps()
	var v := _view()
	var worst := -INF
	var at := ""
	for chunk in ceili(steps.size() / 14.0):
		var route := {"id": "test%d" % chunk, "name": "The Smooth Talk", "steps": steps.slice(chunk * 14, chunk * 14 + 14)}
		var n: int = route.steps.size()
		for current in n:
			# Every step once as the current one (YOU ARE HERE beside its number), the rest done.
			var done := PackedInt32Array()
			for i in current:
				done.append(i)
			v._was_on = false
			v.show_state(null, route, done, PackedInt32Array(), current)
			await wait_physics_frames(2)
			var o := v.overflow()
			if o > worst:
				worst = o
				at = "%s step %d" % [route.steps[current].id, current + 1]
		for sp in ManualView.spread_count(n):
			v.spread = sp
			v._draw_spread()
			await wait_physics_frames(2)
			if v.overflow() > worst:
				worst = v.overflow()
				at = "%s spread %d" % [route.id, sp]
	assert_lte(worst, 0.0, "the words fit their page (worst %.1f px over, at %s)" % [worst, at])


func test_opens_at_the_current_step_and_follows_it() -> void:
	var v := _view()
	var steps: Array = _all_steps().slice(0, 14)
	var route := {"id": "r", "name": "The Smooth Talk", "steps": steps}
	v.show_state(null, route, PackedInt32Array([0, 1, 2, 3, 4]), PackedInt32Array(), 5)
	assert_eq(v.spread, 2, "opens at step 6's spread")
	assert_string_contains(v.page(), I18n.t(steps[5].long))
	assert_string_contains(v.page(), ManualNotes.note_for(steps[5].id), "its margin note")
	assert_string_contains(v.page(), I18n.t(ManualNotes.HERE), "YOU ARE HERE on the current step")
	v.turn_to(0)
	await wait_seconds(ManualView.TURN_TIME * 2.0 + 0.1)
	assert_eq(v.spread, 0, "the reader turns back to the title")
	assert_string_contains(v.page(), I18n.t(ManualItem.TITLE_TEXT))
	assert_string_contains(v.page(), I18n.t(ManualView.CONTENTS_TITLE))
	v.show_state(null, route, PackedInt32Array([0, 1, 2, 3, 4, 5, 6, 7, 8]), PackedInt32Array(), 9)
	await wait_seconds(ManualView.TURN_TIME * 2.0 + 0.1)
	v.show_state(null, route, PackedInt32Array([0, 1, 2, 3, 4, 5, 6, 7, 8]), PackedInt32Array(), 9)
	assert_eq(v.spread, 3, "the crew moved on: the book turns to step 10")
	v.turn_to(99)
	await wait_seconds(ManualView.TURN_TIME * 2.0 + 0.1)
	assert_eq(v.spread, ManualView.spread_count(14) - 1, "no turning past the end")
	assert_string_contains(v.page(), I18n.t(ManualView.END_TITLE), "the end page after the last step")


func test_no_route() -> void:
	var v := _view()
	v.show_state(null, {}, PackedInt32Array(), PackedInt32Array(), 0)
	assert_eq(v.spread, 0)
	assert_string_contains(v.page(), I18n.t(ManualView.NO_ROUTE_TEXT))
	v.turn_to(1)
	assert_eq(v.spread, 0, "nothing to turn to")


func test_skipped_and_done_marks() -> void:
	var v := _view()
	var steps: Array = _all_steps().slice(0, 4)
	v.show_state(null, {"id": "r", "name": "x", "steps": steps}, PackedInt32Array([0]), PackedInt32Array([1]), 2)
	var text := v.page()
	assert_string_contains(text, I18n.t(ManualNotes.DONE), "a done step is stamped")
	assert_string_contains(text, I18n.t(ManualNotes.SKIPPED), "a skipped one gets a shrug")
	assert_false(text.contains(ManualNotes.note_for(steps[1].id)), "instead of its tip")


## A translation 40% longer than the English still fits: the print gets smaller.
func test_longer_translation_fits() -> void:
	var v := _view()
	var steps: Array = []
	for s in _all_steps().slice(0, 14):
		var long: Dictionary = s.duplicate()
		var extra: String = (s.long as String).substr(0, int((s.long as String).length() * 0.4))
		long.long = "%s %s" % [s.long, extra]
		long.id = "unknown_%s" % s.id  # the fallback note
		steps.append(long)
	var route := {"id": "long", "name": "x", "steps": steps}
	var worst := -INF
	for sp in range(1, ManualView.spread_count(steps.size())):
		v._was_on = false
		v.show_state(null, route, PackedInt32Array(), PackedInt32Array(), (sp - 1) * 4)
		await wait_physics_frames(2)
		worst = maxf(worst, v.overflow())
	assert_lte(worst, 0.0, "40%% longer text fits its page (worst %.1f px over)" % worst)
	var big: Array = v.fit_sizes("", "short", "short", 200.0, 260.0)
	assert_eq(big, ManualView.SIZES[0], "short words keep the biggest print")


func test_a_turn_asked_mid_flip_happens_after_it() -> void:
	var v := _view()
	var route := {"id": "r", "name": "x", "steps": _all_steps().slice(0, 14)}
	v.show_state(null, route, PackedInt32Array(), PackedInt32Array(), 0)
	assert_eq(v.spread, 1)
	v.turn_to(2)
	v.turn_to(4)  # while the first flip runs
	await wait_seconds(ManualView.TURN_TIME * 5.0 + 0.2)
	assert_eq(v.spread, 4, "the second turn wasn't lost")


func test_book_never_takes_the_mouse() -> void:
	var v := _view()
	v.show_state(null, {"id": "r", "name": "x", "steps": _all_steps().slice(0, 14)}, PackedInt32Array([0]), PackedInt32Array([1]), 2)
	var stack: Array[Node] = [v]
	var n := 0
	while not stack.is_empty():
		var c: Node = stack.pop_back()
		if c is Control:
			assert_eq((c as Control).mouse_filter, Control.MOUSE_FILTER_IGNORE, "%s ignores the mouse" % c.get_path())
			n += 1
		stack.append_array(c.get_children())
	assert_gt(n, 20)


func test_forget() -> void:
	var v := _view()
	v.photos().taken = 3
	v.photos().forget()
	assert_eq(v.photos().taken, 0, "a new heist, new photos")
	assert_null(v.photos().photo(null, "HAL"))
