class_name FounderStatue
extends "res://scripts/gameplay/loot_bag.gd"
## "One More Thing": the Founder's Statue, a ridiculous 3 m wide gold statue on
## a plinth by the bank's front door. Nobody needs it (it never counts towards
## the score line), it's worth three bags, and it's right on the way out.
##
## Carrying it is the encounter:
## - It's held across the chest and fills most of the carrier's view, so the
##   carrier needs a friend to call directions.
## - It's wider than the door. While carried, the carrier's own body gets an
##   extra collision box for it, on the carrier's own machine (each player owns
##   their movement), so the door frame really stops it and everyone agrees,
##   because the carrier's transform is what syncs. Turning is checked the same
##   way (gate_turn), so the box never ends up inside a wall: whatever way you
##   came, you can back out.
## - Hit something at speed and it CLANGs and wobbles (guards hear it). Stand
##   still to steady it, or a teammate grabs it (E) to steady it at once. Hit
##   something again while it wobbles and it slips: a crash, a dent, a lower
##   value. G always puts it down.
##
## Host-authoritative: the carrier's machine only *reports* bumps
## (report_bump); the host checks who's asking, rate-limits, and decides clang
## or crash. The host also checks the fit itself (a carrier whose statue sits
## inside a wall for a moment loses their grip), so a client without the
## collider gains nothing.

const NODE_NAME := "FounderStatue"
## The plinth (unmirrored floor point) and its size: against the hall's south
## wall, just west of the front door, and clear of the way in that runs along
## that wall to the vent (z -1.5, a capsule wide).
const PLINTH_AT := Vector3(-3.4, 0.0, -0.47)
const PLINTH_SIZE := Vector3(1.4, 0.8, 0.6)

const BASE_VALUE := 7500
const DENT_COST := 1500
const MIN_VALUE := 3000
const GRAB_TIME := 1.0

## Tip to tip. The bank's front door is 2.1 m between the jambs.
const WIDTH := 3.0
const COLLIDER_NAME := "StatueCollider"
## The carried statue's collision box, in the carrier's body space (forward is
## -z): the arms' height, so it clears desks and counters but not door frames.
const COLLIDER_SIZE := Vector3(WIDTH, 0.5, 0.36)
const COLLIDER_AT := Vector3(0.0, 1.45, -0.55)
## Where the statue's origin sits on its carrier (the arms end up at chest height).
const HOLD_AT := Vector3(0.0, 0.68, -0.55)
## Slower than any other loot (player.gd CARRY_SPEED is 3.4).
const SPEED := 2.4

## A bump: the statue meets the world at this speed (m/s) or more. Walking
## into a wall at full statue speed is one; leaning on a wall isn't.
const BUMP_SPEED := 1.3
## A swing: an arm's tip meets the world at this speed (m/s): about 115°/s.
const TURN_BUMP_SPEED := 3.0
## Host: at most one bump counts per this many seconds.
const BUMP_GAP := 0.4
## The wobble lasts this long on the move, and this long standing still.
const WOBBLE_TIME := 2.0
const STEADY_TIME := 0.6
const STILL_SPEED := 0.7
## How far guards hear a clang and a crash (the office door is 15 m).
const CLANG_NOISE := 9.0
const CRASH_NOISE := 18.0
const STEADY_RANGE := 3.5

## Turning is checked in steps of this (radians), so a flick can't skip a column.
const TURN_STEP := 0.08
## Swinging the statue against a wall pushes the carrier back at most this far a turn.
const PUSH_BACK := 0.3
## The overlap probes are this much smaller than the box (touching isn't overlapping).
const PROBE_MARGIN := 0.03
## Host: the statue's box (shrunk by GHOST_MARGIN) inside the world for this
## long means the carrier's machine isn't honouring the fit: it slips.
const GHOST_MARGIN := 0.2
const GHOST_TIME := 0.6
## No room to hold it where it was grabbed: step back up to this far, or put it down.
const ROOM_REACH := 1.5
const ROOM_TIMEOUT := 0.5

const C_GOLD := Color(0.96, 0.74, 0.2)
const FALL_ROLL := 0.42

## Never part of the score line or the "biggest bag" (heist.gd).
var bonus := true
var unthrowable := true

