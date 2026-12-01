extends GutTest
## The Lineup (#376; spec docs/superpowers/specs/2026-12-01-lineup-design.md):
## before the reveal, everyone points at the saboteur (or "nobody"). The
## crew's ballots decide the verdict (the saboteur's own vote never tips it);
## a right pick pays; the saboteur caught loses half a win; an innocent framed
## gets an award and the saboteur a misdirection bonus.

const SAB := 1


func _crew() -> Array:
	return [2, 3, 4]


# --- The verdict ------------------------------------------------------------------

func test_caught() -> void:
	var v := Lineup.verdict({2: SAB, 3: SAB, 4: 2, SAB: 3}, SAB, _crew())
	assert_eq(v.kind, "caught")
	assert_eq(int(v.target), SAB)


func test_framed() -> void:
	var v := Lineup.verdict({2: 3, 4: 3, 3: 2}, SAB, _crew())
	assert_eq(v.kind, "framed")
	assert_eq(int(v.target), 3)


func test_nobody_and_right() -> void:
	var v := Lineup.verdict({1: Lineup.NOBODY, 2: Lineup.NOBODY, 3: 2}, -1, [1, 2, 3])
	assert_eq(v.kind, "nobody")


func test_split() -> void:
	assert_eq(Lineup.verdict({2: SAB, 3: 4, 4: 3}, SAB, _crew()).kind, "split")
	assert_eq(Lineup.verdict({}, SAB, _crew()).kind, "split", "nobody voted")


func test_the_saboteurs_vote_never_tips_it() -> void:
	var v := Lineup.verdict({2: 3, SAB: 3}, SAB, [2, 3])
	assert_eq(v.kind, "split", "one crew vote of two isn't most of the crew; the saboteur's doesn't count")


func test_right_guessers() -> void:
	assert_eq(Lineup.right_guessers({2: SAB, 3: 4, 4: SAB, SAB: 2}, SAB, _crew()), [2, 4])
	assert_eq(Lineup.right_guessers({2: Lineup.NOBODY, 3: 4}, -1, _crew()), [2])


func test_when_it_runs() -> void:
	assert_true(Lineup.runs(3, 3, true))
	assert_true(Lineup.runs(2, 2, true), "a duo (#378): one guess, \"was it you?\"")
	assert_false(Lineup.runs(1, 1, true), "solo: nobody to point at")
	assert_false(Lineup.runs(4, 4, false), "the tutorial, the practice warehouse, dev runs")
	assert_false(Lineup.runs(3, 0, true), "nobody to vote")


# --- Pay ----------------------------------------------------------------------------

func _ctx(lineup: Dictionary, winner := "crew") -> Dictionary:
	return {"state": Progression.STATE_ESCAPED, "cash": 9000, "saboteur": SAB, "winner": winner, "escaped_ids": [2, 3, 4],
		"crew_ids": [2, 3, 4], "haul_ok": true, "heist_seconds": 200.0, "lineup": lineup}


func test_a_right_pick_pays() -> void:
	var lu := {"ballots": {2: SAB, 3: 4}, "verdict": {"kind": "split", "target": 0}}
	var right := Progression.payout(2, _ctx(lu))
	var wrong := Progression.payout(3, _ctx(lu))
	assert_eq(right.total - wrong.total, Lineup.RIGHT_GUESS_CASH)
	assert_gt(right.xp, wrong.xp + Lineup.RIGHT_GUESS_XP - 1)


func test_a_caught_saboteur_loses_half_a_win() -> void:
	var free := Progression.payout(SAB, _ctx({}, "saboteur"))
	var caught := Progression.payout(SAB, _ctx({"ballots": {2: SAB, 3: SAB}, "verdict": {"kind": "caught", "target": SAB}}, "saboteur"))
	var win := int(free.lines[0][1])
	assert_eq(free.total - caught.total, win / 2 / Progression.ROUND_TO * Progression.ROUND_TO)


func test_framing_someone_pays_the_saboteur() -> void:
	var plain := Progression.payout(SAB, _ctx({}))
	var framed := Progression.payout(SAB, _ctx({"ballots": {2: 3, 4: 3}, "verdict": {"kind": "framed", "target": 3}}))
	assert_eq(framed.total - plain.total, Lineup.MISDIRECTION_BONUS)


# --- The reveal ---------------------------------------------------------------------

func test_the_reveal_shows_the_ballots_and_the_verdict() -> void:
	var reveal := {"saboteur": SAB, "objectives": {}, "winner": "crew",
		"lineup": {"ballots": {2: SAB, 3: 2}, "verdict": {"kind": "caught", "target": SAB}}}
	var players := [{"id": SAB, "name": "Mo", "status": I18n.pack("escaped")}, {"id": 2, "name": "Ace", "status": I18n.pack("escaped")},
		{"id": 3, "name": "Rook", "status": I18n.pack("escaped")}]
	var text := "\n".join(ResultsScreen.format_reveal(reveal, players))
	assert_string_contains(text, "Ace → Mo")
	assert_string_contains(text, "Rook → Ace")
	assert_string_contains(text, "caught")


