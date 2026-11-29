class_name PerfProbe
extends Node
## --perf=SECONDS (#97): samples frame, process and physics times every frame
## and prints a summary (average, 95th percentile, worst) with what the level
## is simulating. Used for the budgets in docs/qa/performance.md.
## Headless runs measure the simulation (CPU); windowed runs add rendering.

var seconds := 10.0
var _frame_ms: Array[float] = []
var _process_ms: Array[float] = []
var _physics_ms: Array[float] = []
var _t := 0.0
## Skip the level build: the navmesh bake shows as one ~15 ms physics frame,
## reported for about a second after it (see docs/qa/performance.md).
var _warmup := 2.0


static func start(parent: Node, secs: float) -> void:
	var p := PerfProbe.new()
	p.name = "PerfProbe"
	p.seconds = secs
	parent.add_child(p)


func _process(delta: float) -> void:
	if _warmup > 0.0:
		_warmup -= delta
		return
	_t += delta
	_frame_ms.append(delta * 1000.0)
	_process_ms.append(Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0)
	_physics_ms.append(Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0)
	if _t >= seconds:
		print(report())
		set_process(false)


## Average / p95 / worst of a list of milliseconds. Pure.
static func stats(values: Array[float]) -> Dictionary:
	if values.is_empty():
		return {"avg": 0.0, "p95": 0.0, "max": 0.0}
	var sorted := values.duplicate()
	sorted.sort()
	var total := 0.0
	for v in values:
		total += v
	return {"avg": total / values.size(), "p95": sorted[mini(int(sorted.size() * 0.95), sorted.size() - 1)], "max": sorted[-1]}


func report() -> String:
	var heist := get_tree().get_first_node_in_group("heist")
	var what := ""
	if heist != null and heist.get("level") != null:
		what = "%s (%s, layout %d): %d guards, %d cameras, %d civilians, %d players" % [heist.level_id, heist.difficulty,  # i18n-ignore (dev output)
			heist.layout_seed, heist.level.guards.size(), heist.level.cameras.size(), heist.get_civilians().size(),
			heist.get_players().size()]
	var f := stats(_frame_ms)
	var pr := stats(_process_ms)
	var ph := stats(_physics_ms)
	return "[perf] %s\n[perf] frames=%d  frame ms avg %.2f p95 %.2f max %.2f  (%.0f fps)\n[perf] process ms avg %.2f p95 %.2f max %.2f | physics ms avg %.2f p95 %.2f max %.2f\n[perf] nodes=%d objects=%d" % [  # i18n-ignore (dev output)
		what, _frame_ms.size(), f.avg, f.p95, f.max, 1000.0 / maxf(f.avg, 0.001), pr.avg, pr.p95, pr.max, ph.avg, ph.p95, ph.max,
		int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)), int(Performance.get_monitor(Performance.OBJECT_COUNT))]
