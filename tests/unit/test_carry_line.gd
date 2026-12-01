extends GutTest
## The HUD's carry line (#342): "{throw} throw" only for what can be thrown;
## the Founder's Statue and a Blue Ember drum say "drop" only.

const HeistScript := preload("res://scripts/gameplay/heist.gd")


func test_what_can_be_thrown() -> void:
	var bag := Node3D.new()
	autofree(bag)
	assert_true(HeistScript.throwable(bag), "a loot bag")
	var statue := FounderStatue.new()
	autofree(statue)
	assert_false(HeistScript.throwable(statue), "the statue")
	assert_false(HeistScript.throwable(null))


func test_the_line_names_throw_only_when_it_works() -> void:
	assert_string_contains(CarryLine.text(2500, true), "throw")
	var statue_line := CarryLine.text(6000, false)
	assert_false(statue_line.contains("throw"), statue_line)
	assert_string_contains(statue_line, "drop")
	assert_string_contains(statue_line, "6,000")


func test_game_uses_it() -> void:
	assert_string_contains(FileAccess.get_file_as_string("res://scripts/gameplay/game.gd"), "CarryLine.text(")


func test_a_drum_and_a_tool() -> void:
	var drum := Node3D.new()
	drum.set_meta("x", 1)
	autofree(drum)
	assert_false(HeistScript.throwable({"kind": "drum"}), "a Blue Ember drum")
	assert_true(HeistScript.throwable(drum), "a tool or anything else")


func test_game_passes_throwable_to_the_hints() -> void:
	assert_string_contains(FileAccess.get_file_as_string("res://scripts/gameplay/game.gd"), "\"throwable\": HeistScript.throwable(held)")
