class_name ArtProfile
extends Resource
## A map's rendering look (#679/#680): tonemapping, glow, ambient occlusion,
## colour grading. A level opts in with `art_profile() -> ArtProfile`; Lighting
## then gives the world a copy of the main environment with this profile on it.
## Levels without a profile keep today's environment exactly. Fog and the sun,
## ambient and background colours stay with Lighting (it drives them per frame).
## Quality (Settings graphics_quality) gates the costly effects via quality_preset.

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


## The High Street look: a warm, saturated, glowing branch with contact shadows.
static func high_street() -> ArtProfile:
	var p := ArtProfile.new()
	p.tonemap_exposure = 1.1
	p.glow_enabled = true
	p.ssao_enabled = true
	p.grading_enabled = true
	return p


## Which of the profile's effects a graphics quality allows (Settings preset ids). Pure.
static func allowed(quality: String) -> Dictionary:
	match quality:
		"low":
			return {"glow": false, "ssao": false, "ssil": false}
		"medium":
			return {"glow": true, "ssao": true, "ssil": false}
	return {"glow": true, "ssao": true, "ssil": true}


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
	return env
