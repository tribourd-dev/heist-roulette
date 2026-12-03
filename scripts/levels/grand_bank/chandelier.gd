class_name Chandelier
extends GBSetPiece
## The chandelier (Grand Bank set piece 6; stage 4, #354; spec section 5),
## hung in the atrium over the grand hall, a leap from the bridge's rail.
## Leap onto it (hold E at the bridge's rail) and it swings. Stay on longer
## than HOLD_TIME, or have a second person join you, and the chain goes: it
## crashes into the hall (CRASH_NOISE: every guard within earshot comes to
## look), stuns whoever is under it (STUN_R), and scatters four crystals worth
## taking. One of the great distractions, once a heist.
##
## Blooper event: `chandelier_fell` {by: who was on it first, riders, stunned}.
##
## Host-authoritative: `fallen` is synced; every peer drops its own copy (the
## platform and the look) from the moment it sees it, so the fall looks the
## same everywhere.
##
## Stage 5 (#355): the one chandelier in the atrium. It wears the texture
## pack's look (three glowing tiers with brass bands and rods, and its warm
## light), which used to hang, fixed, under the bridge (GBLandmarks); the light
## rides the rig down and goes out when it lands.

## Where it hangs (unmirrored): its platform's top.
const AT := Vector3(0, 6.3, -15.5)
const RADIUS := 1.3
## The bridge's north rail, where you leap from.
const LEAP_AT := Vector3(0, 7.4 + 1.0, -12.1)
const LEAP_TIME := 0.6
const HOLD_TIME := 3.0
const FALL_TIME := 1.0
const FLOOR_Y := 0.15
const CRASH_NOISE := 18.0
const STUN_R := 2.2
const STUN_TIME := 2.5
const CRYSTALS := 4
const CRYSTAL_VALUE := 750
## The pack's three tiers under the platform: [height under its top, radius] (m).
const TIERS := [[-1.45, 0.58], [-1.11, 1.0], [-0.73, 1.42]]

# Synced
var fallen := false

var crystals: Array = []
var _rig: Node3D                 # the platform and the look, together
var _platform: AnimatableBody3D
var _light: OmniLight3D
var _on_for := 0.0               # host: seconds with anyone on it
var _first := 0                  # host: who got on first
var _fall_t := -1.0              # every peer: seconds since it let go (-1: hanging)
var _landed := false             # host
var _sway := 0.0


func _ready() -> void:
	super._ready()
	NetUtil.add_sync(self, [".:fallen"])


func reset() -> void:
	fallen = false
	_on_for = 0.0
	_first = 0
	_landed = false
	_hang_again()
	for c in crystals:
		c.position = _crystal_home(crystals.find(c))


## Every peer: back up on its chain, lit and solid to land on. reset() runs on
## the host only; a client does this when the synced `fallen` turns false
## under a fallen rig (QA, gb-grand: the wreck stayed on the floor, no
## collision, on clients after Play again).
func _hang_again() -> void:
	_fall_t = -1.0
	if _rig != null:
		_rig.position = m(AT)
		_rig.rotation = Vector3.ZERO
	if _light != null:
		_light.visible = true
	if _platform != null:
		_platform.collision_layer = 1


