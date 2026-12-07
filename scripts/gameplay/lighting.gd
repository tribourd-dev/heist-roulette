class_name Lighting
extends Node
## Daytime and lockdown lighting (#149, art spec "Lighting"). Lives in
## main.tscn; follows the synced heist state, so every peer sees the same.
##
## - Day (staging, casing): warm sun, bright sky-coloured ambient, light sky.
## - Lockdown (alarm, and a failed heist): the sun and ambient drop to ~25 %,
##   the level's alarm lights turn into rotating beacons, and police lights
##   pulse out on the street, stronger as the police timer runs down.
## - Beacon colour comes from Palette (colour-blind aware); the alarm also reads
##   from the beacons' motion, the sound and the HUD, never colour alone.
## - Nothing flashes faster than 3 times a second (accessibility).
## Changes blend over BLEND_TIME. The pure parts (mode_for, params) are tested.

const BLEND_TIME := 1.5
## Beacon sweep (turns per second) and police pulse (Hz): both under 3 Hz.
const BEACON_TURNS := 0.8
const POLICE_PULSE_HZ := 1.5
## Where the police lights sit: on the street either side of the van's cab
## (DispatchVan, z 7.4..15.4), mirrored layouts don't change the street.
const POLICE_SPOTS: Array[Vector3] = [Vector3(-7, 2.5, 15), Vector3(7, 2.5, 15)]

const HeistScript := preload("res://scripts/gameplay/heist.gd")
## The ride's depth fog (#400): clear inside the van, the street gone by here (m).
const RIDE_FOG_BEGIN := 25.0
const RIDE_FOG_END := 150.0

@export var sun_path := NodePath("../Sun")
@export var environment_path := NodePath("../WorldEnvironment")

var _sun: DirectionalLight3D
var _env: Environment  # the environment in use: the base, or a level's art profile copy
var _base_env: Environment
var _we: WorldEnvironment
var _profile: ArtProfile  # the level's art profile in use (null = the base look)
var _profile_quality := ""
var _fog_owner := ""  # who set the environment's fog: "ride", "profile" or "" (none)
var _base_shadow_blur := 1.0  # the sun's own shadow edge, size and haze energy (no profile)
var _base_sun_angular := 0.0
var _base_sun_haze := 1.0
var _heist: Node
var _blend := 0.0  # 0 = day, 1 = lockdown
var _time := 0.0
var _police: Array[OmniLight3D] = []
var _beacons := {}  # alarm OmniLight3D -> its SpotLight3D sweep


func _ready() -> void:
	add_to_group("quality_listeners")  # graphics quality (Phase 9): sun shadows
	_sun = get_node_or_null(sun_path) as DirectionalLight3D
	if _sun != null:
		_base_shadow_blur = _sun.shadow_blur
		_base_sun_angular = _sun.light_angular_distance
		_base_sun_haze = _sun.light_volumetric_fog_energy
	apply_quality(Settings.quality_preset(Settings.get_value("graphics_quality")))
	_we = get_node_or_null(environment_path) as WorldEnvironment
	_base_env = _we.environment if _we else null
	_env = _base_env
	for i in POLICE_SPOTS.size():
		var l := OmniLight3D.new()
		l.name = "PoliceLight%d" % i  # i18n-ignore
		l.position = POLICE_SPOTS[i]
		l.omni_range = 18.0
		l.light_energy = 0.0
		add_child(l)
		_police.append(l)


# --- Pure rules (unit-tested) -------------------------------------------------------

## "day" or "lockdown" for a heist state.
static func mode_for(state: int) -> String:
	return "lockdown" if state in [HeistScript.State.ALARM, HeistScript.State.FAILED, HeistScript.State.ASSAULT] else "day"


## Light settings at `blend` (0 = day, 1 = lockdown). `police` 0..1 is how far
## the police timer has run (0 = just tripped, 1 = they're here).
static func params(blend: float, colorblind: bool, police: float) -> Dictionary:
	var b := clampf(blend, 0.0, 1.0)
	return {
		"sun_energy": lerpf(1.3, 0.3, b),
		"sun_color": Color(1.0, 0.95, 0.85).lerp(Color(0.7, 0.75, 0.9), b),
		"ambient_energy": lerpf(1.0, 0.35, b),
		"ambient_color": Color(0.75, 0.82, 0.95).lerp(Color(0.45, 0.45, 0.55), b),
		"background": Color(0.55, 0.7, 0.9).lerp(Color(0.06, 0.06, 0.09), b),
		"beacon_color": Palette.danger(colorblind).lerp(Color(1.0, 0.6, 0.1), 0.35),
		"beacon_energy": 3.0 * b,
		"police_energy": b * lerpf(0.6, 3.0, clampf(police, 0.0, 1.0)),
		"fittings_energy": lerpf(1.4, 0.2, b),  # ceiling panels (#70) dim with the room
	}


# --- Running ------------------------------------------------------------------------

func _process(delta: float) -> void:
	_time += delta
	if _heist == null or not is_instance_valid(_heist):
		_heist = get_tree().get_first_node_in_group("heist")
		if _heist == null:
			return
	var target := 1.0 if mode_for(_heist.state) == "lockdown" else 0.0
	_blend = move_toward(_blend, target, delta / BLEND_TIME)
	var police := 0.0
	if _heist.state == HeistScript.State.ALARM and _heist.police_time() > 0.0:
		police = 1.0 - _heist.time_left / _heist.police_time()
	elif _heist.state == HeistScript.State.FAILED or _heist.state == HeistScript.State.ASSAULT:
		police = 1.0  # they're here
	_select_art_profile()
	var p := params(_blend, Palette.enabled(), police)
	var nights = _heist.get_nights() if _heist.has_method("get_nights") else null
	if nights != null:
		p = nights.light_params(p)  # a power cut (bank nights)
	if _heist.has_method("riding") and _heist.riding() and Network.is_online():
		p = Ride.dusk(p)  # the ride to the job (#400): dusk, and fog down the street
	apply(p)


