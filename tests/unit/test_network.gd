extends GutTest
## Unit tests for the Network autoload: dev-flag parsing and session signals.

## Not the game's 7777, so a running game doesn't clash; tools/test.sh sets
## HR_TEST_PORT per checkout so parallel worktrees don't clash either.
var test_port := PortForTests.get_port()


func after_each() -> void:
	Network.leave_game()


func test_parse_empty() -> void:
	var a := Network.parse_dev_args(PackedStringArray())
	assert_eq(a, {"host": false, "join": "", "bot": false, "log": false, "shot": "", "shot_at": 4.0, "quit_after": 0.0,
		"port": Network.DEFAULT_PORT, "start_at": null, "heist_run": false, "start_heist": false, "restraint_run": false, "saboteur": Network.NOT_FORCED, "net_delay": 0.0, "tools_run": false, "assault_run": false, "job_run": false, "route_run": false, "stealth_run": false, "level": "", "start_heist_in": 0.0, "restart_after": 0.0, "ping_after": 0.0, "challenge": "", "punch_after": 0.0, "limp": 0, "loose": 0, "carry": false, "knock_after": 0.0, "sprint_at": 0.0, "beats_host": false, "profile": "", "steam": false, "join_lobby": 0, "difficulty": "", "night": "", "seed": -1, "telemetry": false, "crash_test": false, "native_crash_test": false, "tutorial": false, "tutorial_run": false, "tutorial_part": 1, "demo": false, "all_levels": false, "perf": 0.0, "perf_after": 0.0, "crouch": false, "scenario": "", "report": "", "debug_overlay": false, "open_mic": false, "voice_test": false, "one_more_thing": false, "statue_run": false, "walk_run": false, "bean_bodies": false, "customize": false, "cart_run": false, "ride_run": false, "lemon": "", "voice_shout": false, "lineup_vote": "", "end_heist_after": 0.0, "setpiece_run": "", "grand_run": 0, "vault_route_run": 0, "manual": -1, "route_vote": -1, "talk_brain": "scripted", "talk_lobby": false, "talk_host": false, "stt_file": "", "talk_voices": false, "orders_host": false, "customize_tab": "", "dev_award": "", "informant_run": false})


func test_parse_bare_join_defaults_to_localhost() -> void:
	assert_eq(Network.parse_dev_args(PackedStringArray(["--join"])).join, "127.0.0.1")


func test_parse_join_with_ip() -> void:
	assert_eq(Network.parse_dev_args(PackedStringArray(["--join=10.0.0.5"])).join, "10.0.0.5")


func test_parse_flags() -> void:
	var a := Network.parse_dev_args(PackedStringArray(["--host", "--bot", "--log", "--shot=x.png", "--quit-after=12.5"]))
	assert_true(a.host)
	assert_true(a.bot)
	assert_true(a.log)
	assert_eq(a.shot, "x.png")
	assert_eq(a.shot_at, 4.0, "screenshot after 4 s by default")
	assert_eq(a.quit_after, 12.5)
	assert_eq(Network.parse_dev_args(PackedStringArray(["--shot-at=9.5"])).shot_at, 9.5)
	assert_eq(Network.parse_dev_args(PackedStringArray(["--shot-at=0"])).shot_at, 0.5, "at least half a second in")


func test_parse_telemetry_flags() -> void:
	var a := Network.parse_dev_args(PackedStringArray(["--telemetry", "--crash-test", "--native-crash-test"]))
	assert_true(a.telemetry)
	assert_true(a.crash_test)
	assert_true(a.native_crash_test)
	assert_true(Network.parse_dev_args(PackedStringArray(["--demo"])).demo)
	assert_true(Network.parse_dev_args(PackedStringArray(["--all-levels"])).all_levels)


func test_parse_port() -> void:
	assert_eq(Network.parse_dev_args(PackedStringArray(["--port=9000"])).port, 9000)


