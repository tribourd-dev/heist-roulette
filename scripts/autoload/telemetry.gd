extends Node
## Crash reporting and opt-in heist stats (#91, spec
## docs/superpowers/specs/2026-11-29-crash-reporting-design.md). Autoload
## `Telemetry`: the only code that talks to the crash service.
##
## - Talks to a small **backend** object, never to the Sentry SDK directly:
##   start(dsn, release), set_context(name, data), capture(event), close().
##   The real Sentry backend arrives with #155; tests use FakeSentry. With no
##   backend (CI, dev machines without the SDK) everything is a no-op.
## - Starts only with consent, a DSN, and in an exported release build (or with
##   the --telemetry dev flag), never headless, and never before the player has
##   answered the first-launch privacy notice.
## - Every event is scrubbed first: no user / IP fields, no home directory, no
##   player names. Heist stats are anonymous and sent only with the stats consent.

## Set at export time from the SENTRY_DSN secret (#155). Empty = never send.
const DSN_SETTING := "heist_roulette/telemetry/dsn"
const SentryBackend := preload("res://scripts/autoload/sentry_backend.gd")
## Fields Sentry might fill that identify a person or machine.
const PERSONAL_KEYS := ["user", "ip_address", "server_name", "username", "email"]
## The only keys a heist stats event may carry.
const STATS_KEYS := ["level", "difficulty", "players", "saboteur", "winner", "duration_s",
	"alarm_source", "cash", "objectives_done", "objectives_total", "assault", "job", "job_done"]

## The crash service backend (see above), or null.
var backend: Object = null
## The profile / settings to read (the autoloads; tests set their own).
var profile: Node
var settings: Node
## --telemetry: start even in a dev build (for testing against a test project).
var forced := false
## Create the real Sentry backend when the SDK is loaded and none was given
## (tests turn this off so they never talk to Sentry).
var use_sdk := true
## Overridable for tests (which run headless in a dev build).
var headless := DisplayServer.get_name() == "headless"
var release_build := OS.has_feature("template") and not OS.is_debug_build()

var _started := false


func _ready() -> void:
	if profile == null:
		profile = get_node_or_null("/root/Profile")
	if settings == null:
		settings = get_node_or_null("/root/Settings")
	if settings:
		settings.changed.connect(_on_setting_changed)
	# Our own dev flags, read now: Network.apply_dev_args() runs later, from the game scene.
	var args := Network.parse_dev_args(OS.get_cmdline_user_args())
	forced = forced or args.telemetry
	var crash_test: bool = args.crash_test
	if crash_test:
		headless = false  # asked for explicitly (the Sentry check workflow runs headless)
	if backend == null and use_sdk and SentryBackend.available():
		backend = SentryBackend.new(_scrub_text)
	refresh()
	if crash_test:
		_send_crash_test()
	if args.native_crash_test:
		_native_crash_test()


# --- Pure rules (unit-tested) -------------------------------------------------------

## Whether the backend may run at all.
static func should_start(consent: bool, notice_seen: bool, dsn: String, release_build: bool,
		headless: bool, force: bool) -> bool:
	if not consent or dsn == "" or headless:
		return false
	if not notice_seen and not force:  # a dev's own --telemetry run needs no notice
		return false
	return release_build or force


## A copy of `event` with personal fields removed, `home` replaced by "~" and
## each of `names` replaced by "[player]", in every string at any depth.
static func scrub(event, home: String, names: Array):
	match typeof(event):
		TYPE_DICTIONARY:
			var out := {}
			for k in event:
				if str(k) in PERSONAL_KEYS:
					continue
				out[k] = scrub(event[k], home, names)
			return out
		TYPE_ARRAY:
			var arr := []
			for v in event:
				arr.append(scrub(v, home, names))
			return arr
		TYPE_STRING, TYPE_STRING_NAME:
			var s := str(event)
			if home != "":
				s = s.replace(home, "~").replace(home.replace("/", "\\"), "~")
			for n in names:
				if str(n).length() >= 2:
					s = s.replace(str(n), "[player]")
			return s
	return event