func build_look() -> void:
	_rig = Node3D.new()
	_rig.name = "Rig"
	_rig.position = m(AT)
	add_child(_rig)
	_platform = AnimatableBody3D.new()
	_platform.name = "Platform"
	_platform.sync_to_physics = false
	var cs := CollisionShape3D.new()
	var sh := CylinderShape3D.new()
	sh.radius = RADIUS
	sh.height = 0.2
	cs.shape = sh
	cs.position = Vector3(0, -0.1, 0)
	_platform.add_child(cs)
	_rig.add_child(_platform)
	# The pack's look (GBLandmarks' brass and lamp glow): a brass disc to land on,
	# three glowing tiers under it, each with a brass band and twelve rods.
	var brass := Arch.Buf.new(mirrored)
	var lamp := Arch.Buf.new(mirrored)
	brass.cylinder(Vector3(0, -0.2, 0), RADIUS, RADIUS, 0.2, 16, true, true)
	brass.cylinder(Vector3(0, -0.42, 0), 0.06, 0.06, 0.22, 8)
	for tier: Array in TIERS:
		var y: float = tier[0]
		var r: float = tier[1]
		lamp.cylinder(Vector3(0, y, 0), r * 0.83, r, 0.32, 12, true, true)
		brass.cylinder(Vector3(0, y + 0.27, 0), r + 0.035, r + 0.035, 0.085, 12, true, true)
		for i in 12:
			var a := TAU * i / 12
			brass.cylinder(Vector3(cos(a) * r * 0.94, y, sin(a) * r * 0.94), 0.03, 0.03, 0.35, 6)
	mesh_with("Brass", brass, GBLandmarks.trim_brass(), 60.0, _rig)  # i18n-ignore (node names)
	mesh_with("Glow", lamp, Arch.mat(Color("#ffdc95"), 0.35, 0.0, 1.25), 60.0, _rig)  # i18n-ignore (node names)
	_light = OmniLight3D.new()
	_light.name = "Light"
	_light.position = Vector3(0, -1.0, 0)
	_light.light_color = GBLandmarks.LIGHT
	_light.light_energy = 1.65
	_light.omni_range = 7.5  # short enough not to light the storey under the hall
	_rig.add_child(_light)
	# The chain stays up when it snaps (it isn't part of the rig that falls).
	boxes("Chain", [[AT + Vector3(0, 3.6, 0), Vector3(0.08, 7.2, 0.08)]], Color(0.78, 0.62, 0.3), false, 60.0)  # i18n-ignore (node names)
	target_body("chandelier_leap", "ChandelierLeap", LEAP_AT, Vector3(3.0, 0.8, 0.4))


## The four crystals (light loot, locked until it falls), hanging under it.
func add_crystals() -> void:
	for i in CRYSTALS:
		var c = lvl._add_loot("ChandelierCrystal%d" % (i + 1), Vector3.ZERO, CRYSTAL_VALUE, "petty", true, true)
		c.position = _crystal_home(i)
		c.home = c.position
		crystals.append(c)


func _crystal_home(i: int) -> Vector3:
	var a := TAU * (i + 0.5) / CRYSTALS
	return lvl._m(AT + Vector3(cos(a) * 0.7, -1.75, sin(a) * 0.7))  # under the bottom tier


# --- Pure (tested) ---------------------------------------------------------------------

## Does the chain go? `riders` on it now, `on_for` seconds with anyone on it. Pure.
static func snaps(riders: int, on_for: float) -> bool:
	return riders >= 2 or (riders >= 1 and on_for > HOLD_TIME)


## Is someone standing at `p` (feet, level space, unmirrored) on it? Pure.
static func riding(p: Vector3) -> bool:
	return Vector2(p.x - AT.x, p.z - AT.z).length() <= RADIUS + 0.2 and p.y > AT.y - 0.4 and p.y < AT.y + 1.2


## Its height `t` s after letting go (it falls like anything else). Pure.
static func fall_y(t: float) -> float:
	return maxf(FLOOR_Y, AT.y - 0.5 * 2.0 * (AT.y - FLOOR_Y) / (FALL_TIME * FALL_TIME) * t * t)


# --- Interaction ------------------------------------------------------------------------

func _offer(_target: String, _peer: int) -> Dictionary:
	if fallen:
		return {}
	return {"prompt": "Leap onto the chandelier", "time": LEAP_TIME, "hint": "It won't hold for long"}


func _reach(_target: String) -> float:
	return 2.5


