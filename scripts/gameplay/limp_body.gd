class_name LimpBody
extends PhysBody
## A knocked-out character's body (spec docs/superpowers/specs/2026-12-03-ko-ragdoll-design.md):
## one capsule "sack" that the host simulates (PhysBody) while the character is
## out cold, so it can be shoved, punched, carried and thrown, and is found
## where it lands. LimpBodies spawns it on every peer and frees it on waking.
##
## Its frame is the knocked-out pose: lying on its back, head towards +Z. The
## character's ToonBody moves onto it while it's limp; ToonLimp flops the head,
## mitts and feet around it from its motion alone, on every peer (never synced).

const RADIUS := 0.35
const HEIGHT := 1.6
## kg: light enough to fling (cartoon physics), under Part 2's 30 kg walking-shove limit.
const MASS := 20.0
## The torso's centre in the ToonBody's "ko" pose: the toon hangs this far below the sack's centre.
const TOON_CENTRE := 0.3
## Carried: this far in front of the carrier's centre, and this high (m).
const CARRY_AHEAD := 0.65
const CARRY_UP := 1.0

## The character it stands in for (a guard, a civilian, a player).
var character: Node3D
## The ToonBody moved onto it (or null: headless, or a character without one).
var toon: Node3D

var _toon_parent: Node
var _skin: Node  # the toon kit's skin (#423), which copies the parts each frame
var _skin_priority := 0
var _toon_xf := Transform3D.IDENTITY
var _parts := {}  # ToonLimp state
var _last_pos := Vector3.INF
var _fall_vy := 0.0  # last frame's vertical speed: a landing squashes the toon
## Falling faster than this (m/s) and stopping is a landing that squashes.
const LAND_SQUASH_SPEED := 3.0


func _init() -> void:
	super()  # GDScript doesn't chain _init by itself
	mass = MASS
	linear_damp = 0.15
	angular_damp = 2.5  # a sack, not a rolling pin
	var mat := PhysicsMaterial.new()
	mat.friction = 0.9
	mat.bounce = 0.1
	physics_material_override = mat
	var shape := CollisionShape3D.new()
	shape.name = "Shape"
	var capsule := CapsuleShape3D.new()
	capsule.radius = RADIUS
	capsule.height = HEIGHT
	shape.shape = capsule
	shape.rotation.x = PI / 2.0  # the capsule's axis along the body's Z (head to feet)
	add_child(shape)
	process_priority = 10  # after the toon's own pose easing, so the flop wins


## Every peer: stand in for `c`: its ToonBody moves onto this body.
func attach(c: Node3D) -> void:
	character = c
	var t = c.get("npc_body") if c != null else null
	if t == null and c != null:
		var crew := c.get_node_or_null("ToonCrew")
		t = crew.get("toon") if crew != null else null
	if t is Node3D and is_instance_valid(t):
		toon = t
		_toon_parent = toon.get_parent()
		_toon_xf = toon.transform
		toon.reparent(self, false)
		toon.transform = Transform3D(Basis.IDENTITY, Vector3(0, -TOON_CENTRE, 0))
		_skin = toon.get_node_or_null("ToonKitSkin")
		if _skin != null:
			_skin_priority = _skin.process_priority
			_skin.process_priority = process_priority + 1  # it copies the parts after the flop
	_parts = ToonLimp.rest_offsets()
	for n: String in _parts:
		_parts[n].offset = global_basis * (_parts[n].offset as Vector3)


## Every peer: give the ToonBody back to the character (it eases back to its pose).
func detach() -> void:
	if _skin != null and is_instance_valid(_skin):
		_skin.process_priority = _skin_priority
	_skin = null
	if toon != null and is_instance_valid(toon) and _toon_parent != null and is_instance_valid(_toon_parent):
		toon.reparent(_toon_parent, false)
		toon.transform = _toon_xf
	toon = null


## Where a limp player's camera looks from: just above the head end.
func head_point() -> Vector3:
	return global_transform * Vector3(0, 0.15, HEIGHT / 2.0 - 0.1)


func _process(delta: float) -> void:
	super(delta)
	_flop(delta)


## Every peer: the head, mitts and feet trail and wobble round the sack.
func _flop(delta: float) -> void:
	var here := global_position
	var vel := Vector3.ZERO if _last_pos == Vector3.INF or delta <= 0.0 else (here - _last_pos) / delta
	_last_pos = here
	# A hard landing (every peer, from its motion): the cartoon body squashes (#412).
	if _fall_vy < -LAND_SQUASH_SPEED and vel.y > -0.5 and toon != null and is_instance_valid(toon) and toon.has_method("kick_juice"):
		toon.kick_juice(clampf(-_fall_vy / 10.0, 0.2, 0.6))
	_fall_vy = vel.y
	if toon == null or not is_instance_valid(toon) or delta <= 0.0:
		return
	var rot := global_basis.get_rotation_quaternion()
	_parts = ToonLimp.step(_parts, vel, global_basis.y, minf(delta, 1.0 / 30.0), rot)
	toon.transform = Transform3D(Basis.IDENTITY, Vector3(0, -TOON_CENTRE, 0))
	if not toon.has_method("part"):
		return
	var inv := global_basis.inverse()
	for n: String in _parts:
		var node: Node3D = toon.part(n)
		if node != null:
			node.position = inv * (_parts[n].offset as Vector3) + Vector3(0, TOON_CENTRE, 0)
	var torso: Node3D = toon.part("body")
	if torso != null:
		torso.position = Vector3(0, TOON_CENTRE, 0)
		torso.rotation = Vector3(-PI / 2.0, 0, 0)


## Held in front of the carrier, crossways in their arms (its head end to one
## side), at chest height: in the carrier's view (pick-up spec). Never through a
## wall: against one it's pulled back towards the carrier (no waking up, or
## peeking, on the far side).
func carried_transform(carrier: Node3D) -> Transform3D:
	var yaw := Basis(Vector3.UP, carrier.global_rotation.y)
	var chest := carrier.global_position + Vector3.UP * CARRY_UP
	return Transform3D(yaw * Basis(Vector3.UP, PI / 2.0), chest - yaw.z * carry_ahead(carrier, chest, -yaw.z))


## How far ahead it can be held from `chest` along `fwd`: CARRY_AHEAD, or short
## of the first wall (layer 1) so the sack stays on the carrier's side.
func carry_ahead(carrier: Node3D, chest: Vector3, fwd: Vector3) -> float:
	if not carrier.is_inside_tree():
		return CARRY_AHEAD
	var q := PhysicsRayQueryParameters3D.create(chest, chest + fwd * (CARRY_AHEAD + RADIUS), 1)
	var hit: Dictionary = carrier.get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty():
		return CARRY_AHEAD
	return clampf(chest.distance_to(hit.position) - RADIUS - 0.05, 0.0, CARRY_AHEAD)
