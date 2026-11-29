class_name FootstepAudio
extends Node
## Footstep sounds (#71). Lives in main.tscn. Every peer plays every player's
## steps from their synced gait (player.gait, Footsteps.GAIT_*), so what you
## hear matches what guards hear: walking and sprinting make steps, crouching
## and standing still don't. Sounds only: the stealth noise itself stays in
## Footsteps (host).
##
## The floor under each player picks the surface: the level's indoor floors
## (Level.floors / surface_at), else the street. Files:
## assets/audio/shared/footstep_<surface>_<n>.ogg (n = 1..VARIANTS). A missing
## surface is silent (no placeholder tones for footsteps).

const SOUND_DIR := "res://assets/audio/shared/"
const SURFACES := ["tile", "carpet", "concrete"]
const VARIANTS := 5
## Seconds between steps.
const WALK_INTERVAL := 0.5
const SPRINT_INTERVAL := 0.32
## How far steps carry for players (guards use Footsteps' own radii).
const WALK_RANGE := 15.0
const SPRINT_RANGE := 25.0
const WALK_DB := -8.0
const SPRINT_DB := -2.0
## Your own steps sit a little under everyone else's.
const OWN_DB := -4.0

var _timers := {}  # player instance id -> seconds until the next step
var _last := {}    # player instance id -> last variant played
var _cache := {}   # path -> AudioStream, or null when missing
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()


# --- Pure rules (unit-tested) -------------------------------------------------------

## Seconds between steps for a gait; 0 = no steps.
static func interval_for(gait: int) -> float:
	match gait:
		Footsteps.GAIT_WALK: return WALK_INTERVAL
		Footsteps.GAIT_SPRINT: return SPRINT_INTERVAL
	return 0.0


## One frame of a player's step clock. `timer` < 0 means "not walking yet".
## Returns [new timer, step now?]. Starting to move steps at once.
static func advance(timer: float, gait: int, delta: float) -> Array:
	var every := interval_for(gait)
	if every <= 0.0:
		return [-1.0, false]
	if timer < 0.0:
		return [every, true]
	timer -= delta
	if timer <= 0.0:
		return [timer + every, true]
	return [timer, false]


## A variant (0-based) that isn't the one just played. `roll` in [0, 1).
static func pick_variant(last: int, count: int, roll: float) -> int:
	if count <= 1:
		return 0
	if last < 0 or last >= count:
		return mini(int(roll * count), count - 1)
	var v := int(roll * (count - 1))
	return v + 1 if v >= last else v


static func audio_path(surface: String, variant: int) -> String:
	return SOUND_DIR + "footstep_%s_%d.ogg" % [surface, variant + 1]


# --- Running ------------------------------------------------------------------------

func _process(delta: float) -> void:
	var heist := get_tree().get_first_node_in_group("heist")
	if heist == null:
		return
	var level: Node = heist.get("level")
	var me := multiplayer.get_unique_id() if multiplayer.has_multiplayer_peer() else 0
	var seen := {}
	for p in heist.get_players():
		if not (p is Node3D) or p.get("gait") == null:
			continue
		var id: int = p.get_instance_id()
		seen[id] = true
		var gait := int(p.get("gait"))
		var r: Array = advance(float(_timers.get(id, -1.0)), gait, delta)
		_timers[id] = r[0]
		if r[1]:
			var surface: String = level.surface_at(p.global_position) if level and level.has_method("surface_at") else "concrete"
			_step(p, surface, gait, p.name.to_int() == me)
	for id in _timers.keys():
		if not seen.has(id):
			_timers.erase(id)
			_last.erase(id)


func _step(p: Node3D, surface: String, gait: int, own: bool) -> void:
	var id := p.get_instance_id()
	var v := pick_variant(int(_last.get(id, -1)), VARIANTS, _rng.randf())
	_last[id] = v
	var stream := _stream(audio_path(surface, v))
	if stream == null:
		return
	var s := AudioStreamPlayer3D.new()
	s.bus = "World"
	s.stream = stream
	var sprint := gait == Footsteps.GAIT_SPRINT
	s.max_distance = SPRINT_RANGE if sprint else WALK_RANGE
	s.volume_db = (SPRINT_DB if sprint else WALK_DB) + (OWN_DB if own else 0.0)
	s.pitch_scale = _rng.randf_range(0.93, 1.07)
	add_child(s)
	s.global_position = p.global_position + Vector3(0, 0.05, 0)
	s.finished.connect(s.queue_free)
	s.play()


func _stream(path: String) -> AudioStream:
	if not _cache.has(path):
		_cache[path] = load(path) if ResourceLoader.exists(path) else null
	return _cache[path]
