class_name HSAtmosphere
extends Node3D
## The High Street Branch's air (#694, art bible: "warm light falls through the
## branch"). Everything the art profile's atmosphere needs a place for:
## - **indoors**: the building's box, given to the profile, so Lighting's depth
##   fog is a warm haze inside and a cool one on the street (ArtProfile.indoors_at);
## - **the light shafts** through the atrium's lantern: one box drawn with a shader
##   that works out, for every pixel, how much of its view ray is in the sun's beam
##   (the roof's hole, sheared along the sun, cut by the mezzanine's slab and
##   striped by the lantern's rafters). No fog pass and no extra light: Medium and High;
## - **the haze** (High): FogVolumes over the hall, the atrium and the café, lit by
##   the room lights and the sun through the lantern (volumetric fog);
## - **dust motes** drifting in the beam (Medium and High);
## - **the vignette**: a gentle plum darkening of the corners, under every HUD layer.
## Visual only: no colliders, nothing on the navmesh, nothing synced. The graphics
## quality picks what shows (ArtProfile.allowed); the shafts and the motes fade with
## the sun (the lockdown, a power cut). Other maps have none of this.

## The direction the sun's light travels in main.tscn (the Sun's -Z), until the real
## Sun is found in the tree.
const SUN_DIR := Vector3(-0.321, -0.766, -0.557)
## The sun's day energy (Lighting.params at blend 0): the shafts are full at this.
const SUN_DAY := 1.3
## The old mine's boxes (under_bounds): the ease at their edges, how far they stop short of a wall the
## bank is behind, and how far over a floor they reach (m).
const UNDER_MARGIN := 0.5
const UNDER_PULL := 0.2
const UNDER_HEAD := 3.0

## The lantern's rafters stand this far apart (build_high_street_hall.py: 20 bays over 22 m).
const RAFTER_BAY := 1.1
const SHAFT_COLOUR := Color(1.0, 0.86, 0.58)
## With the volumetric haze on (High) the sun already lights the air: the drawn shafts ease off.
const SHAFT_WITH_HAZE := 0.7

## The haze boxes (unmirrored): [name, box, density]. The hall and the atrium up to the roof (the
## lantern itself stays clear: fully sunlit haze there washes its frame out), the loans bay, the café.
const HAZE: Array = [
	["HallHaze", AABB(Vector3(-22, 0, -18), Vector3(34, 7.4, 18)), 0.006],
	["LoansHaze", AABB(Vector3(12, 0, -18), Vector3(10, 3.5, 18)), 0.0065],
	["CafeHaze", AABB(Vector3(-32, 0, -14), Vector3(10, 3.5, 14)), 0.008],
]
const HAZE_ALBEDO := Color(1.0, 0.9, 0.72)

const MOTES := 90
const VIGNETTE_TINT := Color(0.13, 0.06, 0.16)

