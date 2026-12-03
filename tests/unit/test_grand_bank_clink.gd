extends GutTest
## Grand Bank stage 3 (#353): the Clink (a caught player is jailed, a friend
## frees them), the wider Staff Court, and 2b's leftovers: the frieze's name,
## the yard's truck and pallets, the pigeons, the van's brief board backing.

const HeistScript := preload("res://scripts/gameplay/heist.gd")
const ONE := 3.7

var heist
var lvl: GrandBankLevel
var me: Node3D
var friend: Node3D


func before_all() -> void:
	heist = HeistScript.new()
	add_child(heist)
	var players := Node3D.new()
	add_child(players)
	heist.players_root = players
	me = Node3D.new()
	me.name = str(multiplayer.get_unique_id())
	players.add_child(me)
	friend = Node3D.new()
	friend.name = "2"
	players.add_child(friend)
	heist._swap_level("grand_bank")
	lvl = heist.level


func after_all() -> void:
	var players: Node = heist.players_root
	remove_child(heist)
	heist.free()
	players.free()
	await wait_physics_frames(2)


func before_each() -> void:
	heist.reset_state()
	me.global_position = Vector3(40, 0, 40)
	friend.global_position = Vector3(0, 0, -10)
	heist.start_heist()
	heist.unmasked_ids = PackedInt32Array()
	for t in heist.get_tools():
		t.carried_by = 0


func _id() -> int:
	return me.name.to_int()


func _hold(tool_id: String) -> void:
	for t in heist.get_tools():
		if t.tool_id == tool_id:
			t.carried_by = _id()
			return


func test_a_caught_player_goes_to_the_clink_and_a_friend_frees_them() -> void:
	var clink: GBClink = lvl.clink
	heist.cuff(2)
	assert_true(heist.is_cuffed(2))
	clink.step(1.0)
	assert_false(clink.is_jailed(2), "not straight away")
	clink.step(GBClink.CLINK_DELAY)
	assert_true(clink.is_jailed(2), "marched off to the Clink")
	assert_almost_eq(friend.global_position.y, ONE, 0.2, "on the first floor")
	assert_eq(GrandBankRooms.room_at(1, friend.global_position.x, friend.global_position.z), "CLK", "in the Clink")
	assert_eq(heist.banner_extras(2).size() > 0, true, "the prisoner is told how they'll get out")
	# The door, from the east corridor: lockpicks.
	var door: GBDoor = lvl.obstacles["clink_door"]
	assert_false(door.open)
	me.global_position = Vector3(15.0, ONE, -28)
	_hold("lockpicks")
	assert_eq(door.get_interaction("clink_door", _id()).get("prompt", ""), "Pick the lock")
	door.request_interact("clink_door")
	assert_true(door.open, "picked")
	# In, and free them.
	me.global_position = friend.global_position + Vector3(1.0, 0, 0)
	for t in heist.get_tools():
		t.carried_by = 0
	assert_eq(heist.get_interaction("player:2", _id()).get("prompt", ""), "Free teammate")
	heist.request_interact("player:2")
	assert_false(heist.is_cuffed(2), "freed")
	clink.step(0.1)
	assert_false(clink.is_jailed(2), "out of the Clink's books")
	door.reset()


func test_no_freeing_through_the_floor() -> void:
	heist.cuff(2)
	lvl.clink.step(GBClink.CLINK_DELAY + 0.1)
	assert_true(lvl.clink.is_jailed(2))
	me.global_position = Vector3(friend.global_position.x, 0, friend.global_position.z)  # right under the cell, in the bay
	heist.request_interact("player:2")
	assert_true(heist.is_cuffed(2), "a floor apart: nobody's freed")
	assert_ne(lvl.clink.free_spot(), friend.global_position, "the next prisoner gets another spot")
	heist.cuffed_ids = PackedInt32Array()
	lvl.clink.step(0.1)