func test_parse_start_at() -> void:
	assert_eq(Network.parse_dev_args(PackedStringArray(["--start-at=3.5,-2"])).start_at, Vector3(3.5, 0.1, -2))
	assert_eq(Network.parse_dev_args(PackedStringArray(["--start-at=3.5,3.7,-2"])).start_at, Vector3(3.5, 3.8, -2), "X,Y,Z: upstairs")
	var faced := Network.parse_dev_args(PackedStringArray(["--start-at=3.5,-3.7,-2,90"]))
	assert_eq(faced.start_at, Vector3(3.5, -3.6, -2), "X,Y,Z,YAW: the place")
	assert_eq(float(faced.start_yaw), 90.0, "X,Y,Z,YAW: the facing")
	assert_false(Network.parse_dev_args(PackedStringArray(["--start-at=3.5,3.7,-2"])).has("start_yaw"), "no yaw: as spawned")
	var up := Network.parse_dev_args(PackedStringArray(["--start-at=3.5,-3.7,-2,90,25"]))
	assert_eq(float(up.start_yaw), 90.0, "X,Y,Z,YAW,PITCH: the facing")
	assert_eq(float(up.start_pitch), 25.0, "X,Y,Z,YAW,PITCH: looking up")
	assert_false(faced.has("start_pitch"), "no pitch: level")


func test_parse_dev_open() -> void:
	var a := Network.parse_dev_args(PackedStringArray(["--dev-open=vault_floor, hs_boards"]))
	assert_eq(a.dev_open, ["vault_floor", "hs_boards"] as Array[String], "the ids, trimmed")
	assert_false(Network.parse_dev_args(PackedStringArray(["--host"])).has("dev_open"), "none unless asked")


func test_parse_heist_run() -> void:
	assert_true(Network.parse_dev_args(PackedStringArray(["--dev-heist-run"])).heist_run)


func test_parse_net_delay() -> void:
	assert_eq(Network.parse_dev_args(PackedStringArray(["--net-delay=150"])).net_delay, 150.0)
	assert_eq(Network.parse_dev_args(PackedStringArray(["--net-delay=-5"])).net_delay, 0.0, "never negative")


func test_parse_restraint_run() -> void:
	assert_true(Network.parse_dev_args(PackedStringArray(["--dev-restraint-run"])).restraint_run)


func test_parse_start_heist() -> void:
	assert_true(Network.parse_dev_args(PackedStringArray(["--start-heist"])).start_heist)


func test_heist_run_implies_start_heist() -> void:
	assert_true(Network.parse_dev_args(PackedStringArray(["--dev-heist-run"])).start_heist)


func test_parse_perf() -> void:
	assert_eq(Network.parse_dev_args(PackedStringArray(["--perf=12"])).perf, 12.0)
	assert_eq(Network.parse_dev_args(PackedStringArray(["--perf=12", "--perf-after=16"])).perf_after, 16.0)
	assert_eq(Network.parse_dev_args(PackedStringArray([])).perf_after, 0.0, "the probe's own warm-up")


func test_parse_tutorial() -> void:
	var a := Network.parse_dev_args(PackedStringArray(["--tutorial"]))
	assert_true(a.tutorial)
	assert_true(a.host)
	a = Network.parse_dev_args(PackedStringArray(["--dev-tutorial-run"]))
	assert_true(a.tutorial_run)
	assert_true(a.tutorial)
	assert_true(a.host, "hosts on its own")


func test_parse_seed() -> void:
	assert_eq(Network.parse_dev_args(PackedStringArray(["--seed=4821"])).seed, 4821)
	assert_eq(Network.parse_dev_args(PackedStringArray(["--seed=-5"])).seed, 0)


func test_parse_night() -> void:
	assert_eq(Network.parse_dev_args(PackedStringArray(["--night=party"])).night, "party")
	assert_eq(Network.parse_dev_args(PackedStringArray(["--night=none"])).night, "none")
	assert_eq(Network.parse_dev_args(PackedStringArray([])).night, "", "not forced: the layout seed picks")


func test_parse_difficulty() -> void:
	assert_eq(Network.parse_dev_args(PackedStringArray(["--difficulty=hard"])).difficulty, "hard")