# Synced
## Crashes so far: each takes DENT_COST off, down to MIN_VALUE.
var dents := 0:
	set(v):
		dents = v
		value = value_for(v)
		_refresh_look()
## Clanged and not steady yet: the next bump is a crash.
var wobbling := false
## Which way it faces where it lies (the carrier's yaw when it was let go).
var lie_yaw := 0.0

## Host: 1 at the clang, running down to 0 (steady).
var wobble := 0.0
var _since_bump := 100.0
var _speed := 0.0
var _last_flat := Vector2.ZERO
var _was_carried := 0
var _held_pos := Vector3.ZERO
var _held_yaw := 0.0
var _ghost := 0.0
## Host: was it ever picked up this heist? (The results line.)
var touched := false
## Host: who just got it into the van (0: nobody, or already announced).
var _secured_by := 0

# The carrier's own machine
var _collider: CollisionShape3D
var _probe: BoxShape3D
var _prev_vel := Vector3.ZERO
var _turn_acc := 0.0
var _turn_rate := 0.0
var _turn_hit := false
var _local_gap := 0.0
var _room_time := 0.0
var _asked_drop := false

# Every peer: the look
var _visual: Node3D
var _hat: Node3D
var _coin: Node3D
var _arm_r: Node3D
var _tag: Label3D
var _sway := 0.0
var _sway_t := 0.0
var _fall := 0.0
var _drop_h := 0.0


## Adds the plinth and the statue to `level` (the bank). The statue goes last in
## level.bags, so the bank's own loot keeps its order.
static func add_to(level: Level) -> FounderStatue:
	var plinth := level._box(level._nav, "StatuePlinth", PLINTH_AT + Vector3(0, PLINTH_SIZE.y / 2.0, 0), PLINTH_SIZE, Color(0.78, 0.76, 0.7))
	var plaque := Label3D.new()
	plaque.name = "Plaque"
	plaque.text = I18n.t("THE FOUNDER")
	plaque.font_size = 40
	plaque.outline_size = 6
	plaque.modulate = Color(0.25, 0.2, 0.1)
	plaque.position = Vector3(0, 0.05, -PLINTH_SIZE.z / 2.0 - 0.01)
	plaque.rotation.y = PI  # facing the hall
	plinth.add_child(plaque)
	var statue := FounderStatue.new()
	statue.name = NODE_NAME
	statue.heist = level.heist
	statue.kind = "statue"
	statue.value = BASE_VALUE
	statue.position = level._m(PLINTH_AT + Vector3(0, PLINTH_SIZE.y + REST_HEIGHT, 0))
	level.add_child(statue)
	level.bags.append(statue)
	return statue


## The statue of `heist`'s level, or null (only the bank has one).
static func of(heist: Node) -> FounderStatue:
	var level = heist.get("level") if heist != null else null
	return level.get_node_or_null(NODE_NAME) as FounderStatue if level != null and is_instance_valid(level) else null


## Pure: what it's worth after `dent_count` crashes.
static func value_for(dent_count: int) -> int:
	return maxi(MIN_VALUE, BASE_VALUE - DENT_COST * maxi(dent_count, 0))


## Pure: what a bump at floor point `pos` most likely hit, for the caption:
## "door" (the front door's frame), "column" (the portico) or "".
static func what_at(pos: Vector3) -> String:
	if absf(pos.y) < 1.5 and absf(pos.x) < 2.6 and absf(pos.z) < 1.5:
		return "door"
	if absf(pos.y) < 1.5 and absf(pos.x) < 5.0 and pos.z >= 1.5 and pos.z < 3.3:
		return "column"
	return ""


## Pure: the caption for a clang by `who`.
static func clang_text(who: String, what: String) -> String:
	match what:
		"door":
			return I18n.t("%s clipped the door frame with the statue") % who
		"column":
			return I18n.t("%s clipped a column with the statue") % who
	return I18n.t("%s banged the statue into something") % who


