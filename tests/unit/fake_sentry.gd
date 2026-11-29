extends RefCounted
## A stand-in for Telemetry's crash-service backend (start / set_context /
## capture / close), so CI can test consent and scrubbing without Sentry.

var started := false
var dsn := ""
var release := ""
var contexts := {}
var events: Array[Dictionary] = []
var closes := 0


func start(p_dsn: String, p_release: String) -> void:
	started = true
	dsn = p_dsn
	release = p_release


func set_context(name: String, data: Dictionary) -> void:
	contexts[name] = data


func capture(event: Dictionary) -> void:
	events.append(event)


func close() -> void:
	started = false
	closes += 1