func apply(p: Dictionary) -> void:
	if _sun:
		_sun.light_energy = p.sun_energy
		_sun.light_color = p.sun_color
	if _env:
		_env.ambient_light_energy = p.ambient_energy
		_env.ambient_light_color = p.ambient_color
		if _profile != null and not _profile.under_bounds.is_empty() and is_inside_tree():
			# Underground (#870) the sky's ambient doesn't reach: the profile's own, by where the camera is.
			var eye := get_viewport().get_camera_3d()
			if eye != null:
				var amb := _profile.ambient_at(eye.global_position, p.ambient_color, p.ambient_energy)
				_env.ambient_light_energy = amb.energy
				_env.ambient_light_color = amb.colour
		_env.background_color = p.background
		var fog: bool = p.get("fog", false)
		# Who owns the fog: the ride (#400), else the level's art profile (#694), else nobody.
		var owner := "ride" if fog else ("profile" if _profile != null and _profile.has_fog(_profile_quality) else "")
		if owner != _fog_owner:
			_fog_owner = owner
			_env.fog_enabled = owner != ""
			if fog:  # the ride (#400): the street's far end melts into the sky
				_env.fog_mode = Environment.FOG_MODE_DEPTH
				_env.fog_depth_begin = RIDE_FOG_BEGIN
				_env.fog_depth_end = RIDE_FOG_END
				_env.fog_depth_curve = 1.0
				_env.fog_density = 1.0
				_env.fog_light_energy = 1.0
				_env.fog_sun_scatter = 0.0
				_env.fog_sky_affect = 1.0
		if fog:
			_env.fog_light_color = p.fog_color
		elif owner == "profile":
			# Warm indoors, cool on the street, by where the camera is; dimmed with the room.
			var cam := get_viewport().get_camera_3d()
			var indoors := _profile.indoors_at(cam.global_position) if cam != null else 0.0
			_profile.apply_fog(_env, indoors, p.ambient_energy)
			# With fog on the engine reads the clear colour as sRGB; without, as it is. Keep the sky as it was.
			_env.background_color = p.background.linear_to_srgb()
	var pulse := sin(_time * TAU * POLICE_PULSE_HZ) * 0.5 + 0.5
	for i in _police.size():
		# Alternate red and blue between the two cars.
		var red := (i % 2 == 0) == (pulse > 0.5)
		_police[i].light_color = Color(1, 0.15, 0.15) if red else Color(0.2, 0.35, 1)
		_police[i].light_energy = p.police_energy
	_update_beacons(p)
	var lvl = _heist.get("level") if _heist != null and is_instance_valid(_heist) else null
	if lvl != null and lvl.has_method("light_fittings_material"):
		var mat: StandardMaterial3D = lvl.light_fittings_material()
		if mat != null:
			mat.emission_energy_multiplier = p.fittings_energy


## Each of the level's alarm lights gets a sweeping spot (a rotating beacon).
func _update_beacons(p: Dictionary) -> void:
	var lvl = _heist.get("level") if _heist else null
	if lvl == null:
		return
	for light in lvl.alarm_lights:
		if not is_instance_valid(light):
			continue
		if not _beacons.has(light) or not is_instance_valid(_beacons[light]):
			var spot := SpotLight3D.new()
			spot.spot_range = 12.0
			spot.spot_angle = 30.0
			light.add_child(spot)
			_beacons[light] = spot
		var s: SpotLight3D = _beacons[light]
		light.light_color = p.beacon_color
		light.light_energy = p.beacon_energy * 0.35
		s.light_color = p.beacon_color
		s.light_energy = p.beacon_energy
		s.rotation = Vector3(-0.35, _time * TAU * BEACON_TURNS, 0)


## The level's art profile (#679/#680): the world gets a copy of the base environment
## with the profile on it, and goes back to the base when the level has none. Only
## levels with art_profile() change; the rest keep today's environment exactly.
func _select_art_profile() -> void:
	var lvl = _heist.get("level") if _heist != null and is_instance_valid(_heist) else null
	var prof: ArtProfile = lvl.art_profile() if lvl != null and lvl.has_method("art_profile") else null
	var quality := str(Settings.get_value("graphics_quality"))
	if prof == _profile and quality == _profile_quality:
		return
	_profile = prof
	_profile_quality = quality
	_env = prof.make_environment(_base_env, quality) if prof != null and _base_env != null else _base_env
	_fog_owner = ""  # a fresh environment: apply() sets its fog again
	if _we != null and _env != null:
		_we.environment = _env
	if _sun != null:  # the sun's shadow edge (#694): the profile's, or the sun's own
		var shadow: Dictionary = prof.sun_shadow(quality) if prof != null else {"blur": _base_shadow_blur, "angular": _base_sun_angular}
		_sun.shadow_blur = shadow.blur
		_sun.light_angular_distance = shadow.angular
		_sun.light_volumetric_fog_energy = prof.volumetric_sun_energy if prof != null else _base_sun_haze


## Settings > graphics quality (Phase 9): the sun's shadows on or off.
func apply_quality(q: Dictionary) -> void:
	if _sun != null:
		_sun.shadow_enabled = q.get("sun_shadows", true)