func _use(_target: String, peer: int) -> void:
	if fallen or shove == null:
		return
	var a := Vector3(randf_range(-0.5, 0.5), 0.3, randf_range(-0.5, 0.5))
	shove.place(peer, lvl.to_global(lvl._m(AT + a)))
	print("[setpiece] %d leapt onto the chandelier" % peer)


# --- Host -------------------------------------------------------------------------------------

func _physics_process(delta: float) -> void:
	if _fall_t >= 0.0 and not fallen and not multiplayer.is_server():
		_hang_again()  # Play again on the host
	if _fall_t >= 0.0 or fallen:
		_step_fall(delta)
	if not multiplayer.is_server() or heist == null or not heist.is_active() or fallen:
		return
	var riders: Array[int] = []
	for p in heist.get_free_players():
		var u: Vector3 = lvl.to_local(p.global_position)
		if mirrored:
			u.x = -u.x
		if riding(u):
			riders.append(p.name.to_int())
	if riders.is_empty():
		_on_for = 0.0
		return
	if _first == 0 or not _first in riders:
		_first = riders[0]
	_on_for += delta
	if snaps(riders.size(), _on_for):
		fallen = true
		print("[setpiece] the chandelier's chain snapped (%d on it)" % riders.size())


## Every peer: it drops; the host does the crash when it lands.
func _step_fall(delta: float) -> void:
	if _fall_t < 0.0:
		_fall_t = 0.0
	_fall_t += delta
	var y := fall_y(_fall_t)
	if _rig != null:
		_rig.position = m(Vector3(AT.x, y, AT.z))
		_rig.rotation.z = lerpf(_rig.rotation.z, 0.25, minf(1.0, delta * 3.0))
	if y <= FLOOR_Y and multiplayer.is_server() and not _landed:
		_landed = true
		_crash()
	if y <= FLOOR_Y and _platform != null:
		_platform.collision_layer = 0  # lying in the hall: a wreck to step over, not a wall
	if y <= FLOOR_Y and _light != null:
		_light.visible = false  # the bulbs go with the crash


func _crash() -> void:
	var at := lvl.to_global(lvl._m(Vector3(AT.x, 0, AT.z)))
	heist.make_noise(at, CRASH_NOISE)
	var stunned := 0
	var punches = heist.get_punches() if heist.has_method("get_punches") else null
	for p in heist.get_free_players():
		if near(p.global_position, at, STUN_R) or near(p.global_position, at + Vector3(0, 0.3, 0), STUN_R):
			stunned += 1
			if punches != null:
				punches.stumble(p.name.to_int(), STUN_TIME, p.global_position)
	for g in heist.get_guards():
		if is_instance_valid(g) and not g.is_out() and near(g.global_position, at, STUN_R):
			stunned += 1
			g.shake_off(at, STUN_TIME, 0.8)
	for c in heist.get_civilians():
		if is_instance_valid(c) and not c.is_out() and near(c.global_position, at, STUN_R):
			stunned += 1
			c.tumble(STUN_TIME)
	for i in crystals.size():
		var c = crystals[i]
		c.locked = false
		var a := TAU * (i + 0.5) / crystals.size()
		c.launch(at + Vector3(0, 1.0, 0), Vector3(cos(a) * 3.5, 3.0, sin(a) * 3.5), 0)
	print("[setpiece] the chandelier crashed into the hall: %d stunned" % stunned)
	heist.heist_event.emit("chandelier_fell", {"by": _first, "stunned": stunned})


# --- Every peer: a little swing while someone's on it -----------------------------------------

func _process(delta: float) -> void:
	if _rig == null or fallen or heist == null:
		return
	var on := false
	for p in heist.get_players():
		var u: Vector3 = lvl.to_local(p.global_position)
		if mirrored:
			u.x = -u.x
		if riding(u):
			on = true
	_sway += delta * (2.4 if on else 0.0)
	_rig.rotation.x = sin(_sway) * (0.06 if on else 0.0)
	_rig.rotation.z = cos(_sway * 0.8) * (0.05 if on else 0.0)
