extends Area3D
## Something a player can carry in their one free hand: a loot bag, or (M4) a
## tool. The host decides who carries it (carried_by = peer id, 0 for nobody).
## While carried, every peer draws it on the carrier's back. When thrown
## (launch()), the host simulates its arc until it lands; its position is
## synced, so everyone sees the flight. A throw that reaches a person bonks
## them (bonk.gd, #335) and drops.
##
## The level (heist.gd) owns the rules: a player carries at most one item
## (carried_item), and pick up / drop / throw / take work on any item.
## Kinds extend this script and override the hooks at the bottom.

const NetUtil := preload("res://scripts/net_util.gd")

const GRAVITY := 18.0
const REST_HEIGHT := 0.25  # centre height when lying on a surface
const PICKUP_TIME := 0.35

var heist   # heist.gd, set by the level builder
var home := Vector3.ZERO

# Synced
var carried_by := 0
## In the air after a throw. Can't be picked up until it lands.
var flying := false

var _velocity := Vector3.ZERO  # host only, while flying
## Host: who threw it last (0 = dropped or never thrown).
var thrown_by := 0
## Host: this flight already bonked someone (one person per throw).
var _bonked := false


func _ready() -> void:
	home = position
	collision_layer = 4  # "interactables": found by the player's interact ray
	collision_mask = 0
	monitoring = false
	set_meta("interact_id", "item:" + name)

	var shape := CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = 0.4
	shape.shape = sphere
	add_child(shape)

	_build_visual()
	var props: Array[String] = [".:position", ".:carried_by", ".:flying"]
	props.append_array(extra_sync())
	NetUtil.add_sync(self, props)


## Back where the level put it, not carried, not flying.
func reset() -> void:
	thrown_by = 0
	carried_by = 0
	flying = false
	_velocity = Vector3.ZERO
	position = home


## Host: send it flying from `from` with `velocity`. `by` = the player who
## threw it (Q), 0 when nobody did (a bucking drill, a blast): only a throw
## bonks people (Bonk).
func launch(from: Vector3, velocity: Vector3, by := 0) -> void:
	carried_by = 0
	thrown_by = by
	global_position = from
	_velocity = velocity
	flying = true
	_bonked = false


## Can someone pick this up right now (ignoring who's asking)?
func is_pickable() -> bool:
	return carried_by == 0 and not flying


# --- Hooks for each kind -------------------------------------------------------

## The "Hold E — ..." text for picking it up.
func pickup_prompt() -> String:
	return tr("Pick up")


## How long E is held to pick it up (the Founder's Statue takes a real heave).
func pickup_time() -> float:
	return PICKUP_TIME


## How it reads in "Take their ..." prompts.
func describe() -> String:
	return "item"


## Extra synced properties, e.g. [".:secured"].
func extra_sync() -> Array[String]:
	return []


## Add meshes/labels as children.
func _build_visual() -> void:
	pass


# --- Flight and carrying ----------------------------------------------------------

## Host: simple ballistic flight against the world (collision layer 1). Rests on
## anything flat enough; a wall stops it sideways and it drops.
func _physics_process(delta: float) -> void:
	if not flying or not multiplayer.is_server():
		return
	_velocity.y -= GRAVITY * delta
	var from := global_position
	var to := from + _velocity * delta
	var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, 1))
	if not _bonked and thrown_by != 0 and heist != null and heist.has_method("thrown_hit") \
			and heist.thrown_hit(self, from, to if hit.is_empty() else hit.position):
		# Bonk (#335): it hit someone on the way. It stops dead on them and drops.
		_bonked = true
		_velocity = Vector3(0.0, minf(_velocity.y, 0.0), 0.0)
		return
	if hit.is_empty():
		global_position = to
	elif hit.normal.y > 0.6:
		_land(hit.position + Vector3.UP * (REST_HEIGHT - 0.03))
		return
	else:
		global_position = hit.position + hit.normal * 0.3
		_velocity.x = 0.0
		_velocity.z = 0.0
	if global_position.y < -40.0:  # fell out of the world somehow (basements go down to ~-11)
		_land(home)


func _land(pos: Vector3) -> void:
	global_position = pos
	_velocity = Vector3.ZERO
	flying = false
	_on_landed()


## Host: it just came down after a throw (consumables go off here).
func _on_landed() -> void:
	pass


func _process(_delta: float) -> void:
	if carried_by == 0 or heist == null:
		return
	var carrier: Node3D = heist.get_player(carried_by)
	if carrier:
		global_position = carrier.global_position + carrier.global_basis.z * 0.45 + Vector3.UP * 1.0
