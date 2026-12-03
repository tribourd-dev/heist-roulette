class_name Shoves
extends Node
## Walking into loose things shoves them (#414, Part 2 of
## docs/superpowers/specs/2026-12-03-ko-ragdoll-design.md): a bag, a tool on
## the floor, a chair. Host-side, the same rule as a limp body's shove
## (LimpBodies.shove_from): players never collide with physical bodies (layer
## 64 isn't in their mask), so a player's own movement is never pushed back by
## host physics; instead the host gives whatever their capsule overlaps an
## impulse along their walk, scaled by its mass. HEAVY things (the gold cart)
## don't move for walking into them.
##
## Lives under heist.gd ("Shoves"), group "shoves". Limp bodies keep their own
## shove (LimpBodies), which this mirrors.
##
## Also the --dev-loose=N dev flag (throw N loose bags about once the heist
## runs) and, with --log, a `[loose] NAME at (x, y, z)` line per moved item on
## every peer once a second: the two-machine check (session check D3).

## Host: any loose thing's throw hit someone (Carryable.struck, relayed here so
## one connection hears every item): the hook for knock-downs (#416).
signal item_struck(item: Node3D, who: Node3D, speed: float, mass: float, by: int, from: Vector3)

## Heavier than this (kg): walking into it doesn't move it.
const HEAVY := 30.0
## Up to this mass (kg) a shove sets it moving at SHOVE × the walking pace.
const LIGHT := 6.0
## A shove sets a light thing moving this many times as fast as the player walks.
const SHOVE := 1.6
## A player's capsule radius, for overlapping things.
const PLAYER_R := 0.4
## Slower than this (m/s) a player doesn't shove anything.
const SHOVE_MIN := 0.5
## Faster than this (m/s) it's a teleport, not a walk.
const SHOVE_MAX := 15.0
## This much overlap (m) is a full shove; less is a nudge.
const FULL_OVERLAP := 0.1
## A shove never sets anything moving faster than this (m/s).
const MAX_SPEED := 6.0

var heist: Node

var _last_player_pos := {}  # player -> [position, seconds since it changed] (host)
var _log_t := 0.0
var _dev_done := false


func _ready() -> void:
	add_to_group("shoves")


## Pure: the impulse (N·s) a player walking at `player_vel` gives something of
## `mass` kg their capsule overlaps by `overlap` m. ZERO if heavy, still or a teleport.
static func shove_impulse(player_vel: Vector3, overlap: float, mass: float) -> Vector3:
	var flat := Vector3(player_vel.x, 0, player_vel.z)
	var speed := flat.length()
	if speed < SHOVE_MIN or speed > SHOVE_MAX or mass >= HEAVY or overlap <= 0.0 or not flat.is_finite():
		return Vector3.ZERO
	var k := clampf((HEAVY - mass) / (HEAVY - LIGHT), 0.25, 1.0)  # heavier moves slower
	var depth := clampf(overlap / FULL_OVERLAP, 0.6, 1.0)
	return flat * SHOVE * k * depth * mass


func _process(delta: float) -> void:
	if heist == null:
		return
	if multiplayer.is_server():
		_shoves(delta)
		if Network.dev_loose > 0 and not _dev_done and heist.has_method("is_active") and heist.is_active():
			_dev_done = true
			_dev_throw.call_deferred()
	if Network.dev_log_positions:
		_log(delta)


## Host: every player's real speed this frame (remote players move at render
## rate, not per physics tick), then a shove for whatever they walk into.
func _shoves(delta: float) -> void:
	if not heist.has_method("get_players") or not heist.has_method("get_items") or delta <= 0.0:
		return
	var items: Array = []
	for it in heist.get_items():
		if is_instance_valid(it) and it.has_method("shoveable") and it.shoveable():
			items.append(it)
	if items.is_empty():
		_last_player_pos.clear()
		return
	for p: Node3D in heist.get_players():
		var last: Array = _last_player_pos.get(p, [p.global_position, 0.0])
		var moved: Vector3 = p.global_position - (last[0] as Vector3)
		var dt: float = float(last[1]) + delta
		if moved.length_squared() < 0.000001 and dt < 0.25:
			_last_player_pos[p] = [last[0], dt]  # no new position yet: keep timing
			continue
		_last_player_pos[p] = [p.global_position, 0.0]
		shove_from(p, moved / dt, items)


## Host: a player at `player` moving at `velocity` shoves the loose things in
## `items` (default: every shoveable item) their capsule overlaps.
func shove_from(player: Node3D, velocity: Vector3, items: Array = []) -> void:
	if player == null:
		return
	if items.is_empty() and heist != null and heist.has_method("get_items"):
		for it in heist.get_items():
			if is_instance_valid(it) and it.has_method("shoveable") and it.shoveable():
				items.append(it)
	var flat_v := Vector3(velocity.x, 0, velocity.z)
	var speed := flat_v.length()
	if speed < SHOVE_MIN or speed > SHOVE_MAX:
		return
	var dir := flat_v / speed
	var at: Vector3 = player.global_position
	var id := str(player.name).to_int()
	for it in items:
		var b: ItemBody = it.body
		var dy := b.global_position.y - at.y
		if dy < -0.4 or dy > 1.2:
			continue  # a floor apart, or on a shelf above their head
		var gap := Vector2(b.global_position.x - at.x, b.global_position.z - at.z)
		var overlap := PLAYER_R + b.flat_radius - gap.length()
		if overlap <= 0.0:
			continue
		if gap.length() > 0.01 and Vector2(dir.x, dir.z).dot(gap.normalized()) <= 0.0:
			continue  # walking away from it
		var imp := shove_impulse(velocity, overlap, b.mass)
		if imp == Vector3.ZERO:
			continue
		var target := minf(imp.length() / b.mass, MAX_SPEED)  # a jittery speed estimate never flings it
		var now := b.linear_velocity.dot(dir)
		if now < target:
			b.push(dir * (target - now) * b.mass)
			it.last_touch = id


## --dev-loose=N (host): N vault-ish bags thrown about the spot where the first
## player stands, in a fixed spread, so every peer can log where they land.
func _dev_throw() -> void:
	await get_tree().create_timer(1.0).timeout
	if heist == null or not multiplayer.is_server():
		return
	var players: Array = heist.get_players()
	var origin: Vector3 = (players[0] as Node3D).global_position if not players.is_empty() else Vector3.ZERO
	var n := 0
	for b in heist.get_bags():
		if n >= Network.dev_loose:
			break
		if not b.physical() or b.carried_by != 0 or b.get("secured") == true:
			continue
		var a := TAU * float(n) / float(maxi(1, Network.dev_loose))
		var dir := Vector3(cos(a), 0, sin(a))
		b.set("locked", false)
		b.launch(origin + Vector3(0, 1.6, 0) + dir * 0.6, dir * 6.0 + Vector3.UP * 2.5, 0)
		n += 1
	print("[loose] dev: threw %d" % n)


## --log: every peer prints where each moved loose thing lies, once a second.
func _log(delta: float) -> void:
	_log_t += delta
	if _log_t < 1.0 or not heist.has_method("get_items"):
		return
	_log_t = 0.0
	for it in heist.get_items():
		if not is_instance_valid(it) or not it.has_method("physical") or not it.physical():
			continue
		var p: Vector3 = it.global_position
		if p.distance_to(it.home) < 0.05 or it.carried_by != 0:
			continue
		print("[loose] %s at (%.2f, %.2f, %.2f)%s" % [it.name, p.x, p.y, p.z, " flying" if it.flying else ""])