func _ready() -> void:
	super._ready()
	add_to_group("interaction_providers")
	add_to_group("founder_statue")
	# The interact ray finds the whole figure, not a 0.4 m ball in its middle.
	for c in get_children():
		if c is CollisionShape3D:
			var box := BoxShape3D.new()
			box.size = Vector3(WIDTH, 1.6, 0.5)
			(c as CollisionShape3D).shape = box
			(c as CollisionShape3D).position.y = 0.55
	_probe = BoxShape3D.new()
	_probe.size = COLLIDER_SIZE - Vector3.ONE * PROBE_MARGIN * 2.0
	if heist != null and heist.has_signal("heist_event"):
		heist.heist_event.connect(_on_heist_event)


func _exit_tree() -> void:
	_drop_collider()  # a level swap mid-carry: nobody keeps a 3 m box on their chest


func reset() -> void:
	super.reset()
	dents = 0
	wobbling = false
	wobble = 0.0
	lie_yaw = 0.0
	touched = false
	_secured_by = 0
	_was_carried = 0
	_since_bump = 100.0
	_ghost = 0.0
	_sway = 0.0
	_fall = 0.0
	_drop_h = 0.0


## No duffel thud: the statue clangs, wobbles and crashes with its own brass sounds (#444).
func impact_kind() -> String:
	return ""


func extra_sync() -> Array[String]:
	return [".:secured", ".:locked", ".:dents", ".:wobbling", ".:lie_yaw"]


func model_id() -> String:
	return ""  # nothing in the corner of the view: the statue itself fills it


func pickup_time() -> float:
	return GRAB_TIME


## The statue stays a two-person carry with its own rules, not a rigid body (#413).
func physical() -> bool:
	return false


func pickup_prompt() -> String:
	return tr("Heave up the Founder's Statue ($%s)") % heist.money(value)


func describe() -> String:
	return tr("statue ($%s)") % heist.money(value)


## How fast its carrier walks (heist.carry_speed).
func carry_speed(_normal: float) -> float:
	return SPEED


## The results line (packed), or "" if nobody touched it.
func result_line() -> String:
	if secured:
		if dents == 0:
			return I18n.pack("The Founder's Statue: $%s, not a scratch on it", [heist.money(value)])
		if dents == 1:
			return I18n.pack("The Founder's Statue: $%s, dented once", [heist.money(value)])
		return I18n.pack("The Founder's Statue: $%s, dented %s times", [heist.money(value), dents])
	if dents == 1:
		return I18n.pack("The Founder's Statue: left behind, dented once")
	if dents > 1:
		return I18n.pack("The Founder's Statue: left behind, dented %s times", [dents])
	return I18n.pack("The Founder's Statue: left behind") if touched else ""


# --- Interaction provider: a teammate steadies it ---------------------------------

## "player:<carrier>" names the statue while it wobbles, so E on the carrier
## steadies it too (player.gd asks before the providers; Restraints would
## otherwise offer a grab).
static func retarget(heist: Node, target: String, peer: int) -> String:
	if not target.begins_with("player:"):
		return target
	var s := of(heist)
	if s == null or not s.wobbling or s.carried_by == 0 or s.carried_by == peer or target != "player:%d" % s.carried_by:
		return target
	return "item:" + s.name


func get_interaction(target: String, peer: int) -> Dictionary:
	if target != "item:" + name or not _can_steady(peer):
		return {}
	return {"prompt": "Steady the statue", "time": 0.0}


func _can_steady(peer: int) -> bool:
	return wobbling and carried_by != 0 and peer != carried_by and heist != null and heist.is_active() and heist.can_act(peer)


@rpc("any_peer", "call_local", "reliable")
func request_interact(target: String) -> void:
	if not multiplayer.is_server() or target != "item:" + name:
		return
	steady(heist._sender())


## Host: `peer` (a teammate, near the carrier) grabs the wobbling statue.
func steady(peer: int) -> bool:
	if not _can_steady(peer) or not heist.move_ok(peer):
		return false
	var p: Node3D = heist.get_player(peer)
	var c: Node3D = heist.get_player(carried_by)
	if p == null or c == null or heist._flat_dist(p.global_position, c.global_position) > STEADY_RANGE + 1.0:
		return false
	wobbling = false
	wobble = 0.0
	print("[statue] steadied by %d (carried by %d)" % [peer, carried_by])
	heist.heist_event.emit("statue_steadied", {"by": peer, "carrier": carried_by})
	_fx.rpc("steady", peer, "", value)
	return true


