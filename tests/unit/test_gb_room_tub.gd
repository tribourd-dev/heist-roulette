extends GutTest
## The tubes' vault-lobby station (#498, vault routes plan "routes and tools",
## Task 3): the dial can send capsules down to the B1 vault lobby; small tools
## (lockpicks, laptop, jammer, keycard cloner) and anything marked tube_ok (the
## maker's manual) ride them as light loot does; the drill and heavy loot don't;
## whatever lands, at any station, lands on reachable floor.

const HeistScript := preload("res://scripts/gameplay/heist.gd")

var heist
var lvl: GrandBankLevel
var me: Node3D


func before_all() -> void:
	heist = HeistScript.new()
	heist.layout_seed = 0
	add_child(heist)
	var players := Node3D.new()
	add_child(players)
	heist.players_root = players
	me = Node3D.new()
	me.name = str(multiplayer.get_unique_id())
	players.add_child(me)
	heist._swap_level("grand_bank")
	lvl = heist.level
	heist.reset_state()
	heist.start_heist()


func after_all() -> void:
	var players: Node = heist.players_root
	remove_child(heist)
	heist.free()
	players.free()
	await wait_physics_frames(2)


func _tool(id: String):
	for t in heist.get_tools():
		if t.tool_id == id:
			return t
	return null


func test_vault_lobby_station() -> void:
	assert_true("VLB" in TubeNetwork.ORDER, "the vault lobby is on the dial")
	assert_eq(GrandBankRooms.room_at(-1, TubeNetwork.STATIONS.VLB[0].x, TubeNetwork.STATIONS.VLB[0].z), "VLB")
	var path := TubeNetwork.route("TRD", "VLB")
	assert_eq(path.size(), 7, "up, across the atrium, through the Exchange, down")
	var end: Array = TubeNetwork.along(path, 10000.0)
	assert_true(end[1])
	assert_almost_eq((end[0] as Vector3).y, -3.7 + TubeNetwork.STATION_SIZE.y, 0.01, "down to the lower ground floor")
	assert_eq(I18n.t(TubeNetwork.NAMES.VLB.name), "the vault lobby")


func test_small_tools_post() -> void:
	for id in ["lockpicks", "laptop", "jammer", "keycard_cloner"]:
		assert_true(TubeNetwork.postable(_tool(id)), "%s fits a capsule" % id)
	for id in ["drill", "bolt_cutters", "spreader"]:
		assert_false(TubeNetwork.postable(_tool(id)), "%s doesn't" % id)
	var light = null
	var heavy = null
	for b in lvl.bags:
		if b.light and light == null:
			light = b
		if not b.light and b.get("value") != null and heavy == null:
			heavy = b
	assert_true(TubeNetwork.postable(light), "light loot still goes")
	assert_false(TubeNetwork.postable(heavy), "heavy loot doesn't")
	var manual := Node3D.new()
	manual.set_meta("tube_ok", true)
	assert_true(TubeNetwork.postable(manual), "the manual (tube_ok)")
	manual.free()
	assert_false(TubeNetwork.postable(null))


func test_missed_item_reachable() -> void:
	# Lockpicks posted at the teller aisle; whatever the dial says when it lands,
	# it lands on a station's floor, clear of the walls.
	var tubes: TubeNetwork = lvl.set_pieces.tubes
	var space := lvl.get_world_3d().direct_space_state
	var picks = _tool("lockpicks")
	var id := me.name.to_int()
	for to in TubeNetwork.ORDER:
		picks.carried_by = id
		tubes.dial = TubeNetwork.ORDER.find(to)
		tubes.post(picks, "TLR", to, id)
		for i in 600:
			tubes._physics_process(1.0 / 30.0)
			if tubes._flights.is_empty():
				break
		assert_true(tubes._flights.is_empty(), "%s: it arrived" % to)
		var p: Vector3 = picks.global_position
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(p, p - Vector3(0, 1.0, 0), 1))
		assert_false(hit.is_empty(), "%s: floor under it" % to)
		if not hit.is_empty():
			var floor_y := Storey.y(int(TubeNetwork.STATIONS[to][0].y / Storey.HEIGHT))
			assert_almost_eq(hit.position.y, lvl.to_global(Vector3(0, floor_y, 0)).y, 0.2, "%s: on the station's floor" % to)
		var shape := SphereShape3D.new()
		shape.radius = 0.15
		var q := PhysicsShapeQueryParameters3D.new()
		q.shape = shape
		q.collision_mask = 1
		q.transform = Transform3D(Basis.IDENTITY, p)
		var hits := space.intersect_shape(q, 1)
		assert_eq(hits.size(), 0, "%s: not inside anything %s" % [to, hits.map(func(h: Dictionary) -> String: return str(h.collider.get_path()))])
	tubes.dial = TubeNetwork.DEFAULT_DIAL
