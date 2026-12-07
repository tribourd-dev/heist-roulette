class_name ArtProfile
extends Resource
## A map's rendering look (#679/#680): tonemapping, glow, ambient occlusion,
## colour grading. A level opts in with `art_profile() -> ArtProfile`; Lighting
## then gives the world a copy of the main environment with this profile on it.
## Levels without a profile keep today's environment exactly. The sun, ambient and
## background colours stay with Lighting (it drives them per frame).
## The atmosphere (#694) is opt-in too: depth fog that is warm indoors and cool on
## the street, a softer sun shadow, volumetric haze, a vignette and light shafts
## (the last two are drawn by the level's own atmosphere node, e.g. HSAtmosphere).
## Quality (Settings graphics_quality) gates the costly effects: see allowed().

@export var tonemap_mode: Environment.ToneMapper = Environment.TONE_MAPPER_ACES
@export var tonemap_exposure := 1.0
@export var tonemap_white := 1.0

@export var glow_enabled := false
@export var glow_intensity := 0.6
@export var glow_bloom := 0.05
## Only HDR values above this bloom, so lit walls don't glow; emissives (lamps, signs) do.
@export var glow_hdr_threshold := 1.2

@export var ssao_enabled := false
@export var ssao_radius := 1.2
@export var ssao_intensity := 1.5

@export var ssil_enabled := false

@export var grading_enabled := false
@export var grade_brightness := 1.0
@export var grade_contrast := 1.1
@export var grade_saturation := 1.3

# --- Atmosphere (#694): all off by default ---------------------------------------------------
## Depth fog: nothing near the player, the far end of a view melts into the air.
@export var fog_enabled := false
## Outdoors (the street): cool, starts far, so the street's far end fades.
@export var fog_outdoor_colour := Color(0.62, 0.68, 0.88)
@export var fog_outdoor_begin := 10.0
@export var fog_outdoor_end := 90.0
@export var fog_outdoor_density := 0.6
## Indoors: a warm haze, starts nearer and stays thinner (rooms are short).
@export var fog_indoor_colour := Color(1.0, 0.86, 0.62)
@export var fog_indoor_begin := 5.0
@export var fog_indoor_end := 60.0
@export var fog_indoor_density := 0.18
@export var fog_curve := 1.4
@export var fog_sun_scatter := 0.12
## "Indoors" is inside this box (world space; the level's atmosphere sets it),
## easing to outdoors over indoor_margin metres outside it. No size = always outdoors.
@export var indoor_bounds := AABB()
@export var indoor_margin := 4.0

## Underground (#870): where the sky's ambient light can't reach (a mine). With the camera inside
## any of these boxes (world space; the level's atmosphere sets them), easing over under_margin
## metres outside, the ambient light is this colour and energy instead of the sky's, whatever the
## bank's lights are doing. None = the sky's ambient everywhere.
@export var under_bounds: Array[AABB] = []
@export var under_margin := 1.5
@export var under_ambient_colour := Color(0.8, 0.75, 0.7)
@export var under_ambient_energy := 0.8

## The sun's shadow edge (DirectionalLight3D.shadow_blur; 1 = the engine's default).
@export var shadow_blur := 1.0
## The sun's size in degrees: above 0 its shadows soften with distance (costlier; High only).
@export var sun_angular_distance := 0.0

## Volumetric fog (High only): no density of its own; the level's FogVolumes add the haze.
@export var volumetric_enabled := false
@export var volumetric_albedo := Color(1.0, 0.93, 0.8)
@export var volumetric_length := 48.0
@export var volumetric_anisotropy := 0.55
@export var volumetric_ambient_inject := 0.4
## How much the sun lights the haze (the beams through a roof light).
@export var volumetric_sun_energy := 1.0

## The vignette's strength at the corners (0 = none), drawn by the level's atmosphere.
@export var vignette := 0.0
## Light shafts (the level's atmosphere draws them where the sun falls through a roof).
@export var shafts := 0.0


## The High Street look: a warm, saturated, glowing branch with contact shadows.
static func high_street() -> ArtProfile:
	var p := ArtProfile.new()
	p.tonemap_exposure = 1.1
	p.glow_enabled = true
	p.ssao_enabled = true
	p.grading_enabled = true
	# The atmosphere (#694): the air has depth, the sun falls through the lantern.
	p.fog_enabled = true
	p.shadow_blur = 1.6
	p.sun_angular_distance = 0.25
	p.volumetric_enabled = true
	p.vignette = 0.3
	p.shafts = 1.0
	return p


## Which of the profile's effects a graphics quality allows (Settings preset ids). Pure.
## Depth fog is nearly free and stays on every tier. Low keeps the cheap look; Medium
## adds the soft shadow edge, the vignette and the shafts; High adds the volumetric
## haze and the sun's contact-hardening shadows.
static func allowed(quality: String) -> Dictionary:
	match quality:
		"low":
			return {"glow": false, "ssao": false, "ssil": false, "fog": true, "soft_shadows": false,
				"sun_size": false, "vignette": false, "shafts": false, "volumetric": false}
		"medium":
			return {"glow": true, "ssao": true, "ssil": false, "fog": true, "soft_shadows": true,
				"sun_size": false, "vignette": true, "shafts": true, "volumetric": false}
	return {"glow": true, "ssao": true, "ssil": true, "fog": true, "soft_shadows": true,
		"sun_size": true, "vignette": true, "shafts": true, "volumetric": true}


