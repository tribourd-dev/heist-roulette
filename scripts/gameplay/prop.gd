class_name Prop
extends StaticBody3D
## A prop that can be knocked over (#229, audit P7): a bin, a plant, a chair.
## Walk or sprint into it and it topples with a clatter that guards within
## NOISE_RADIUS come to look at; crouched, you slip past it carefully. Once
## down it's flat and walk-over. Play again stands it back up.
##
## The host decides from each player's own latest position and gait (both
## sent by that player, so a remote player's bump isn't lost to the host's
## interpolation delay), and syncs `knocked`; every peer animates the fall.
## A customer (unmasked, casing) knocking one over draws nobody: like their
## footsteps, it's nobody's business. Props are on their own physics layer
## (LAYER): players bump into them, guards and civilians walk through them,
## so an NPC can't snag on one. Lives in the level (Level._add_prop), group "props".
## Once down it can be picked up and thrown (#335): its carryable half
## (`item`, prop_item.gd) does the carrying and flying, and the prop follows it.

const NetUtil := preload("res://scripts/net_util.gd")

const NOISE_RADIUS := 5.0
## A player whose centre comes this close (flat metres) while walking or
## sprinting knocks it over. Players are ~0.4 m wide, so this is a bump.
const BUMP_RANGE := 0.85
const FALL_TIME := 0.35
## Physics layer: in the player's collision mask, not in NPCs'.
const LAYER := 16
## A player who was walking this recently still counts as walking (they may
## have stopped dead against the prop a moment before the host checks).
const MOVING_GRACE := 0.3

var heist: Node
## Which way it falls (radians around y), chosen by the level so every peer agrees.
var fall_yaw := 0.0
var size := Vector3(0.5, 0.9, 0.5)
## Its carryable half (prop_item.gd), set by the level; null for none.
var item: Node3D

# Synced
var knocked := false
var knocked_by := 0

var _fall := 0.0  # 0 standing .. 1 down (every peer)
var _moving_until := {}  # host: peer -> time (s) until which they count as moving
var _home := Vector3.ZERO  # where it stands


func _ready() -> void:
	add_to_group("props")
	_home = position
	collision_layer = LAYER
	NetUtil.add_sync(self, [".:knocked", ".:knocked_by"])


func reset() -> void:
	knocked = false
	knocked_by = 0
	_fall = 0.0
	_moving_until.clear()
	_pose()


# --- Pure rules (unit-tested) -------------------------------------------------------

## Does a player `flat_dist` metres away, moving with `gait`, knock it over?
static func bumps(flat_dist: float, gait: int) -> bool:
	return flat_dist <= BUMP_RANGE and gait != Footsteps.GAIT_STILL


# --- Host -----------------------------------------------------------------------------

## Host: knock it over (`by` = the peer who bumped it, 0 = something else).
## `loud` = guards come to look (false for a customer's bump).
func knock(by: int, loud := true) -> void:
	if knocked or heist == null or not multiplayer.is_server() or not heist.is_active():
		return
	knocked = true
	knocked_by = by
	print("[heist] %s knocked over by %d%s" % [name, by, "" if loud else " (a customer: nobody minds)"])
	if loud:
		heist.make_noise(global_position, NOISE_RADIUS, false)  # walls muffle a clatter
	heist.heist_event.emit("prop_knocked", {"by": by, "prop": str(name)})


func _physics_process(_delta: float) -> void:
	if knocked or heist == null or not multiplayer.is_server() or not heist.is_active():
		return
	var now := Time.get_ticks_msec() / 1000.0
	for p in heist.get_free_players():
		var id: int = p.name.to_int()
		var gait = p.get("gait")
		if gait == null:
			continue
		if int(gait) != Footsteps.GAIT_STILL:
			_moving_until[id] = now + MOVING_GRACE
		elif p.get("crouching") == true:
			_moving_until.erase(id)  # crouched: careful, whatever came before
		# The player's own latest position, not the host's delayed interpolation.
		var at = p.get("net_position")
		var pos: Vector3 = at if at is Vector3 and at != Vector3.ZERO else p.global_position
		var d := Vector2(pos.x - global_position.x, pos.z - global_position.z).length() if Storey.same(pos, global_position) else INF
		var moving: bool = float(_moving_until.get(id, 0.0)) > now
		if bumps(d, Footsteps.GAIT_WALK if moving else Footsteps.GAIT_STILL):
			knock(id, heist.spot_factor(p) >= 1.0)
			return


# --- Every peer ------------------------------------------------------------------------

func _process(delta: float) -> void:
	var target := 1.0 if knocked else 0.0
	if not is_equal_approx(_fall, target):
		_fall = move_toward(_fall, target, delta / FALL_TIME)
		_pose()
	collision_layer = 0 if knocked else LAYER
	_follow_item()


## Picked up, flying or thrown somewhere (#335): the fallen prop goes with its
## item, keeping the offset it had lying where it fell (they share a parent).
## Every peer: the item's position is synced.
func _follow_item() -> void:
	if item == null or not is_instance_valid(item):
		return
	if knocked and item.moved():
		position = item.position + (_home - item.home)
	elif position != _home:
		position = _home


## Tip the mesh over its base edge as it falls.
func _pose() -> void:
	var mesh := get_node_or_null("Mesh") as Node3D
	if mesh == null:
		return
	var angle := ease(_fall, 2.0) * PI / 2.0  # speeds up as it goes over
	var axis := Vector3(cos(fall_yaw), 0, -sin(fall_yaw))  # perpendicular to the fall direction
	var pivot := Vector3(sin(fall_yaw), 0, cos(fall_yaw)) * size.x / 2.0 - Vector3(0, size.y / 2.0, 0)
	var b := Basis(axis, angle) if angle > 0.0 else Basis()
	mesh.transform = Transform3D(b, pivot - b * pivot)
