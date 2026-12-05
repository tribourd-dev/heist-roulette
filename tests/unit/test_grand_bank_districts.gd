extends GutTest
## Grand Bank stage 3 (#353): district visibility (GBDistricts), derived from
## the room plan: what each area sees, how meshes are tagged, and that a camera
## in the vault hides the hall while one in the hall hides the vault.

const HeistScript := preload("res://scripts/gameplay/heist.gd")

var heist
var lvl: GrandBankLevel
var me: Node3D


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


func after_all() -> void:
	var players: Node = heist.players_root
	remove_child(heist)
	heist.free()
	players.free()
	await wait_physics_frames(2)


# --- Areas (pure) ------------------------------------------------------------------------

func test_areas_follow_the_plan() -> void:
	assert_eq(GBDistricts.area_at(0, 0, -10), "0:D2", "the grand hall")
	assert_eq(GBDistricts.area_at(-2, 0, -16), "-2:D12", "the vault")
	assert_eq(GBDistricts.area_at(0, 0, 10), GBDistricts.OUT, "the street")
	assert_eq(GBDistricts.area_at(-1, 30, 30), "", "solid ground under the street")
	assert_eq(GBDistricts.area_of(Vector3(-24, 3.7, -12), false), "1:D7", "the trading floor")
	assert_eq(GBDistricts.area_of(Vector3(24, 3.7, -12), true), "1:D7", "mirrored: x flips back")


func test_the_hall_sees_up_the_atrium_not_down() -> void:
	var v := GBDistricts.visible_from("0:D2")
	for a in ["1:D2", "2:D2", "3:D2", "0:D3", "0:D6", "OUT", "1:D7", "2:D9"]:
		assert_true(v.has(a), "the hall sees %s" % a)
	for a in ["-1:D11", "-2:D12", "0:D4", "-2:D13"]:
		assert_false(v.has(a), "the hall doesn't see %s" % a)


func test_the_vault_level_sees_only_below_ground() -> void:
	var v := GBDistricts.visible_from("-2:D12")
	for a: String in v:
		assert_true(a.begins_with("-"), "from the vault nothing above ground: %s" % a)
	assert_false(v.has("0:D2"))


func test_a_stairwell_sees_its_neighbour_storeys() -> void:
	var v := GBDistricts.visible_from("0:D5")
	assert_true(v.has("1:D5") and v.has("-1:D5"), "up and down the stair")
	assert_false(v.has("2:D5"), "not two storeys up")


func test_outside_sees_the_ground_floor_round_it() -> void:
	var v := GBDistricts.visible_for(GBDistricts.OUT, 0)
	assert_true(v.has("0:D2"), "through the front doors")
	assert_false(v.has("1:D7"), "not the trading floor behind its wall")
	assert_false(v.has("-1:D11"), "nor the basement")
	var high := GBDistricts.visible_for(GBDistricts.OUT, 2)
	assert_true(high.has("2:D10"), "up on the fire escape: the terraces")


func test_a_court_is_a_column() -> void:
	var v := GBDistricts.visible_from("0:D14")
	assert_true(v.has("1:D14") and v.has("2:D14"), "the court is open to the sky")
	assert_true(v.has("1:D8"), "the control room's walls round Staff Court")


func test_relevance_reaches_one_hop_further() -> void:
	var seen := GBDistricts.visible_from("-1:D11")
	var rel := GBDistricts.relevant_from("-1:D11", -1)
	for a: String in seen:
		assert_true(rel.has(a), "what you see is relevant: %s" % a)
	assert_gt(rel.size(), seen.size(), "and a little more")


# --- Tags (pure) ---------------------------------------------------------------------------

func test_a_wall_between_districts_belongs_to_both() -> void:
	# The mezzanine's north wall, between the mezzanine (D2) and the manager's office (D5).
	var tags := GBDistricts.tags_for_box(AABB(Vector3(-12, 3.7, -24.15), Vector3(24, 3.5, 0.3)), false)
	assert_true("1:D2" in tags and "1:D5" in tags, str(tags))
	assert_false("0:D2" in tags, "not the storey below")


func test_a_slab_is_the_ceiling_below() -> void:
	var tags := GBDistricts.tags_for_box(AABB(Vector3(-24, 3.5, -40), Vector3(4, 0.2, 4)), false)
	assert_true("1:D7" in tags, "the renovation wing's floor")
	assert_true("0:D4" in tags, "and the canteen's ceiling")


func test_the_street_ground_is_the_ground_floor() -> void:
	var tags := GBDistricts.tags_for_box(AABB(Vector3(-52, -0.5, -66), Vector3(104, 0.5, 86)), false)
	assert_true(GBDistricts.OUT in tags)


