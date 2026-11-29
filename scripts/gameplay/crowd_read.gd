class_name CrowdRead
extends Node
## Reading the crowd while casing (Phase 6): unmasked, look at a civilian within
## READ_RANGE and the prompt says what kind of person they are (Civilian
## temperaments). Information only: nothing to hold, nothing synced (each peer
## reads the civilian's synced temperament itself).
##
## An interaction provider (group "interaction_providers"), a child of heist.gd.

const READ_RANGE := 5.0

## What each temperament tells the crew. Keys are Civilian.TEMPERAMENTS.
const READS := {
	"calm": {"prompt": "Calm — sees a crime, goes and tells a guard"},
	"nervous": {"prompt": "Nervous — screams if they see a crime: a guard in sight raises the alarm"},
	"bold": {"prompt": "Bold — notices fast, runs to report fast"},
	"nosy": {"prompt": "Nosy — comes over to look at any loud noise"},
}

var heist: Node


func _ready() -> void:
	add_to_group("interaction_providers")


func get_interaction(target: String, peer: int) -> Dictionary:
	if heist == null or not target.begins_with("civ:") or not heist.is_unmasked(peer) \
			or heist.state != heist.State.CASING:
		return {}
	var civ = null
	for c in heist.get_civilians():
		if c.name == target.substr(4):
			civ = c
	var me: Node3D = heist.get_player(peer)
	if civ == null or civ.staff or me == null or me.global_position.distance_to(civ.global_position) > READ_RANGE:
		return {}
	if civ.cstate != Civilian.CState.IDLE and civ.cstate != Civilian.CState.WITNESS:
		return {}
	var read: Dictionary = READS.get(civ.temperament, READS.calm)
	return {"prompt": tr(read.prompt), "time": 0.0, "info_only": true}


func request_interact(_target: String) -> void:
	pass
