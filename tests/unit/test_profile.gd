extends GutTest
## The save system (#76): round trip, migration, corrupt-file recovery, the
## atomic write. Uses its own file in user://, never the real profile.

const ProfileScript := preload("res://scripts/autoload/profile.gd")

var profile
var path: String


func before_each() -> void:
	path = "user://test_profile_%d.json" % randi()
	profile = ProfileScript.new()
	profile.path = path  # before _ready, so it never touches the real profile
	add_child_autofree(profile)
	profile.load_profile(path)


func after_each() -> void:
	for f in DirAccess.get_files_at("user://"):
		if f.begins_with(path.get_file().get_basename()):
			DirAccess.remove_absolute("user://" + f)


func test_missing_file_is_fresh() -> void:
	assert_eq(profile.data.version, ProfileScript.VERSION)
	assert_eq(profile.data.cash, 0)
	assert_eq(profile.warning, "")


func test_fresh_owns_free_starters() -> void:
	for id in ProfileScript.STARTERS:
		assert_has(profile.data.owned, id)
	assert_eq(profile.data.equipped.mask, "mask_plain")


func test_round_trip() -> void:
	profile.data.cash = 12340
	profile.data.xp = 777
	profile.data.stats.heists = 3
	assert_true(profile.save_profile())
	var again = ProfileScript.new()
	add_child_autofree(again)
	again.load_profile(path)
	assert_eq(again.data.cash, 12340)
	assert_eq(again.data.xp, 777)
	assert_eq(again.data.stats.heists, 3)


func test_atomic_write_leaves_no_tmp() -> void:
	profile.save_profile()
	profile.data.cash = 5
	profile.save_profile()  # over an existing file
	assert_true(FileAccess.file_exists(path))
	assert_false(FileAccess.file_exists(path + ".tmp"))


func test_migrate_v0_to_v1() -> void:
	var v0 := {"cash": 900, "xp": 120}
	var d: Dictionary = ProfileScript.migrate(v0)
	assert_eq(d.version, ProfileScript.VERSION, "migrated all the way up")
	assert_eq(d.cash, 900)
	assert_eq(d.xp, 120)
	assert_has(d.owned, "mask_plain")
	assert_eq(d.stats.heists, 0)


func test_migrate_repairs_bad_shapes() -> void:
	var d: Dictionary = ProfileScript.migrate({"version": 1, "cash": "lots", "owned": "x", "stats": {"heists": 2.0}})
	assert_eq(d.owned, ProfileScript.STARTERS, "a bad list is replaced")
	assert_eq(d.stats.heists, 2)
	assert_typeof(d.cash, TYPE_INT)


## A save from before the face-plate masks (v2, owning only the old starters)
## loads with the four new masks owned and its own choices untouched.
func test_old_save_gains_the_face_plate_masks() -> void:
	var old := {"version": 2, "cash": 500, "owned": ["mask_plain", "outfit_charcoal", "outfit_navy", "van_white", "mask_skull"],
		"equipped": {"mask": "mask_skull", "outfit": "outfit_navy", "van": "van_white", "tool_skins": [], "perk": ""}}
	var d: Dictionary = ProfileScript.migrate(old)
	for id in ["mask_copper_owl", "mask_night_courier", "mask_tin_grin", "mask_domino_jester"]:
		assert_has(d.owned, id)
	assert_has(d.owned, "mask_skull", "bought masks kept")
	assert_eq(d.equipped.mask, "mask_skull", "the worn mask is kept")
	assert_eq(d.version, ProfileScript.VERSION)
	assert_eq(d.cash, 500)


func test_unknown_fields_kept() -> void:
	var d: Dictionary = ProfileScript.migrate({"version": 1, "future_thing": {"a": 1}, "owned": ["mask_plain", "mask_from_the_future"]})
	assert_eq(d.future_thing, {"a": 1})
	assert_has(d.owned, "mask_from_the_future")


func test_corrupt_file_recovered() -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string("{this is not json")
	f.close()
	profile.load_profile(path)
	assert_eq(profile.data.cash, 0, "a fresh profile")
	assert_string_contains(profile.warning, "fresh one")
	var aside := false
	for name in DirAccess.get_files_at("user://"):
		if name.begins_with(path.get_file().get_basename() + ".corrupt-"):
			aside = true
	assert_true(aside, "the bad file is kept aside")
	assert_true(FileAccess.file_exists(path), "and a good one written")


# --- Tutorial completion (#153) ------------------------------------------------------------

func test_fresh_profile_has_tutorial_flags() -> void:
	assert_false(profile.data.tutorial_prompted)
	assert_eq(profile.data.tutorial_done, 0)
	var old: Dictionary = ProfileScript.migrate({"version": 1, "cash": 5})
	assert_eq(old.tutorial_done, 0, "older saves get the flags")
	assert_eq(ProfileScript.migrate({"version": 1, "tutorial_done": 9}).tutorial_done, 2, "clamped")


func test_tutorial_rewards_once_per_part() -> void:
	assert_true(profile.complete_tutorial(1))
	assert_has(profile.data.owned, "mask_graduate")
	assert_eq(profile.data.xp, ProfileScript.TUTORIAL_XP)
	assert_false(profile.complete_tutorial(1), "replaying gives nothing more")
	assert_eq(profile.data.xp, ProfileScript.TUTORIAL_XP)
	assert_true(profile.complete_tutorial(2))
	assert_eq(profile.data.tutorial_done, 2)
	assert_eq(profile.data.xp, ProfileScript.TUTORIAL_XP * 2)
	assert_false(profile.complete_tutorial(1), "and part 1 again after part 2: nothing")


func test_prompted_is_saved() -> void:
	profile.mark_tutorial_prompted()
	var again = ProfileScript.new()
	add_child_autofree(again)
	again.load_profile(path)
	assert_true(again.data.tutorial_prompted)


func test_graduate_mask_is_earned_not_bought() -> void:
	profile.data.cash = 999999
	assert_eq(Unlocks.can_buy(profile.data, "mask_graduate"), "Earned in the training heist")
	assert_false(profile.buy("mask_graduate"))


func test_advanced_training_grants_xp_once() -> void:
	assert_true(profile.complete_advanced())
	assert_eq(profile.data.xp, ProfileScript.TUTORIAL_XP)
	assert_true(profile.data.advanced_done)
	assert_false(profile.complete_advanced(), "replaying gives nothing more")
	assert_eq(profile.data.xp, ProfileScript.TUTORIAL_XP)


func test_advanced_done_migrates() -> void:
	assert_false(ProfileScript.migrate({"version": 1}).advanced_done, "older saves: not done")
	assert_true(ProfileScript.migrate({"version": 1, "advanced_done": true}).advanced_done)


func test_advanced_first_keeps_part_one_reward() -> void:
	profile.complete_advanced()
	assert_true(profile.complete_tutorial(1), "the tutorial still rewards part 1")
	assert_has(profile.data.owned, "mask_graduate")
