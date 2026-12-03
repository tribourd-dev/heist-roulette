class_name ToonLimp
extends RefCounted
## Floppy limbs for a limp body (spec docs/superpowers/specs/2026-12-03-ko-ragdoll-design.md):
## the ToonBody's head, mitts and feet hang off a knocked-out body's sack on
## damped springs, so they trail behind when it flies, wobble when it lands and
## settle into the knocked-out pose. Pure maths, run on every peer from the
## body's synced motion alone: nothing here is synced or collides.
##
## A part's state is {"offset": Vector3, "vel": Vector3}: `offset` is where it
## is relative to the body's centre (world axes), `vel` its own world velocity.
## The body moving away from a part that hasn't caught up yet is the inertia.

## Spring stiffness (1/s²) and damping (1/s): one or two wobbles, settled in ~1 s.
const STIFFNESS := 260.0
const DAMPING := 12.0
## A little extra pull down: limp parts sag (m/s²; ~1 cm at rest).
const SAG := 3.0
## No part ever ends up further than this from the body's centre (m).
const MAX_REACH := 1.2
## The parts that flop (the torso is the sack itself).
const PARTS: Array[String] = ["head", "mitt_l", "mitt_r", "foot_l", "foot_r"]


## The limp pose in the body's own frame: ToonBody's "ko" targets around the
## torso's centre (lying on the back, head towards +Z).
static func rest_offsets() -> Dictionary:
	var ko := ToonBody.pose_targets("ko", 0.0)
	var centre: Vector3 = ko.body.pos
	var out := {}
	for n in PARTS:
		out[n] = {"offset": (ko[n].pos as Vector3) - centre, "vel": Vector3.ZERO}
	return out


## The turn that takes the body frame's up (+Y) to `body_up`.
static func turn_for(body_up: Vector3) -> Quaternion:
	var up := body_up.normalized() if body_up.length_squared() > 0.0001 else Vector3.UP
	if up.dot(Vector3.UP) < -0.9999:
		return Quaternion(Vector3.RIGHT, PI)  # upside down: no unique shortest arc
	return Quaternion(Vector3.UP, up)


## `parts` advanced by `delta` for a body moving at `body_vel` whose frame's up is
## `body_up`. `body_rot` (optional) is the body's whole turn, so the parts follow
## its spin too; without it the shortest turn to `body_up` stands in.
static func step(parts: Dictionary, body_vel: Vector3, body_up: Vector3, delta: float,
		body_rot := Quaternion.IDENTITY) -> Dictionary:
	var turn := body_rot if not body_rot.is_equal_approx(Quaternion.IDENTITY) else turn_for(body_up)
	var rest := rest_offsets()
	var out := {}
	for n: String in parts:
		var p: Dictionary = parts[n]
		var offset: Vector3 = p.get("offset", Vector3.ZERO)
		var vel: Vector3 = p.get("vel", body_vel)
		var target: Vector3 = turn * (rest[n].offset as Vector3) if rest.has(n) else offset
		# Semi-implicit Euler: the spring pulls the part back to its place on the
		# body; damping works on its speed relative to the body.
		var acc := (target - offset) * STIFFNESS - (vel - body_vel) * DAMPING + Vector3.DOWN * SAG
		vel += acc * delta
		offset += (vel - body_vel) * delta
		if offset.length() > MAX_REACH:
			offset = offset.normalized() * MAX_REACH
			vel = body_vel  # stretched to the limit: dragged along with the body
		out[n] = {"offset": offset, "vel": vel}
	return out
