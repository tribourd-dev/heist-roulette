class_name HoldWatch
extends CanvasLayer
## Long holds blind you to patrols (#379). While you hold an interaction (a
## pick, a hack, a cut, anything with a bar), you face the work and a patrol
## can walk up behind you. HoldWatch draws an arrow at the screen's edge for
## each guard within RADIUS walking towards you, pointing where he is; and the
## player pauses the hold (no progress, nothing lost while E stays down) while
## a guard within PAUSE_RADIUS who can see you is warning. The arrows are
## footsteps you hear, so they show through walls; the pause needs a guard in
## sight. Holds the host runs (grab, tie, the drill) and T/mask holds aren't
## paused. Only your own screen: it reads the
## guards' synced positions, facing and warning. A child of the local player
## (player.gd fills `hold_cues`).

const RADIUS := 6.0
const PAUSE_RADIUS := 8.0
## How directly a guard must be walking at you to count (dot of his forward and
## the way to you).
const FACING := 0.5
const ARROW_SIZE := 18.0

## Angles (radians from straight ahead, + to the right) of guards coming at us.
var cues: Array = []

var _canvas: Control


# --- Pure rules (unit-tested) ---------------------------------------------------

## Is a guard at `g` facing `yaw` (forward is -z) walking at us at `me`?
static func coming(g: Vector3, yaw: float, me: Vector3) -> bool:
	if not Storey.same(g, me):
		return false
	var flat := Vector3(me.x - g.x, 0, me.z - g.z)
	if flat.length() > RADIUS or flat.length() < 0.01:
		return false
	var fwd := Vector3(0, 0, -1).rotated(Vector3.UP, yaw)
	return fwd.dot(flat.normalized()) >= FACING


## Did a guard move closer to `me` since last frame (`before` -> `now`)? An
## idle guard turning on the spot isn't coming (no flicker).
static func approaching(now: Vector3, before: Vector3, me: Vector3) -> bool:
	return Vector2(now.x - me.x, now.z - me.z).length() < Vector2(before.x - me.x, before.z - me.z).length() - 0.005


## Where `g` is relative to us at `me` facing `my_yaw`: 0 ahead, ±PI behind, + right.
static func cue_angle(me: Vector3, my_yaw: float, g: Vector3) -> float:
	var to := Vector3(g.x - me.x, 0, g.z - me.z)
	var local := to.rotated(Vector3.UP, -my_yaw)
	return atan2(local.x, -local.z)


## Is a guard near us (`guards`: [{pos, warning}]) warning right now?
static func warned_near(me: Vector3, guards: Array) -> bool:
	for g: Dictionary in guards:
		var p: Vector3 = g.pos
		if float(g.get("warning", 0.0)) > 0.0 and Storey.same(p, me) \
				and Vector2(p.x - me.x, p.z - me.z).length() <= PAUSE_RADIUS:
			return true
	return false


# --- Drawing (the local player's screen) ----------------------------------------

func _ready() -> void:
	layer = 0  # under the HUD, the pause menu and the results
	_canvas = Control.new()
	_canvas.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_canvas.draw.connect(_draw_cues)
	add_child(_canvas)


func set_cues(angles: Array) -> void:
	if angles == cues:
		return
	cues = angles
	_canvas.queue_redraw()


func _draw_cues() -> void:
	var size := _canvas.size
	var centre := size / 2.0
	var r := Vector2(size.x * 0.42, size.y * 0.40)
	var col := Color(1.0, 0.75, 0.2, 0.9)
	for a in cues:
		var dir := Vector2(sin(float(a)), -cos(float(a)))
		var at := centre + Vector2(dir.x * r.x, dir.y * r.y)
		var tip := at + dir * ARROW_SIZE
		var side := Vector2(-dir.y, dir.x) * ARROW_SIZE * 0.6
		_canvas.draw_colored_polygon(PackedVector2Array([tip, at + side, at - side]), col)
