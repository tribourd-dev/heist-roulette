extends GutTest
## Vault routes, spec section 10 (#579): the acceptance criteria that no other
## test proves end to end.
## A7: the route line follows a step within 0.5 s on a client (the rates add up).
## A10: reading the manual on the real player: 60% walking speed and no
##   interact prompt (no interact, throw, fire or takedown: controls are off).
## A11: a guard who sees the loose manual walks the navmesh to it and takes it
##   to the lost-property tray within 30 s of game time.

const HeistScript := preload("res://scripts/gameplay/heist.gd")
const NetUtil := preload("res://scripts/net_util.gd")
const PLAYER_SCENE := preload("res://scenes/player.tscn")
## A11's limit (game seconds), and how much faster than real time the test runs it.
const FETCH_LIMIT := 30.0
const SPEEDUP := 3.0

var heist
var lvl: GrandBankLevel


func before_all() -> void:
	heist = HeistScript.new()
	add_child(heist)
	var players := Node3D.new()
	add_child(players)
	heist.players_root = players
	heist._swap_level("grand_bank")
	lvl = heist.level


func after_all() -> void:
	Engine.time_scale = 1.0
	Network.dev_bot = false
	var players: Node = heist.players_root
	remove_child(heist)
	heist.free()
	players.free()
	await wait_physics_frames(2)


func before_each() -> void:
	heist.reset_state()
	heist.start_heist()
	heist.unmasked_ids = PackedInt32Array()


# --- A7 ---------------------------------------------------------------------------------------

func test_a7_route_line_within_half_a_second() -> void:
	# Worst case on a client: the host's check, the state sync, the HUD line's
	# refresh, plus 0.1 s of network for a 100 ms ping.
	var worst := 1.0 / GBRouteTracker.CHECK_HZ + NetUtil.STATE_EVERY + 1.0 / RouteLine.REFRESH_HZ + 0.1
	assert_lte(worst, 0.5, "the route line's worst case on a client: %.3f s" % worst)


# --- A10 --------------------------------------------------------------------------------------

func _player() -> CharacterBody3D:
	var p: CharacterBody3D = PLAYER_SCENE.instantiate()
	p.name = str(multiplayer.get_unique_id())
	heist.players_root.add_child(p)
	return p


func _walked(p: CharacterBody3D, frames: int) -> float:
	var start := p.global_position
	for i in frames:
		p._physics_process(1.0 / 60.0)
	return Vector2(p.global_position.x - start.x, p.global_position.z - start.z).length()


func test_a10_reading_slows_and_locks_actions() -> void:
	var p := _player()
	var id := p.name.to_int()
	var m := ManualItem.of(heist)
	Network.dev_bot = true  # walks forward by itself
	await wait_physics_frames(3)  # the heist puts a new player where it spawns them: after that
	p.global_position = Vector3(0, 0.1, 30)  # the street: flat and clear
	_walked(p, 10)  # up to speed
	var free := _walked(p, 30)
	m.carried_by = id
	m.set_reading(id, true)
	assert_true(ManualItem.reading_by(heist, id))
	p.global_position = Vector3(0, 0.1, 30)
	_walked(p, 10)
	var reading := _walked(p, 30)
	gut.p("A10 walked free %.3f m, reading %.3f m" % [free, reading])
	assert_gt(free, 0.1, "walks when free")
	assert_almost_eq(reading / free, ManualItem.READ_SPEED, 0.08, "reading: %.0f%% of walking speed" % (100.0 * reading / free))
	# Beside a tool on the rack: no prompt while reading (no interact, throw or fire).
	Network.dev_bot = false
	var drill: Node3D = heist.get_tools()[0]
	p.global_position = drill.global_position + Vector3(0.6, -0.4, 0)
	p._physics_process(1.0 / 60.0)
	assert_eq(p.interact_prompt, "", "reading: no prompt, controls off")
	m.set_reading(id, false)
	m.carried_by = 0
	heist.players_root.remove_child(p)
	p.free()


# --- A11 --------------------------------------------------------------------------------------

func test_a11_guard_fetches_the_manual_within_30s() -> void:
	var m := ManualItem.of(heist)
	var watch := ManualWatch.of(heist)
	# A crew member out on the street, so crew-size scaling keeps guards on duty.
	var crew := Node3D.new()
	crew.name = str(multiplayer.get_unique_id())
	heist.players_root.add_child(crew)
	crew.global_position = Vector3(40, 0, 40)
	heist.reset_state()
	heist.start_heist()
	await wait_physics_frames(3)
	var g: Node3D = null
	for n in lvl.guards:
		if g == null and is_instance_valid(n) and not n.is_out() and n.global_position.y > -5.0 and n.global_position.y < 1.0:
			g = n
	assert_not_null(g, "a guard on duty on the ground floor")
	var tray := lvl.to_global(GBRoomRoles.spot(lvl, "SEC"))
	# Loose on the floor 5 m from him, on the navmesh, where he's looking.
	var map: RID = await NavSettle.own_map(lvl)
	var want := g.global_position + Vector3(0, 0, -5)
	var at := Vector3.ZERO
	for i in 300:
		at = NavigationServer3D.map_get_closest_point(map, want)
		if NavigationServer3D.map_get_iteration_id(map) > 0 and at.distance_to(want) < 1.0:
			break
		await get_tree().physics_frame
	assert_lt(at.distance_to(want), 1.0, "the navmesh answers near him")
	g.look_at(Vector3(at.x, g.global_position.y + 1.6, at.z) + Vector3(0, 0, -0.01))
	m.carried_by = 0
	m.global_position = at + Vector3(0, ManualItem.REST_HEIGHT, 0)
	gut.p("A11 %s at %s, the book at %s" % [g.name, g.global_position, at])
	var fetched_by: Array[String] = []  # a lambda captures an Array by reference
	heist.heist_event.connect(func(kind: String, data: Dictionary) -> void:
		if kind == "manual_confiscated":
			fetched_by.append(str(data.get("guard", ""))))
	Engine.time_scale = SPEEDUP
	var t := 0.0
	while t < FETCH_LIMIT:
		await get_tree().physics_frame
		t += Engine.time_scale / Engine.physics_ticks_per_second  # a scaled tick is that much game time
		if Vector2(m.global_position.x - tray.x, m.global_position.z - tray.z).length() < 0.2:
			break
	Engine.time_scale = 1.0
	gut.p("A11 on the tray after %.2f game s (fetched by %s)" % [t, fetched_by])
	assert_lt(Vector2(m.global_position.x - tray.x, m.global_position.z - tray.z).length(), 0.2,
		"on the tray after %.1f game s (limit %d)" % [t, int(FETCH_LIMIT)])
	assert_lt(t, FETCH_LIMIT, "fetched in %.1f s" % t)
	assert_null(watch.fetcher, "done")
	assert_eq(fetched_by.size(), 1, "a guard handed it in")
	heist.players_root.remove_child(crew)
	crew.free()
	NavigationServer3D.free_rid(map)
