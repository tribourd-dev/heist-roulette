class_name HandTruck
extends Area3D
## The hand truck (Desert Chemical Supply, #259): the homage beat, one drum, one
## trolley, out the door. A drum of Blue Ember is the heaviest loot in the game:
## carried by hand you crawl (DRUM_SPEED). Hold E on the hand truck to wheel it
## (`pushed_by`), and you roll at SPEED whatever you carry, a drum included, but
## never sprint or jump. It won't go up or down stairs: it parks itself where the
## floor changes height, or when its pusher crouches (it won't crawl under a
## fence). G with empty hands lets go; so does getting caught, tied or held.
## It speeds up a drum (or nothing): other loot or a dragged hostage go at the
## usual carry speed. Your one free hand still carries the drum (carried_by), so
## securing it in the van and every loot rule work as before.
##
## An interaction provider; host-authoritative. Everyone draws it behind its
## pusher (from the synced `pushed_by`); parked, its position is synced.

const NetUtil := preload("res://scripts/net_util.gd")

## Wheeling the truck: near walking pace (player.gd WALK_SPEED 4.5).
const SPEED := 3.9
## Carrying a drum by hand: the heaviest thing in the game.
const DRUM_SPEED := 1.7
const GRAB_TIME := 0.5
const GRAB_RANGE := 3.0
## The pusher this far above or below the truck's floor: they took the stairs.
const STAIRS_DROP := 0.45
## Drawn this far behind its pusher.
const BEHIND := 0.75

var interact_id := "hand_truck"
var heist: Node
var home := Vector3.ZERO

# Synced
var pushed_by := 0

## Host: the floor height it was grabbed on.
var _floor_y := 0.0


func _ready() -> void:
	add_to_group("interaction_providers")
	home = position
	collision_layer = 4  # "interactables": found by the player's interact ray
	collision_mask = 0
	monitoring = false
	set_meta("interact_id", interact_id)
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.7, 1.3, 0.6)
	shape.shape = box
	shape.position.y = 0.65
	add_child(shape)
	_build_visual()
	NetUtil.add_sync(self, [".:position", ".:rotation", ".:pushed_by"], NetUtil.SMOOTH_EVERY)


func reset() -> void:
	pushed_by = 0
	position = home
	rotation = Vector3.ZERO


## Is `peer` wheeling a hand truck in `level`? (heist.gd asks for speed and G.)
static func of_peer(level: Node, peer: int) -> HandTruck:
	if level == null or peer == 0:
		return null
	var t = level.get("obstacles").get("hand_truck") if level.get("obstacles") != null else null
	return t if t is HandTruck and t.pushed_by == peer else null


## How fast `peer`, wheeling it, goes (heist.carry_speed): SPEED here; the
## Grand Bank's bullion cart slows with its load (BullionCart.pace_for).
func pace_for(_peer: int) -> float:
	return SPEED


## A carried drum (LootBag kind "drum"): the crawl. Pure.
static func is_drum(item) -> bool:
	return item != null and item.get("kind") == "drum"


# --- Interaction provider -------------------------------------------------------------

func get_interaction(target: String, peer: int) -> Dictionary:
	if target != interact_id or pushed_by != 0 or heist == null or not heist.is_active() or not heist.can_act(peer):
		return {}
	var item = heist.carried_item(peer)
	if item != null and not is_drum(item):
		return {"prompt": "Hands full: a hand truck takes a drum, or empty hands", "time": 0.0, "info_only": true}
	return {"prompt": "Wheel the hand truck", "time": GRAB_TIME, "hint": "G lets go. It won't take stairs"}


@rpc("any_peer", "call_local", "reliable")
func request_interact(target: String) -> void:
	if not multiplayer.is_server():
		return
	var sender := _sender()
	var info := get_interaction(target, sender)
	var p: Node3D = heist.get_player(sender) if heist else null
	if p == null or info.is_empty() or info.get("info_only", false):
		return
	if not Storey.near(p.global_position, global_position, GRAB_RANGE + 1.0):
		return
	if not heist.hold_ok(sender, target, GRAB_TIME):
		return
	grab(sender)


