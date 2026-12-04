class_name ManTrapOverride
extends Obstacle
## The override button in the man-trap's control booth (Grand Bank layer 4;
## stage 2, #352). Keep a hand on it (hold E: a host-timed hold, like the
## drill) and both of the man-trap's doors stand open; let go and they shut
## (once nobody stands in them). The booth is on the inside: whoever got in can
## hold it for the crew, or the cart.
##
## The override key (the guards' key cabinet, vault routes #483): turn it
## (1 s) and both doors stay open KEY_HOLD seconds with nobody's hand on the
## button, then it needs KEY_COOLDOWN to reset. Without the key, unchanged.

const REACH := 2.5
const KEY_TIME := 1.0
const KEY_HOLD := 30.0
const KEY_COOLDOWN := 90.0

var trap: ManTrap

# Synced: seconds until the key can be turned again (the hold, then the reset).
var key_wait := 0.0


func _ready() -> void:
	super()
	NetUtil.add_sync(self, [".:key_wait"])


func reset() -> void:
	super()
	key_wait = 0.0


func _offer(peer: int) -> Dictionary:
	if trap == null:
		return {}
	if trap.override_by != 0 and trap.override_by != peer:
		return {"prompt": "Someone has a hand on the override", "time": 0.0, "info_only": true}
	if has_key() and key_wait <= 0.0 and trap.override_by == 0:
		return {"prompt": I18n.t("Turn the override key: both doors open for %d s") % int(KEY_HOLD), "time": KEY_TIME}
	var out := {"prompt": "Hold the override: both doors open", "time": 1.0, "hold_action": "override:" + interact_id}
	if has_key():
		out["hint"] = I18n.t("The key resets in %d s") % ceili(key_wait)
	return out


## Does the crew hold the override key?
func has_key() -> bool:
	var lvl: Node = heist.level if heist != null else null
	var ring = lvl.get("keyring") if lvl != null else null
	return ring is GBKeyring and ring.has_pass(interact_id) == "override_key"


## Host: the key turned (a plain hold; the button itself is the hold_action).
func _use(peer: int) -> void:
	if not has_key() or key_wait > 0.0 or trap == null:
		return
	trap.hold_both("override_key", peer)
	trap.hold_left = KEY_HOLD
	key_wait = KEY_HOLD + KEY_COOLDOWN


func _process(_delta: float) -> void:
	collision_layer = 1


# --- The host-timed hold ------------------------------------------------------------------

@rpc("any_peer", "call_local", "reliable")
func request_action_start(kind: String, _target_id: int) -> void:
	if not multiplayer.is_server() or trap == null or heist == null or not heist.is_active():
		return
	var peer := _sender()
	if get_interaction(interact_id, peer).get("hold_action", "") != kind:
		return
	var p: Node3D = heist.get_player(peer)
	if p == null or not Storey.near(p.global_position, global_position, REACH + 1.0):
		return
	trap.override_by = peer
	heist.heist_event.emit("mantrap_override", {"by": peer})


@rpc("any_peer", "call_local", "reliable")
func request_action_end() -> void:
	if multiplayer.is_server() and trap != null and trap.override_by == _sender():
		trap.override_by = 0


func hold_status(peer: int) -> Dictionary:
	if trap != null and trap.override_by == peer:
		return {"prompt": "Holding the override: both doors are open", "progress": 1.0}
	return {}


## Host: walked off, they let go; the key's reset counts down.
func _physics_process(delta: float) -> void:
	if not multiplayer.is_server():
		return
	if key_wait > 0.0 and heist != null and heist.is_active():
		key_wait = maxf(0.0, key_wait - delta)
	if trap == null or trap.override_by == 0:
		return
	var p: Node3D = heist.get_player(trap.override_by)
	if p == null or not Storey.near(p.global_position, global_position, REACH + 1.0):
		trap.override_by = 0
