extends GutTest
## The bank's map (#575): one on the rack beside the manual on the Grand Bank
## only; it takes the hand; reading it is the holder's and the host's call (and
## it slows you like the manual); a hit folds and drops it; the holder leaving
## drops it; Play again puts it back; guards don't care about it. The view:
## the floor you're on, its rooms and their names, you on it, mirrored layouts.

const HeistScript := preload("res://scripts/gameplay/heist.gd")

var heist
var lvl: GrandBankLevel
var me: Node3D
var m: MapItem
var events: Array = []


func before_all() -> void:
	heist = HeistScript.new()
	add_child(heist)
	var players := Node3D.new()
	add_child(players)
	heist.players_root = players
	me = Node3D.new()
	me.name = str(multiplayer.get_unique_id())
	players.add_child(me)
	heist._swap_level("grand_bank")
	lvl = heist.level
	for n in heist.get_guards() + heist.get_civilians() + heist._cameras:
		n.process_mode = Node.PROCESS_MODE_DISABLED
	m = MapItem.of(heist)
	heist.heist_event.connect(func(kind: String, data: Dictionary) -> void: events.append([kind, data]))


func after_all() -> void:
	var players: Node = heist.players_root
	remove_child(heist)
	heist.free()
	players.free()
	await wait_physics_frames(2)


func before_each() -> void:
	heist.reset_state()
	heist.start_heist()
	heist.unmasked_ids = PackedInt32Array()
	me.global_position = Vector3(40, 0, 40)
	events.clear()


func _id() -> int:
	return me.name.to_int()


func _kinds() -> Array:
	return events.map(func(e: Array) -> String: return e[0])


func test_one_beside_the_manual() -> void:
	var maps: Array = heist.get_items().filter(func(it) -> bool: return it is MapItem)
	assert_eq(maps.size(), 1, "one map")
	var book := ManualItem.of(heist)
	assert_not_null(book)
	assert_eq(m.position, book.position + MapItem.RACK_OFFSET, "beside the manual")
	assert_gt(m.position.distance_to(book.position), 0.3, "not on top of it")
	for t in heist.get_tools():
		assert_gt((t.home as Vector3).distance_to(m.home), 0.3, "clear of %s" % t.name)
	assert_eq(m.item_kind, "map")
	assert_eq(m.get_parent(), heist.level, "the level's (its sync waits for a client's build)")


func test_takes_the_hand() -> void:
	m.carried_by = _id()
	assert_eq(heist.carried_item(_id()), m)
	var drill = heist.get_tools()[0]
	me.global_position = drill.global_position
	assert_eq(heist.get_interaction("item:" + drill.name, _id()), {}, "a full hand: no tool on top")
	m.carried_by = 0


func test_reading_is_the_holders() -> void:
	m.set_reading(_id(), true)
	assert_false(m.reading, "not holding it: can't read it")
	m.carried_by = _id()
	m.set_reading(_id(), true)
	assert_true(m.reading)
	assert_true(MapItem.reading_by(heist, _id()))
	assert_false(ManualItem.reading_by(heist, _id()), "the map, not the book")
	assert_eq(MapItem.READ_SPEED, 0.6)
	assert_true("map_read" in _kinds())
	m.set_reading(_id(), false)
	assert_false(m.reading)
	assert_true("map_shut" in _kinds())
	m.carried_by = 0


func test_hit_folds_and_drops() -> void:
	m.carried_by = _id()
	m.set_reading(_id(), true)
	heist.cuff(_id())
	m._physics_process(0.0)
	assert_false(m.reading, "it folds")
	assert_eq(m.carried_by, 0, "and drops")


func test_drops_when_carrier_leaves() -> void:
	m.carried_by = 77
	m.reading = true
	m._physics_process(0.0)
	assert_eq(m.carried_by, 0)
	assert_false(m.reading)


func test_play_again_returns_it() -> void:
	m.global_position = Vector3(5, 0.3, -5)
	heist.reset_state()
	assert_eq(m.position, m.home, "back on the rack")
	assert_false(m.reading)


