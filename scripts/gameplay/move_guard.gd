class_name MoveGuard
extends RefCounted
## Host-side movement sanity check (#255; spec:
## docs/superpowers/specs/2026-11-29-movement-guard-design.md). Each player
## moves their own body, so a modded client could teleport next to the vault.
## The host gives each player a movement allowance that refills at MAX_SPEED
## and holds up to RESERVE; each position update spends the horizontal
## distance moved. Overdrawn = a violation: actions are refused for PAUSE.
## Pure functions over a per-player state dictionary
## {pos, t, allowance, paused_until, grace_until} (empty = no update yet).

const MAX_SPEED := 9.0   # m/s: sprint 7.0 + 25 % slack, rounded up
const RESERVE := 4.0     # m: updates bunched up by lag fit in this
const PAUSE := 2.0       # s: actions refused after a violation
const GRACE := 3.0       # s: after a respawn, any jump is accepted (covers the round trip)
## Previous height under this: fell off the map, put back at spawn. Below the
## deepest basement (3 storeys, -11.1 m) and above where a fall is caught
## (player.gd: at most -13 m), so the trip back to spawn is never a violation.
const FELL_BELOW := -12.5
const GAP := 0.1          # s: a wait longer than this between measurements is a lag gap
const BANK := 0.5         # s: how long a lag gap's unused allowance lasts (a burst split across frames)


## A new position update at host time `now`. True if it's a violation.
## Call it at most once per host physics frame per player, so a burst of
## updates is measured over the real time that passed.
static func step(state: Dictionary, pos: Vector3, now: float) -> bool:
	if not state.has("pos"):
		state.pos = pos
		state.t = now
		state.allowance = RESERVE
		return false
	# The stored allowance is capped, but the refill for this gap isn't: a
	# long gap (lost packets, a frozen host) allows what it could honestly hold.
	# What's left of a gap's refill lasts BANK seconds, in case the burst of
	# queued updates lands over two host frames.
	var dt := maxf(0.0, now - float(state.t))
	var stored := float(state.allowance)
	if now >= float(state.get("bank_until", -INF)):
		stored = minf(RESERVE, stored)
	var allowance := stored + dt * MAX_SPEED
	var from: Vector3 = state.pos
	var violation := false
	if now < float(state.get("grace_until", -INF)) or from.y < FELL_BELOW:
		allowance = RESERVE
	else:
		allowance -= Vector2(pos.x - from.x, pos.z - from.z).length()
		if allowance < 0.0:
			violation = true
			state.paused_until = now + PAUSE
			allowance = RESERVE  # one teleport, one pause: the new spot is the baseline
			state.bank_until = -INF
		elif dt > GAP and allowance > RESERVE:
			state.bank_until = now + BANK
	state.allowance = allowance
	state.pos = pos
	state.t = now
	return violation


## Are this player's actions refused right now?
static func paused(state: Dictionary, now: float) -> bool:
	return now < float(state.get("paused_until", -INF))


## Accept any jump for GRACE seconds (a respawn the host started).
static func grace(state: Dictionary, now: float) -> void:
	state.grace_until = now + GRACE
