extends GutTest
## The --perf probe's maths (#97).


func test_stats() -> void:
	var v: Array[float] = []
	for i in 100:
		v.append(float(i + 1))
	var s := PerfProbe.stats(v)
	assert_almost_eq(s.avg, 50.5, 0.001)
	assert_eq(s.p95, 96.0)
	assert_eq(s.max, 100.0)
	var empty: Array[float] = []
	assert_eq(PerfProbe.stats(empty).avg, 0.0)


func test_memory_is_n_a_in_release_builds() -> void:
	assert_eq(PerfProbe.memory_text(true, 3.0 * 1048576.0), "3.0 MB")
	assert_eq(PerfProbe.memory_text(false, 0.0), "n/a (release build)", "a release build's 0 isn't a reading")