func test_the_window_from_the_balcony() -> void:
	var w: Node3D = lvl.obstacles["clink_window"]
	assert_almost_eq(w.global_position.z, -27.0, 0.01, "on the wider court's north side")
	assert_eq(GrandBankRooms.room_at(1, 18, -26), "SCB", "the balcony outside it")
	assert_eq(GrandBankRooms.room_at(1, 18, -28), "CLK", "the Clink inside it")
	me.global_position = Vector3(18, ONE, -26)
	_hold("bolt_cutters")
	assert_eq(w.get_interaction("clink_window", _id()).get("prompt", ""), "Cut the chain")


func test_freed_before_the_march_stays_put() -> void:
	heist.cuff(2)
	heist.request_interact("player:2")  # too far: nothing
	friend.global_position = Vector3(0, 0, -10)
	me.global_position = Vector3(1, 0, -10)
	heist.request_interact("player:2")
	assert_false(heist.is_cuffed(2))
	lvl.clink.step(GBClink.CLINK_DELAY + 0.1)
	assert_false(lvl.clink.is_jailed(2), "freed on the spot: no Clink")


func test_staff_court_is_wider_and_still_joined_up() -> void:
	assert_eq(GrandBankRooms.STAFF_COURT.size, Vector2(6, 9), "about 9 m deep")
	assert_eq(GrandBankRooms.room_at(0, 19, -26), "STC", "the court took the car bay's south end")
	assert_eq(GrandBankRooms.room_at(0, 19, -28), "BAY")
	assert_eq(GrandBankRooms.room_at(2, 14, -26), "VPO", "the vice-presidents' offices keep a way round")
	assert_eq(GrandBankRooms.room_at(2, 21, -30), "TER", "the east terrace ladder's landing")


func test_the_frieze_names_the_bank() -> void:
	var l := lvl.get_node("FriezeName") as Label3D
	assert_not_null(l)
	assert_false(l.double_sided, "not mirrored from inside the pavilion")
	assert_gt(l.position.z, 3.5, "on the frieze's street face")


func test_the_yard_has_a_truck() -> void:
	var y: Node = lvl._nav.get_node_or_null("YardClutter")
	assert_not_null(y)
	assert_gt(y.get_child_count(), 3, "the truck, its cab and the pallets")


func test_running_through_pigeon_court_puts_the_pigeons_up() -> void:
	var p: GBPigeons = lvl.pigeons
	p.reset()
	var guard: Node3D = null
	for g in lvl.guards:
		if g.name == "GuardHall":
			guard = g
	var heard := []
	heist.noise_made.connect(func(at: Vector3, r: float, _w: bool) -> void: heard.append([at, r]), CONNECT_ONE_SHOT)
	me.global_position = Vector3(-17, 0, -21)
	p._physics_process(0.1)  # first look
	me.global_position = Vector3(-17, 0, -21.8)  # 8 m/s: running
	p._physics_process(0.1)
	assert_gte(p.flying, 0.0, "up they go")
	assert_eq(heard.size(), 1, "a noise")
	assert_eq(heard[0][1], GBPigeons.NOISE_RADIUS)
	p.reset()
	me.global_position = Vector3(-17, 0, -21)
	p._physics_process(0.1)
	me.global_position = Vector3(-17, 0, -21.3)  # 3 m/s: a walk
	p._physics_process(0.1)
	assert_lt(p.flying, 0.0, "walk through and they stay put")
	assert_not_null(guard)


## The dispatch van (#395) hangs the brief on its bulkhead, inside: the bulkhead
## is its backing (the old van's side board had a separate one).
func test_the_van_board_has_a_backing() -> void:
	var board := heist.get_node("BriefBoard") as Label3D
	assert_false(board.double_sided, "no mirrored text")
	assert_almost_eq(board.global_position.z, DispatchVan.REAR_Z + DispatchVan.BULKHEAD_Z, 0.05, "just in front of the bulkhead")
	assert_lt(absf(board.global_position.x), DispatchVan.INNER_X, "inside the van")
