class_name Roles
extends Node
## Secret roles (saboteur spec). Host-authoritative; lives in main.tscn, outside
## any level, so it works in every level.
##
## On the level's `heist_started` the host deals (Objectives.deal) and sends each
## peer ONLY its own role by rpc_id. On `heist_ended` it broadcasts one reveal.
##
## Secrecy: the deal never goes in a synchronizer, synced var, node/group name,
## or a client print. Only the host knows the saboteur until the reveal. With
## --log the host prints the saboteur and each peer prints its own role.

## Fires on each peer for its own role only. role: "crew" or "saboteur".
## objective_id is "" for the saboteur and for players who joined mid-heist.
signal role_received(role: String, objective_id: String, task_lines: PackedStringArray)
## Fires on every peer when the heist ends:
## {saboteur: int, saboteur_left: bool, objectives: {peer: id}, winner: String}
signal reveal_received(reveal: Dictionary)
## Our own payout (#77), after Profile applied it: Profile.apply_heist()'s summary.
signal payout_received(summary: Dictionary)

## --saboteur not given (see Network.dev_saboteur).
const PlayerScript := preload("res://scripts/gameplay/player.gd")
const NOT_FORCED := -2
const DEFAULT_LEVEL_ID := "bank"

@export var level_path := NodePath("../Level")

## Host: force the next deal's saboteur (the tutorial, #152), or NOT_FORCED.
var forced_saboteur := NOT_FORCED
var _level: Node
## Host only: {saboteur, objectives} for the running heist, or {} between heists.
var _deal := {}
## Host only: peers that disconnected during the running heist.
var _left: Array[int] = []
## Every peer: our OWN role for the running heist ("crew", "saboteur", or ""
## between heists), so our own client can offer the saboteur's levers
## (saboteur_levers.gd). Never anyone else's: the host re-checks every lever.
var my_role := ""
## Every peer: our OWN crew objective ("" for the saboteur, a spectator, or
## between heists), so our own client can offer what it needs (the pay phone's
## "Make a call" for call_home, #513). Never anyone else's.
var my_objective := ""


var _lineup: Lineup  # the vote before the reveal (#376)


func _ready() -> void:
	add_to_group("roles")
	_lineup = Lineup.new()
	_lineup.name = "Lineup"
	add_child(_lineup)
	_level = get_node_or_null(level_path)
	if _level:
		_level.heist_started.connect(_on_heist_started)
		_level.heist_ended.connect(_on_heist_ended)
		if _level.has_signal("restarting"):
			_level.restarting.connect(_lineup.finish_now)  # Play again: the heist's reveal goes out first
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	Network.session_ended.connect(_clear)
	Network.session_ended.connect(_lineup.reset_local)  # no ballot left over the menu
	Network.session_ended.connect(func() -> void: my_role = "")
	Network.session_ended.connect(func() -> void: my_objective = "")
	reveal_received.connect(func(_r: Dictionary) -> void: my_role = "")
	reveal_received.connect(func(_r: Dictionary) -> void: my_objective = "")


# --- Host-only API ---------------------------------------------------------------

func is_saboteur(id: int) -> bool:
	return id != -1 and _deal.get("saboteur", -1) == id


## The saboteur's peer id, or -1 when there is none (or no heist is running).
func saboteur_id() -> int:
	return _deal.get("saboteur", -1)


func build_reveal(winner: String) -> Dictionary:
	return reveal_from(_deal, _left, winner)


# --- Pure helpers (unit-tested) --------------------------------------------------

## The peers a heist is dealt between: everyone connected except spectators, sorted.
static func deal_ids(all_ids: Array[int], spectators: PackedInt32Array) -> Array[int]:
	var ids: Array[int] = []
	for id in all_ids:
		if not id in spectators:
			ids.append(id)
	ids.sort()
	return ids


## What one peer is told about its own role. Never anything about anyone else.
static func payload_for(peer: int, deal: Dictionary, level_id: String) -> Dictionary:
	if peer != -1 and deal.get("saboteur", -1) == peer:
		# A different handful each heist (the deal differs), the same on every call.
		return {"role": "saboteur", "objective_id": "", "task_lines": SabotageTasks.pick(level_id, hash([level_id, deal]), SabotageTasks.SHOWN, 1 + deal.get("objectives", {}).size())}
	return {"role": "crew", "objective_id": deal.get("objectives", {}).get(peer, ""), "task_lines": PackedStringArray()}


