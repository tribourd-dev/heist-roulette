class_name Teller
extends CharacterBody3D
## The teller (van tools spec, #46): the dirty way into the vault.
##
## Passive behind the hall counter until someone grabs her (hold E). Grabbing is a
## continuous hold like grabbing a player: request_action_start/end, timed and
## checked on the host every tick. While held she follows the escort ~1.2 m
## behind. With escort and teller both within VAULT_RANGE of the vault door, the
## opening fills over OPEN_TIME on its own; letting go (or leaving) resets it.
##
## - The first grab of a heist raises the alarm (anonymous message, attributed to
##   the grabber for objectives only) and emits teller_grabbed.
## - She doesn't use the escort's hand slot, can't be tied, and guards ignore her.
## - The level spawns her on every peer; the host simulates and syncs her.
##
## A *keyholder* in general (levels + hostages spec): the Jewelry Store's manager
## is the same NPC with another name, open time and alarm text, who opens the
## safe instead (set `opens` to an obstacle with is_open() / open_by_keyholder()).

const NetUtil := preload("res://scripts/net_util.gd")

const GRAB_TIME := 0.5
const GRAB_RANGE := 2.0
## Escort farther than this (ran off, got teleported): she's let go.
const BREAK_RANGE := 4.0
const FOLLOW_DISTANCE := 1.2
const SPEED := 4.5
## Past this gap (m) she hurries, up to CATCH_UP_MAX (a crew sprint is 7 m/s).
const CATCH_UP_FROM := 2.0
const CATCH_UP_MAX := 7.5
const VAULT_RANGE := 2.5
const OPEN_TIME := 20.0
const ALARM_TEXT := "The teller hit the panic button!"
const TRUST_TIME := 1.0

# --- Set by the level before _ready (defaults: the bank's teller) ------------------
## Interact target and what players call her ("Grab the teller").
var interact_id := "teller"
var role_name := "teller"
var open_time := OPEN_TIME
var alarm_text := ALARM_TEXT
## The obstacle she opens, or null for the bank's vault (heist.gd's vault rules).
var opens: Node3D = null
## What the prompts call heist.gd's vault when `opens` is null (translated where shown).
var vault_lock_name := "vault"
var color := Color(0.85, 0.85, 0.9)  # bank-uniform grey-white

# --- Synced (host -> everyone) ---------------------------------------------------
## A keyholder who trusts a crew member (High Street's Customer, #611): an
## unmasked one whose crew holds `trusts` on `keyring` (GBKeyring: a key or a
## note) asks her along with `trust_text` (hold E TRUST_TIME) and she comes
## with no panic button, as if she complied. "": she trusts nobody.
var trusts := ""
var keyring: Node
var trust_text := ""

## Peer escorting her, or 0.
var escorted_by := 0
## Synced (#383): told to get down or put her hands up (spoken orders): "down",
## "hands_up" or "". Only a pose: she stays at her post, and a grab ends it.
var cowering := ""
## Host: seconds until she stands up again.
var cower_left := 0.0
## Host (#383 playtest 6): the player she's cowering for. Grabbed or led by them
## while she still complies, she doesn't hit the panic button: she's their
## hostage already, not a teller taken by surprise.
var complied_with := 0
var _compliant := false  # host: this grab / escort began while she complied
## Vault opening progress, 0..1.
var opening := 0.0
## Peer mid-grab (before GRAB_TIME), or 0, and their progress 0..1. For the HUD.
var grabbing_by := 0
var grab_progress := 0.0

## The level (heist.gd), set by whoever spawns her.
var heist: Node
## The cartoon body (ToonNpc, #333); the capsule hides when it builds.
var npc_body: ToonNpc

# --- Host only ---------------------------------------------------------------------
var _home := Vector3.ZERO
var _grab_t := 0.0
var _alarm_tripped := false
var _gunpoint := false  # escorted at gunpoint (#267), not by holding E


