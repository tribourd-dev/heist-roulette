class_name Prop
extends StaticBody3D
## A prop that can be knocked over (#229, audit P7): a bin, a plant, a chair.
## Walk or sprint into it and it topples with a clatter that guards within
## NOISE_RADIUS come to look at; crouched, you slip past it carefully. Once
## down it's walk-over. Play again stands it back up.
##
## The host decides from each player's own latest position and gait (both
## sent by that player, so a remote player's bump isn't lost to the host's
## interpolation delay), and syncs `knocked`. A customer (unmasked, casing)
## knocking one over draws nobody: like their footsteps, it's nobody's
## business. Props are on their own physics layer (LAYER): players bump into
## them, guards and civilians walk through them, so an NPC can't snag on one.
## Lives in the level (Level._add_prop), group "props".
##
## Its carryable half (`item`, prop_item.gd) is physical (#414): knocked, the
## host tips the item's rigid body over away from whoever bumped it, and it
## topples, rolls and lies where physics puts it; it can be picked up and
## thrown (#335). The prop (its mesh and model) follows the item's position
## and tumble on every peer, standing or down.

const NetUtil := preload("res://scripts/net_util.gd")

const NOISE_RADIUS := 5.0
## A player whose centre comes this close (flat metres) while walking or
## sprinting knocks it over. Players are ~0.4 m wide, so this is a bump.
const BUMP_RANGE := 0.85
## Physics layer: in the player's collision mask, not in NPCs'.
const LAYER := 16
## A player who was walking this recently still counts as walking (they may
## have stopped dead against the prop a moment before the host checks).
const MOVING_GRACE := 0.3

var heist: Node
## Which way it falls (radians around y): the level's choice until it's
## knocked, then away from whoever bumped it (synced, so spills agree).
var fall_yaw := 0.0
var size := Vector3(0.5, 0.9, 0.5)
## Its carryable half (prop_item.gd), set by the level; null for none.
var item: Node3D

# Synced
var knocked := false
var knocked_by := 0

var _moving_until := {}  # host: peer -> time (s) until which they count as moving
var _home := Vector3.ZERO  # where it stands
var _level_yaw := 0.0  # the level's fall_yaw (Play again)


func _ready() -> void:
	add_to_group("props")
	_home = position
	_level_yaw = fall_yaw
	collision_layer = LAYER
	NetUtil.add_sync(self, [".:knocked", ".:knocked_by", ".:fall_yaw"])


func reset() -> void:
	knocked = false
	knocked_by = 0
	fall_yaw = _level_yaw
	_moving_until.clear()
	collision_layer = LAYER
	position = _home
	basis = Basis.IDENTITY


# --- Pure rules (unit-tested) -------------------------------------------------------

## Does a player `flat_dist` metres away, moving with `gait`, knock it over?
static func bumps(flat_dist: float, gait: int) -> bool:
	return flat_dist <= BUMP_RANGE and gait != Footsteps.GAIT_STILL


## Pure: the fall direction's yaw for a bump from `from` on a prop at `at`
## (away from the bumper), or `fallback` when there's no telling.
static func yaw_away(at: Vector3, from: Vector3, fallback: float) -> float:
	if not from.is_finite():
		return fallback
	var d := Vector2(at.x - from.x, at.z - from.z)
	if d.length() < 0.05:
		return fallback
	return atan2(d.x, d.y)


# --- Host -----------------------------------------------------------------------------

## Host: knock it over (`by` = the peer who bumped it, 0 = something else).
## `loud` = guards come to look (false for a customer's bump). `from`: where
## the bump came from (it topples away from there); INF = the level's way.
func knock(by: int, loud := true, from := Vector3.INF) -> void:
	if knocked or heist == null or not multiplayer.is_server() or not heist.is_active():
		return
	knocked = true
	knocked_by = by
	collision_layer = 0  # now: its own body must not start inside it
	fall_yaw = yaw_away(global_position, from, fall_yaw)
	print("[heist] %s knocked over by %d%s" % [name, by, "" if loud else " (a customer: nobody minds)"])
	if loud:
		heist.make_noise(global_position, NOISE_RADIUS, false)  # walls muffle a clatter
	if item != null and is_instance_valid(item) and item.has_method("topple"):
		item.topple(Vector3(sin(fall_yaw), 0, cos(fall_yaw)), by)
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
			knock(id, heist.spot_factor(p) >= 1.0, pos)
			return


# --- Every peer ------------------------------------------------------------------------

func _process(_delta: float) -> void:
	collision_layer = 0 if knocked else LAYER
	_follow_item()


## Down (#414): the prop is drawn where its item's body lies, as it lies
## (they share a parent and a centre), carried, flying or at rest. Standing,
## it's at home, upright. Every peer: the item's place and tumble are synced.
func _follow_item() -> void:
	if item == null or not is_instance_valid(item):
		return
	if knocked:
		position = item.position + (_home - item.home)
		var q: Quaternion = item.shown_tumble() if item.has_method("shown_tumble") else Quaternion.IDENTITY
		basis = Basis(q)
	elif position != _home or basis != Basis.IDENTITY:
		position = _home
		basis = Basis.IDENTITY
