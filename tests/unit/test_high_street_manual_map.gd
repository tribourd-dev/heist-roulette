extends GutTest
## Heisting for Dummies and the map item on High Street (#609): a margin note
## for every High Street step, a room to photograph for each (the camera stands
## in it), chapters matched to High Street's layers; the map item is on the
## rack and the map draws High Street's floors, named, every room on the plan.

const HeistScript := preload("res://scripts/gameplay/heist.gd")


func _all_steps() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for t: Array in [HSVaultRoutes.CUSTOMER, HSVaultRoutes.NIGHT_SHIFT, HSVaultRoutes.FIRE_DRILL]:
		for slot: Array in t:
			for s: Dictionary in slot:
				out.append(s)
	return out


func test_a_note_and_a_photo_per_step() -> void:
	for s in _all_steps():
		assert_true(ManualNotes.NOTES.has(s.id), "a margin note for %s" % s.id)
		var room := ManualPhotos.room_of(String(s.room), HSRooms)
		assert_false(room.is_empty(), "a room to photograph for %s (%s)" % [s.id, s.room])
		var p := ManualPhotos.pose(room, false)
		var r: Rect2 = room.rect
		assert_true(r.has_point(Vector2((p[0] as Vector3).x, (p[0] as Vector3).z)), "%s: the camera stands in %s" % [s.id, s.room])
	for id: String in ManualNotes.NOTES:
		assert_lt((ManualNotes.NOTES[id] as String).length(), 60, "%s's note fits two lines" % id)


func test_chapters_follow_high_streets_layers() -> void:
	for r: Dictionary in HSVaultRoutes.routes_for_seed(3):
		for s: Dictionary in r.steps:
			var want: int = {4: 5, 5: 6}.get(int(s.layer), int(s.layer))
			assert_eq(ManualView.chapter_of(s), want, "%s (layer %d)" % [s.id, s.layer])
	assert_eq(ManualView.chapter_for(ManualView.chapter_of({"layer": 4, "chapter": 5})), "Chapter 6: The Big Round Door")
	assert_eq(ManualView.chapter_of({"layer": 4}), 4, "a Grand Bank step: its own layer")


func test_the_map_on_high_street() -> void:
	var heist = HeistScript.new()
	add_child(heist)
	var players := Node3D.new()
	add_child(players)
	heist.players_root = players
	heist._swap_level("high_street")
	var lvl: HighStreetLevel = heist.level
	assert_eq(lvl.room_table(), HSRooms)
	assert_not_null(MapItem.of(heist), "the map on the rack")
	assert_eq(lvl.map_title(), "HIGH STREET")
	for k in range(HSRooms.LOWEST, HSRooms.HIGHEST + 1):
		assert_ne(lvl.floor_name(k), "", "storey %d has a name" % k)
		assert_false(HSRooms.rooms_on(k).is_empty(), "storey %d has rooms to draw" % k)
	assert_eq(lvl.floor_name(9), "")
	assert_eq(lvl.map_style(HSRooms.VOID), "void", "the atrium: hatched")
	assert_eq(lvl.map_style(HSRooms.OUTDOOR), "open")
	assert_eq(lvl.map_style(HSRooms.CRAWL), "room", "the coal tunnel: named")
	assert_eq(MapView.floor_of(50.0, HSRooms), HSRooms.HIGHEST)
	assert_ne(lvl.role_spot("SEC"), Vector3.INF, "the lost-property tray")
	assert_eq(lvl.role_spot("NOPE"), Vector3.INF)
	remove_child(heist)
	heist.free()
	players.free()
	await wait_physics_frames(2)
