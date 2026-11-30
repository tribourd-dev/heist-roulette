class_name CrewBody
extends Node3D
## The crew character other players see (#68): the rigged, animated CC0
## mannequin NPCs use (NpcBody, #260), in the player's outfit colour with their
## own colour on the joints (so crew tell each other apart from any side, and
## from guards and civilians), wearing their locker mask on the head bone.
##
## Remote copies only: your own first-person view keeps its shadow-only capsule
## (first-person hands are #69). Purely visual and local: each peer animates from
## the player's synced state (tied, caught, grabbed, aiming, crouching, carrying)
## and from how fast the copy really moves. Headless builds no model, and the
## capsule stays.

## Locomotion clips per stance: [idle, walk, run].
const STANCES := {
	"stand": ["Idle", "Walk", "Sprint"],  # i18n-ignore (clip names)
	"crouch": ["Crouch_Idle", "Crouch_Fwd", "Crouch_Fwd"],  # i18n-ignore (clip names)
	"carry": ["Idle", "Walk_Carry", "Walk_Carry"],  # i18n-ignore (clip names)
}
## The locker mask, scaled from the capsule's head to the mannequin's.
const MASK_SCALE := 0.44
const MASK_OFFSET := Vector3(0, 0.1, 0.07)  # on the head bone: up, forward (the glTF faces +Z)
## A generated full-head mask (#282) is centred on the head instead of the face.
const MODEL_MASK_OFFSET := Vector3(0, 0.08, 0.035)

var player: Node3D
var npc: NpcBody
var _mask: MeshInstance3D
var _mask_key := ""
var _outfit_key := ""  # the outfit look painted on, "" = none yet


## Adds a crew body to a remote `player` copy. Returns it (or null for our own).
static func attach(p: Node3D, force_build := false) -> CrewBody:
	if p.is_multiplayer_authority() and not force_build:
		return null
	var b := CrewBody.new()
	b.name = "CrewBody"
	b.player = p
	b.npc = NpcBody.new()
	b.npc.name = "NpcBody"
	b.npc.force_build = force_build
	b.npc.female = absi(hash(str(p.name))) % 2 == 1
	b.npc.trim = p.call("color_for_peer", str(p.name).to_int()) if p.has_method("color_for_peer") else Color.WHITE
	b.add_child(b.npc)
	p.add_child(b)
	return b


func _ready() -> void:
	_set_stance("stand")
	if npc.is_built():
		_hide_capsule()


func is_built() -> bool:
	return npc != null and npc.is_built()


## The pose NpcBody plays for a player state ("" = locomotion). Pure.
static func pose_for(s: Dictionary) -> String:
	if s.get("tied", false):
		return "tied"
	if s.get("cuffed", false) or s.get("held", false):
		return "hands_up"
	# The aim clip is a standing, still pose: crouched or moving, keep the
	# locomotion (a crouched aimer must not stand up on other screens).
	if s.get("aiming", false) and not s.get("crouching", false) and not s.get("moving", false):
		return "aim"
	return ""


## The stance's locomotion set ("stand", "crouch" or "carry"). Pure.
static func stance_for(s: Dictionary) -> String:
	if s.get("crouching", false):
		return "crouch"
	if s.get("carrying", false):
		return "carry"
	return "stand"


func _process(_delta: float) -> void:
	if player == null or not player.has_method("body_state"):
		return
	var s: Dictionary = player.call("body_state")
	s["moving"] = npc.speed >= NpcBody.WALK_AT
	_set_stance(stance_for(s))
	npc.set_pose(pose_for(s))
	if is_built():
		_update_look(s)


func _set_stance(stance: String) -> void:
	var clips: Array = STANCES[stance]
	npc.idle_clip = clips[0]
	npc.walk_clip = clips[1]
	npc.run_clip = clips[2]


## The capsule, its bands and its box mask give way to the body.
func _hide_capsule() -> void:
	for n in ["Body", "ColourBand", "TrimBand", "Head/Mask"]:  # i18n-ignore (node names)
		var node := player.get_node_or_null(n) as Node3D
		if node != null:
			node.visible = false
			node.set_meta("crew_body_hidden", true)


## Outfit tint and the mask follow the synced profile and mask-up state.
func _update_look(s: Dictionary) -> void:
	var look: Dictionary = s.get("outfit_look", {})
	var outfit_key := str(look)
	if outfit_key != _outfit_key:
		_outfit_key = outfit_key
		npc.tint = look.get("color", Color(0.2, 0.2, 0.22))
		npc.metal = look.get("metal", 0.0)
		npc.glow = look.get("glow", 0.0)
		npc.call("_paint")
	var key := str(s.get("mask_look", {}))
	if key != _mask_key:
		_mask_key = key
		_build_mask(s.get("mask_look", {}))
	if _mask != null:
		_mask.visible = s.get("masked", true)


func _build_mask(look: Dictionary) -> void:
	if _mask == null:
		var skel := npc.find_child("GeneralSkeleton", true, false) as Skeleton3D
		if skel == null:
			return
		var att := BoneAttachment3D.new()
		att.name = "MaskBone"
		att.bone_name = "Head"  # i18n-ignore (bone name)
		skel.add_child(att)
		_mask = MeshInstance3D.new()
		_mask.name = "Mask"
		_mask.scale = Vector3.ONE * MASK_SCALE
		_mask.position = MASK_OFFSET
		_mask.rotation.y = PI  # mask looks are built facing -Z (the capsule's forward); the head faces +Z
		att.add_child(_mask)
	if look.is_empty():
		look = {"shape": "box", "color": Color.BLACK}
	# player.gd's static builder (the Locker preview uses it too); loaded, not
	# preloaded, as player.gd itself refers to CrewBody.
	load("res://scripts/gameplay/player.gd").apply_mask_look(_mask, look)
	_mask.position = MODEL_MASK_OFFSET if _mask.has_node("MaskModel") else MASK_OFFSET


func mask_node() -> MeshInstance3D:
	return _mask
