class_name Ladder
extends Node3D
## A climb volume (Grand Bank stage 1, #351; spec section 8 `_add_ladder`): a
## box of air beside a ladder, a shaft's rungs or a fixed roof ladder. A player
## inside it with no loot in hand (a tool rides in a pocket) stops falling and
## climbs: forward (W) up, back (S) down, at CLIMB_SPEED. Stepping off the top
## is walking forward once your feet are over the floor. Guards never climb: a
## ladder is not in the navmesh.
##
## Each player moves themselves (player.gd asks Ladder.at() and climb_speed()),
## so this needs no networking. Pure helpers are static for the tests.

## Metres per second up or down (the spec: 2 m/s).
const CLIMB_SPEED := 2.0
## Moving back (S) while hanging on: no drift away from the rungs.
const BACK_DRIFT := 0.0

## The volume in level space (mirrored already).
var box := AABB()
## Unit vector towards the rungs (level space, mirrored already): you start
## climbing only facing them.
var toward := Vector3(0, 0, -1)

static var _all: Array[Ladder] = []


func _enter_tree() -> void:
	_all.append(self)


func _exit_tree() -> void:
	_all.erase(self)


## The ladder whose volume holds a player whose feet are at `feet`, or null.
static func at(feet: Vector3) -> Ladder:
	var p := feet + Vector3(0, 0.2, 0)
	for l in _all:
		if is_instance_valid(l) and l.is_inside_tree() and l.box.has_point(p):
			return l
	return null


## Is the player climbing rather than walking? In the air in a volume they hang
## on; standing at its foot they climb only while pushing forward and facing
## the rungs (`facing`: their look direction dotted with `toward`), so walking
## past a ladder, or away from it, is just walking. Pure.
static func climbing(on_floor: bool, input: Vector2, facing: float) -> bool:
	return not on_floor or (input.y < -0.1 and facing > FACING_MIN)


## How squarely you must face the rungs to start climbing (cos of about 60°).
const FACING_MIN := 0.5


## Vertical speed on the ladder for move input `input` (y < 0 is forward). Pure.
static func climb_speed(input: Vector2) -> float:
	return -input.y * CLIMB_SPEED


## Scale for the horizontal move on the ladder: forward and sideways as normal
## (forward takes you off the top), backwards none (you hang on). Pure.
static func horizontal_scale(input: Vector2) -> float:
	return BACK_DRIFT if input.y > 0.1 else 1.0
