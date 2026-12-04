extends GutTest
## The Informant's win rules (#516, docs/superpowers/specs/2026-12-03-informant-design.md
## "Win and lose"): every row of the table, pure and through the real van; the
## informant tied and left behind; the informant held at the moment the van leaves.
## The real bank with stand-in Roles and Restraints, like test_saboteur_win_plan.

const HeistScript := preload("res://scripts/gameplay/heist.gd")
const S := HeistScript.State
const HOST := 1  # the test runner is the host (offline peer)
const A := 101
const B := 202
const IN_ZONE := Vector3(0, 0.1, 5.5)
const AT_HOOD := Vector3(0, 0.1, 16.3)  # in front of the dispatch van's bumper (#395)


class FakeRoles extends Node:
	var saboteur := -1

	func _ready() -> void:
		add_to_group("roles")

	func saboteur_id() -> int:
		return saboteur


class FakePlayer extends Node3D:
	func respawn(pos: Vector3, _yaw := 0.0) -> void:
		global_position = pos


class FakeRestraints extends Node:
	var held: Array[int] = []
	var tied: Array[int] = []

	func _ready() -> void:
		add_to_group("restraints")

	func clear_all() -> void:
		pass

	func is_held(id: int) -> bool:
		return id in held

	func is_tied(id: int) -> bool:
		return id in tied


var heist
var roles: FakeRoles
var restraints: FakeRestraints
var players: Node3D


func before_each() -> void:
	roles = FakeRoles.new()
	add_child_autofree(roles)
	restraints = FakeRestraints.new()
	add_child_autofree(restraints)
	heist = HeistScript.new()
	add_child_autofree(heist)
	players = Node3D.new()
	add_child_autofree(players)
	heist.players_root = players
	for id in [HOST, A, B]:
		var p := FakePlayer.new()
		p.name = str(id)
		players.add_child(p)
		p.position = Vector3(0, 0.1, 30)  # far from everything
	heist.reset_state()
	heist.start_heist()
	for g in heist._guards:
		g.process_mode = Node.PROCESS_MODE_DISABLED
	for c in heist.get_civilians():
		c.process_mode = Node.PROCESS_MODE_DISABLED


func _p(id: int) -> Node3D:
	return players.get_node(str(id))


func _to_assault() -> void:
	heist.raise_alarm("test")
	heist.time_left = 0.05
	heist._physics_process(0.1)
	assert_eq(heist.state, S.ASSAULT)


## The informant (whoever the saboteur is) has called their contact (#515).
func _call() -> void:
	heist.get_informant()._called = true


func _ended() -> Dictionary:
	return get_signal_parameters(heist, "heist_ended")[0]


func _w(state: int, escaped: Array, haul: bool, sting: bool, aboard = null) -> String:
	var s := {"state": state, "saboteur": B, "escaped_ids": escaped, "haul_ok": haul, "sting_in_place": sting}
	if aboard != null:
		s.informant_aboard = aboard
	return HeistScript.decide_winner(s)


func _sting_in_place() -> void:
	_call()
	heist.get_sting().start()
	heist.get_sting().tick(Sting.STING_SETUP)
	assert_true(heist.get_sting().in_place())


func _board(ids: Array) -> void:
	var i := 0
	for id in ids:
		_p(id).global_position = IN_ZONE + Vector3(i - 1.0, 0, 0)
		i += 1


# --- The table (pure) ----------------------------------------------------------------------

func test_sting_in_place_and_informant_aboard_is_the_saboteurs_win() -> void:
	assert_eq(_w(S.ESCAPED, [HOST, A, B], true, true), "saboteur", "haul...")
	assert_eq(_w(S.ESCAPED, [HOST, A, B], false, true), "saboteur", "...or no haul")
	assert_eq(_w(S.ESCAPED, [B], false, true), "saboteur", "alone in the van")


func test_crew_wins_with_the_haul_and_no_sting() -> void:
	assert_eq(_w(S.ESCAPED, [HOST, A, B], true, false), "crew", "never called / not set up yet")
	assert_eq(_w(S.ESCAPED, [HOST, A], true, true), "crew", "the informant left behind beats the sting")
	assert_eq(_w(S.ESCAPED, [HOST, A, B], true, true, false), "crew", "aboard but not free (held)")


