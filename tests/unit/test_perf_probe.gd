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
