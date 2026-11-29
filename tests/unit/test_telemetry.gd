extends GutTest
## Crash reporting and opt-in heist stats (#91 / #154): when the backend may
## run, scrubbing, anonymous stats, consent switches, and the guard that only
## Telemetry talks to the crash service.

const ProfileScript := preload("res://scripts/autoload/profile.gd")
const SettingsScript := preload("res://scripts/autoload/settings.gd")
const TelemetryScript := preload("res://scripts/autoload/telemetry.gd")
const FakeSentry := preload("res://tests/unit/fake_sentry.gd")

var path := ""
var profile
var settings
var telemetry
var fake


func before_each() -> void:
	path = "user://test_telemetry_%d.json" % randi()
	profile = ProfileScript.new()
	profile.path = path
	add_child_autofree(profile)
	profile.load_profile(path)
	settings = SettingsScript.new()
	settings.profile = profile
	add_child_autofree(settings)
	fake = FakeSentry.new()
	telemetry = TelemetryScript.new()
	telemetry.profile = profile
	telemetry.settings = settings
	telemetry.backend = fake
	telemetry.use_sdk = false
	telemetry.forced = true  # tests run in a dev build...
	telemetry.headless = false  # ...headless
	ProjectSettings.set_setting(TelemetryScript.DSN_SETTING, "https://key@example.invalid/1")


func after_each() -> void:
	ProjectSettings.set_setting(TelemetryScript.DSN_SETTING, null)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


func test_should_start_rules() -> void:
	var s := TelemetryScript.should_start
	assert_true(s.call(true, true, "dsn", true, false, false), "release build with consent")
	assert_false(s.call(false, true, "dsn", true, false, false), "no consent")
	assert_false(s.call(true, false, "dsn", true, false, false), "notice not answered yet")
	assert_false(s.call(true, true, "", true, false, false), "no DSN (forks, dev builds)")
	assert_false(s.call(true, true, "dsn", false, false, false), "dev build")
	assert_true(s.call(true, true, "dsn", false, false, true), "--telemetry forces a dev build")
	assert_true(s.call(true, false, "dsn", false, false, true), "...and a dev's own run skips the notice")
	assert_false(s.call(true, true, "dsn", true, true, true), "never headless")


func test_consent_defaults() -> void:
	assert_true(settings.get_value("crash_reports"), "crash reports on by default (disclosed)")
	assert_false(settings.get_value("heist_stats"), "stats are opt-in")


func test_scrub_removes_personal_data() -> void:
	var event := {
		"message": "Error in C:/Users/Alice/AppData/Roaming/Godot/x.gd, player Bobby",
		"user": {"id": 76561198000000000},
		"ip_address": "1.2.3.4",
		"server_name": "ALICE-PC",
		"extra": {"log": ["Bobby joined", "C:\\Users\\Alice\\file"]},
	}
	var out: Dictionary = TelemetryScript.scrub(event, "C:/Users/Alice", ["Bobby"])
	assert_false(out.has("user"))
	assert_false(out.has("ip_address"))
	assert_false(out.has("server_name"))
	assert_eq(out.message, "Error in ~/AppData/Roaming/Godot/x.gd, player [player]")
	assert_eq(out.extra.log, ["[player] joined", "~\\file"])


func test_stats_event_is_anonymous() -> void:
	var row := {"date": "2026-11-29T10:00:00", "level": "bank", "players": 4, "saboteur": true,
		"winner": "crew", "duration": 312.6, "alarm_source": "camera", "cash": 12000,
		"objectives_done": 2, "objectives_total": 3, "peer_ids": [1, 2]}
	var e: Dictionary = TelemetryScript.stats_event(row, "hard")
	assert_eq(e.extra.duration_s, 313)
	assert_eq(e.extra.difficulty, "hard")
	assert_false(e.extra.has("date"), "no timestamps from the player's clock")
	assert_false(e.extra.has("peer_ids"), "only whitelisted keys")
	for k in e.extra:
		assert_true(k in TelemetryScript.STATS_KEYS, k)


func test_nothing_starts_before_the_notice() -> void:
	telemetry.forced = false
	telemetry.release_build = true
	add_child_autofree(telemetry)
	assert_false(fake.started, "crash reports default on, but the notice comes first")
	telemetry.answer_notice(true, false)
	assert_true(fake.started)
	assert_true(profile.data.privacy_seen)


