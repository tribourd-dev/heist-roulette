extends GutTest
## Audio foundations (#150): every heist event has a sound (or is silent on
## purpose), placeholders, the bus layout and voice ducking.

const SfxScript := preload("res://scripts/audio/sfx.gd")


## Every event kind the game emits: literal heist_event.emit("kind" calls, the
## cameras on/off pair, and "<consumable>_used".
func _emitted_kinds() -> Array[String]:
	var kinds: Array[String] = ["cameras_disabled"]
	var re := RegEx.create_from_string(r'heist_event\.emit\("([a-z_]+)"')
	for file in _scripts("res://scripts"):
		for m in re.search_all(FileAccess.get_file_as_string(file)):
			if not m.get_string(1) in kinds:
				kinds.append(m.get_string(1))
	for t in Tools.CONSUMABLES:
		kinds.append(t + "_used")
	return kinds


func test_every_event_kind_has_a_sound_entry() -> void:
	var missing: Array[String] = []
	for k in _emitted_kinds():
		if SfxScript.entry_for(k).is_empty():
			missing.append(k)
	assert_eq(missing, [] as Array[String], "add these to Sfx.EVENTS (sound '' = silent on purpose)")
	assert_gt(_emitted_kinds().size(), 30, "the scan found the events")


func test_entries_are_well_formed() -> void:
	for k: String in SfxScript.EVENTS:
		var e: Dictionary = SfxScript.EVENTS[k]
		assert_true(e.has("sound") and e.has("at"), k)


func test_alarm_is_heard_everywhere_and_never_names_a_cause() -> void:
	assert_eq(SfxScript.entry_for("alarm_raised").at, "", "the alarm isn't positioned at whoever tripped it")


func test_placeholder_is_a_short_distinct_tone() -> void:
	var a: AudioStreamWAV = SfxScript.placeholder("lock_pick")
	var b: AudioStreamWAV = SfxScript.placeholder("drill_done")
	assert_gt(a.data.size(), 1000)
	assert_lt(a.get_length(), 1.0)
	assert_ne(a.data, b.data, "different sounds, different pitch")


func test_missing_file_falls_back_to_placeholder() -> void:
	assert_eq(SfxScript.file_for("no_such_sound"), "")


func test_bus_layout_and_ducking() -> void:
	AudioBuses.ensure()
	for name in ["World", "Ambience", "UI"]:
		var i := AudioServer.get_bus_index(name)
		assert_gt(i, 0, name)
		assert_eq(AudioServer.get_bus_send(i), &"SFX", "%s sends to SFX" % name)
	assert_not_null(AudioBuses.ducker("Music"), "music ducks under voice")
	assert_not_null(AudioBuses.ducker("Ambience"))
	assert_null(AudioBuses.ducker("Voice"), "nothing ducks voice")
	var count := AudioServer.get_bus_effect_count(AudioServer.get_bus_index("Music"))
	AudioBuses.ensure()
	assert_eq(AudioServer.get_bus_effect_count(AudioServer.get_bus_index("Music")), count, "idempotent")


func test_play_spawns_and_frees_a_player() -> void:
	var sfx = SfxScript.new()
	add_child_autofree(sfx)
	sfx.play("lock_pick", Vector3(1, 0, 2), true)
	assert_eq(sfx.get_child_count(), 2, "the Loops child and the new player")
	assert_not_null(sfx.get_node_or_null("Loops"), "Sfx owns the looping sounds")
	var p := sfx.get_child(1) as AudioStreamPlayer3D
	assert_not_null(p, "positional sounds are 3D")
	assert_eq(p.bus, &"World")


func _scripts(dir: String) -> Array[String]:
	var out: Array[String] = []
	for f in DirAccess.get_files_at(dir):
		if f.ends_with(".gd"):
			out.append(dir.path_join(f))
	for d in DirAccess.get_directories_at(dir):
		out.append_array(_scripts(dir.path_join(d)))
	return out


## Every event sound ships as a file (since 2026-11-30: Kenney CC0 and Stable Audio 3,
## docs/audio-credits.md), so none falls back to a placeholder blip. A new sound id
## needs its file in the same PR.
func test_every_event_sound_ships_as_a_file() -> void:
	var missing: Array[String] = []
	for k: String in SfxScript.EVENTS:
		var s: String = SfxScript.EVENTS[k].sound
		if s == "" or s in missing:
			continue
		var f := SfxScript.file_for(s)
		if f == "":
			missing.append(s)
		else:
			var stream: AudioStream = load(f)
			assert_gt(stream.get_length(), 0.01, "%s isn't empty" % s)
	assert_eq(missing, [] as Array[String], "add assets/audio/shared/sfx_<id>.ogg for these")