func _ready() -> void:
	add_to_group("interaction_providers")
	_home = position
	collision_layer = 2  # same as players: solid, and hit by the interact ray
	collision_mask = 1
	set_meta("interact_id", interact_id)

	var shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.35
	capsule.height = 1.7
	shape.shape = capsule
	shape.position.y = 0.85
	add_child(shape)

	var body := MeshInstance3D.new()
	var mesh := CapsuleMesh.new()
	mesh.radius = 0.35
	mesh.height = 1.7
	body.mesh = mesh
	body.position.y = 0.85
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	body.material_override = mat
	add_child(body)

	npc_body = ToonNpc.for_role("staff", name, color)
	add_child(npc_body)
	body.visible = not npc_body.is_built()

	# A name badge on the chest (#574: the role used to float over the head). She
	# faces -z; her aim prompt names her too.
	WorldSign.flat(self, "Badge", role_name.to_upper(), Vector3(0, 1.32, -0.17), PI, 18,  # i18n-ignore (node name)
		Color(0.1, 0.1, 0.1), Color(0.95, 0.93, 0.85), 0.0025)

	NetUtil.add_sync(self, [".:position", ".:rotation", ".:escorted_by", ".:opening",
		".:grabbing_by", ".:grab_progress", ".:cowering"], NetUtil.SMOOTH_EVERY)


## Back behind the counter, nobody holding her, alarm trigger re-armed.
func reset() -> void:
	cowering = ""
	cower_left = 0.0
	complied_with = 0
	position = _home
	rotation = Vector3.ZERO
	velocity = Vector3.ZERO
	_release()
	_alarm_tripped = false


# --- Interaction provider -----------------------------------------------------------

func get_interaction(target: String, peer: int) -> Dictionary:
	if target != interact_id or heist == null or not heist.is_active():
		return {}
	if trusted(peer):
		return {"prompt": tr(trust_text), "time": TRUST_TIME}
	if not heist.can_act(peer):
		return {}
	if escorted_by != 0 or (grabbing_by != 0 and grabbing_by != peer):
		return {}
	return {"prompt": tr("Grab the %s") % tr(role_name), "time": GRAB_TIME, "hold_action": "grab"}


## Would she trust `peer` and come along (`trusts`)? Every peer.
func trusted(peer: int) -> bool:
	if trusts == "" or keyring == null or escorted_by != 0 or grabbing_by != 0 or heist.is_alarm():
		return false
	if not heist.is_unmasked(peer) or not heist.can_act_unmasked(peer):
		return false
	return keyring.has_key(trusts) or keyring.has_note(trusts)


## The one one-shot interaction: a trusted crew member asks her along (a grab
## is a hold_action).
@rpc("any_peer", "call_local", "reliable")
func request_interact(target: String) -> void:
	if not multiplayer.is_server() or target != interact_id:
		return
	var peer := _sender()
	var p: Node3D = heist.get_player(peer) if heist != null else null
	if p == null or not trusted(peer) or not Storey.near(p.global_position, global_position, GRAB_RANGE + 1.0):
		return
	if not heist.hold_ok(peer, target, TRUST_TIME):
		return
	_release()
	cowering = ""
	cower_left = 0.0
	_compliant = true
	escorted_by = peer
	_gunpoint = false
	print("[heist] the %s trusts %d and comes along" % [role_name, peer])
	heist.heist_event.emit("keyholder_trusts", {"by": peer, "who": str(name)})


@rpc("any_peer", "call_local", "reliable")
func request_action_start(kind: String, _target_id: int) -> void:
	if multiplayer.is_server() and heist.move_ok(_sender()):  # #255
		_start(_sender(), kind)


@rpc("any_peer", "call_local", "reliable")
func request_action_end() -> void:
	if multiplayer.is_server():
		_end(_sender())