# --- Host: bumps --------------------------------------------------------------------

## The carrier's machine -> host: the statue just hit the world at `impact` m/s.
@rpc("any_peer", "call_local", "reliable")
func report_bump(impact: float) -> void:
	if multiplayer.is_server():
		bump(heist._sender(), impact)


## Host: a bump reported by `sender`. Only the carrier's count, only real hits,
## and only one per BUMP_GAP. Returns "clang", "crash" or "" (refused).
func bump(sender: int, impact: float) -> String:
	if heist == null or not heist.is_active() or carried_by == 0 or sender != carried_by:
		return ""
	if is_nan(impact) or impact < BUMP_SPEED or _since_bump < BUMP_GAP:
		return ""
	_since_bump = 0.0
	if wobbling:
		_crash(sender)
		return "crash"
	wobbling = true
	wobble = 1.0
	var p: Node3D = heist.get_player(sender)
	var what := what_at(p.global_position) if p != null and heist.get("level_id") == "bank" else ""
	var at := _held_at(p) if p != null else global_position
	print("[statue] CLANG by %d (%s) at %s" % [sender, what if what != "" else "something", _fmt(at)])
	heist.make_noise(at, CLANG_NOISE)
	heist.heist_event.emit("statue_clang", {"by": sender, "what": what})
	_fx.rpc("clang", sender, what, value)
	return "clang"


func _crash(by: int) -> void:
	dents += 1
	wobbling = false
	wobble = 0.0
	var p: Node3D = heist.get_player(by)
	var at: Vector3 = p.global_position if p != null else global_position
	heist._drop_item(self, at)
	_let_go()
	_was_carried = 0
	print("[statue] CRASH by %d: dents=%d value=$%d at %s" % [by, dents, value, _fmt(global_position)])
	heist.make_noise(global_position, CRASH_NOISE)
	heist.heist_event.emit("statue_crashed", {"by": by, "value": value, "dents": dents})
	_fx.rpc("crash", by, "", value)


## Where the statue's origin is when `p` holds it.
static func _held_at(p: Node3D) -> Vector3:
	return p.global_position + Basis(Vector3.UP, p.global_rotation.y) * HOLD_AT


## Host: it left someone's hands (dropped, crashed, caught, tied, left the
## game). It stays where it was held, facing the way it was held: that box was
## clear of the walls, so it never ends up inside one.
func _let_go() -> void:
	wobbling = false
	wobble = 0.0
	_ghost = 0.0
	if secured:
		return
	var centre := _held_pos + Basis(Vector3.UP, _held_yaw) * Vector3(0, 0, HOLD_AT.z)
	var d := global_position - centre
	if Vector2(d.x, d.z).length() <= 2.0 and absf(global_position.y - REST_HEIGHT - _held_pos.y) < 1.5:
		# (A drop far from where it was held is the move guard's: leave it there.)
		global_position = heist._floor_below(Vector3(centre.x, _held_pos.y, centre.z)) + Vector3(0, REST_HEIGHT, 0)
		lie_yaw = _held_yaw


func _on_heist_event(kind: String, data: Dictionary) -> void:
	if kind != "bag_secured" or data.get("bag", "") != str(name) or not multiplayer.is_server():
		return
	# Not stacked on the roof like a bag: jammed in the van's back doors, half out.
	global_position = Vector3(0.0, 0.95, 7.35)
	lie_yaw = PI / 2.0
	wobbling = false
	_was_carried = 0
	_secured_by = int(data.get("by", 0))  # announced on the next host_step, after "bag_secured" has gone round