func test_short_getaway_is_nobodys_win() -> void:
	assert_eq(_w(S.ESCAPED, [HOST, A, B], false, false), "none")
	assert_eq(_w(S.ESCAPED, [HOST, A], false, true), "none", "short, informant left behind")


func test_the_bank_wins_and_the_saboteur_doesnt() -> void:
	assert_eq(_w(S.FAILED, [], true, true), "none", "SWAT or everyone tied: the bank, sting or not")
	assert_eq(_w(S.FAILED, [], false, false), "none")


func test_no_saboteur_is_as_before() -> void:
	assert_eq(HeistScript.decide_winner({"state": S.ESCAPED, "saboteur": -1, "escaped_ids": [HOST],
		"sting_in_place": true}), "none")


func test_the_saboteur_gets_loss_pay_when_nobody_wins() -> void:
	var r := Progression.payout(B, {"saboteur": B, "winner": "none", "state": S.FAILED})
	assert_false(r.won)
	assert_eq(r.lines[0][0], "Saboteur loss")
	assert_true(Progression.payout(B, {"saboteur": B, "winner": "saboteur"}).won)


# --- Through the van ------------------------------------------------------------------------

func test_the_sting_lands_when_the_informant_rides_along() -> void:
	roles.saboteur = B
	_sting_in_place()
	heist.cash = heist.score_line()
	_board([HOST, A, B])
	watch_signals(heist)
	heist.request_interact("van")
	assert_eq(heist.state, S.ESCAPED)
	assert_eq(_ended().winner, "saboteur", "pulled over three blocks from the bank")


func test_no_sting_yet_the_crew_wins() -> void:
	roles.saboteur = B
	_call()
	heist.get_sting().start()
	heist.get_sting().tick(Sting.STING_SETUP - 1.0)
	heist.cash = heist.score_line()
	_board([HOST, A, B])
	watch_signals(heist)
	heist.request_interact("van")
	assert_eq(_ended().winner, "crew", "they drove off a second early")


func test_informant_tied_and_left_behind_the_crew_wins() -> void:
	roles.saboteur = B
	_sting_in_place()
	heist.cash = heist.score_line()
	restraints.tied = [B]
	_board([HOST, A])
	watch_signals(heist)
	heist.request_interact("van")
	assert_eq(heist.state, S.ESCAPED)
	assert_false(B in heist.escaped_ids)
	assert_eq(_ended().winner, "crew", "the right person tied up")


func test_the_wrong_person_tied_the_sting_lands() -> void:
	roles.saboteur = B
	_sting_in_place()
	heist.cash = heist.score_line()
	restraints.tied = [A]
	_board([HOST, B])
	watch_signals(heist)
	heist.request_interact("van")
	assert_eq(_ended().winner, "saboteur")


func test_informant_held_when_the_van_leaves_the_crew_wins() -> void:
	roles.saboteur = B
	_sting_in_place()
	heist.cash = heist.score_line()
	restraints.held = [B]
	_board([HOST, A, B])
	watch_signals(heist)
	heist.request_interact("van")
	assert_eq(heist.state, S.ESCAPED)
	assert_eq(_ended().winner, "crew", "held down in the van: not aboard and free")


func test_the_informant_alone_in_the_van_with_the_sting_in_place_wins() -> void:
	roles.saboteur = B
	_sting_in_place()
	restraints.tied = [HOST]  # one of the crew down, the other still free inside
	_p(A).global_position = Vector3(0, 0.1, 30)
	heist.get_job().done = true
	_board([B])
	watch_signals(heist)
	heist._escape()
	assert_eq(heist.escaped_ids, PackedInt32Array([B]))
	assert_eq(_ended().winner, "saboteur", "pulled over with only the informant aboard (#516 review)")


func test_the_informant_alone_with_no_sting_is_nobodys_win() -> void:
	roles.saboteur = B
	_board([B])
	watch_signals(heist)
	heist._escape()
	assert_eq(heist.state, S.ESCAPED, "like any lone escape: the state names nobody (#519 review)")
	assert_eq(_ended().winner, "none")
	assert_false("without the crew" in I18n.show(heist.result_text), "no line of its own for the informant")


