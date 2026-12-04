class_name ToonBody
extends Node3D
## The cartoon body (#332; spec docs/superpowers/specs/2026-12-01-cartoon-crew-punch-design.md):
## simple shapes built in code and animated purely by code, no skeleton and no
## clips. A capsule body in the outfit colour with a belt in the player's own
## colour, a ball head (eyes, or the locker mask), and floating mitts and feet.
##
## pose_for(state) picks a pose from a player's synced state (the priorities in
## the spec, §5b.6) and pose_targets(pose, t) says where each part goes at time
## t; both pure. apply_state() eases the parts toward them every frame. Visual
## only: no collision of its own, so the player's capsule stays the one collider.
## Headless builds no meshes unless force_build is set; the pose maths still runs.

const PARTS: Array[String] = ["body", "head", "mitt_l", "mitt_r", "foot_l", "foot_r"]
## Every pose pose_targets() knows (anything else stands idle).
const POSE_NAMES: Array[String] = ["idle", "walk", "run", "crouch", "crouch_walk", "carry", "aim", "punch",
	"hands_up", "grabbed", "stagger", "tied", "ko", "dragged", "talk", "work", "shocked", "cower", "phone",
	"coffee", "no", "arms_folded", "lean", "interact", "torch", "pistol"]
## Real speeds the walk and run cycles are drawn for: faster or slower movement
## speeds the stride up or down so the feet don't skate.
const WALK_REF := 1.6
const RUN_REF := 5.0
const PUNCH_TIME := 0.35
const WALK_AT := 0.4
const RUN_AT := 4.2
const EASE := 12.0
## Squash-and-stretch (the jiggle, 2026-12-03). A body counts as moving from
## MOVE_ON m/s and stops below MOVE_OFF, and a start or a stop squashes only
## after the last one has held GAIT_SETTLE s, so a speed hovering round the
## walk threshold (a guard looking about, a remote copy's measured speed) no
## longer bounces the body. A landing needs AIR_MIN s in the air first (a
## standing jump is 0.6 s, a remote copy's jump onto a counter about 0.25 s; a
## stair's start or end looks like 0.15 s at most).
const MOVE_ON := WALK_AT
const MOVE_OFF := 0.25
const GAIT_SETTLE := 0.35
const AIR_MIN := 0.2
## The squash never goes past this either way (a quarter of the height; a thrown
## limp body's landing, #412, peaks just under it).
const JUICE_MAX := 0.25
## The spring is stepped at most this long at a time, the same at any frame rate.
const JUICE_STEP := 1.0 / 120.0
const SKIN := Color(0.96, 0.78, 0.62)
## The locker mask on the ball head: scale, and the offset forward and up.
const MASK_SCALE := 0.62
const MASK_OFFSET := Vector3(0, 0.02, -0.06)

## Build the meshes even when headless (tests, tools).
var force_build := false
var built := false

var _parts := {}  # part name -> Node3D
var _eyes: Array[MeshInstance3D] = []
var _mask: MeshInstance3D
var _body_mat: StandardMaterial3D
var _belt_mat: StandardMaterial3D
var _mitt_mat: StandardMaterial3D
var _t := 0.0
var _punch_t := -1.0  # seconds into a local punch swing; < 0 = none
var _punch_right := true
var _pose := "idle"
var _look: Array = []  # the last set_look() arguments
var _gait_t := 0.0  # walk/run cycle time, advanced with the real speed
## Build and show the locker mask (crew); NPCs wear none (#333).
var wear_mask := true
var _stars: Node3D
## Squash-and-stretch (#332): + squashes (wider, lower), - stretches; decays to 0.
var _juice := 0.0
var _juice_v := 0.0
var _was := {}  # last frame's state bits, to spot landings, starts, stops, hits
## The torso's eased scale before the squash goes on top: the squash used to be
## multiplied into the eased scale itself, so it compounded frame after frame and
## grew with the frame rate (a landing at 157 fps squashed a body to half its
## height: the jiggle, 2026-12-03).
var _body_scale := Vector3.ONE
var _moving := false  # walking, with hysteresis (MOVE_ON / MOVE_OFF)
var _gait_held := 0.0  # seconds _moving has kept its value
## Landings squashed so far (the body_motion scenario counts them).
var landings := 0
## Seconds left of a spoken line (#383, talk to anyone): the toon kit's mouth
## moves meanwhile, whatever the pose. Local and purely visual.
var speaking_left := 0.0