func test_a_tourist_may_read_it() -> void:
	heist.unmasked_ids = PackedInt32Array([_id()])
	m.carried_by = _id()
	m.set_reading(_id(), true)
	assert_true(m.reading, "unmasked, a customer with a map")
	m.set_reading(_id(), false)
	m.carried_by = 0


func test_not_on_branch_office() -> void:
	heist._swap_level("bank")
	assert_null(MapItem.of(heist), "no room plan, no map")
	heist._swap_level("grand_bank")
	lvl = heist.level
	m = MapItem.of(heist)
	assert_not_null(m)
	for n in heist.get_guards() + heist.get_civilians() + heist._cameras:
		n.process_mode = Node.PROCESS_MODE_DISABLED


# --- The view ---------------------------------------------------------------------------------

func test_every_floor_has_named_rooms() -> void:
	for k in range(GrandBankRooms.LOWEST, GrandBankRooms.HIGHEST + 1):
		var named := GrandBankRooms.rooms_on(k).filter(func(r: Dictionary) -> bool: return r.kind == GrandBankRooms.ROOM)
		assert_gt(named.size(), 0, "floor %d has rooms to name" % k)
		assert_true(k + 2 < GBLandmarks.LEVELS.size(), "floor %d has a name" % k)


func test_floor_follows_you() -> void:
	assert_eq(MapView.floor_of(0.1), 0)
	assert_eq(MapView.floor_of(-7.3), -2)
	assert_eq(MapView.floor_of(7.5), 2)
	assert_eq(MapView.floor_of(50.0), GrandBankRooms.HIGHEST, "clamped to the plan")


func test_plan_maps_onto_the_sheet() -> void:
	var sheet := Rect2(100, 50, 56 * 10 + MapView.PAD * 2.0, 58 * 10 + MapView.PAD * 2.0 + MapView.TITLE_H)
	var plan := GrandBankRooms.PLAN
	assert_eq(MapView.to_screen(plan.position, sheet), sheet.position + Vector2(MapView.PAD, MapView.PAD + MapView.TITLE_H), "north-west corner")
	var se := MapView.to_screen(plan.end, sheet)
	assert_almost_eq(se.x, sheet.end.x - MapView.PAD, 0.01, "east edge")
	assert_almost_eq(se.y, sheet.end.y - MapView.PAD, 0.01, "south edge")
	assert_lt(MapView.to_screen(Vector2(0, -40), sheet).y, MapView.to_screen(Vector2(0, 0), sheet).y, "north (-z) is up")


func test_mirror_flips_rooms() -> void:
	var r := Rect2(12, -12, 16, 12)
	assert_eq(MapView.plan_rect(r, false), r)
	assert_eq(MapView.plan_rect(r, true), Rect2(-28, -12, 16, 12), "a mirrored layout: x flips")


func test_names_fit_or_fall_back() -> void:
	var font := ThemeDB.fallback_font
	var one: Array = MapView.fit_name(font, "Vault", "VLT", 200.0, 40.0)
	assert_eq(one[0], ["Vault"], "room to spare: one line")
	var two: Array = MapView.fit_name(font, "Safe-deposit reception hall", "SDR", 110.0, 60.0)
	assert_eq((two[0] as Array).size(), 2, "too wide for one line: two")
	var code: Array = MapView.fit_name(font, "Safe-deposit reception hall", "SDR", 20.0, 10.0)
	assert_eq(code[0], ["SDR"], "a tiny room: its code")


func test_view_shows_only_while_reading() -> void:
	var view := MapView.new()
	view.size = Vector2(1280, 720)
	add_child_autofree(view)
	view._process(0.0)
	assert_false(view.visible, "folded: nothing on screen")
	m.carried_by = _id()
	m.set_reading(_id(), true)
	me.global_position = Vector3(0, 0.1, -10)
	view._process(0.0)
	assert_true(view.visible, "unfolded: the plan")
	var sheet := view.sheet_rect(Vector2(1280, 720))
	assert_gt(sheet.position.x, 1280 * 0.4, "on the right of the screen")
	assert_lt(sheet.size.y, 720.0)
	m.set_reading(_id(), false)
	m.carried_by = 0
	view._process(0.0)
	assert_false(view.visible)
