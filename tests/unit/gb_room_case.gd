extends GutTest
## Shared set-up for the Grand Bank's lever room tests (test_gb_room_*.gd,
## vault routes plan room-roles-levers): one Grand Bank built once, every NPC,
## camera, lever and the errands stepped by hand, a fresh quiet heist before
## each test, and small helpers (a guard or member of staff by name, a lever by
## its node name, the bank clock moved on).

const HeistScript := preload("res://scripts/gameplay/heist.gd")

var heist
var lvl: GrandBankLevel
var me: Node3D
var events: Array = []
## The layout seed the level is built on (a mirrored test sets 1).
var layout_seed := 0


func before_all() -> void:
	heist = HeistScript.new()
	add_child(heist)
	var players := Node3D.new()
	add_child(players)
	heist.players_root = players
	me = Node3D.new()
	me.name = str(multiplayer.get_unique_id())
	players.add_child(me)
	heist.layout_seed = layout_seed
	heist._swap_level("grand_bank")
	lvl = heist.level
	for n in heist.get_guards() + heist.get_civilians() + heist._cameras:
		n.process_mode = Node.PROCESS_MODE_DISABLED  # the tests step what they need
	for l in lvl.get_tree().get_nodes_in_group("gb_levers"):
		l.process_mode = Node.PROCESS_MODE_DISABLED
	lvl.errands.process_mode = Node.PROCESS_MODE_DISABLED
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
	lvl.clock.elapsed = 0.0
	events.clear()


func id() -> int:
	return me.name.to_int()


func person(n: String) -> Node3D:
	return GBLeverRoom.person(lvl, n)


func lever(node_name: String) -> GBLever:
	return lvl.get_node(node_name) as GBLever


## The bank clock at `t` s, and `l`'s window checked.
func at(l: GBLever, t: float) -> void:
	lvl.clock.elapsed = t
	l.tick()


func kinds() -> Array:
	return events.map(func(e: Array) -> String: return e[0])


## How long `who`'s errand still has to run once he's there (s), or -1.
func errand_left(who: Node3D) -> float:
	return float(lvl.errands._jobs[who].left) if lvl.errands.on_errand(who) else -1.0


## Where `who`'s errand sends him, or Vector3.INF.
func errand_to(who: Node3D) -> Vector3:
	return lvl.errands._jobs[who].to if lvl.errands.on_errand(who) else Vector3.INF


## The lever's numbers, as the spec's section 3b table lists them.
func assert_numbers(l: GBLever, use: float, window: float, cooldown: float, uses: int, noise: float, checker: String) -> void:
	assert_eq(l.use_time, use, "use time")
	assert_eq(l.window, window, "window")
	assert_eq(l.cooldown, cooldown, "cooldown")
	assert_eq(l.uses, uses, "uses")
	assert_eq(l.noise, noise, "noise")
	assert_eq(l.checker, checker, "checker")
