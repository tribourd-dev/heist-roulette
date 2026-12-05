extends GutTest
## The crew photo (#424): crew_photo.gd's pure rules (mood, poses, props,
## caption, the payload the host sends) and the polaroid on the results screen.

const MO := 1
const ACE := 2
const ROOK := 3
const MOUSE := 4


class FakeLevel:
	extends Node
	var level_id := "training"


func _player(id: int, name: String, extra := {}) -> Dictionary:
	var p := {"id": id, "name": name, "escaped": true, "cuffed": false, "tied": false, "outfit": "", "mask": ""}
	p.merge(extra, true)
	return p


func _crew(extra := {}) -> Array:
	return [_player(MOUSE, "Mouse", extra.get(MOUSE, {})), _player(MO, "Mo", extra.get(MO, {})),
		_player(ACE, "Ace", extra.get(ACE, {})), _player(ROOK, "Rook", extra.get(ROOK, {}))]


func _ctx(extra := {}, players := []) -> Dictionary:
	var c := {"players": players if not players.is_empty() else _crew(), "success": true, "alarm": false,
		"assault": false, "saboteur": -1, "left": 0}
	c.merge(extra, true)
	return c


func _by_id(photo: Dictionary, id: int) -> Dictionary:
	for c: Dictionary in photo.crew:
		if int(c.id) == id:
			return c
	return {}


# --- Mood and poses -------------------------------------------------------------

func test_mood_follows_the_outcome() -> void:
	assert_eq(CrewPhoto.mood_for(true, false), CrewPhoto.CLEAN)
	assert_eq(CrewPhoto.mood_for(true, true), CrewPhoto.LOUD)
	assert_eq(CrewPhoto.mood_for(false, false), CrewPhoto.BUSTED)
	assert_eq(CrewPhoto.mood_for(false, true), CrewPhoto.BUSTED)


func test_pose_priorities() -> void:
	var all := {"escaped": true, "tied": true, "cuffed": true, "statue": true, "saboteur": true, "mule": true}
	assert_eq(CrewPhoto.pose_for(all, CrewPhoto.CLEAN).pose, "tied", "tied beats everything")
	all.tied = false
	assert_eq(CrewPhoto.pose_for(all, CrewPhoto.CLEAN).pose, "hands_up", "then cuffs")
	assert_has(CrewPhoto.pose_for(all, CrewPhoto.CLEAN).props, "cuffs")
	all.cuffed = false
	var statue := CrewPhoto.pose_for(all, CrewPhoto.CLEAN)
	assert_eq([statue.pose, statue.props.has("statue")], ["carry", true], "then the statue")
	all.statue = false
	assert_eq(CrewPhoto.pose_for(all, CrewPhoto.CLEAN).pose, "phone", "then the saboteur, on the phone")
	all.saboteur = false
	var mule := CrewPhoto.pose_for(all, CrewPhoto.CLEAN)
	assert_eq([mule.pose, mule.props], ["carry", ["bag"]], "the top carrier holds the bag")


func test_left_behind_players_look_shocked_or_cower() -> void:
	assert_eq(CrewPhoto.pose_for({"escaped": false, "van_left": true}, CrewPhoto.CLEAN).pose, "shocked")
	assert_eq(CrewPhoto.pose_for({"escaped": false, "van_left": false}, CrewPhoto.BUSTED).pose, "cower")


func test_a_loud_run_singes_everyone() -> void:
	var p := CrewPhoto.pose_for({"escaped": true}, CrewPhoto.LOUD)
	assert_true(p.singed)
	assert_has(p.props, "soot")
	var nabbed := CrewPhoto.pose_for({"escaped": true, "nabbed": 1}, CrewPhoto.CLEAN)
	assert_true(nabbed.singed, "a guard's grab dishevels you even on a clean run")
	assert_false(CrewPhoto.pose_for({"escaped": true}, CrewPhoto.CLEAN).singed)


func test_every_pose_and_prop_is_known() -> void:
	for mood: String in [CrewPhoto.CLEAN, CrewPhoto.LOUD, CrewPhoto.BUSTED]:
		for poses: Array in [CrewPhoto.ESCAPED_POSES[mood]]:
			for p: String in poses:
				assert_has(ToonBody.POSE_NAMES, p, "%s: %s" % [mood, p])
		for flags: Dictionary in [{"tied": true}, {"cuffed": true}, {"statue": true}, {"saboteur": true},
				{"escaped": false}, {"escaped": true, "mule": true}, {"escaped": true, "bonked": 1}, {"escaped": true, "nth": 1}]:
			var pick := CrewPhoto.pose_for(flags, mood)
			assert_has(ToonBody.POSE_NAMES, pick.pose, "%s %s" % [mood, flags])
			for prop: String in pick.props:
				assert_has(CrewPhoto.PROPS, prop)


