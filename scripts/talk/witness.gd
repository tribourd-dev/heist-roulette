class_name TalkWitness
extends Node
## What talking NPCs perceive (#383, spec §5.1). Host only. Turns heist events,
## loud noises and the Founder's Statue being lifted, carried and put down into
## SEEN memories, only for NPCs that could perceive them at that moment:
## sight through Civilian.can_see_point / Guard.sees (or the same cone for the
## teller), hearing through Storey.hears plus a wall ray (a wall halves the
## range), the checks heist.make_noise makes for guards.
## A child of TalkDirector; writes through it (TalkDirector.write).

## Speech carries this far (m): talking, shouting. A wall in between halves it.
const TALK_RADIUS := 8.0
const SHOUT_RADIUS := 16.0
## A noise must be at least this loud (m) and not a footstep to be remembered.
const NOISE_MIN := 8.0
## One noise memory per NPC per this long (s).
const NOISE_GAP := 3.0
## A noise this close to a player is theirs (#383 playtest: punches were "about" nobody).
const NOISE_BY := 3.0
## How often the statue's carry is checked (s).
const CARRY_TICK := 0.5
## The teller and anyone else without a sight check of their own: the civilians' cone.
const VIEW_RANGE := 9.0
const VIEW_HALF_ANGLE := 35.0
## Witnessed kinds that get one model turn (spec §5.4).
const URGENT := ["statue_crashed", "masked_up"]

var director: Node

var _pending_noise: Array[Dictionary] = []
var _last_noise := {}  # npc id -> time
var _carry_t := 0.0
var _carrier := 0
var _carry_seen := {}  # npc id -> true, for this carry


func _ready() -> void:
	var heist: Node = director.heist if director != null else null
	if heist == null:
		return
	if heist.has_signal("heist_event"):
		heist.heist_event.connect(_on_event)
	if heist.has_signal("noise_made"):
		heist.noise_made.connect(_on_noise)


# --- Perception (host; also used by the director for speech) --------------------------

## Could `npc` see `point` right now?
static func sees(npc: Node3D, point: Vector3) -> bool:
	if npc.has_method("can_see_point"):
		return npc.can_see_point(point)
	if npc.has_method("sees"):
		return npc.sees(point)
	return cone_sees(npc, point)


## The civilians' cone (range, half-angle, a wall ray) for NPCs without their own.
static func cone_sees(npc: Node3D, point: Vector3) -> bool:
	if not npc.is_inside_tree():
		return false
	var eye := npc.global_position + Vector3(0, 1.6, 0)
	var forward := -npc.global_basis.z
	forward.y = 0.0
	var to := point - eye
	if to.length() > VIEW_RANGE or rad_to_deg(forward.angle_to(Vector3(to.x, 0, to.z))) > VIEW_HALF_ANGLE:
		return false
	if not Storey.in_vertical_view(eye, point):
		return false
	return not wall_between(npc, eye, point)


## Is there a wall (or a closed door's panel) on the line from `a` to `b`?
static func wall_between(world: Node3D, a: Vector3, b: Vector3) -> bool:
	if not world.is_inside_tree():
		return false
	var q := PhysicsRayQueryParameters3D.create(a, b, DoorSwing.SIGHT_MASK)
	return not world.get_world_3d().direct_space_state.intersect_ray(q).is_empty()


## Does `npc` hear a sound of `radius` at `source`? Storey.hears, and a wall in
## between halves the radius (pure apart from the wall ray).
static func hears(npc: Node3D, source: Vector3, radius: float) -> bool:
	var at := npc.global_position
	if not Storey.hears(source, at, radius):
		return false
	if wall_between(npc, source + Vector3(0, 1.5, 0), at + Vector3(0, 1.5, 0)):
		return Storey.hears(source, at, radius * 0.5)
	return true


## Does `npc` hear someone talking (or shouting) at `speaker`?
static func hears_speech(npc: Node3D, speaker: Vector3, shout: bool) -> bool:
	return hears(npc, speaker, SHOUT_RADIUS if shout else TALK_RADIUS)


# --- Heist events -------------------------------------------------------------------

## The SEEN text an NPC who saw heist event `kind` remembers, "" for kinds it
## doesn't keep. `who`: the player's name. Pure.
static func seen_text(kind: String, data: Dictionary, who: String) -> String:
	match kind:
		"bag_grabbed":
			if str(data.get("bag", "")) == FounderStatue.NODE_NAME:
				return "You saw %s lift the Founder's Statue off its plinth." % who
			return "You saw %s pick up a heavy bag." % who
		"statue_clang":
			return "You saw %s bang the Founder's Statue into the %s." % [who, str(data.get("what", "")) if str(data.get("what", "")) != "" else "wall"]
		"statue_crashed":
			return "You saw %s drop the Founder's Statue with a terrible crash!" % who
		"statue_steadied":
			return "You saw %s steady the wobbling statue." % who
		"statue_secured":
			return "You saw %s load the Founder's Statue into a van." % who
		"masked_up":
			return "You saw %s pull on a mask!" % who
		"bag_dropped":
			return "You saw %s put a bag down." % who
		"bag_thrown":
			return "You saw %s throw a bag." % who
		"door_broken":
			return "You saw %s break the office door open." % who
		"door_picked":
			return "You saw %s fiddle the office door open." % who
		"cameras_disabled":
			return "You saw %s switch off the cameras at the panel." % who
		"tool_picked":
			return "You saw %s pick up some %s." % [who, str(data.get("tool", "tools")).replace("_", " ")]
	return ""


