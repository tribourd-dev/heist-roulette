class_name Lineup
extends Node
## The Lineup (#376; spec docs/superpowers/specs/2026-12-01-lineup-design.md).
## A child of Roles. When a heist ends, before the reveal, everyone still in
## the game points at who they think the saboteur was, or "No saboteur"
## (NOBODY), for LINEUP_TIME or until everyone has voted. The saboteur votes
## too (not voting would be a tell), but only the crew's ballots decide the
## verdict (verdict()): caught (most of the crew named the saboteur: half their
## win), framed (most named an innocent: a "Framed" award and the saboteur's
## MISDIRECTION_BONUS), nobody (no saboteur, and the crew said so) or split.
## Every crew member whose own pick was right gets RIGHT_GUESS_CASH and
## RIGHT_GUESS_XP. Ballots stay hidden until the reveal.
##
## Host-authoritative: the host keeps the ballots and the clock; each voter's
## screen (LineupScreen) is opened by RPC and sends one pick at a time.
## Only in real sessions with 3 or more players (runs()).

const LINEUP_TIME := 15.0
const NOBODY := 0
const RIGHT_GUESS_CASH := 500
const RIGHT_GUESS_XP := 50
const MISDIRECTION_BONUS := 750
const MIN_PLAYERS := 2  # a duo too (#378): one guess, "was it you?"
## The award a framed player gets (translated where it's shown, like the reel's own).
const FRAMED_AWARD := {"title": "Framed"}

## Host: a lineup is open.
var active := false

var _voters: Array = []  # host: peer ids that vote
var _suspects: Array = []  # host: [{id, name, outfit, mask}]
var _saboteur := -1
var _ballots := {}  # host: voter -> pick
var _left := 0.0
var _done: Callable
var _screen: CanvasLayer  # every voter: their own screen


func _ready() -> void:
	add_to_group("lineup")


# --- Pure rules (unit-tested) ---------------------------------------------------

## Does a lineup run? `suspects` players in the heist, `voters` who can vote,
## `real` a real session (not the tutorial, the practice warehouse or a dev run).
static func runs(suspects: int, voters: int, real: bool) -> bool:
	return real and suspects >= MIN_PLAYERS and voters >= 1


## The verdict from `ballots` (voter -> pick), the `saboteur` (-1: none) and
## the `crew` (the voters who aren't the saboteur): {kind, target}. Only crew
## ballots count; "most of the crew" is more than half of `crew`.
static func verdict(ballots: Dictionary, saboteur: int, crew: Array) -> Dictionary:
	var need := crew.size() / 2 + 1
	var counts := {}
	for v in crew:
		if ballots.has(v):
			var pick := int(ballots[v])
			counts[pick] = int(counts.get(pick, 0)) + 1
	if saboteur != -1 and int(counts.get(saboteur, 0)) >= need:
		return {"kind": "caught", "target": saboteur}
	for pick in counts:
		if int(pick) != NOBODY and int(pick) != saboteur and int(counts[pick]) >= need:
			return {"kind": "framed", "target": int(pick)}
	if saboteur == -1 and int(counts.get(NOBODY, 0)) >= need:
		return {"kind": "nobody", "target": NOBODY}
	return {"kind": "split", "target": NOBODY}


## The crew members whose own pick was right (the saboteur, or NOBODY if none).
static func right_guessers(ballots: Dictionary, saboteur: int, crew: Array) -> Array:
	var right := saboteur if saboteur != -1 else NOBODY
	var out: Array = []
	for v in crew:
		if ballots.has(v) and int(ballots[v]) == right:
			out.append(v)
	return out


## The payout lines (Progression.payout) the lineup adds for `peer`:
## {lines: [[label, amount]], xp}. `win` is the saboteur's win line, if any.
static func payout_lines(peer: int, ctx: Dictionary, saboteur_win := 0) -> Dictionary:
	var lu: Dictionary = ctx.get("lineup", {})
	var out := {"lines": [], "xp": 0}
	if lu.is_empty():
		return out
	var saboteur: int = ctx.get("saboteur", -1)
	var ballots: Dictionary = lu.get("ballots", {})
	var kind: String = lu.get("verdict", {}).get("kind", "split")
	if peer == saboteur and saboteur != -1:
		if kind == "caught" and saboteur_win > 0:
			out.lines.append([I18n.pack("Caught in the lineup: half your win"), -(saboteur_win / 2 / Progression.ROUND_TO * Progression.ROUND_TO)])
		elif kind == "framed":
			out.lines.append([I18n.pack("Misdirection: the crew blamed someone else"), MISDIRECTION_BONUS])
		return out
	var right := saboteur if saboteur != -1 else NOBODY
	if ballots.has(peer) and int(ballots[peer]) == right:
		out.lines.append([I18n.pack("You called it in the lineup"), RIGHT_GUESS_CASH])
		out.xp = RIGHT_GUESS_XP
	return out


