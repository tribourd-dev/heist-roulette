extends GutTest
## --dev-tools-run stands at fixed spots of the original layout; on mirrored
## (odd) seeds they must flip, or every jewelry step after the gate missed.

var run: DevToolsRun
var level: Level


func before_each() -> void:
	level = Level.new()
	run = DevToolsRun.new()
	run._heist = _FakeHeist.new()
	run._heist.level = level


func after_each() -> void:
	level.free()
	run._heist.free()
	run.free()


class _FakeHeist:
	extends Node
	var level: Level


func test_original_layout_keeps_points() -> void:
	level.mirrored = false
	assert_eq(run._lp(Vector3(-6, 0.1, -5.8)), Vector3(-6, 0.1, -5.8))
	assert_eq(run._sx(), 1.0)


func test_mirrored_layout_flips_x() -> void:
	level.mirrored = true
	assert_eq(run._lp(Vector3(-6, 0.1, -5.8)), Vector3(6, 0.1, -5.8))
	assert_eq(run._sx(), -1.0)


func test_no_bare_layout_points_left() -> void:
	var src: String = (DevToolsRun as Script).source_code
	var re := RegEx.create_from_string("(?<!_lp\\()Vector3\\(-?[0-9.]+, 0\\.(1|25), -?[0-9.]+\\)")
	var bare: Array = []
	for m in re.search_all(src):
		bare.append(m.get_string())
	assert_eq(bare, [], "every fixed spot goes through _lp()")
