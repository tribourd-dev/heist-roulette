extends GutTest
## The Next Fest demo (#89): only the bank (and the tutorial warehouse), no
## job-board cycling, and a wishlist button on the results screen.

const FakeSteam := preload("res://tests/unit/fake_steam.gd")
const SteamServiceScript := preload("res://scripts/autoload/steam_service.gd")


func after_each() -> void:
	Demo.forced = false
	Levels.all_levels = false


func test_launch_board_is_the_bank_and_the_rest_stay_loadable() -> void:
	assert_false(Demo.is_demo())
	assert_eq(Levels.available(), Levels.LAUNCH, "the launch job board (owner: the banks first, the rest post launch)")
	assert_eq(Levels.available(), ["grand_bank", "high_street", "bank"] as Array[String], "the Head Office, High Street (#624) and the Branch Office")
	assert_true(Levels.has("jewelry"), "post-launch targets still load for --level and the dev runs")


func test_all_levels_puts_every_target_on_the_board() -> void:
	Levels.all_levels = true
	assert_eq(Levels.available(), Levels.ORDER)


func test_demo_is_bank_only() -> void:
	Demo.forced = true
	assert_eq(Levels.available(), ["bank"] as Array[String])
	assert_true(Levels.has("bank"))
	assert_true(Levels.has("training"), "the tutorial still works in the demo")
	assert_false(Levels.has("jewelry"), "--level=jewelry falls back to the bank")
	assert_false(Levels.has("grand_bank"), "the demo stays small-bank only (stage 6)")
	assert_eq(Levels.next_id("bank"), "bank", "the job board has nowhere to go")


func test_results_screen_offers_the_wishlist_only_in_the_demo() -> void:
	var full: ResultsScreen = preload("res://scenes/ui/results_screen.tscn").instantiate()
	add_child_autofree(full)
	assert_null(full.wishlist_button())
	Demo.forced = true
	var demo: ResultsScreen = preload("res://scenes/ui/results_screen.tscn").instantiate()
	add_child_autofree(demo)
	assert_not_null(demo.wishlist_button())


func test_store_page_opens_in_the_steam_overlay() -> void:
	var svc = SteamServiceScript.new()
	add_child_autofree(svc)
	var fake = FakeSteam.new(FakeSteam.Hub.new(), 11, "Alice")
	svc.use_steam(fake)
	assert_true(svc.open_store_page())
	assert_eq(fake.store_overlays, [[SteamServiceScript.APP_ID, 0]])
	svc.use_steam(null)
	assert_false(svc.open_store_page(), "no Steam: the caller opens the browser instead")


func test_export_presets_include_full_and_demo_builds() -> void:
	var cfg := ConfigFile.new()
	assert_eq(cfg.load("res://export_presets.cfg"), OK)
	var names := {}
	for s in cfg.get_sections():
		if s.begins_with("preset.") and not s.ends_with(".options"):
			names[cfg.get_value(s, "name")] = cfg.get_value(s, "custom_features", "")
	for n in ["Windows", "Linux", "Windows Demo", "Linux Demo"]:
		assert_true(names.has(n), n)
	assert_eq(names["Windows Demo"], "demo")
	assert_eq(names["Linux Demo"], "demo")
	assert_eq(names["Windows"], "")