# --- Pure: which pose, and where the parts go ----------------------------------------

## The pose for a player state (keys from player.body_state(), plus speed in m/s).
static func pose_for(s: Dictionary) -> String:
	if s.has("npc_pose"):  # an NPC (#333): its script already picked the pose
		var np: String = s.npc_pose
		if np != "":
			return np
		var spd: float = s.get("speed", 0.0)
		if spd >= float(s.get("run_at", RUN_AT)):
			return "run"
		if spd >= WALK_AT:
			return "walk"
		return s.get("idle_pose", "idle")
	if s.get("escaped", false) or s.get("spectating", false):
		return "none"
	if s.get("knocked_out", false):
		return "ko"
	if s.get("tied", false):
		return "tied"
	if s.get("dragged", false):
		return "dragged"
	if s.get("held", false):
		return "grabbed"
	if s.get("cuffed", false):
		return "hands_up"
	if s.get("staggered", false):
		return "stagger"
	if s.get("punching", false):
		return "punch"
	if s.get("aiming", false):
		return "aim"
	if s.get("carrying", false):
		return "carry"
	var speed: float = s.get("speed", 0.0)
	if s.get("crouching", false):
		return "crouch_walk" if speed >= WALK_AT else "crouch"
	if speed >= RUN_AT:
		return "run"
	if speed >= WALK_AT:
		return "walk"
	return "idle"


static func _p(pos: Vector3, rot := Vector3.ZERO, scl := Vector3.ONE) -> Dictionary:
	return {"pos": pos, "rot": rot, "scale": scl}