## Host, every physics frame (tests call it with their own delta).
func host_step(delta: float) -> void:
	_since_bump += delta
	if _secured_by != 0:
		print("[statue] secured by %d: $%d, dents=%d" % [_secured_by, value, dents])
		heist.heist_event.emit("statue_secured", {"by": _secured_by, "value": value, "dents": dents})
		_fx.rpc("secured", _secured_by, "", value)
		_secured_by = 0
	if carried_by == 0 or heist == null:
		if _was_carried != 0:
			_let_go()
		_was_carried = 0
		return
	touched = true
	var p: Node3D = heist.get_player(carried_by)
	if p != null:
		var flat := Vector2(p.global_position.x, p.global_position.z)
		if _was_carried == carried_by and delta > 0.0:
			_speed = lerpf(_speed, flat.distance_to(_last_flat) / delta, 0.3)
		else:
			_speed = 0.0
			_ghost = 0.0
		_last_flat = flat
		if heist.move_ok(carried_by):
			_held_pos = p.global_position
			_held_yaw = p.global_rotation.y
		_ghost_check(p, delta)
	_was_carried = carried_by
	if wobbling and carried_by != 0:
		wobble -= delta / (STEADY_TIME if _speed < STILL_SPEED else WOBBLE_TIME)
		if wobble <= 0.0:
			wobbling = false
			wobble = 0.0
			print("[statue] steady again (carried by %d)" % carried_by)
			_fx.rpc("settle", carried_by, "", value)


## Host: the fit, checked here too. The carrier's machine keeps the box out of
## the walls; if it's well inside one for GHOST_TIME anyway, it slips.
func _ghost_check(p: Node3D, delta: float) -> void:
	if not is_inside_tree() or not p.is_inside_tree():
		return
	var shape := BoxShape3D.new()
	shape.size = COLLIDER_SIZE - Vector3(GHOST_MARGIN * 2.0, 0.2, GHOST_MARGIN)
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = shape
	q.collision_mask = 1
	q.transform = _yaw_xf(p) * Transform3D(Basis.IDENTITY, COLLIDER_AT)
	_ghost = _ghost + delta if not get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty() else 0.0
	if _ghost >= GHOST_TIME:
		print("[statue] it doesn't fit there: %d loses their grip" % carried_by)
		_crash(carried_by)


## A body's transform with only its yaw (a player never pitches or rolls).
static func _yaw_xf(p: Node3D) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, p.global_rotation.y), p.global_position)


func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	_owner_step(delta)
	if multiplayer.is_server():
		host_step(delta)


# --- The carrier's own machine: the collider, the turn gate, bumps ----------------

## The body we move ourselves and that carries the statue, or null.
func _local_carrier() -> CharacterBody3D:
	if carried_by == 0 or heist == null:
		return null
	var p = heist.get_player(carried_by)
	return p as CharacterBody3D if p is CharacterBody3D and p.is_multiplayer_authority() else null


func _drop_collider() -> void:
	if _collider != null and is_instance_valid(_collider):
		_collider.free()
	_collider = null


func _add_collider(p: CharacterBody3D) -> void:
	var shape := BoxShape3D.new()
	shape.size = COLLIDER_SIZE
	_collider = CollisionShape3D.new()
	_collider.name = COLLIDER_NAME
	_collider.shape = shape
	_collider.position = COLLIDER_AT
	_collider.disabled = true  # until there's room for it (_make_room)
	_collider.set_meta("statue", self)
	p.add_child(_collider)
	_prev_vel = Vector3.ZERO
	_turn_acc = 0.0
	_turn_rate = 0.0
	_turn_hit = false
	_room_time = 0.0
	_asked_drop = false


func _owner_step(delta: float) -> void:
	var p := _local_carrier()
	if p == null:
		_drop_collider()
		return
	if _collider == null or not is_instance_valid(_collider) or _collider.get_parent() != p:
		_drop_collider()
		_add_collider(p)
	if _collider.disabled:
		# Just picked up: make sure the box starts clear of the walls.
		if _make_room(p):
			_collider.disabled = false
		else:
			_room_time += delta
			if _room_time >= ROOM_TIMEOUT and not _asked_drop:
				_asked_drop = true
				heist.request_drop.rpc_id(1)  # no room to hold it here: put it down
		return
	_local_gap = maxf(0.0, _local_gap - delta)
	var impact := 0.0
	for i in p.get_slide_collision_count():
		var c := p.get_slide_collision(i)
		for k in c.get_collision_count():
			var other := c.get_collider(k)
			if c.get_local_shape(k) != _collider or not (other is CollisionObject3D) or (other as CollisionObject3D).collision_layer & 1 == 0:
				continue
			var n := c.get_normal(k)
			impact = maxf(impact, -(_prev_vel.x * n.x + _prev_vel.z * n.z))
	_prev_vel = p.velocity
	_turn_rate = lerpf(_turn_rate, _turn_acc / maxf(delta, 0.001), 0.35)
	_turn_acc = 0.0
	if _turn_hit:
		_turn_hit = false
		impact = maxf(impact, BUMP_SPEED * _turn_rate * WIDTH * 0.5 / TURN_BUMP_SPEED)
	if impact >= BUMP_SPEED and _local_gap <= 0.0:
		_local_gap = BUMP_GAP
		report_bump.rpc_id(1, impact)


