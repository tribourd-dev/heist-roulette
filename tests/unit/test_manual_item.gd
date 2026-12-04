extends GutTest
## Heisting for Dummies (#469, #470; vault-routes spec section 6, A9-A11): one
## on the rack on the Grand Bank only; it takes the hand; reading it is the
## holder's and the host's call; a hit (caught here) shuts and drops it; the
## page lists the route; the holder leaving drops it; Play again puts it back.
## Guards: a calm guard who sees it loose takes it to the lost-property tray and
## everyone is on their toes for a minute; a held book is left alone; reading
## it unmasked is trespassing; nobody bothers with books in the alarm.

const HeistScript := preload("res://scripts/gameplay/heist.gd")

var heist
var lvl: GrandBankLevel
var me: Node3D
var m: ManualItem
var watch: ManualWatch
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
		n.process_mode = Node.PROCESS_MODE_DISABLED  # the tests step what they need
	m = ManualItem.of(heist)
	watch = ManualWatch.of(heist)
	watch.process_mode = Node.PROCESS_MODE_DISABLED
	heist.heist_event.connect(func(kind: String, data: Dictionary) -> void: events.append([kind, data]))


func after_all() -> void:
	var players: Node = heist.players_root
	remove_child(heist)
	heist.free()
	players.free()
	await wait_physics_frames(2)


func before_each() -> void:
	heist.reset_state()
	watch.reset()
	heist.start_heist()
	heist.unmasked_ids = PackedInt32Array()
	me.global_position = Vector3(40, 0, 40)
	events.clear()


func _id() -> int:
	return me.name.to_int()


func _kinds() -> Array:
	return events.map(func(e: Array) -> String: return e[0])


func _guard(n: String) -> Node3D:
	for g in lvl.guards:
		if str(g.name) == n:
			return g
	return null


# --- The item (#469) -------------------------------------------------------------------------

func test_one_per_heist_on_grand_bank_only() -> void:
	var books: Array = heist.get_items().filter(func(it) -> bool: return it is ManualItem)
	assert_eq(books.size(), 1, "one manual")
	assert_eq(m.position, HeistScript.rack_slot(HeistScript.VAN_TOOLS.size()), "its own slot after the tools")
	assert_eq(m.item_kind, "manual")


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
	assert_eq(ManualItem.reader_of(heist), _id())
	assert_true(ManualItem.reading_by(heist, _id()))
	assert_eq(ManualItem.READ_SPEED, 0.6)
	assert_true("manual_read" in _kinds())
	m.set_reading(_id(), false)
	assert_false(m.reading)
	m.carried_by = 0


func test_hit_shuts_and_drops() -> void:
	m.carried_by = _id()
	m.set_reading(_id(), true)
	heist.cuff(_id())  # caught: the hand empties
	m._physics_process(0.0)
	assert_false(m.reading, "the book shuts")
	assert_eq(m.carried_by, 0, "and drops")


func test_page_lists_route() -> void:
	var steps := []
	for i in 10:
		steps.append({"id": "s%d" % i, "short": "Short %d" % i, "long": "Long step %d" % i, "room": "HAL", "layer": mini(i, 7), "done": {"kind": "escaped"}})
	var page := ManualView.page_text({"name": "The Smooth Talk", "steps": steps}, PackedInt32Array([0, 1]), PackedInt32Array([3]), 2)
	assert_string_contains(page, "Heisting for Dummies: The Complete Fictional Guide")
	assert_string_contains(page, "[s]1. Long step 0[/s]")
	assert_string_contains(page, "[s]2. Long step 1[/s]")
	assert_string_contains(page, "[b][bgcolor=#ffffffaa]3. Long step 2[/bgcolor][/b]", "the current step stands out")
	assert_string_contains(page, "4. Long step 3 (skipped)")
	assert_string_contains(page, "Chapter 3: Gates, and Why They Are Locked", "step 3 is layer 2's")
	assert_string_contains(page, "Over zero copies sold!")
	assert_string_contains(ManualView.page_text({}, PackedInt32Array(), PackedInt32Array(), 0), "No route chosen")


func test_manual_drops_when_carrier_leaves() -> void:
	m.carried_by = 77  # a peer with no body: gone
	m.reading = true
	m._physics_process(0.0)
	assert_eq(m.carried_by, 0)
	assert_false(m.reading)


func test_play_again_returns_it() -> void:
	m.global_position = Vector3(5, 0.3, -5)
	heist.reset_state()
	assert_eq(m.position, m.home, "back on the rack")
	assert_false(m.reading)


