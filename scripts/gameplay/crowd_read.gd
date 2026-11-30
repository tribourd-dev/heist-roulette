class_name CrowdRead
extends Node
## Reading the crowd while casing (Phase 6): unmasked, look at a civilian within
## READ_RANGE and the prompt says what kind of person they are (Civilian
## temperaments). Each peer reads the civilian's synced temperament itself.
## Closer (NpcTalk.CHAT_RANGE), hold E to chat them up: they answer in
## character (NpcTalk.chat_with), and sometimes let tonight's job slip.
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
	if me.global_position.distance_to(civ.global_position) <= NpcTalk.CHAT_RANGE:
		return {"prompt": tr("Chat") + " · " + tr(read.prompt), "time": NpcTalk.CHAT_TIME}
	return {"prompt": tr(read.prompt), "time": 0.0, "info_only": true}


## Host: a crew member finished the chat hold on a customer.
@rpc("any_peer", "call_local", "reliable")
func request_interact(target: String) -> void:
	if not multiplayer.is_server() or heist == null:
		return
	var sender := multiplayer.get_remote_sender_id()
	if sender == 0:
		sender = multiplayer.get_unique_id()
	var info := get_interaction(target, sender)
	if info.is_empty() or info.get("info_only", false) or not heist.hold_ok(sender, target, NpcTalk.CHAT_TIME):
		return
	var talk := heist.get_node_or_null("NpcTalk") as NpcTalk
	for c in heist.get_civilians():
		if c.name == target.substr(4) and talk != null:
			talk.chat_with(sender, c)