## Host: `peer` takes the handles.
func grab(peer: int) -> void:
	pushed_by = peer
	_floor_y = global_position.y
	heist.heist_event.emit("hand_truck_grabbed", {"by": peer, "spot": str(name)})


## Host: park it where it stands (on its own floor).
func let_go(reason := "") -> void:
	if pushed_by == 0:
		return
	var by := pushed_by
	pushed_by = 0
	global_position.y = _floor_y
	var p: Node3D = heist.get_player(by)
	if p != null:
		global_position = park_spot(p.global_position, global_position)
	heist.heist_event.emit("hand_truck_parked", {"by": by, "reason": reason, "spot": str(name)})


## Host: where to park, from the pusher at `from` towards `to` (where it was
## drawn): short of any wall, rack or fence in between, so it never ends up
## inside one out of reach.
func park_spot(from: Vector3, to: Vector3) -> Vector3:
	var a := Vector3(from.x, _floor_y + 0.5, from.z)
	var b := Vector3(to.x, _floor_y + 0.5, to.z)
	var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(a, b, 1))
	if hit.is_empty():
		return Vector3(to.x, _floor_y, to.z)
	var back := (a - b).normalized() * 0.35
	return Vector3(hit.position.x + back.x, _floor_y, hit.position.z + back.z)


# --- Rolling ---------------------------------------------------------------------------

## Host: follow the pusher, or park when they're caught, gone, or on the stairs.
func _physics_process(_delta: float) -> void:
	if pushed_by == 0 or heist == null or not multiplayer.is_server():
		return
	var p: Node3D = heist.get_player(pushed_by)
	if p == null or not heist.is_active() or heist.is_cuffed(pushed_by) or heist._is_tied(pushed_by) or heist._is_held(pushed_by):
		let_go("stopped")
		return
	if absf(p.global_position.y - _floor_y) > STAIRS_DROP:
		let_go("stairs")
		return
	if p.get("crouching") == true:
		let_go("crawl")  # it won't fit under a fence or into a culvert
		return
	_follow(p)


## Every peer: draw it behind its pusher between the host's updates.
func _process(_delta: float) -> void:
	if pushed_by == 0 or heist == null or multiplayer.is_server():
		return
	var p: Node3D = heist.get_player(pushed_by)
	if p != null and absf(p.global_position.y - global_position.y) <= STAIRS_DROP:
		_follow(p)


func _follow(p: Node3D) -> void:
	var back := p.global_basis.z
	back.y = 0.0
	back = back.normalized() if back.length_squared() > 0.001 else Vector3.BACK
	global_position = Vector3(p.global_position.x, global_position.y, p.global_position.z) + back * BEHIND
	rotation.y = p.global_rotation.y


func _build_visual() -> void:
	var steel := StandardMaterial3D.new()
	steel.albedo_color = Color(0.85, 0.55, 0.12)  # safety orange
	var dark := StandardMaterial3D.new()
	dark.albedo_color = Color(0.08, 0.08, 0.08)
	for x in [-0.28, 0.28]:
		_part(Vector3(x, 0.65, 0.12), Vector3(0.05, 1.3, 0.05), steel)  # the uprights
		_part(Vector3(x, 0.15, -0.05), Vector3(0.08, 0.3, 0.3), dark)  # the wheels
	_part(Vector3(0, 1.25, 0.12), Vector3(0.6, 0.05, 0.05), steel)  # the handle
	_part(Vector3(0, 0.03, -0.12), Vector3(0.6, 0.05, 0.35), steel)  # the nose plate
	var tag := Label3D.new()
	tag.text = tr("HAND TRUCK")
	tag.font_size = 32
	tag.outline_size = 8
	tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	tag.position.y = 1.55
	add_child(tag)


func _part(at: Vector3, size: Vector3, mat: Material) -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	bm.material = mat
	mi.mesh = bm
	mi.position = at
	add_child(mi)


func _sender() -> int:
	if Network.bot_sender != 0:
		return Network.bot_sender
	var id := multiplayer.get_remote_sender_id()
	return id if id != 0 else multiplayer.get_unique_id()
