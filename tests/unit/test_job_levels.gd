extends GutTest
## Every real target's four jobs (#227): listed, reachable from the walkable
## floor (also mirrored), and completable on every layout variant.

const HeistScript := preload("res://scripts/gameplay/heist.gd")
const REAL := ["bank", "jewelry", "casino", "depot", "chemical", "museum", "mansion", "marina"]
## Items on desks sit off the navmesh: within arm's reach of it is enough.
const REACH := 1.5


func _build(id: String, layout_seed := 0) -> Level:
	var heist = HeistScript.new()
	add_child_autofree(heist)
	var lvl: Level = Levels.create(id)
	lvl.heist = heist
	add_child_autofree(lvl)
	heist.layout_seed = layout_seed
	lvl.build()
	return lvl


func test_every_real_level_has_four_jobs() -> void:
	for id: String in REAL:
		var jobs := _build(id).jobs()
		assert_eq(jobs.size(), 4, id)
		var ids := {}
		for j in jobs:
			ids[j.id] = true
		assert_eq(ids.size(), 4, "%s: unique ids" % id)
	assert_eq(_build("training").jobs().size(), 0)


func test_job_spots_are_reachable() -> void:
	for id: String in REAL:
		for s in [0, 1]:
			var lvl := _build(id, s)
			var region: RID = lvl._nav.get_rid()
			for i in 30:
				await wait_physics_frames(1)
				if NavigationServer3D.region_get_closest_point(region, lvl.jobs()[0].pos) != Vector3.ZERO:
					break
			for j in lvl.jobs():
				var p := NavigationServer3D.region_get_closest_point(region, j.pos)
				assert_lte(Vector2(p.x - j.pos.x, p.z - j.pos.z).length(), REACH, "%s seed %d %s" % [id, s, j.id])
			lvl.get_parent().remove_child(lvl)
			lvl.heist.get_parent().remove_child(lvl.heist)
			await wait_physics_frames(2)


func test_every_job_completable_on_variants() -> void:
	for id: String in REAL:
		for s in [0, 1, 2, 3]:
			var heist = HeistScript.new()
			add_child_autofree(heist)
			heist.players_root = Node3D.new()
			add_child_autofree(heist.players_root)
			heist.layout_seed = s
			heist.set_level(id)
			var job: Job = heist.get_job()
			for i in heist.level.jobs().size():
				job.setup_index(heist.level, i)
				var label := "%s seed %d %s" % [id, s, job.current.id]
				match job.current.kind:
					"item", "crate":
						assert_not_null(job.bag, label)
						assert_true(job.bag.job, label)
					"frisk":
						assert_not_null(job.bag, label)
						assert_not_null(heist.level.find_child(job.current.guard, true, false), label + ": the guard")
					"case":
						assert_true(heist.level.obstacles[job.current.case].marked, label)
					"action":
						assert_not_null(heist.level.get_node_or_null("JobSpot"), label)
