extends SceneTree
## One-off generator (kept for reproducibility): writes the two BoneMap
## resources that retarget Quaternius' Universal Animation Library rigs to
## Godot's humanoid profile, so every NPC animation plays on every NPC body.
##   "$(godot_bin)" --headless --path . --script res://tools/make_npc_bone_maps.gd
## UAL1 (char_npc_m.glb) uses Rigify "DEF-" names; UAL2 (char_npc_f.glb,
## npc_anims_extra.glb) uses Unreal-style names.

const SIDES := {"Left": ["L", "l"], "Right": ["R", "r"]}


func _init() -> void:
	_save(_ual1(), "res://scenes/npc/bone_map_ual1.tres")
	_save(_ual2(), "res://scenes/npc/bone_map_ual2.tres")
	quit()


func _save(m: Dictionary, path: String) -> void:
	var bm := BoneMap.new()
	bm.profile = SkeletonProfileHumanoid.new()
	for k: String in m:
		assert(bm.profile.find_bone(k) != -1, "not a humanoid profile bone: " + k)
		bm.set_skeleton_bone_name(k, m[k])
	print("%s: %d bones mapped" % [path, m.size()])
	ResourceSaver.save(bm, path)


func _ual1() -> Dictionary:
	var m := {"Root": "root", "Hips": "DEF-hips", "Spine": "DEF-spine.001", "Chest": "DEF-spine.002",
		"UpperChest": "DEF-spine.003", "Neck": "DEF-neck", "Head": "DEF-head"}
	for side: String in SIDES:
		var s: String = SIDES[side][0]
		m[side + "Shoulder"] = "DEF-shoulder." + s
		m[side + "UpperArm"] = "DEF-upper_arm." + s
		m[side + "LowerArm"] = "DEF-forearm." + s
		m[side + "Hand"] = "DEF-hand." + s
		m[side + "UpperLeg"] = "DEF-thigh." + s
		m[side + "LowerLeg"] = "DEF-shin." + s
		m[side + "Foot"] = "DEF-foot." + s
		m[side + "Toes"] = "DEF-toe." + s
		m[side + "ThumbMetacarpal"] = "DEF-thumb.01." + s
		m[side + "ThumbProximal"] = "DEF-thumb.02." + s
		m[side + "ThumbDistal"] = "DEF-thumb.03." + s
		for f: Array in [["Index", "index"], ["Middle", "middle"], ["Ring", "ring"], ["Little", "pinky"]]:
			m[side + f[0] + "Proximal"] = "DEF-f_%s.01.%s" % [f[1], s]
			m[side + f[0] + "Intermediate"] = "DEF-f_%s.02.%s" % [f[1], s]
			m[side + f[0] + "Distal"] = "DEF-f_%s.03.%s" % [f[1], s]
	return m


func _ual2() -> Dictionary:
	var m := {"Root": "root", "Hips": "pelvis", "Spine": "spine_01", "Chest": "spine_02",
		"UpperChest": "spine_03", "Neck": "neck_01", "Head": "Head"}
	for side: String in SIDES:
		var s: String = SIDES[side][1]
		m[side + "Shoulder"] = "clavicle_" + s
		m[side + "UpperArm"] = "upperarm_" + s
		m[side + "LowerArm"] = "lowerarm_" + s
		m[side + "Hand"] = "hand_" + s
		m[side + "UpperLeg"] = "thigh_" + s
		m[side + "LowerLeg"] = "calf_" + s
		m[side + "Foot"] = "foot_" + s
		m[side + "Toes"] = "ball_" + s
		m[side + "ThumbMetacarpal"] = "thumb_01_" + s
		m[side + "ThumbProximal"] = "thumb_02_" + s
		m[side + "ThumbDistal"] = "thumb_03_" + s
		for f: Array in [["Index", "index"], ["Middle", "middle"], ["Ring", "ring"], ["Little", "pinky"]]:
			m[side + f[0] + "Proximal"] = "%s_01_%s" % [f[1], s]
			m[side + f[0] + "Intermediate"] = "%s_02_%s" % [f[1], s]
			m[side + f[0] + "Distal"] = "%s_03_%s" % [f[1], s]
	return m
