class_name Prop
extends StaticBody3D
## A prop that can be knocked over (#229, audit P7): a bin, a plant, a chair.
## Walk or sprint into it and it topples with a clatter that guards within
## NOISE_RADIUS come to look at; crouched, you slip past it carefully. Once
## down it's flat and walk-over. Play again stands it back up.
##
## The host decides (from each player's synced position and gait, like the
## footstep noise) and syncs `knocked`; every peer animates the fall itself.
## Lives in the level (Level._add_prop), group "props".

const NetUtil := preload("res://scripts/net_util.gd")

const NOISE_RADIUS := 5.0
## A player whose centre comes this close (flat metres) while walking or
## sprinting knocks it over. Players are ~0.4 m wide, so this is a bump.
const BUMP_RANGE := 0.85
const FALL_TIME := 0.35

var heist: Node
## Which way it falls (radians around y), chosen by the level so every peer agrees.
var fall_yaw := 0.0
var size := Vector3(0.5, 0.9, 0.5)

# Synced
var knocked := false
var knocked_by := 0

var _fall := 0.0  # 0 standing .. 1 down (every peer)


func _ready() -> void:
	add_to_group("props")
	collision_layer = 1
	NetUtil.add_sync(self, [".:knocked", ".:knocked_by"])


func reset() -> void:
	knocked = false
	knocked_by = 0
	_fall = 0.0
	_pose()


# --- Pure rules (unit-tested) -------------------------------------------------------

## Does a player `flat_dist` metres away, moving with `gait`, knock it over?
static func bumps(flat_dist: float, gait: int) -> bool:
	return flat_dist <= BUMP_RANGE and gait != Footsteps.GAIT_STILL


# --- Host -----------------------------------------------------------------------------

## Host: knock it over (`by` = the peer who bumped it, 0 = something else).
func knock(by: int) -> void:
	if knocked or heist == null or not multiplayer.is_server() or not heist.is_active():
		return
	knocked = true
	knocked_by = by
	print("[heist] %s knocked over by %d" % [name, by])
	heist.make_noise(global_position, NOISE_RADIUS, false)  # walls muffle a clatter
	heist.heist_event.emit("prop_knocked", {"by": by, "prop": str(name)})


func _physics_process(_delta: float) -> void:
	if knocked or heist == null or not multiplayer.is_server() or not heist.is_active():
		return
	for p in heist.get_free_players():
		var d := Vector2(p.global_position.x - global_position.x, p.global_position.z - global_position.z).length()
		var gait = p.get("gait")
		if gait != null and bumps(d, int(gait)):
			knock(p.name.to_int())
			return


# --- Every peer ------------------------------------------------------------------------

func _process(delta: float) -> void:
	var target := 1.0 if knocked else 0.0
	if not is_equal_approx(_fall, target):
		_fall = move_toward(_fall, target, delta / FALL_TIME)
		_pose()
	collision_layer = 0 if knocked else 1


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