const SHAFT_SHADER := """
shader_type spatial;
render_mode unshaded, blend_add, cull_front, depth_test_disabled, depth_draw_never, shadows_disabled, fog_disabled;
// Light shafts through a roof light (HSAtmosphere). In a space sheared along the sun
// the beam is two upright boxes (above and below the slab it passes), so the length
// of a view ray inside it is exact; a few samples add the rafters and a soft edge.
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest, repeat_disable;
uniform vec4 hole = vec4(-16.0, -14.0, 6.0, -4.0);  // the roof's hole: min x, min z, max x, max z
uniform float roof_y = 7.4;
uniform float slab_y = 3.7;
uniform float floor_y = 0.0;
uniform vec2 shear = vec2(0.42, 0.73);  // towards the sun: xz per metre of height
uniform vec3 colour : source_color = vec3(1.0, 0.86, 0.58);
uniform float strength = 1.0;
uniform float density = 0.055;
uniform float bay = 1.1;  // the rafters, along x
uniform float purlin_bays = 6.0;  // the purlins and the ridge split the hole this many times along z
uniform float bar_shadow = 0.6;
uniform float bay_vary = 0.45;
uniform float edge_soft = 0.6;
varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float ign(vec2 p) {
	return fract(52.9829189 * fract(dot(p, vec2(0.06711056, 0.00583715))));
}

// The lit length of the ray inside one box of the beam, times its pattern.
float lit(vec3 ro, vec3 rd, vec3 lo, vec3 hi, float far, float jitter) {
	vec3 inv = 1.0 / rd;
	vec3 t0 = (lo - ro) * inv;
	vec3 t1 = (hi - ro) * inv;
	vec3 tmin = min(t0, t1);
	vec3 tmax = max(t0, t1);
	float tn = max(max(tmin.x, tmin.y), max(tmin.z, 0.0));
	float tf = min(min(min(tmax.x, tmax.y), tmax.z), far);
	if (tf <= tn) {
		return 0.0;
	}
	float sum = 0.0;
	for (int i = 0; i < 8; i++) {
		vec3 p = ro + rd * mix(tn, tf, (float(i) + jitter) / 8.0);
		float b = (p.x - hole.x) / bay;
		float s = fract(b);
		float bar = smoothstep(0.0, 0.2, s) * smoothstep(1.0, 0.8, s);
		// Some bays are brighter than others: the beam reads as rays, not as a slab.
		bar *= 1.0 - bay_vary * fract(sin(floor(b) * 12.9898) * 43758.5453);
		float c = (p.z - hole.y) / (hole.w - hole.y) * purlin_bays;
		float t = fract(c);
		float slab = smoothstep(0.0, 0.22, t) * smoothstep(1.0, 0.78, t);
		slab *= 1.0 - bay_vary * fract(sin((floor(c) + 7.0) * 78.233) * 43758.5453);
		bar = mix(1.0 - bar_shadow, 1.0, bar) * mix(1.0 - bar_shadow, 1.0, slab);
		vec2 e = min(p.xz - lo.xz, hi.xz - p.xz);
		float edge = smoothstep(0.0, edge_soft, min(e.x, e.y));
		sum += edge * bar;
	}
	return (tf - tn) * sum / 8.0;
}

void fragment() {
	vec3 ro = CAMERA_POSITION_WORLD;
	vec3 rd = normalize(wpos - ro);
	float depth = texture(depth_tex, SCREEN_UV).x;
	vec4 view = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, depth, 1.0);
	float far = length(view.xyz / view.w);
	// Into the sheared space: a point moves along the sun's ray to the roof's height.
	vec3 sro = vec3(ro.x + shear.x * (roof_y - ro.y), ro.y, ro.z + shear.y * (roof_y - ro.y));
	vec3 srd = vec3(rd.x - shear.x * rd.y, rd.y, rd.z - shear.y * rd.y);
	srd = sign(srd + 1e-9) * max(abs(srd), vec3(1e-5));
	float jitter = ign(FRAGCOORD.xy);
	// Above the slab: the whole hole. Below it: what also passes the slab's own hole.
	vec2 pass = shear * (roof_y - slab_y);
	vec2 lo2 = max(hole.xy, hole.xy + pass);
	vec2 hi2 = min(hole.zw, hole.zw + pass);
	float len = lit(sro, srd, vec3(hole.x, slab_y, hole.y), vec3(hole.z, roof_y, hole.w), far, jitter);
	if (hi2.x > lo2.x && hi2.y > lo2.y) {
		len += lit(sro, srd, vec3(lo2.x, floor_y, lo2.y), vec3(hi2.x, slab_y, hi2.y), far, jitter);
	}
	// Brighter looking up the beam towards the sun.
	vec3 to_sun = normalize(vec3(shear.x, 1.0, shear.y));
	float phase = 0.75 + 0.6 * pow(max(dot(rd, to_sun), 0.0), 3.0);
	ALBEDO = colour * strength * phase * (1.0 - exp(-density * len));
}
"""

const MOTE_SHADER := """
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
// A dust mote in the beam (HSAtmosphere): a soft dot that faces the camera and twinkles.
uniform vec3 colour : source_color = vec3(1.0, 0.9, 0.7);
uniform float strength = 1.0;
varying float fade;

void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	fade = COLOR.a;
}

void fragment() {
	float d = length(UV - 0.5) * 2.0;
	ALBEDO = colour * strength * fade * smoothstep(1.0, 0.2, d);
}
"""