## Host: put the lineup into the reveal's blooper reel: the verdict line first,
## and the "Framed" award on a framed player. `names`: id -> name.
static func decorate(reveal: Dictionary, result: Dictionary, names: Dictionary) -> void:
	var v: Dictionary = result.get("verdict", {})
	var saboteur: int = reveal.get("saboteur", -1)
	var line := ""
	match str(v.get("kind", "")):
		"caught":
			line = I18n.pack("%s got caught red-handed in the lineup.", [names.get(saboteur, "?")])
		"framed":
			var t := int(v.get("target", 0))
			if saboteur != -1:
				line = I18n.pack("The crew pinned it on %s. It was %s all along.", [names.get(t, "?"), names.get(saboteur, "?")])
			else:
				line = I18n.pack("The crew pinned it on %s. There was no saboteur.", [names.get(t, "?")])
			var reel: Dictionary = reveal.get("reel", {})
			var awards: Dictionary = reel.get("awards", {})
			awards[t] = FRAMED_AWARD.title
			reel["awards"] = awards
			reveal["reel"] = reel
		"nobody":
			line = I18n.pack("Everyone suspected everyone. There was no saboteur.")
	if line == "":
		return
	var reel2: Dictionary = reveal.get("reel", {})
	var lines := PackedStringArray([line])
	lines.append_array(PackedStringArray(reel2.get("lines", PackedStringArray())))
	reel2["lines"] = lines
	reveal["reel"] = reel2


# --- Host ------------------------------------------------------------------------------

## Host: open the lineup for `voters` over `suspects` ([{id, name, outfit, mask}]); `done`
## gets {ballots, verdict} when it ends.
func start(voters: Array, suspects: Array, saboteur: int, done: Callable) -> void:
	_voters = voters.duplicate()
	_suspects = suspects.duplicate(true)
	_saboteur = saboteur
	_ballots = {}
	_left = LINEUP_TIME
	_done = done
	active = true
	print("[lineup] open: %d voting, %d suspects" % [_voters.size(), _suspects.size()])
	for v in _voters:
		if v == multiplayer.get_unique_id():
			_open(_suspects, LINEUP_TIME, _voters.size())
		elif v in multiplayer.get_peers():
			_open.rpc_id(v, _suspects, LINEUP_TIME, _voters.size())


## Host: end it now (Play again): the ballots so far decide.
func finish_now() -> void:
	if active:
		_finish()


## Host: `peer` left: their ballot goes, and the rest may all have voted.
func drop_voter(peer: int) -> void:
	if not active or not peer in _voters:
		return
	_voters.erase(peer)
	_ballots.erase(peer)
	if _voters.is_empty() or _ballots.size() >= _voters.size():
		_finish()
	else:
		_broadcast_count()


## Every peer: the session ended: close the ballot, deliver nothing.
func reset_local() -> void:
	active = false
	_done = Callable()
	_close()


## Host: a new heist (Play again) before it ended: drop it.
func cancel() -> void:
	if active:
		print("[lineup] cancelled")
	active = false
	_done = Callable()
	_broadcast_close()


## Any voter -> host: my pick (a suspect's id, or NOBODY).
@rpc("any_peer", "call_local", "reliable")
func request_vote(pick: int) -> void:
	if multiplayer.is_server():
		var s := multiplayer.get_remote_sender_id()
		vote(s if s != 0 else multiplayer.get_unique_id(), pick)


## Host: `voter` picks `pick`. Ends the lineup once everyone has voted.
func vote(voter: int, pick: int) -> void:
	if not active or not voter in _voters or pick == voter:
		return
	if pick != NOBODY and not _suspects.any(func(s: Dictionary) -> bool: return int(s.id) == pick):
		return
	_ballots[voter] = pick
	_broadcast_count()
	if _ballots.size() >= _voters.size():
		_finish()


## Host: count the clock down (public for tests).
func tick(delta: float) -> void:
	if not active:
		return
	_left -= delta
	if _left <= 0.0:
		_finish()


func _physics_process(delta: float) -> void:
	if multiplayer.is_server():
		tick(delta)


func _finish() -> void:
	active = false
	var crew := _voters.filter(func(v: int) -> bool: return v != _saboteur)
	var result := {"ballots": _ballots.duplicate(), "verdict": verdict(_ballots, _saboteur, crew)}
	print("[lineup] verdict: %s (%d of %d voted)" % [result.verdict, _ballots.size(), _voters.size()])
	_broadcast_close()
	var done := _done
	_done = Callable()
	if done.is_valid():
		done.call(result)


func _broadcast_count() -> void:
	for v in _voters:
		if v == multiplayer.get_unique_id():
			_count(_ballots.size())
		elif v in multiplayer.get_peers():
			_count.rpc_id(v, _ballots.size())


func _broadcast_close() -> void:
	for v in _voters:
		if v == multiplayer.get_unique_id():
			_close()
		elif v in multiplayer.get_peers():
			_close.rpc_id(v)


# --- Every voter ------------------------------------------------------------------------

@rpc("authority", "call_remote", "reliable")
func _open(suspects: Array, seconds: float, voters: int) -> void:
	_close()
	_screen = LineupScreen.new()
	_screen.name = "LineupScreen"
	_screen.setup(suspects, seconds, voters, multiplayer.get_unique_id())
	_screen.picked.connect(func(pick: int) -> void: request_vote.rpc_id(1, pick))
	add_child(_screen)
	if Network.dev_lineup_vote != "":
		_dev_vote()


@rpc("authority", "call_remote", "reliable")
func _count(n: int) -> void:
	if _screen != null and is_instance_valid(_screen):
		_screen.set_count(n)


@rpc("authority", "call_remote", "reliable")
func _close() -> void:
	if _screen != null and is_instance_valid(_screen):
		_screen.queue_free()
	_screen = null


## --dev-lineup-vote=PEER|none: vote by script after a moment (headless runs).
func _dev_vote() -> void:
	await get_tree().create_timer(1.0).timeout
	var pick := NOBODY if Network.dev_lineup_vote == "none" else Network.dev_lineup_vote.to_int()
	print("[lineup] dev vote: %d" % pick)
	request_vote.rpc_id(1, pick)