func test_quiet_actions_play_quietly() -> void:
	assert_true(SfxScript.is_quiet({"by": 1, "target": "Guard", "silent": true}), "silent takedown")
	assert_false(SfxScript.is_quiet({"by": 1, "target": "Guard", "silent": false}), "brute takedown")
	assert_true(SfxScript.is_quiet({"by": 1, "loud": false}), "quiet line cut")
	assert_false(SfxScript.is_quiet({"by": 1, "loud": true}), "ripped line")
	assert_false(SfxScript.is_quiet({"by": 1}), "most events")
	assert_lt(SfxScript.QUIET_RANGE, SfxScript.DEFAULT_RANGE)


func test_punch_sounds() -> void:
	assert_eq(SfxScript.punch_entry({"kind": "whiff", "result": "none"}), {"sound": "bag_throw", "at": "by"}, "a whoosh")
	assert_eq(SfxScript.punch_entry({"kind": "crew", "result": "stagger", "victim": 5}), {"sound": "takedown_thud", "at": "victim"})
	assert_eq(SfxScript.punch_entry({"kind": "guard", "result": "ko"}), {}, "the takedown event already thuds")
	assert_eq(SfxScript.punch_entry({"kind": "guard", "result": "stagger"}), {"sound": "takedown_thud", "at": "by"}, "an alarmed guard reels")
	assert_eq(SfxScript.punch_entry({"kind": "limp", "result": "none"}), {"sound": "bonk", "at": "by"}, "a limp body is bonked; its landing thuds via limp_thud (#444)")


## The goofy moments have their own comic clips, not borrowed generic ones (#444).
func test_gags_have_their_own_sounds() -> void:
	var own := {
		"statue_clang": "statue_clang", "statue_crashed": "statue_crash",
		"statue_steadied": "statue_steady", "statue_secured": "statue_secured",
		"guard_staggered": "bonk", "teammate_bonked": "bonk", "guard_bonked": "bonk",
		"civilian_bonked": "civilian_tumble", "tripped": "slip", "slipped": "slip",
		"limp_thud": "body_thud", "body_picked_up": "body_pickup", "body_thrown": "body_throw",
	}
	for kind: String in own:
		assert_eq(SfxScript.entry_for(kind).sound, own[kind], kind)
		var stream = load("res://assets/audio/shared/sfx_%s.ogg" % own[kind])
		assert_true(stream is AudioStream and stream.get_length() > 0.1, own[kind] + " ships and imports")


## A slip squeaks once (#444): a player's wet-floor slip sounds through `tripped`
## (it emits `slipped` too, for the blooper reel); a guard's slips at the guard.
func test_slips_squeak_once_and_in_the_right_place() -> void:
	assert_eq(SfxScript.event_entry("slipped", {"by": 2, "on": "wet"}), {}, "the player's tripped already plays it")
	assert_eq(SfxScript.event_entry("tripped", {"by": 2, "on": "wet"}).sound, "slip")
	assert_eq(SfxScript.event_entry("slipped", {"guard": "GuardHall", "on": "wet"}), {"sound": "slip", "at": "guard"})
	assert_eq(SfxScript.event_entry("guard_bonked", {"by": 1, "id": 2, "guard": "G"}).at, "guard", "the bonk is on the guard")
	assert_eq(SfxScript.RANGES.get("statue_crash"), 40.0, "the crash carries to the van")


## The second gag batch (#444): lemon tools, the rigged bag, the ride, a dropped bag,
## and the results screen's tick, shutter and slow-mo whoosh have their own clips.
func test_more_gags_have_their_own_sounds() -> void:
	var own := {
		"lemon_snapped": "lemon_snap", "laptop_bluescreen": "laptop_bluescreen",
		"laptop_smacked": "laptop_smack", "lemon_squeak": "cutter_squeak",
		"bag_burst": "confetti_pop", "bag_dropped": "bag_drop",
		"van_braking": "van_brake", "van_arrived": "van_doors_open",
	}
	for kind: String in own:
		assert_eq(SfxScript.entry_for(kind).sound, own[kind], kind)
	assert_eq(SfxScript.event_entry("bag_dropped", {"by": 1, "kind": "vault"}), {"sound": "bag_drop", "at": "by"}, "a dropped bag thuds where it's dropped")
	assert_eq(SfxScript.event_entry("bag_dropped", {"by": 1, "kind": "gold_cart"}), {}, "the cart rolls on")
	assert_eq(SfxScript.event_entry("bag_dropped", {"by": 1, "kind": "statue"}), {}, "the statue has its own sounds")
	assert_eq(ResultsScreen.REEL_TICK, "ui_tick")
	assert_eq(CrewPhotoView.SHUTTER, "photo_shutter")
	assert_eq(ReplayView.WHOOSH, "slowmo_whoosh")
	for s: String in own.values() + ["ui_tick", "photo_shutter", "slowmo_whoosh"]:
		var stream = load("res://assets/audio/shared/sfx_%s.ogg" % s)
		assert_true(stream is AudioStream and stream.get_length() > 0.03, s + " ships and imports")