const VIGNETTE_SHADER := """
shader_type canvas_item;
// A gentle vignette (HSAtmosphere): the corners ease into a dark plum.
uniform vec3 tint : source_color = vec3(0.13, 0.06, 0.16);
uniform float strength = 0.3;
uniform float inner = 0.62;
uniform float outer = 1.45;

void fragment() {
	float r = length((UV - 0.5) * 2.0);
	COLOR = vec4(tint, smoothstep(inner, outer, r) * strength);
}
"""

var shafts: MeshInstance3D
var motes: CPUParticles3D
var haze: Array[FogVolume] = []
var vignette: CanvasLayer

var _lvl: Level
var _profile: ArtProfile
var _sun: DirectionalLight3D
var _sun_dir := SUN_DIR
var _quality := ""
var _shaft_mat: ShaderMaterial
var _mote_mat: ShaderMaterial
var _vignette_mat: ShaderMaterial


## Adds the atmosphere to `lvl` (HighStreetLevel.build_target). `lvl` has art_profile().
static func build(lvl: Level) -> HSAtmosphere:
	var a := HSAtmosphere.new()
	a.name = "Atmosphere"  # i18n-ignore (node names)
	a._lvl = lvl
	a._profile = lvl.art_profile()
	a._profile.indoor_bounds = indoor_bounds(lvl.mirrored)
	a._profile.under_bounds = under_bounds(lvl.mirrored)
	a._profile.under_margin = UNDER_MARGIN
	a._build_haze()
	a._build_shafts()
	a._build_motes()
	a._build_vignette()
	lvl.add_child(a, true)
	return a


# --- Pure rules (unit-tested) ---------------------------------------------------------------

## The building's box: the bank's block and the café, the basements up to just under
## the roof (on the roof you are outdoors). Mirrored layouts flip x.
static func indoor_bounds(mirrored: bool) -> AABB:
	var x0 := HSRooms.PLAN.position.x  # the café's outer wall
	var x1 := HSRooms.BLOCK.end.x  # the yard and the alley are outdoors
	var lo := Vector3(-x1 if mirrored else x0, Storey.y(-2) - 1.0, HSRooms.BLOCK.position.y)
	return AABB(lo, Vector3(x1 - x0, Storey.y(2) - 1.9 - lo.y, HSRooms.BLOCK.size.y))


## The old mine's boxes (#870): where the sky's ambient light doesn't reach, so unlit rock falls to a
## warm dark instead of the sky's blue (ArtProfile.ambient_at). Three, overlapping, in plan space: the
## pit bottom; the road east of it (the squeeze, the incline, the landing and the stope: every storey
## of that strip is the mine's); the drift and the chamber under the vault. Each stops UNDER_PULL short
## of a wall the bank is behind and UNDER_HEAD over its floor, so with UNDER_MARGIN a camera in the
## vault, the gate hall or the strongroom next door is never in it; the cellar's doorway is where it
## eases in. Mirrored layouts flip x.
static func under_bounds(mirrored: bool) -> Array[AABB]:
	var b1 := Storey.y(-1)
	var b3 := Storey.y(-3)
	var p := UNDER_PULL
	var out: Array[AABB] = []
	# [min x, max x, min z, max z, floor, top]
	for box: Array in [[-32.0 + p, -22.0 - p, -38.0 + p, -26.0 - 0.5, b1, b1 + UNDER_HEAD],
			[-22.5, 0.5, -38.0 + p, -34.0 - p, b3, b1 + UNDER_HEAD],
			[-15.0 + p, 3.0 - p, -38.0 + p, -26.0 - p, b3, b3 + UNDER_HEAD]]:
		var x0: float = -box[1] if mirrored else box[0]
		out.append(AABB(Vector3(x0, box[4] - 0.3, box[2]), Vector3(box[1] - box[0], box[5] - box[4] + 0.3, box[3] - box[2])))
	return out


## The roof's hole as the shader wants it (min x, min z, max x, max z), mirrored with the layout.
static func hole_rect(mirrored: bool) -> Vector4:
	var r := HSHall.ROOF_HOLE
	if mirrored:
		return Vector4(-r.end.x, r.position.y, -r.position.x, r.end.y)
	return Vector4(r.position.x, r.position.y, r.end.x, r.end.y)


