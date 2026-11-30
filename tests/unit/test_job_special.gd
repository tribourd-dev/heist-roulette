extends GutTest
## Special jobs (#227): the key card frisked off the bank's antechamber guard,
## the Star in the jewellers' marked case (cut it, don't smash it), the depot's
## marked crate (heavy loot and the job), and the GPS tracker (an action).

const HeistScript := preload("res://scripts/gameplay/heist.gd")


class FakePlayer extends Node3D:
	func respawn(pos: Vector3, _yaw := 0.0) -> void:
		global_position = pos


var heist
var me: FakePlayer
var id: int


func before_each() -> void:
	heist = HeistScript.new()
	add_child_autofree(heist)
	heist.players_root = Node3D.new()
	add_child_autofree(heist.players_root)
	me = FakePlayer.new()
	id = multiplayer.get_unique_id()
	me.name = str(id)
	heist.players_root.add_child(me)
	me.global_position = Vector3(20, 0, 20)
	heist.reset_state()


func _on(level_id: String, job_id: String) -> Job:
	if heist.level_id != level_id:
		heist.set_level(level_id)
	var job: Job = heist.get_job()
	var jobs: Array[Dictionary] = heist.level.jobs()
	for i in jobs.size():
		if jobs[i].id == job_id:
			job.setup_index(heist.level, i)
	heist._bags = heist.level.bags
	heist._items = heist._bags + heist._tools
	heist.start_heist()
	heist.unmasked_ids = PackedInt32Array()
	for g in heist._guards:
		g.process_mode = Node.PROCESS_MODE_DISABLED
	for c in heist.get_civilians():
		c.process_mode = Node.PROCESS_MODE_DISABLED
	assert_eq(job.current.id, job_id)
	return job


func test_frisking_the_guard_drops_the_key_card() -> void:
	var job := _on("bank", "key_card")
	var guard: Node3D = heist.level.find_child(job.current.guard, true, false)
	me.global_position = guard.global_position + Vector3(0, 0, 1)
	var target: String = "guard:" + guard.name
	assert_ne(heist.get_takedowns().get_takedown(target, id).get("kind", ""), "frisk_guard", "awake: no frisk")
	guard.knock_out(30.0)
	assert_eq(heist.get_takedowns().get_takedown(target, id).get("kind", ""), "frisk_guard", "out cold: frisk him")
	assert_false(job.bag.is_pickable(), "the card is hidden until he's frisked")
	heist.get_takedowns()._frisk_guard(id, target)
	assert_true(job.bag.is_pickable(), "dropped at his feet")
	assert_lt(Vector2(job.bag.global_position.x - guard.global_position.x, job.bag.global_position.z - guard.global_position.z).length(), 1.0)
	assert_true(heist.get_takedowns().get_takedown(target, id).is_empty() or heist.get_takedowns().get_takedown(target, id).kind != "frisk_guard", "once")


func test_cutting_the_star_case_gives_the_star() -> void:
	var job := _on("jewelry", "star")
	var case: Node3D = heist.level.obstacles[job.current.case]
	assert_true(case.marked)
	var bag: Node3D = case.locked_bags[0]
	assert_true(bag.job, "its bag is the job")
	assert_gt(bag.value, 0, "and keeps its value")
	for t in heist.get_tools():
		if t.tool_id == "glass_cutter":
			t.carried_by = id
	case._use(id)
	assert_false(bag.locked)
	bag.carried_by = id
	heist._secure(bag)
	assert_true(job.done)


func test_smashing_the_star_case_loses_the_job() -> void:
	var job := _on("jewelry", "star")
	var case: Node3D = heist.level.obstacles[job.current.case]
	watch_signals(heist)
	case._use(id)  # no glass cutter: smash
	assert_true(job.lost)
	assert_signal_emitted_with_parameters(heist, "heist_event", ["job_lost", {"job": "star"}])
	var found := false
	for line in heist.banner_extras(id):
		if I18n.show(line).contains("The Star cracked"):
			found = true
	assert_true(found)
	var bag: Node3D = case.locked_bags[0]
	bag.carried_by = id
	heist._secure(bag)
	assert_false(job.done, "a cracked Star doesn't count")


func test_marked_crate_is_heavy_loot_and_the_job() -> void:
	var job := _on("depot", "marked_crate")
	var marked := []
	for b in heist.level.bags:
		if b.kind == "crate" and b.job:
			marked.append(b)
	assert_eq(marked.size(), 1)
	var crate: Node3D = marked[0]
	assert_false(crate.light, "heavy")
	assert_gt(crate.value, 0)
	crate.locked = false
	crate.carried_by = id
	var cash_before: int = heist.cash
	heist._secure(crate)
	assert_eq(heist.cash, cash_before + crate.value)
	assert_true(job.done)


func test_gps_tracker_action() -> void:
	var job := _on("depot", "gps_tracker")
	var offer: Dictionary = job.get_interaction("job", id)
	assert_true(offer.is_empty(), "too far away")
	me.global_position = job.current.pos + Vector3(0, 0, 0.5)
	offer = job.get_interaction("job", id)
	assert_eq(offer.get("time", 0.0), Job.ACTION_TIME)
	job.request_interact("job")
	assert_true(job.done)
	assert_true(job.get_interaction("job", id).is_empty(), "done: nothing more to do")


func test_frisked_card_falls_back_to_where_it_dropped() -> void:
	var job := _on("bank", "key_card")
	var guard: Node3D = heist.level.find_child(job.current.guard, true, false)
	guard.knock_out(30.0)
	heist.get_takedowns()._frisk_guard(id, "guard:" + guard.name)
	assert_gt(job.bag.home.y, -1.0, "lost over an edge, it comes back to the drop spot, not under the floor")
	heist.reset_state()
	assert_lt(job.bag.home.y, -10.0, "Play again hides it again")
	assert_true(job.bag.locked)


func test_frisking_the_card_isnt_a_phone() -> void:
	var job := _on("bank", "key_card")
	var guard: Node3D = heist.level.find_child(job.current.guard, true, false)
	guard.knock_out(30.0)
	watch_signals(heist)
	heist.get_takedowns()._frisk_guard(id, "guard:" + guard.name)
	assert_signal_emitted_with_parameters(heist, "heist_event", ["job_frisked", {"by": id, "guard": str(guard.name)}])
	for i in get_signal_emit_count(heist, "heist_event"):
		assert_ne(get_signal_parameters(heist, "heist_event", i)[0], "frisked", "not counted as a phone found")
