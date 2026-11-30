class_name NpcBody
extends Node3D
## A rigged, animated low-poly body for an NPC (guards, police, civilians, staff).
## The models and clips are Quaternius' CC0 Universal Animation Library
## mannequins (docs/ASSET_MANIFEST.md), retargeted at import to Godot's humanoid
## profile (scenes/npc/bone_map_*.tres, set in the .glb.import files), so every
## clip plays on both bodies.
##
## Purely visual and local: each peer animates from the NPC's synced state and
## from how fast the NPC really moves (interpolated positions). The NPC keeps its
## own collision; this only replaces the capsule mesh. Headless runs (servers,
## tests, CI) build no model unless force_build is set; the pose logic still runs.
##
## Usage: NpcBody.for_role("guard", seed_name) once, then set_pose("cower")
## (or "" for walk/run/idle by speed) from the NPC's _process.

const BODY_M := "res://assets/models/shared/char_npc_m.glb"
const BODY_F := "res://assets/models/shared/char_npc_f.glb"
const EXTRA_ANIMS := "res://assets/models/shared/npc_anims_extra.glb"
const BLEND := 0.25
## Horizontal speed (m/s) above which the body walks, then runs.
const WALK_AT := 0.35
const RUN_AT := 2.8

## pose -> clip, or [clip, fraction] to hold one frame. A pose holds even while
## the NPC is moved (dragged, escorted). "" (no pose) is locomotion.
## Picked from contact sheets (tools/npc_contact_sheet.gd).
const POSES := {
	"cower": "Crouch_Idle",  # i18n-ignore (clip/bone names)
	"tied": ["LayToIdle", 0.0],  # face down on the floor  # i18n-ignore (clip/bone names)
	"out": "Death01",  # collapses, then stays down
	"hands_up": "Pistol_Aim_Up",  # no pistol: both hands up  # i18n-ignore (clip/bone names)
	"phone": "Idle_TalkingPhone",  # i18n-ignore (clip/bone names)
	"talk": "Idle_Talking",  # i18n-ignore (clip/bone names)
	"work": "Fixing_Kneeling",  # i18n-ignore (clip/bone names)
	"interact": "Interact",  # i18n-ignore (clip/bone names)
	"no": "Idle_No",  # i18n-ignore (clip/bone names)
	"yes": "Yes",  # i18n-ignore (clip/bone names)
	"arms_folded": "Idle_FoldArms",  # i18n-ignore (clip/bone names)
	"lean": "Idle_Rail",  # i18n-ignore (clip/bone names)
	"coffee": "Consume",  # i18n-ignore (clip/bone names)
	"torch": "Idle_Torch",  # i18n-ignore (clip/bone names)
	"pistol": "Pistol_Idle",  # i18n-ignore (clip/bone names)
	"aim": "Pistol_Aim_Neutral",  # crew aiming down sights (#68)  # i18n-ignore (clip/bone names)
	"shocked": "Hit_Chest",  # i18n-ignore (clip/bone names)
}

## Role looks: outfit tint, trim (the joints), locomotion clips, a cap.
const ROLES := {
	"guard": {"tint": Color(0.14, 0.19, 0.38), "trim": Color(0.06, 0.06, 0.08), "idle": "Idle_Torch",  # i18n-ignore (clip/bone names)
		"walk": "Walk_Formal", "run": "Sprint", "cap": Color(0.05, 0.05, 0.1)},  # i18n-ignore (clip/bone names)
	"police": {"tint": Color(0.08, 0.08, 0.1), "trim": Color(0.95, 0.85, 0.1), "idle": "Pistol_Idle",  # i18n-ignore (clip/bone names)
		"walk": "Walk", "run": "Sprint", "cap": Color(0.04, 0.04, 0.06)},  # i18n-ignore (clip/bone names)
	"staff": {"trim": Color(0.12, 0.14, 0.3), "idle": "Idle", "walk": "Walk_Formal", "run": "Sprint"},  # i18n-ignore (clip/bone names)
	"civilian": {"trim": Color(0.2, 0.18, 0.17), "idle": "Idle", "walk": "Walk", "run": "Sprint"},  # i18n-ignore (clip/bone names)
}