## Objectives.deal(), with an optional forced saboteur (peer id, or -1 for none).
## A forced id that isn't in the game means no saboteur.
static func deal_with(player_ids: Array[int], forced: int, rng: RandomNumberGenerator,
		allowed: Array[String] = []) -> Dictionary:
	var deal := Objectives.deal(player_ids, rng, allowed)
	if forced == NOT_FORCED:
		return deal
	var saboteur := forced if forced in player_ids else -1
	var objectives: Dictionary = deal.objectives.duplicate()
	var natural: int = deal.saboteur
	if natural != -1 and natural != saboteur:
		# The randomly picked saboteur is crew after all: give them an unused objective.
		for id in Objectives.POOL:
			if not id in objectives.values() and (allowed.is_empty() or id in allowed):
				objectives[natural] = id
				break
	objectives.erase(saboteur)
	return {"saboteur": saboteur, "objectives": objectives}


static func reveal_from(deal: Dictionary, left_ids: Array, winner: String) -> Dictionary:
	var saboteur: int = deal.get("saboteur", -1)
	return {
		"saboteur": saboteur,
		"saboteur_left": saboteur != -1 and saboteur in left_ids,
		"objectives": deal.get("objectives", {}),
		"winner": winner,
	}


# --- Host flow ---------------------------------------------------------------------

func _on_heist_started() -> void:
	if not multiplayer.is_server():
		return
	if _lineup != null:
		_lineup.cancel()  # Play again before the vote ended
	if Network.dev_end_heist_after > 0.0 and _level != null:
		get_tree().create_timer(Network.dev_end_heist_after).timeout.connect(func() -> void:
			if _level.is_active():
				print("[dev] the van leaves (--dev-end-heist-after)")
				_level._escape())
	var all_ids: Array[int] = [multiplayer.get_unique_id()]
	for peer in multiplayer.get_peers():
		all_ids.append(peer)
	all_ids.append_array(Network.bot_ids)  # tutorial bots play too (#152)
	var session := get_tree().get_first_node_in_group("session")
	var ids := deal_ids(all_ids, session.spectators if session else PackedInt32Array())
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var forced: int = forced_saboteur if forced_saboteur != NOT_FORCED else Network.dev_saboteur
	_deal = deal_with(ids, forced, rng, _objective_ids())
	_left.clear()
	if Network.dev_log_positions:
		print("[roles] saboteur=%d" % _deal.saboteur)
	for peer in ids:
		_send_role(peer, payload_for(peer, _deal, _level_id()))


func _on_heist_ended(outcome: Dictionary) -> void:
	if not multiplayer.is_server():
		return
	# The Lineup (#376): everyone points at the saboteur before the reveal.
	var suspects: Array = []
	var voters: Array = []
	if _level != null:
		for p in _level.get_players():
			var id: int = p.name.to_int()
			suspects.append(suspect_for(id, PlayerScript.name_for(id), p.get("public_profile")))
			if not Network.is_bot(id):
				voters.append(id)
	var real: bool = _level != null and bool(_level.get("casing_enabled")) and not Network.dev_tutorial \
		and _level_id() != "training"
	# Everything the reveal and the payouts need, taken now: the vote takes up
	# to 15 s, and joiners, leavers or Play again mustn't change what was earned.
	var end := _snapshot_end(outcome)
	var sab_gone: bool = saboteur_id() in _left  # a saboteur who left counts as none: nothing to catch
	if Lineup.runs(suspects.size(), voters.size(), real) and not _deal.is_empty() and not sab_gone:
		_lineup.start(voters, suspects, saboteur_id(), func(result: Dictionary) -> void: _deliver_end(end, result))
		return
	_deliver_end(end, {})


## Pure: one suspect for the Lineup: {id, name, outfit, mask, look}, their
## looks for the mugshots (`prof` is the player's public_profile; a bot or a
## peer that never published one has none, and is drawn from their id).
static func suspect_for(id: int, name: String, prof) -> Dictionary:
	var p: Dictionary = prof if prof is Dictionary else {}
	var look = p.get("toon_look", {})
	return {"id": id, "name": name, "outfit": str(p.get("outfit", "")), "mask": str(p.get("mask", "")),
		"look": ToonKit.sanitize(look) if look is Dictionary and not look.is_empty() else {}}


