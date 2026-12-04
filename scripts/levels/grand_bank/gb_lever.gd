class_name GBLever
extends GBSetPiece
## One lever on the Grand Bank (vault routes, #463; spec section 2): the shared
## shape of every LURE and POWER room. Hold E for `use_time` and its effect runs
## for `window` seconds; it costs a noise of `noise` metres when pulled and a
## guard (`checker`) sent to look at it when the window ends; then `cooldown`
## seconds before it can be pulled again, at most `uses` times a heist (0: no
## limit). Only while the heist is quiet: in the alarm a lever refuses ("Nobody's
## falling for that now") and one that is running stops.
##
## A room's script (scripts/levels/grand_bank/roles/) defines an inner class
## that extends this, sets the fields, builds its look and its target body
## (target_body(lever_id, ...)), overrides _apply(by) and _end(), and adds it
## with GBLever.add(lvl, lever, name, at). Guards it pulls away still see: an
## errand moves them (GBErrands), it never blinds them. Cameras and the cart
## hatch's laser can be blacked out (blind_cameras, lasers_off).
##
## Host-authoritative. Synced: `active_until`, `ready_at` (bank-clock seconds,
## BankClock.elapsed, the same on every peer) and `used`.

const REFUSE_TEXT := "Nobody's falling for that now"
const USED_UP_TEXT := "Used up: that won't work twice"
const WORKING_TEXT := "Already working: give it a moment"
const COOLDOWN_TEXT := "Not again yet: people would notice"
const PULL_TEXT := "Pull the lever"

## The room's lever id (GBRoomRoles.LEVERS), also its interact id.
var lever_id := ""
var use_time := 1.0
var window := 30.0
var cooldown := 0.0
var uses := 1
var noise := 0.0
## The guard sent to look when the window ends (a GBPopulation guard's name;
## "" or off duty: the nearest guard on duty).
var checker := ""
var prompt := PULL_TEXT
var clock: BankClock

# Synced
var active_until := -1.0
var ready_at := 0.0
var used := 0

## Host: _apply ran and _end hasn't yet.
var _on := false
## Seconds without a bank clock (a bare lever in a test).
var _t := 0.0


## Add `lever` to the Grand Bank like a set piece (heist, mirror, the bank
## clock; reset with the set pieces), at unmirrored `at`.
static func add(level: GrandBankLevel, lever: GBLever, node_name: String, at := Vector3.ZERO) -> GBLever:
	lever.name = node_name
	lever.heist = level.heist
	lever.lvl = level
	lever.mirrored = level.mirrored
	lever.clock = level.clock
	if level.set_pieces != null:
		lever.shove = level.set_pieces.shove
		level.set_pieces.pieces.append(lever)
	lever.position = level._m(at)
	lever.build_look()
	level.add_child(lever, true)
	return lever


func _ready() -> void:
	super._ready()
	add_to_group("gb_levers")
	NetUtil.add_sync(self, [".:active_until", ".:ready_at", ".:used"])


## The lever's look and target bodies (a subclass's).
func build_look() -> void:
	pass


# --- Every peer --------------------------------------------------------------------------

func now() -> float:
	return clock.elapsed if clock != null else _t


func active() -> bool:
	return now() < active_until


func ready() -> bool:
	return now() >= ready_at and not used_up() and not active()


func used_up() -> bool:
	return uses > 0 and used >= uses


## Seconds of the window left (0 when it isn't running).
func seconds_left() -> float:
	return maxf(0.0, active_until - now())


## What E offers on this lever (a subclass with more to say calls this).
func lever_offer(_peer: int) -> Dictionary:
	if heist != null and heist.is_alarm():
		return {"prompt": REFUSE_TEXT, "time": 0.0, "info_only": true}
	if used_up():
		return {"prompt": USED_UP_TEXT, "time": 0.0, "info_only": true}
	if active():
		return {"prompt": WORKING_TEXT, "time": 0.0, "info_only": true}
	if not ready():
		return {"prompt": COOLDOWN_TEXT, "time": 0.0, "info_only": true}
	return {"prompt": prompt, "time": use_time}


func _offer(_target: String, peer: int) -> Dictionary:
	return lever_offer(peer)


func _use(_target: String, peer: int) -> void:
	pull(peer)


## Where the lever is (its first target, or itself), in world space.
func spot() -> Vector3:
	for id: String in targets:
		return (targets[id] as Node3D).global_position
	return global_position


# --- Host ---------------------------------------------------------------------------------

## Host: `by` pulled it. False if it refused (the alarm, used up, running, cooling down).
func pull(by: int) -> bool:
	if not ready() or (heist != null and heist.is_alarm()):
		return false
	used += 1
	active_until = now() + window
	ready_at = active_until + cooldown
	_on = true
	if noise > 0.0 and heist != null:
		heist.make_noise(spot(), noise)
	print("[lever] %s pulled by %d: %d s" % [lever_id, by, int(window)])
	if heist != null:
		heist.heist_event.emit("lever_pulled", {"by": by, "lever": lever_id})
	_apply(by)
	return true


## Host: start the effect (a subclass's).
func _apply(_by: int) -> void:
	pass


## Host: stop the effect (a subclass's).
func _end() -> void:
	pass


## Optional: SlipTrip hazards while the window runs (GBSetPieces.hazards adds them).
func hazards() -> Array[Dictionary]:
	return []


func _physics_process(delta: float) -> void:
	if not multiplayer.is_server():
		return
	if clock == null and heist != null and heist.is_active():
		_t += delta
	tick()


## Host: end the window when its time is up (the checker goes to look), or at
## once in the alarm (nobody checks: they're all chasing).
func tick() -> void:
	if not _on:
		return
	var alarm: bool = heist != null and heist.is_alarm()
	if alarm:
		active_until = minf(active_until, now())
	elif now() < active_until:
		return
	_on = false
	_end()
	print("[lever] %s over" % lever_id)
	if heist != null:
		heist.heist_event.emit("lever_ended", {"lever": lever_id})
	if not alarm:
		var g := checker_guard()
		if g != null:
			g.investigate(spot())


## Host: who checks the lever: `checker` if he's on duty, else the nearest guard on duty.
func checker_guard() -> Node3D:
	if lvl == null:
		return null
	var best: Node3D = null
	var best_d := INF
	for g in lvl.guards:
		if not is_instance_valid(g) or g.is_out():
			continue
		if checker != "" and str(g.name) == checker:
			return g
		var d: float = g.global_position.distance_to(spot()) + (0.0 if Storey.same(g.global_position, spot()) else 30.0)
		if d < best_d:
			best_d = d
			best = g
	return best


## Every peer, on Play again.
func reset() -> void:
	if _on and is_inside_tree() and multiplayer.is_server():
		_end()
	_on = false
	active_until = -1.0
	ready_at = 0.0
	used = 0
	_t = 0.0


# --- Blackouts (spec section 2): never stacking, extending to the later end ----------------

## Host: every Grand Bank camera jammed for `seconds` (SecurityCamera.jam keeps the later end).
static func blind_cameras(level: Level, seconds: float) -> void:
	for c in level.cameras:
		if is_instance_valid(c) and c.has_method("jam"):
			c.jam(seconds)


## Host: the cart hatch's laser unlit for `seconds` (BlinkingLaser.switch_off keeps the later end).
static func lasers_off(level: Level, seconds: float) -> void:
	var laser := level.get_node_or_null("CartHatchLaser")
	if laser != null and laser.has_method("switch_off"):
		laser.switch_off(seconds)