func test_only_the_saboteur_can_stall_even_by_a_direct_call() -> void:
	roles.saboteur = B
	_call()
	heist.get_levers().stall(A)
	assert_false(heist.get_levers().stalled(), "the host re-checks the role")
	heist.get_levers().stall(B)
	assert_true(heist.get_levers().stalled())


func test_short_with_no_sting_wins_nobody() -> void:
	roles.saboteur = B
	_to_assault()
	_board([HOST, A, B])
	watch_signals(heist)
	heist.request_interact("van")
	assert_eq(_ended().winner, "none")


func test_play_again_takes_the_sting_down() -> void:
	roles.saboteur = B
	_sting_in_place()
	heist.reset_state()
	assert_false(heist.get_sting().in_place())
	assert_false(heist.get_informant().called())


# --- The ending's line (#517) ------------------------------------------------------------

func test_the_endings_line() -> void:
	assert_eq(I18n.show(Sting.result_line("saboteur", false, B, true, true)), "Pulled over three blocks from the bank: the informant wins.")
	assert_eq(I18n.show(Sting.result_line("crew", false, B, true, false)), "The informant was left behind: the crew wins.")
	assert_eq(Sting.result_line("crew", false, B, false, true), "", "an ordinary crew win")
	assert_eq(I18n.show(Sting.result_line("none", true, B, false, false)), "The bank wins.")
	assert_eq(Sting.result_line("none", false, B, false, true), "", "a short getaway says so already")
	assert_eq(Sting.result_line("none", true, -1, false, false), "", "no saboteur: as before")


## The ending names a winner: it travels with the reveal, after the Lineup,
## never in the synced result text the voters can read (#517 review).
func test_the_ending_waits_for_the_reveal() -> void:
	roles.saboteur = B
	_sting_in_place()
	heist.cash = heist.score_line()
	_board([HOST, A, B])
	watch_signals(heist)
	heist.request_interact("van")
	assert_false(I18n.show(heist.result_text).contains("informant"), "not in the synced result")
	assert_string_contains(I18n.show(_ended().ending), "Pulled over three blocks")
	var reveal := {"saboteur": B, "objectives": {}, "winner": "saboteur", "ending": _ended().ending}
	var lines := ResultsScreen.format_reveal(reveal, [{"id": B, "name": "Bea", "status": I18n.pack("escaped")}])
	assert_true(Array(lines).any(func(l: String) -> bool: return l.contains("Pulled over")), "the reveal says it")


func test_the_endings_edge_cases() -> void:
	assert_eq(I18n.show(Sting.result_line("none", true, B, true, false)), "The bank wins.", "SWAT with the sting set")
	assert_eq(I18n.show(Sting.result_line("crew", false, B, true, false, true)), "The informant was held down in the van: the crew wins.")
	assert_eq(Sting.result_line("none", false, B, true, false), "", "short, the informant left behind: the result says short")


func test_walking_out_has_no_ending() -> void:
	roles.saboteur = B
	watch_signals(heist)
	heist._end(S.FAILED, I18n.pack("The crew walked out."), true)
	assert_eq(_ended().ending, "")


func test_the_informant_is_told_the_sting_is_in_place() -> void:
	roles.saboteur = HOST
	var inf: Informant = heist.get_informant()
	inf.deal(HOST, RandomNumberGenerator.new())
	heist.get_sting().start()
	heist.get_sting().tick(Sting.STING_SETUP - 1.0)
	assert_false(inf.my_sting)
	heist.get_sting().tick(1.0)
	assert_true(inf.my_sting, "their corner says so")


func test_informant_punched_out_in_the_van_the_crew_wins() -> void:
	roles.saboteur = B
	_sting_in_place()
	heist.cash = heist.score_line()
	heist._punches.knocked_out[B] = 10.0  # punched out and carried aboard (#519 review)
	_board([HOST, A, B])
	watch_signals(heist)
	heist.request_interact("van")
	assert_eq(heist.state, S.ESCAPED)
	assert_eq(_ended().winner, "crew", "a limp body carried aboard is the crew's catch")


func test_informant_punched_out_alone_in_the_van_is_no_win() -> void:
	roles.saboteur = B
	_sting_in_place()
	heist._punches.knocked_out[B] = 10.0
	_board([B])
	watch_signals(heist)
	heist._escape()
	assert_eq(_ended().winner, "none")
