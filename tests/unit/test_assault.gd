extends GutTest
## The police assault (#226): at zero on the police timer a real heist goes
## into overtime instead of failing; the assault clock seals it; the van can
## leave empty; hostages and the negotiator add no time.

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
	heist.start_heist()
	heist.unmasked_ids = PackedInt32Array()
	for g in heist._guards:
		g.process_mode = Node.PROCESS_MODE_DISABLED
	for c in heist.get_civilians():
		c.process_mode = Node.PROCESS_MODE_DISABLED


func _to_assault() -> void:
	heist.raise_alarm("test")
	heist.time_left = 0.05
	heist._physics_process(0.1)


func test_timer_zero_starts_the_assault() -> void:
	watch_signals(heist)
	_to_assault()
	assert_eq(heist.state, HeistScript.State.ASSAULT)
	assert_true(heist.is_alarm(), "everything that reacts to the alarm keeps doing so")
	assert_true(heist.is_assault())
	assert_true(heist.is_active())
	assert_eq(heist.assault_left, 60.0, "normal tier")
	assert_signal_emitted_with_parameters(heist, "heist_event", ["assault_started", {}])


func test_no_assault_in_training() -> void:
	heist.level_id = "training"
	_to_assault()
	assert_eq(heist.state, HeistScript.State.FAILED, "training fails at zero, as before")


func test_assault_clock_seals_the_building() -> void:
	_to_assault()
	watch_signals(heist)
	var t := 0.0
	while t < 61.0 and heist.state == HeistScript.State.ASSAULT:
		heist._physics_process(0.5)
		t += 0.5
	assert_eq(heist.state, HeistScript.State.FAILED)
	assert_string_contains(I18n.show(heist.result_text), "SWAT sealed the building")
	assert_signal_emitted_with_parameters(heist, "heist_event", ["assault_sealed", {}])


func test_tier_values() -> void:
	assert_eq(Difficulty.value("easy", "assault"), 75.0)
	assert_eq(Difficulty.value("normal", "assault"), 60.0)
	assert_eq(Difficulty.value("hard", "assault"), 45.0)
	assert_eq(Difficulty.value("easy", "officers"), 2)
	assert_eq(Difficulty.value("normal", "officers"), 2)
	assert_eq(Difficulty.value("hard", "officers"), 3)


func test_van_can_leave_empty_during_assault() -> void:
	_to_assault()
	assert_eq(heist.cash, 0)
	me.global_position = Vector3(0, 0.1, 5.5)  # in the green zone, at the van
	var offer: Dictionary = heist.get_interaction("van", multiplayer.get_unique_id())
	assert_false(offer.get("info_only", false), "no 'secure some loot first' in overtime")
	heist.request_interact("van")
	assert_eq(heist.state, HeistScript.State.ESCAPED)


func test_van_still_needs_loot_before_the_assault() -> void:
	heist.raise_alarm("test")
	var offer: Dictionary = heist.get_interaction("van", multiplayer.get_unique_id())
	assert_true(offer.get("info_only", false), "the saboteur still can't end it in the first second")


func test_negotiator_and_hostages_add_no_time_in_assault() -> void:
	_to_assault()
	var civ: Civilian = heist.get_civilians()[0]
	civ.cstate = Civilian.CState.TIED
	civ.global_position = Vector3(0, 0, 3)  # outside: the negotiator would release them
	var left: float = heist.assault_left
	heist.get_negotiation()._physics_process(0.1)
	heist.get_hostages()._physics_process(0.1)
	assert_eq(heist.time_left, 0.0, "no police time bought back")
	assert_eq(heist.assault_left, left, "and none added to the assault")
	assert_eq(heist.get_negotiation().released, 0)


func test_cuffed_in_zone_doesnt_escape_during_assault() -> void:
	_to_assault()
	me.global_position = Vector3(0, 0.1, 5.5)
	heist.cuff(multiplayer.get_unique_id())
	heist._escape()
	assert_false(multiplayer.get_unique_id() in heist.escaped_ids)


func test_saboteur_cuffed_crew_escapes_wins() -> void:
	var winner: String = HeistScript.decide_winner({"state": HeistScript.State.ESCAPED, "saboteur": 2, "escaped_ids": [1]})
	assert_eq(winner, "crew", "the crew got out; the saboteur in cuffs changes nothing")


func test_negotiator_banner_is_quiet_in_assault() -> void:
	_to_assault()
	heist.get_civilians()[0].cstate = Civilian.CState.TIED
	assert_eq(heist.get_negotiation().banner_lines().size(), 0, "no time to buy once they're in")