func test_parse_profile() -> void:
	assert_eq(Network.parse_dev_args(PackedStringArray(["--profile=bob"])).profile, "bob")
	assert_eq(Network.parse_dev_args(PackedStringArray(["--profile=../x"])).profile, ".._x", "no paths")


func test_parse_level() -> void:
	assert_eq(Network.parse_dev_args(PackedStringArray(["--level=jewelry"])).level, "jewelry")


func test_parse_informant_run() -> void:
	var a := Network.parse_dev_args(PackedStringArray(["--dev-informant-run"]))
	assert_true(a.informant_run)
	assert_false(a.start_heist, "the run starts the heist itself, once its bots are in")


func test_parse_stealth_run_implies_start_heist() -> void:
	var a := Network.parse_dev_args(PackedStringArray(["--dev-stealth-run"]))
	assert_true(a.stealth_run)
	assert_true(a.start_heist)
	assert_false(Network.parse_dev_args(PackedStringArray([])).stealth_run)


func test_parse_tutorial_part() -> void:
	var a := Network.parse_dev_args(PackedStringArray(["--tutorial-part=3"]))
	assert_eq(a.tutorial_part, 3)
	assert_true(a.tutorial, "implies the tutorial")
	assert_eq(Network.parse_dev_args(PackedStringArray([])).tutorial_part, 1)


func test_parse_job_run_implies_start_heist() -> void:
	var a := Network.parse_dev_args(PackedStringArray(["--dev-job-run"]))
	assert_true(a.job_run)
	assert_true(a.start_heist)
	assert_false(Network.parse_dev_args(PackedStringArray([])).job_run)


func test_parse_assault_run_implies_start_heist() -> void:
	var a := Network.parse_dev_args(PackedStringArray(["--dev-assault-run"]))
	assert_true(a.assault_run)
	assert_true(a.start_heist)
	assert_false(Network.parse_dev_args(PackedStringArray([])).assault_run)


func test_parse_tools_run_implies_start_heist() -> void:
	var a := Network.parse_dev_args(PackedStringArray(["--dev-tools-run"]))
	assert_true(a.tools_run)
	assert_true(a.start_heist)
func test_parse_crouch() -> void:
	assert_true(Network.parse_dev_args(PackedStringArray(["--crouch"])).crouch)


func test_parse_scenario_and_report() -> void:
	var a := Network.parse_dev_args(PackedStringArray(["--scenario=bank_heist", "--report=.smoke/r.json"]))
	assert_eq(a.scenario, "bank_heist")
	assert_eq(a.report, ".smoke/r.json")
	assert_false(a.host, "a scenario hosts through the menu itself")


func test_parse_debug_overlay() -> void:
	assert_true(Network.parse_dev_args(PackedStringArray(["--debug-overlay"])).debug_overlay)


func test_parse_saboteur_peer() -> void:
	assert_eq(Network.parse_dev_args(PackedStringArray(["--saboteur=1"])).saboteur, 1)


func test_parse_saboteur_none() -> void:
	assert_eq(Network.parse_dev_args(PackedStringArray(["--saboteur=none"])).saboteur, -1)


func test_offline_by_default() -> void:
	assert_false(Network.is_online())


func test_host_and_leave_emit_session_signals() -> void:
	watch_signals(Network)
	assert_eq(Network.host_game(test_port), OK)
	assert_signal_emitted(Network, "session_started")
	assert_true(Network.is_online())
	Network.leave_game()
	assert_signal_emitted(Network, "session_ended")
	assert_false(Network.is_online())


func test_host_on_busy_port_fails_cleanly() -> void:
	# Something else (e.g. a running game) already holds the port.
	var blocker := ENetMultiplayerPeer.new()
	assert_eq(blocker.create_server(test_port, 1), OK)
	watch_signals(Network)
	assert_ne(Network.host_game(test_port), OK, "hosting on a taken port returns an error")
	assert_signal_not_emitted(Network, "session_started")
	assert_false(Network.is_online(), "still offline")
	blocker.close()
	# ENet logs this engine error when the bind fails; it is the expected outcome.
	assert_engine_error('Parameter "host" is null')