## Is the statue's box inside the world with `p` at `body` (a yaw-only transform)?
func _overlaps(p: CharacterBody3D, body: Transform3D) -> bool:
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = _probe
	q.collision_mask = 1
	q.exclude = [p.get_rid()]
	q.transform = body * Transform3D(Basis.IDENTITY, COLLIDER_AT)
	return not p.get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty()


## Clear room for the box around `p`: nothing to do, or a short step (back
## first) to where it fits. False if there's no such place within ROOM_REACH.
func _make_room(p: CharacterBody3D) -> bool:
	var here := _yaw_xf(p)
	if not _overlaps(p, here):
		return true
	var dirs: Array[Vector3] = [Vector3.BACK, Vector3.LEFT, Vector3.RIGHT, Vector3(-1, 0, 1).normalized(),
		Vector3(1, 0, 1).normalized(), Vector3.FORWARD, Vector3(-1, 0, -1).normalized(), Vector3(1, 0, -1).normalized()]
	var steps := int(ROOM_REACH / 0.1)
	for i in range(1, steps + 1):
		for d in dirs:
			var off: Vector3 = here.basis * d * (0.1 * i)
			if p.test_move(p.global_transform, off):
				continue  # our own capsule doesn't fit along that step
			if not _overlaps(p, here.translated(off)):
				p.global_position += off
				return true
	return false


## The turn `p` may make out of `dyaw` (radians) this look event: all of it
## with no statue; with one, as far as its box stays out of the walls. A swing
## against a wall pushes the carrier back a little instead of stopping dead.
static func gate_turn(p: CharacterBody3D, dyaw: float) -> float:
	var col := p.get_node_or_null(COLLIDER_NAME) as CollisionShape3D
	if col == null or col.disabled or dyaw == 0.0:
		return dyaw
	var statue: FounderStatue = col.get_meta("statue")
	return statue._gate(p, dyaw) if is_instance_valid(statue) else dyaw


func _gate(p: CharacterBody3D, dyaw: float) -> float:
	_turn_acc += absf(dyaw)
	if _overlaps(p, _yaw_xf(p)):
		return dyaw  # already inside something (a door swung shut on it): never lock the view
	var steps := maxi(1, ceili(absf(dyaw) / TURN_STEP))
	var step := dyaw / steps
	var done := 0.0
	var pushed := 0.0
	for i in steps:
		var next := _yaw_xf(p).rotated_local(Vector3.UP, done + step)
		if _overlaps(p, next):
			_turn_hit = true
			# Push back off whatever the arm met, if that frees the turn.
			var freed := false
			var back: Vector3 = next.basis * Vector3.BACK
			for k in range(1, 6):
				var off := back * (0.06 * k)
				if pushed + off.length() > PUSH_BACK:
					break
				if not p.test_move(p.global_transform, off) and not _overlaps(p, next.translated(off)):
					p.global_position += off
					pushed += off.length()
					freed = true
					break
			if not freed:
				break
		done += step
	return done


# --- Every peer: what it looks like --------------------------------------------------