static var _library: AnimationLibrary = null

## Build the model even when headless (tests, tools).
var force_build := false
var female := false
## Overall size (people vary).
var height := 1.0
var tint := Color(0.55, 0.55, 0.6)
## Outfit finish (crew outfits, #68): metallic shine and a glow in the tint.
var metal := 0.0
var glow := 0.0
var trim := Color(0.15, 0.15, 0.17)
var cap_color := Color(0, 0, 0, 0)  # alpha 0 = no cap
var idle_clip := "Idle"  # i18n-ignore (clip/bone names)
var walk_clip := "Walk"  # i18n-ignore (clip/bone names)
var run_clip := "Sprint"  # i18n-ignore (clip/bone names)
## Real speeds that match the clips' stride (playback scales around them).
var walk_ref_speed := 1.6
var run_ref_speed := 5.0

var speed := 0.0
var _model: Node3D
var _anim: AnimationPlayer
var _skeleton: Skeleton3D
var _clip := ""
var _pose := ""
var _last_pos := Vector3.INF


## A body dressed for `role` ("guard", "police", "staff", "civilian"). `seed_name`
## (the NPC's node name) picks the build, so every peer sees the same person.
## `color` is the outfit for staff and civilians (their existing colours).
static func for_role(role: String, seed_name: String, color := Color(0.55, 0.55, 0.6)) -> NpcBody:
	var b := NpcBody.new()
	b.name = "NpcBody"
	var r: Dictionary = ROLES.get(role, ROLES.civilian)
	var h := absi(hash(seed_name))
	b.female = role != "police" and h % 2 == 1  # police are one uniform build
	b.height = 0.94 + float(h / 2 % 13) * 0.01  # 0.94..1.06
	b.tint = r.get("tint", color)
	b.trim = r.trim
	b.idle_clip = r.idle
	b.walk_clip = r.walk
	b.run_clip = r.run
	b.cap_color = r.get("cap", Color(0, 0, 0, 0))
	return b


static func should_build() -> bool:
	return DisplayServer.get_name() != "headless"


## Both clip sets in one library: the male body's 46 and the extra 43.
static func library() -> AnimationLibrary:
	if _library != null:
		return _library
	_library = AnimationLibrary.new()
	for path in [BODY_M, EXTRA_ANIMS]:
		var scene: Node = load(path).instantiate()
		var ap: AnimationPlayer = scene.get_node_or_null("AnimationPlayer")
		if ap != null:
			var lib := ap.get_animation_library("")
			for n in lib.get_animation_list():
				if not _library.has_animation(n):
					_library.add_animation(n, lib.get_animation(n))
		scene.free()
	return _library


## The clip a pose plays, "" for none. Pure.
static func clip_for(pose: String) -> String:
	var p = POSES.get(pose, "")
	return p[0] if p is Array else p


## Locomotion clip for a horizontal speed. Pure.
static func locomotion(spd: float, idle: String, walk: String, run: String) -> String:
	if spd >= RUN_AT:
		return run
	if spd >= WALK_AT:
		return walk
	return idle


func is_built() -> bool:
	return _model != null


func _ready() -> void:
	if not (force_build or should_build()):
		return
	_model = load(BODY_F if female else BODY_M).instantiate()
	_model.scale = Vector3.ONE * height
	_model.rotation.y = PI  # the glTF faces +Z; NPCs face -Z (Godot forward)
	add_child(_model)
	var old := _model.get_node_or_null("AnimationPlayer")
	if old != null:
		old.free()
	_skeleton = _model.find_child("GeneralSkeleton", true, false)
	_anim = AnimationPlayer.new()
	_model.add_child(_anim)
	_anim.add_animation_library("", library())
	_paint()
	if cap_color.a > 0.0:
		_add_cap()
	_apply(idle_clip, 0.0)


