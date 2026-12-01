class_name Police
extends Node
## The police assault's officers (#226,
## docs/superpowers/specs/2026-11-29-police-assault-design.md). A child of
## heist.gd, like Surprises.
##
## When the assault starts, the host sends a wave of officers through the
## level's police entries (Level.police_entries(), round-robin) at once, then
## another every WAVE_INTERVAL until the assault clock runs out. Officers are
## guards with `police = true` (guard.gd): alerted from the start, chasing only
## who they can see. They're built on every peer by RPC with the same name, so
## the guard's own synchronizer lines up. Their syncs only go to peers that
## have built this level; one that builds it mid-assault (a late joiner) gets
## the live officers replayed then (heist._level_built -> replay_to). Play
## again removes them on every peer (_clear, and each client tidies itself
## back at staging). Officers and chasing guards share the latest sighting of
## any player (note_sighting); with nothing recent they sweep between entries.

const GuardScript := preload("res://scripts/gameplay/guard.gd")
const WAVE_INTERVAL := 20.0
## How long a shared sighting stays worth chasing down (s).
const SIGHTING_TTL := 20.0

var heist: Node
## Every peer: the officers in this assault.
var officers: Array[Node3D] = []

var _active := false
var _t := 0.0
var _waves: Array[float] = []
var _next := 0
var _entry := 0
var _count := 0  # officers spawned this assault (names stay unique)
var _sighting = null  # Vector3 or null: the latest place anyone saw a player
var _sighting_t := 0.0


func _ready() -> void:
	pass


# --- Pure rules (unit-tested) -------------------------------------------------------

## When each wave arrives (seconds into the assault): one at 0, then every
## `interval` while the clock lasts.
static func wave_times(clock: float, interval: float) -> Array[float]:
	var out: Array[float] = []
	var t := 0.0
	while t < clock:
		out.append(t)
		t += interval
	return out


# --- Host ---------------------------------------------------------------------------

## Host: the assault started.
func begin() -> void:
	if heist == null or not multiplayer.is_server():
		return
	_active = true
	_t = 0.0
	_next = 0
	_entry = 0
	_count = 0
	var pacing: Dictionary = heist.level_pacing() if heist.has_method("level_pacing") else {}
	_waves = wave_times(Pacing.tier_value(pacing, "assault", heist.difficulty), Pacing.value(pacing, "wave_interval", WAVE_INTERVAL))
	_breach.rpc()


func reset() -> void:
	_active = false
	_t = 0.0
	_next = 0
	_sighting = null
	if multiplayer.is_server() and multiplayer.has_multiplayer_peer():
		_clear.rpc()
	else:
		_clear()


## Every peer: no officers, breaches shut.
@rpc("authority", "call_local", "reliable")
func _clear() -> void:
	for o in officers:
		if is_instance_valid(o):
			o.queue_free()
	officers.clear()
	if heist != null and heist.level != null:
		heist.level.close_breaches()


## A client that missed the reset (a dropped packet, a level swap) still
## clears up once the heist is back at the van.
func _tidy(state: int) -> void:
	if state == heist.State.STAGING and not officers.is_empty():
		_clear()


## Host: an officer or a chasing guard saw a player at `pos`.
func note_sighting(pos: Vector3) -> void:
	_sighting = pos
	_sighting_t = Time.get_ticks_msec() / 1000.0


## The latest sighting if it's still fresh, else null.
func recent_sighting():
	if _sighting == null or Time.get_ticks_msec() / 1000.0 - _sighting_t > SIGHTING_TTL:
		return null
	return _sighting


func _physics_process(delta: float) -> void:
	if heist != null and not multiplayer.is_server():
		_tidy(heist.state)
		return
	if not _active or heist == null or not heist.is_assault():
		return
	_t += delta
	while _next < _waves.size() and _t >= _waves[_next]:
		_spawn_wave()
		_next += 1


func _spawn_wave() -> void:
	var entries: Array[Vector3] = heist.level.police_entries()
	if entries.is_empty():
		return
	var n := int(Difficulty.value(heist.difficulty, "officers"))
	# A level's cap on officers alive at once (Level.pacing(): the Grand Bank's 8).
	var pacing: Dictionary = heist.level_pacing() if heist.has_method("level_pacing") else {}
	if pacing.has("max_officers"):
		# Alive = still in it: not out cold or tied (those stay on the floor till the end).
		var alive := officers.filter(func(o: Node3D) -> bool: return is_instance_valid(o) and not (o.has_method("is_out") and o.is_out())).size()
		n = clampi(int(pacing.max_officers) - alive, 0, n)
	var used := {}
	for i in n:
		var e_index := _entry % entries.size()
		_entry += 1
		var spread := Vector3((used.get(e_index, 0)) * 0.9, 0, 0)  # side by side at a shared entry
		used[e_index] = used.get(e_index, 0) + 1
		var officer_name := "Officer%d" % _count
		spawn_officer.rpc(officer_name, entries[e_index] + spread)
		_show_to_built_peers(officer_name)
		_count += 1
		heist.heist_event.emit("officers_arrived", {"entry": e_index, "officer": officer_name})
	print("[heist] police: %d officers in (%d total)" % [n, officers.size()])


## [[name, position], ...] for every live officer: what a late joiner needs.
func replay_list() -> Array:
	var out := []
	for o in officers:
		if is_instance_valid(o):
			out.append([str(o.name), o.global_position])
	return out


## Host: `peer_id` just built the current level (heist._level_built): if the
## assault is on, open its breaches and build the live officers there too.
func replay_to(peer_id: int) -> void:
	if not multiplayer.is_server() or not _active:
		return
	_breach.rpc_id(peer_id)
	for r in replay_list():
		spawn_officer.rpc_id(peer_id, r[0], r[1])
		var o: Node = heist.level.get_node_or_null(NodePath(r[0]))
		if o and o.has_node("Sync"):  # i18n-ignore (node name)
			(o.get_node("Sync") as MultiplayerSynchronizer).set_visibility_for(peer_id, true)


## Host: a new officer's sync goes only to peers that have built this level.
func _show_to_built_peers(officer_name: String) -> void:
	var o: Node = heist.level.get_node_or_null(NodePath(officer_name))
	if o == null or not o.has_node("Sync"):  # i18n-ignore (node name)
		return
	var sync: MultiplayerSynchronizer = o.get_node("Sync")
	for peer in heist.built_peers():
		sync.set_visibility_for(peer, true)


# --- Every peer ---------------------------------------------------------------------

## Build an officer named `officer_name` at `pos` (the same on every peer).
@rpc("authority", "call_local", "reliable")
func spawn_officer(officer_name: String, pos: Vector3) -> void:
	if heist == null or heist.level == null or heist.level.has_node(officer_name):
		return
	var g = GuardScript.new()
	g.name = officer_name
	g.heist = heist
	g.police = true
	g.position = pos
	heist.level.add_child(g)
	if g.has_node("Sync"):  # i18n-ignore (node name)
		(g.get_node("Sync") as MultiplayerSynchronizer).public_visibility = false  # per peer (_show_to_built_peers)
	officers.append(g)


@rpc("authority", "call_local", "reliable")
func _breach() -> void:
	if heist != null and heist.level != null:
		heist.level.open_breaches()