## Towards the sun, as xz per metre of height, for light travelling along `dir`.
static func shear_for(dir: Vector3) -> Vector2:
	var up := -dir
	if up.y < 0.05:  # a sun at or under the horizon: no beam to shear
		return Vector2.ZERO
	return Vector2(up.x, up.z) / up.y


## The box the beam fits in, roof to floor: the hole and the hole moved along the sun.
static func shaft_bounds(hole: Vector4, shear: Vector2, roof_y: float, floor_y: float) -> AABB:
	var drop := shear * (roof_y - floor_y)  # the floor's patch is this far from under the hole
	var lo := Vector2(minf(hole.x, hole.x - drop.x), minf(hole.y, hole.y - drop.y))
	var hi := Vector2(maxf(hole.z, hole.z - drop.x), maxf(hole.w, hole.w - drop.y))
	return AABB(Vector3(lo.x, floor_y, lo.y), Vector3(hi.x - lo.x, roof_y - floor_y, hi.y - lo.y))


## How strong the shafts are: the profile's strength for the quality, by the sun's
## energy (the lockdown and a power cut dim them), eased off when the haze is on. Pure.
static func shaft_strength(profile: ArtProfile, quality: String, sun_energy: float) -> float:
	var s := profile.shafts_for(quality) * clampf(sun_energy / SUN_DAY, 0.0, 1.0)
	if profile.volumetric_enabled and ArtProfile.allowed(quality).volumetric:
		s *= SHAFT_WITH_HAZE
	return s


# --- Building -------------------------------------------------------------------------------

func _build_haze() -> void:
	for row: Array in HAZE:
		var box: AABB = row[1]
		var fog := FogVolume.new()
		fog.name = row[0]
		fog.shape = RenderingServer.FOG_VOLUME_SHAPE_BOX
		fog.size = box.size
		fog.position = _lvl._m(box.get_center())
		var mat := FogMaterial.new()
		mat.density = row[2]
		mat.albedo = HAZE_ALBEDO
		mat.edge_fade = 0.35
		fog.material = mat
		add_child(fog, true)
		haze.append(fog)


func _build_shafts() -> void:
	shafts = MeshInstance3D.new()
	shafts.name = "LightShafts"  # i18n-ignore
	shafts.mesh = BoxMesh.new()
	shafts.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var shader := Shader.new()
	shader.code = SHAFT_SHADER
	_shaft_mat = ShaderMaterial.new()
	_shaft_mat.shader = shader
	_shaft_mat.render_priority = 1  # after the glass it shines through
	_shaft_mat.set_shader_parameter("colour", SHAFT_COLOUR)
	_shaft_mat.set_shader_parameter("bay", RAFTER_BAY)
	shafts.material_override = _shaft_mat
	add_child(shafts, true)
	_aim_shafts()


## The shafts' box and the shader's beam for the sun's direction.
func _aim_shafts() -> void:
	var hole := hole_rect(_lvl.mirrored)
	var shear := shear_for(_sun_dir)
	var roof := Storey.y(2)
	var box := shaft_bounds(hole, shear, roof, 0.0)
	(shafts.mesh as BoxMesh).size = box.size
	shafts.position = box.get_center()
	_shaft_mat.set_shader_parameter("hole", hole)
	_shaft_mat.set_shader_parameter("shear", shear)
	_shaft_mat.set_shader_parameter("roof_y", roof)
	_shaft_mat.set_shader_parameter("slab_y", Storey.y(1))
	_shaft_mat.set_shader_parameter("floor_y", 0.0)
	if motes != null:
		_aim_motes()


