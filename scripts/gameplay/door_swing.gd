class_name DoorSwing
extends RefCounted
## Doors swing open instead of vanishing (#229, audit P7). Every peer animates
## its own copy from the synced open flag. Open, a door is walk-through (its
## owner's rule, as before), but the swung panel still blocks sight: it moves
## to SIGHT_LAYER, which guard, camera and civilian sight rays (SIGHT_MASK)
## hit and movement doesn't. So hiding behind an open door works.
##
## The hinge is at one end of the door's long horizontal side; it swings
## OPEN_ANGLE over SWING_TIME, easing out like a shoved door. Used for the
## office door (heist.gd) and keycard doors (keycard_door.gd).

const OPEN_ANGLE := deg_to_rad(95.0)
const SWING_TIME := 0.45
## Physics layer of an open door's panel: blocks sight, not movement.
const SIGHT_LAYER := 32
## What sight (and muffled sound) rays hit: the world plus open door panels.
const SIGHT_MASK := 1 | SIGHT_LAYER


## The door body's collision layer: solid world when shut, sight-only when open.
static func layer_for(open: bool) -> int:
	return SIGHT_LAYER if open else 1


## The swing angle for progress `t` (0 shut .. 1 open): fast at first, settling.
static func angle_for(t: float) -> float:
	return OPEN_ANGLE * ease(clampf(t, 0.0, 1.0), 0.4)


## The local hinge point of a door `size` (centred on its body): the -end of the
## longer horizontal side, at floor level of the box.
static func hinge(size: Vector3) -> Vector3:
	return Vector3(-size.x / 2.0, 0, 0) if size.x >= size.z else Vector3(0, 0, -size.z / 2.0)


## The transform that swings something attached to the door by `angle` around the hinge.
static func swing(size: Vector3, angle: float) -> Transform3D:
	var p := hinge(size)
	var b := Basis(Vector3.UP, -angle if size.x >= size.z else angle)
	return Transform3D(b, p - b * p)


## Every frame on every peer: move `body`'s meshes towards open/shut.
static func step(body: Node3D, open: bool, delta: float) -> void:
	var t: float = body.get_meta("swing_t", 0.0)
	var target := 1.0 if open else 0.0
	if is_equal_approx(t, target) and body.has_meta("swing_t"):
		return
	t = move_toward(t, target, delta / SWING_TIME)
	body.set_meta("swing_t", t)
	var size := _size_of(body)
	var xf := swing(size, angle_for(t))
	for c in body.get_children():
		if c is MeshInstance3D or c is CollisionShape3D:  # the panel and its sight blocker
			if not c.has_meta("rest"):
				c.set_meta("rest", c.transform)
			c.transform = xf * (c.get_meta("rest") as Transform3D)


static func _size_of(body: Node3D) -> Vector3:
	for c in body.get_children():
		if c is CollisionShape3D and c.shape is BoxShape3D:
			return (c.shape as BoxShape3D).size
	return Vector3(1, 2, 0.2)