func test_parse_route_run_implies_start_heist() -> void:
	var a := Network.parse_dev_args(PackedStringArray(["--dev-route-run"]))
	assert_true(a.route_run)
	assert_true(a.start_heist)
	assert_false(Network.parse_dev_args(PackedStringArray([])).route_run)


func test_parse_setpiece_run_picks_the_grand_bank() -> void:
	var a := Network.parse_dev_args(PackedStringArray(["--dev-setpiece-run=chandelier"]))
	assert_eq(a.setpiece_run, "chandelier")
	assert_true(a.start_heist)
	assert_eq(a.level, "grand_bank")
	assert_eq(Network.parse_dev_args(PackedStringArray([])).setpiece_run, "")


func test_parse_setpiece_run_waits_for_start_heist_in() -> void:
	# K35: the two-instance run starts the heist once the client has joined.
	var a := Network.parse_dev_args(PackedStringArray(["--dev-setpiece-run=all", "--start-heist-in=12"]))
	assert_false(a.start_heist)
	assert_eq(a.start_heist_in, 12.0)
	var b := Network.parse_dev_args(PackedStringArray(["--start-heist-in=12", "--dev-setpiece-run=all"]))
	assert_false(b.start_heist, "whatever the order")


func test_parse_grand_run_crew_and_level() -> void:
	var a := Network.parse_dev_args(PackedStringArray(["--dev-grand-run"]))
	assert_eq(a.grand_run, 3, "a crew of three by default")
	assert_eq(a.level, "grand_bank")
	assert_false(a.start_heist, "the run spawns its bots before it starts the heist")
	assert_eq(Network.parse_dev_args(PackedStringArray(["--dev-grand-run=1"])).grand_run, 1, "solo")
	assert_eq(Network.parse_dev_args(PackedStringArray(["--dev-grand-run=9"])).grand_run, 4, "at most four")
	assert_eq(Network.parse_dev_args(PackedStringArray(["--level=bank", "--dev-grand-run"])).level, "bank", "--level still wins")
	assert_eq(Network.parse_dev_args(PackedStringArray([])).grand_run, 0)
	# High Street's timed crew run (#624): --level after the flag still wins too.
	assert_eq(Network.parse_dev_args(PackedStringArray(["--dev-grand-run", "--level=high_street"])).level, "high_street")
	var hs := Network.parse_dev_args(PackedStringArray(["--level=high_street", "--dev-grand-run", "--dev-vault-route-run=2"]))
	assert_eq([hs.level, hs.grand_run, hs.vault_route_run], ["high_street", 3, 2], "one route of the three")


func test_parse_walk_run() -> void:
	var a := Network.parse_dev_args(PackedStringArray(["--dev-walk-run", "--level=grand_bank"]))
	assert_true(a.walk_run)
	assert_eq(a.level, "grand_bank")
	assert_false(a.start_heist, "it measures the shell in staging")
	assert_false(Network.parse_dev_args(PackedStringArray([])).walk_run)


func test_parse_bean_bodies() -> void:
	assert_true(Network.parse_dev_args(PackedStringArray(["--bean-bodies"])).bean_bodies)
	assert_false(Network.parse_dev_args(PackedStringArray([])).bean_bodies)
	# --toon-kit is a no-op now that the kit is the default (#423).
	assert_false(Network.parse_dev_args(PackedStringArray(["--toon-kit"])).bean_bodies)
	assert_false(Network.parse_dev_args(PackedStringArray(["--toon-kit"])).has("toon_kit"))
	assert_true(Network.parse_dev_args(PackedStringArray(["--customize"])).customize)
	var tabbed: Dictionary = Network.parse_dev_args(PackedStringArray(["--customize=Awards"]))
	assert_true(tabbed.customize, "--customize=TAB opens the Character screen too")
	assert_eq(tabbed.customize_tab, "awards")
	assert_eq(Network.parse_dev_args(PackedStringArray(["--dev-award=jailbird"])).dev_award, "jailbird")


