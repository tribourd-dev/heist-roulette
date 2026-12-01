class_name GuardCatch
extends Node
## Guards grab, then cuff (guard-catch): a chasing guard or officer who reaches
## a player bear-hugs them instead of cuffing on the spot. The cuffs close over
## CUFF_TIME (officers: POLICE_CUFF_TIME). Meanwhile:
## - the grabbed ("nabbed") player wriggles: each tap of Jump or Interact fills
##   a struggle bar; full, they break free, the guard pinwheels away dizzy for
##   SHAKE_OFF_DIZZY s and nobody can grab them for SLIP_TIME s;
## - a teammate rescues them: a takedown, a hold-up or the taser on the busy
##   guard (allowed even during the alarm, see is_busy()), or bonking him with
##   anything thrown (a bag, a tool, a prop: Bonk finds the hit, then bonk());
## - a second guard who piles on makes the cuffs close faster (PILE_ON).
## Diminishing returns: each break-free within HEAT_WINDOW s of the last adds
## "heat": the next grab needs TAPS_PER_HEAT more taps and cuffs CUFF_SPEEDUP
## times faster. Two wriggles are yours; the third grab needs a friend.
##
## Host-authoritative: guards call grab() (through heist.guard_grab), step()
## runs the clocks, players send request_struggle_tap(). `grabs` is synced, so
## every peer can draw the prompt, the bars and the guard's "GOTCHA!".
## Exits from a grab: cuffed, broke free, the guard out (knocked out, tased,
## held up, tied) or dazed (bonked), the two drifting apart (HOLD_RANGE), the
## player caught some other way or gone, and the heist ending.

const NetUtil := preload("res://scripts/net_util.gd")

## Seconds for a guard's cuffs to close; officers are quicker.
const CUFF_TIME := 2.5
const POLICE_CUFF_TIME := 1.8
## Taps to wriggle free on a first grab, and the extra per heat.
const STRUGGLE_TAPS := 8
const TAPS_PER_HEAT := 5
## Struggle bar lost per second (a slow wriggle loses ground).
const STRUGGLE_DECAY := 0.1
## The cuff time is multiplied by this per heat.
const CUFF_SPEEDUP := 0.75
## Heat fades this long after the last break-free.
const HEAT_WINDOW := 15.0
## Broke free: the guard is dizzy this long, shoved this far back.
const SHAKE_OFF_DIZZY := 1.5
const SHOVE := 1.2
## After breaking free or a rescue: no guard can grab you this long.
const SLIP_TIME := 1.5
## Each extra guard within PILE_RANGE of a nabbed player (one counts) speeds the cuffs by this.
const PILE_ON := 0.5
const PILE_RANGE := 1.6
## The two drift further apart than this (flat, or a floor between): the grab breaks.
const HOLD_RANGE := 2.0
## A thrown thing that hits a busy guard (Bonk.RADIUS) dazes him this long.
const BONK_DIZZY := 3.0
## Seconds a busy guard is out after a rescue takedown or hold-up in the alarm
## (Guard.ALARM_OUT_MAX caps every knock-out in the alarm).
const RESCUE_OUT_TIME := 10.0
## Struggle taps the host counts: the restraint struggle's bucket (K15).
const TAP_RATE := 15.0
const TAP_BURST := 4.0

## Synced: nabbed peer id -> [guard name, cuff progress 0..1, struggle 0..1].
var grabs := {}

var heist: Node

# Host only.
var _guard := {}      # peer -> the guard node holding them
var _cuff_time := {}  # peer -> seconds this grab takes
var _taps := {}       # peer -> taps this grab needs
var _heat := {}       # peer -> [count, seconds since the last break-free]
var _slip := {}       # peer -> seconds of grab immunity left
var _tap_bucket := {} # peer -> [tokens, time (s)]


func _ready() -> void:
	add_to_group("guard_catch")
	NetUtil.add_sync(self, [".:grabs"])


# --- Queries (every peer) ------------------------------------------------------------------

func is_nabbed(peer: int) -> bool:
	return grabs.has(peer)


## The peer `guard_name` is holding, or 0.
func holding(guard_name: String) -> int:
	for peer: int in grabs:
		if grabs[peer][0] == guard_name:
			return peer
	return 0


func cuff_progress(peer: int) -> float:
	return float(grabs[peer][1]) if grabs.has(peer) else 0.0


func struggle_of(peer: int) -> float:
	return float(grabs[peer][2]) if grabs.has(peer) else 0.0


# --- Pure rules (tested) -----------------------------------------------------------------

## Taps needed to wriggle free at `heat`.
static func taps_needed(heat: int) -> int:
	return STRUGGLE_TAPS + TAPS_PER_HEAT * heat


