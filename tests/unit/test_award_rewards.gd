extends GutTest
## Earned cosmetics (#443): each crew award unlocks one toon-kit item
## (AwardRewards), the local player's win is counted in their own profile when
## the results arrive (AwardLocker), the Character screen marks and refuses the
## locked ones, and the results screen says what was just unlocked.

var _data: Dictionary
var _path: String


func before_each() -> void:
	# The Profile autoload is shared: every test gets a fresh one in its own file.
	_data = Profile.data
	_path = Profile.path
	Profile.path = "user://test_awards_%d.json" % randi()
	Profile.data = Profile.fresh()


func after_each() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Profile.path))
	Profile.path = _path
	Profile.data = _data


# --- The rules ----------------------------------------------------------------

func test_every_award_unlocks_one_item_of_the_kit() -> void:
	var its := AwardRewards.items()
	assert_eq(its.size(), BlooperReel.AWARDS.size(), "one item per award")
	var seen := {}
	var kit := ToonKit.create()
	for a: Dictionary in BlooperReel.AWARDS:
		assert_true(its.has(a.id), "%s has an item" % a.id)
		var it: Dictionary = its[a.id]
		assert_true(it.slot in AwardRewards.SLOTS)
		assert_true(ToonKitSpec.DATA.options[it.slot].has(it.item), "%s is a kit option" % it.item)
		assert_false(seen.has(it.item), "%s belongs to one award" % it.item)
		seen[it.item] = true
		assert_eq(AwardRewards.award_for_item(it.slot, it.item), a.id)
		assert_ne(AwardRewards.item_name(it.item), "", "%s has a name" % it.item)
		assert_eq(AwardRewards.how_to_earn(it.slot, it.item), "Win %s" % a.title)
		if kit != null:  # the model is there (not a Git LFS pointer)
			var mesh := ("headwear__" if it.slot == "headwear" else "acc__") + str(it.item)
			assert_not_null(kit.mesh(mesh), "%s is in the model" % mesh)
	if kit != null:
		kit.free()


func test_what_was_free_stays_free() -> void:
	var fresh := Profile.fresh()
	for item in ["bare", "parcel_cap", "beanie"]:
		assert_eq(AwardRewards.award_for_item("headwear", item), "")
		assert_true(AwardRewards.is_earned(fresh, "headwear", item), "%s needs no award" % item)
	for item in ["glasses", "moustache", "badge", "satchel"]:
		assert_true(AwardRewards.is_earned(fresh, "accessories", item), "%s needs no award" % item)
	assert_eq(AwardRewards.free_ids("headwear"), ["bare", "parcel_cap", "beanie"])
	assert_eq(AwardRewards.free_ids("accessories"), ["glasses", "moustache", "badge", "satchel"])
	assert_eq(AwardRewards.award_for_item("torso", "round_bean"), "", "other slots hold no rewards")
	assert_eq(AwardRewards.how_to_earn("headwear", "beanie"), "")


func test_titles_map_to_awards_and_spare_titles_do_not() -> void:
	assert_eq(AwardRewards.award_for_title("The Muscle"), "muscle")
	assert_eq(AwardRewards.award_for_title("Suspiciously Helpful"), "helpful")
	for spare: Dictionary in BlooperReel.SPARE_ACTIVE + BlooperReel.SPARE_IDLE:
		assert_eq(AwardRewards.award_for_title(spare.title), "", "%s is not an award" % spare.title)
	assert_eq(AwardRewards.title_of("jailbird"), "Jailbird")
	assert_eq(AwardRewards.title_of("nope"), "")


func test_my_award_in_a_reveal() -> void:
	var reveal := {"reel": {"lines": [], "awards": {1: "Butterfingers", 2: "Team Player", 77: "Ghost"}}}
	assert_eq(AwardRewards.award_in(reveal, 1), "butterfingers")
	assert_eq(AwardRewards.award_in(reveal, 2), "", "a spare title unlocks nothing")
	assert_eq(AwardRewards.award_in(reveal, 77), "ghost")
	assert_eq(AwardRewards.award_in(reveal, 3), "", "nobody else's award is mine")
	assert_eq(AwardRewards.award_in({}, 1), "")
	assert_eq(AwardRewards.award_in({"reel": {"awards": "oops"}}, 1), "")
	assert_eq(AwardRewards.award_in({"reel": {"awards": {"1": "Ghost", 2.0: 7}}}, 1), "ghost", "text keys still match")
	assert_eq(AwardRewards.award_in({"reel": {"awards": {2.0: 7}}}, 2), "", "a title that isn't text")


