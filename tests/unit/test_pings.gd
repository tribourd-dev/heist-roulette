extends GutTest
## Ping / mark (#275): what a ping says, the 2-per-player cap, the 8 s life, the
## host's rate limit and line-of-sight check, and where the marker is drawn.

const PingsScript := preload("res://scripts/gameplay/pings.gd")
const MarkerScript := preload("res://scripts/ui/ping_marker.gd")
const LootScript := preload("res://scripts/gameplay/loot_bag.gd")
const ToolScript := preload("res://scripts/gameplay/tool_item.gd")
const FakeHeist := preload("res://tests/unit/fake_ping_heist.gd")


func _kind(node: Node, guards := [], civs := [], cams := [], obstacles := []) -> String:
	return PingsScript.kind_of(node, guards, civs, cams, obstacles)


func test_classifies_what_was_hit() -> void:
	var guard: Node3D = autofree(Node3D.new())
	var civ: Node3D = autofree(Node3D.new())
	var cam: Node3D = autofree(Node3D.new())
	var door: Node3D = autofree(Node3D.new())
	var wall: Node3D = autofree(Node3D.new())
	assert_eq(_kind(guard, [guard]), "guard")
	assert_eq(_kind(civ, [], [civ]), "civilian")
	assert_eq(_kind(cam, [], [], [cam]), "camera")
	assert_eq(_kind(door, [], [], [], [door]), "obstacle")
	assert_eq(_kind(wall, [guard], [civ], [cam], [door]), "spot", "nothing in particular")
	assert_eq(_kind(null), "spot")


func test_loot_and_tools() -> void:
	var bag: Node = autofree(LootScript.new())
	var tool: Node = autofree(ToolScript.new())
	assert_eq(_kind(bag), "loot")
	assert_eq(_kind(tool), "tool", "a tool isn't loot")


func test_a_part_of_a_guard_is_the_guard() -> void:
	var guard := Node3D.new()
	var hitbox := Node3D.new()
	guard.add_child(hitbox)
	autofree(guard)
	assert_eq(_kind(hitbox, [guard]), "guard")


func _ping(peer: int, id: int) -> Dictionary:
	return {"id": id, "peer": peer, "pos": Vector3.ZERO, "kind": "spot", "path": "", "t": 0.0}


func test_a_third_ping_replaces_the_oldest() -> void:
	var list := []
	for i in 3:
		list = PingsScript.with_ping(list, _ping(5, i))
	assert_eq(list.size(), 2)
	assert_eq(list.map(func(p: Dictionary) -> int: return p.id), [1, 2], "the oldest went")


func test_the_cap_is_per_player() -> void:
	var list := []
	list = PingsScript.with_ping(list, _ping(5, 1))
	list = PingsScript.with_ping(list, _ping(5, 2))
	list = PingsScript.with_ping(list, _ping(7, 3))
	list = PingsScript.with_ping(list, _ping(7, 4))
	assert_eq(list.size(), 4, "two each")


func test_pings_fade_and_expire_after_eight_seconds() -> void:
	var p := _ping(5, 1)
	p.t = 10.0
	assert_eq(PingsScript.without_expired([p], 17.9).size(), 1)
	assert_eq(PingsScript.without_expired([p], 18.0).size(), 0)
	assert_eq(PingsScript.alpha_at(2.0), 1.0)
	assert_almost_eq(PingsScript.alpha_at(7.5), 0.5, 0.001, "fades over the last second")


func test_rate_limit_half_a_second_per_peer() -> void:
	var last := {5: 10.0}
	assert_false(PingsScript.rate_ok(last, 5, 10.4))
	assert_true(PingsScript.rate_ok(last, 5, 10.5))
	assert_true(PingsScript.rate_ok(last, 7, 10.1), "someone else isn't limited by it")


func test_labels_are_translatable_and_named() -> void:
	assert_eq(PingsScript.label("Ace", "guard"), "Ace: Guard")
	assert_eq(PingsScript.label("Ace", "nonsense"), "Ace: Go here")
	for k: String in PingsScript.KINDS:
		assert_true(PingsScript.KINDS[k].has("text"), k)


func test_host_refuses_a_ping_through_a_wall() -> void:
	var pings: Node = PingsScript.new()
	add_child_autofree(pings)
	var body := CharacterBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = CapsuleShape3D.new()
	body.add_child(shape)
	add_child_autofree(body)
	var wall := StaticBody3D.new()
	var ws := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(10, 6, 0.3)
	ws.shape = box
	wall.add_child(ws)
	wall.position = Vector3(0, 1, -5)
	add_child_autofree(wall)
	await wait_physics_frames(2)
	assert_true(pings._can_see(body, Vector3(3, 1, -3), null), "in the open")
	assert_false(pings._can_see(body, Vector3(0, 1, -10), null), "behind the wall")
	assert_true(pings._can_see(body, Vector3(0, 1, -4.86), null), "a spot on the wall itself")
	assert_true(pings._can_see(body, Vector3(0, 1, -5.0), wall), "the wall as the target")


func test_marker_on_screen_stays_put() -> void:
	var at: Dictionary = MarkerScript.place(Vector2(400, 300), false, Vector2(1280, 720))
	assert_true(at.on_screen)
	assert_eq(at.pos, Vector2(400, 300))


func test_marker_off_screen_clamps_to_the_edge() -> void:
	var at: Dictionary = MarkerScript.place(Vector2(3000, 360), false, Vector2(1280, 720))
	assert_false(at.on_screen)
	assert_almost_eq(at.pos.x, 1280.0 - MarkerScript.EDGE, 0.01, "right edge")
	assert_almost_eq(at.angle, 0.0, 0.01, "points right")