## Host: the reveal and each player's payout context, as the heist ended.
func _snapshot_end(outcome: Dictionary) -> Dictionary:
	var reveal := build_reveal(outcome.get("winner", "none"))
	if str(outcome.get("ending", "")) != "":
		reveal["ending"] = outcome.ending  # the Informant's ending (#517): after the Lineup, with the winner
	# Crew objective ✓/✗ (#11): peer id -> completed, from the ObjectiveTracker.
	var tracker := get_tree().get_first_node_in_group("objective_tracker")
	if tracker != null and _level != null:
		var ids: Array = []
		for p in _level.get_players():
			ids.append(p.name.to_int())
		reveal["completed"] = tracker.results(outcome, reveal.objectives, ids)
	# The blooper reel and crew awards travel with the reveal (blooper_reel.gd).
	var reel := get_tree().get_first_node_in_group("blooper_reel")
	if reel != null:
		reveal["reel"] = reel.build_for(outcome)
	var photo := CrewPhoto.build_for(_level, outcome, reveal, reel)  # the crew photo (#424)
	if not photo.is_empty():
		reveal["photo"] = photo
	var replay := get_tree().get_first_node_in_group("moment_replay")  # the slow-mo replay (#426)
	if replay != null:
		var clip: Dictionary = replay.build_for(outcome)
		if not clip.is_empty():
			reveal["replay"] = clip
	var contexts := {}
	var names := {}
	if _level != null:
		for p in _level.get_players():
			var peer: int = p.name.to_int()
			names[peer] = PlayerScript.name_for(peer)
			if not Network.is_bot(peer):
				contexts[peer] = payout_context(peer, outcome, reveal, _level)
	if reveal.get("saboteur", -1) != -1:
		names[reveal.saboteur] = PlayerScript.name_for(reveal.saboteur)
	return {"reveal": reveal, "contexts": contexts, "names": names}


## Host: send the reveal and the payouts from the snapshot, with the Lineup's
## result if there was one.
func _deliver_end(end: Dictionary, lineup: Dictionary) -> void:
	var reveal: Dictionary = end.reveal
	if not lineup.is_empty():
		reveal["lineup"] = lineup
		Lineup.decorate(reveal, lineup, end.names)
	_show_reveal.rpc(reveal)
	var connected: Array = Array(multiplayer.get_peers())
	for peer in payout_peers(end.contexts.keys(), multiplayer.get_unique_id(), connected):
		var ctx: Dictionary = end.contexts[peer]
		ctx["lineup"] = lineup
		var result := Progression.payout(peer, ctx)
		if peer == multiplayer.get_unique_id():
			_receive_payout(result)
		else:
			_receive_payout.rpc_id(peer, result)
	_clear()


## Pure: who of the heist's players (`played`, taken when it ended) gets their
## payout now: still here (the host, `me`, or a connected peer). Joiners aren't paid.
static func payout_peers(played: Array, me: int, connected: Array) -> Array:
	return played.filter(func(p: int) -> bool: return p == me or p in connected)


