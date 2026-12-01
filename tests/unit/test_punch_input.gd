extends GutTest
## The punch on the player's side (#332): who may punch (masked, free, empty
## hands, no weapon: LMB stays a weapon's fire), a stagger walks, the punch
## press leaves hold-to-toggle latches alone, and the "{fire} punch" hint.

const PlayerScript := preload("res://scripts/gameplay/player.gd")


func test_can_punch_rules() -> void:
	assert_true(PlayerScript.can_punch(true, false, true, true), "masked, free, empty hands")
	assert_false(PlayerScript.can_punch(false, false, true, true), "hands full")
	assert_false(PlayerScript.can_punch(true, true, true, true), "a weapon in hand: LMB fires it")
	assert_false(PlayerScript.can_punch(true, false, false, true), "caught, tied, held or punched")
	assert_false(PlayerScript.can_punch(true, false, true, false), "unmasked: mask up first")


func test_staggered_walks_only() -> void:
	assert_eq(PlayerScript.punch_speed_cap(true, PlayerScript.SPRINT_SPEED), PlayerScript.WALK_SPEED * 0.5)
	assert_eq(PlayerScript.punch_speed_cap(false, PlayerScript.SPRINT_SPEED), PlayerScript.SPRINT_SPEED)


func test_punch_press_leaves_toggle_latches() -> void:
	var p: Node3D = load("res://scenes/player.tscn").instantiate()
	p.name = str(multiplayer.get_unique_id())
	add_child_autofree(p)
	await wait_process_frames(1)
	p._latched["interact"] = true
	p._latched["take"] = true
	p._try_punch(true)
	assert_true(p._latched.get("interact", false), "E stays latched")
	assert_true(p._latched.get("take", false), "T stays latched")


func test_punch_hint_rules() -> void:
	assert_true("fire" in HudDeclutter.hints({"punchable": true}, {}), "something punchable in reach")
	assert_false("fire" in HudDeclutter.hints({"punchable": false}, {}))
	assert_false("fire" in HudDeclutter.hints({"punchable": true}, {"fire": true}), "dropped once used")
	assert_string_contains(HudDeclutter.hint_text(["fire"] as Array[String]), "punch")
