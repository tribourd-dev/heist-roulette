class_name Demo
extends RefCounted
## The Next Fest demo build (#89): the same game with only the bank (plus the
## tutorial's practice warehouse), and a wishlist button on the results screen.
##
## A build is the demo when it was exported with the "demo" feature tag (the
## "... Demo" presets in export_presets.cfg), or a dev run passed --demo.

## Targets the demo can load. The job board only offers the ones on Levels.ORDER.
const LEVELS: Array[String] = ["bank", "training"]
## The store page the wishlist button opens (set heist_roulette/store_url once
## the real App ID exists; the Steam overlay is used when Steam is running).
const STORE_URL_SETTING := "heist_roulette/store_url"
const DEFAULT_STORE_URL := "https://store.steampowered.com/"

## --demo (dev) or tests: behave like the demo build.
static var forced := false


static func is_demo() -> bool:
	return forced or OS.has_feature("demo")


static func store_url() -> String:
	return str(ProjectSettings.get_setting(STORE_URL_SETTING, DEFAULT_STORE_URL))


## Open the store page: the Steam overlay when Steam runs, else the browser.
static func open_store() -> void:
	var steam: Node = (Engine.get_main_loop() as SceneTree).root.get_node_or_null("SteamService")
	if steam != null and steam.open_store_page():
		return
	OS.shell_open(store_url())