func test_parse_one_more_thing_is_the_bank_on_layout_0_without_a_saboteur() -> void:
	var a := Network.parse_dev_args(PackedStringArray(["--host", "--one-more-thing"]))
	assert_true(a.one_more_thing)
	assert_true(a.start_heist, "playable at once")
	assert_eq(a.level, "bank")
	assert_eq(a.seed, 0)
	assert_eq(a.saboteur, -1, "no saboteur")
	assert_false(a.statue_run)
	# A seed or a saboteur asked for by name wins; the level is always the bank.
	var b := Network.parse_dev_args(PackedStringArray(["--one-more-thing", "--seed=1", "--saboteur=1", "--level=casino"]))
	assert_eq(b.seed, 1)
	assert_eq(b.saboteur, 1)
	assert_eq(b.level, "bank")
	var none := Network.parse_dev_args(PackedStringArray(["--host"]))
	assert_false(none.one_more_thing)
	assert_eq(none.seed, -1)
	assert_eq(none.saboteur, Network.NOT_FORCED)


func test_parse_statue_run_implies_one_more_thing() -> void:
	var a := Network.parse_dev_args(PackedStringArray(["--dev-statue-run"]))
	assert_true(a.statue_run)
	assert_true(a.one_more_thing)
	assert_true(a.start_heist)


func test_parse_dev_ping_after() -> void:
	assert_eq(Network.parse_dev_args(PackedStringArray(["--dev-ping-after=6"])).ping_after, 6.0)
	assert_eq(Network.parse_dev_args(PackedStringArray(["--dev-ping-after=-2"])).ping_after, 0.0)


func test_parse_restart_after() -> void:
	assert_eq(Network.parse_dev_args(PackedStringArray(["--restart-after=12"])).restart_after, 12.0)
	assert_eq(Network.parse_dev_args(PackedStringArray([])).restart_after, 0.0)


func test_parse_voice_flags() -> void:
	var a := Network.parse_dev_args(PackedStringArray(["--open-mic", "--voice-test"]))
	assert_true(a.open_mic)
	assert_true(a.voice_test)
	var b := Network.parse_dev_args(PackedStringArray([]))
	assert_false(b.open_mic)
	assert_false(b.voice_test)


func test_parse_dev_beats_host() -> void:
	assert_true(Network.parse_dev_args(PackedStringArray(["--dev-beats-host"])).beats_host)
	assert_false(Network.parse_dev_args(PackedStringArray([])).beats_host)


func test_parse_dev_punch_after() -> void:
	assert_eq(Network.parse_dev_args(PackedStringArray(["--dev-punch-after=3"])).punch_after, 3.0)
	assert_eq(Network.parse_dev_args(PackedStringArray(["--dev-punch-after=-1"])).punch_after, 0.0)


func test_dev_sprint_at_flag() -> void:
	assert_eq(Network.parse_dev_args(PackedStringArray(["--dev-sprint-at=3"])).sprint_at, 3.0)
	assert_eq(Network.parse_dev_args(PackedStringArray(["--dev-sprint-at=-1"])).sprint_at, 0.0)
	assert_eq(Network.parse_dev_args(PackedStringArray([])).sprint_at, 0.0)


func test_dev_knock_after_flag() -> void:
	assert_eq(Network.parse_dev_args(PackedStringArray(["--dev-knock-after=2.5"])).knock_after, 2.5)
	assert_eq(Network.parse_dev_args(PackedStringArray(["--dev-knock-after=-1"])).knock_after, 0.0)


func test_dev_carry_flag() -> void:
	assert_true(Network.parse_dev_args(PackedStringArray(["--dev-carry"])).carry)
	assert_false(Network.parse_dev_args(PackedStringArray([])).carry)


func test_dev_limp_flag() -> void:
	assert_eq(Network.parse_dev_args(PackedStringArray(["--dev-limp=12"])).limp, 12)
	assert_eq(Network.parse_dev_args(PackedStringArray(["--dev-limp=-3"])).limp, 0)
	assert_eq(Network.parse_dev_args(PackedStringArray([])).limp, 0)


func test_parse_lemon() -> void:
	assert_eq(Network.parse_dev_args(PackedStringArray(["--lemon=drill"])).lemon, "drill")
	assert_eq(Network.parse_dev_args(PackedStringArray(["--lemon=none"])).lemon, "none")