## Seconds for the cuffs to close at `heat`, for an officer or a guard.
static func cuff_seconds(heat: int, police: bool) -> float:
	return (POLICE_CUFF_TIME if police else CUFF_TIME) * pow(CUFF_SPEEDUP, heat)


## The cuff's speed with `helpers` other guards piled on (only one counts).
static func pile_rate(helpers: int) -> float:
	return 1.0 + PILE_ON * mini(helpers, 1)


# --- Host -------------------------------------------------------------------------------------

## Host: may a guard grab `peer` now? Not nabbed already, not slipping away,
## and free (not cuffed, tied or held by a teammate).
func can_grab(peer: int) -> bool:
	if grabs.has(peer) or _slip.get(peer, 0.0) > 0.0 or heist == null or not heist.is_active():
		return false
	return not heist.is_cuffed(peer) and not heist._is_tied(peer) and not heist._is_held(peer)


## Host: `guard` grabs `peer`. False if he can't (then he keeps coming).
func grab(guard: Node3D, peer: int) -> bool:
	if not multiplayer.is_server() or guard == null or not can_grab(peer) or holding(str(guard.name)) != 0:
		return false
	var heat := heat_of(peer)
	var is_police: bool = guard.get("police") == true
	_guard[peer] = guard
	var crew: int = int(heist.get("crew_size")) if heist != null and heist.get("crew_size") != null else 0
	_cuff_time[peer] = CrewScale.cuff_time(crew, cuff_seconds(heat, is_police))  # a small crew gets a break (#377)
	_taps[peer] = CrewScale.taps(crew, taps_needed(heat))
	grabs[peer] = [str(guard.name), 0.0, 0.0]
	grabs = grabs.duplicate()
	if guard.has_method("on_grab"):
		guard.on_grab(heist.get_player(peer))
	print("[catch] %s nabbed %d: cuffs in %.1f s, %d taps to wriggle free (heat %d)" % [
		guard.name, peer, _cuff_time[peer], _taps[peer], heat])
	heist.heist_event.emit("nabbed", {"id": peer, "guard": str(guard.name), "police": is_police})
	return true


func heat_of(peer: int) -> int:
	return int(_heat[peer][0]) if _heat.has(peer) else 0


func slip_left(peer: int) -> float:
	return _slip.get(peer, 0.0)


func _physics_process(delta: float) -> void:
	if multiplayer.is_server():
		step(delta)


## Host: one tick of every grab, the heat and the slip timers.
func step(delta: float) -> void:
	if heist == null or not heist.is_active():
		if not grabs.is_empty() or not _slip.is_empty():
			reset()
		return
	for peer: int in _slip.keys():
		_slip[peer] -= delta
		if _slip[peer] <= 0.0:
			_slip.erase(peer)
	for peer: int in _heat.keys():
		if grabs.has(peer):
			continue  # the window runs from the last break-free, not while held
		_heat[peer][1] += delta
		if _heat[peer][1] >= HEAT_WINDOW:
			_heat.erase(peer)
	var changed := false
	for peer: int in grabs.keys():
		changed = _step_grab(peer, delta) or changed
	if changed:
		grabs = grabs.duplicate()


## One grab's tick. Returns true (the synced dict changed).
func _step_grab(peer: int, delta: float) -> bool:
	var g: Node3D = _guard.get(peer)
	var p: Node3D = heist.get_player(peer)
	if p == null or heist.is_cuffed(peer) or heist._is_tied(peer):
		_release(peer, "gone")
		return true
	if g == null or not is_instance_valid(g) or g.is_out() or g.get("dizzy") == true:
		_release(peer, "rescued")
		_slip[peer] = SLIP_TIME
		print("[catch] %d rescued: %s is %s" % [peer, g.name if is_instance_valid(g) else "gone", _how(g)])
		heist.heist_event.emit("rescued", {"id": peer, "guard": str(g.name) if is_instance_valid(g) else ""})
		return true
	if not Storey.same(g.global_position, p.global_position) or _flat(g.global_position, p.global_position) > HOLD_RANGE:
		_add_heat(peer)  # pulled apart: it counts like a wriggle, without the stun
		_release(peer, "apart")
		print("[catch] %d and %s drifted apart" % [peer, g.name])
		return true
	var rate := pile_rate(_helpers(g, p))
	var row: Array = grabs[peer]
	row[1] = minf(1.0, float(row[1]) + delta / float(_cuff_time[peer]) * rate)
	row[2] = maxf(0.0, float(row[2]) - STRUGGLE_DECAY * delta)
	if row[1] >= 1.0:
		_release(peer, "cuffed")
		heist.cuff(peer)
		print("[catch] %s cuffed %d" % [g.name, peer])
	return true