# --- The whole photo ---------------------------------------------------------------

func test_a_clean_run_poses_a_smug_crew() -> void:
	var f := {"carried": {ACE: 7500, ROOK: 2500}, "n": {}}
	var photo := CrewPhoto.build(f, _ctx())
	assert_eq(photo.mood, CrewPhoto.CLEAN)
	assert_eq(photo.crew.map(func(c: Dictionary) -> int: return int(c.id)), [MO, ACE, ROOK, MOUSE], "in id order, whatever came first")
	assert_eq(_by_id(photo, ACE).pose, "carry", "the top carrier holds the bag")
	var poses := {}
	for c: Dictionary in photo.crew:
		if int(c.id) != ACE:
			assert_has(c.props, "cash", "%d: cash in hand" % c.id)
			poses[c.pose] = true
	assert_gt(poses.size(), 1, "not all stood alike")
	assert_eq(I18n.show(photo.caption), "The Crew, moments before retiring. Again.")
	assert_eq(I18n.show(CrewPhoto.build(f, _ctx({"left": 500})).caption), "The Crew, moments before the champagne.")


func test_a_disaster_lines_them_up_with_cuffs_and_rope() -> void:
	var crew := _crew({MO: {"escaped": false, "cuffed": true}, ACE: {"escaped": false, "tied": true},
		ROOK: {"escaped": false, "cuffed": true}, MOUSE: {"escaped": false, "cuffed": true}})
	var photo := CrewPhoto.build({}, _ctx({"success": false}, crew))
	assert_eq(photo.mood, CrewPhoto.BUSTED)
	assert_eq(_by_id(photo, ACE).pose, "tied")
	assert_has(_by_id(photo, ACE).props, "rope")
	assert_eq(_by_id(photo, MO).pose, "hands_up")
	assert_eq(I18n.show(photo.caption), "The Crew, moments before a very long ride.")
	crew = _crew({MO: {"escaped": false}, ACE: {"escaped": false}, ROOK: {"escaped": false}, MOUSE: {"escaped": false}})
	photo = CrewPhoto.build({}, _ctx({"success": false}, crew))
	assert_eq(I18n.show(photo.caption), "The Crew, moments before their mugshots.")
	assert_has(_by_id(photo, MO).props, "placard", "a lineup placard with their name")


func test_the_statue_and_the_saboteur() -> void:
	var f := {"statue": {"by": ROOK, "dents": 1}, "n": {}}
	var photo := CrewPhoto.build(f, _ctx({"saboteur": MOUSE}))
	assert_has(_by_id(photo, ROOK).props, "statue")
	assert_eq(_by_id(photo, MOUSE).pose, "phone", "caught on the phone")
	assert_eq(I18n.show(photo.caption), "The Crew and one (1) statue, moments before the bank noticed.")
	assert_eq(I18n.show(CrewPhoto.build({}, _ctx({"alarm": true})).caption),
		"The Crew, moments before anyone mentioned the sirens.")


func test_names_are_cut_and_looks_carried() -> void:
	var crew := [_player(MO, "The Extremely Sneaky Player With A Long Name", {"outfit": "outfit_x", "mask": "mask_clown"})]
	var c: Dictionary = CrewPhoto.build({}, _ctx({}, crew)).crew[0]
	assert_lte(c.name.length(), BlooperReel.NAME_MAX)
	assert_eq([c.outfit, c.mask], ["outfit_x", "mask_clown"])


func test_the_payload_is_small() -> void:
	var crew := []
	for id in [MO, ACE, ROOK, MOUSE]:
		crew.append(_player(id, "x".repeat(32), {"outfit": "outfit_neon_suit", "mask": "mask_graduate", "escaped": false, "cuffed": true}))
	var photo := CrewPhoto.build({"statue": {"by": MO}}, _ctx({"success": false, "alarm": true, "saboteur": ACE}, crew))
	assert_lt(var_to_bytes(photo).size(), 2048, "a few hundred bytes, not a picture")


