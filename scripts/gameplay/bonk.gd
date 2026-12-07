class_name Bonk
extends Node
## Bonk and tumble (#335): anything thrown (Q) hits the first person it
## reaches. The one hit check for thrown things (guard_catch's cuffing-guard
## bonk goes through it too):
## - a guard staggers: shoved back a step and seeing stars for STAGGER_TIME s
##   (not a takedown; in the quiet he then comes to look where it came from);
##   a guard busy cuffing someone lets go instead (GuardCatch.bonk, the rescue);
## - a civilian falls over for TUMBLE_TIME s, then gets up as they were;
## - a teammate drops whatever they carry, at their feet.
## Your own throw never hits you, and the nabbed player in a guard's arms
## isn't a target (the bag is for the guard). A victim reacts at most once per
## COOLDOWN s (no stun-lock, no drop-the-bag griefing loop); a throw that hits
## someone on cooldown still stops on them. Each throw hits one person, then
## drops. A bonk makes a muffled thud (NOISE_RADIUS) guards come to look at.
##
## Host-authoritative: carryable.gd asks hit() once per flight tick with the
## segment it moved along; the reactions are synced by the guard, civilian
## and heist state they change. Lives under heist.gd ("Bonk").

## A thrown thing passing this close to a person's chest hits them.
const RADIUS := 1.0
## Chest height above a person's origin (their feet).
const CHEST := 1.0
## Seconds before the same person reacts to another bonk.
const COOLDOWN := 2.0
## A double bonk's knock-down (#417): pushed away from the thrower this fast (m/s), and up.
const DOUBLE_PUSH := 2.0
const DOUBLE_LIFT := 0.6
## A bonked guard: dizzy this long, shoved this far back.
const STAGGER_TIME := 1.0
const STAGGER_SHOVE := 0.4
## A bonked civilian lies on the floor this long.
const TUMBLE_TIME := 2.0
## The thud of a bonk: guards this close (no wall between) come to look.
const NOISE_RADIUS := 4.0
## Every peer: someone going down (out cold, or a civilian tumbling) first
## tips sideways this far (radians) and back over FLOP_TIME s, then the pose.
const FLOP_TIME := 0.4
const FLOP_ANGLE := 0.6

var heist: Node

var _last := {}  # host: victim key -> when (s) their last bonk counted
var _chain := {}  # key -> the last bonk that could start a double bonk (#417); a flatten clears it
## Host: the person the last hit() reached (null before any), for Carryable.struck (#413).
var last_victim: Node3D


# --- Pure rules (tested) -----------------------------------------------------------------

## Indices of `chests` within RADIUS of the segment from -> to, the first
## reached first (by how far along the segment they're closest).
static func hits(from: Vector3, to: Vector3, chests: Array) -> Array[int]:
	var found: Array = []
	var d := to - from
	var len2 := d.length_squared()
	for i in chests.size():
		var c: Vector3 = chests[i]
		var t := 0.0 if len2 < 0.000001 else clampf((c - from).dot(d) / len2, 0.0, 1.0)
		if (from + d * t).distance_to(c) <= RADIUS:
			found.append([t, i])
	found.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	var out: Array[int] = []
	for f: Array in found:
		out.append(int(f[1]))
	return out


## May a victim last bonked at `last` (s) react again at `now`?
static func ready_again(last: float, now: float) -> bool:
	return now - last >= COOLDOWN


## The sideways roll (radians) `t` s into a flop; 0 before and after it.
static func flop_roll(t: float) -> float:
	if t < 0.0 or t >= FLOP_TIME:
		return 0.0
	return sin(PI * t / FLOP_TIME) * FLOP_ANGLE


## What was thrown, for the events and the blooper reel: "bag", "tool", "prop", "thing".
static func what_of(item: Object) -> String:
	if item == null:
		return "thing"
	if item is LimpBody:
		return "body"  # a thrown knocked-out body (#410)
	if item.get("prop") != null:
		return "prop"
	if item.get("tool_id") != null:
		return "tool"
	if item.get("kind") != null and item.get("value") != null:
		return "bag"
	return "thing"


# --- Host ------------------------------------------------------------------------------

## Host: `item` flew from `from` to `to` this tick. Bonks the first person on
## the way and returns true (the item stops on them), or false (a clean miss).
## `now` (s) for tests; -1 = the clock.
func hit(item: Node3D, from: Vector3, to: Vector3, now := -1.0) -> bool:
	if heist == null or not multiplayer.is_server() or not heist.is_active() or item == null:
		return false
	var by := int(item.get("thrown_by"))
	if by == 0:
		return false  # not thrown (a bucking drill, a blast): nobody's bonk
	var people := _targets(by)
	var own = item.get("character")  # a thrown body never bonks the one it is (#410)
	if own != null:
		people = people.filter(func(t: Array) -> bool: return t[0] != own)
	var chests: Array = []
	for t: Array in people:
		chests.append((t[0] as Node3D).global_position + Vector3(0, CHEST, 0))
	for i in hits(from, to, chests):
		if not _clear(from, to, chests[i]):
			continue  # a wall between them
		if now < 0.0:
			now = Time.get_ticks_msec() / 1000.0
		last_victim = people[i][0]
		_react(people[i][0], people[i][1], item, by, now)
		return true
	return false


