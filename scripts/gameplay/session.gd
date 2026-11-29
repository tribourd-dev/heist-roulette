class_name Session
extends Node
## Who is playing and who is spectating (online & voice spec §5, #63).
##
## A peer that connects while a heist is running (CASING or ALARM) is a
## spectator: no body, no role, left out of every rule. game.gd asks admit()
## before spawning a Player. When the heist goes back to STAGING, game.gd takes
## the spectators (take_spectators()) and spawns them as players.
##
## Host-authoritative; `spectators` is synced so each machine knows whether it
## is spectating (SpectatorCamera follows a player for them).

const NetUtil := preload("res://scripts/net_util.gd")
const HeistScript := preload("res://scripts/gameplay/heist.gd")

signal spectators_changed

## Synced (host -> everyone).
var spectators := PackedInt32Array()

## The level (heist.gd). Found by group if not set (tests set it).
var heist: Node

var _was_spectating := false


func _ready() -> void:
	add_to_group("session")
	NetUtil.add_sync(self, [".:spectators"])


## Joining in this heist state makes you a spectator.
static func joins_as_spectator(heist_state: int) -> bool:
	return heist_state in [HeistScript.State.CASING, HeistScript.State.ALARM, HeistScript.State.ASSAULT]


## Host: `id` just connected. Returns true if they spectate (don't spawn a body).
func admit(id: int) -> bool:
	var lvl := _level()
	if lvl == null or not joins_as_spectator(lvl.state):
		return false
	if not id in spectators:
		spectators.append(id)
		spectators_changed.emit()
	return true


func is_spectator(id: int) -> bool:
	return id in spectators


## Host: `id` left.
func remove(id: int) -> void:
	var i := spectators.find(id)
	if i >= 0:
		spectators.remove_at(i)
		spectators_changed.emit()


## Host: back at the van. Everyone spectating becomes a player; returns who.
func take_spectators() -> PackedInt32Array:
	var promoted := spectators.duplicate()
	if not promoted.is_empty():
		spectators = PackedInt32Array()
		spectators_changed.emit()
	return promoted


func _process(_delta: float) -> void:
	if not Network.is_online():
		_was_spectating = false
		return
	var now := is_spectator(multiplayer.get_unique_id())
	if now != _was_spectating:
		_was_spectating = now
		if Network.dev_log_positions:
			print("[session] spectating" if now else "[session] playing")


func _level() -> Node:
	if heist == null:
		heist = get_tree().get_first_node_in_group("heist")
	return heist
