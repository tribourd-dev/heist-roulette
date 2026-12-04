class_name SaboteurLevers
extends Node
## The saboteur's lever (the Informant, #516; docs/superpowers/specs/2026-12-03-informant-design.md
## "What happens to today's levers"). Only the saboteur is offered it; the host
## re-checks every use. A child of heist.gd.
##
## - **Stall the van** (once a heist, once the informant has called their
##   contact, Informant.make_call): hold E on the van's hood for STALL_HOLD. The
##   van won't leave for STALL_TIME, and everyone sees "THE VAN STALLED". Anyone
##   can kick it back to life at the hood (RESTART_HOLD), so the crew has an
##   answer, and whoever was at the hood is a suspect. It's the informant's way
##   to hold the van until the sting is in place, and using it proves there's a
##   call out.
##
## The old tip lever (calling the police on the crew) is retired: the bank's win
## is no longer the saboteur's.

const NetUtil := preload("res://scripts/net_util.gd")

const STALL_HOLD := 2.0
const STALL_TIME := 10.0
const RESTART_HOLD := 1.5
## The van's hood: the front of the dispatch van (DispatchVan: its bumper is 7.95 m
## past the open back).
const HOOD_POS := Vector3(0, 1.0, DispatchVan.REAR_Z + 8.1)
const HOOD_SIZE := Vector3(2.2, 1.2, 0.4)
const RANGE := 3.5

var heist: Node

# --- Synced (host -> everyone) --------------------------------------------------------
## Seconds the van stays stalled (0 = runs).
var stall_left := 0.0
var stall_used := false

var _hood: Area3D
var _hood_label: Label3D


func _ready() -> void:
	add_to_group("interaction_providers")
	NetUtil.add_sync(self, [".:stall_left", ".:stall_used"])
	_hood = Area3D.new()
	_hood.name = "VanHood"
	_hood.position = HOOD_POS
	_hood.collision_layer = 4  # "interactables": the player's interact ray finds it
	_hood.collision_mask = 0
	_hood.set_meta("interact_id", "van_hood")
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = HOOD_SIZE
	shape.shape = box
	_hood.add_child(shape)
	add_child(_hood)
	_hood_label = Label3D.new()
	_hood_label.name = "HoodLabel"
	_hood_label.font_size = 40
	_hood_label.outline_size = 8
	_hood_label.modulate = Color(1, 0.45, 0.3)
	_hood_label.position = HOOD_POS + Vector3(0, 1.2, 0.3)
	_hood_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	add_child(_hood_label)


# --- Queries (every peer) ----------------------------------------------------------------

func stalled() -> bool:
	return stall_left > 0.0


## Is `peer` the saboteur? On the host from Roles' deal; on a client only for
## ourselves (Roles.my_role), which is all the client needs for its own prompt.
func is_saboteur(peer: int) -> bool:
	var roles := get_tree().get_first_node_in_group("roles") if is_inside_tree() else null
	if roles == null or peer <= 0:
		return false
	if multiplayer.is_server():
		return roles.saboteur_id() == peer and heist.get_player(peer) != null
	return peer == multiplayer.get_unique_id() and roles.get("my_role") == "saboteur"


## Has the informant called their contact this heist (Informant, #515)? On the
## host from the informant's record; on a client only for ourselves (we were told).
func call_made(peer: int) -> bool:
	var inf = heist.get_informant() if heist != null and heist.has_method("get_informant") else null
	if inf == null or not is_inside_tree():
		return false
	if multiplayer.is_server():
		return inf.called()
	return peer == multiplayer.get_unique_id() and inf.my_called


## The HUD lines everyone sees (heist.banner_extras).
func banner_lines() -> PackedStringArray:
	var out := PackedStringArray()
	if heist == null or not heist.is_active():
		return out
	if stalled():
		out.append(Glyphs.fill(tr("THE VAN STALLED! %d s — or hold {interact} on its hood to kick it")) % ceili(stall_left))
	return out


# --- Interaction provider: the van's hood -----------------------------------------------

func get_interaction(target: String, peer: int) -> Dictionary:
	if target != "van_hood" or heist == null or not heist.is_active() or not heist.can_act(peer):
		return {}
	if stalled():
		return {"prompt": tr("Kick the engine back to life"), "time": RESTART_HOLD}
	if not stall_used and is_saboteur(peer) and call_made(peer):
		return {"prompt": tr("Pull a spark plug (the van stalls for %d s)") % int(STALL_TIME), "time": STALL_HOLD}
	return {}


@rpc("any_peer", "call_local", "reliable")
func request_interact(target: String) -> void:
	if not multiplayer.is_server() or heist == null:
		return
	var sender := _sender()
	var info := get_interaction(target, sender)
	var p: Node3D = heist.get_player(sender)
	if info.is_empty() or p == null or not _near_hood(p.global_position):
		return
	if not heist.hold_ok(sender, target, float(info.get("time", 0.0))):
		return  # the hold wasn't really held (K15)
	if stalled():
		restart(sender)
	else:
		stall(sender)


# --- Host actions -------------------------------------------------------------------------

## Host: the saboteur pulled a spark plug (only once they've made the call).
func stall(by: int) -> void:
	if not multiplayer.is_server() or stall_used or heist == null or not heist.is_active() or not is_saboteur(by) \
			or not call_made(by):
		return
	stall_used = true
	stall_left = STALL_TIME
	print("[heist] the van stalled (%d s)" % int(STALL_TIME))
	heist.heist_event.emit("van_stalled", {"by": by})


## Host: someone kicked the engine back to life.
func restart(by: int) -> void:
	if not multiplayer.is_server() or not stalled():
		return
	stall_left = 0.0
	print("[heist] the van runs again")
	heist.heist_event.emit("van_restarted", {"by": by})


## Host: Play again.
func reset() -> void:
	stall_left = 0.0
	stall_used = false


func _physics_process(delta: float) -> void:
	if heist != null and not heist.is_active():
		_hood_label.text = ""
		return
	_hood_label.text = tr("STALLED") if stalled() else ""
	if not multiplayer.is_server():
		return
	stall_left = maxf(0.0, stall_left - delta)


func _near_hood(pos: Vector3) -> bool:
	var hood: Vector3 = _hood.global_position if _hood.is_inside_tree() else HOOD_POS
	# In front of the van: not through the cab from the cargo behind it (#395).
	return Vector2(pos.x - hood.x, pos.z - hood.z).length() <= RANGE + 1.0 and pos.z > hood.z - 0.6


func _sender() -> int:
	if Network.bot_sender != 0:
		return Network.bot_sender
	var id := multiplayer.get_remote_sender_id()
	return id if id != 0 else multiplayer.get_unique_id()