## Where every part goes in `pose` at `t` seconds (body space: feet at the
## origin, -Z forward). part -> {pos, rot (radians), scale}.
static func pose_targets(pose: String, t: float) -> Dictionary:
	var out := {
		"body": _p(Vector3(0, 0.75, 0)),
		"head": _p(Vector3(0, 1.45, 0)),
		"mitt_l": _p(Vector3(-0.5, 0.72, 0)),
		"mitt_r": _p(Vector3(0.5, 0.72, 0)),
		"foot_l": _p(Vector3(-0.18, 0.07, 0)),
		"foot_r": _p(Vector3(0.18, 0.07, 0)),
	}
	match pose:
		"idle":
			var b := sin(t * 2.2)
			out.body = _p(Vector3(0, 0.75, 0), Vector3.ZERO, Vector3(1.0 - b * 0.02, 1.0 + b * 0.03, 1.0 - b * 0.02))
			out.head.pos.y += b * 0.015
			out.mitt_l.pos += Vector3(0, b * 0.02, sin(t * 1.3) * 0.03)
			out.mitt_r.pos += Vector3(0, -b * 0.02, -sin(t * 1.3) * 0.03)
		"walk", "run", "crouch_walk":
			var run := pose == "run"
			var crouch := pose == "crouch_walk"
			var ph := t * TAU * (2.4 if run else 1.6)
			var s := sin(ph)
			var bob := (0.09 if run else 0.05) * absf(s)
			var lean := 0.28 if run else (0.18 if crouch else 0.12)
			var stride := 0.3 if run else (0.13 if crouch else 0.2)
			var base_y := 0.5 if crouch else 0.75
			out.body = _p(Vector3(0, base_y + bob, 0), Vector3(-lean, 0, s * 0.05),
				Vector3(1.15, 0.7, 1.15) if crouch else Vector3.ONE)
			out.head = _p(Vector3(0, (1.0 if crouch else 1.45) + bob, -lean * 0.6))
			out.foot_l = _p(Vector3(-0.2 if crouch else -0.18, 0.07 + maxf(0.0, s) * 0.1, -s * stride))
			out.foot_r = _p(Vector3(0.2 if crouch else 0.18, 0.07 + maxf(0.0, -s) * 0.1, s * stride))
			var arm_y := 0.85 if run else (0.5 if crouch else 0.72)
			var swing := 0.32 if run else (0.1 if crouch else 0.2)
			out.mitt_l = _p(Vector3(-0.48, arm_y, s * swing))
			out.mitt_r = _p(Vector3(0.48, arm_y, -s * swing))
		"crouch":
			out.body = _p(Vector3(0, 0.5, 0), Vector3(-0.15, 0, 0), Vector3(1.15, 0.7, 1.15))
			out.head = _p(Vector3(0, 1.0, -0.1))
			out.mitt_l = _p(Vector3(-0.42, 0.45, -0.25))
			out.mitt_r = _p(Vector3(0.42, 0.45, -0.25))
			out.foot_l = _p(Vector3(-0.26, 0.07, 0.05))
			out.foot_r = _p(Vector3(0.26, 0.07, 0.05))
		"carry":
			var w := sin(t * 5.0)
			out.body = _p(Vector3(0, 0.75, 0), Vector3(0.05, 0, w * 0.1))
			out.head = _p(Vector3(w * 0.04, 1.45, 0.02))
			out.mitt_l = _p(Vector3(-0.26, 0.88, -0.46))
			out.mitt_r = _p(Vector3(0.26, 0.88, -0.46))
		"aim":
			out.body = _p(Vector3(0, 0.75, 0), Vector3(-0.04, 0, 0))
			out.mitt_l = _p(Vector3(-0.1, 1.32, -0.52))
			out.mitt_r = _p(Vector3(0.1, 1.32, -0.58))
		"hands_up":
			var wig := sin(t * 9.0) * 0.05
			out.mitt_l = _p(Vector3(-0.32 + wig, 1.95, 0))
			out.mitt_r = _p(Vector3(0.32 - wig, 1.95, 0))
			out.head.pos.y += absf(wig) * 0.3
		"grabbed":
			var f := sin(t * 12.0)
			out.body = _p(Vector3(0, 0.78, 0), Vector3(0, 0, f * 0.15))
			out.mitt_l = _p(Vector3(-0.6, 1.2 + f * 0.3, 0.1))
			out.mitt_r = _p(Vector3(0.6, 1.2 - f * 0.3, 0.1))
			out.foot_l.pos.y += maxf(0.0, f) * 0.15
			out.foot_r.pos.y += maxf(0.0, -f) * 0.15
		"stagger":
			out.body = _p(Vector3(0, 0.72, 0), Vector3(0.1 * cos(t * 8.0), 0, 0.25 * sin(t * 8.0)))
			out.head = _p(Vector3(0.12 * sin(t * 9.0), 1.42, 0.12 * cos(t * 9.0)), Vector3(0, t * 6.0, 0))
			out.mitt_l = _p(Vector3(-0.62, 0.9, 0.15))
			out.mitt_r = _p(Vector3(0.62, 0.95, 0.1))
			out.foot_l = _p(Vector3(-0.3, 0.07, 0.1))
		"punch":
			var right := _punch_side(t)
			var reach := _punch_reach(t)
			var twist := -0.3 * reach
			out.body = _p(Vector3(0, 0.75, 0), Vector3(0, twist if right else -twist, 0))
			var jab := _p(Vector3(0.22, 1.15, 0.15 - 0.95 * reach), Vector3.ZERO, Vector3(1.0, 1.0, 1.0 + 0.6 * reach))
			var guard := _p(Vector3(-0.28, 1.08, -0.2))
			out.mitt_r = jab if right else _p(Vector3(0.28, 1.08, -0.2))
			out.mitt_l = guard if right else _p(Vector3(-0.22, 1.15, 0.15 - 0.95 * reach), Vector3.ZERO, jab.scale)
			out.foot_l.pos.z = -0.12
			out.foot_r.pos.z = 0.12
		"tied":
			var wr := sin(t * 3.0) * 0.04
			out.body = _p(Vector3(0, 0.32, 0.05), Vector3(PI / 2.0, 0, wr))
			out.head = _p(Vector3(0, 0.3, -0.72))
			out.mitt_l = _p(Vector3(-0.07, 0.6, 0.15))
			out.mitt_r = _p(Vector3(0.07, 0.6, 0.15))
			out.foot_l = _p(Vector3(-0.06, 0.15, 0.7))
			out.foot_r = _p(Vector3(0.06, 0.15, 0.7))
		"ko":
			out.body = _p(Vector3(0, 0.3, 0), Vector3(-PI / 2.0, 0, 0))
			out.head = _p(Vector3(0, 0.3, 0.72))
			out.mitt_l = _p(Vector3(-0.65, 0.15, 0.1))
			out.mitt_r = _p(Vector3(0.65, 0.15, 0.1))
			out.foot_l = _p(Vector3(-0.4, 0.1, -0.6))
			out.foot_r = _p(Vector3(0.4, 0.1, -0.6))
		# --- NPC poses (#333) ---
		"talk":
			out.mitt_r = _p(Vector3(0.35, 1.0 + 0.12 * sin(t * 4.0), -0.25))
			out.mitt_l = _p(Vector3(-0.35, 0.95 + 0.1 * sin(t * 3.3 + 1.0), -0.2))
			out.head.pos.y += 0.02 * sin(t * 5.0)
		"work":  # kneeling at the vault or safe
			out.body = _p(Vector3(0, 0.5, 0), Vector3(-0.3, 0, 0))
			out.head = _p(Vector3(0, 1.0, -0.25))
			out.mitt_l = _p(Vector3(-0.18, 0.55 + 0.04 * sin(t * 10.0), -0.5))
			out.mitt_r = _p(Vector3(0.18, 0.55 - 0.04 * sin(t * 10.0), -0.5))
			out.foot_l = _p(Vector3(-0.2, 0.07, 0.25))
			out.foot_r = _p(Vector3(0.2, 0.2, 0.35))
		"shocked":
			out.body = _p(Vector3(0, 0.76, 0.05), Vector3(0.15, 0, 0))
			out.head = _p(Vector3(0, 1.5, 0.08))
			out.mitt_l = _p(Vector3(-0.2, 1.45, -0.25))
			out.mitt_r = _p(Vector3(0.2, 1.45, -0.25))
		"cower":
			out.body = _p(Vector3(0, 0.42, 0), Vector3(-0.35, 0, 0.05 * sin(t * 14.0)), Vector3(1.1, 0.75, 1.1))
			out.head = _p(Vector3(0, 0.85, -0.25))
			out.mitt_l = _p(Vector3(-0.15, 1.05, -0.15))
			out.mitt_r = _p(Vector3(0.15, 1.05, -0.15))
			out.foot_l = _p(Vector3(-0.22, 0.07, 0.1))
			out.foot_r = _p(Vector3(0.22, 0.07, 0.1))
		"phone":
			out.head = _p(Vector3(0, 1.45, 0), Vector3(0, 0, 0.15))
			out.mitt_r = _p(Vector3(0.3, 1.45, -0.05))
			out.mitt_l = _p(Vector3(-0.48, 0.72, 0.05))
		"coffee":
			out.mitt_r = _p(Vector3(0.12, 1.28 + 0.06 * maxf(0.0, sin(t * 1.2)), -0.3))
			out.mitt_l = _p(Vector3(-0.46, 0.74, 0))
		"no":  # a head shake, hands clasped in front
			out.head = _p(Vector3(0, 1.45, 0), Vector3(0, 0.5 * sin(t * 6.0), 0))
			out.mitt_l = _p(Vector3(-0.12, 0.8, -0.34))
			out.mitt_r = _p(Vector3(0.12, 0.8, -0.34))
		"arms_folded":
			out.mitt_l = _p(Vector3(0.16, 0.86, -0.38))
			out.mitt_r = _p(Vector3(-0.16, 0.9, -0.36))
		"lean":  # leaning back on a rail, one foot crossed
			out.body = _p(Vector3(0, 0.74, 0.05), Vector3(0.16, 0, 0.1))
			out.head = _p(Vector3(0.06, 1.43, 0.12))
			out.mitt_l = _p(Vector3(-0.42, 0.7, 0.32))
			out.mitt_r = _p(Vector3(0.42, 0.7, 0.32))
			out.foot_r = _p(Vector3(-0.04, 0.07, -0.12))
		"interact":  # peering at something
			out.body = _p(Vector3(0, 0.74, 0), Vector3(-0.25, 0, 0))
			out.head = _p(Vector3(0, 1.4, -0.3))
			out.mitt_r = _p(Vector3(0.25, 1.1, -0.55))
			out.mitt_l = _p(Vector3(-0.48, 0.76, 0.05))
		"torch":  # a guard on watch, torch out
			var tb := sin(t * 2.0)
			out.body = _p(Vector3(0, 0.75, 0), Vector3.ZERO, Vector3(1.0, 1.0 + tb * 0.02, 1.0))
			out.mitt_r = _p(Vector3(0.3, 1.0, -0.45))
			out.mitt_l = _p(Vector3(-0.5, 0.72, 0.02))
		"pistol":  # an officer, pistol low and ready
			out.mitt_l = _p(Vector3(-0.1, 0.95, -0.42))
			out.mitt_r = _p(Vector3(0.1, 0.97, -0.46))
			out.foot_l.pos.z = -0.1
			out.foot_r.pos.z = 0.1
		"dragged":
			out.body = _p(Vector3(0, 0.3, 0), Vector3(-PI / 2.0, 0, 0))
			out.head = _p(Vector3(0, 0.3, -0.72))
			out.mitt_l = _p(Vector3(-0.2, 0.25, -1.2))
			out.mitt_r = _p(Vector3(0.2, 0.25, -1.2))
			out.foot_l = _p(Vector3(-0.15, 0.1, 0.6))
			out.foot_r = _p(Vector3(0.15, 0.1, 0.6))
	return out


