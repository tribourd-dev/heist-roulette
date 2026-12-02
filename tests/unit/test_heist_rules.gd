extends GutTest
## Unit tests for heist.gd's rules: the staging phase, starting and ending a heist.
## The level script builds the bank in _ready; that's fine to do in a test.

const HeistScript := preload("res://scripts/gameplay/heist.gd")

var heist


func before_each() -> void:
	heist = HeistScript.new()
	add_child_autofree(heist)
	heist.reset_state()


func test_reset_state_starts_in_staging() -> void:
	assert_eq(heist.state, HeistScript.State.STAGING)
	assert_false(heist.is_active(), "guards/cameras must stay idle in staging")
	assert_true(heist.can_move(), "players can walk around the van in staging")


func test_van_offers_start_only_to_host_in_staging() -> void:
	# The ride (#400): the radio in the moving van drives to the job; its netted back doesn't.
	assert_eq(heist.get_interaction("van_radio", 1).get("prompt"), tr("Drive to the job"))
	assert_true(heist.get_interaction("van_radio", 2).is_empty(), "only the host can start")
	assert_true(heist.get_interaction("van", 1).is_empty(), "the back is netted on the ride")
	assert_true(heist.get_interaction("vault", 1).is_empty(), "no heist actions in staging")
	assert_true(heist.get_interaction("panel", 1).is_empty(), "no heist actions in staging")


func test_a_parked_van_still_starts_from_its_back_in_the_tutorial() -> void:
	heist._swap_level("training")
	assert_eq(heist.get_interaction("van", 1).get("prompt"), "Start heist")
	assert_true(heist.get_interaction("van", 2).is_empty(), "only the host can start")


func test_start_heist_goes_to_casing_and_emits() -> void:
	watch_signals(heist)
	heist.start_heist()
	assert_eq(heist.state, HeistScript.State.CASING)
	assert_true(heist.is_active())
	assert_signal_emitted(heist, "heist_started")


func test_start_heist_only_from_staging() -> void:
	heist.start_heist()
	watch_signals(heist)
	heist.start_heist()
	assert_signal_not_emitted(heist, "heist_started", "a running heist can't be started again")


func test_van_offers_leave_once_heist_is_running() -> void:
	heist.start_heist()
	heist.cash = 2500  # the van needs secured loot before it can leave (#21)
	assert_string_starts_with(heist.get_interaction("van", 2).get("prompt", ""), "Leave in the van")


func test_heist_ended_signal_carries_outcome() -> void:
	heist.start_heist()
	watch_signals(heist)
	heist.raise_alarm("test")
	heist.time_left = 0.0
	heist._physics_process(0.016)  # the police assault starts (#226)
	heist.assault_left = 0.0
	heist._physics_process(0.016)  # and seals the building
	assert_eq(heist.state, HeistScript.State.FAILED)
	assert_signal_emitted(heist, "heist_ended")
	var outcome: Dictionary = get_signal_parameters(heist, "heist_ended")[0]
	assert_eq(outcome.state, HeistScript.State.FAILED)
	assert_true(outcome.has("result_text"))
	assert_true(outcome.has("escaped_ids"))


func test_ended_heist_blocks_movement() -> void:
	heist.start_heist()
	heist._end(HeistScript.State.ESCAPED, "done")
	assert_false(heist.can_move())


func test_restart_returns_to_staging() -> void:
	heist.start_heist()
	heist._end(HeistScript.State.FAILED, "busted")
	heist.restart_heist()
	assert_eq(heist.state, HeistScript.State.STAGING)