## Tint the mannequin: the main surface is the outfit, the joints the trim.
func _paint() -> void:
	for mi: MeshInstance3D in _model.find_children("*", "MeshInstance3D", true, false):
		for s in mi.mesh.get_surface_count():
			var src := mi.mesh.surface_get_material(s)
			var mat := StandardMaterial3D.new()
			var joint := src != null and src.resource_name.contains("Joint")  # i18n-ignore (clip/bone names)
			mat.albedo_color = trim if joint else tint
			mat.roughness = 0.85
			if not joint and metal > 0.0:
				mat.metallic = metal
				mat.roughness = 0.3
			if not joint and glow > 0.0:
				mat.emission_enabled = true
				mat.emission = tint
				mat.emission_energy_multiplier = glow
			mi.set_surface_override_material(s, mat)


## A peaked cap for guards and police, riding on the head bone.
func _add_cap() -> void:
	var att := BoneAttachment3D.new()
	att.bone_name = "Head"  # i18n-ignore (clip/bone names)
	_skeleton.add_child(att)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = cap_color
	var crown := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.105
	cm.bottom_radius = 0.115
	cm.height = 0.09
	cm.material = mat
	crown.mesh = cm
	crown.position = Vector3(0, 0.2, 0.0)
	att.add_child(crown)
	var peak := MeshInstance3D.new()
	var pm := BoxMesh.new()
	pm.size = Vector3(0.2, 0.015, 0.09)
	pm.material = mat
	peak.mesh = pm
	peak.position = Vector3(0, 0.16, 0.12)
	att.add_child(peak)


## "" = locomotion by speed; else a POSES key. Call every frame or on change.
func set_pose(pose: String) -> void:
	_pose = pose


func get_pose() -> String:
	return _pose


func _process(delta: float) -> void:
	var p := global_position
	if _last_pos != Vector3.INF and delta > 0.0:
		var flat := Vector2(p.x - _last_pos.x, p.z - _last_pos.z).length() / delta
		speed = lerpf(speed, flat, clampf(delta * 8.0, 0.0, 1.0))
	_last_pos = p
	if _anim == null:
		return
	var entry = POSES.get(_pose, "")
	if entry is Array:
		_apply(entry[0], BLEND, entry[1])
		return
	var clip: String = entry
	if clip == "":
		clip = locomotion(speed, idle_clip, walk_clip, run_clip)
	_apply(clip, BLEND)
	if clip == walk_clip:
		_anim.speed_scale = clampf(speed / walk_ref_speed, 0.6, 1.6)
	elif clip == run_clip:
		_anim.speed_scale = clampf(speed / run_ref_speed, 0.7, 1.4)
	else:
		_anim.speed_scale = 1.0


## Play `clip` (crossfading), or hold it at `hold` (0..1 of its length).
func _apply(clip: String, blend: float, hold := -1.0) -> void:
	var key := clip if hold < 0.0 else "%s@%.2f" % [clip, hold]
	if key == _clip or not _anim.has_animation(clip):
		return
	_clip = key
	_anim.speed_scale = 1.0
	# A held frame snaps (no crossfade): paused mid-blend it would freeze half-way.
	_anim.play(clip, blend if hold < 0.0 else 0.0)
	if hold >= 0.0:
		_anim.seek(_anim.current_animation_length * hold, true)
		_anim.pause()


## The clip playing now ("Clip" or "Clip@0.00" for a held frame).
func current_clip() -> String:
	return _clip


## Tools: hold `clip` at a fraction of its length and stop animating.
func pose_at(clip: String, at: float) -> void:
	if _anim == null:
		return
	_apply(clip, 0.0, at)
	set_process(false)