## Which mitt a punch throws (pure time maths for pose_targets; the side comes
## from apply_state via the time offset: t >= 10 means the left).
static func _punch_side(t: float) -> bool:
	return t < 10.0


## How far out the punching mitt is (0 = back, 1 = full reach) at t into the swing:
## wind-up 0.1 s (pulls back a little), strike 0.1 s, recover 0.15 s.
static func _punch_reach(t: float) -> float:
	var k := fmod(t, 10.0)
	if k < 0.1:
		return -0.25 * (k / 0.1)
	if k < 0.2:
		return lerpf(-0.25, 1.0, (k - 0.1) / 0.1)
	if k < PUNCH_TIME:
		return lerpf(1.0, 0.0, (k - 0.2) / (PUNCH_TIME - 0.2))
	return 0.0


## The torso's scale factor for a squash `j` (+ wider and lower, - taller),
## volume kept roughly.
static func squash_scale(j: float) -> Vector3:
	return Vector3(1.0 + j * 0.5, 1.0 - j, 1.0 + j * 0.5)


## Kicks the squash spring: + squash (landing, a hit), - stretch (setting off).
func kick_juice(amount: float) -> void:
	_juice_v += amount * 14.0


## One frame of juice (#332): spots a landing, a start, a stop, a hit and a
## mask-up from the state, and runs a damped spring that settles in ~0.4 s.
func _step_juice(s: Dictionary, delta: float) -> void:
	var air: bool = s.get("airborne", false)
	var spd: float = s.get("speed", 0.0)
	var hit: bool = s.get("staggered", false) or s.get("knocked_out", false)
	var masked: bool = s.get("masked", false)
	var was_moving := _moving
	_moving = spd >= (MOVE_OFF if _moving else MOVE_ON)
	var settled := _gait_held >= GAIT_SETTLE
	_gait_held = 0.0 if _moving != was_moving else _gait_held + delta
	if not _was.is_empty():
		if not air and _was.air and _was.air_t >= AIR_MIN:
			kick_juice(0.35)  # landing
			landings += 1
		if _moving != was_moving and settled:
			kick_juice(-0.15 if _moving else 0.12)  # setting off: a stretch; stopping: a little jiggle
		if hit and not _was.hit:
			kick_juice(0.4)
		if masked and not _was.masked:
			kick_juice(-0.2)  # mask on: a pop
	var air_t: float = (_was.get("air_t", 0.0) + delta) if air else 0.0
	_was = {"air": air, "air_t": air_t, "hit": hit, "masked": masked}
	# Damped spring toward 0 (stiffness 300, damping 26: settles fast, one wobble),
	# in small steps so it rings the same at 30 fps as at 240.
	if not (is_finite(_juice) and is_finite(_juice_v)):
		_juice = 0.0  # a bad sample would leave the squash NaN for good
		_juice_v = 0.0
	var left := minf(delta, 0.25)
	while left > 0.0:
		var h := minf(left, JUICE_STEP)
		left -= h
		_juice_v += (-300.0 * _juice - 26.0 * _juice_v) * h
		_juice += _juice_v * h
	if absf(_juice) > JUICE_MAX:
		_juice = signf(_juice) * JUICE_MAX
		_juice_v = 0.0
	if absf(_juice) < 0.001 and absf(_juice_v) < 0.01:
		_juice = 0.0
		_juice_v = 0.0


