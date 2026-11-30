class_name PortForTests
extends RefCounted
## The port networked unit tests host on: HR_TEST_PORT (tools/test.sh sets one
## per checkout, so two worktrees' test runs don't clash), else 17777.


static func get_port() -> int:
	var env := OS.get_environment("HR_TEST_PORT").to_int()
	return env if env > 0 and env < 65536 else 17777
