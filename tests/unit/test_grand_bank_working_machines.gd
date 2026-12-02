extends GutTest
## The owner's Codex work on the Grand Bank (2026-12-02, #401): the animated
## working machines and their cabinets, and the neighbours' fronts. Each machine
## loops one clip that moves all its moving parts; it casts no shadow and never
## batches; its solids stand clear of every door; the fronts stay behind the
## lanes' walls within reach; and the stepped stairs keep their ramp collider.

const HeistScript := preload("res://scripts/gameplay/heist.gd")
## Machine node -> how many of its parts the clip moves.
const MACHINES := {"TellerBillCounter": 3, "BackOfficeBillCounter": 3, "MailDatePress": 2, "TubeDispatch": 2}
## How far a solid keeps from a door's gap (m), each way.
const DOOR_CLEAR := 0.9
## A jumping player reaches 2.7 m (Arch: player.gd JUMP_VELOCITY 6, GRAVITY 20, a 1.8 m capsule).
const REACH := 2.75


func _level(seed_value: int) -> Level:
	var h: Node = HeistScript.new()
	h.layout_seed = seed_value
	add_child_autofree(h)
	h.players_root = Node3D.new()
	add_child_autofree(h.players_root)
	h._swap_level("grand_bank")
	return h.level


func test_each_machine_loops_one_clip_that_moves_every_part() -> void:
	for seed_value in [0, 1]:
		var lvl := _level(seed_value)
		for id: String in MACHINES:
			var machine := lvl.get_node_or_null(id) as Node3D
			assert_not_null(machine, "%s on seed %d" % [id, seed_value])
			if machine == null:
				continue
			assert_true(machine.has_meta("no_batch"), "%s keeps its moving meshes out of the batches" % id)
			var player := machine.find_child("AnimationPlayer", true, false) as AnimationPlayer
			var clips := Array(player.get_animation_list()).filter(func(c: String) -> bool: return c != "RESET")
			assert_eq(clips.size(), 1, "%s: one clip for the whole machine, not one per part" % id)
			var moved := {}
			var anim := player.get_animation(clips[0])
			for t in anim.get_track_count():
				if anim.track_get_key_count(t) > 1:
					moved[String(anim.track_get_path(t)).get_slice(":", 0)] = true
			assert_eq(moved.size(), MACHINES[id], "%s: every moving part has keys" % id)
			assert_false(player.is_playing(), "%s: a headless peer doesn't animate it" % id)
			for g in machine.find_children("*", "GeometryInstance3D", true, false):
				assert_eq((g as GeometryInstance3D).cast_shadow, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, "%s casts no shadow" % id)
		var x: float = (lvl.get_node("TellerBillCounter") as Node3D).position.x
		assert_almost_eq(x, 1.15 if seed_value % 2 == 1 else -1.15, 0.001, "beside teller 02, mirrored on odd seeds")


func test_the_solids_stand_in_their_rooms_clear_of_every_door() -> void:
	var solids := [
		[GBLandmarks.COUNT_DESK, GBLandmarks.DESK_SIZE, "CNT"],
		[GBLandmarks.MAIL_DESK, GBLandmarks.DESK_SIZE, "MAI"],
		[GBLandmarks.TUBE_AT + Vector3(0, 0, 0.09), GBLandmarks.TUBE_SIZE, "TUB"],
	]
	for s: Array in solids:
		var at: Vector3 = s[0]
		var size: Vector3 = s[1]
		var k := Storey.of(at.y)
		var foot := Rect2(at.x - size.x / 2.0, at.z - size.z / 2.0, size.x, size.z)
		# Every corner is inside its room (so against a wall, not through one).
		var g := GrandBankRooms.grid(k)
		for c: Vector2 in [foot.position, foot.end, Vector2(foot.position.x, foot.end.y), Vector2(foot.end.x, foot.position.y)]:
			var i: int = g.get(Vector2i(floori(c.x), floori(c.y)), -1)
			assert_true(i >= 0 and GrandBankRooms.rooms()[i].code == s[2], "%s's corner %s is in its room" % [s[2], c])
		for d: Array in GrandBankRooms.DOORS:
			if int(d[0]) != k:
				continue
			var w := float(d[3])
			var gap := Rect2(float(d[1]) - w / 2.0, float(d[2]) - DOOR_CLEAR, w, DOOR_CLEAR * 2.0) if d[4] == "x" \
				else Rect2(float(d[1]) - DOOR_CLEAR, float(d[2]) - w / 2.0, DOOR_CLEAR * 2.0, w)
			assert_false(foot.intersects(gap), "%s clear of the door at (%s, %s)" % [s[2], d[1], d[2]])


func test_the_solids_are_on_the_navmesh_source() -> void:
	var lvl := _level(0)
	var bodies := lvl._nav.find_children("WorkCabinet*", "StaticBody3D", false, false)
	assert_eq(bodies.size(), 2, "two work cabinets, as colliders under the navmesh region")
	assert_not_null(lvl._nav.get_node_or_null("TubeDispatchBody"), "the tube dispatch's footprint is solid")


func test_the_neighbour_fronts_stay_behind_the_walls_within_reach() -> void:
	for seed_value in [0, 1]:
		var lvl := _level(seed_value)
		var fronts := lvl.find_children("NeighbourFront*", "MeshInstance3D", false, false)
		assert_between(fronts.size(), 3, 21, "one mesh per material per side, not per building")
		var proud := 0.0
		for mi: MeshInstance3D in fronts:
			var verts: PackedVector3Array = mi.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
			for v in verts:
				var p := mi.transform * v
				var x := -p.x if seed_value % 2 == 1 else p.x
				# How far in front of its wall's face (west x -34, east x 36, back z -54).
				var out := minf(minf(x + 34.0, 36.0 - x), p.z + 54.0)
				if p.y < REACH:
					proud = maxf(proud, out)
		assert_lt(proud, 0.14, "seed %d: nothing within reach stands more than a sill proud" % seed_value)


func test_stepped_flights_keep_their_ramp_collider_and_show_no_ramp() -> void:
	var lvl := _level(0)
	var flights := 0
	for body: StaticBody3D in lvl._nav.find_children("*", "StaticBody3D", false, false):
		if lvl.find_child(String(body.name) + "Treads", false, false) == null:
			continue
		flights += 1
		assert_true(body.get_child(0) is CollisionShape3D, "%s keeps its ramp" % body.name)
		assert_eq(body.find_children("*", "MeshInstance3D", false, false).size(), 0, "%s draws treads, not the ramp" % body.name)
	assert_eq(flights, 28, "every Grand Bank flight is stepped")


func test_the_small_bank_keeps_its_ramp_meshes() -> void:
	var h: Node = HeistScript.new()
	h.layout_seed = 0
	add_child_autofree(h)
	h.players_root = Node3D.new()
	add_child_autofree(h.players_root)
	h._swap_level("bank")
	var stairs := h.level._nav.get_node_or_null("StaffStairsUp") as StaticBody3D
	assert_not_null(stairs)
	assert_eq(stairs.find_children("*", "MeshInstance3D", false, false).size(), 1, "other targets still draw their ramp")