## What the player who started a hold on her should see: {prompt, progress}, or
## {} when it's over (refused, or she was let go). Safe on every peer.
func hold_status(peer: int) -> Dictionary:
	if escorted_by == peer:
		if opening > 0.0:
			return {"prompt": tr("The %s is opening the %s… keep holding E") % [tr(role_name), tr(_lock_name())], "progress": opening}
		return {"prompt": tr("Escorting the %s — bring them to the %s") % [tr(role_name), tr(_lock_name())], "progress": 0.0}
	if grabbing_by == peer:
		return {"prompt": tr("Grabbing the %s…") % tr(role_name), "progress": grab_progress}
	return {}


# --- Host logic -----------------------------------------------------------------------

func _start(peer: int, kind: String) -> void:
	if kind != "grab" or get_interaction(interact_id, peer).is_empty():
		return
	_compliant = complies_with(cowering, complied_with, peer)  # before the grab ends the cowering
	grabbing_by = peer
	grab_progress = 0.0
	_grab_t = 0.0


## Host (#267): "You — open the vault." She comes along as if `peer` had grabbed
## her (the panic button still goes off the first time), for as long as they
## keep the pistol in hand and stay close.
func escort_at_gunpoint(peer: int) -> void:
	if escorted_by != 0 or grabbing_by != 0:
		return
	var p: Node3D = heist.get_player(peer)
	if p == null or _flat_dist(p.global_position, global_position) > BREAK_RANGE - 0.5:
		return  # too far to come along: no panic button for nothing
	var compliant := complies_with(cowering, complied_with, peer)
	_release()
	_compliant = compliant
	escorted_by = peer
	_gunpoint = true
	if not _alarm_tripped and not _compliant:
		_alarm_tripped = true
		heist.raise_alarm(alarm_text, escorted_by)
		heist.heist_event.emit("teller_grabbed", {"by": escorted_by})


func _end(peer: int) -> void:
	if peer == escorted_by or peer == grabbing_by:
		_release()


func _physics_process(delta: float) -> void:
	if multiplayer.is_server():
		_host_step(delta)


# --- Every peer: the body's pose --------------------------------------------------

func _process(_delta: float) -> void:
	if npc_body != null:
		var held := grabbing_by != 0 or escorted_by != 0
		npc_body.set_pose(pose_for(opening, held, npc_body.speed) if cowering == "" or held else ("cower" if cowering == "down" else "hands_up"))


## Host (#383): down on the floor ("down") or hands up ("hands_up") for
## `seconds`, because of `peer` (0 for nobody in particular).
func cower(kind: String, seconds: float, peer := 0) -> void:
	if escorted_by != 0 or grabbing_by != 0:
		return
	cowering = kind
	cower_left = maxf(cower_left, seconds)
	if peer != 0:
		complied_with = peer


## Does a grab or lead by `peer` now find her complying (no panic button)? Pure.
static func complies_with(cowering_now: String, complied: int, peer: int) -> bool:
	return cowering_now != "" and complied != 0 and complied == peer


## Host (#383 playtest 6): "Come with me." from `peer` she complies with: she
## walks along like an escort (no pistol needed, no panic button). Returns
## whether she came.
func lead(peer: int) -> bool:
	if escorted_by != 0 or grabbing_by != 0 or heist == null:
		return false
	var p: Node3D = heist.get_player(peer)
	if p == null or _flat_dist(p.global_position, global_position) > BREAK_RANGE - 0.5:
		return false
	_compliant = complies_with(cowering, complied_with, peer)
	cowering = ""
	cower_left = 0.0
	escorted_by = peer
	_gunpoint = false
	if not _alarm_tripped and not _compliant:
		_alarm_tripped = true
		heist.raise_alarm(alarm_text, escorted_by)
		heist.heist_event.emit("teller_grabbed", {"by": escorted_by})
	return true


