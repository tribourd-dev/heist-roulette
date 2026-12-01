extends GutTest
## TalkNet's input sanitising (#383): what a player's text looks like before the host uses it.


func test_sanitise_strips_control_and_markup() -> void:
	assert_eq(TalkNet.sanitise("  hello\n\tthere  "), "hello there")
	assert_eq(TalkNet.sanitise("[b]bold[/b] <i>x</i>"), "bbold/b ix/i")


func test_sanitise_caps_length() -> void:
	var long := "a".repeat(500)
	assert_eq(TalkNet.sanitise(long).length(), TalkNet.MAX_TEXT)


func test_sanitise_empty_stays_empty() -> void:
	assert_eq(TalkNet.sanitise(" \n\t "), "")