func test_the_first_win_unlocks_and_later_wins_count() -> void:
	var d := Profile.fresh()
	assert_false(d.has(AwardRewards.PROFILE_KEY), "a new profile has no wins recorded")
	assert_false(AwardRewards.is_earned(d, "headwear", "butter_hat"))
	var first := AwardRewards.record(d, "butterfingers")
	assert_eq(first, {"award": "butterfingers", "slot": "headwear", "item": "butter_hat", "count": 1, "unlocked": true})
	assert_true(AwardRewards.is_earned(d, "headwear", "butter_hat"))
	assert_false(AwardRewards.is_earned(d, "headwear", "top_hat"), "one award, one item")
	var again := AwardRewards.record(d, "butterfingers")
	assert_eq(again.count, 2)
	assert_false(again.unlocked, "only the first win unlocks")
	assert_eq(d[AwardRewards.PROFILE_KEY], {"butterfingers": 2}, "only what was won is stored")
	assert_eq(AwardRewards.record(d, "team_player"), {}, "not an award")
	assert_eq(AwardRewards.record(d, ""), {})
	assert_eq(AwardRewards.unlocked_line(first), "New for your character: Butter hat (Butterfingers)")
	assert_eq(AwardRewards.unlocked_line(again), "", "nothing new the second time")
	assert_eq(AwardRewards.unlocked_line({}), "")


func test_wins_survive_a_bad_save() -> void:
	assert_eq(AwardRewards.wins({})["ghost"], 0)
	assert_eq(AwardRewards.wins({"awards_won": "lots"})["ghost"], 0)
	var w := AwardRewards.wins({"awards_won": {"ghost": 3.0, "muscle": -4, "helpful": "yes", "made_up": 9}})
	assert_eq(w["ghost"], 3, "JSON numbers come back as floats")
	assert_eq(w["muscle"], 0)
	assert_eq(w["helpful"], 0)
	assert_false(w.has("made_up"))
	assert_eq(w.size(), BlooperReel.AWARDS.size())
	var d := {"awards_won": {"made_up": 9, "ghost": 1.0}}
	AwardRewards.record(d, "ghost")
	assert_eq(d.awards_won, {"made_up": 9, "ghost": 2}, "a key this build doesn't know is kept")
	var broken := {"awards_won": 5}
	assert_true(AwardRewards.record(broken, "ghost").unlocked)
	assert_eq(broken.awards_won, {"ghost": 1})


func test_the_save_round_trips_without_a_version_bump() -> void:
	# An older save has no key: it loads unchanged and nothing is earned.
	var old := Profile.migrate({"version": 2, "xp": 10, "cash": 5})
	assert_false(old.has(AwardRewards.PROFILE_KEY))
	assert_eq(int(old.version), Profile.VERSION)
	assert_false(AwardRewards.is_earned(old, "accessories", "halo"))
	# A save with wins: written, read back (numbers as floats) and migrated.
	AwardRewards.record(Profile.data, "helpful")
	AwardRewards.record(Profile.data, "helpful")
	Profile.data["toon_look"] = ToonKit.sanitize({"options": {"accessories": ["halo"]}})
	assert_true(Profile.save_profile())
	Profile.load_profile(Profile.path)
	assert_eq(AwardRewards.wins(Profile.data)["helpful"], 2)
	assert_true(AwardRewards.is_earned(Profile.data, "accessories", "halo"))
	assert_eq(CharacterScreen.saved_look(Profile.data).options.accessories, ["halo"], "the earned item is still worn")
	assert_eq(int(Profile.data.version), Profile.VERSION)


