extends GutTest
## The slow-mo replay (#426): moment_replay.gd's pure rules (which events are
## moments, cutting a clip from the ring, sampling and playback speed, the
## payload's size) and the recorder's bounds; replay_view.gd on the results.


## `n` frames at RATE: player p1 walking +x from the origin, a guard standing
## at (dx, 0, 0), and a bag far away.
func _frames(n: int, dx := 3.0, far := 40.0) -> Array:
	var out: Array = []
	for i in n:
		var t := i / MomentReplay.RATE
		out.append({"t": t, "e": {
			"p1": [Vector3(t, 0, 0), 0.5, "walk"],
			"n7": [Vector3(dx, 0, 0), PI, "torch" if i < n / 2 else "out"],
			"i9": [Vector3(far, 0, 0), 0.0, "show"],
		}})
	return out


const META := {"p1": {"t": "p", "id": 1, "outfit": "", "mask": ""}, "n7": {"t": "n", "role": "guard", "name": "G", "color": Color.WHITE},
	"i9": {"t": "i", "model": "bag"}}


func test_moments_score_and_name_who() -> void:
	var m := MomentReplay.moment_for("statue_crashed", {"by": 3})
	assert_eq([m.kind, m.who], ["statue_crashed", 3])
	assert_gt(m.score, MomentReplay.moment_for("bag_thrown", {"by": 3}).score, "a crash beats a throw")
	assert_eq(MomentReplay.moment_for("teammate_bonked", {"by": 2, "id": 4}).who, 2, "the thrower, as the reel counts it")
	assert_eq(MomentReplay.moment_for("caught", {"id": 5}).who, 5)
	assert_eq(MomentReplay.moment_for("masked_up", {"by": 1}), {}, "not funny")
	assert_eq(MomentReplay.moment_for("teammate_bonked", {}), {}, "needs a name")
	assert_eq(MomentReplay.moment_for("alarm_raised", {}).who, 0, "the alarm has a line for nobody")


func test_every_moment_has_a_line() -> void:
	for kind: String in MomentReplay.MOMENTS:
		assert_ne(I18n.show(MomentReplay.caption(kind, "Mo")), "", kind)
		assert_string_contains(I18n.show(MomentReplay.caption(kind, "Mo")), "Mo", kind)


func test_a_clip_is_the_seconds_around_the_moment() -> void:
	var frames := _frames(60, 4.5)  # 6 s
	var clip := MomentReplay.cut(frames, META, {"kind": "tripped", "score": 7.5, "t": 3.0, "focus": "p1", "caption": "x"})
	var n := int((MomentReplay.PRE + MomentReplay.POST) * MomentReplay.RATE) + 1
	assert_eq(clip.ents[0].p.size(), n, "PRE + POST seconds of frames")
	assert_eq(clip.event, int(MomentReplay.PRE * MomentReplay.RATE), "the moment's frame")
	assert_almost_eq((clip.focus as Vector3).x, 3.0, 0.01, "focused on who it happened to")
	assert_eq(clip.ents.size(), 2, "the far bag isn't in it")
	assert_eq(clip.ents[0].m.t, "p", "nearest first")
	assert_has(clip.poses, "out", "pose names travel once")


func test_clip_entity_count_is_capped() -> void:
	var frames: Array = []
	for i in 30:
		var e := {}
		for k in 40:
			e["n%d" % k] = [Vector3(k * 0.1, 0, 0), 0.0, ""]
		frames.append({"t": i / MomentReplay.RATE, "e": e})
	var clip := MomentReplay.cut(frames, {}, {"kind": "x", "t": 1.5, "focus": ""})
	assert_eq(clip.ents.size(), MomentReplay.MAX_ENTS)


func test_too_few_frames_is_no_clip() -> void:
	assert_eq(MomentReplay.cut([], META, {"t": 1.0}), {})
	assert_eq(MomentReplay.cut(_frames(1), META, {"t": 0.0}), {})


func test_something_missing_in_some_frames_holds_its_place() -> void:
	var frames := _frames(20)
	for i in range(10, 20):
		frames[i].e.erase("n7")  # e.g. it left the level
	var clip := MomentReplay.cut(frames, META, {"kind": "x", "t": 1.0, "focus": "p1"})
	var guard: Dictionary = clip.ents.filter(func(e: Dictionary) -> bool: return e.m.t == "n")[0]
	assert_eq(guard.p[guard.p.size() - 1], Vector3(3, 0, 0), "last known place")
	assert_eq(clip.poses[guard.s[guard.s.size() - 1]], "none", "and hidden")


