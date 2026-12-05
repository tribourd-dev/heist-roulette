extends GutTest
## The Pigeon Parcel dispatch van (#395): the crew's van on every target. Its
## spot and a walkway round it are clear on every target and layout, the cargo
## counts as in the van, the crew radio is the van's target inside (start: host only), the paint
## recolours only the body, and the saboteur's hood is at its front.

const HeistScript := preload("res://scripts/gameplay/heist.gd")
const LeversScript := preload("res://scripts/gameplay/saboteur_levers.gd")
## A player's capsule (scenes/player.tscn) and a gap: room to walk round the van.
const WALKWAY := 0.4 + 0.4
## The finished targets, the tutorial's warehouse and the Grand Bank (in construction).
const TARGETS: Array[String] = ["bank", "jewelry", "casino", "depot", "chemical", "museum", "mansion", "marina",
	"training", "grand_bank", "high_street"]


func _build(id: String, layout_seed: int) -> Node:
	var h: Node = HeistScript.new()
	h.layout_seed = layout_seed
	add_child_autofree(h)
	h.players_root = Node3D.new()
	add_child_autofree(h.players_root)
	h._swap_level(id)
	for g in h.get_guards():
		g.process_mode = Node.PROCESS_MODE_DISABLED
	for c in h.get_civilians():
		c.process_mode = Node.PROCESS_MODE_DISABLED
	return h


func test_every_target_is_listed() -> void:
	for id in Levels.ORDER:
		assert_has(TARGETS, id)
	for id in Levels.IN_CONSTRUCTION:
		assert_has(TARGETS, id)


## The van's footprint grown by a walkway, from a kerb's height to the roof, hits
## nothing solid but the van and its rack on any target, seeds 0 and 1 (mirrored).
func test_the_van_spot_is_clear_on_every_target() -> void:
	var foot := DispatchVan.world_footprint().grow(WALKWAY)
	var box := BoxShape3D.new()
	box.size = Vector3(foot.size.x, 3.0 - 0.15, foot.size.y)
	for id in TARGETS:
		for s in [0, 1]:
			var h := _build(id, s)
			await wait_physics_frames(2)
			var space: PhysicsDirectSpaceState3D = h.level.get_world_3d().direct_space_state
			var q := PhysicsShapeQueryParameters3D.new()
			q.shape = box
			q.collision_mask = 1 | Prop.LAYER
			q.transform = Transform3D(Basis.IDENTITY, Vector3(foot.get_center().x, 0.15 + box.size.y / 2.0, foot.get_center().y))
			q.exclude = [(h.level._van as CollisionObject3D).get_rid(), (h.get_node("ToolRack") as CollisionObject3D).get_rid(),
				(h.get_node("Ride/Tailgate") as CollisionObject3D).get_rid(), (h.get_node("Ride/RideFloor") as CollisionObject3D).get_rid()]  # the ride's (#400)
			var hits := space.intersect_shape(q, 8)
			var names: Array[String] = []
			for hit in hits:
				names.append(str((hit.collider as Node).get_path()).get_file())
			assert_eq(hits.size(), 0, "%s seed %d: the van's spot is clear (hit %s)" % [id, s, names])
			h.get_parent().remove_child(h)
			h.free()
			await wait_physics_frames(2)


func test_the_van_is_parked_at_the_old_door() -> void:
	var h := _build("bank", 0)
	await wait_physics_frames(1)
	var van := h.level._van as DispatchVan
	assert_not_null(van)
	assert_almost_eq(van.global_position, Vector3(0, 0, DispatchVan.REAR_Z), Vector3.ONE * 0.001)
	assert_almost_eq(h.level.van_door.global_position.z, DispatchVan.REAR_Z, 0.001, "hold E on its open back")
	assert_true(h.level._van.get_parent() is NavigationRegion3D, "on the navmesh's source geometry")


