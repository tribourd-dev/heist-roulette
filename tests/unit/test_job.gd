extends GutTest
## The job (#227): one public job per real heist, picked from the layout seed,
## named first in the brief.

const HeistScript := preload("res://scripts/gameplay/heist.gd")


class FakePlayer extends Node3D:
	func respawn(pos: Vector3) -> void:
		global_position = pos


var heist
var me: FakePlayer


func before_each() -> void:
	heist = HeistScript.new()
	add_child_autofree(heist)
	heist.players_root = Node3D.new()
	add_child_autofree(heist.players_root)
	me = FakePlayer.new()
	me.name = str(multiplayer.get_unique_id())
	heist.players_root.add_child(me)
	me.global_position = Vector3(20, 0, 20)
	heist.reset_state()


func test_pick_is_seeded() -> void:
	assert_eq(Job.pick_index(0, 4), 0, "seed 0: the first job, always")
	assert_eq(Job.pick_index(4821, 4), Job.pick_index(4821, 4), "the same layout, the same job")
	var seen := {}
	for s in range(1, 201):
		var i := Job.pick_index(s, 4)
		assert_between(i, 0, 3)
		seen[i] = true
	assert_eq(seen.size(), 4, "every job comes up")


func test_brief_names_the_job() -> void:
	var job: Job = heist.get_job()
	assert_eq(job.current.get("id", ""), "deposit_box", "bank, seed 0")
	assert_eq(I18n.show(heist.brief()[0]), "MAIN JOB: The marked deposit box, vault")


func test_no_job_in_training() -> void:
	heist.set_level("training")
	assert_true(heist.get_job().current.is_empty())
	for line in heist.brief():
		assert_false(I18n.show(line).begins_with("MAIN JOB"))


func test_bank_lists_four_jobs() -> void:
	var jobs: Array[Dictionary] = heist.level.jobs()
	assert_eq(jobs.size(), 4)
	for j in jobs:
		for k in ["id", "name", "where", "kind", "pos", "value", "light"]:
			assert_true(j.has(k), "%s has %s" % [j.get("id", "?"), k])
