extends GutTest
## The job (#227): one public job per real heist, picked from the layout seed,
## named first in the brief.

const GameScript := preload("res://scripts/gameplay/game.gd")
const HeistScript := preload("res://scripts/gameplay/heist.gd")


class FakePlayer extends Node3D:
	func respawn(pos: Vector3, _yaw := 0.0) -> void:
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
	assert_eq(I18n.show(heist.brief()[0]), "MAIN JOB: The marked deposit box, the basement deposit annex")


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


# --- Task 2: job items and "done" ---

func _job_bag() -> Node3D:
	return heist.get_job().bag


func test_job_bag_spawns_where_the_job_says() -> void:
	var bag := _job_bag()
	assert_not_null(bag)
	assert_true(bag.job)
	assert_true(bag.light)
	assert_eq(bag.value, 0)
	assert_lt(bag.global_position.distance_to(heist.get_job().current.pos), 0.5)
	assert_true(bag in heist._bags, "the rules see it like any loot")


func test_securing_the_job_bag_marks_done() -> void:
	heist.start_heist()
	watch_signals(heist)
	var bag := _job_bag()
	bag.carried_by = multiplayer.get_unique_id()
	heist._secure(bag)
	assert_true(heist.get_job().done)
	assert_signal_emitted_with_parameters(heist, "heist_event", ["job_done", {"by": multiplayer.get_unique_id(), "job": "deposit_box"}])
	assert_eq(heist.cash, 0, "worth nothing on its own")


func test_job_bag_obeys_loot_rules() -> void:
	heist.start_heist()
	var bag := _job_bag()
	assert_true(bag.is_pickable())
	bag.carried_by = multiplayer.get_unique_id()
	assert_false(bag.is_pickable(), "one carrier at a time")
	bag.carried_by = 0
	assert_true(bag.is_pickable(), "dropped: anyone can pick it up again")


func test_saboteur_secures_job_it_counts() -> void:
	heist.start_heist()
	var bag := _job_bag()
	bag.carried_by = 7  # whoever carries it, the job is the crew's
	heist._secure(bag)
	assert_true(heist.get_job().done)


func test_play_again_resets_the_job() -> void:
	heist.start_heist()
	var bag := _job_bag()
	bag.carried_by = multiplayer.get_unique_id()
	heist._secure(bag)
	heist.restart_heist()
	assert_false(heist.get_job().done)
	assert_false(_job_bag().secured)


func test_stat_and_result_lines() -> void:
	var job: Job = heist.get_job()
	assert_eq(GameScript.stats_data(0, 0, true, {}, false, 0, job).job, "todo")
	job.done = true
	assert_eq(GameScript.stats_data(0, 0, true, {}, false, 0, job).job, "done")
	heist.start_heist()
	heist._end(HeistScript.State.ESCAPED, I18n.pack("test"))
	assert_string_contains(I18n.show(heist.result_text), "The job: The marked deposit box ✓")


# --- Final review fixes ---

func test_staging_banner_shows_the_job_line_unpacked() -> void:
	var text: String = HeistScript.staging_banner(true, heist.job_brief_line(), heist.ways_in_count())
	assert_string_contains(text, "MAIN JOB: The marked deposit box, the basement deposit annex")
	assert_false(text.contains("%s"), "no raw placeholders")
	assert_false(text.contains(String.chr(0x1f)), "no packing separators")


func test_van_leaves_once_the_job_is_done_even_with_no_cash() -> void:
	heist.start_heist()
	heist.get_job().done = true
	me.global_position = Vector3(0, 0.1, 5.5)
	var offer: Dictionary = heist.get_interaction("van", multiplayer.get_unique_id())
	assert_false(offer.get("info_only", false), "the brief asked for the job, not cash")
	heist.request_interact("van")
	assert_eq(heist.state, HeistScript.State.ESCAPED)


func test_job_bag_prompt_and_pop_name_the_job() -> void:
	var bag := _job_bag()
	assert_string_contains(bag.pickup_prompt(), "The marked deposit box")
	assert_false(bag.pickup_prompt().contains("$0"))
