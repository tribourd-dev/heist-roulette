class_name Music
extends Node
## Adaptive music (#72, audio spec "Music"). Lives in main.tscn and follows the
## synced heist state, so everyone hears the same phase; layers within a phase
## follow what's happening near this player.
##
## Phases (each a set of stems at 112 BPM, played in sync):
##   lounge  (menu, staging)  1 layer
##   casing                   1-3 layers: +1 per tension source near you
##   alarm                    1-3 layers: 3 in the last 30 s of the police timer
##   getaway / busted         one-shot stingers, then silence
## Stems are files: assets/music/shared/<phase>_<layer>.ogg (layer 1..3) and
## <phase>.ogg for stingers (generated with Stable Audio 3 since 2026-11-30,
## docs/audio-credits.md: casing and alarm are one loop split into three frequency
## bands, bass first, so each added layer brings in more of the band). Missing files
## are skipped (no placeholder tunes). Phase changes wait
## for the next beat and crossfade; layers fade in and out.
## Tension never depends on anyone's role.

const BPM := 112.0
const BEAT := 60.0 / BPM
const FADE := 1.5  # seconds for layer and phase crossfades
const MUSIC_DIR := "res://assets/music/shared/"
const LAYERED := ["lounge", "casing", "alarm"]
const STINGERS := ["getaway", "busted"]
## Police seconds left under which the alarm plays all three layers.
const FINAL_STRETCH := 30.0
## Metres: a suspicious guard closer than this to you counts as tension.
const NEAR := 15.0

const HeistScript := preload("res://scripts/gameplay/heist.gd")

var _phase := ""
var _pending := ""
var _beat_clock := 0.0
var _players := {}  # phase -> Array[AudioStreamPlayer] (one per layer)
var _stinger: AudioStreamPlayer
var _last_state := -1
var _logged := ""  # last phase/layers printed with --log


func _ready() -> void:
	_stinger = AudioStreamPlayer.new()
	_stinger.bus = "Music"
	add_child(_stinger)


# --- Pure rules (unit-tested) -------------------------------------------------------

## The phase for a heist state; "" before any heist exists (main menu: lounge).
static func phase_for(state: int, has_heist: bool) -> String:
	if not has_heist:
		return "lounge"
	match state:
		HeistScript.State.CASING: return "casing"
		HeistScript.State.ALARM, HeistScript.State.ASSAULT: return "alarm"
		HeistScript.State.ESCAPED: return "getaway"
		HeistScript.State.FAILED: return "busted"
	return "lounge"


## How many layers to play (1-3). `tension` counts sources near this player
## while casing; `time_left` is the police timer during the alarm.
static func layers_for(phase: String, tension: int, time_left: float) -> int:
	match phase:
		"casing": return clampi(1 + tension, 1, 3)
		"alarm": return 3 if time_left <= FINAL_STRETCH else 2
	return 1


## Tension sources (0-3) from a snapshot: {guard_near: bool, camera_seeing: bool,
## loot_moving: bool}.
static func tension_from(s: Dictionary) -> int:
	return int(s.get("guard_near", false)) + int(s.get("camera_seeing", false)) + int(s.get("loot_moving", false))


## A one-shot sting for a state change, or "": the police storming in (#226).
static func stinger_for(before: int, now: int) -> String:
	return "assault" if now == HeistScript.State.ASSAULT and before != now else ""


## Seconds until the next beat boundary, given time since the clock started.
static func until_next_beat(clock: float) -> float:
	var r := fmod(clock, BEAT)
	return 0.0 if is_zero_approx(r) else BEAT - r


static func stem_path(phase: String, layer: int) -> String:
	return MUSIC_DIR + ("%s_%d.ogg" % [phase, layer] if layer > 0 else "%s.ogg" % phase)


# --- Running ------------------------------------------------------------------------

func _process(delta: float) -> void:
	_beat_clock += delta
	var heist := get_tree().get_first_node_in_group("heist")
	var now_state: int = heist.state if heist else -1
	var sting := stinger_for(_last_state, now_state)
	_last_state = now_state
	if sting != "" and ResourceLoader.exists(stem_path(sting, 0)):
		_stinger.stream = load(stem_path(sting, 0))
		_stinger.play()
	var want := phase_for(heist.state if heist else 0, heist != null)
	if want != _phase and want != _pending:
		_pending = want
	if _pending != "" and until_next_beat(_beat_clock) <= delta:
		_switch(_pending)
		_pending = ""
	var layers := 1
	if heist and _phase in LAYERED:
		layers = layers_for(_phase, tension_from(_snapshot(heist)), heist.time_left)
	_fade_layers(delta, layers)
	if Network.dev_log_positions and _phase != "" and "%s/%d" % [_phase, layers] != _logged:  # --log: real-run checks
		_logged = "%s/%d" % [_phase, layers]
		print("[music] %s, %d of %d layers" % [_phase, layers, _players.get(_phase, []).size()])


func _switch(phase: String) -> void:
	_phase = phase
	if phase in STINGERS:
		var f := stem_path(phase, 0)
		if ResourceLoader.exists(f):
			_stinger.stream = load(f)
			_stinger.play()
	elif not _players.has(phase):
		_players[phase] = _make_layers(phase)


func _make_layers(phase: String) -> Array:
	var out := []
	for layer in range(1, 4):
		var f := stem_path(phase, layer)
		if not ResourceLoader.exists(f):
			break
		var p := AudioStreamPlayer.new()
		p.bus = "Music"
		p.stream = load(f)
		p.volume_db = -80.0
		add_child(p)
		p.play()  # every layer runs; volume decides what's heard
		out.append(p)
	return out


## Fade the current phase's first `layers` stems in, everything else out.
func _fade_layers(delta: float, layers: int) -> void:
	var step := 80.0 * delta / FADE
	for phase in _players:
		var list: Array = _players[phase]
		for i in list.size():
			var on: bool = phase == _phase and i < layers
			var p: AudioStreamPlayer = list[i]
			p.volume_db = move_toward(p.volume_db, 0.0 if on else -80.0, step)


func _snapshot(heist: Node) -> Dictionary:
	var me: Node3D = heist.get_player(multiplayer.get_unique_id()) if multiplayer.has_multiplayer_peer() else null
	var guard_near := false
	if me:
		for g in heist.get_guards():
			if (g.alerted or g.suspicion > 0.05) and g.global_position.distance_to(me.global_position) < NEAR:
				guard_near = true
				break
	var camera_seeing := false
	for c in get_tree().get_nodes_in_group("security_cameras"):
		if c.suspicion > 0.05:
			camera_seeing = true
			break
	var loot_moving := false
	for b in heist.get_bags():
		if b.carried_by != 0:
			loot_moving = true
			break
	return {"guard_near": guard_near, "camera_seeing": camera_seeing, "loot_moving": loot_moving}


## Layers currently audible for `phase` (for tests and the debug log).
func audible_layers(phase: String) -> int:
	var n := 0
	for p in _players.get(phase, []):
		if p.volume_db > -40.0:
			n += 1
	return n