@rpc("authority", "call_local", "reliable")
func _fx(kind: String, by: int, what: String, val: int) -> void:
	var who := Network.display_name(by)
	var mine := by == multiplayer.get_unique_id()
	var line := ""
	match kind:
		"clang":
			_sway = 1.0
			line = clang_text(who, what)
			if mine:
				_say(I18n.t("Stand still to steady it, or get a hand"))
		"steady":
			_sway = minf(_sway, 0.25)
			line = I18n.t("%s steadied the statue") % who
		"settle":
			_sway = minf(_sway, 0.25)
		"crash":
			_sway = 1.0
			_fall = 0.0
			_drop_h = HOLD_AT.y
			line = I18n.t("%s dropped the Founder's Statue! Now worth $%s") % [who, heist.money(val)]
		"secured":
			_sway = 0.6
			line = I18n.t("%s got the Founder's Statue to the van! +$%s") % [who, heist.money(val)]
	if Network.dev_log_positions or Network.dev_statue_run:
		print("[statue] fx %s by=%d value=$%d dents=%d at %s" % [kind, by, val, dents, _fmt(global_position)])
	if line != "":
		_say(line)


func _say(line: String) -> void:
	if is_inside_tree():
		get_tree().call_group("captions", "add_line", line)


static func _fmt(v: Vector3) -> String:
	return "(%.2f, %.2f, %.2f)" % [v.x, v.y, v.z]


func _at_home() -> bool:
	return position.distance_to(home) < 0.05


func _process(delta: float) -> void:
	var carrier: Node3D = heist.get_player(carried_by) if carried_by != 0 and heist != null else null
	var me := multiplayer.get_unique_id() if is_inside_tree() else 0
	if carrier != null:
		global_position = _held_at(carrier)
		rotation = Vector3(0, carrier.global_rotation.y, 0)
	else:
		rotation = Vector3(0, lie_yaw, 0)
	# Our own statue doesn't stop our interact ray (the van, a teammate).
	collision_layer = 0 if carried_by == me and carried_by != 0 else 4
	if _visual == null:
		return
	# The sway: big while it wobbles, a tremble that dies away once it's steady.
	_sway_t += delta
	var want := 1.0 if wobbling else 0.0
	_sway = move_toward(_sway, want, delta * (1.2 if wobbling else 3.0)) if _sway > want else maxf(_sway, want * 0.7)
	var lying := carrier == null and not secured and not _at_home()
	_fall = move_toward(_fall, 1.0 if lying else 0.0, delta * 5.0)
	_drop_h = move_toward(_drop_h, 0.0, delta * 4.0)
	var roll := sin(_sway_t * 13.0) * 0.17 * _sway + FALL_ROLL * _fall
	var pitch := sin(_sway_t * 9.0 + 1.0) * 0.06 * _sway
	if secured:
		roll = -0.35 + sin(_sway_t * 13.0) * 0.1 * _sway
	_visual.rotation = Vector3(pitch, 0, roll)
	# Leaning on one arm where it fell: lifted so the low arm rests on the floor.
	_visual.position = Vector3(0, -REST_HEIGHT + 0.28 * _fall + _drop_h * (1.0 - _fall * 0.5), 0)
	if _tag != null:
		_tag.visible = not secured and not (carried_by == me and carried_by != 0)


func _refresh_look() -> void:
	if _tag != null and heist != null:
		_tag.text = "$" + heist.money(value)  # i18n-ignore (a number)
		_tag.modulate = Color(1, 0.85, 0.2) if dents == 0 else Color(1, 0.6, 0.3)
	var d := mini(dents, 3)
	if _hat != null:
		_hat.scale.y = maxf(0.4, 1.0 - 0.22 * d)
		_hat.rotation.z = 0.22 * d
	if _coin != null:
		_coin.rotation.y = 0.4 * d
	if _arm_r != null:
		_arm_r.rotation.z = -0.14 * d


