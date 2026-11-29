class_name HeistLog
extends Node
## Heist outcome telemetry for balancing the saboteur (#57). On the host, one
## CSV row per finished heist is appended to user://heist_log.csv: when, which
## level, how many players, whether there was a saboteur, who won, how long it
## took, what tripped the alarm, cash, and crew objectives completed.
## Kept locally; also sent, anonymised, through Telemetry only if the player
## opted in to heist stats (#91). How to read it: docs/qa/heist-log.md.

const PATH := "user://heist_log.csv"
const HEADER := "date,level,players,saboteur,winner,duration_s,alarm_source,cash,objectives_done,objectives_total"

var _level: Node
var _started_ms := 0
var _alarm_source := "none"
var _assault := false  # the police assault happened (#226)


func _ready() -> void:
	_level = get_tree().get_first_node_in_group("heist")
	if _level:
		_level.heist_started.connect(_on_heist_started)
		_level.heist_event.connect(_on_heist_event)
	var roles := get_tree().get_first_node_in_group("roles")
	if roles:
		roles.reveal_received.connect(_on_reveal)


func _on_heist_started() -> void:
	_started_ms = Time.get_ticks_msec()
	_alarm_source = "none"
	_assault = false


func _on_heist_event(kind: String, _data: Dictionary) -> void:
	if kind == "assault_started":
		_assault = true
	if kind == "alarm_raised" and _alarm_source == "none":
		_alarm_source = alarm_source(_level.alarm_reason)


## The reveal arrives on every peer; only the host writes, once per heist.
func _on_reveal(reveal: Dictionary) -> void:
	if not multiplayer.is_server() or _level == null or _started_ms == 0:
		return
	var counts := objective_counts(reveal)
	var data := {
		"date": Time.get_datetime_string_from_system(),
		"level": str(_level.get("level_id")),
		"players": _level.get_players().size(),
		"saboteur": reveal.get("saboteur", -1) != -1,
		"winner": reveal.get("winner", "none"),
		"duration": (Time.get_ticks_msec() - _started_ms) / 1000.0,
		"alarm_source": _alarm_source,
		"cash": _level.cash,
		"objectives_done": counts[0],
		"objectives_total": counts[1],
		"assault": _assault,
		"job": str(_level.get_job().current.get("id", "")) if _level.has_method("get_job") and _level.get_job() else "",
		"job_done": _level.get_job().done if _level.has_method("get_job") and _level.get_job() else false,
	}
	append_row(PATH, data)
	Telemetry.record_heist(data, str(_level.get("difficulty")))  # only with the stats consent (#91)
	_started_ms = 0
	if Network.dev_log_positions:
		print("[heist_log] wrote: ", row(data))


# --- Pure helpers (unit-tested) ------------------------------------------------------

static func row(d: Dictionary) -> String:
	return ",".join(PackedStringArray([
		d.date, d.level, str(d.players), "yes" if d.saboteur else "no", d.winner,
		str(roundi(d.duration)), d.alarm_source, str(d.cash),
		str(d.objectives_done), str(d.objectives_total),
	]))


## What tripped the alarm, from the (anonymous) alarm message.
static func alarm_source(reason: String) -> String:
	var r := reason.to_lower()
	if r == "":
		return "none"
	for key in ["guard", "camera", "teller", "manager", "pit boss", "driver", "civilian", "case", "laser", "door"]:  # i18n-ignore
		if key in r:
			return key.replace(" ", "_")
	return "other"


## [completed, total] crew objectives from a Roles reveal.
static func objective_counts(reveal: Dictionary) -> Array:
	var total: int = reveal.get("objectives", {}).size()
	var done := 0
	for ok in reveal.get("completed", {}).values():
		if ok:
			done += 1
	return [done, total]


static func append_row(path: String, d: Dictionary) -> void:
	var fresh := not FileAccess.file_exists(path)
	var f := FileAccess.open(path, FileAccess.READ_WRITE if not fresh else FileAccess.WRITE)
	if f == null:
		push_warning("heist_log: can't open %s" % path)
		return
	f.seek_end()
	if fresh:
		f.store_line(HEADER)
	f.store_line(row(d))
