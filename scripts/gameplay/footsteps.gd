class_name Footsteps
extends Node
## Footstep noise (stealth movement, docs/audit/2026-11-29-gameplay-audit.md P1).
## The host samples each free, masked player's speed from their synced position
## every SAMPLE seconds. Walking is heard by guards within WALK_RADIUS, sprinting
## within SPRINT_RADIUS; crouching is silent. Heard = the guard comes to look
## (heist.make_noise -> guard.investigate), only while the crew is sneaking.
## Unmasked players are customers: their footsteps are nobody's business.
## Jumps bigger than TELEPORT (respawns, scripted dev runs) are ignored.

const NetUtil := preload("res://scripts/net_util.gd")

const SAMPLE := 0.25
const WALK_MIN := 1.0      # m/s: below this you're shuffling, silently
const SPRINT_MIN := 5.5    # m/s: above this you're sprinting
const WALK_RADIUS := 4.0
const SPRINT_RADIUS := 9.0
const TELEPORT := 3.0      # metres moved in one sample that can't be footsteps

var heist: Node

## Synced: peer id -> the noise radius of their last steps (0 = silent), for the HUD.
var noise := {}

var _last := {}  # host: peer id -> last sampled position
var _t := 0.0


func _ready() -> void:
	NetUtil.add_sync(self, [".:noise"])


func reset() -> void:
	_last.clear()
	noise = {}
	_t = 0.0


## How loud a player moving at `speed` m/s is: 0, WALK_RADIUS or SPRINT_RADIUS. Pure.
static func radius_for(speed: float, crouching: bool) -> float:
	if crouching or speed < WALK_MIN:
		return 0.0
	return SPRINT_RADIUS if speed >= SPRINT_MIN else WALK_RADIUS


## How loud `peer` was last sample (every peer, from the synced table).
func noise_of(peer: int) -> float:
	return float(noise.get(peer, 0.0))


func _physics_process(delta: float) -> void:
	if heist == null or not multiplayer.is_server() or not heist.is_active():
		return
	_t += delta
	if _t < SAMPLE:
		return
	sample(_t)
	_t = 0.0


## Host: one sample over the last `dt` seconds (public for tests).
func sample(dt: float) -> void:
	var out := {}
	for p in heist.get_free_players():
		var id: int = p.name.to_int()
		var pos: Vector3 = p.global_position
		var prev = _last.get(id)
		_last[id] = pos
		if prev == null or dt <= 0.0:
			continue
		var moved := Vector2(pos.x - prev.x, pos.z - prev.z).length()
		if moved > TELEPORT or heist.spot_factor(p) < 1.0:
			continue
		var r := radius_for(moved / dt, p.get("crouching") == true)
		if r > 0.0:
			out[id] = r
			heist.make_noise(pos, r)
	if out != noise:
		noise = out