func test_a_look_loses_its_locked_items() -> void:
	var d := Profile.fresh()
	var app := ToonKit.sanitize({"options": {"headwear": "top_hat", "accessories": ["glasses", "halo", "mule_ears"]}})
	assert_eq(AwardRewards.locked_in(app, d), [["headwear", "top_hat"], ["accessories", "mule_ears"], ["accessories", "halo"]])
	var bare := AwardRewards.strip_locked(app, d)
	assert_eq(bare.options.headwear, "bare")
	assert_eq(bare.options.accessories, ["glasses"])
	assert_eq(app.options.headwear, "top_hat", "the look passed in is untouched")
	AwardRewards.record(d, "escape_artist")
	AwardRewards.record(d, "helpful")
	var some := AwardRewards.strip_locked(app, d)
	assert_eq(some.options.headwear, "top_hat")
	assert_eq(some.options.accessories, ["glasses", "halo"])
	assert_eq(AwardRewards.locked_in(some, d), [])
	assert_eq(AwardRewards.strip_locked({}, d), {}, "nothing to strip")
	# What is shared with the other players is the stripped look.
	assert_eq(CharacterScreen.saved_look({"toon_look": app}).options.headwear, "bare")
	d["toon_look"] = app
	assert_eq(CharacterScreen.saved_look(d).options.headwear, "top_hat")


# --- The kit ------------------------------------------------------------------

func test_reward_items_follow_the_hat_and_mask_rules() -> void:
	for item: String in ToonKitSpec.DATA.options.headwear:
		if AwardRewards.award_for_item("headwear", item) == "":
			continue
		# The biggest, highest eyes: the hat tips back and rides up, never through them.
		var r := ToonKit.resolve({"options": {"headwear": item, "hair": "tuft", "accessories": ["halo", "mule_ears", "badge"]},
			"sliders": {"eye_size": 0.12, "eye_bulge": 1.0, "eye_height": 0.5, "headwear_tilt": 1.0}})
		assert_true("headwear__" + item in r.visible)
		assert_between(float(r.derived.hat_tilt), -37.0, 22.0, item)
		assert_between(float(r.derived.hat_raise), 0.0, 0.3, item)
		assert_eq("hair__tuft" in r.visible, item == "sweatband", "%s: only the sweatband leaves the hair out" % item)
		assert_true("acc__halo" in r.visible and "acc__mule_ears" in r.visible)
		var m := ToonKit.resolve(r.appearance, true)
		for hidden in ["headwear__" + item, "acc__halo", "acc__mule_ears", "hair__tuft"]:
			assert_false(hidden in m.visible, "a mask hides %s" % hidden)
		assert_true("acc__badge" in m.visible, "the badge is on the chest: it stays")
	assert_true("hair__tuft" in ToonKit.resolve({"options": {"hair": "tuft"}}).visible, "bare heads keep their hair")
	assert_false("hair__tuft" in ToonKit.resolve({"options": {"hair": "tuft", "headwear": "beanie"}}).visible)


func test_a_remote_look_may_wear_a_reward() -> void:
	# sanitize() bounds the ids, it can't know what another player earned (docs/art/toon-kit.md).
	var a := ToonKit.sanitize({"options": {"headwear": "traffic_cone", "accessories": ["halo", "jetpack"]}})
	assert_eq(a.options.headwear, "traffic_cone")
	assert_eq(a.options.accessories, ["halo"])


func test_npcs_never_wear_a_reward() -> void:
	for pick_seed in 400:
		var app := ToonKitSkin.appearance_for(pick_seed)
		assert_eq(AwardRewards.award_for_item("headwear", app.options.headwear), "", "seed %d wears %s" % [pick_seed, app.options.headwear])
		for a: String in app.options.accessories:
			assert_eq(AwardRewards.award_for_item("accessories", a), "", "seed %d wears %s" % [pick_seed, a])


# --- Recording a win ------------------------------------------------------------

