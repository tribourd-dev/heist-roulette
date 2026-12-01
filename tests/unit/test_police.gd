extends GutTest
## Officers and waves (#226): waves on schedule from the level's entries;
## officers are police-mode guards that grab on contact (then cuff), chase only who they
## can see (smoke and walls shake them off), take the taser and warning shot
## but not hold-ups or takedowns (unless busy cuffing someone, GuardCatch);
## restarts clear them and late joiners get them.

const HeistScript := preload("res://scripts/gameplay/heist.gd")


class FakePlayer extends Node3D:
	func respawn(pos: Vector3, _yaw := 0.0) -> void:
		global_position = pos


var heist
var me: FakePlayer
var police: Police


func before_each() -> void:
	heist = HeistScript.new()
	add_child_autofree(heist)
	heist.players_root = Node3D.new()
	add_child_autofree(heist.players_root)
	me = FakePlayer.new()
	me.name = str(multiplayer.get_unique_id())
	heist.players_root.add_child(me)
	me.global_position = Vector3(-14, 0, -20)  # the security office: out of the way
	heist.reset_state()
	heist.start_heist()
	heist.crew_size = 4  # the base tuning: a full crew (CrewScale, #377)
	heist.unmasked_ids = PackedInt32Array()
	for g in heist._guards:
		g.process_mode = Node.PROCESS_MODE_DISABLED
		g.global_position = Vector3(-14, 0, -21)
	for c in heist.get_civilians():
		c.process_mode = Node.PROCESS_MODE_DISABLED
	police = heist.get_police()
	await wait_physics_frames(2)


func _to_assault() -> void:
	heist.raise_alarm("test")
	heist.time_left = 0.05
	heist._physics_process(0.1)
	police._physics_process(0.016)


func test_wave_schedule() -> void:
	assert_eq(Police.wave_times(60.0, 20.0), [0.0, 20.0, 40.0] as Array[float])
	assert_eq(Police.wave_times(45.0, 20.0), [0.0, 20.0, 40.0] as Array[float])
	assert_eq(Police.wave_times(75.0, 20.0), [0.0, 20.0, 40.0, 60.0] as Array[float])


func test_first_wave_arrives_at_once() -> void:
	watch_signals(heist)
	_to_assault()
	assert_eq(police.officers.size(), 2, "normal: 2 officers per wave")
	var entries: Array[Vector3] = heist.level.police_entries()
	var near := []
	for o: Node3D in police.officers:
		assert_true(o.police)
		assert_true(o.alerted)
		for i in entries.size():
			if Vector2(o.global_position.x - entries[i].x, o.global_position.z - entries[i].z).length() < 1.5:
				near.append(i)
	assert_eq(near.size(), 2)
	assert_ne(near[0], near[1], "from two different entries")
	assert_signal_emitted(heist, "heist_event")


func test_next_wave_after_the_interval() -> void:
	_to_assault()
	police._physics_process(Police.WAVE_INTERVAL + 0.1)
	assert_eq(police.officers.size(), 4)


func test_officers_spawn_alerted_and_grab_then_cuff_on_contact() -> void:
	_to_assault()
	var o: Node3D = police.officers[0]
	me.global_position = o.global_position + Vector3(0, 0, 0.5)
	o._physics_process(0.1)
	var id := multiplayer.get_unique_id()
	assert_true(heist.is_nabbed(id), "contact: grabbed (GuardCatch)")
	assert_false(heist.is_cuffed(id), "not cuffed on the spot")
	heist.get_guard_catch().step(GuardCatch.POLICE_CUFF_TIME + 0.05)
	assert_true(heist.is_cuffed(id), "the cuffs close")


func test_officers_only_chase_who_they_see() -> void:
	_to_assault()
	var o: Node3D = police.officers[0]
	o.global_position = Vector3(14, 0, -21)  # the bank's fire exit, NE corner strip
	me.global_position = Vector3(8, 0, -18)  # inside the vault: walls between
	o._physics_process(0.1)
	assert_null(o._last_seen, "can't see you through the vault walls")
	me.global_position = Vector3(14, 0, -16)  # straight down the strip, in view
	o._physics_process(0.1)
	assert_not_null(o._last_seen, "spotted")
	var seen_at := me.global_position
	me.global_position = Vector3(8, 0, -18)  # ducked back behind the wall
	o._physics_process(0.1)
	assert_almost_eq((o._hunt_point as Vector3).distance_to(seen_at), 0.0, 0.6, "goes where it last saw you, not straight to you")


