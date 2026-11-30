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
## How far the loops dip while a stinger plays over them (dB).
const STING_DIP_DB := -6.0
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
var _players := {}  # phase -> {player, sync: AudioStreamSynchronized, vols: Array[float]}
var _pending_sting := ""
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
## `before` is -1 on the first frame (a spectator joining mid-assault): no sting then.
static func stinger_for(before: int, now: int) -> String:
	return "assault" if now == HeistScript.State.ASSAULT and before >= 0 and before != now else ""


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
		_pending_sting = sting  # on the next beat, like phase changes
	var want := phase_for(heist.state if heist else 0, heist != null)
	if want != _phase and want != _pending:
		_pending = want
	if until_next_beat(_beat_clock) <= delta:
		if _pending_sting != "":
			_stinger.stream = load(stem_path(_pending_sting, 0))
			_stinger.play()
			_log("%s stinger" % _pending_sting)  # i18n-ignore
			_pending_sting = ""
		if _pending != "":
			_switch(_pending)
			_pending = ""
	var layers := 1
	if heist and _phase in LAYERED:
		layers = layers_for(_phase, tension_from(_snapshot(heist)), heist.time_left)
	_fade_layers(delta, layers)
	if _phase in LAYERED:
		_log("%s, %d of %d layers" % [_phase, layers, _players[_phase].vols.size() if _players.has(_phase) else 0])  # i18n-ignore


func _log(line: String) -> void:  # --log: real-run checks, printed when it changes
	if Network.dev_log_positions and line != _logged:
		_logged = line
		print("[music] " + line)


func _switch(phase: String) -> void:
	_phase = phase
	if phase in STINGERS:
		var f := stem_path(phase, 0)
		if ResourceLoader.exists(f):
			_stinger.stream = load(f)
			_stinger.play()
			_log("%s stinger" % phase)  # i18n-ignore
		return
	if not _players.has(phase):
		var made := _make_layers(phase)
		if made.is_empty():
			return
		_players[phase] = made
	var p: AudioStreamPlayer = _players[phase].player
	if not p.playing:
		p.play()  # every layer from bar 1, together


## One player per phase: its stems in an AudioStreamSynchronized, so the layers
## (frequency bands of one loop) stay sample-locked; each layer has its own volume.
## {} if the phase has no files.
func _make_layers(phase: String) -> Dictionary:
	var sync := AudioStreamSynchronized.new()
	var streams: Array[AudioStream] = []
	for layer in range(1, 4):
		var f := stem_path(phase, layer)
		if not ResourceLoader.exists(f):
			break
		streams.append(load(f))
	if streams.is_empty():
		return {}
	sync.stream_count = streams.size()
	var vols: Array[float] = []
	for i in streams.size():
		sync.set_sync_stream(i, streams[i])
		sync.set_sync_stream_volume(i, -80.0)
		vols.append(-80.0)
	var p := AudioStreamPlayer.new()
	p.bus = "Music"
	p.stream = sync
	add_child(p)
	return {"player": p, "sync": sync, "vols": vols}


## Fade the current phase's first `layers` stems in, everything else out; a phase
## that has faded out completely stops, so it starts from bar 1 next time. The
## loops dip under a stinger that plays over them (the assault sting).
func _fade_layers(delta: float, layers: int) -> void:
	var step := 80.0 * delta / FADE
	var top := STING_DIP_DB if _stinger.playing else 0.0
	for phase in _players:
		var m: Dictionary = _players[phase]
		var silent := true
		for i in m.vols.size():
			var on: bool = phase == _phase and i < layers
			m.vols[i] = move_toward(m.vols[i], top if on else -80.0, step)
			m.sync.set_sync_stream_volume(i, m.vols[i])
			silent = silent and m.vols[i] <= -80.0
		if silent and phase != _phase and m.player.playing:
			m.player.stop()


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
	if _players.has(phase) and _players[phase].player.playing:
		for v: float in _players[phase].vols:
			if v > -40.0:
				n += 1
	return n