func test_which_award_is_recorded() -> void:
	var reveal := {"reel": {"awards": {1: "Jailbird", 5: "Ghost"}}}
	assert_eq(AwardLocker.award_to_record(reveal, 1, "bank"), "jailbird")
	assert_eq(AwardLocker.award_to_record(reveal, 5, "grand_bank"), "ghost")
	assert_eq(AwardLocker.award_to_record(reveal, 9, "bank"), "", "a spectator has none")
	assert_eq(AwardLocker.award_to_record(reveal, 1, "training"), "", "not in the tutorial")
	assert_eq(AwardLocker.award_to_record(reveal, 1, "bank", "muscle"), "muscle", "--dev-award forces one")
	assert_eq(AwardLocker.award_to_record({}, 1, "bank", "loudest"), "loudest")
	assert_eq(AwardLocker.award_to_record(reveal, 1, "bank", "nonsense"), "")
	assert_eq(AwardLocker.award_to_record(reveal, 1, "training", "muscle"), "")


func test_the_locker_records_my_award_and_tells_the_results_screen() -> void:
	var rs: ResultsScreen = preload("res://scenes/ui/results_screen.tscn").instantiate()
	add_child_autofree(rs)
	var locker := AwardLocker.new()
	add_child_autofree(locker)
	await wait_physics_frames(1)
	var me := multiplayer.get_unique_id()
	var reveal := {"winner": "crew", "saboteur": -1, "reel": {"lines": PackedStringArray(), "awards": {me: "Loudest", me + 1: "Ghost"}}}
	locker._on_reveal(reveal)
	assert_eq(locker.last.get("item"), "traffic_cone")
	assert_eq(AwardRewards.wins(Profile.data)["loudest"], 1)
	assert_eq(AwardRewards.wins(Profile.data)["ghost"], 0, "only my own award")
	assert_true(FileAccess.file_exists(Profile.path), "saved")
	rs.set_reveal(reveal)
	rs.set_payout({"lines": [["Your cut", 1000]], "total": 1000, "xp": 100, "rank_before": 1, "rank_after": 1, "xp_total": 100, "cash_total": 1000})
	rs.show_result(true, true)
	rs.update_body(I18n.pack("Clean getaway! The crew escaped with $%s.", ["7,500"]), [{"id": me, "name": "Me", "status": I18n.pack("escaped")}])
	assert_string_contains(rs.columns()[1].text, "New for your character: Traffic cone (Loudest)")
	# The same award again: counted, and nothing new to announce.
	locker._on_reveal(reveal)
	assert_eq(AwardRewards.wins(Profile.data)["loudest"], 2)
	rs.update_body(I18n.pack("Clean getaway! The crew escaped with $%s.", ["7,500"]), [{"id": me, "name": "Me", "status": I18n.pack("escaped")}])
	assert_false(rs.columns()[1].text.contains("New for your character"))
	# A spare title: nothing recorded.
	locker._on_reveal({"reel": {"awards": {me: "Team Player"}}})
	assert_eq(locker.last, {})
	rs.set_award_unlock("x")
	rs.clear_reveal()
	assert_eq(rs._award_line, "", "a new heist forgets the line")


# --- The screens ----------------------------------------------------------------

func test_the_character_screen_marks_and_refuses_locked_items() -> void:
	AwardRewards.record(Profile.data, "helpful")
	var s := CharacterScreen.new()
	add_child_autofree(s)
	await wait_process_frames(1)
	var pick := s._controls["options/headwear"] as OptionButton
	var texts := {}
	for i in pick.item_count:
		texts[pick.get_item_metadata(i)] = pick.get_item_text(i)
	assert_eq(texts["beanie"], "Beanie", "free items read as before")
	assert_eq(texts["butter_hat"], "Butter hat — Win Butterfingers")
	assert_eq(texts["top_hat"], "Top hat — Win Escape Artist")
	assert_eq((s._controls["accessories/halo"] as CheckBox).text, "Halo", "earned: no hint")
	assert_eq((s._controls["accessories/mule_ears"] as CheckBox).text, "Mule ears — Win Pack Mule")
	assert_eq((s._controls["accessories/glasses"] as CheckBox).text, "Glasses")
	assert_eq(s._award_rows.size(), BlooperReel.AWARDS.size(), "the Awards tab lists all eight")
	assert_eq((s._award_rows["helpful"] as Label).text, "Halo — earned (Suspiciously Helpful × 1)")
	assert_eq((s._award_rows["jailbird"] as Label).text, "Convict cap — Win Jailbird")
	# Try a locked hat and an earned accessory on: both preview, only the earned one saves.
	s._try_on("headwear", "butter_hat")
	s._try_on("accessories", "halo")
	assert_eq(s._app.options.headwear, "butter_hat", "a locked item can be previewed")
	if s.kit != null:
		assert_true(s.kit.mesh("headwear__butter_hat").visible, "and shows on the preview")
	assert_string_contains(s._status.text, "Win Butterfingers")
	assert_eq(pick.get_item_metadata(pick.selected), "butter_hat", "the list follows")
	s._save()
	assert_eq(Profile.data.toon_look.options.headwear, "bare", "Save takes the locked hat off")
	assert_eq(Profile.data.toon_look.options.accessories, ["halo"], "and keeps what was earned")
	assert_eq(s._app.options.headwear, "bare", "the preview shows what was saved")
	assert_string_contains(s._status.text, "Win Butterfingers")
	# Winning it while the screen exists: the labels follow, and it saves.
	AwardRewards.record(Profile.data, "butterfingers")
	Profile.changed.emit()
	texts.clear()
	for i in pick.item_count:
		texts[pick.get_item_metadata(i)] = pick.get_item_text(i)
	assert_eq(texts["butter_hat"], "Butter hat")
	s._try_on("headwear", "butter_hat")
	s._save()
	assert_eq(Profile.data.toon_look.options.headwear, "butter_hat")
	assert_eq(s._status.text, "Saved")