func test_yaw_bytes_round_trip() -> void:
	for yaw in [0.0, 1.0, -2.0, PI, 6.0]:
		var back := MomentReplay.byte_yaw(MomentReplay.yaw_byte(yaw))
		assert_almost_eq(angle_difference(yaw, back), 0.0, TAU / 256.0, str(yaw))


func test_sampling_interpolates() -> void:
	var clip := MomentReplay.cut(_frames(30, 4.5), META, {"kind": "x", "t": 1.5, "focus": "p1"})
	var p: Dictionary = clip.ents[0]
	var a := MomentReplay.sample_at(p, 2.0)
	var b := MomentReplay.sample_at(p, 2.5)
	assert_almost_eq((b.pos as Vector3).x - (a.pos as Vector3).x, 0.5 / MomentReplay.RATE, 0.001, "halfway between frames")
	assert_eq(MomentReplay.sample_at(p, 999.0).pos, p.p[p.p.size() - 1], "clamped at the end")


func test_playback_slows_around_the_moment() -> void:
	assert_eq(MomentReplay.play_speed(0.0, 25), MomentReplay.RATE, "real time leading in")
	assert_lt(MomentReplay.play_speed(25.0, 25), MomentReplay.RATE * 0.5, "a crawl at the moment")
	var secs := MomentReplay.play_length(41, 25)
	assert_between(secs, 5.0, 12.0, "a few seconds of slow motion, not a minute (%.1f s)" % secs)


## The whoosh plays where the slowing starts (#444): before it, real time; at it, slower.
func test_the_whoosh_marks_where_it_slows() -> void:
	var at := MomentReplay.slow_from(25)
	assert_eq(MomentReplay.play_speed(at - 0.5, 25), MomentReplay.RATE, "real time just before")
	assert_lt(MomentReplay.play_speed(at + 1.0, 25), MomentReplay.RATE, "slowing just after")
	assert_eq(MomentReplay.slow_from(3), 0.0, "a moment near the start whooshes as it opens")


func test_the_payload_is_bounded() -> void:
	var frames: Array = []
	for i in MomentReplay.ring_size():
		var e := {}
		for k in 60:
			e["n%d" % k] = [Vector3(k * 0.2, 0, 0), 1.0, "pose%d" % (k % 6)]
		frames.append({"t": i / MomentReplay.RATE, "e": e})
	var clip := MomentReplay.cut(frames, {}, {"kind": "statue_crashed", "t": 2.5, "focus": "", "caption": I18n.pack("%s crashed the statue.", ["Mo"])})
	var bytes := var_to_bytes(clip).size()
	assert_lt(bytes, 16 * 1024, "%d bytes: transforms, not video" % bytes)


func test_the_recorder_ring_is_bounded() -> void:
	var r := MomentReplay.new()
	add_child_autofree(r)
	assert_eq(MomentReplay.ring_size(), int(ceil((MomentReplay.PRE + MomentReplay.POST) * MomentReplay.RATE)) + 2)
	r.reset()
	assert_eq(r.build_for({}), {}, "no level, nothing funny: no clip")


# --- On the results screen -------------------------------------------------------

func _results(clip: Dictionary) -> ResultsScreen:
	var vp := SubViewport.new()
	vp.size = Vector2i(1280, 720)
	add_child_autofree(vp)
	var r: ResultsScreen = preload("res://scenes/ui/results_screen.tscn").instantiate()
	vp.add_child(r)
	r.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	r.show_result(true, true)
	r.set_reveal({"winner": "crew", "saboteur": -1, "objectives": {}, "replay": clip})
	r.update_body(I18n.pack("Clean getaway! The crew escaped with $%s.", ["7,500"]), [{"id": 1, "name": "Mo", "status": I18n.pack("escaped")}])
	await wait_process_frames(3)
	return r


func test_the_replay_plays_slowly_to_the_end_and_can_be_watched_again() -> void:
	var clip := MomentReplay.cut(_frames(60), META, {"kind": "tripped", "score": 7.5, "t": 3.0, "focus": "p1",
		"caption": MomentReplay.caption("tripped", "Mo")})
	var r := await _results(clip)
	var v := r.replay_view()
	assert_true(v.is_open() and v.is_playing(), "no photo: it plays at once")
	assert_true(r.replay_button().visible)
	await wait_seconds(1.0)
	assert_between(v.frame(), 1.0, float(clip.ents[0].p.size() - 2), "moving, not done in a second")
	var slow := MomentReplay.slow_from(int(clip.get("event", 0)))
	assert_eq(v.whooshed(), v.frame() >= slow, "the whoosh waits for the slowing (#444)")
	var waited := 0.0
	while v.frame() < slow + 0.5 and waited < 6.0:
		await wait_seconds(0.1)
		waited += 0.1
	assert_true(v.whooshed(), "the whoosh as it slows")
	var row: Control = r.replay_button().get_parent()
	assert_false((v.get_child(0) as Control).get_global_rect().intersects(row.get_global_rect()), "clear of the buttons")
	v.tuck()
	assert_false(v.is_open())
	assert_false(v.whoosh_playing(), "closing stops the whoosh")
	r.replay_button().pressed.emit()
	assert_true(v.is_playing())
	assert_eq(v.whooshed(), MomentReplay.slow_from(int(clip.get("event", 0))) <= 0.0, "watched again: the whoosh again")
	assert_almost_eq(v.frame(), 0.0, 0.5, "from the start")
	r.clear_reveal()
	assert_false(v.has_clip())
	assert_false(r.replay_button().visible)