## The body's pose for these synced states. Pure: while opening the vault or
## safe (progress 0..1) they kneel at it; held, they keep their hands up unless walking along.
static func pose_for(progress: float, held: bool, moving_speed: float) -> String:
	if progress > 0.0 and progress < 1.0:
		return "work"
	if held and moving_speed < ToonBody.WALK_AT:
		return "hands_up"
	return ""


func _host_step(delta: float) -> void:
	if cower_left > 0.0:
		cower_left = maxf(0.0, cower_left - delta)
		if cower_left <= 0.0 or grabbing_by != 0 or escorted_by != 0:
			cowering = ""
			cower_left = 0.0
	if heist == null or not heist.is_active():
		if escorted_by != 0 or grabbing_by != 0:
			_release()
		return
	if grabbing_by != 0:
		_step_grab(delta)
	elif escorted_by != 0:
		_step_escort(delta)


func _step_grab(delta: float) -> void:
	var grabber: Node3D = heist.get_player(grabbing_by)
	if grabber == null or not Storey.near(grabber.global_position, global_position, GRAB_RANGE):
		_release()
		return
	_grab_t += delta
	grab_progress = clampf(_grab_t / GRAB_TIME, 0.0, 1.0)
	if _grab_t < GRAB_TIME:
		return
	escorted_by = grabbing_by
	grabbing_by = 0
	grab_progress = 0.0
	if not _alarm_tripped and not _compliant:
		_alarm_tripped = true
		heist.raise_alarm(alarm_text, escorted_by)
		heist.heist_event.emit("teller_grabbed", {"by": escorted_by})


func _step_escort(delta: float) -> void:
	var escort: Node3D = heist.get_player(escorted_by)
	if escort == null or _escort_busy(escorted_by) \
			or (_gunpoint and heist.carried_tool(escorted_by) != "pistol"):
		_release()
		return
	var to: Vector3 = escort.global_position
	_note_crumb(to)
	if _in_view(to):
		_trail = [to]  # in plain sight: straight after them
	elif _trail_length(to) > BREAK_TRAIL:
		_release()  # ran off (or a floor apart, the long way round)
		return
	while _trail.size() > 1 and _flat_dist(global_position, _trail[0]) < CRUMB_REACHED:
		_trail.pop_front()  # caught up with that step of their path
	if _trail.size() > 1:
		_follow(_trail[0], delta, 0.0)  # round a corner, up a stair: where they walked
	else:
		_follow(to, delta)

	var target := _lock_target(to)
	var vault: Vector3 = target.global_position if target else heist.vault_door_position()
	var both_near := Storey.near(to, vault, VAULT_RANGE) \
		and Storey.near(global_position, vault, VAULT_RANGE)
	var already: bool = target.is_open() if target else heist.vault_open
	if already or not both_near:
		opening = 0.0
		return
	opening = minf(1.0, opening + delta / open_time)
	if opening >= 1.0:
		if target:
			target.open_by_keyholder(escorted_by)
		else:
			heist.open_vault_by_teller(escorted_by)
		opening = 0.0


# --- Following through a big building (the Grand Bank, #353) ------------------------------
# On the flat with a clear view she walks straight after her escort, as on the
# small bank. Round a corner or up a switchback stair she follows their path
# instead: a trail of where they walked. Only when that trail grows longer than
# BREAK_TRAIL is she let go, so a stair no longer drops her a storey away.

## Metres between the escort's breadcrumbs, and how close counts as reached.
const CRUMB := 0.5
const CRUMB_REACHED := 0.45
## The longest trail she'll follow before she's let go (m).
const BREAK_TRAIL := 5.0
## More locks she opens besides `opens` (the branch manager: the day gate and
## tonight's vault combination). The one nearest the escort counts.
var opens_also: Array[Node3D] = []
## What the prompts call the locks when she opens more than one (translated where shown).
var lock_text := ""
var _trail: Array[Vector3] = []


func _note_crumb(p: Vector3) -> void:
	if _trail.is_empty() or _trail[_trail.size() - 1].distance_to(p) >= CRUMB:
		_trail.append(p)