## Guards and police path round the tool cabinet, not through it (the navmesh is
## baked before heist.gd builds the rack: the van carries its collider).
func test_the_navmesh_keeps_off_the_cabinet() -> void:
	var h := _build("bank", 0)
	var map: RID = h.level.get_world_3d().navigation_map
	# Until the map has synced this region (as test_bank.gd): an iteration past
	# the build, not just "any" (> 0 was true from the first frame). Before #542
	# made the unit tests' maps synchronous (tests/nav_sync.gd), an iteration
	# already running at the build could hold earlier tests' freed levels: this
	# test flaked on CI with a walkable point right by the cabinet (#437).
	var it0 := NavigationServer3D.map_get_iteration_id(map)
	for i in 180:
		await get_tree().physics_frame
		if NavigationServer3D.map_get_iteration_id(map) > it0 \
				and NavigationServer3D.map_get_closest_point(map, Vector3(0, 0, 3)).distance_to(Vector3(0, 0, 3)) < 1.0:
			break
	var r: Rect2 = HeistScript.rack_rect()
	var p := NavigationServer3D.map_get_closest_point(map, Vector3(r.get_center().x, 0.0, r.get_center().y))
	var radius: float = h.level._nav.navigation_mesh.agent_radius
	assert_gt(p.x, r.end.x + radius - 0.1, "the nearest walkable point is an agent radius off the cabinet (%s)" % p)
	var inside := NavigationServer3D.map_get_closest_point(map, Vector3(0, 0.0, 10.0))
	assert_almost_eq(Vector2(inside.x, inside.z), Vector2(0, 10), Vector2.ONE * 0.3, "the cargo's aisle is walkable")


func test_the_cargo_counts_as_in_the_van() -> void:
	var h := _build("bank", 0)
	await wait_physics_frames(1)
	assert_true(h.in_van_zone(Vector3(0, 0.1, 5.5)), "the green zone behind it")
	assert_true(h.in_van_zone(Vector3(0, 0.1, 10.0)), "the cargo")
	assert_true(h.in_van_zone(Vector3(HeistScript.rack_aisle_x(), 0.1, 13.0)), "by the bulkhead")
	assert_false(h.in_van_zone(Vector3(3.0, 0.1, 10.0)), "beside it in the street")
	assert_false(h.in_van_zone(Vector3(0, 0.1, 14.5)), "the cab")


func test_the_radio_starts_the_job_for_the_host_only() -> void:
	var h := _build("bank", 0)
	await wait_physics_frames(1)
	assert_true(h.is_staging())
	assert_eq(h.get_interaction("van_radio", 1).get("prompt", ""), tr("Drive to the job"), "on the ride (#400)")
	assert_eq(h.get_interaction("van_radio", 2), {}, "a client can't start it")
	var radio: Area3D = h.get_node("VanRadio")
	assert_eq(radio.get_meta("interact_id"), "van_radio")
	assert_true(HeistScript.VAN_CARGO.grow(0.1).has_point(radio.global_position), "it's in the cargo")
	h.start_heist()
	assert_eq(h.get_interaction("van_radio", 1), h.get_interaction("van", 1), "then it's the van's: leave from inside")
	assert_eq(h.get_interaction("van_radio", 2), h.get_interaction("van", 2), "for everyone")


## From inside the cargo the open back's "van" target doesn't block the aim at
## what's outside (a teammate to free, a guard); from the street it does.
func test_inside_the_cargo_the_aim_passes_the_open_back() -> void:
	var h := _build("bank", 0)
	await wait_physics_frames(1)
	var door_rid: RID = h.level.van_door.get_rid()
	assert_has(h.aim_excludes(Vector3(0, 0.0, 9.0)), door_rid, "in the cargo")
	assert_does_not_have(h.aim_excludes(Vector3(0, 0.0, 5.5)), door_rid, "in the green zone")
	assert_does_not_have(h.aim_excludes(Vector3(4.0, 0.0, 9.0)), door_rid, "beside the van")


## The host only acts on targets on the player's floor (heist._flat_dist:
## Storey.SAME_FLOOR). A board or a tool hung higher than that above the street
## can be aimed at but never used (the first job board here sat at 1.93 m).
func test_every_target_in_the_van_is_within_a_floor_of_the_street() -> void:
	var h := _build("bank", 0)
	await wait_physics_frames(1)
	var feet := Vector3(0, 0.0, 10.0)
	var targets: Array[Node3D] = [h._job_board, h._tier_sign, h.get_node("VanRadio"), h.level.van_door]
	for t in h.get_tools():
		targets.append(t)
	for t in targets:
		assert_true(Storey.same(feet, t.global_position), "%s (y %.2f) is usable from the street" % [t.name, t.global_position.y])
	for id in ["job_board", "tier_sign", "van_radio", "van"]:
		var at = h._target_position(id)
		assert_lt(HeistScript._flat_dist(Vector3(at.x, 0.0, at.z - 1.2), at), HeistScript.INTERACT_RANGE, id)