func test_no_photo_in_the_practice_warehouse() -> void:
	var lvl := FakeLevel.new()
	add_child_autofree(lvl)
	assert_eq(CrewPhoto.build_for(lvl, {}, {}, null), {})
	assert_eq(CrewPhoto.build_for(null, {}, {}, null), {})


# --- On the results screen -------------------------------------------------------

func _results_at(size: Vector2i, photo: Dictionary) -> ResultsScreen:
	var vp := SubViewport.new()
	vp.size = size
	add_child_autofree(vp)
	var r: ResultsScreen = preload("res://scenes/ui/results_screen.tscn").instantiate()
	vp.add_child(r)
	r.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	r.show_result(true, true)
	r.set_reveal({"winner": "crew", "saboteur": -1, "objectives": {}, "photo": photo})
	r.update_body(I18n.pack("Clean getaway! The crew escaped with $%s.", ["7,500"]),
		[{"id": MO, "name": "Mo", "status": I18n.pack("escaped")}])
	await wait_process_frames(4)
	return r


func test_the_photo_pops_up_and_never_covers_the_buttons() -> void:
	var photo := CrewPhoto.build({"carried": {MO: 100}}, _ctx())
	for s in [Vector2i(1280, 720), Vector2i(853, 480)]:
		var r := await _results_at(s, photo)
		var view := r.crew_photo()
		assert_true(view.is_open(), "%s: up when the reveal arrives" % s)
		assert_true(r.photo_button().visible)
		assert_eq(view.photo().crew.size(), 4)
		var card: Control = view.get_child(1)
		var row: Control = r.photo_button().get_parent()
		assert_false(card.get_global_rect().intersects(row.get_global_rect()), "%s: card %s clear of the buttons %s" % [s, card.get_global_rect(), row.get_global_rect()])
		assert_true(Rect2(Vector2.ZERO, Vector2(s)).encloses(card.get_global_rect()), "%s: on screen" % s)


func test_a_bigger_font_still_never_covers_the_buttons() -> void:
	# A taller buttons row than the layout guessed (a big font, another
	# language's glyphs): the picture shrinks, the card stays clear.
	var photo := CrewPhoto.build({"carried": {MO: 100}}, _ctx())
	var r := await _results_at(Vector2i(1280, 720), photo)
	var big := Theme.new()
	big.default_font_size = 40
	r.crew_photo().theme = big
	r.crew_photo().place(r.crew_photo()._area)
	await wait_process_frames(2)
	var card: Control = r.crew_photo().get_child(1)
	var row: Control = r.photo_button().get_parent()
	assert_false(card.get_global_rect().intersects(row.get_global_rect()), "card %s clear of the buttons %s" % [card.get_global_rect(), row.get_global_rect()])


func test_the_button_brings_it_back_and_a_new_heist_clears_it() -> void:
	var r := await _results_at(Vector2i(1280, 720), CrewPhoto.build({}, _ctx()))
	var view := r.crew_photo()
	view.tuck()
	assert_false(view.is_open())
	r.photo_button().pressed.emit()
	assert_true(view.is_open(), "the button opens it again")
	r.clear_reveal()
	assert_false(view.has_photo())
	assert_false(r.photo_button().visible)


func test_no_photo_no_button() -> void:
	var r := await _results_at(Vector2i(1280, 720), {})
	assert_false(r.crew_photo().is_open())
	assert_false(r.photo_button().visible)


func test_the_summary_is_the_same_for_the_same_payload() -> void:
	var photo := CrewPhoto.build({"carried": {ACE: 10}}, _ctx({"saboteur": MO}))
	var copy: Dictionary = bytes_to_var(var_to_bytes(photo))  # as an RPC delivers it
	assert_eq(CrewPhotoView.summary(copy), CrewPhotoView.summary(photo))
	assert_string_contains(CrewPhotoView.summary(photo), "1:phone+phone")


func test_file_names_and_line_up() -> void:
	assert_eq(CrewPhotoView.file_name({"year": 2026, "month": 12, "day": 3, "hour": 9, "minute": 5, "second": 7}),
		"crew_20261203_090507.png")
	assert_eq(CrewPhotoView.line_up(1), [0.0] as Array[float])
	var xs := CrewPhotoView.line_up(4)
	assert_almost_eq(xs[0] + xs[3], 0.0, 0.001, "centred")
	assert_almost_eq(xs[1] - xs[0], CrewPhotoView.SPACING, 0.001)
