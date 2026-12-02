class_name SaboteurLevers
extends Node
## The saboteur's levers once the alarm is ringing (saboteur win plan,
## docs/DESIGN.md "Saboteur"). Before this, the alarm was the saboteur's last
## move: once the police stormed in, a crew waiting at the van won. Now the
## saboteur has two small, one-off, visible tricks. Only the saboteur is
## offered them; the host re-checks every use. A child of heist.gd.
##
## - **Stall the van** (once a heist): hold E on the van's hood for STALL_HOLD.
##   The van won't leave for STALL_TIME, and everyone sees "THE VAN STALLED".
##   Anyone can kick it back to life at the hood (RESTART_HOLD), so the crew
##   has an answer, and whoever was at the hood is a suspect.
## - **Call in a tip** (TIPS_MAX a heist): hold E on a working pay phone for
##   TIP_HOLD. During the alarm it takes TIP_POLICE_CUT seconds off the police
##   timer; during the assault it tells the officers where the free player
##   furthest from the van is (Police.note_sighting), the saboteur included. Everyone is told a tip came
##   in (and on whom), and the phone's receiver is left warm (its label), so a
##   cut phone line or a guard on the phone is the crew's counter.
##
## A lever used is proof there IS a saboteur (with NO_SABOTEUR_CHANCE there may
## be none), so using one spends the saboteur's best cover.

const NetUtil := preload("res://scripts/net_util.gd")

const STALL_HOLD := 2.0
const STALL_TIME := 10.0
const RESTART_HOLD := 1.5
const TIP_HOLD := 2.5
const TIPS_MAX := 2
const TIP_COOLDOWN := 20.0
## Seconds a tip takes off the police timer during the alarm, never below TIP_FLOOR.
const TIP_POLICE_CUT := 15.0
const TIP_FLOOR := 5.0
## How long the "tip came in" banner and the warm receiver last.
const TIP_NEWS_TIME := 8.0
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
var tips_used := 0
## The crew member the last tip named (0 = none) and how long the news lasts.
var tipped_id := 0
var tip_news_left := 0.0
## Seconds until the next tip is allowed (synced, so the saboteur's own prompt agrees with the host).
var tip_cooldown := 0.0

var _hood: Area3D
var _hood_label: Label3D


func _ready() -> void:
	add_to_group("interaction_providers")
	NetUtil.add_sync(self, [".:stall_left", ".:stall_used", ".:tips_used", ".:tipped_id", ".:tip_news_left", ".:tip_cooldown"])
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


## Can `peer` call in a tip right now? (The pay phone asks this for its offer.)
func can_tip(peer: int) -> bool:
	return heist != null and heist.is_alarm() and tips_used < TIPS_MAX and tip_cooldown <= 0.0 \
		and is_saboteur(peer)


## The HUD lines everyone sees (heist.banner_extras).
func banner_lines() -> PackedStringArray:
	var out := PackedStringArray()
	if heist == null or not heist.is_active():
		return out
	if stalled():
		out.append(Glyphs.fill(tr("THE VAN STALLED! %d s — or hold {interact} on its hood to kick it")) % ceili(stall_left))
	if tip_news_left > 0.0:
		if tipped_id != 0 and heist.is_assault():
			out.append(tr("Someone on the inside tipped off the police: they know where %s is!") % _name(tipped_id))
		else:
			out.append(tr("Someone on the inside called the police: they're coming faster!"))
	return out


## Is the pay phone's receiver still warm from a tip? (Its label says so.)
func phone_warm() -> bool:
	return tip_news_left > 0.0


# --- Pure rules (unit-tested) -------------------------------------------------------------

## Who a tip names: the free player (not `exclude`; 0 = anyone) furthest from `van`,
## or 0. `players` = [{id, pos}].
static func tip_target(players: Array, van: Vector3, exclude: int) -> int:
	var best := 0
	var best_d := -1.0
	for p: Dictionary in players:
		if int(p.id) == exclude:
			continue
		var pos: Vector3 = p.pos
		var d := Vector2(pos.x - van.x, pos.z - van.z).length()
		if d > best_d:
			best_d = d
			best = int(p.id)
	return best


## The police timer after a tip during the alarm.
static func cut_police_time(time_left: float) -> float:
	return maxf(minf(time_left, TIP_FLOOR), time_left - TIP_POLICE_CUT)


# --- Interaction provider: the van's hood -----------------------------------------------

func get_interaction(target: String, peer: int) -> Dictionary:
	if target != "van_hood" or heist == null or not heist.is_active() or not heist.is_alarm() \
			or not heist.can_act(peer):
		return {}
	if stalled():
		return {"prompt": tr("Kick the engine back to life"), "time": RESTART_HOLD}
	if not stall_used and is_saboteur(peer):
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

## Host: the saboteur pulled a spark plug.
func stall(by: int) -> void:
	if not multiplayer.is_server() or stall_used or not heist.is_alarm():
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


## Host: `by` finished a call at the pay phone (PayPhone._use checked can_tip).
func tip(by: int) -> void:
	if not multiplayer.is_server() or not can_tip(by):
		return
	tips_used += 1
	tip_cooldown = TIP_COOLDOWN
	tip_news_left = TIP_NEWS_TIME
	tipped_id = 0
	if heist.is_assault():
		var free: Array = []
		for pl in heist.get_free_players():
			free.append({"id": pl.name.to_int(), "pos": pl.global_position})
		tipped_id = tip_target(free, HOOD_POS, 0)  # the saboteur too: being named is cover
		var who: Node3D = heist.get_player(tipped_id) if tipped_id != 0 else null
		if who != null and heist.get_police() != null:
			heist.get_police().note_sighting(who.global_position)
		print("[heist] a tip: the police know where %d is" % tipped_id)
	else:
		heist.time_left = cut_police_time(heist.time_left)
		print("[heist] a tip: the police are coming faster (%.0f s)" % heist.time_left)
	heist.heist_event.emit("tip_off", {"by": by, "on": tipped_id})


## Host: Play again.
func reset() -> void:
	stall_left = 0.0
	stall_used = false
	tips_used = 0
	tipped_id = 0
	tip_news_left = 0.0
	tip_cooldown = 0.0


func _physics_process(delta: float) -> void:
	if heist != null and not heist.is_active():
		_hood_label.text = ""
		return
	_hood_label.text = tr("STALLED") if stalled() else ""
	if not multiplayer.is_server():
		return
	stall_left = maxf(0.0, stall_left - delta)
	tip_news_left = maxf(0.0, tip_news_left - delta)
	tip_cooldown = maxf(0.0, tip_cooldown - delta)


func _near_hood(pos: Vector3) -> bool:
	var hood: Vector3 = _hood.global_position if _hood.is_inside_tree() else HOOD_POS
	# In front of the van: not through the cab from the cargo behind it (#395).
	return Vector2(pos.x - hood.x, pos.z - hood.z).length() <= RANGE + 1.0 and pos.z > hood.z - 0.6


func _sender() -> int:
	if Network.bot_sender != 0:
		return Network.bot_sender
	var id := multiplayer.get_remote_sender_id()
	return id if id != 0 else multiplayer.get_unique_id()


func _name(id: int) -> String:
	return Network.display_name(id)
