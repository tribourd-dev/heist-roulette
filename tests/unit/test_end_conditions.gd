extends GutTest
## Unit tests for the saboteur-era end rules in heist.gd (#21): who counts as
## free / visible / catchable, who wins, the van needing loot, and the panel toggle.
## Uses the real bank with stand-in Roles and Restraints nodes.

const HeistScript := preload("res://scripts/gameplay/heist.gd")
const S := HeistScript.State
const HOST := 1
const A := 101
const B := 202


class FakeRoles extends Node:
	var saboteur := -1

	func _ready() -> void:
		add_to_group("roles")

	func saboteur_id() -> int:
		return saboteur


class FakeRestraints extends Node:
	var held: Array[int] = []
	var tied: Array[int] = []
	var actions := {}
	var held_by := {}
	var cleared := 0

	func clear_all() -> void:
		cleared += 1

	func _ready() -> void:
		add_to_group("restraints")

	func is_held(id: int) -> bool:
		return id in held

	func is_tied(id: int) -> bool:
		return id in tied


var heist
var roles: FakeRoles
var restraints: FakeRestraints


func before_each() -> void:
	roles = FakeRoles.new()
	add_child_autofree(roles)
	restraints = FakeRestraints.new()
	add_child_autofree(restraints)
	heist = HeistScript.new()
	add_child_autofree(heist)
	var players := Node3D.new()
	add_child_autofree(players)
	heist.players_root = players
	for id in [HOST, A, B]:
		var p := Node3D.new()
		p.name = str(id)
		players.add_child(p)
		p.position = Vector3(0, 0.1, 30)  # far from everything: nothing spots or catches them
	heist.reset_state()
	heist.start_heist()


func _ids(nodes: Array) -> Array[int]:
	var out: Array[int] = []
	for n in nodes:
		out.append(n.name.to_int())
	out.sort()
	return out


# --- Winner (pure) -------------------------------------------------------------------

func test_decide_winner() -> void:
	var w := func(state: int, saboteur: int, escaped: Array) -> String:
		return HeistScript.decide_winner({"state": state, "saboteur": saboteur, "escaped_ids": escaped})
	assert_eq(w.call(S.ESCAPED, -1, [HOST]), "none", "no saboteur: plain M2 result")
	assert_eq(w.call(S.FAILED, -1, []), "none")
	assert_eq(w.call(S.ESCAPED, B, [HOST, B]), "crew", "a non-saboteur got away")
	assert_eq(w.call(S.ESCAPED, B, [HOST]), "crew")
	assert_eq(w.call(S.FAILED, B, []), "none", "police / everyone down: the bank wins (#516)")
	assert_eq(w.call(S.ESCAPED, B, [B]), "none", "the van left with only the saboteur, no sting")


# --- Free / visible / catchable ------------------------------------------------------

func test_held_player_still_counts_as_free() -> void:
	restraints.held = [A]
	assert_eq(_ids(heist.get_free_players()), [HOST, A, B] as Array[int])
	assert_false(A in _ids(heist.get_catchable_players()), "guards don't chase a held player")


func test_tied_and_caught_players_are_not_free() -> void:
	restraints.tied = [A]
	heist.cuff(B)
	assert_eq(_ids(heist.get_free_players()), [HOST] as Array[int])


func test_tied_player_is_still_visible_but_not_catchable() -> void:
	restraints.tied = [A]
	heist.cuff(B)
	assert_eq(_ids(heist.get_visible_players()), [HOST, A] as Array[int], "caught players aren't spotted again")
	assert_eq(_ids(heist.get_catchable_players()), [HOST] as Array[int])


# --- End conditions -------------------------------------------------------------------

func test_the_bank_wins_when_every_non_saboteur_is_down() -> void:
	roles.saboteur = B
	watch_signals(heist)
	restraints.tied = [HOST]
	heist.cuff(A)
	heist._physics_process(0.016)
	assert_eq(heist.state, S.FAILED)
	assert_eq(get_signal_parameters(heist, "heist_ended")[0].winner, "none", "the bank wins, not the saboteur (#516)")


func test_crew_keeps_going_while_one_non_saboteur_is_free() -> void:
	roles.saboteur = B
	restraints.tied = [HOST]
	heist._physics_process(0.016)
	assert_eq(heist.state, S.CASING, "A is still free")


func test_without_saboteur_everyone_down_is_plain_failure() -> void:
	watch_signals(heist)
	restraints.tied = [HOST, A, B]
	heist._physics_process(0.016)
	assert_eq(heist.state, S.FAILED)
	assert_eq(get_signal_parameters(heist, "heist_ended")[0].winner, "none")


func test_saboteur_who_left_counts_as_no_saboteur() -> void:
	roles.saboteur = 999  # not in the game any more
	watch_signals(heist)
	restraints.tied = [HOST, A, B]
	heist._physics_process(0.016)
	assert_eq(get_signal_parameters(heist, "heist_ended")[0].winner, "none")


func test_police_timeout_with_saboteur_is_the_banks_win() -> void:
	roles.saboteur = A
	watch_signals(heist)
	heist.raise_alarm("test")
	heist.time_left = 0.0
	heist._physics_process(0.016)  # the police storm in (#226)...
	heist.assault_left = 0.0
	heist._physics_process(0.016)  # ...and seal the building: the bank wins (#516)
	assert_eq(get_signal_parameters(heist, "heist_ended")[0].winner, "none")


# --- Van and panel ----------------------------------------------------------------------

func test_van_refuses_without_secured_loot() -> void:
	var info: Dictionary = heist.get_interaction("van", A)
	assert_eq(info.get("prompt"), "Secure some loot first")
	assert_true(info.get("info_only", false), "nothing to hold E for")
	heist.cash = 2500
	assert_string_starts_with(heist.get_interaction("van", A).get("prompt", ""), "Leave in the van")


func test_panel_toggles_both_ways() -> void:
	for t in heist.get_tools():
		if t.tool_id == "laptop":
			t.carried_by = A  # the panel needs the laptop (#43)
	assert_eq(heist.get_interaction("panel", A).get("prompt"), "Disable security cameras")
	heist.cameras_on = false
	assert_eq(heist.get_interaction("panel", A).get("prompt"), "Turn security cameras back on")