func test_smoke_shakes_them_off() -> void:
	_to_assault()
	var o: Node3D = police.officers[0]
	o.global_position = Vector3(14, 0, -21)
	me.global_position = Vector3(14, 0, -16)
	assert_true(o._can_track(me), "in view")
	heist.effects = [{"kind": "smoke", "pos": Vector3(14, 0, -18.5), "radius": 2.0, "id": 1}]
	assert_false(o._can_track(me), "smoke between")


func test_taser_and_warning_shot_work_hold_up_and_takedown_dont() -> void:
	_to_assault()
	var o: Node3D = police.officers[0]
	var at: Vector3 = o.global_position
	me.global_position = at + Vector3(0, 0, 3)
	o.knock_out(10.0)
	o._physics_process(0.1)
	assert_true(o.is_out())
	assert_almost_eq(o.global_position.distance_to(at), 0.0, 0.01, "tased: stays down")
	o.down_left = 0.0
	o.take_cover(4.0)
	o._physics_process(0.1)
	assert_almost_eq(o.global_position.distance_to(at), 0.0, 0.01, "warning shot: ducks")
	assert_false(heist.get_weapons()._can_hold_up(o), "no hold-ups in the assault")
	assert_false(heist.get_takedowns()._can_be_taken_down(o), "no takedowns in the assault")


func test_restart_removes_officers() -> void:
	_to_assault()
	var o: Node3D = police.officers[0]
	heist.reset_state()
	assert_eq(police.officers.size(), 0)
	assert_true(o.is_queued_for_deletion())
	assert_eq(heist.assault_left, 0.0)


func test_late_joiner_gets_existing_officers() -> void:
	_to_assault()
	var list: Array = police.replay_list()
	assert_eq(list.size(), 2)
	assert_eq(list[0][0], str(police.officers[0].name))
	assert_true(list[0][1] is Vector3)


func test_get_guards_includes_officers() -> void:
	_to_assault()
	for o: Node3D in police.officers:
		assert_true(o in heist.get_guards())


# --- Final review fixes ---

func test_weapons_and_takedowns_reach_officers() -> void:
	_to_assault()
	var o: Node3D = police.officers[0]
	assert_true(o in heist.get_weapons()._people(), "the taser can aim at an officer")
	assert_eq(heist.get_weapons()._npc("guard:" + o.name), o)
	assert_eq(heist.get_takedowns()._npc("guard:" + o.name), o)
	me.global_position = o.global_position + Vector3(0, 0, 3)
	heist.get_weapons()._warning_shot(multiplayer.get_unique_id())
	assert_gt(o.cover_left, 0.0, "a warning shot makes officers duck")


func test_reset_clears_officers_and_closes_breaches() -> void:
	_to_assault()
	police.reset()
	assert_eq(police.officers.size(), 0)
	for b in heist.level.find_children("Breach*", "StaticBody3D", true, false):
		assert_eq(b.collision_layer, 1, "the breach is shut again for the next heist")
		assert_true(b.visible)


func test_clients_tidy_officers_back_at_staging() -> void:
	_to_assault()
	police._tidy(HeistScript.State.STAGING)
	assert_eq(police.officers.size(), 0, "a client that missed the reset still clears them")


func test_get_guards_skips_freed_officers() -> void:
	_to_assault()
	var o: Node3D = police.officers[0]
	o.free()
	for g in heist.get_guards():
		assert_true(is_instance_valid(g))


func test_officer_sync_waits_for_each_peer() -> void:
	_to_assault()
	var sync: MultiplayerSynchronizer = police.officers[0].get_node("Sync")
	assert_false(sync.public_visibility, "only to peers that have built this level")


func test_idle_officers_sweep_instead_of_camping_the_van() -> void:
	_to_assault()
	var o: Node3D = police.officers[0]
	var van: Vector3 = HeistScript.VAN_ZONE.get_center()
	var t: Vector3 = o._idle_target()
	assert_gte(Vector2(t.x - van.x, t.z - van.z).length(), 8.0, "nobody seen: not at the van")
	police.note_sighting(Vector3(5, 0, -12))
	assert_almost_eq(o._idle_target().distance_to(Vector3(5, 0, -12)), 0.0, 0.01, "goes where someone was last seen")