func test_no_funny_moment_no_replay() -> void:
	var r := await _results({})
	assert_false(r.replay_view().is_open())
	assert_false(r.replay_button().visible)


func test_the_replay_waits_for_the_photo() -> void:
	var clip := MomentReplay.cut(_frames(60), META, {"kind": "tripped", "score": 7.5, "t": 3.0, "focus": "p1", "caption": "x"})
	var vp := SubViewport.new()
	vp.size = Vector2i(1280, 720)
	add_child_autofree(vp)
	var r: ResultsScreen = preload("res://scenes/ui/results_screen.tscn").instantiate()
	vp.add_child(r)
	r.show_result(true, true)
	var photo := CrewPhoto.build({}, {"players": [{"id": 1, "name": "Mo", "escaped": true}], "success": true})
	r.set_reveal({"winner": "crew", "saboteur": -1, "objectives": {}, "photo": photo, "replay": clip})
	await wait_process_frames(2)
	assert_true(r.crew_photo().is_open())
	assert_false(r.replay_view().is_open(), "one at a time")
	r.crew_photo().tuck()
	await wait_process_frames(1)
	assert_true(r.replay_view().is_playing(), "then the replay")


func test_the_camera_films_from_the_front_where_there_is_room() -> void:
	var rooms: Array[float] = []
	for i in 8:
		rooms.append(5.5)
	assert_eq(ReplayView.pick_angle(rooms, PI, 5.5), 4, "in front of them")
	rooms[4] = 1.0  # a wall there
	var pick := ReplayView.pick_angle(rooms, PI, 5.5)
	assert_true(pick in [3, 5], "the nearest clear angle (%d)" % pick)


func test_items_keep_their_tilt() -> void:
	var frames: Array = []
	for i in 20:
		frames.append({"t": i / MomentReplay.RATE, "e": {
			"p1": [Vector3.ZERO, 0.0, "idle"],
			"i3": [Vector3(1, 0, 0), 0.5, "show", Vector3(0.0, 0.5, 0.42 * i / 19.0)],  # a statue toppling
		}})
	var clip := MomentReplay.cut(frames, {"p1": {"t": "p", "id": 1}, "i3": {"t": "i", "model": "statue", "path": "Level/FounderStatue"}},
		{"kind": "statue_crashed", "t": 1.0, "focus": "p1"})
	var item: Dictionary = clip.ents.filter(func(e: Dictionary) -> bool: return e.m.t == "i")[0]
	assert_true(item.has("r"), "pitch and roll travel for items")
	assert_eq(item.m.path, "Level/FounderStatue", "and where to find the real thing")
	var end := MomentReplay.sample_at(item, float(item.p.size() - 1))
	assert_almost_eq(float(end.roll), 0.42, TAU / 256.0, "toppled at the end")
	var body: Dictionary = clip.ents.filter(func(e: Dictionary) -> bool: return e.m.get("t", "") != "i")[0]
	assert_false(MomentReplay.sample_at(body, 0.0).has("roll"), "bodies don't tilt")


func test_an_item_stand_in_copies_the_real_meshes() -> void:
	var src := Node3D.new()
	add_child_autofree(src)
	src.position = Vector3(5, 0, 5)
	var vis := Node3D.new()
	vis.position.y = -0.5
	src.add_child(vis)
	var mi := MeshInstance3D.new()
	mi.mesh = SphereMesh.new()
	mi.position = Vector3(0, 1, 0)
	vis.add_child(mi)
	var hidden := MeshInstance3D.new()
	hidden.mesh = BoxMesh.new()
	hidden.visible = false
	src.add_child(hidden)
	var copy := ReplayView.copy_look(src)
	autofree(copy)
	assert_eq(copy.get_child_count(), 1, "visible meshes only")
	var c := copy.get_child(0) as MeshInstance3D
	assert_eq(c.mesh, mi.mesh, "the same mesh and look")
	assert_almost_eq(c.position, Vector3(0, 0.5, 0), Vector3.ONE * 0.001, "placed as on the item, not where the item is")