## 0 (outdoors) to 1 (indoors) for a world point: 1 inside indoor_bounds, easing to 0
## indoor_margin metres outside it. Pure.
func indoors_at(at: Vector3) -> float:
	if not indoor_bounds.has_volume():
		return 0.0
	var lo := indoor_bounds.position
	var hi := indoor_bounds.end
	var d := Vector3(maxf(maxf(lo.x - at.x, at.x - hi.x), 0.0), maxf(maxf(lo.y - at.y, at.y - hi.y), 0.0),
		maxf(maxf(lo.z - at.z, at.z - hi.z), 0.0)).length()
	return 1.0 - smoothstep(0.0, maxf(indoor_margin, 0.01), d)


## 0 (the sky's ambient reaches) to 1 (underground) for a world point: 1 inside any of
## under_bounds, easing to 0 under_margin metres outside the nearest. Pure.
func underground_at(at: Vector3) -> float:
	var best := 0.0
	for box in under_bounds:
		var lo := box.position
		var hi := box.end
		var d := Vector3(maxf(maxf(lo.x - at.x, at.x - hi.x), 0.0), maxf(maxf(lo.y - at.y, at.y - hi.y), 0.0),
			maxf(maxf(lo.z - at.z, at.z - hi.z), 0.0)).length()
		best = maxf(best, 1.0 - smoothstep(0.0, maxf(under_margin, 0.01), d))
	return best


## The ambient light for a camera at `at`, given the sky's (Lighting's `colour` and `energy`):
## {"colour", "energy"}. Underground it is the profile's own warm dark. Pure.
func ambient_at(at: Vector3, colour: Color, energy: float) -> Dictionary:
	var u := underground_at(at)
	return {"colour": colour.lerp(under_ambient_colour, u), "energy": lerpf(energy, under_ambient_energy, u)}


## The depth fog for a camera `indoors` (0..1) with the world lit at `light` (1 = day;
## the lockdown and a power cut dim the fog with the room, so it never glows in the dark). Pure.
func fog_params(indoors: float, light: float) -> Dictionary:
	var t := clampf(indoors, 0.0, 1.0)
	return {
		"colour": fog_outdoor_colour.lerp(fog_indoor_colour, t),
		"begin": lerpf(fog_outdoor_begin, fog_indoor_begin, t),
		"end": lerpf(fog_outdoor_end, fog_indoor_end, t),
		"density": lerpf(fog_outdoor_density, fog_indoor_density, t),
		"energy": clampf(light, 0.0, 1.0),
	}


## Whether this profile's depth fog is on for the quality.
func has_fog(quality: String) -> bool:
	return fog_enabled and allowed(quality).fog


## Puts fog_params on `env` (Lighting, every frame the profile's fog is in use).
func apply_fog(env: Environment, indoors: float, light: float) -> void:
	var f := fog_params(indoors, light)
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_light_color = f.colour
	env.fog_light_energy = f.energy
	env.fog_depth_begin = f.begin
	env.fog_depth_end = f.end
	env.fog_depth_curve = fog_curve
	env.fog_density = f.density
	env.fog_sun_scatter = fog_sun_scatter
	env.fog_sky_affect = 0.0  # the sky keeps Lighting's colour (day, lockdown)


## The sun's shadow settings for the quality: {"blur", "angular"}. Pure.
func sun_shadow(quality: String) -> Dictionary:
	var ok := allowed(quality)
	return {"blur": shadow_blur if ok.soft_shadows else 1.0, "angular": sun_angular_distance if ok.sun_size else 0.0}


## The vignette's strength for the quality (0 = none). Pure.
func vignette_for(quality: String) -> float:
	return vignette if allowed(quality).vignette else 0.0


## The light shafts' strength for the quality (0 = none). Pure.
func shafts_for(quality: String) -> float:
	return shafts if allowed(quality).shafts else 0.0


## A copy of `base` with this profile on it, for the quality. The base is not changed.
func make_environment(base: Environment, quality: String) -> Environment:
	var env: Environment = base.duplicate()
	var ok := allowed(quality)
	env.tonemap_mode = tonemap_mode
	env.tonemap_exposure = tonemap_exposure
	env.tonemap_white = tonemap_white
	env.glow_enabled = glow_enabled and ok.glow
	env.glow_intensity = glow_intensity
	env.glow_bloom = glow_bloom
	env.glow_hdr_threshold = glow_hdr_threshold
	env.ssao_enabled = ssao_enabled and ok.ssao
	env.ssao_radius = ssao_radius
	env.ssao_intensity = ssao_intensity
	env.ssil_enabled = ssil_enabled and ok.ssil
	env.adjustment_enabled = grading_enabled
	env.adjustment_brightness = grade_brightness
	env.adjustment_contrast = grade_contrast
	env.adjustment_saturation = grade_saturation
	if has_fog(quality):
		apply_fog(env, 0.0, 1.0)
	env.volumetric_fog_enabled = volumetric_enabled and ok.volumetric
	if env.volumetric_fog_enabled:
		env.volumetric_fog_density = 0.0  # the level's FogVolumes are the haze
		env.volumetric_fog_albedo = volumetric_albedo
		env.volumetric_fog_length = volumetric_length
		env.volumetric_fog_anisotropy = volumetric_anisotropy
		env.volumetric_fog_ambient_inject = volumetric_ambient_inject
		env.volumetric_fog_sky_affect = 0.0
	return env


## Stops the small pieces under `root` casting sun shadows (#813): a mesh whose longest
## side (in world scale) is under `max_side` metres keeps its look but leaves the sun's
## shadow passes, which draw every caster again for each cascade. Big silhouettes (walls,
## fascia, canopy, lamp posts) are left alone. Returns how many meshes were switched off.
static func trim_small_shadows(root: Node, max_side: float) -> int:
	var n := 0
	for mi: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh == null or mi.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
			continue
		var box := mi.get_aabb().size * mi.global_transform.basis.get_scale().abs()
		if maxf(box.x, maxf(box.y, box.z)) < max_side:
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			n += 1
	return n
