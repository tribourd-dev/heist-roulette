class_name StickyNotes
extends Node
## The laptop's sticky notes (#630, spec #627): on the bank and the Grand Bank,
## a yellow note on a wall near every terminal the laptop hacks shows tonight's
## password (PuzzlePassword.words), so a crew member who looks around (or hears
## it read out on voice) types it in one go. Every peer builds the same notes:
## the password and the spot both come from the layout seed and the terminal.
## The spot: rays from the terminal at head height, in a seeded order of
## directions; the first wall within NEAR..FAR m (not the terminal itself)
## takes it, so it is always in the terminal's own room. Rebuilt when the
## level or the seed changes (Play again). A child of PuzzleHost.

const LEVELS: Array[String] = ["bank", "grand_bank"]
const NEAR := 0.6
const FAR := 3.0
const HEIGHT := 1.45
const DIRECTIONS := 12
## On the terminal's own wall, this far to one side of it.
const SIDE_MIN := 0.7
const SIDE_MAX := 1.3
## A terminal with no wall found yet (the colliders may still be coming in) is
## tried again this many physics frames later, up to TRIES times.
const RETRY_FRAMES := 10
const TRIES := 6
const PASSWORD_TEXT := "PASSWORD:"
const PAINT := Color(1.0, 0.92, 0.35)
const INK := Color(0.15, 0.1, 0.35)

var heist: Node
## The notes built: target id -> the WorldSign (tests look).
var notes := {}
var _key := ""
var _wait := 0
var _tries := 0


## The terminals the laptop's password opens on this level: target id -> node.
static func terminals(level: Node) -> Dictionary:
	var out := {}
	if level == null or level.get("obstacles") == null:
		return out
	var obs: Dictionary = level.obstacles
	if obs.has("panel") and obs.panel is Node3D:
		out["panel"] = obs.panel
	for id in obs:
		var o = obs[id]
		if o is GBTerminal and "laptop" in (o as GBTerminal).tools:
			out[str(id)] = o
	return out


## The directions to try for `target` tonight, in a seeded order (unit, flat).
static func directions(target: String, layout_seed: int) -> Array[Vector3]:
	var r := ToolPuzzles.rng("note", target, layout_seed)
	var start := r.randf() * TAU
	var out: Array[Vector3] = []
	for k in DIRECTIONS:
		var a := start + k * TAU / DIRECTIONS
		out.append(Vector3(cos(a), 0.0, sin(a)))
	return out


func _physics_process(_delta: float) -> void:
	var level = heist.get("level") if heist != null else null
	var lid := str(heist.get("level_id")) if heist != null else ""
	var key := "" if level == null or not lid in LEVELS else "%d|%d" % [(level as Node).get_instance_id(), int(heist.layout_seed)]
	if key == _key:
		if _wait > 0:
			_wait -= 1
			if _wait == 0:
				_build(level)
		return
	_key = key
	_clear()
	_tries = 0
	_wait = 3 if key != "" else 0  # the level's colliders are in after a couple of physics frames


func _clear() -> void:
	for n in notes.values():
		if is_instance_valid(n):
			(n as Node).queue_free()
	notes.clear()


func _build(level: Node) -> void:
	var space := (level as Node3D).get_world_3d().direct_space_state if level is Node3D and level.is_inside_tree() else null
	if space == null:
		return
	var night: int = int(heist.layout_seed)
	var missing := false
	var found := terminals(level)
	for id: String in found:
		if notes.has(id):
			continue
		var t: Node3D = found[id]
		var spot := _spot(space, t, id, night)
		if spot.is_empty():
			missing = true
			continue
		var n := WorldSign.flat(level, "StickyNote_%s" % id, text_for(id, night), (level as Node3D).to_local(spot.at), spot.yaw, 22, INK, PAINT, 0.0022)
		notes[id] = n
		if multiplayer.is_server():
			print("[note] %s: %s at (%.1f, %.1f, %.1f)" % [id, PuzzlePassword.words(id, night), spot.at.x, spot.at.y, spot.at.z])
	_tries += 1
	if missing and _tries < TRIES:
		_wait = RETRY_FRAMES
	elif missing and multiplayer.is_server():
		push_warning("[note] no wall near some laptop terminal on %s: no sticky note there" % str(heist.level_id))


## Is `c` a door or some other obstacle (not the room's own wall)?
func _door(c: Object) -> bool:
	if c == null:
		return true
	if c is Obstacle:
		return true
	var level = heist.get("level") if heist != null else null
	if level == null:
		return false
	var obs: Dictionary = level.obstacles
	var parent: Node = (c as Node).get_parent() if c is Node else null
	return c in obs.values() or (parent != null and parent in obs.values())


## Every peer: the language changed, so the words on the notes do too.
func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED and heist != null:
		for id: String in notes:
			if is_instance_valid(notes[id]):
				notes[id].text = text_for(id, int(heist.layout_seed))


## The note's words for terminal `id` tonight, in this peer's language.
func text_for(id: String, night: int) -> String:
	return tr(PASSWORD_TEXT) + "\n" + PuzzlePassword.words(id, night, tr)


## Where the note goes for terminal `t`: {at, yaw} on a wall in its room, or {}.
func _spot(space: PhysicsDirectSpaceState3D, t: Node3D, id: String, night: int) -> Dictionary:
	var down := PhysicsRayQueryParameters3D.create(t.global_position + Vector3(0, 0.3, 0), t.global_position + Vector3(0, -3.0, 0))
	if t is CollisionObject3D:
		down.exclude = [(t as CollisionObject3D).get_rid()]
	var floor_hit := space.intersect_ray(down)
	var floor_y: float = floor_hit.position.y if not floor_hit.is_empty() else t.global_position.y - 1.0
	var eye := Vector3(t.global_position.x, floor_y + HEIGHT, t.global_position.z)
	for d: Vector3 in directions(id, night):
		var q := PhysicsRayQueryParameters3D.create(eye, eye + d * FAR, DoorSwing.SIGHT_MASK)
		if t is CollisionObject3D:
			q.exclude = [(t as CollisionObject3D).get_rid()]
		var hit := space.intersect_ray(q)
		if hit.is_empty() or _door(hit.collider):
			continue  # a door (shut or open) leads to another room: not that way
		var n: Vector3 = hit.normal
		if absf(n.y) > 0.3:
			continue
		var flat_n := Vector3(n.x, 0, n.z).normalized()
		if eye.distance_to(hit.position) >= NEAR:
			return {"at": hit.position + flat_n * 0.01, "yaw": atan2(flat_n.x, flat_n.z)}
		# The terminal's own wall: beside it on that wall, a seeded side and distance.
		var r := ToolPuzzles.rng("note_side", id, night)
		var along := flat_n.cross(Vector3.UP).normalized()
		var side := 1.0 if r.randf() < 0.5 else -1.0
		for k in 2:
			var off := along * side * r.randf_range(SIDE_MIN, SIDE_MAX)
			var from: Vector3 = hit.position + flat_n * 0.4 + off
			var q2 := PhysicsRayQueryParameters3D.create(from, from - flat_n * 0.8, DoorSwing.SIGHT_MASK)
			var h2 := space.intersect_ray(q2)
			if not h2.is_empty() and (h2.normal as Vector3).dot(flat_n) > 0.9:
				return {"at": h2.position + flat_n * 0.01, "yaw": atan2(flat_n.x, flat_n.z)}
			side = -side
	return {}