func test_batch_group_keeps_one_area() -> void:
	var g := GBDistricts.batch_group(AABB(Vector3(-12, 3.7, -24.15), Vector3(24, 3.5, 0.3)), false)
	assert_eq(g[0], "1:D2", "grouped by the area at its middle")
	assert_string_contains(g[1], "1:D5")
	var out := GBDistricts.batch_group(AABB(Vector3(-10, 0, 0), Vector3(20, 3.5, 0.3)), false)
	assert_string_ends_with(out[0], "|sun", "the front wall keeps its sun shadow")
	assert_true(GBDistricts.outdoor(PackedStringArray(["OUT"])))
	assert_false(GBDistricts.outdoor(PackedStringArray(["0:D2", "1:D5"])), "indoors: no sun")


# --- The level -----------------------------------------------------------------------------

func test_cameras_hide_what_they_cant_see() -> void:
	var d: GBDistricts = lvl.districts
	assert_not_null(d)
	lvl._track_visibility()  # headless: no batching, so track by hand
	assert_gt(d.tracked_count(), 300, "the level's meshes are tracked")
	var dial: Node3D = lvl.obstacles["vault_dial"] if lvl.obstacles.has("vault_dial") else lvl.vault_door
	var vis_dial := dial.find_children("*", "GeometryInstance3D", true, false)
	assert_false(vis_dial.is_empty())
	d.update_for(Vector3(0, 1.7, -10))  # the hall
	assert_eq(d.camera_area(), "0:D2")
	assert_true(GBDistricts.is_hidden(vis_dial[0] as GeometryInstance3D), "from the hall the vault door is hidden")
	var hidden_hall := d.hidden_count()
	d.update_for(Vector3(0, -7.4 + 1.7, -20))  # in the vault
	assert_eq(d.camera_area(), "-2:D12")
	assert_false(GBDistricts.is_hidden(vis_dial[0] as GeometryInstance3D), "from the vault it's drawn")
	assert_gt(d.hidden_count(), 0)
	d.update_for(Vector3(0, 1.7, -10))
	assert_eq(d.hidden_count(), hidden_hall, "back in the hall: the same set")


func test_camera_cut_refreshes_architecture_before_the_next_moving_update() -> void:
	var d: GBDistricts = lvl.districts
	var camera := Camera3D.new()
	add_child_autofree(camera)
	camera.make_current()
	d.render = true
	camera.global_position = Vector3(0, 1.65, -10)
	d._process(1.0)
	assert_eq(d.camera_area(), "0:D2")
	camera.global_position = Vector3(20, -2.05, -8)
	d._process(0.0)
	assert_eq(d.camera_area(), "-1:D11", "the first frame after the cut shows the basement")
	d.render = false
	camera.clear_current()


func test_bags_go_by_where_they_lie() -> void:
	var d: GBDistricts = lvl.districts
	lvl._track_visibility()
	var bag: Node3D = lvl.bags[0]
	var mesh := bag.find_children("*", "GeometryInstance3D", true, false)[0] as GeometryInstance3D
	var was := bag.position
	bag.position = Vector3(0, -7.4 + 0.25, -16)  # into the vault
	d.update_for(Vector3(0, 1.7, -10))
	assert_true(GBDistricts.is_hidden(mesh), "a bag in the vault is hidden from the hall")
	bag.position = Vector3(0, 0.25, -10)  # carried up into the hall
	d.update_for(Vector3(0, 1.7, -10))
	assert_false(GBDistricts.is_hidden(mesh), "and drawn once it's in the hall")
	assert_ne(mesh.layers, 0, "never hidden by its layers (#584)")
	bag.position = was


## #584: district culling hides geometry by its visibility range, never its render
## layers (layers at 0 left the renderer's light pairs dangling: a crash after a
## few Play agains). Every tracked mesh keeps its layers whatever is hidden.
func test_hidden_geometry_keeps_its_layers() -> void:
	var d: GBDistricts = lvl.districts
	d.update_for(lvl.to_global(lvl._m(Vector3(0, 1.6, -10))))
	var hidden := 0
	for e: Array in d._static:
		if e[0] is GeometryInstance3D and is_instance_valid(e[0]):
			assert_ne((e[0] as GeometryInstance3D).layers, 0, "%s keeps its layers" % (e[0] as Node).name)
			if GBDistricts.is_hidden(e[0]):
				hidden += 1
	assert_gt(hidden, 0, "and something is hidden from the hall")
