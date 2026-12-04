extends GutHookScript
## GUT pre-run hook (tools/test.sh, .gutconfig.json): makes navigation
## synchronous for every test (NavSync, #542), and records how long each test
## file takes, so the shards can be balanced by measured time (tests/test_timings.tsv).
## Writes "res://path<TAB>seconds" lines to the file in HR_TEST_TIMINGS. A
## file's time runs from its start to the next file's start, so before_all,
## after_all and the frames between files count too. Inner classes add up.

var _out_path: String = ""
var _current: String = ""
var _started_usec: int = 0
var _times: Dictionary = {}


func run() -> void:
	NavSync.apply(gut.get_tree().root)
	_out_path = OS.get_environment("HR_TEST_TIMINGS")
	if _out_path == "":
		return
	gut.start_script.connect(_on_start_script)
	gut.end_run.connect(_on_end_run)


func _on_start_script(coll_script: Variant) -> void:
	_close_current()
	_current = str(coll_script.path)
	_started_usec = Time.get_ticks_usec()


func _on_end_run() -> void:
	_close_current()
	var f := FileAccess.open(_out_path, FileAccess.WRITE)
	if f == null:
		push_warning("timing_hook: cannot write %s" % _out_path)
		return
	for path: String in _times:
		f.store_line("%s\t%.3f" % [path, _times[path]])
	f.close()


func _close_current() -> void:
	if _current == "":
		return
	var secs := (Time.get_ticks_usec() - _started_usec) / 1000000.0
	_times[_current] = float(_times.get(_current, 0.0)) + secs
	_current = ""
