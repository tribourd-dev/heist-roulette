extends GutTest
## Shared set-up for the Grand Bank KEY and CODE room tests (test_gb_room_*.gd,
## vault routes #471-#484): build the bank on a layout seed, stand the test's
## player by a room's spot, use it, and read the events and notes. Not a test
## file itself (no test_ prefix).

const HeistScript := preload("res://scripts/gameplay/heist.gd")
const FAR := Vector3(40, 0, 40)

var heist
var lvl: GrandBankLevel
var me: Node3D
var events: Array = []
var noises: Array = []


## Build the Grand Bank on `layout_seed` (freeing the last one) and start a
## heist; `night`: force that bank night ("" = none forced).
func make(layout_seed := 0, night := "") -> void:
	if heist != null:
		await unmake()
	var was: String = Network.dev_night
	Network.dev_night = night
	heist = HeistScript.new()
	heist.layout_seed = layout_seed
	add_child(heist)
	var players := Node3D.new()
	add_child(players)
	heist.players_root = players
	me = Node3D.new()
	me.name = str(multiplayer.get_unique_id())
	players.add_child(me)
	heist._swap_level("grand_bank")
	lvl = heist.level
	heist.heist_event.connect(func(kind: String, data: Dictionary) -> void: events.append([kind, data]))
	heist.noise_made.connect(func(at: Vector3, r: float, _w: bool) -> void: noises.append([at, r]))
	await wait_physics_frames(2)
	fresh()
	Network.dev_night = was


func unmake() -> void:
	if heist == null:
		return
	var players: Node = heist.players_root
	remove_child(heist)
	heist.free()
	players.free()
	heist = null
	await wait_physics_frames(2)


## Play again: a fresh heist, the player across the street, nothing heard yet.
func fresh() -> void:
	heist.reset_state()
	heist.start_heist()
	heist.unmasked_ids = PackedInt32Array()
	me.global_position = FAR
	events.clear()
	noises.clear()


func id() -> int:
	return me.name.to_int()


func ob(oid: String) -> Obstacle:
	return lvl.obstacles.get(oid)


## Stand on the obstacle's floor, `off` metres (flat) from it.
func stand_by(oid: String, off := Vector3(0.9, 0, 0)) -> void:
	var at := ob(oid).global_position
	me.global_position = Vector3(at.x, Storey.y(Storey.of(at.y)), at.z) + off


## What the obstacle offers the test's player (or `peer`).
func offer(oid: String, peer := 0) -> Dictionary:
	return ob(oid).get_interaction(oid, peer if peer != 0 else id())


## Stand by it and use it (the hold counts as held: the host's own player).
func use(oid: String) -> void:
	stand_by(oid)
	ob(oid).request_interact(oid)


func kinds() -> Array:
	return events.map(func(e: Array) -> String: return e[0])


## Is obstacle `oid` inside room `code` on its storey, on this layout?
func in_room(oid: String, code: String) -> bool:
	var p := ob(oid).global_position - lvl.global_position
	if lvl.mirrored:
		p.x = -p.x
	return GrandBankRooms.contains(code, Storey.of(p.y), p)