## The anonymous heist stats event for one HeistLog row (plus difficulty):
## only STATS_KEYS, no date, no ids.
static func stats_event(row: Dictionary, difficulty: String) -> Dictionary:
	var d := row.duplicate()
	d["duration_s"] = roundi(float(row.get("duration", 0.0)))
	d["difficulty"] = difficulty
	var data := {}
	for k in STATS_KEYS:
		if d.has(k):
			data[k] = d[k]
	return {"message": "heist_stats", "level": "info", "tags": {"kind": "heist_stats"}, "extra": data}


# --- Running ---------------------------------------------------------------------------

## Start or stop the backend to match consent and build. Called at start-up,
## when the settings change, and when the privacy notice is answered.
func refresh() -> void:
	var want := backend != null and should_start(
		_crash_consent() or _stats_consent(), notice_seen(), dsn(), release_build, headless, forced)
	if want and not _started:
		backend.start(dsn(), str(ProjectSettings.get_setting("application/config/version", "dev")))
		backend.set_context("game", {"protocol": Network.PROTOCOL_VERSION, "os": OS.get_name(),
			"gpu": RenderingServer.get_video_adapter_name()})
		_started = true
	elif not want and _started:
		backend.close()
		_started = false


func is_running() -> bool:
	return _started


func notice_seen() -> bool:
	return profile != null and bool(profile.data.get("privacy_seen", false))


## The player answered the first-launch notice.
func answer_notice(crash_reports: bool, heist_stats: bool) -> void:
	if settings:
		settings.set_value("crash_reports", crash_reports)
		settings.set_value("heist_stats", heist_stats)
	if profile:
		profile.data["privacy_seen"] = true
		profile.save_profile()
	refresh()


## The DSN baked into the build; with --telemetry, the SENTRY_DSN environment
## variable also works (testing against the project from a dev checkout).
func dsn() -> String:
	var d := str(ProjectSettings.get_setting(DSN_SETTING, ""))
	if d == "" and forced:
		d = OS.get_environment("SENTRY_DSN")
	return d


## Send an error/crash event (scrubbed), if crash reports are on.
func capture(event: Dictionary) -> void:
	if _started and _crash_consent():
		backend.capture(_scrubbed(event))


## Host: one finished heist (HeistLog's row), if the stats consent is on.
func record_heist(row: Dictionary, difficulty: String) -> void:
	if _started and _stats_consent():
		backend.capture(_scrubbed(stats_event(row, difficulty)))


# --- Internals ---------------------------------------------------------------------------

func _crash_consent() -> bool:
	return settings != null and bool(settings.get_value("crash_reports"))


func _stats_consent() -> bool:
	return settings != null and bool(settings.get_value("heist_stats"))


func _scrubbed(event: Dictionary) -> Dictionary:
	var names := []
	if multiplayer.has_multiplayer_peer():
		for id in [multiplayer.get_unique_id()] + Array(multiplayer.get_peers()):
			names.append(Network.display_name(id))
	return scrub(event, OS.get_environment("USERPROFILE") if OS.get_name() == "Windows" else OS.get_environment("HOME"), names)


func _exit_tree() -> void:
	if _started:
		backend.close()  # flushes queued events
		_started = false


func _scrub_text(text: String) -> String:
	return _scrubbed({"t": text}).t


## --crash-test: send one test error (proves the wiring end to end).
func _send_crash_test() -> void:
	if not _started:
		print("[telemetry] crash test: not running (needs --telemetry, SENTRY_DSN, consent and the privacy notice answered)")
		return
	var id = backend.capture(_scrubbed({"message": "Crash test from --crash-test", "level": "error",  # i18n-ignore
		"tags": {"kind": "crash_test"}}))
	print("[telemetry] crash test sent: ", id)


## --native-crash-test: crash the engine itself (proves native crashes and
## their uploaded debug symbols end to end, #155). Only while Sentry is running.
func _native_crash_test() -> void:
	if not _started:
		print("[telemetry] native crash test: not running (needs --telemetry, a DSN and consent)")
		return
	print("[telemetry] native crash test: crashing in 2 s")
	await get_tree().create_timer(2.0).timeout  # let the crash handler finish starting
	OS.crash("Native crash test from --native-crash-test")  # i18n-ignore


func _on_setting_changed(key: String) -> void:
	if key in ["crash_reports", "heist_stats"]:
		refresh()