# --- Building ------------------------------------------------------------------------

func _ready() -> void:
	if force_build or DisplayServer.get_name() != "headless":
		_build()


func _mat(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 0.7
	return m


func _mesh(parent: Node3D, n: String, mesh: Mesh, mat: Material, pos := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = n
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	parent.add_child(mi)
	return mi


func _part(n: String) -> Node3D:
	var node := Node3D.new()
	node.name = n
	add_child(node)
	_parts[n] = node
	return node


func _build() -> void:
	_body_mat = _mat(Color(0.2, 0.2, 0.22))
	_belt_mat = _mat(Color.WHITE)
	_mitt_mat = _mat(Color(0.95, 0.95, 0.92))
	var skin := _mat(SKIN)
	var dark := _mat(Color(0.05, 0.05, 0.06))
	var body := _part("body")
	var cap := CapsuleMesh.new()
	cap.radius = 0.38
	cap.height = 1.0
	_mesh(body, "Torso", cap, _body_mat)  # i18n-ignore (node name)
	var belt := TorusMesh.new()
	belt.inner_radius = 0.36
	belt.outer_radius = 0.42
	_mesh(body, "Belt", belt, _belt_mat, Vector3(0, -0.12, 0))  # i18n-ignore (node name)
	var head := _part("head")
	var ball := SphereMesh.new()
	ball.radius = 0.3
	ball.height = 0.6
	_mesh(head, "Ball", ball, skin)  # i18n-ignore (node name)
	var eye := CapsuleMesh.new()
	eye.radius = 0.035
	eye.height = 0.12
	for x in [-0.1, 0.1]:
		_eyes.append(_mesh(head, "Eye", eye, dark, Vector3(x, 0.04, -0.27)))  # i18n-ignore (node name)
	for side in ["l", "r"]:
		var mitt := _part("mitt_" + side)
		var m := SphereMesh.new()
		m.radius = 0.12
		m.height = 0.22
		_mesh(mitt, "Mitt", m, _mitt_mat)  # i18n-ignore (node name)
		var thumb := SphereMesh.new()
		thumb.radius = 0.05
		thumb.height = 0.1
		_mesh(mitt, "Thumb", thumb, _mitt_mat, Vector3(0.09 * (-1 if side == "l" else 1) * -1, 0.03, -0.06))  # i18n-ignore (node name)
		var foot := _part("foot_" + side)
		var shoe := CapsuleMesh.new()
		shoe.radius = 0.09
		shoe.height = 0.34
		var shoe_mi := _mesh(foot, "Shoe", shoe, dark)  # i18n-ignore (node name)
		shoe_mi.rotation.x = PI / 2.0
	built = true
	if not _look.is_empty():
		set_look(_look[0], _look[1], _look[2])
	apply_state({}, 1.0)


## The dizzy stars round the head, made the first time they're needed (a crowd
## of thirty NPCs would otherwise carry 180 nodes for them: the Grand Bank, K40).
func _make_stars() -> void:
	_stars = Node3D.new()
	_stars.name = "Stars"  # i18n-ignore (node name)
	part("head").add_child(_stars)
	var star_mat := _mat(Color(1.0, 0.86, 0.15))
	star_mat.emission_enabled = true
	star_mat.emission = star_mat.albedo_color
	star_mat.emission_energy_multiplier = 0.6
	# Drawn like the rest of the body (a level may have turned its shadow and range down).
	var like := part("body").get_node_or_null("Torso") as GeometryInstance3D
	for i in 5:
		var st := SphereMesh.new()
		st.radius = 0.045
		st.height = 0.09
		var star := _mesh(_stars, "Star", st, star_mat)  # i18n-ignore (node name)
		if like != null:
			star.cast_shadow = like.cast_shadow
			star.visibility_range_end = like.visibility_range_end
			star.layers = like.layers


## A part's node (the meshes move with it), or null when nothing is built.
func part(n: String) -> Node3D:
	return _parts.get(n)


func body_color() -> Color:
	return _body_mat.albedo_color if _body_mat else Color.BLACK


func belt_color() -> Color:
	return _belt_mat.albedo_color if _belt_mat else Color.BLACK


func juice() -> float:
	return _juice


func stars_visible() -> bool:
	return _stars != null and _stars.visible


func eyes_visible() -> bool:
	return not _eyes.is_empty() and _eyes[0].visible


func mask_node() -> MeshInstance3D:
	return _mask


## The last set_look() arguments: [outfit, player colour, mask look], or [].
func look() -> Array:
	return _look


# --- Every frame ---------------------------------------------------------------------

## Outfit (color, metal, glow), the player's own colour on the belt, and the
## locker mask look ({} = the plain black box).
func set_look(outfit: Dictionary, player_color: Color, mask_look: Dictionary) -> void:
	_look = [outfit, player_color, mask_look]
	if not built:
		return  # applied when the body is built
	_body_mat.albedo_color = outfit.get("color", Color(0.2, 0.2, 0.22))
	_body_mat.metallic = outfit.get("metal", 0.0)
	_body_mat.emission_enabled = outfit.get("glow", 0.0) > 0.0
	_body_mat.emission = _body_mat.albedo_color
	_body_mat.emission_energy_multiplier = outfit.get("glow", 0.0)
	_belt_mat.albedo_color = player_color
	_mitt_mat.albedo_color = (_body_mat.albedo_color as Color).lightened(0.55)
	if not wear_mask:
		return
	if _mask == null:
		_mask = MeshInstance3D.new()
		_mask.name = "Mask"
		part("head").add_child(_mask)
	var look := mask_look if not mask_look.is_empty() else {"shape": "box", "color": Color.BLACK}
	load("res://scripts/gameplay/player.gd").apply_mask_look(_mask, look)
	_mask.scale = Vector3.ONE * MASK_SCALE
	_mask.position = MASK_OFFSET


## Throws a punch here and now (the puncher's own copy, or when the host says so).
func punch_now(right := true) -> void:
	_punch_t = 0.0
	_punch_right = right


func current_pose() -> String:
	return _pose


## This body says something for `seconds` (0 stops it): the mouth moves (#383).
func speak(seconds: float) -> void:
	speaking_left = maxf(seconds, 0.0) if is_finite(seconds) else 0.0


func is_speaking() -> bool:
	return speaking_left > 0.0


## Picks the pose for `s` and eases every part toward it.
func apply_state(s: Dictionary, delta: float) -> void:
	_t += delta
	speaking_left = maxf(speaking_left - delta, 0.0)
	var spd: float = s.get("speed", 0.0)
	if not is_finite(spd):
		spd = 0.0
	var ref := RUN_REF if spd >= float(s.get("run_at", RUN_AT)) else WALK_REF
	_gait_t += delta * clampf(spd / ref, 0.6, 2.2)
	var st := s
	if _punch_t >= 0.0:
		_punch_t += delta
		if _punch_t >= PUNCH_TIME:
			_punch_t = -1.0
		else:
			st = s.duplicate()
			st["punching"] = true
	_pose = pose_for(st)
	visible = _pose != "none"
	_step_juice(s, delta)
	if not built:
		return
	var dizzy := _pose in ["ko", "stagger"]
	if dizzy and _stars == null:
		_make_stars()
	if _stars != null:
		_stars.visible = dizzy
	if dizzy:
		for i in _stars.get_child_count():
			var a := _t * 3.5 + TAU * i / _stars.get_child_count()
			(_stars.get_child(i) as Node3D).position = Vector3(cos(a) * 0.32, 0.36 + sin(a * 2.0) * 0.04, sin(a) * 0.32)
	var masked: bool = s.get("masked", false)
	for e in _eyes:
		e.visible = not masked
	if _mask != null:
		_mask.visible = masked
	if _pose == "none":
		return
	if not (is_finite(_t) and is_finite(_gait_t) and is_finite(_juice)):
		_t = 0.0  # never let a bad sample animate the limbs with NaN (#383 playtest 6)
		_gait_t = 0.0
		_juice = 0.0
	var t := _t
	if _pose == "punch":
		t = maxf(_punch_t, 0.0) + (0.0 if _punch_right else 10.0)
	elif _pose in ["walk", "run", "crouch_walk"]:
		t = _gait_t
	var tg := pose_targets(_pose, t)
	if not _body_scale.is_finite():
		_body_scale = Vector3.ONE
	var k := 1.0 - exp(-EASE * delta)
	if _pose == "punch":
		k = 1.0 - exp(-40.0 * delta)  # snappy
	for n: String in PARTS:
		var node: Node3D = _parts[n]
		var g: Dictionary = tg[n]
		if not (g.pos.is_finite() and g.rot.is_finite() and g.scale.is_finite()):
			continue
		if not (node.position.is_finite() and node.rotation.is_finite() and node.scale.is_finite()):
			node.position = g.pos  # recover a part that went bad, rather than ease from NaN
			node.rotation = g.rot
			node.scale = g.scale
		node.position = node.position.lerp(g.pos, k)
		node.rotation = Vector3(lerp_angle(node.rotation.x, g.rot.x, k), lerp_angle(node.rotation.y, g.rot.y, k),
			lerp_angle(node.rotation.z, g.rot.z, k))
		if n == "body":
			_body_scale = _body_scale.lerp(g.scale, k)
			node.scale = _body_scale * squash_scale(_juice)  # the squash on top, never compounded
		else:
			node.scale = node.scale.lerp(g.scale, k)
