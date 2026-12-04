extends GutTest
## The van's route board (#466, vault-routes spec section 5 and A6, A9): the
## decision rule; votes move; the host's lock wins and stops the vote; the
## heist starting locks the votes' pick; the steps are listed only at the van;
## no board off the Grand Bank; Play again keeps the route, a new layout clears it.

const HeistScript := preload("res://scripts/gameplay/heist.gd")

var heist
var board: RouteBoard


func before_all() -> void:
	heist = HeistScript.new()
	add_child(heist)
	var players := Node3D.new()
	add_child(players)
	heist.players_root = players
	for id in [multiplayer.get_unique_id(), 2, 3]:
		var p := Node3D.new()
		p.name = str(id)
		players.add_child(p)
		p.global_position = Vector3(40, 0, 40)
	heist._swap_level("grand_bank")
	board = heist.get_node("RouteBoard")


func after_all() -> void:
	var players: Node = heist.players_root
	remove_child(heist)
	heist.free()
	players.free()
	await wait_physics_frames(2)


func before_each() -> void:
	heist.reset_state()
	board.chosen = -1
	board.votes = {}


func test_decide() -> void:
	assert_eq(RouteBoard.decide({2: 1, 3: 1, 1: 0}, 0), 1, "most votes")
	assert_eq(RouteBoard.decide({2: 1, 1: 0}, 0), 0, "a tie: the host's vote")
	assert_eq(RouteBoard.decide({2: 1, 3: 2}, -1), 1, "a tie without the host: the first card")
	assert_eq(RouteBoard.decide({}, -1), 0, "nobody voted: card 1")


func test_vote_moves() -> void:
	board.vote(2, 0)
	board.vote(2, 2)
	assert_eq(board.votes, {2: 2}, "one vote, on the last card")
	assert_eq(board.get_interaction("route_card_2", 2).prompt, "You voted for The Circus")
	assert_eq(board.get_interaction("route_card_0", 2), {"prompt": "Vote for The Smooth Talk", "time": 0.0})


func test_host_lock_wins() -> void:
	board.vote(2, 0)
	board.vote(3, 0)
	board.request_interact("route_card_2")  # the host votes...
	assert_eq(board.votes.get(1), 2)
	assert_eq(board.get_interaction("route_card_2", 1), {"prompt": "Lock in The Circus", "time": 1.0})
	board.request_interact("route_card_2")  # ...and holds E on it
	assert_eq(board.chosen, 2, "the host decides")
	assert_eq(board.chosen_route().id, "circus")
	board.vote(2, 1)
	assert_eq(board.votes.get(2), 0, "locked: no more votes")
	assert_eq(board.get_interaction("route_card_1", 2), {})


func test_departure_locks() -> void:
	board.vote(2, 1)
	board.vote(3, 1)
	board.vote(1, 0)
	heist.start_heist()
	assert_eq(board.chosen, 1, "nobody locked it: the votes decide when the heist starts")


func test_lists_only_while_riding() -> void:
	assert_true(board.lists_steps())
	assert_string_contains(board.card_text(0), "1. Walk in the front door as customers")
	assert_string_contains(board.card_text(1), "The Quiet Professional")
	heist.start_heist()
	assert_false(board.lists_steps())
	assert_false(board.card_text(0).contains("Walk in the front door"), "the steps are gone")
	assert_string_contains(board.card_text(0), "Memorised it? Good.")
	assert_string_contains(board.card_text(0), "THIS ONE", "the chosen card's stamp")
	assert_eq(board.get_interaction("route_card_1", 1), {}, "no voting once the heist runs")


func test_spectator_has_no_vote() -> void:
	assert_eq(board.get_interaction("route_card_0", 99), {})


func test_play_again_keeps_route() -> void:
	board.lock(1)
	heist.reset_state()
	board._forget_stale()
	assert_eq(board.chosen, 1, "same layout: same route")
	heist.layout_seed = 2
	heist._swap_level("grand_bank")
	board._forget_stale()
	assert_eq(board.chosen, -1, "a new layout: choose again")
	assert_eq(board.votes, {})
	heist.layout_seed = 0
	heist._swap_level("grand_bank")


func test_not_on_branch_office() -> void:
	heist._swap_level("bank")
	assert_false(board.enabled())
	assert_eq(board.get_interaction("route_card_0", 1), {})
	board.on_departure()
	assert_eq(board.chosen, -1)
	heist._swap_level("grand_bank")
