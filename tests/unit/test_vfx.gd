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
	assert_eq(vfx.resolve("cameras_disabled", {"by": 1}), {}, "not every event has a picture")


func test_jewelry_and_loot_pop() -> void:
	heist._swap_level("jewelry")
	vfx = heist.get_node("Vfx")
	var r := vfx.resolve("case_smashed", {"by": 1, "case": "case:2"})
	assert_eq(r.effect, "shards")
	assert_eq(r.pos, heist.level.obstacles["case:2"].global_position)
	r = vfx.resolve("bag_secured", {"by": 1, "bag": "Jewel0", "kind": "jewelry", "value": 1500, "max_value": 3000})
	assert_eq(r.effect, "loot_pop")
	assert_eq(r.text, "+$1,500")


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