func test_parse_voice_shout() -> void:
	var a := Network.parse_dev_args(PackedStringArray(["--voice-shout"]))
	assert_true(a.voice_shout)
	assert_true(a.voice_test, "a loud test tone")
func test_parse_cart_run() -> void:
	var a := Network.parse_dev_args(PackedStringArray(["--dev-cart-run"]))
	assert_true(a.cart_run)
	assert_false(a.start_heist, "the run starts the heist once the client has joined")


func test_parse_route_vote() -> void:
	assert_eq(Network.parse_dev_args(PackedStringArray(["--dev-route-vote=2"])).route_vote, 2)
	assert_eq(Network.parse_dev_args(PackedStringArray(["--dev-route-vote=9"])).route_vote, 2, "a card, 0-2")
	assert_eq(Network.parse_dev_args(PackedStringArray([])).route_vote, -1, "off by default")


func test_parse_ride_run() -> void:
	var a := Network.parse_dev_args(PackedStringArray(["--dev-ride-run"]))
	assert_true(a.ride_run)
	assert_false(a.start_heist, "the run rides first: the radio starts the heist")
	assert_false(Network.parse_dev_args(PackedStringArray([])).ride_run)


func test_parse_end_heist_after() -> void:
	assert_eq(Network.parse_dev_args(PackedStringArray(["--dev-end-heist-after=8"])).end_heist_after, 8.0)


func test_parse_talk_flags() -> void:
	assert_eq(Network.parse_dev_args(PackedStringArray(["--talk-brain=scripted"])).talk_brain, "scripted")
	var a := Network.parse_dev_args(PackedStringArray(["--dev-talk-host"]))
	assert_true(a.talk_host and a.talk_lobby and a.one_more_thing, "the host's half implies the talk lobby (#383)")
	var o := Network.parse_dev_args(PackedStringArray(["--dev-orders-host"]))
	assert_true(o.orders_host and o.talk_lobby and o.start_heist and not o.talk_host, "spoken orders: the talk lobby, not its script")


func test_parse_talk_dev_flags() -> void:
	var a := Network.parse_dev_args(PackedStringArray(["--dev-stt-file=C:/tmp/a=b.wav", "--dev-talk-voices"]))
	assert_eq(a.stt_file, "C:/tmp/a=b.wav", "everything after the first = is the path")
	assert_true(a.talk_voices)
	var b := Network.parse_dev_args(PackedStringArray([]))
	assert_eq(b.stt_file, "")
	assert_false(b.talk_voices)


func test_dev_loose_flag() -> void:
	assert_eq(Network.parse_dev_args(PackedStringArray(["--dev-loose=6"])).loose, 6)
	assert_eq(Network.parse_dev_args(PackedStringArray(["--dev-loose=-1"])).loose, 0)
	assert_eq(Network.parse_dev_args(PackedStringArray([])).loose, 0)


func test_dev_manual_flag() -> void:
	var a := Network.parse_dev_args(PackedStringArray(["--dev-manual"]))
	assert_eq(a.manual, 2, "two steps done by default")
	assert_true(a.start_heist)
	assert_eq(a.level, "grand_bank")
	assert_eq(Network.parse_dev_args(PackedStringArray(["--dev-manual=5"])).manual, 5)
	assert_eq(Network.parse_dev_args(PackedStringArray(["--level=bank", "--dev-manual"])).level, "bank", "a level given stays")
	assert_eq(Network.parse_dev_args(PackedStringArray([])).manual, -1)


func test_dev_vault_route_run_flag() -> void:
	assert_eq(Network.parse_dev_args(PackedStringArray(["--dev-vault-route-run"])).vault_route_run, -1, "all three routes")
	assert_eq(Network.parse_dev_args(PackedStringArray(["--dev-vault-route-run=2"])).vault_route_run, 2)
	assert_true(Network.parse_dev_args(PackedStringArray(["--dev-vault-route-run=2"])).start_heist)
	assert_eq(Network.parse_dev_args(PackedStringArray([])).vault_route_run, 0)
