extends GutTest
## Slapstick sabotage (#341): two deniable tricks for the saboteur, both a T
## hold only they are offered. Swap in a lemon: a tool on the rack becomes
## tonight's lemon, and the sticker stays where it was (it lies). Rig a bag:
## thrown, it bursts into confetti and the loot spills a short way. Nothing is
## announced; the blooper reel tells it after the reveal.

const HeistScript := preload("res://scripts/gameplay/heist.gd")
const B := 4242


class FakePlayer extends Node3D:
	func respawn(pos: Vector3, _yaw := 0.0) -> void:
		global_position = pos


class FakeRoles extends Node:
	var sab := 0

	func _ready() -> void:
		add_to_group("roles")

	func saboteur_id() -> int:
		return sab


var heist
var me: FakePlayer
var other: FakePlayer
var roles: FakeRoles
var ss: SlapstickSabotage


func before_each() -> void:
	roles = FakeRoles.new()
	add_child_autofree(roles)
	heist = HeistScript.new()
	add_child_autofree(heist)
	heist.players_root = Node3D.new()
	add_child_autofree(heist.players_root)
	me = FakePlayer.new()
	me.name = str(multiplayer.get_unique_id())
	heist.players_root.add_child(me)
	other = FakePlayer.new()
	other.name = str(B)
	heist.players_root.add_child(other)
	roles.sab = me.name.to_int()
	heist.reset_state()
	Network.dev_lemon = "laptop"
	heist.start_heist()
	Network.dev_lemon = ""
	for g in heist._guards:
		g.process_mode = Node.PROCESS_MODE_DISABLED
		g.global_position = Vector3(-30, 0, 30)
	ss = heist.get_slapstick()


func after_each() -> void:
	Network.dev_lemon = ""


func _id() -> int:
	return me.name.to_int()


func _tool(id: String) -> Node3D:
	for t in heist.get_tools():
		if t.tool_id == id:
			return t
	return null


func _near(n: Node3D) -> void:
	me.global_position = n.global_position + Vector3(0, -0.5, 0.8)
	other.global_position = n.global_position + Vector3(0.8, -0.5, 0.8)


# --- Swap in a lemon -------------------------------------------------------------

func test_only_the_saboteur_is_offered_it() -> void:
	var drill := _tool("drill")
	_near(drill)
	var t := "item:" + str(drill.name)
	assert_string_contains(str(ss.get_offer(t, _id()).get("prompt", "")), "lemon")
	assert_eq(ss.get_offer(t, B), {}, "the crew sees nothing")
	assert_eq(heist.get_take(t, _id()), ss.get_offer(t, _id()), "it's a T hold")


func test_the_swap_moves_the_lemon_but_not_the_sticker() -> void:
	var lt: LemonTools = heist.get_lemons()
	assert_eq(lt.lemon, "laptop")
	var drill := _tool("drill")
	_near(drill)
	heist.request_take_target("item:" + str(drill.name))  # the host acts straight away (K15)
	assert_eq(lt.lemon, "drill", "the drill misbehaves now")
	assert_eq(lt.sticker, "laptop", "the sticker still says the laptop")
	assert_string_contains(_tool("laptop").display_name(), "lemon", "the lie")
	assert_false(_tool("drill").display_name().contains("lemon"))
	assert_eq(ss.get_offer("item:" + str(_tool("bolt_cutters").name), _id()), {}, "once a heist")


func test_a_swap_is_silent() -> void:
	var said := []
	heist.heist_event.connect(func(k: String, _d: Dictionary) -> void: said.append(k))
	var drill := _tool("drill")
	_near(drill)
	heist.request_take_target("item:" + str(drill.name))
	assert_has(said, "lemon_swapped", "for the reel")
	assert_eq(heist.get_levers().banner_lines().size(), 0, "no banner")


# --- Rig a bag ---------------------------------------------------------------------

func _bag() -> Node3D:
	for b in heist.get_bags():
		if b.kind == "vault" and not b.secured and HeistScript.throwable(b):
			return b
	return null


func test_rig_a_bag_and_it_bursts_when_thrown() -> void:
	var bag := _bag()
	_near(bag)
	var t := "item:" + str(bag.name)
	assert_string_contains(str(ss.get_offer(t, _id()).get("prompt", "")), "confetti")
	heist.request_take_target(t)
	assert_true(SlapstickSabotage.rigged(bag))
	assert_eq(ss.get_offer("item:" + str(heist.get_bags()[1].name), _id()), {}, "once a heist")
	var said := []
	heist.heist_event.connect(func(k: String, _d: Dictionary) -> void: said.append(k))
	bag.carried_by = _id()
	heist.request_throw()
	assert_has(said, "bag_burst")
	assert_false(bag.flying, "no flight: it bursts")
	var d := Vector2(bag.global_position.x - me.global_position.x, bag.global_position.z - me.global_position.z).length()
	assert_lte(d, SlapstickSabotage.BURST_DIST + 0.5, "the loot spills a short way")
	assert_false(SlapstickSabotage.rigged(bag), "one burst")