## The facts Progression.payout() needs for `peer`. Pure apart from reading `level`.
static func payout_context(peer: int, outcome: Dictionary, reveal: Dictionary, level: Node) -> Dictionary:
	var saboteur: int = reveal.get("saboteur", -1)
	var crew: Array = []
	for p in level.get_players():
		var id: int = p.name.to_int()
		if id != saboteur:
			crew.append(id)
	return {
		"state": outcome.get("state", -1), "cash": level.cash, "saboteur": saboteur,
		"winner": reveal.get("winner", "none"), "escaped_ids": Array(outcome.get("escaped_ids", [])),
		"haul_ok": bool(outcome.get("haul_ok", true)),  # the score line (saboteur win plan)
		# Loud balance: the quiet-job bonus and the short-heist scaling.
		"alarm_rang": bool(level.get("alarm_rang")) if level.get("alarm_rang") != null else true,
		"heist_seconds": float(level.get("heist_seconds")) if level.get("heist_seconds") != null else Progression.FULL_PAY_TIME,
		"crew_ids": crew, "objective_id": reveal.get("objectives", {}).get(peer, ""),
		"objective_done": reveal.get("completed", {}).get(peer, false),
		"payout_mult": Difficulty.value(Difficulty.of(level), "payout"),
		"hired_share": level.get_planning().total_share() if level.has_method("get_planning") and level.get_planning() != null else 0.0,
		"taped": peer in Array(level.get("taped_ids") if level.get("taped_ids") != null else []),
		# The job (#227). `level` here is the heist node.
		"job_exists": level.has_method("get_job") and level.get_job() != null and not level.get_job().current.is_empty(),
		"job_done": level.has_method("get_job") and level.get_job() != null and level.get_job().done,
		"job_name": str(level.get_job().current.get("name", "")) if level.has_method("get_job") and level.get_job() != null else "",
		# A level's own job bonus and full-pay length (Level.pacing(): the Grand Bank).
		"job_bonus": Pacing.value(level.level_pacing() if level.has_method("level_pacing") else {}, "job_bonus", Progression.JOB_BONUS),
		"full_pay_time": Pacing.value(level.level_pacing() if level.has_method("level_pacing") else {}, "full_pay_time", Progression.FULL_PAY_TIME),
		"max_payout": Pacing.value(level.level_pacing() if level.has_method("level_pacing") else {}, "max_payout", Progression.MAX_PAYOUT),
		"lineup": reveal.get("lineup", {}),  # the vote before the reveal (#376)
		"route_bonus": GBRouteTracker.bonus_for(level),  # "Stuck to the plan" (vault routes, #467)
	}


func _on_peer_connected(_peer: int) -> void:
	# Joining mid-heist makes you a spectator (Session, #63): no role at all.
	pass


func _on_peer_disconnected(peer: int) -> void:
	if multiplayer.is_server() and _lineup != null:
		_lineup.drop_voter(peer)
	if multiplayer.is_server() and not _deal.is_empty() and not peer in _left:
		_left.append(peer)


func _send_role(peer: int, payload: Dictionary) -> void:
	if Network.is_bot(peer):
		return  # bots have no machine to tell; the tutorial reads the deal
	if peer == multiplayer.get_unique_id():
		_receive_role(payload)
	else:
		_receive_role.rpc_id(peer, payload)


## Host: `peer`'s crew objective in the heist in progress, or "".
func objective_of(peer: int) -> String:
	return str(_deal.get("objectives", {}).get(peer, ""))


## The saboteur of the heist in progress (host), or -1.
func current_saboteur() -> int:
	return _deal.get("saboteur", -1)


func _clear() -> void:
	_deal = {}
	_left.clear()
	# This node outlives a session: a saboteur the tutorial forced (the host, in
	# part 2) would be every later game's saboteur (#406).
	forced_saboteur = NOT_FORCED


## The loaded level's objective ids, or [] (the whole pool).
func _objective_ids() -> Array[String]:
	var lvl = _level.get("level") if _level else null
	if lvl != null and lvl.has_method("objective_ids"):
		return lvl.objective_ids()
	return []


func _level_id() -> String:
	var id = _level.get("level_id") if _level else null
	return id if id is String else DEFAULT_LEVEL_ID


# --- Received on peers -------------------------------------------------------------

@rpc("authority", "call_remote", "reliable")
func _receive_role(payload: Dictionary) -> void:
	my_role = str(payload.role)
	my_objective = str(payload.get("objective_id", ""))
	if Network.dev_log_positions:
		print("[roles] my role: %s %s" % [payload.role, payload.objective_id])
	role_received.emit(payload.role, payload.objective_id, payload.task_lines)


@rpc("authority", "call_remote", "reliable")
func _receive_payout(result: Dictionary) -> void:
	# Capped by this peer's own loaded level (QA, gb-grand: the Head Office's
	# $50,000 isn't a bad host's licence to pay that on the Branch Office).
	var pacing: Dictionary = _level.level_pacing() if _level != null and _level.has_method("level_pacing") else {}
	var summary := Profile.apply_heist(result, int(Pacing.value(pacing, "max_payout", Progression.MAX_PAYOUT)))
	if Network.dev_log_positions:
		print("[roles] payout: $%d +%d XP rank %d -> %d" % [summary.total, summary.xp, summary.rank_before, summary.rank_after])
	payout_received.emit(summary)


@rpc("authority", "call_local", "reliable")
func _show_reveal(reveal: Dictionary) -> void:
	if Network.dev_log_positions:
		print("[roles] reveal: %s" % reveal)
	reveal_received.emit(reveal)