func test_the_shuffle_never_lands_on_a_reward() -> void:
	var s := CharacterScreen.new()
	add_child_autofree(s)
	for i in 40:
		s._shuffle()
		assert_eq(AwardRewards.locked_in(s._app, Profile.data), [])


func test_the_unlock_line_fits_the_results_screen() -> void:
	# The same typical result as test_results_fit.gd, with the unlock line under the payout.
	for size in [Vector2i(1280, 720), Vector2i(853, 480)]:
		var vp := SubViewport.new()
		vp.size = size
		add_child_autofree(vp)
		var r: ResultsScreen = preload("res://scenes/ui/results_screen.tscn").instantiate()
		vp.add_child(r)
		r.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		var players := []
		for i in 4:
			players.append({"id": i + 1, "name": "Player %d" % (i + 1), "status": I18n.pack("escaped")})
		var lines := PackedStringArray()
		for i in BlooperReel.MAX_LINES:
			lines.append(I18n.pack("%s got cuffed %s times and freed %s times.", ["Sneaky Play…", 10 + i, 12]).rpad(BlooperReel.LINE_MAX + 4, "!"))
		r.set_reveal({"winner": "crew", "saboteur": 4, "objectives": {1: "jewel_runner", 2: "ghost", 3: "vault_cracker"},
			"completed": {1: true, 2: false, 3: true},
			"reel": {"lines": lines, "awards": {1: "Suspiciously Helpful", 2: "Extra Pair of Hands", 3: "Along for the Ride", 4: "Butterfingers"}}})
		r.set_payout({"lines": [["Your cut (the job wasn't done: half)", 1000], ["Heist finished", 500], ["Clean run", 250]],
			"total": 1750, "xp": 400, "rank_before": 1, "rank_after": 2, "xp_total": 900, "cash_total": 12500})
		r.set_award_unlock(AwardRewards.unlocked_line({"award": "helpful", "item": "halo", "unlocked": true}))
		r.show_result(true, true)
		r.update_body("%s\n%s\n%s" % [I18n.pack("Clean getaway! The crew escaped with $%s.", ["7,500"]),
			I18n.pack("Difficulty: %s", ["Normal"]), I18n.pack("The job: %s", ["The tiara ✗"])], players)
		await wait_process_frames(4)
		assert_string_contains(r.columns()[1].text, "New for your character: Halo (Suspiciously Helpful)")
		assert_false(r.body_scroll().get_v_scroll_bar().visible, "%s: no scroll bar" % size)
		assert_true(Rect2(Vector2.ZERO, Vector2(size)).encloses(r.body_box().get_global_rect()),
			"%s: title and buttons on screen (%s)" % [size, r.body_box().get_global_rect()])
		assert_gte(r.reel_labels().size(), ResultsScreen.REEL_MIN, "%s: the reel still shows" % size)
