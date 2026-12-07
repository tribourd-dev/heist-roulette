extends GutTest
## The tutorial (#152): the step lists, the step machine, and the bots' plumbing.
## Spec: docs/superpowers/specs/2026-11-29-tutorial-heist-design.md

const HeistScript := preload("res://scripts/gameplay/heist.gd")

## A stand-in player body: set_level() respawns everyone at the van.
class FakePlayer extends Node3D:
	func respawn(pos: Vector3, _yaw := 0.0) -> void:
		global_position = pos


var heist
var tut: Tutorial
var me: Node3D


func before_each() -> void:
	heist = HeistScript.new()
	add_child_autofree(heist)
	heist.players_root = Node3D.new()
	add_child_autofree(heist.players_root)
	me = FakePlayer.new()
	me.name = str(multiplayer.get_unique_id())
	heist.players_root.add_child(me)
	heist.reset_state()
	tut = Tutorial.new()
	tut.heist = heist
	add_child_autofree(tut)


func _id() -> int:
	return me.name.to_int()


func _goto(id: String) -> void:
	tut._enter(tut._index_of(id))


func test_every_step_has_a_prompt_and_a_way_to_finish() -> void:
	for list in [Tutorial.PART1, Tutorial.PART2]:
		for s in list:
			assert_ne(s.prompt, "", s.id)
			var d: String = s.done
			assert_true(d.begins_with("event:") or d.begins_with("check:") or d.begins_with("wait:") or d in ["started", "ended"], s.id)
	assert_eq(Tutorial.PART1.size(), 14)
	assert_eq(Tutorial.PART2.size(), 8)


## #831: every {key} a step names is a real input action (or one of the
## glyphs' extras), so a renamed or removed control shows up here.
func test_every_key_in_the_steps_is_a_real_control() -> void:
	var re := RegEx.create_from_string("[{]([a-z_]+)[}]")
	for list in [Tutorial.PART1, Tutorial.PART2, Tutorial.PART3, Tutorial.PART4]:
		for s in list:
			for key in ["prompt", "hint"]:
				for m in re.search_all(str(s.get(key, ""))):
					var action := m.get_string(1)
					assert_true(InputMap.has_action(action) or Glyphs.EXTRA.has(action), "%s: {%s}" % [s.id, action])
				for pad in [false, true]:
					assert_false("?" in Glyphs.fill_with(str(s.get(key, "")).replace("?", ""), pad), "%s %s: a key with no name (pad=%s)" % [s.id, key, pad])


func test_starts_part_one_in_the_warehouse_with_bots() -> void:
	assert_eq(heist.level_id, "training")
	assert_eq(heist.layout_seed, 0, "the warehouse as drawn")
	assert_eq(tut.part, 1)
	assert_eq(tut.current().id, "start")
	assert_eq(Network.bot_ids.size(), 3)
	assert_eq(Network.display_name(Tutorial.ROOK), "Rook")


func test_advances_on_a_players_event_not_a_bots() -> void:
	_goto("lockpicks")
	tut._on_event("door_picked", {"by": Tutorial.ROOK})
	assert_eq(tut.current().id, "lockpicks", "the bots don't do your steps")
	tut._on_event("door_picked", {"by": _id()})
	assert_eq(tut.current().id, "camera")


func test_steps_where_the_bot_helps_count_its_event() -> void:
	_goto("tie")
	tut._on_event("hostage_tied", {"by": Tutorial.MOUSE, "civilian": "Mannequin"})
	assert_eq(tut.current().id, "body")


func test_hint_then_skip() -> void:
	_goto("vault")
	tut._process(Tutorial.HINT_AFTER + 0.1)
	assert_ne(tut.hint_text, "")
	assert_false(tut.can_skip)
	tut._process(Tutorial.SKIP_AFTER)
	assert_true(tut.can_skip)
	tut.skip_step()
	assert_eq(tut.current().id, "bag")


func test_starting_the_heist_starts_casing() -> void:
	me.global_position = Vector3(0, 0.1, 5.5)
	heist.start_heist()
	assert_eq(tut.current().id, "case")


func test_early_end_goes_to_the_reveal() -> void:
	_goto("bag")
	tut._on_event("ended", {"state": 3})
	assert_eq(tut.current().id, "reveal_1", "never stuck")


func test_early_alarm_in_part_one_is_called_off() -> void:
	_goto("vault")
	heist.start_heist()
	heist.raise_alarm("A guard spotted the crew!")
	tut._on_event("alarm_raised", {"by": _id()})
	assert_eq(tut.current().id, "vault", "still on the same step")
	assert_string_starts_with(tut.prompt_text, "Spotted!")


func test_part_two_saboteur_solo_is_you() -> void:
	assert_eq(tut._part2_saboteur(Tutorial.ROOK), multiplayer.get_unique_id())


func test_bots_act_through_the_hosts_requests() -> void:
	assert_true(Network.is_bot(Tutorial.ACE))
	var seen := []
	Network.act_as_bot(Tutorial.ACE, func() -> void: seen.append(heist._sender()))
	assert_eq(seen, [Tutorial.ACE])
	assert_eq(heist._sender(), multiplayer.get_unique_id(), "and only while acting")


func test_bots_are_cleaned_up() -> void:
	tut.free()
	assert_true(Network.bot_ids.is_empty())
	assert_false(Network.bot_names.has(Tutorial.ROOK))