func test_stats_only_with_consent() -> void:
	add_child_autofree(telemetry)
	telemetry.answer_notice(true, false)
	telemetry.record_heist({"level": "bank", "duration": 10.0}, "normal")
	assert_eq(fake.events.size(), 0, "stats off")
	settings.set_value("heist_stats", true)
	telemetry.record_heist({"level": "bank", "duration": 10.0}, "normal")
	assert_eq(fake.events.size(), 1)
	assert_eq(fake.events[0].message, "heist_stats")


func test_turning_crash_reports_off_closes_the_backend() -> void:
	add_child_autofree(telemetry)
	telemetry.answer_notice(true, false)
	settings.set_value("crash_reports", false)
	assert_false(fake.started)
	assert_eq(fake.closes, 1)
	telemetry.capture({"message": "boom"})
	assert_eq(fake.events.size(), 0)


func test_stats_alone_keep_it_running_but_no_crash_events() -> void:
	add_child_autofree(telemetry)
	telemetry.answer_notice(false, true)
	assert_true(fake.started)
	telemetry.capture({"message": "boom"})
	assert_eq(fake.events.size(), 0, "crash reports are off")


func test_no_backend_is_a_no_op() -> void:
	telemetry.backend = null
	add_child_autofree(telemetry)
	telemetry.answer_notice(true, true)
	telemetry.capture({"message": "boom"})
	assert_false(telemetry.is_running())


func test_only_telemetry_names_the_sentry_sdk() -> void:
	var re := RegEx.create_from_string("SentrySDK")
	var offenders: Array[String] = []
	for file in _scripts("res://scripts"):
		if file.ends_with("telemetry.gd") or file.ends_with("sentry_backend.gd"):
			continue
		if re.search(FileAccess.get_file_as_string(file)):
			offenders.append(file)
	assert_eq(offenders, [] as Array[String])


func test_privacy_notice_answers_once() -> void:
	var notice: PrivacyNotice = preload("res://scenes/ui/privacy_notice.tscn").instantiate()
	notice.telemetry = telemetry
	add_child_autofree(telemetry)
	add_child_autofree(notice)
	notice.open()
	assert_true(notice.visible)
	assert_true(notice.crash_box().button_pressed, "crash reports ticked")
	assert_false(notice.stats_box().button_pressed, "stats unticked")
	notice.stats_box().button_pressed = true
	notice.confirm()
	assert_false(notice.visible)
	assert_true(settings.get_value("heist_stats"))
	assert_true(telemetry.notice_seen())
	assert_false(notice.should_show(), "asks once")


func _scripts(dir: String) -> Array[String]:
	var out: Array[String] = []
	for f in DirAccess.get_files_at(dir):
		if f.ends_with(".gd"):
			out.append(dir.path_join(f))
	for d in DirAccess.get_directories_at(dir):
		out.append_array(_scripts(dir.path_join(d)))
	return out


func test_sentry_backend_loads_without_crashing() -> void:
	# The real SDK is in addons/sentry; with no DSN it stays a no-op.
	var b = preload("res://scripts/autoload/sentry_backend.gd").new(func(t: String) -> String: return t)
	assert_eq(b.available(), Engine.has_singleton("SentrySDK"))
	assert_true(b.has_method("start") and b.has_method("capture") and b.has_method("close"))


func test_auto_init_is_off() -> void:
	assert_false(ProjectSettings.get_setting("sentry/options/auto_init", true), "Telemetry starts Sentry, only with consent")
	assert_false(ProjectSettings.get_setting("sentry/options/send_default_pii", true))
	assert_false(ProjectSettings.get_setting("sentry/options/attach_log", true), "the log can contain player names")


## Every file the Sentry GDExtension loads or exports next to the game must be
## in the repo (#155: `*.exe` in .gitignore once dropped crashpad_handler.exe,
## which silently disabled native crash reports on Windows).
func test_sentry_addon_files_are_all_present() -> void:
	var cfg := ConfigFile.new()
	assert_eq(cfg.load("res://addons/sentry/sentry.gdextension"), OK)
	var files: Array[String] = []
	for key in cfg.get_section_keys("libraries"):
		files.append(str(cfg.get_value("libraries", key)))
	for key in cfg.get_section_keys("dependencies"):
		for f in (cfg.get_value("dependencies", key) as Dictionary):
			files.append(str(f))
	assert_true(files.size() >= 7, "read the libraries and dependencies: %s" % [files])
	for f in files:
		assert_true(FileAccess.file_exists(f), "missing from the repo: " + f)