## The Founder, from primitives (the real model is in docs/ASSET_MANIFEST.md): a
## portly gentleman in a top hat and a cape, a giant coin held high in one
## hand, a money sack swinging from the other. Front is -z; the origin is
## REST_HEIGHT above the base's underside, like every carryable.
func _build_visual() -> void:
	_visual = Node3D.new()
	_visual.name = "Visual"
	_visual.position.y = -REST_HEIGHT
	add_child(_visual)
	var gold := StandardMaterial3D.new()
	gold.albedo_color = C_GOLD
	gold.metallic = 0.35
	gold.roughness = 0.3
	gold.emission_enabled = true  # it gleams even in the hall's shade
	gold.emission = C_GOLD
	gold.emission_energy_multiplier = 0.25
	var dark := StandardMaterial3D.new()
	dark.albedo_color = C_GOLD.darkened(0.3)
	dark.metallic = 0.35
	dark.roughness = 0.45
	dark.emission_enabled = true
	dark.emission = C_GOLD.darkened(0.3)
	dark.emission_energy_multiplier = 0.15
	_part(_box_mesh(Vector3(0.9, 0.12, 0.42)), Vector3(0, 0.06, 0), dark)  # the base
	for x in [-0.13, 0.13]:
		_part(_cyl(0.075, 0.075, 0.46), Vector3(x, 0.35, 0), gold)  # legs
	_part(_cyl(0.2, 0.31, 0.56), Vector3(0, 0.85, 0), gold)  # the coat
	var belly := _part(_ball(0.27), Vector3(0, 0.82, -0.1), gold)
	belly.scale = Vector3(1.0, 1.0, 0.8)
	_part(_box_mesh(Vector3(0.62, 0.8, 0.07)), Vector3(0, 0.88, 0.1), dark)  # the cape, behind him: the carrier's view
	_part(_ball(0.15), Vector3(0, 1.3, 0), gold)  # the head
	_part(_box_mesh(Vector3(0.3, 0.05, 0.06)), Vector3(0, 1.27, -0.15), dark)  # the moustache
	_hat = Node3D.new()
	_hat.position = Vector3(0, 1.42, 0)
	_visual.add_child(_hat)
	_part(_cyl(0.25, 0.25, 0.03), Vector3(0, 0.015, 0), dark, _hat)
	_part(_cyl(0.15, 0.16, 0.3), Vector3(0, 0.18, 0), gold, _hat)
	# His right arm (our left, -x): out and up, a giant coin in the hand.
	_part(_box_mesh(Vector3(0.95, 0.13, 0.13)), Vector3(-0.66, 1.02, 0), gold)
	_coin = Node3D.new()
	_coin.position = Vector3(-1.08, 1.22, 0)
	_visual.add_child(_coin)
	var coin := _part(_cyl(0.42, 0.42, 0.07), Vector3.ZERO, gold, _coin)
	coin.rotation.x = PI / 2.0
	var mark := Label3D.new()
	mark.text = "$"  # i18n-ignore (a symbol)
	mark.font_size = 220
	mark.modulate = C_GOLD.darkened(0.45)
	mark.position = Vector3(0, 0, -0.04)
	mark.rotation.y = PI
	_coin.add_child(mark)
	# His left arm: straight out, a money sack swinging from the fist.
	_arm_r = Node3D.new()
	_arm_r.position = Vector3(0.2, 1.02, 0)
	_visual.add_child(_arm_r)
	_part(_box_mesh(Vector3(1.05, 0.13, 0.13)), Vector3(0.52, 0, 0), gold, _arm_r)
	_part(_ball(0.21), Vector3(1.09, -0.22, 0), dark, _arm_r)
	_part(_cyl(0.05, 0.09, 0.12), Vector3(1.09, -0.02, 0), dark, _arm_r)

	_tag = Label3D.new()
	_tag.name = "Tag"
	_tag.font_size = 96
	_tag.outline_size = 16
	_tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_tag.position.y = 2.0
	_tag_top = 2.0
	add_child(_tag)
	_refresh_look()


func _part(mesh: PrimitiveMesh, at: Vector3, mat: Material, parent: Node3D = null) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mesh.material = mat
	mi.mesh = mesh
	mi.position = at
	(parent if parent != null else _visual).add_child(mi)
	return mi


static func _box_mesh(size: Vector3) -> BoxMesh:
	var m := BoxMesh.new()
	m.size = size
	return m


static func _cyl(top: float, bottom: float, height: float) -> CylinderMesh:
	var m := CylinderMesh.new()
	m.top_radius = top
	m.bottom_radius = bottom
	m.height = height
	m.radial_segments = 16
	return m


static func _ball(radius: float) -> SphereMesh:
	var m := SphereMesh.new()
	m.radius = radius
	m.height = radius * 2.0
	m.radial_segments = 16
	m.rings = 8
	return m
