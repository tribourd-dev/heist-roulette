class_name DevRouteVote
extends Node
## --dev-route-vote=N (#580; vault-routes spec A6 and A13), on the host and on
## joined clients: each peer votes for card N at the van's route board once it
## can. LOCK_AFTER s after every player has voted, the host presses its card again: a lock
## (the host's lock wins over the votes, A6), still at the van, so the time it
## takes to reach every client is the sync's, not a level build's. Every peer prints
## what it sees, stamped with the wall clock (ms) so peers on one machine compare:
##   [route-vote] <me> voted <N>
##   [route-vote] <me> sees votes <n> chosen <c> at <ms>
## Once the heist runs, the host hands the crew the day-gate key (layer 2's
## answer) after GIVE_AFTER s, and every peer prints its prep board's pips
## PIPS_AFTER s in: [route-vote] <me> pips <grey,gold,...>. tools/session_check.sh H.

## The host locks this long after the last vote: a player votes by walking to the
## board, so never before their level is built (a sync reaches a peer only then).
const LOCK_AFTER := 1.5
const GIVE_AFTER := 2.0
const PIPS_AFTER := 4.0
const KEY := "day_gate_key"

var heist: Node
var card := 0
var _voted := false
var _locked := false
var _all_in := 0.0
var _seen := ""
var _active_t := 0.0
var _given := false
var _pips_done := false


static func start(parent: Node, h: Node, n: int) -> DevRouteVote:
	var d := DevRouteVote.new()
	d.name = "DevRouteVote"
	d.heist = h
	d.card = clampi(n, 0, 2)
	parent.add_child(d)
	return d


func _me() -> int:
	return multiplayer.get_unique_id() if multiplayer.has_multiplayer_peer() else 0


func _process(delta: float) -> void:
	var board := heist.get_node_or_null("RouteBoard") if heist != null else null
	if board == null:
		return
	var me := _me()
	if not _voted and heist.is_staging() and board.enabled() and heist.get_player(me) != null:
		_voted = true
		board.request_interact.rpc_id(1, "route_card_%d" % card)
		print("[route-vote] %d voted %d" % [me, card])
	var everyone: bool = board.votes.size() >= heist.get_players().size() and board.votes.size() > 1
	_all_in = _all_in + delta if everyone else 0.0
	if multiplayer.is_server() and _voted and not _locked and board.chosen < 0 and heist.is_staging() and _all_in >= LOCK_AFTER:
		_locked = true
		board.request_interact("route_card_%d" % card)  # the host's own card again: hold to lock
		print("[route-vote] %d locked %d at %d" % [me, card, int(Time.get_unix_time_from_system() * 1000.0)])
	var seen := "%d/%d" % [board.votes.size(), board.chosen]
	if seen != _seen:
		_seen = seen
		print("[route-vote] %d sees votes %d chosen %d at %d" % [me, board.votes.size(), board.chosen,
			int(Time.get_unix_time_from_system() * 1000.0)])
	if not heist.is_active():
		return
	_active_t += delta
	if not _given and _active_t >= GIVE_AFTER and multiplayer.is_server():
		_given = true
		var lvl = heist.get("level")
		if lvl is GrandBankLevel and (lvl as GrandBankLevel).keyring != null:
			(lvl as GrandBankLevel).keyring.give(KEY, me)
	if not _pips_done and _active_t >= PIPS_AFTER:
		_pips_done = true
		print("[route-vote] %d pips %s" % [me, ",".join(PrepBoard.pip_states(PrepBoard.state_of(heist)))])