func test_a_plain_bag_flies() -> void:
	var bag := _bag()
	_near(bag)
	bag.carried_by = _id()
	heist.request_throw()
	assert_true(bag.flying)


func test_the_crew_cant_see_a_rig() -> void:
	assert_eq(ss.get_offer("item:" + str(_bag().name), B), {})


# --- After the reveal -----------------------------------------------------------------

func test_the_reel_tells_it_and_awards_ignore_it() -> void:
	assert_has(BlooperReel.SABOTEUR_ONLY, "swaps")
	assert_has(BlooperReel.SABOTEUR_ONLY, "rigs")
	var f := BlooperReel.new_facts()
	BlooperReel.record(f, "lemon_swapped", {"by": 1, "tool": "drill"}, 30.0)
	BlooperReel.record(f, "bag_burst", {"by": 2, "rigged_by": 1}, 60.0)
	var texts := []
	for c: Dictionary in BlooperReel.candidates(f, {"players": [{"id": 1, "name": "Mo"}, {"id": 2, "name": "Ace"}], "duration": 90.0}):
		texts.append(I18n.show(c.text))
	assert_has(texts, "Mo swapped in a lemon.")
	assert_has(texts, "Ace threw a bag and it burst into confetti.")


# --- Review fixes (#341) -----------------------------------------------------------

func test_a_burst_stops_at_a_wall() -> void:
	var bag := _bag()
	_near(bag)
	heist.request_take_target("item:" + str(bag.name))
	bag.carried_by = _id()
	var fwd := -me.global_basis.z
	var wall := StaticBody3D.new()
	wall.collision_layer = 1
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(4, 4, 0.3)
	cs.shape = box
	wall.add_child(cs)
	add_child_autofree(wall)
	wall.global_position = me.global_position + fwd * 0.7 + Vector3(0, 1, 0)
	wall.look_at(wall.global_position + fwd, Vector3.UP)
	await wait_physics_frames(2)
	heist.request_throw()
	var ahead: float = (bag.global_position - me.global_position).dot(fwd)
	assert_lt(ahead, 0.7, "on this side of the wall")


func test_the_saboteur_is_told_what_is_used_up() -> void:
	var bag := _bag()
	_near(bag)
	ss.note_used("rig", str(bag.name))  # what the host tells the saboteur's own machine
	assert_eq(ss.get_offer("item:" + str(heist.get_bags()[0].name), _id()), {}, "no dead rig prompts after the rig")
	ss.note_used("swap", "")
	_near(_tool("drill"))
	assert_eq(ss.get_offer("item:" + str(_tool("drill").name), _id()), {}, "nor swap prompts after the swap")


func test_no_swap_while_the_lemon_is_acting_up() -> void:
	var lt: LemonTools = heist.get_lemons()
	_tool("laptop").carried_by = B
	other.global_position = Vector3(30, 0.1, 30)
	lt.on_hold_start(B, "panel")
	assert_true(lt.bluescreen)
	var drill := _tool("drill")
	_near(drill)
	assert_eq(ss.get_offer("item:" + str(drill.name), _id()), {}, "a swap would clear the blue screen: a tell")


func test_only_tools_on_the_rack() -> void:
	var drill := _tool("drill")
	drill.global_position += Vector3(0, 0, 3)
	_near(drill)
	assert_eq(ss.get_offer("item:" + str(drill.name), _id()), {}, "put down somewhere else: no")


func test_the_reel_names_the_rigger_after_the_reveal() -> void:
	assert_has(BlooperReel.SABOTEUR_ONLY, "rigs_popped")
	var f := BlooperReel.new_facts()
	BlooperReel.record(f, "bag_burst", {"by": 2, "rigged_by": 1}, 60.0)
	var texts := []
	for c: Dictionary in BlooperReel.candidates(f, {"players": [{"id": 1, "name": "Mo"}, {"id": 2, "name": "Ace"}], "duration": 90.0}):
		texts.append(I18n.show(c.text))
	assert_has(texts, "Mo rigged a bag with confetti.")


func test_refusals_and_play_again() -> void:
	var drill := _tool("drill")
	drill.global_position = drill.global_position  # on the rack
	me.global_position = drill.global_position + Vector3(0, -0.5, 6)  # out of reach
	heist.request_take_target("item:" + str(drill.name))
	assert_eq(heist.get_lemons().lemon, "laptop", "out of reach: refused")
	roles.sab = B
	_near(drill)
	heist.request_take_target("item:" + str(drill.name))
	assert_eq(heist.get_lemons().lemon, "laptop", "not the saboteur: refused")
	roles.sab = _id()
	var bag := _bag()
	_near(bag)
	heist.request_take_target("item:" + str(bag.name))
	assert_true(SlapstickSabotage.rigged(bag))
	heist.reset_state()
	assert_false(SlapstickSabotage.rigged(bag), "Play again clears the rig")