func test_the_reel_and_the_framed_award() -> void:
	var reveal := {"saboteur": SAB, "reel": {"lines": PackedStringArray(), "awards": {3: "Pack Mule"}}}
	Lineup.decorate(reveal, {"ballots": {2: 3, 4: 3}, "verdict": {"kind": "framed", "target": 3}}, {SAB: "Mo", 3: "Rook"})
	assert_eq(reveal.reel.awards[3], "Framed")
	assert_string_contains(I18n.show(reveal.reel.lines[0]), "Rook")
	assert_string_contains(I18n.show(reveal.reel.lines[0]), "Mo")


# --- On the host --------------------------------------------------------------------

var _result := {}


func test_votes_end_it_early_and_time_runs_out() -> void:
	var lu := Lineup.new()
	add_child_autofree(lu)
	var me := multiplayer.get_unique_id()
	_result = {}
	lu.start([me], [{"id": me, "name": "Me"}, {"id": 2, "name": "Ace"}, {"id": 3, "name": "Rook"}], 2,
		func(r: Dictionary) -> void: _result = r)
	assert_true(lu.active)
	lu.vote(me, 3)
	assert_false(lu.active, "everyone voted: over")
	assert_eq(int(_result.ballots[me]), 3)
	_result = {}
	lu.start([me, 99], [{"id": me, "name": "Me"}, {"id": 2, "name": "Ace"}, {"id": 99, "name": "X"}], 2,
		func(r: Dictionary) -> void: _result = r)
	lu.vote(me, me)
	assert_false(_result.has("ballots") and _result.ballots.has(me), "no voting for yourself")
	lu.tick(Lineup.LINEUP_TIME + 0.1)
	assert_false(lu.active, "time's up")
	assert_true(_result.has("verdict"))


func test_the_flag_and_roles_wired() -> void:
	assert_eq(Network.parse_dev_args(PackedStringArray(["--dev-lineup-vote=none"])).lineup_vote, "none")
	assert_string_contains(FileAccess.get_file_as_string("res://scripts/gameplay/roles.gd"), "Lineup.runs(")


# --- Review fixes (#376) -------------------------------------------------------------

func test_a_leaver_is_dropped_and_the_rest_can_end_it() -> void:
	var lu := Lineup.new()
	add_child_autofree(lu)
	var me := multiplayer.get_unique_id()
	_result = {}
	lu.start([me, 99], [{"id": me, "name": "Me"}, {"id": 2, "name": "Ace"}, {"id": 99, "name": "X"}], 2,
		func(r: Dictionary) -> void: _result = r)
	lu.vote(99, 2)
	lu.vote(me, 2)
	assert_false(lu.active)
	lu.start([me, 99], [{"id": me, "name": "Me"}, {"id": 2, "name": "Ace"}, {"id": 99, "name": "X"}], 2,
		func(r: Dictionary) -> void: _result = r)
	lu.vote(99, me)
	lu.drop_voter(99)
	lu.vote(me, 2)
	assert_false(lu.active, "99 left: everyone still here has voted")
	assert_false(_result.ballots.has(99), "a leaver's ballot doesn't count")


func test_finish_now_and_reset_local() -> void:
	var lu := Lineup.new()
	add_child_autofree(lu)
	var me := multiplayer.get_unique_id()
	_result = {}
	lu.start([me], [{"id": me, "name": "Me"}, {"id": 2, "name": "Ace"}, {"id": 3, "name": "R"}], 2,
		func(r: Dictionary) -> void: _result = r)
	lu.finish_now()
	assert_false(lu.active)
	assert_true(_result.has("verdict"), "Play again: the vote ends at once and the heist's reveal still goes out")
	_result = {}
	lu.start([me], [{"id": me, "name": "Me"}, {"id": 2, "name": "Ace"}, {"id": 3, "name": "R"}], 2,
		func(r: Dictionary) -> void: _result = r)
	lu.reset_local()
	assert_false(lu.active)
	assert_eq(_result, {}, "the session ended: nothing delivered")
	await wait_process_frames(1)
	assert_null(lu.get_node_or_null("LineupScreen"), "and no ballot left over the menu")


func test_payouts_go_to_who_played() -> void:
	assert_eq(Roles.payout_peers([1, 2, 3], 1, [2, 3, 7]), [1, 2, 3], "a joiner (7) isn't paid")
	assert_eq(Roles.payout_peers([1, 2, 3], 1, [3]), [1, 3], "a leaver (2) can't be reached")


func test_restart_finishes_the_vote_first() -> void:
	var src := FileAccess.get_file_as_string("res://scripts/gameplay/roles.gd")
	assert_string_contains(src, "restarting.connect")
	assert_string_contains(FileAccess.get_file_as_string("res://scripts/gameplay/heist.gd"), "restarting.emit()")
	assert_string_contains(src, "saboteur_id() in _left")


## #378: in a duo the one crew member's pick is the verdict.
func test_a_duo_verdict_is_the_one_guess() -> void:
	assert_eq(Lineup.verdict({2: SAB, SAB: 2}, SAB, [2]).kind, "caught")
	assert_eq(Lineup.verdict({2: Lineup.NOBODY}, SAB, [2]).kind, "split", "said nobody, there was one: no catch")
	assert_eq(Lineup.verdict({2: Lineup.NOBODY}, -1, [2, 3]).kind, "split", "a duo with no saboteur: both are crew, one vote isn't most")
	assert_eq(Lineup.verdict({2: Lineup.NOBODY, 3: Lineup.NOBODY}, -1, [2, 3]).kind, "nobody", "both said nobody")

