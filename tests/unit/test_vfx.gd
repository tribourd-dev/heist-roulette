extends GutTest
## Visual effects (#119): which effect each heist event gets, and where.

const HeistScript := preload("res://scripts/gameplay/heist.gd")

var heist
var vfx: Vfx


func before_each() -> void:
	heist = HeistScript.new()
	add_child_autofree(heist)
	heist.players_root = Node3D.new()
	add_child_autofree(heist.players_root)
	heist.reset_state()
	vfx = heist.get_node("Vfx")


func test_events_map_to_effects_at_the_right_place() -> void:
	var r := vfx.resolve("vault_cracked", {"by": 1})
	assert_eq(r.effect, "sparks")
	assert_eq(r.pos, heist.level.obstacles.vault.global_position)
	r = vfx.resolve("door_broken", {"by": 1})
	assert_eq(r.effect, "splinters")
	r = vfx.resolve("camera_jammed", {"by": 1, "camera": "CamHall"})
	assert_eq(r.effect, "static")
	assert_eq(r.pos, heist.level.get_node("CamHall").global_position)
	assert_eq(vfx.resolve("npc_chat", {"by": 1}), {}, "not every event has a picture")


func test_jewelry_and_loot_pop() -> void:
	heist._swap_level("jewelry")
	vfx = heist.get_node("Vfx")
	var r := vfx.resolve("case_smashed", {"by": 1, "case": "case:2"})
	assert_eq(r.effect, "shards")
	assert_eq(r.pos, heist.level.obstacles["case:2"].global_position)
	r = vfx.resolve("bag_secured", {"by": 1, "bag": "Jewel0", "kind": "jewelry", "value": 1500, "max_value": 3000})
	assert_eq(r.effect, "loot_pop")
	assert_eq(r.text, "+$1,500")


func test_the_rest_of_the_list_289() -> void:
	var obs: Dictionary = heist.level.obstacles
	var r := vfx.resolve("door_picked", {"by": 1})
	assert_eq(r.effect, "glint")
	assert_eq(r.pos, obs.office_door.global_position * Vector3(1, 0, 1) + Vector3.UP, "no player to face: the door, at lock height")
	r = vfx.resolve("cameras_disabled", {"by": 1})
	assert_eq(r.effect, "screen", "the hacked panel's screen glows")
	assert_eq(r.pos, obs.panel.global_position)
	assert_eq(vfx.resolve("cameras_enabled", {"by": 1}).effect, "screen")
	assert_eq(vfx.resolve("skylight_cut", {"by": 1, "skylight": "skylight"}).effect, "glint")
	r = vfx.resolve("skylight_smashed", {"by": 1, "skylight": "skylight"})
	assert_eq(r.effect, "shards")
	assert_eq(r.pos, obs.skylight.global_position)
	r = vfx.resolve("wall_drilled", {"by": 1, "wall": "cafe_wall"})
	assert_eq(r.effect, "dust")
	assert_eq(r.pos, obs.cafe_wall.global_position)
	assert_eq(vfx.resolve("vent_opened", {"by": 1, "vent": "vent_hall"}).effect, "dust")
	var l := vfx.screen_glow(Vector3.ZERO)
	assert_gt(l.light_energy, 0.0)
	assert_not_null(vfx.get_node_or_null("Fx_glint"), "with a glint")


func test_truck_doors_dust_or_drill_sparks() -> void:
	heist._swap_level("depot")
	vfx = heist.get_node("Vfx")
	var truck := ""
	for id: String in heist.level.obstacles:
		if heist.level.obstacles[id] is ArmoredTruck:
			truck = id
	assert_ne(truck, "", "the depot has trucks")
	var r := vfx.resolve("truck_opened", {"by": 1, "truck": truck, "tool": ""})
	assert_eq(r.effect, "dust", "the doors spread")
	assert_eq(r.pos, heist.level.obstacles[truck].global_position)
	assert_eq(vfx.resolve("truck_opened", {"by": 1, "truck": truck, "tool": "drill"}).effect, "sparks")


