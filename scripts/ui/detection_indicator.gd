class_name DetectionIndicator
extends Control
## Detection arcs (#225, audit P3): an arc around the crosshair pointing at
## each guard or camera that is filling its meter on *you*, so you can tell who
## sees you and from where without reading the banner.
##
## Every peer works it out itself from synced state (guard/camera suspicion and
## facing): a watcher counts when its meter is filling (or the guard is
## alerted) and it could spot you right now by its own rules (Guard.can_spot:
## cone, crouch range, walls, smoke, casing customers ignored; cameras the same
## via in_view + spot_factor). Nothing while you're caught. Yellow while
## suspicious, turning red as the meter fills; red when alerted. Lives in the HUD.
## Raycasts run in physics at GATHER_HZ; drawing every frame reuses them.

const RADIUS := 70.0
const WIDTH := 6.0
const SPAN := deg_to_rad(28.0)
const MIN_SUSPICION := 0.05
const COLOR_SUSPICIOUS := Color(1, 0.85, 0.2)
const GATHER_HZ := 10.0

## [{pos: Vector3 (the watcher), level: float (0..1), alerted: bool}], refreshed at GATHER_HZ.
var marks: Array = []
var _gather_t := 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)  # made in code: fill the HUD, not just anchor to it
	mouse_filter = Control.MOUSE_FILTER_IGNORE


# --- Pure rules (unit-tested) -------------------------------------------------------

## Screen angle (radians) of `watcher` as seen by someone at `me` looking along
## `forward`: 0 = straight ahead (top of the arc), positive = to the right,
## ±PI = behind. Height is ignored.
static func screen_angle(forward: Vector3, me: Vector3, watcher: Vector3) -> float:
	var f := Vector3(forward.x, 0, forward.z)
	var to := Vector3(watcher.x - me.x, 0, watcher.z - me.z)
	if f.length_squared() < 1e-6 or to.length_squared() < 1e-6:
		return 0.0
	f = f.normalized()
	var right := Vector3(-f.z, 0, f.x)
	return atan2(to.dot(right), to.dot(f))


## Is a watcher with this meter and state filling it on you?
static func is_watching(suspicion: float, alerted: bool, sees_me: bool) -> bool:
	return sees_me and (alerted or suspicion > MIN_SUSPICION)


## The arc colour for a meter level (0..1) or an alerted watcher.
static func color_for(level: float, alerted: bool, colorblind := false) -> Color:
	var danger := Palette.danger(colorblind)
	if alerted:
		return danger
	return COLOR_SUSPICIOUS.lerp(danger, clampf(level, 0.0, 1.0))


# --- Running ------------------------------------------------------------------------

func _physics_process(delta: float) -> void:
	_gather_t += delta
	if _gather_t >= 1.0 / GATHER_HZ:
		_gather_t = 0.0
		marks = _gather()


func _process(_delta: float) -> void:
	queue_redraw()  # angles follow your view every frame; who's watching updates at GATHER_HZ


func _gather() -> Array:
	var out := []
	if not is_visible_in_tree():
		return out
	var heist := get_tree().get_first_node_in_group("heist")
	var cam := get_viewport().get_camera_3d()
	if heist == null or cam == null or not heist.is_active() or not multiplayer.has_multiplayer_peer():
		return out
	var my_id := multiplayer.get_unique_id()
	var me: Node3D = heist.get_player(my_id)
	if me == null or heist.is_cuffed(my_id) or heist.spot_factor(me) <= 0.0:
		return out  # caught, or a customer nobody minds: nobody is filling a meter on you
	for g in heist.get_guards():
		if not is_instance_valid(g) or g.is_out() or not g.is_inside_tree():
			continue
		var s: float = g.suspicion
		var a: bool = g.alerted or float(g.get("warning")) > 0.0  # warned: red (playtest)
		if (a or s > MIN_SUSPICION) and is_watching(s, a, g.can_spot(me)):
			out.append({"pos": g.global_position, "level": s, "alerted": a})
	if heist.get("cameras_on"):
		for c in get_tree().get_nodes_in_group("security_cameras"):
			if not c.is_inside_tree() or c.is_jammed():
				continue
			var s: float = c.suspicion
			if s > MIN_SUSPICION and is_watching(s, false, c.in_view(me)):
				out.append({"pos": c.global_position, "level": s, "alerted": float(c.get("warning")) > 0.0})
	return out


func _draw() -> void:
	if marks.is_empty():
		return
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var centre := size / 2.0
	var cb := Palette.enabled()
	var forward := -cam.global_basis.z
	for m: Dictionary in marks:
		# draw_arc's 0 is +x (screen right); our 0 is straight up.
		var mid: float = screen_angle(forward, cam.global_position, m.pos) - PI / 2.0
		draw_arc(centre, RADIUS, mid - SPAN / 2.0, mid + SPAN / 2.0, 16, color_for(m.level, m.alerted, cb), WIDTH, true)