func test_marker_behind_points_the_other_way() -> void:
	var at: Dictionary = MarkerScript.place(Vector2(900, 360), true, Vector2(1280, 720))
	assert_false(at.on_screen, "behind is never on screen")
	assert_lt(at.pos.x, 640.0, "projected right while behind: turn left")
	var screen := Vector2(853, 480)  # UI scale 1.5
	var edge: Dictionary = MarkerScript.place(Vector2(-50, 600), false, screen)
	assert_true(Rect2(Vector2.ZERO, screen).has_point(edge.pos), "inside the screen at UI scale 1.5")


## A host with one player (peer 1, the host's own) at the origin, a guard 6 m
## ahead and a wall 10 m ahead.
func _host() -> Dictionary:
	var heist: Node = FakeHeist.new()
	var level := FakeHeist.FakeLevel.new()
	heist.level = level
	add_child_autofree(heist)
	heist.add_child(level)
	level.name = "Level"
	var body := CharacterBody3D.new()
	var cs := CollisionShape3D.new()
	cs.shape = CapsuleShape3D.new()
	body.add_child(cs)
	level.add_child(body)
	heist.players[1] = body
	var guard := Node3D.new()
	guard.name = "GuardA"
	guard.position = Vector3(0, 0, -6)
	level.add_child(guard)
	level.guards.append(guard)
	var wall := StaticBody3D.new()
	var ws := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(10, 6, 0.3)
	ws.shape = box
	wall.add_child(ws)
	wall.position = Vector3(0, 1, -10)
	level.add_child(wall)
	var hidden := Node3D.new()  # a guard just behind the wall
	hidden.name = "GuardB"
	hidden.position = Vector3(0, 0, -11)
	level.add_child(hidden)
	level.guards.append(hidden)
	var tool: Node3D = ToolScript.new()  # the van rack's tools hang off the heist, not the level
	tool.name = "Tool_drill"
	tool.position = Vector3(3, 1, -2)
	heist.add_child(tool)
	var pings: Node = PingsScript.new()
	add_child_autofree(pings)
	await wait_physics_frames(2)
	return {"heist": heist, "level": level, "pings": pings}


func test_host_accepts_classifies_and_rate_limits() -> void:
	var h := await _host()
	var pings: Node = h.pings
	pings.request_ping("Level/GuardA", Vector3(0, 1.2, -6))
	assert_eq(pings.live.size(), 1)
	assert_eq(pings.live[0].kind, "guard", "the host classifies it itself")
	pings.request_ping("", Vector3(1, 0, -3))
	assert_eq(pings.live.size(), 1, "a second ping inside 0.5 s is dropped")


func test_host_refuses_bad_pings() -> void:
	var h := await _host()
	var pings: Node = h.pings
	var tries := [["", Vector3(0, 1, -14), "behind the wall"],
		["Level/GuardA", Vector3(4, 1, -2), "the named guard isn't near that point"],
		["../../Somewhere", Vector3(0, 1, -3), "no paths out of the heist"],
		["", Vector3(0, 0.5, -90), "out of range"],
		["", Vector3(NAN, 1, -3), "not a number"],
		["Level/GuardB", Vector3(0, 1, -9.84), "a guard behind a wall, via a visible point on it"]]
	for t: Array in tries:
		pings._last_ping.clear()  # each on its own (refused requests are rate-limited too)
		pings.request_ping(t[0], t[1])
		assert_eq(pings.live.size(), 0, t[2])


func test_spectators_cant_ping() -> void:
	var h := await _host()
	h.heist.players.erase(1)  # no body: a spectator
	h.pings.request_ping("", Vector3(1, 0, -3))
	assert_eq(h.pings.live.size(), 0)


func test_marker_before_layout_is_safe() -> void:
	var at: Dictionary = MarkerScript.place(Vector2(10, 10), false, Vector2.ZERO)
	assert_false(at.on_screen, "no size yet: nothing drawn on screen")


func test_refused_requests_count_toward_the_rate_limit() -> void:
	var h := await _host()
	h.pings.request_ping("", Vector3(0, 1, -14))  # refused: behind the wall
	h.pings.request_ping("", Vector3(1, 0, -3))  # fine, but too soon after
	assert_eq(h.pings.live.size(), 0)


func test_a_tool_on_the_van_rack_is_a_tool_ping() -> void:
	var h := await _host()
	h.pings.request_ping("Tool_drill", Vector3(3, 1, -2))
	assert_eq(h.pings.live.size(), 1)
	assert_eq(h.pings.live[0].kind, "tool")


func test_pings_of_a_player_who_left_go() -> void:
	var pings: Node = PingsScript.new()
	add_child_autofree(pings)
	pings.live = [_ping(5, 1), _ping(7, 2)]
	pings.drop_peer(5)
	assert_eq(pings.live.size(), 1)
	assert_eq(pings.live[0].peer, 7)


func test_a_new_layout_clears_the_pings() -> void:
	var h := await _host()
	h.pings.request_ping("Level/GuardA", Vector3(0, 1.2, -6))
	assert_eq(h.pings.visible_pings().size(), 1)
	var fresh := FakeHeist.FakeLevel.new()
	h.heist.add_child(fresh)
	h.heist.level = fresh  # Play again built a new level
	assert_eq(h.pings.visible_pings().size(), 0)


func test_the_marker_follows_its_guard() -> void:
	var h := await _host()
	h.pings.request_ping("Level/GuardA", Vector3(0, 1.2, -6))
	h.level.guards[0].position = Vector3(2, 0, -7)
	var v: Array = h.pings.visible_pings()
	assert_eq(v[0].pos, Vector3(2, 2, -7), "over his head, where he is now")
