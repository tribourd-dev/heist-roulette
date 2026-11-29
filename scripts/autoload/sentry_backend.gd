extends RefCounted
## Telemetry's real backend (#155): the Sentry Godot SDK (addons/sentry,
## pinned 2.5.1). Telemetry creates it only when the SentrySDK singleton exists,
## and this is the only script besides telemetry.gd allowed to name it.
##
## - Auto-init is off in project.godot; start() initialises Sentry with our DSN
##   and release, `send_default_pii` off (no IP addresses or user), and no log or
##   screenshot attachments (the log can contain player names).
## - Every event, including crashes and script errors Sentry captures by itself,
##   goes through before_send, which runs Telemetry's scrubber on its message and
##   exception texts and removes the user.

const LEVELS := {"debug": 0, "info": 1, "warning": 2, "error": 3, "fatal": 4}

## (text: String) -> String: Telemetry's scrubber for free text.
var scrub_text: Callable
var _sdk: Object


func _init(p_scrub_text: Callable) -> void:
	scrub_text = p_scrub_text
	_sdk = Engine.get_singleton("SentrySDK") if Engine.has_singleton("SentrySDK") else null


static func available() -> bool:
	return Engine.has_singleton("SentrySDK")


func start(dsn: String, release: String) -> void:
	if _sdk == null:
		return
	_sdk.init(func(options: Object) -> void:
		options.dsn = dsn
		options.release = "heist-roulette@" + release
		options.send_default_pii = false
		options.attach_log = false
		options.attach_screenshot = false
		options.attach_scene_tree = false
		options.before_send = _before_send)


func set_context(name: String, data: Dictionary) -> void:
	if _sdk:
		_sdk.set_context(name, data)


## `event`: {message, level ("info"...), tags: {}, extra: {}}. Returns the event id.
func capture(event: Dictionary) -> String:
	if _sdk == null:
		return ""
	var e: Object = _sdk.create_event()
	e.message = str(event.get("message", ""))
	e.level = LEVELS.get(str(event.get("level", "error")), 3)
	var tags: Dictionary = event.get("tags", {})
	for k in tags:
		e.set_tag(str(k), str(tags[k]))
	var extra: Dictionary = event.get("extra", {})
	if not extra.is_empty():
		e.set_context("data", extra)
	return _sdk.capture_event(e)


func close() -> void:
	if _sdk:
		_sdk.close()


func _before_send(e: Object) -> Object:
	e.message = scrub_text.call(e.message)
	for i in e.get_exception_count():
		e.set_exception_value(i, scrub_text.call(e.get_exception_value(i)))
	return e
