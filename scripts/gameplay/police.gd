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
## the guard's own synchronizer lines up; a peer joining mid-assault gets the
## live ones replayed (replay_list). Play again removes them.

const GuardScript := preload("res://scripts/gameplay/guard.gd")
const WAVE_INTERVAL := 20.0

var heist: Node
## Every peer: the officers in this assault.
var officers: Array[Node3D] = []

var _active := false
var _t := 0.0
var _waves: Array[float] = []
var _next := 0
var _entry := 0
var _count := 0  # officers spawned this assault (names stay unique)


func _ready() -> void:
	Network.player_connected.connect(_on_player_connected)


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
	_waves = wave_times(float(Difficulty.value(heist.difficulty, "assault")), WAVE_INTERVAL)
	_breach.rpc()


func reset() -> void:
	_active = false
	_t = 0.0
	_next = 0
	for o in officers:
		if is_instance_valid(o):
			o.queue_free()
	officers.clear()


func _physics_process(delta: float) -> void:
	if not _active or heist == null or not multiplayer.is_server() or not heist.is_assault():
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
	var used := {}
	for i in n:
		var e_index := _entry % entries.size()
		_entry += 1
		var spread := Vector3((used.get(e_index, 0)) * 0.9, 0, 0)  # side by side at a shared entry
		used[e_index] = used.get(e_index, 0) + 1
		var officer_name := "Officer%d" % _count
		spawn_officer.rpc(officer_name, entries[e_index] + spread)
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


func _on_player_connected(peer_id: int) -> void:
	if not multiplayer.is_server() or not _active:
		return
	_breach.rpc_id(peer_id)
	for r in replay_list():
		spawn_officer.rpc_id(peer_id, r[0], r[1])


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
	officers.append(g)


@rpc("authority", "call_local", "reliable")
func _breach() -> void:
	if heist != null and heist.level != null:
		heist.level.open_breaches()