## The brief on the bulkhead: a short one reads large, a long one shrinks to stay
## on the board (the bank's ran 0.3 m off it at a fixed size).
func test_the_brief_board_fits_its_text() -> void:
	var label := Label3D.new()
	label.font_size = 36
	label.text = "THE JOB\nOFFICE — keyed lock"
	HeistScript.fit_brief_board(label, HeistScript.BRIEF_BOARD_SIZE)
	assert_almost_eq(label.pixel_size, HeistScript.BRIEF_PX, 0.00001, "short: full size")
	var lines := PackedStringArray()
	for i in 16:
		lines.append("UPSTAIRS — the tape room; the manager's safe (its dial talks, if it's quiet)")
	label.text = "\n".join(lines)
	HeistScript.fit_brief_board(label, HeistScript.BRIEF_BOARD_SIZE)
	assert_lt(label.pixel_size, HeistScript.BRIEF_PX, "long: smaller")
	assert_almost_eq(label.width * label.pixel_size, HeistScript.BRIEF_BOARD_SIZE.x, 0.001, "wraps at the board's width")
	if label.pixel_size > HeistScript.BRIEF_PX_MIN:
		assert_lte(HeistScript.brief_board_height(label.text, 36, label.pixel_size, HeistScript.BRIEF_BOARD_SIZE.x),
			HeistScript.BRIEF_BOARD_SIZE.y, "and fits")
	label.free()
	for id in ["bank", "grand_bank"]:
		var h := _build(id, 0)
		await wait_physics_frames(1)
		var board: Label3D = h._brief_board
		assert_lte(HeistScript.brief_board_height(board.text, board.font_size, board.pixel_size, HeistScript.BRIEF_BOARD_SIZE.x),
			HeistScript.BRIEF_BOARD_SIZE.y, "%s: the brief fits the board" % id)
		var job: Label3D = h._job_label  # "The Prosperous & Unassailable Bank: Head Office" is long
		assert_lte(HeistScript.brief_board_height(job.text, job.font_size, job.pixel_size, HeistScript.JOB_LABEL_SIZE.x),
			HeistScript.JOB_LABEL_SIZE.y, "%s: the job board's name fits" % id)
		assert_almost_eq(job.width * job.pixel_size, HeistScript.JOB_LABEL_SIZE.x, 0.001, "%s: it wraps left of the tier sign" % id)


func test_the_paint_recolours_only_the_body() -> void:
	var van := DispatchVan.new()
	add_child_autofree(van)
	van.paint(Color(0.95, 0.55, 0.8))
	var body := van.paint_mesh()
	assert_not_null(body.material_override, "the body is repainted")
	for mi in van.find_children("*", "MeshInstance3D", false, false):
		if mi != body:
			assert_null((mi as MeshInstance3D).material_override, "%s keeps its look" % mi.name)


func test_the_starter_paint_is_the_company_jade() -> void:
	var look: Dictionary = Unlocks.get_def("van_white").get("look", {})
	assert_true((look.get("color", Color.WHITE) as Color).is_equal_approx(DispatchVan.JADE), "the free paint is the livery's jade")


func test_the_hood_is_at_the_front() -> void:
	var foot := DispatchVan.world_footprint()
	assert_almost_eq(LeversScript.HOOD_POS.z, foot.end.y + 0.14, 0.2, "just past the bumper")
	assert_lt(absf(LeversScript.HOOD_POS.x), 0.01)
	var h := _build("bank", 0)
	await wait_physics_frames(1)
	var levers = h.get_levers()
	assert_true(levers._near_hood(Vector3(0, 0, foot.end.y + 0.9)), "in front of the bumper")
	assert_true(levers._near_hood(Vector3(2.6, 0, foot.end.y - 0.2)), "at the front corner")
	assert_false(levers._near_hood(Vector3(0, 0, 13.0)), "not from the cargo, through the cab")


func test_secured_loot_rests_on_the_roof() -> void:
	var h := _build("bank", 0)
	await wait_physics_frames(1)
	var bag = h.get_bags()[0]
	h._secure(bag)
	var p: Vector3 = bag.global_position
	assert_gt(p.y, 3.05, "above the roof")
	assert_true(DispatchVan.world_footprint().has_point(Vector2(p.x, p.z)), "over the van")
