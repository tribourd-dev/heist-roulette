class_name ToonCrew
extends Node3D
## The crew character other players see (#332, replacing #68's mannequin): a
## ToonBody in the player's outfit, their own colour on the belt and their locker
## mask on the head, posed from the player's synced body_state() and from how
## fast this copy really moves.
##
## Remote copies only: your own first-person view keeps its shadow-only capsule.
## Purely visual and local to each peer. Headless builds no meshes, and the
## capsule stays.

## Room between the top of a kit character and its name label (m).
const LABEL_GAP := 0.3
## In the air = the copy's vertical speed falling away faster than FALL_AY m/s²,
## as gravity (20) pulls it the whole way from take-off to landing. Stairs climb
## or descend at a steady speed and only start or end a flight with a blip of a
## tenth of a second or so, too short for ToonBody.AIR_MIN, so they no longer
## read as a jump; they did when any vertical speed over 1.5 m/s counted, and
## every flight of stairs ended in a landing squash (the jiggle, 2026-12-03).
const FALL_AY := -8.0
## How fast (1/s) the measured vertical speed and acceleration follow the copy:
## a snapshot every 33 ms (NetUtil.MOVE_EVERY) is smoothed over about one.
const FOLLOW := 30.0

var player: Node3D
var toon: ToonBody
var _look_key := ""
var _skin: ToonKitSkin
var _label_y := -1.0  # the name label's own height, before _lift_label()
var _last_pos := Vector3.INF
var _speed := 0.0
var _vy := 0.0  # smoothed vertical speed (a remote copy never knows is_on_floor())
var _ay := 0.0  # smoothed vertical acceleration


## Adds a cartoon body to a remote `player` copy. Returns it (or null for our own).
static func attach(p: Node3D, force_build := false) -> ToonCrew:
	if p.is_multiplayer_authority() and not force_build:
		return null
	var b := ToonCrew.new()
	b.name = "ToonCrew"
	b.player = p
	b.toon = ToonBody.new()
	b.toon.name = "ToonBody"
	b.toon.force_build = force_build
	b.add_child(b.toon)
	p.add_child(b)
	return b


func _ready() -> void:
	if toon.built:
		_hide_capsule()
		if ToonKitSkin.enabled:  # the character kit draws it (#423; not with --bean-bodies)
			_skin = ToonKitSkin.attach(toon, str(player.name).to_int())


## The capsule, its bands and its box mask give way to the body.
func _hide_capsule() -> void:
	for n in ["Body", "ColourBand", "TrimBand", "Head/Mask"]:  # i18n-ignore (node names)
		var node := player.get_node_or_null(n) as Node3D
		if node != null:
			node.visible = false
			node.set_meta("crew_body_hidden", true)  # player.gd keeps them hidden


## Rising or falling fast enough to be a jump or a fall (not a ramp walk).
func airborne() -> bool:
	return is_falling(_ay)


## Pure: in the air, for a smoothed vertical acceleration (m/s²).
static func is_falling(ay: float) -> bool:
	return ay < FALL_AY


func _process(delta: float) -> void:
	if player == null or not player.has_method("body_state"):
		return
	var s: Dictionary = player.call("body_state")
	var pos := player.global_position
	if not (is_finite(_vy) and is_finite(_ay) and is_finite(_speed)):
		_vy = 0.0  # a bad sample would leave these NaN for good
		_ay = 0.0
		_speed = 0.0
	if _last_pos != Vector3.INF and pos.is_finite() and pos.distance_to(_last_pos) > NetInterp.SNAP_DISTANCE:
		_vy = 0.0  # a teleport (Play again, a respawn): no run, no fall, no landing
		_ay = 0.0
		_last_pos = pos
	if _last_pos != Vector3.INF and delta > 0.0 and pos.is_finite():
		var flat := Vector2(pos.x - _last_pos.x, pos.z - _last_pos.z).length() / delta
		_speed = lerpf(_speed, flat, clampf(delta * 8.0, 0.0, 1.0))
		var vy := lerpf(_vy, (pos.y - _last_pos.y) / delta, clampf(delta * FOLLOW, 0.0, 1.0))
		_ay = lerpf(_ay, (vy - _vy) / delta, clampf(delta * FOLLOW, 0.0, 1.0))
		_vy = vy
	_last_pos = pos if pos.is_finite() else _last_pos
	s["speed"] = _speed
	s["airborne"] = airborne()
	if toon.built:
		var key := str(s.get("outfit_look", {})) + str(s.get("mask_look", {}))
		if key != _look_key:
			_look_key = key
			var col: Color = player.call("color_for_peer", str(player.name).to_int()) if player.has_method("color_for_peer") else Color.WHITE
			toon.set_look(s.get("outfit_look", {}), col, s.get("mask_look", {}))
	if _skin != null:
		_skin.set_appearance(s.get("toon_look", {}))
		_lift_label()
	toon.apply_state(s, delta)


## The name label floats over the kit character's head or mask, however tall (#423).
func _lift_label() -> void:
	var label := player.get_node_or_null("NameLabel") as Node3D  # i18n-ignore (node name)
	if label == null:
		return
	if _label_y < 0.0:
		_label_y = label.position.y
	label.position.y = maxf(_label_y, toon.position.y + _skin.kit.top() * toon.scale.y + LABEL_GAP)
