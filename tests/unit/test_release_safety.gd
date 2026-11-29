extends GutTest
## Release safety (Phase 9): what must never ship, and what every build says
## about itself.

const MainMenuScript := preload("res://scripts/ui/main_menu.gd")


func _presets() -> Array[Dictionary]:
	var cfg := ConfigFile.new()
	assert_eq(cfg.load("res://export_presets.cfg"), OK)
	var out: Array[Dictionary] = []
	for section in cfg.get_sections():
		if section.ends_with(".options") or not section.begins_with("preset."):
			continue
		out.append({"name": cfg.get_value(section, "name", ""), "exclude": str(cfg.get_value(section, "exclude_filter", ""))})
	return out


func test_every_export_leaves_out_dev_files() -> void:
	var presets := _presets()
	assert_gt(presets.size(), 1, "found the presets")
	for p in presets:
		for must in ["tests/*", "tools/*", "docs/*", "addons/gut/*", ".smoke/*", ".claude/*"]:
			assert_string_contains(p.exclude, must, "%s excludes %s" % [p.name, must])


## The `if OS.is_debug_build():` block that holds `call`: every line between the
## `if` and the call is indented deeper than the `if`.
func _gated(src: String, call: String) -> bool:
	var lines := src.split("\n")
	for i in lines.size():
		if not lines[i].contains(call):
			continue
		var depth := lines[i].length() - lines[i].strip_edges(true, false).length()
		for k in range(i - 1, -1, -1):
			var l := lines[k]
			if l.strip_edges() == "":
				continue
			var d := l.length() - l.strip_edges(true, false).length()
			if d < depth:
				if l.strip_edges().begins_with("if OS.is_debug_build()"):
					return true
				depth = d  # an enclosing block: keep looking outwards
				if d == 0:
					return false
		return false
	return false


func test_dev_tools_only_in_debug_builds() -> void:
	var src: String = load("res://scripts/gameplay/game.gd").source_code
	assert_true(_gated(src, "DebugOverlay.install("), "the overlay is installed inside `if OS.is_debug_build():`")
	assert_true(_gated(src, "ScenarioRunner.start("), "scenarios start inside `if OS.is_debug_build():`")
	assert_false(_gated("func f():\n\tScenarioRunner.start(x)\n", "ScenarioRunner.start("), "the check itself can fail")


func test_no_secret_in_the_repo_settings() -> void:
	var proj := FileAccess.get_file_as_string("res://project.godot")
	assert_false(proj.contains("ingest.sentry.io"), "no Sentry DSN baked into project.godot")
	assert_false(FileAccess.get_file_as_string("res://export_presets.cfg").contains("ingest.sentry.io"))


func test_build_id() -> void:
	var id: String = MainMenuScript.build_id()
	assert_string_starts_with(id, "v")
	assert_string_contains(id, str(ProjectSettings.get_setting("application/config/version")))
	if OS.is_debug_build():
		assert_string_contains(id, "dev", "dev builds say so")
