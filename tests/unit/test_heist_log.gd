extends GutTest
## Heist outcome telemetry (#57): one CSV row per heist, for saboteur balancing.

const TMP := "user://test_heist_log.csv"


func after_each() -> void:
	if FileAccess.file_exists(TMP):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(TMP))


func _sample() -> Dictionary:
	return {
		"date": "2026-11-28T20:15:00", "level": "bank", "players": 3, "saboteur": true,
		"winner": "crew", "duration": 312.4, "alarm_source": "camera", "cash": 12500,
		"objectives_done": 1, "objectives_total": 2,
	}


func test_row_matches_header_columns() -> void:
	var cols := HeistLog.HEADER.split(",")
	var row := HeistLog.row(_sample()).split(",")
	assert_eq(row.size(), cols.size())


func test_row_values() -> void:
	assert_eq(HeistLog.row(_sample()), "2026-11-28T20:15:00,bank,3,yes,crew,312,camera,12500,1,2")


func test_alarm_source_from_reason() -> void:
	assert_eq(HeistLog.alarm_source("A guard spotted the crew!"), "guard")
	assert_eq(HeistLog.alarm_source("A security camera spotted the crew!"), "camera")
	assert_eq(HeistLog.alarm_source("The teller hit the panic button!"), "teller")
	assert_eq(HeistLog.alarm_source("The manager hit the panic button!"), "manager")
	assert_eq(HeistLog.alarm_source("A civilian alerted security!"), "civilian")
	assert_eq(HeistLog.alarm_source("A display case alarm went off!"), "case")
	assert_eq(HeistLog.alarm_source(""), "none")
	assert_eq(HeistLog.alarm_source("Something new happened"), "other")


func test_append_writes_header_once() -> void:
	HeistLog.append_row(TMP, _sample())
	HeistLog.append_row(TMP, _sample())
	var lines := FileAccess.get_file_as_string(TMP).strip_edges().split("\n")
	assert_eq(lines.size(), 3, "header + 2 rows")
	assert_eq(lines[0], HeistLog.HEADER)


func test_counts_completed_objectives_from_reveal() -> void:
	var reveal := {"objectives": {2: "ghost", 3: "panel_pro"}, "completed": {2: true, 3: false}}
	assert_eq(HeistLog.objective_counts(reveal), [1, 2])
	assert_eq(HeistLog.objective_counts({}), [0, 0])