func test_a_thrown_bag_raises_dust_where_it_lands() -> void:
	heist.start_heist()
	var bag: Node3D = heist.level.bags[0]
	bag.flying = true
	bag.global_position = Vector3(1, 2, -5)
	vfx._on_heist_event("bag_thrown", {"by": 1, "bag": str(bag.name)})
	vfx._process(0.0)
	assert_null(vfx.get_node_or_null("Fx_dust"), "not while it's in the air")
	bag.global_position = Vector3(1.5, 0.25, -5.5)
	bag.flying = false
	vfx._process(0.0)
	var dust := vfx.get_node_or_null("Fx_dust") as Node3D
	assert_not_null(dust, "dust on landing")
	assert_almost_eq(dust.position.x, 1.5, 0.01, "where it landed")
	assert_true(vfx._flying_bags.is_empty())


func test_no_dust_when_a_flying_bag_is_put_home_289() -> void:
	heist.start_heist()
	var bag: Node3D = heist.level.bags[0]
	bag.flying = true
	bag.global_position = Vector3(1, 2, -5)
	vfx._on_heist_event("bag_thrown", {"by": 1, "bag": str(bag.name)})
	vfx._process(0.0)
	bag.reset()  # Play again / reset, or a fall out of the world (_land(home))
	bag.global_position = Vector3(20, 0.25, 20)
	vfx._process(0.0)
	assert_null(vfx.get_node_or_null("Fx_dust"), "no puff at its home spot")
	assert_true(vfx._flying_bags.is_empty())
	# Freed while tracked (a new layout): dropped without an error.
	var spare := Node3D.new()
	add_child(spare)
	vfx._flying_bags.append(spare)
	spare.free()
	vfx._process(0.0)
	assert_true(vfx._flying_bags.is_empty())


func test_panel_glow_and_lock_glint_on_the_players_side() -> void:
	heist.start_heist()
	var p := Node3D.new()
	p.name = "1"
	heist.players_root.add_child(p)
	var panel: Node3D = heist.level.obstacles.panel
	p.global_position = panel.global_position + Vector3(0, -1.3, 3)
	var r := vfx.resolve("cameras_disabled", {"by": 1})
	assert_almost_eq(r.pos.z - panel.global_position.z, 0.35, 0.01, "out of the box, on the player's side")
	var door: Node3D = heist.level.obstacles.office_door
	p.global_position = door.global_position + Vector3(-2, 0, 0)
	r = vfx.resolve("door_picked", {"by": 1})
	assert_almost_eq(r.pos.x - door.global_position.x, -0.35, 0.01)
	assert_eq(r.pos.y, 1.0, "at the lock's height")
	vfx.spawn("screen", r.pos, "")
	assert_not_null(vfx.get_node_or_null("Fx_screen"), "spawn draws the screen glow")


func test_truck_event_end_to_end() -> void:
	heist._swap_level("depot")
	vfx = heist.get_node("Vfx")
	var truck := ""
	for id: String in heist.level.obstacles:
		if heist.level.obstacles[id] is ArmoredTruck:
			truck = id
	heist.heist_event.emit("truck_opened", {"by": 1, "truck": truck, "empty": true, "tool": ""})
	assert_not_null(vfx.get_node_or_null("Fx_dust"), "the doors spread in a puff of dust")


func test_unknown_places_are_skipped() -> void:
	assert_eq(vfx.resolve("case_smashed", {"by": 1, "case": "case:99"}), {})
	assert_eq(vfx.resolve("lasers_tripped", {"by": 4242}), {}, "no such player")