func _build_motes() -> void:
	motes = CPUParticles3D.new()
	motes.name = "DustMotes"  # i18n-ignore
	motes.amount = MOTES
	motes.lifetime = 9.0
	motes.preprocess = 9.0
	motes.randomness = 1.0
	motes.local_coords = true
	motes.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	motes.direction = Vector3(0.3, -1.0, 0.2)
	motes.spread = 60.0
	motes.gravity = Vector3.ZERO
	motes.initial_velocity_min = 0.03
	motes.initial_velocity_max = 0.12
	motes.scale_amount_min = 0.5
	motes.scale_amount_max = 1.3
	var ramp := Gradient.new()  # in, twinkle, out
	ramp.offsets = PackedFloat32Array([0.0, 0.15, 0.5, 0.85, 1.0])
	ramp.colors = PackedColorArray([Color(1, 1, 1, 0), Color(1, 1, 1, 1), Color(1, 1, 1, 0.45), Color(1, 1, 1, 1), Color(1, 1, 1, 0)])
	motes.color_ramp = ramp
	var quad := QuadMesh.new()
	quad.size = Vector2(0.035, 0.035)
	motes.mesh = quad
	var shader := Shader.new()
	shader.code = MOTE_SHADER
	_mote_mat = ShaderMaterial.new()
	_mote_mat.shader = shader
	motes.material_override = _mote_mat
	motes.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(motes, true)
	_aim_motes()


## The motes drift in the beam's lower half (where the players are): a box leaning along the sun.
func _aim_motes() -> void:
	var hole := hole_rect(_lvl.mirrored)
	var shear := shear_for(_sun_dir)
	var top := Storey.y(1) + 1.5
	var mid_y := top / 2.0
	# The beam under the slab (the shader's lower box), at half height.
	var passed := shear * (Storey.y(2) - Storey.y(1))
	var lo := Vector2(maxf(hole.x, hole.x + passed.x), maxf(hole.y, hole.y + passed.y))
	var hi := Vector2(minf(hole.z, hole.z + passed.x), minf(hole.w, hole.w + passed.y))
	var centre := (lo + hi) / 2.0 - shear * (Storey.y(2) - mid_y)
	var up := Vector3(shear.x, 1.0, shear.y).normalized()
	var side := Vector3.RIGHT
	motes.transform = Transform3D(Basis(side, up, side.cross(up).normalized()), Vector3(centre.x, mid_y, centre.y))
	motes.emission_box_extents = Vector3(maxf((hi.x - lo.x) / 2.0 - 0.5, 0.5), top / 2.0 / up.y, maxf((hi.y - lo.y) / 2.0 * up.y - 0.4, 0.5))


func _build_vignette() -> void:
	vignette = CanvasLayer.new()
	vignette.name = "AtmosphereVignette"  # i18n-ignore
	vignette.layer = -1  # over the world, under the HUD and every menu
	var rect := ColorRect.new()
	rect.name = "Rect"  # i18n-ignore
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var shader := Shader.new()
	shader.code = VIGNETTE_SHADER
	_vignette_mat = ShaderMaterial.new()
	_vignette_mat.shader = shader
	_vignette_mat.set_shader_parameter("tint", VIGNETTE_TINT)
	rect.material = _vignette_mat
	vignette.add_child(rect)
	add_child(vignette, true)


# --- Running --------------------------------------------------------------------------------

func _ready() -> void:
	add_to_group("quality_listeners")  # Settings > graphics quality
	_sun = get_tree().root.find_child("Sun", true, false) as DirectionalLight3D  # i18n-ignore
	if _sun != null:
		var dir := -_sun.global_transform.basis.z.normalized()
		if not dir.is_equal_approx(_sun_dir):
			_sun_dir = dir
			_aim_shafts()
	apply_quality({})


## Settings > graphics quality changed (or the level just started): show what the tier allows.
func apply_quality(_q: Dictionary) -> void:
	_quality = str(Settings.get_value("graphics_quality"))
	var ok := ArtProfile.allowed(_quality)
	var volumetric: bool = _profile.volumetric_enabled and ok.volumetric
	for fog in haze:
		fog.visible = volumetric
	var has_shafts := _profile.shafts_for(_quality) > 0.0 and shear_for(_sun_dir) != Vector2.ZERO
	shafts.visible = has_shafts
	motes.visible = has_shafts
	motes.emitting = has_shafts
	var v := _profile.vignette_for(_quality)
	vignette.visible = v > 0.0
	_vignette_mat.set_shader_parameter("strength", v)
	_process(0.0)


func _process(_delta: float) -> void:
	if not shafts.visible:
		return
	var energy := _sun.light_energy if _sun != null and _sun.visible else SUN_DAY
	var s := shaft_strength(_profile, _quality, energy)
	_shaft_mat.set_shader_parameter("strength", s)
	_mote_mat.set_shader_parameter("strength", s * 1.6)
