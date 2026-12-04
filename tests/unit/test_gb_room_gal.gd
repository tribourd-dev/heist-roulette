extends "res://tests/unit/gb_room_harness.gd"
## GAL (#501, vault routes plan "routes and tools", Task 6): the bridge rope.
## Tie it once (3 s, event rope_tied); then anyone slides 2 s from the bridge to
## the hall floor with a 4 m landing noise; one way; not with the cart; the
## drop is clear of floors and walls; Play again unties it.


func before_all() -> void:
	await make(0)


func after_all() -> void:
	await unmake()


func before_each() -> void:
	fresh()


func _rope() -> GBGalRope.Rope:
	return ob("gal_rope") as GBGalRope.Rope


## Run the rope's frame `seconds` long, in 1/60 s steps.
func _run(seconds: float) -> void:
	for i in int(ceil(seconds * 60.0)):
		_rope()._physics_process(1.0 / 60.0)


func test_tie_once() -> void:
	stand_by("gal_rope", Vector3(0, -1.0, -0.9))
	assert_eq(offer("gal_rope"), {"prompt": GBGalRope.TIE_TEXT, "time": 3.0})
	_rope()._use(id())
	assert_true(_rope().tied)
	assert_true(events.any(func(e: Array) -> bool: return e[0] == "rope_tied"), "event rope_tied")
	assert_eq(offer("gal_rope").get("prompt"), GBGalRope.SLIDE_TEXT, "then it offers the slide, not a second tie")


func test_slide() -> void:
	_rope().tied = true
	me.global_position = lvl.to_global(lvl._m(GBGalRope.KNOT + Vector3(0, 0, -0.9)))
	assert_true(_rope().start_slide(id()))
	assert_true(_rope().sliding())
	_run(1.0)
	assert_gt(me.global_position.y, 0.5, "half way: still in the air")
	assert_true(noises.is_empty(), "no thump before landing")
	_run(1.1)
	assert_false(_rope().sliding())
	var land := lvl.to_global(lvl._m(GBGalRope.LANDING))
	assert_lt(me.global_position.distance_to(land), 0.05, "on the hall floor after 2 s")
	assert_eq(noises.size(), 1, "one thump")
	assert_eq(noises[0][1], 4.0, "heard 4 m")


func test_one_way() -> void:
	_rope().tied = true
	me.global_position = lvl.to_global(lvl._m(GBGalRope.LANDING))
	assert_false(_rope()._in_range(me.global_position), "no climbing back up from the hall floor")


func test_no_cart() -> void:
	_rope().tied = true
	if lvl.cart == null:
		pass_test("no cart on this layout")
		return
	lvl.cart.set("pushed_by", id())
	assert_eq(offer("gal_rope").get("info_only"), true, "with the cart: told to let go")
	assert_false(_rope().start_slide(id()), "the cart doesn't come down a rope")
	lvl.cart.set("pushed_by", 0)
	assert_true(_rope().start_slide(id()), "without it: down you go")


func test_drop_is_clear() -> void:
	var space := lvl.get_world_3d().direct_space_state
	var top := lvl.to_global(lvl._m(GBGalRope.TOP))
	var land := lvl.to_global(lvl._m(GBGalRope.LANDING)) + Vector3(0, 0.3, 0)
	for t in [0.35, 0.55, 0.75, 1.0]:  # the drop (the hop over the rail is scripted)
		var a := lvl.to_global(lvl._m(GBGalRope.slide_point(lvl._m(GBGalRope.KNOT), maxf(0.15, t - 0.2))))
		var b := lvl.to_global(lvl._m(GBGalRope.slide_point(lvl._m(GBGalRope.KNOT), t))) + Vector3(0, 0.3, 0)
		var q := PhysicsRayQueryParameters3D.create(a + Vector3(0, 0.3, 0), b)
		q.exclude = [_rope().get_rid()]
		var hit := space.intersect_ray(q)
		assert_true(hit.is_empty(), "the slide %.2f is clear: hit %s" % [t, hit.get("collider")])
	assert_gt(top.y, land.y + 6.0, "it is a long way down")


func test_reset() -> void:
	_rope()._use(id())
	_rope().start_slide(id())
	heist.reset_state()
	assert_false(_rope().tied, "Play again: untied")
	assert_false(_rope().sliding())