## The escort is on her floor, close, with nothing solid between: no trail needed.
func _in_view(p: Vector3) -> bool:
	if not Storey.near(p, global_position, BREAK_RANGE):
		return false
	if not is_inside_tree():
		return true
	var q := PhysicsRayQueryParameters3D.create(global_position + Vector3(0, 1.0, 0), p + Vector3(0, 1.0, 0), 1)
	return get_world_3d().direct_space_state.intersect_ray(q).is_empty()


## Her way to `p` along the trail (m).
func _trail_length(p: Vector3) -> float:
	if _trail.is_empty():
		return global_position.distance_to(p)
	var d := global_position.distance_to(_trail[0])
	for i in range(1, _trail.size()):
		d += _trail[i - 1].distance_to(_trail[i])
	return d + _trail[_trail.size() - 1].distance_to(p)


## The lock she's brought to: whichever of `opens` and `opens_also` is nearest
## the escort (null: heist.gd's vault).
func _lock_target(near: Vector3) -> Node3D:
	var best: Node3D = opens
	for o in opens_also:
		if is_instance_valid(o) and (best == null or o.global_position.distance_to(near) < best.global_position.distance_to(near)):
			best = o
	return best


## Walk toward a spot `keep` short of the escort (or a breadcrumb), facing it.
func _follow(escort_pos: Vector3, delta: float, keep := FOLLOW_DISTANCE) -> void:
	var to_escort := Vector3(escort_pos.x - global_position.x, 0.0, escort_pos.z - global_position.z)
	var gap := to_escort.length()
	if gap <= keep + 0.05:
		velocity = Vector3.ZERO
		Storey.settle(self, delta)
		return
	var dir := to_escort / gap
	var step := minf(catch_up_speed(gap) * delta, gap - keep)
	rotation.y = atan2(-dir.x, -dir.z)
	if is_inside_tree():
		# move_and_slide() moves velocity × the engine's frame time, not our delta
		# (tests step us with their own): scale so it moves exactly `step`.
		var frame := get_physics_process_delta_time() if Engine.is_in_physics_frame() else get_process_delta_time()
		velocity = dir * (step / maxf(frame, 0.0001))
		move_and_slide()
		velocity = Vector3.ZERO
		Storey.settle(self, delta)
	else:
		global_position += dir * step


## How fast she walks to keep up (#383 playtest 7): SPEED close behind, faster as
## the gap grows, up to a sprint, so a running escort doesn't leave her past BREAK_RANGE. Pure.
static func catch_up_speed(gap: float) -> float:
	if gap <= CATCH_UP_FROM:
		return SPEED
	return minf(CATCH_UP_MAX, SPEED + (gap - CATCH_UP_FROM) * 4.0)


## The escort can't keep holding E if they're held, tied or caught.
func _escort_busy(id: int) -> bool:
	if heist.is_cuffed(id):
		return true
	var restraints := get_tree().get_first_node_in_group("restraints")
	return restraints != null and (restraints.is_held(id) or restraints.is_tied(id))


func _release() -> void:
	_compliant = false
	escorted_by = 0
	grabbing_by = 0
	_gunpoint = false
	grab_progress = 0.0
	opening = 0.0
	_grab_t = 0.0
	velocity = Vector3.ZERO
	_trail.clear()


func _lock_name() -> String:
	if lock_text != "":
		return I18n.pack(lock_text)  # several locks (the branch manager)
	return str(opens.get("lock_name")) if opens else I18n.pack(vault_lock_name)


func _sender() -> int:
	if Network.bot_sender != 0:
		return Network.bot_sender  # a tutorial bot acting (#152)
	var id := multiplayer.get_remote_sender_id()
	return id if id != 0 else multiplayer.get_unique_id()


## Flat distance, or INF across floors (storeys).
static func _flat_dist(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x, a.z).distance_to(Vector2(b.x, b.z)) if Storey.same(a, b) else INF