## Other awake guards right by the nabbed player (the pile-on).
func _helpers(g: Node3D, p: Node3D) -> int:
	var n := 0
	for o in heist.get_guards():
		if o == g or not is_instance_valid(o) or o.is_out() or o.get("dizzy") == true or not o.alerted:
			continue
		if Storey.same(o.global_position, p.global_position) and _flat(o.global_position, p.global_position) <= PILE_RANGE:
			n += 1
	return n


## Host: something `by` threw hit `g` (Bonk, the one thrown-hit check). If he's
## cuffing someone other than the thrower, he lets go, dazed BONK_DIZZY s.
## Returns whether that was a rescue.
func bonk(g: Node3D, by: int) -> bool:
	if not multiplayer.is_server() or g == null:
		return false
	var peer := holding(str(g.name))
	if peer == 0 or peer == by:
		return false  # your own throw doesn't count
	g.daze(BONK_DIZZY)
	_release(peer, "bonked")
	_slip[peer] = SLIP_TIME
	print("[catch] %s bonked by %d's throw: %d is free" % [g.name, by, peer])
	heist.heist_event.emit("guard_bonked", {"by": by, "id": peer, "guard": str(g.name)})
	return true


static func _how(g) -> String:
	if g == null or not is_instance_valid(g):
		return "gone"
	if g.get("tied") == true:
		return "tied"
	if g.get("surrendered") == true:
		return "held up"  # i18n-ignore (log only)
	if g.is_out():
		return "out cold"  # i18n-ignore (log only)
	return "dazed"


## A player asks to wriggle (each tap of Jump or Interact while nabbed).
@rpc("any_peer", "call_local", "reliable")
func request_struggle_tap() -> void:
	if multiplayer.is_server():
		struggle_tap(_sender())


## Host: one wriggle from `peer`. `now` (seconds) for tests; -1 = the clock.
func struggle_tap(peer: int, now := -1.0) -> void:
	if not grabs.has(peer):
		return
	if now < 0.0:
		now = Time.get_ticks_msec() / 1000.0
	var b: Array = _tap_bucket.get(peer, [TAP_BURST, now])
	var tokens := minf(TAP_BURST, float(b[0]) + (now - float(b[1])) * TAP_RATE)
	if tokens < 1.0:
		_tap_bucket[peer] = [tokens, now]
		return  # faster than any human taps: a script (K15)
	_tap_bucket[peer] = [tokens - 1.0, now]
	var row: Array = grabs[peer]
	row[2] = minf(1.0, float(row[2]) + 1.0 / float(_taps[peer]))
	if row[2] >= 0.999:
		var g: Node3D = _guard.get(peer)
		_add_heat(peer)
		_release(peer, "wriggled")
		_slip[peer] = SLIP_TIME
		var p: Node3D = heist.get_player(peer)
		if is_instance_valid(g) and g.has_method("shake_off"):
			g.shake_off(p.global_position if p != null else g.global_position, SHAKE_OFF_DIZZY, SHOVE)
		print("[catch] %d wriggled free of %s (heat %d)" % [peer, g.name if is_instance_valid(g) else "?", heat_of(peer)])
		heist.heist_event.emit("wriggled_free", {"id": peer, "guard": str(g.name) if is_instance_valid(g) else ""})
	grabs = grabs.duplicate()


func _add_heat(peer: int) -> void:
	_heat[peer] = [heat_of(peer) + 1, 0.0]


func _release(peer: int, _why: String) -> void:
	grabs.erase(peer)
	_guard.erase(peer)
	_cuff_time.erase(peer)
	_taps.erase(peer)
	_tap_bucket.erase(peer)


## Host: nobody nabbed, no heat, no immunity (a new heist, or it ended).
func reset() -> void:
	grabs = {}
	_guard.clear()
	_cuff_time.clear()
	_taps.clear()
	_heat.clear()
	_slip.clear()
	_tap_bucket.clear()


## Banner lines for `me`: a teammate is being cuffed (not about yourself: your
## prompt says it). Every peer, from the synced grabs.
func banner_lines(me: int) -> PackedStringArray:
	var out := PackedStringArray()
	for peer: int in grabs:
		if peer != me:
			out.append(tr("%s got nabbed! Bonk, tase or tackle that guard before the cuffs click!") % Network.display_name(peer))
	return out


func _sender() -> int:
	if Network.bot_sender != 0:
		return Network.bot_sender
	var id := multiplayer.get_remote_sender_id()
	return id if id != 0 else multiplayer.get_unique_id()


static func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x, a.z).distance_to(Vector2(b.x, b.z))