func test_bursts_build_and_clean_up() -> void:
	for effect in Vfx.LOOKS:
		var p := vfx.burst(effect, Vector3.ZERO)
		assert_not_null(p, effect)
		assert_true(p.emitting, effect)
	vfx.spawn("loot_pop", Vector3.ZERO, "+$100")
	assert_not_null(vfx.get_node_or_null("Fx_loot_pop"))


func test_smoke_and_emp_follow_the_synced_effects() -> void:
	heist.start_heist()
	heist.spawn_effect("smoke", Vector3(1, 0, -5), 1)
	heist.spawn_effect("emp", Vector3(-2, 0, -5), 1)
	vfx._process(0.0)
	assert_not_null(vfx.get_node_or_null("Fx_smoke"))
	assert_not_null(vfx.get_node_or_null("Fx_emp"))
	var count := vfx.get_child_count()
	vfx._process(0.0)
	assert_eq(vfx.get_child_count(), count, "drawn once each")


# --- Punches (#332) ---

func test_a_punch_bonks_where_it_lands() -> void:
	var me := Node3D.new()
	me.name = "4242"
	heist.players_root.add_child(me)
	me.global_position = Vector3(3, 0, 2)
	var r := vfx.resolve("punched", {"by": 1, "target": "player:4242", "kind": "crew", "result": "stagger", "victim": 4242})
	assert_eq(r.effect, "bonk")
	assert_almost_eq(r.pos.y, me.global_position.y + 1.5, 0.01, "at head height")
	var g: Node3D = heist._guards[0]
	r = vfx.resolve("punched", {"by": 1, "target": "guard:" + g.name, "kind": "guard", "result": "ko"})
	assert_eq(r.effect, "bonk")
	assert_almost_eq(r.pos.x, g.global_position.x, 0.01)
	var puncher := Node3D.new()
	puncher.name = "1"
	heist.players_root.add_child(puncher)
	r = vfx.resolve("punched", {"by": 1, "target": "", "kind": "whiff", "result": "none"})
	assert_eq(r.effect, "whiff", "a whiff: a whoosh, no puff")


func test_bonk_and_whiff_captions() -> void:
	assert_eq(Vfx.caption_for("bonk"), "[Bonk]")
	assert_eq(Vfx.caption_for("whiff"), "[Whoosh]")
	assert_eq(Vfx.caption_for("sparks"), "")


func test_stars_wait_for_the_sync_and_leave_a_tied_guard_who_woke() -> void:
	var g: Node3D = heist._guards[1]
	vfx.spawn("stars", g.global_position, "guard:" + g.name)  # the stars beat the down_left sync here
	await wait_process_frames(3)
	assert_not_null(g.get_node_or_null("KoStars"), "a short grace before checking")
	g.knock_out(5.0)
	g.set_tied(true)
	g.down_left = 0.0  # woke up, still tied
	await wait_seconds(KoStars.GRACE + 0.2)
	assert_null(g.get_node_or_null("KoStars"), "awake (if tied): no stars")


func test_stars_on_a_knocked_out_npc_go_when_they_wake() -> void:
	var g: Node3D = heist._guards[0]
	g.knock_out(0.2)
	vfx.spawn("stars", g.global_position, "guard:" + g.name)
	assert_not_null(g.get_node_or_null("KoStars"), "stars over the head")
	g.down_left = 0.0
	g.knock_out(0.0)
	await wait_seconds(KoStars.GRACE + 0.2)
	assert_null(g.get_node_or_null("KoStars"), "awake: gone")


func test_no_second_set_of_stars_on_a_cartoon_npc() -> void:
	var fake := Node3D.new()
	add_child_autofree(fake)
	assert_true(Vfx.needs_ko_stars(fake), "no cartoon body (headless): the effect draws the stars")
	var toon := ToonNpc.for_role("guard", "G")
	toon.force_build = true
	fake.set("npc_body", toon)
	fake.set_meta("npc_body", toon)
	fake.add_child(toon)
	assert_false(Vfx.needs_ko_stars(fake), "a built cartoon body has its own stars")