func test_chapters_exact() -> void:
	assert_eq(ManualItem.CHAPTERS, [
		"Heisting for Dummies: The Complete Fictional Guide",
		"Chapter 1: Getting In (Through the Door Is Fine)",
		"Chapter 2: Staff Only, and Other Suggestions",
		"Chapter 3: Gates, and Why They Are Locked",
		"Chapter 4: Time Is a Lock",
		"Chapter 5: Two Doors, One of You",
		"Chapter 6: The Big Round Door",
		"Chapter 7: Gold Is Heavy, Lift With Your Knees",
		"Chapter 8: Leaving (The Important Part)",
		"Over zero copies sold!",
	] as Array[String])
	assert_eq(ManualView.chapter_for(0), ManualItem.CHAPTERS[1])
	assert_eq(ManualView.chapter_for(7), ManualItem.CHAPTERS[8])


func test_not_on_branch_office() -> void:
	heist._swap_level("bank")
	assert_null(ManualItem.of(heist), "no routes, no manual")
	heist._swap_level("grand_bank")
	lvl = heist.level
	m = ManualItem.of(heist)
	watch = ManualWatch.of(heist)
	watch.process_mode = Node.PROCESS_MODE_DISABLED
	assert_eq(m.get_parent(), heist.level, "the book is the level's (its sync waits for a client's build)")
	assert_not_null(m)
	for n in heist.get_guards() + heist.get_civilians() + heist._cameras:
		n.process_mode = Node.PROCESS_MODE_DISABLED


# --- Guards (#470) ---------------------------------------------------------------------------

## The manual on the floor `d` m in front of the hall guard, who faces it.
func _drop_before(g: Node3D, d: float) -> Vector3:
	var at: Vector3 = g.global_position + Vector3(0, 0, -d)
	g.look_at(at + Vector3(0, 1.6, 0))
	m.carried_by = 0
	m.global_position = at + Vector3(0, ManualItem.REST_HEIGHT, 0)
	return at


func test_guard_takes_loose_manual() -> void:
	var g := _guard("GuardHall")
	g.global_position = lvl.to_global(lvl._m(Vector3(0, 0, -4)))
	var at := _drop_before(g, 6.0)
	await wait_physics_frames(1)
	watch.step(0.25)
	assert_eq(watch.fetcher, g, "he saw it")
	assert_true(g.is_investigating(), "and walks over")
	g.global_position = at + Vector3(0.5, 0, 0)
	watch.step(1.0)
	watch.step(1.1)
	var tray: Vector3 = lvl.to_global(GBRoomRoles.spot(lvl, "SEC"))
	assert_lt(Vector2(m.global_position.x - tray.x, m.global_position.z - tray.z).length(), 0.1, "on the lost-property tray")
	assert_true("manual_confiscated" in _kinds())
	assert_eq(watch.banner_lines(), PackedStringArray(["A guard found a copy of Heisting for Dummies!"]))
	assert_eq(lvl.banner_lines(_id()).has("A guard found a copy of Heisting for Dummies!"), true, "on everyone's banner")


func test_on_their_toes() -> void:
	watch.confiscate(_guard("GuardHall"))
	assert_eq(heist.guard_view_boost(), 1.2)
	watch.step(59.0)
	assert_eq(heist.guard_view_boost(), 1.2)
	watch.step(1.1)
	assert_eq(heist.guard_view_boost(), 1.0, "a minute later, back to normal")


func test_ignores_carried_manual() -> void:
	var g := _guard("GuardHall")
	g.global_position = lvl.to_global(lvl._m(Vector3(0, 0, -4)))
	_drop_before(g, 4.0)
	m.carried_by = _id()
	await wait_physics_frames(1)
	watch.step(0.25)
	assert_null(watch.fetcher, "a book in someone's hand is their business")
	m.carried_by = 0


func test_reading_unmasked_is_trespass() -> void:
	heist.unmasked_ids = PackedInt32Array([_id()])
	me.global_position = lvl.to_global(lvl._m(Vector3(0, 0, -10)))  # the public hall
	m.carried_by = _id()
	assert_eq(heist.spot_factor(me), 0.0, "a customer holding a book shut")
	m.set_reading(_id(), true)
	assert_true(m.reading, "a customer may read")
	assert_eq(heist.spot_factor(me), HeistScript.TRESPASS_RATE, "reading it in the hall draws attention")
	m.set_reading(_id(), false)
	m.carried_by = 0


func test_no_confiscation_in_alarm() -> void:
	var g := _guard("GuardHall")
	g.global_position = lvl.to_global(lvl._m(Vector3(0, 0, -4)))
	_drop_before(g, 4.0)
	heist.state = heist.State.ALARM
	await wait_physics_frames(1)
	watch.step(0.25)
	assert_null(watch.fetcher, "chasing people, not books")