## Where heist event `kind` happened, to check who could see it. INF = nowhere.
func _event_point(kind: String, data: Dictionary, by: int) -> Vector3:
	var heist: Node = director.heist
	var statue := FounderStatue.of(heist) if heist != null else null
	if kind.begins_with("statue_") and statue != null:
		return statue.global_position + Vector3(0, 1.0, 0)
	if kind == "bag_grabbed" and str(data.get("bag", "")) == FounderStatue.NODE_NAME and statue != null:
		return statue.global_position + Vector3(0, 1.0, 0)
	var p: Node3D = heist.get_player(by) if heist != null else null
	return p.global_position + Vector3(0, 1.2, 0) if p != null else Vector3.INF


func _on_event(kind: String, data: Dictionary) -> void:
	if director == null or not multiplayer.is_server():
		return
	var by := int(data.get("by", data.get("id", 0)))
	if kind == "statue_crashed":
		_carrier = 0  # it left their hands with a crash, not put down
		_carry_seen.clear()
	var text := seen_text(kind, data, director.name_of(by))
	if text == "":
		return
	var at := _event_point(kind, data, by)
	if at == Vector3.INF:
		return
	for npc: Node3D in director.perceivers():
		if sees(npc, at):
			director.write_seen(npc, text, by, kind in URGENT, kind)
		elif kind == "statue_crashed" and hears(npc, at, FounderStatue.CRASH_NOISE):
			director.write_seen(npc, "You heard a tremendous crash %s." % area_of(at), by, false)


## Where `p` is, in words an NPC would use. Pure.
static func area_of(p: Vector3) -> String:
	if absf(p.x) < 3.0 and p.z > -3.0 and p.z < 1.5:
		return "by the front door"
	if p.z >= 1.5:
		return "out in the street"
	if p.z > -10.0 and absf(p.x) < 15.0:
		return "in the hall"
	return "somewhere in the back"


# --- Noises --------------------------------------------------------------------------

func _on_noise(point: Vector3, radius: float, through_walls: bool) -> void:
	if not through_walls or radius < NOISE_MIN or not multiplayer.is_server():
		return  # footsteps and small sounds aren't worth remembering
	_pending_noise.append({"at": point, "r": radius, "t": director.now()})


## Noises are handled a frame late, so an event that made the noise (a clang,
## a crash) is remembered as what it was, not as "a bang" as well.
func _flush_noises() -> void:
	var list := _pending_noise
	_pending_noise = []
	for n in list:
		for npc: Node3D in director.perceivers():
			var id := str(npc.name)
			if director.now() - float(_last_noise.get(id, -99.0)) < NOISE_GAP:
				continue
			if director.last_write(npc) >= float(n.t):
				continue  # it already remembered the event itself
			if hears(npc, n.at, n.r):
				_last_noise[id] = director.now()
				director.write_seen(npc, "You heard a loud bang %s." % area_of(n.at), noise_source(n.at), false)


## Who made a noise at `at`: the nearest player within NOISE_BY metres (a
## punch, a dropped tool), else 0 (nobody in particular).
func noise_source(at: Vector3) -> int:
	if director == null or director.heist == null:
		return 0
	var best := 0
	var d := NOISE_BY
	for p in director.heist.get_players():
		var pd: float = p.global_position.distance_to(at)
		if pd <= d:
			d = pd
			best = p.name.to_int()
	return best


# --- The statue carried across the room -------------------------------------------

func _physics_process(delta: float) -> void:
	if director == null or not multiplayer.is_server() or director.heist == null:
		return
	if not _pending_noise.is_empty():
		_flush_noises()
	_carry_t += delta
	if _carry_t < CARRY_TICK:
		return
	_carry_t = 0.0
	var statue := FounderStatue.of(director.heist)
	if statue == null:
		return
	var by: int = statue.carried_by
	if by != _carrier:
		if by == 0 and not statue.secured:
			_put_down(statue, _carrier)
		_carrier = by
		_carry_seen.clear()
	if by == 0:
		return
	var p: Node3D = director.heist.get_player(by)
	if p == null:
		return
	var at := p.global_position + Vector3(0, 1.2, 0)
	for npc: Node3D in director.perceivers():
		var id := str(npc.name)
		if _carry_seen.has(id) or not sees(npc, at):
			continue
		_carry_seen[id] = true
		director.write_seen(npc, "You saw %s carrying the Founder's Statue %s." % [director.name_of(by), area_of(p.global_position)], by, false)


func _put_down(statue: Node3D, by: int) -> void:
	if by == 0:
		return
	var at := statue.global_position + Vector3(0, 1.0, 0)
	for npc: Node3D in director.perceivers():
		if sees(npc, at):
			director.write_seen(npc, "You saw %s put the Founder's Statue down %s." % [director.name_of(by), area_of(statue.global_position)], by, false)
