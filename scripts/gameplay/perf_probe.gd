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
## Frames slower than this are listed with their time, to tell a burst at the
## start (first-use shaders, assets) from a steady rhythm (vsync, the OS).
const SLOW_MS := 25.0
var _slow: Array[String] = []


static func start(parent: Node, secs: float, after := 0.0) -> void:
	var p := PerfProbe.new()
	p.name = "PerfProbe"
	p.seconds = secs
	if after > 0.0:
		p._warmup = after  # --perf-after (#581)
	parent.add_child(p)


func _process(delta: float) -> void:
	if _warmup > 0.0:
		_warmup -= delta
		return
	_t += delta
	_frame_ms.append(delta * 1000.0)
	if delta * 1000.0 > SLOW_MS and _slow.size() < 12:
		_slow.append("%.1fs:%.0fms" % [_t, delta * 1000.0])  # i18n-ignore (dev output)
	_process_ms.append(Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0)
	_physics_ms.append(Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0)
	if _t >= seconds:
		print(report())
		set_process(false)


## Average / p95 / p99 / worst of a list of milliseconds. Pure. The 1% low
## frame rate is 1000 / p99.
static func stats(values: Array[float]) -> Dictionary:
	if values.is_empty():
		return {"avg": 0.0, "p95": 0.0, "p99": 0.0, "max": 0.0}
	var sorted := values.duplicate()
	sorted.sort()
	var total := 0.0
	for v in values:
		total += v
	return {"avg": total / values.size(), "p95": sorted[mini(int(sorted.size() * 0.95), sorted.size() - 1)],
		"p99": sorted[mini(int(sorted.size() * 0.99), sorted.size() - 1)], "max": sorted[-1]}


## The machine and renderer, for the record (Phase 9).
static func machine() -> String:
	return "%s · %d threads · %s · %s · Godot %s" % [OS.get_processor_name(), OS.get_processor_count(),  # i18n-ignore (dev output)
		RenderingServer.get_video_adapter_name(), ProjectSettings.get_setting("rendering/renderer/rendering_method", "?"),
		Engine.get_version_info().string]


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
	# Headless: the frame time is a fixed step and the render monitors are 0, so
	# only the CPU side means anything. Godot refreshes the process and physics
	# monitors about once a second, so their p95/max over a 10 s run are coarse:
	# read the averages.
	var headless := DisplayServer.get_name() == "headless"
	var frame_line := "frame n/a (headless)" if headless else "frame ms avg %.2f p95 %.2f p99 %.2f max %.2f  (%.0f fps, 1%% low %.0f)  slow frames: %s" % [  # i18n-ignore (dev output)
		f.avg, f.p95, f.p99, f.max, 1000.0 / maxf(f.avg, 0.001), 1000.0 / maxf(f.p99, 0.001), ", ".join(_slow) if not _slow.is_empty() else "none"]
	var gpu_line := "" if headless else " video %.1f MB draw calls %d" % [  # i18n-ignore (dev output)
		Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0, int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))]
	return "[perf] %s\n[perf] frames=%d  %s\n[perf] process ms avg %.2f p95 %.2f max %.2f | physics ms avg %.2f p95 %.2f max %.2f\n[perf] nodes=%d objects=%d orphans=%d memory %s%s\n[perf] machine %s" % [  # i18n-ignore (dev output)
		what, _frame_ms.size(), frame_line, pr.avg, pr.p95, pr.max, ph.avg, ph.p95, ph.max,
		int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)), int(Performance.get_monitor(Performance.OBJECT_COUNT)),
		int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)),
		memory_text(OS.is_debug_build(), Performance.get_monitor(Performance.MEMORY_STATIC)), gpu_line, machine()]


## Godot only counts static memory in debug builds: a release export reports 0,
## which would read as "no memory used". Pure.
static func memory_text(debug_build: bool, bytes: float) -> String:
	return "%.1f MB" % (bytes / 1048576.0) if debug_build else "n/a (release build)"  # i18n-ignore (dev output)