## Everyone a throw by `by` could hit: [node, "guard" | "civilian" | "player"].
func _targets(by: int) -> Array:
	var out: Array = []
	for g in heist.get_guards():
		if is_instance_valid(g) and not g.is_out():
			out.append([g, "guard"])
	for c in heist.get_civilians():
		if is_instance_valid(c) and not c.is_released() and not c.is_out() and not c.is_restrained() and not c.inert:
			out.append([c, "civilian"])
	for p in heist.get_free_players():
		var id: int = p.name.to_int()
		if id != by and not heist.is_nabbed(id):
			out.append([p, "player"])
	return out


## No world (layer 1) between the flight and the chest it passed.
func _clear(from: Vector3, to: Vector3, chest: Vector3) -> bool:
	if not is_inside_tree():
		return true
	var d := to - from
	var t := 0.0 if d.length_squared() < 0.000001 else clampf((chest - from).dot(d) / d.length_squared(), 0.0, 1.0)
	var at := from + d * t
	if at.distance_to(chest) < 0.05:
		return true
	var q := PhysicsRayQueryParameters3D.create(at, chest, 1)
	return heist.get_world_3d().direct_space_state.intersect_ray(q).is_empty()


func _react(who: Node3D, kind: String, item: Node3D, by: int, now: float) -> void:
	var what := what_of(item)
	var thrower: Node3D = heist.get_player(by)
	var origin: Vector3 = thrower.global_position if thrower != null else item.global_position
	if kind == "guard" and who.is_busy():
		# Cuffing someone: the rescue (no cooldown: a rescue never loops).
		var c = heist.get_guard_catch()
		if c != null:
			c.bonk(who, by)
		return
	var key := "%s:%d" % [kind, who.get_instance_id()]
	if not ready_again(float(_last.get(key, -INF)), now):
		print("[bonk] %s hit %s again: shrugged off (cooldown)" % [by, who.name])
		return
	_last[key] = now
	if _double(who, kind, what, by, origin, float(_chain.get(key, -INF)), now):
		_chain.erase(key)  # flattened: the next double needs two fresh bonks (QA, #417)
		return
	_chain[key] = now
	heist.make_noise(who.global_position, NOISE_RADIUS, false)
	match kind:
		"guard":
			who.shake_off(origin, STAGGER_TIME, STAGGER_SHOVE)
			if heist.state == heist.State.CASING:
				who.investigate(origin)  # who threw that?
			print("[bonk] %s staggered by %d's thrown %s" % [who.name, by, what])
			heist.heist_event.emit("guard_staggered", {"by": by, "guard": str(who.name), "what": what})
		"civilian":
			who.tumble(TUMBLE_TIME)
			print("[bonk] %s knocked over by %d's thrown %s" % [who.name, by, what])
			heist.heist_event.emit("civilian_bonked", {"by": by, "civilian": str(who.name), "what": what})
		"player":
			var id: int = who.name.to_int()
			var dropped: bool = heist.carried_item(id) != null
			if dropped:
				heist.drop_item_of(id)
			print("[bonk] %d bonked by %d's thrown %s%s" % [id, by, what, ": dropped it" if dropped else ""])
			heist.heist_event.emit("teammate_bonked", {"by": by, "id": id, "what": what, "dropped": dropped})


## A second bonk within KnockDowns.BONK_WINDOW (#417): knocked flat for
## KnockDowns.SHORT instead of the usual reaction, bounced away from the
## thrower. KnockDownWatch's rules hold (immunity after getting up, nobody tied,
## held or limp falls); refused, the bonk does its usual thing. True if down.
func _double(who: Node3D, kind: String, what: String, by: int, origin: Vector3, before: float, now: float) -> bool:
	var seconds := KnockDowns.from_bonks(before, now)
	var kd = heist.get_knock_downs() if seconds > 0.0 and heist.has_method("get_knock_downs") else null
	if kd == null:
		return false
	var away: Vector3 = who.global_position - origin
	away.y = 0.0
	away = away.normalized() if away.length() > 0.05 else Vector3.ZERO
	if not kd.knock_down(who, away * DOUBLE_PUSH + Vector3.UP * DOUBLE_LIFT, seconds, by, origin, -1.0, false, "bonks"):
		return false
	print("[bonk] %s flattened by %d's second thrown %s" % [who.name, by, what])
	match kind:
		"guard": heist.heist_event.emit("guard_flattened", {"by": by, "guard": str(who.name), "what": what})
		"civilian": heist.heist_event.emit("civilian_flattened", {"by": by, "civilian": str(who.name), "what": what})
		_: heist.heist_event.emit("teammate_flattened", {"by": by, "id": who.name.to_int(), "what": what})
	return true


## Host: forget every cooldown (a new heist).
func reset() -> void:
	_last.clear()
	_chain.clear()
