extends "res://scripts/gameplay/carryable.gd"
## A knocked-over prop you can pick up, carry and throw (#335): a bin, a plant,
## a chair. Each Prop has one, at the prop's own centre (Level._add_prop); it
## can only be picked up once the prop is down. Its rigid body (#414) is the
## prop's box: parked while the prop stands, then knocked, the host tips it
## over (topple) and it falls, rolls and lies where physics puts it. While it's
## carried, flying or lying anywhere, the prop itself (its mesh and model)
## follows it, tumble and all (Prop._follow_item), so everyone sees the bin on
## your back, in the air or on its side. Play again puts it back and the prop
## stands up again. It isn't loot and isn't a tool: it's for throwing (Bonk).

## How fast (rad/s) a knocked prop starts tipping over, and how fast (m/s) it's nudged along.
const TOPPLE_SPIN := 4.5
const TOPPLE_PUSH := 1.0

## The Prop this is the carryable half of.
var prop: Node3D


func _ready() -> void:
	super._ready()
	collision_layer = 0  # the interact ray finds it only once the prop is down (_process)


func is_pickable() -> bool:
	return super.is_pickable() and prop != null and is_instance_valid(prop) and bool(prop.get("knocked"))


func pickup_prompt() -> String:
	return tr("Pick it up (throw it with Q)")


func describe() -> String:
	return tr("a knocked-over prop")


## Its body is the prop's box.
func body_size() -> Vector3:
	return prop.get("size") if prop != null and is_instance_valid(prop) else Vector3.ZERO


## Not needed for the heist: wherever it ends up is fine.
func needs_reach() -> bool:
	return false


## Host: the prop was knocked over by `by`: tip it over along `dir` (flat).
func topple(dir: Vector3, by := 0) -> void:
	var b := _host_body()
	if b == null:
		return
	if by != 0:
		last_touch = by
	var flat := Vector3(dir.x, 0, dir.z)
	flat = flat.normalized() if flat.length() > 0.01 else Vector3.BACK
	b.collision_layer = PhysBody.LAYER
	b.wake()
	# It pivots on its base's far edge: spin about that edge (its top goes the
	# way it's pushed), so its centre starts up and over, not into the floor.
	var size := body_size()
	var w := Vector3.UP.cross(flat) * TOPPLE_SPIN
	var from_pivot := -flat * (minf(size.x, size.z) / 2.0) + Vector3.UP * (size.y / 2.0)
	b.angular_velocity = w
	b.linear_velocity = w.cross(from_pivot) + flat * TOPPLE_PUSH
	_settle_pending = true


## Where the prop lies once it falls the level's way (world): what level
## dressing keeps clear for reaching it (GBPolishRooms).
func reach_point() -> Vector3:
	if prop == null or not is_instance_valid(prop):
		return global_position
	var size: Vector3 = prop.get("size")
	var yaw: float = prop.get("fall_yaw")
	var dir := Vector3(sin(yaw), 0, cos(yaw))
	return prop.global_position + dir * (size.x + size.y) / 2.0 + Vector3(0, -size.y / 2.0 + 0.25, 0)


## Away from where the prop stood: carried, in the air, or lying somewhere.
func moved() -> bool:
	return carried_by != 0 or flying or position.distance_squared_to(home) > 0.0001


func _process(delta: float) -> void:
	super._process(delta)
	var down: bool = prop != null and is_instance_valid(prop) and bool(prop.get("knocked"))
	collision_layer = 4 if down and carried_by == 0 else 0
