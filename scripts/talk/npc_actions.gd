class_name NpcActions
extends Node
## What talking NPCs do (#383, spec §5.5). The model only picks a verb from a
## validated menu; this node carries it out on the host through the NPCs'
## existing APIs (start_chat, send_to, the run-to-guard path, Guard.investigate,
## the statue's wobble), so each choice changes the encounter physically.
##
## Barriers (a velvet rope, a wet-floor sign) are the one new thing in the
## world: synced from the host as a list, every peer builds the same box on
## Prop.LAYER (players bump into it, sight rays don't), so a rope across the
## door really stops the crew until it times out, the NPC allows them, or the
## alarm goes. A child of TalkDirector (so on every peer).

const NetUtil := preload("res://scripts/net_util.gd")

## Room anchors actions can target (unmirrored floor points; the small bank lobby).
const ANCHORS := {
	"door": Vector3(0, 0, -0.6),
	"desk": Vector3(1.6, 0, -1.8),
	"statue": Vector3(-3.4, 0, -1.6),
	"hall": Vector3(0, 0, -4.0),
	"counter": Vector3(0, 0, -5.6),
	"closet": Vector3(-12.0, 0, -8.6),
}
## Gesture poses (ToonBody pose names) and how long they last (s).
const GESTURE := {"nod": "talk", "shake_head": "no", "point_at": "interact", "refuse": "arms_folded",
	"allow": "talk", "film": "phone", "check_ledger": "interact", "call_manager": "phone"}
const GESTURE_TIME := 3.0
## A moved NPC goes back to its post after this long (s).
const RETURN_AFTER := 25.0
## Barriers: size, lifetime (s), how many at once.
const ROPE_SIZE := Vector3(1.4, 1.0, 0.3)
const SIGN_SIZE := Vector3(0.6, 1.0, 0.6)
const ROPE_TIME := 25.0
const SIGN_TIME := 40.0
const MAX_BARRIERS := 3
## A tell is delivered once the teller gets this close (m), or given up after TELL_TIMEOUT.
const TELL_RANGE := 2.5
const TELL_TIMEOUT := 15.0

var director: Node

## Synced: [{kind: "rope"|"sign", pos: Vector3, by: npc name}].
var barriers: Array = []

var _barrier_left: Array[float] = []  # host, per barrier
var _gestures := {}  # npc name -> {pose, left}
var _posts := {}  # npc name -> {route, left}
var _tells: Array[Dictionary] = []  # host: {from, to, text, about, left}
var _built := ""
var _bodies: Array[Node3D] = []


func _ready() -> void:
	process_physics_priority = 50  # after the NPCs' own think: gestures win over "talk"
	NetUtil.add_sync(self, [".:barriers"])


func reset() -> void:
	barriers = []
	_barrier_left.clear()
	_gestures.clear()
	_posts.clear()
	_tells.clear()


## Where anchor `id` is on this layout (mirrored with the level).
func anchor_pos(id: String) -> Vector3:
	var p: Vector3 = ANCHORS.get(id, Vector3.ZERO)
	var level = director.heist.level if director != null and director.heist != null else null
	if level != null and level.get("mirrored") == true:
		p.x = -p.x
	return p


static func is_civilian(npc: Node) -> bool:
	return npc is Civilian


static func is_teller(npc: Node) -> bool:
	return npc.get("escorted_by") != null and not npc is Civilian


static func is_guard(npc: Node) -> bool:
	return npc is NpcRoles.GuardScript


# --- Every input, at once: the glance -------------------------------------------------

## Host: `npc` turns to `point` for `seconds` (the acknowledgement glance).
func glance(npc: Node3D, point: Vector3, seconds: float) -> void:
	if not point.is_finite():
		return
	if is_civilian(npc) or is_guard(npc):
		if npc.has_method("start_chat"):
			npc.start_chat(point, seconds)
	elif is_teller(npc):
		_turn_to(npc, point)


func _turn_to(npc: Node3D, point: Vector3) -> void:
	if not point.is_finite():
		return
	var d := point - npc.global_position
	if Vector2(d.x, d.z).length() > 0.05:
		npc.rotation.y = atan2(-d.x, -d.z)


# --- The verbs -------------------------------------------------------------------------

## Host: carry out `action` on `npc` with `target` ("" / anchor / "player:<id>" /
## npc id), spoken to by `peer`. Returns {"follow": Node3D or null}: an NPC the
## action calls over (fetch), which may earn one follow-up turn (spec §5.4).
func apply(npc: Node3D, action: String, target: String, peer: int) -> Dictionary:
	var out := {"follow": null}
	if npc == null or not is_instance_valid(npc):
		return out
	var heist: Node = director.heist
	var speaker: Node3D = heist.get_player(peer) if heist != null and peer != 0 else null
	if GESTURE.has(action):
		_gesture(npc, GESTURE[action])
	if action in NpcRoles.BEHAVIOURS:
		# The behaviour verbs run on the Civilian state machine (SpokenOrders, the same as a spoken order).
		var orders: SpokenOrders = heist.get_node_or_null("SpokenOrders") if heist != null else null
		if orders != null:
			if action == "argue" and speaker != null:
				glance(npc, speaker.global_position, 5.0)
				_gesture(npc, "no")
			orders.verb(npc, action, target, peer, orders.threat_of(peer) != "low")
		return out
	match action:
		"continue_task":
			if is_civilian(npc):
				npc.end_chat()
		"face", "speak", "nod", "shake_head", "allow", "refuse", "film":
			if speaker != null:
				glance(npc, speaker.global_position, 5.0)
			if action == "allow":
				_lift_barriers(str(npc.name))
			elif action == "refuse" and npc.get("role_name") == "concierge":
				_add_barrier("rope", anchor_pos("door"), str(npc.name))  # the velvet rope across the door
			elif action == "film" and speaker != null and is_civilian(npc):
				_walk(npc, speaker.global_position + (npc.global_position - speaker.global_position).normalized() * 2.0)
		"point_at":
			_face_point(npc, anchor_pos(target))
		"walk_to", "guide":
			if target.begins_with("player:"):
				var p: Node3D = heist.get_player(target.get_slice(":", 1).to_int()) if heist != null else null
				if p != null:
					_walk(npc, p.global_position + (npc.global_position - p.global_position).normalized() * 1.3)
			else:
				_walk(npc, anchor_pos(target))
		"block":
			_walk(npc, anchor_pos(target))
			_add_barrier("rope", anchor_pos(target), str(npc.name))
		"wet_floor_sign":
			_walk(npc, anchor_pos(target))
			_add_barrier("sign", anchor_pos(target), str(npc.name))
		"step_aside":
			_lift_barriers(str(npc.name))
			var side := npc.global_basis.x
			side.y = 0.0
			_walk(npc, npc.global_position + side.normalized() * 1.5)
		"check_ledger":
			_walk(npc, anchor_pos("desk"))
		"steady_statue":
			_steady_statue(npc)
		"call_guard":
			_call_guard(npc, peer)
		"call_manager":
			_send_security(npc.global_position)
		"fetch":
			var other := director.npc_by_id(target) as Node3D
			if other != null and other != npc:
				_walk(other, npc.global_position + (other.global_position - npc.global_position).normalized() * 1.2)
				out.follow = other
		"tell":
			var other := director.npc_by_id(target) as Node3D
			if other != null and other != npc:
				_walk(npc, other.global_position)
				_tells.append({"from": npc, "to": other, "text": director.tell_text(npc, peer), "about": peer, "left": TELL_TIMEOUT})
	return out


func _gesture(npc: Node3D, pose: String) -> void:
	_gestures[str(npc.name)] = {"npc": npc, "pose": pose, "left": GESTURE_TIME}


func _face_point(npc: Node3D, point: Vector3) -> void:
	glance(npc, point, GESTURE_TIME)


## Walk a civilian somewhere (the teller and guards stay put: their own rules
## move them); it goes back to its post after RETURN_AFTER.
func _walk(npc: Node3D, to: Vector3) -> void:
	if not is_civilian(npc) or not to.is_finite():
		return
	var c := npc as Civilian
	var key := str(c.name)
	if not _posts.has(key):
		_posts[key] = {"npc": c, "route": c.wander.duplicate(), "left": RETURN_AFTER}
	else:
		_posts[key].left = RETURN_AFTER
	c.end_chat()
	var route: Array[Vector3] = [Vector3(to.x, c.global_position.y, to.z)]
	c.send_to(route)


func _steady_statue(npc: Node3D) -> void:
	var statue := FounderStatue.of(director.heist)
	if statue == null:
		return
	_walk(npc, statue.global_position)
	if statue.wobbling and statue.carried_by != 0:
		statue.wobbling = false
		statue.wobble = 0.0
		print("[statue] steadied by the %s (carried by %d)" % [str(npc.get("role_name")), statue.carried_by])


## Civilians run for a guard (Civilian's own RUN path: reaching one raises the
## alarm); the teller and guards radio for one to come and look instead.
func _call_guard(npc: Node3D, peer: int) -> void:
	if is_civilian(npc):
		var c := npc as Civilian
		c.end_chat()
		c.reporting_on = peer
		c.cstate = Civilian.CState.RUN
	else:
		_send_security(npc.global_position)


## The nearest awake guard comes to have a look at `at`.
func _send_security(at: Vector3) -> void:
	var best: Node3D = null
	var d := INF
	for g in director.heist.get_guards():
		if not is_instance_valid(g) or (g.has_method("is_out") and g.is_out()) or g.get("police") == true:
			continue
		var gd: float = g.global_position.distance_to(at)
		if gd < d:
			d = gd
			best = g
	if best != null and best.has_method("investigate"):
		best.investigate(at)


# --- Barriers --------------------------------------------------------------------------

func _add_barrier(kind: String, pos: Vector3, by: String) -> void:
	var list := barriers.duplicate()
	for b in list:
		if (b.pos as Vector3).distance_to(pos) < 0.3:
			return  # one there already
	list.append({"kind": kind, "pos": pos, "by": by})
	_barrier_left.append(ROPE_TIME if kind == "rope" else SIGN_TIME)
	while list.size() > MAX_BARRIERS:
		list.pop_front()
		_barrier_left.pop_front()
	barriers = list
	print("[talk] barrier %s by %s at (%.1f, %.1f)" % [kind, by, pos.x, pos.z])


func _lift_barriers(by: String) -> void:
	var keep := []
	var left: Array[float] = []
	for i in barriers.size():
		if barriers[i].by != by:
			keep.append(barriers[i])
			left.append(_barrier_left[i] if i < _barrier_left.size() else ROPE_TIME)
	if keep.size() != barriers.size():
		barriers = keep
		_barrier_left = left


## Every peer: build the barriers' boxes when the synced list changes.
func _sync_bodies() -> void:
	var key := var_to_str(barriers)
	if key == _built:
		return
	_built = key
	for b in _bodies:
		if is_instance_valid(b):
			b.queue_free()
	_bodies.clear()
	for entry in barriers:
		_bodies.append(_build_barrier(entry))


func _build_barrier(entry: Dictionary) -> Node3D:
	var rope: bool = entry.kind == "rope"
	var size := ROPE_SIZE if rope else SIGN_SIZE
	var body := StaticBody3D.new()
	body.name = "TalkBarrier"
	body.collision_layer = Prop.LAYER  # players bump into it; sight rays pass
	body.collision_mask = 0
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	shape.position.y = size.y / 2.0
	body.add_child(shape)
	var mesh := MeshInstance3D.new()  # placeholder look (docs/ASSET_MANIFEST.md)
	var bm := BoxMesh.new()
	bm.size = size
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.6, 0.1, 0.15) if rope else Color(1.0, 0.85, 0.1)
	bm.material = mat
	mesh.mesh = bm
	mesh.position.y = size.y / 2.0
	body.add_child(mesh)
	# A card on a stalk from its top (#574: the words used to float over it).
	WorldSign.standing(body, "Sign", tr("STAFF ONLY") if rope else tr("WET FLOOR"), Vector3(0, size.y + 0.2, 0), size.y, 0.0, 40,  # i18n-ignore (node name)
		Color(0.1, 0.08, 0.02), Color(1.0, 0.85, 0.1))
	add_child(body)
	body.global_position = entry.pos
	return body


# --- Host upkeep -----------------------------------------------------------------------

func _physics_process(delta: float) -> void:
	if multiplayer.is_server() and director != null and director.heist != null:
		_host_step(delta)
	_sync_bodies()


func _host_step(delta: float) -> void:
	if director.heist.is_alarm() and not barriers.is_empty():
		barriers = []  # everyone has better things to do
		_barrier_left.clear()
	for i in range(_barrier_left.size() - 1, -1, -1):
		_barrier_left[i] -= delta
		if _barrier_left[i] <= 0.0:
			_barrier_left.remove_at(i)
			var list := barriers.duplicate()
			if i < list.size():
				list.remove_at(i)
			barriers = list
	for key in _gestures.keys():
		var g: Dictionary = _gestures[key]
		g.left -= delta
		var npc = g.npc
		if g.left <= 0.0 or not is_instance_valid(npc):
			_gestures.erase(key)
			continue
		if is_civilian(npc) and npc.cstate == Civilian.CState.IDLE:
			npc.activity = g.pose
	for key in _posts.keys():
		var p: Dictionary = _posts[key]
		p.left -= delta
		if p.left <= 0.0:
			if is_instance_valid(p.npc) and p.npc.cstate == Civilian.CState.IDLE:
				p.npc.send_to(p.route)
			_posts.erase(key)
	_face_posts(delta)
	_step_tells(delta)


## Staff at a fixed post (one wander point) turn back to their post's facing
## once they're done talking: the concierge's back to the statue again.
func _face_posts(delta: float) -> void:
	for c in director.heist.get_civilians():
		if not is_instance_valid(c) or c.wander.size() != 1 or c.cstate != Civilian.CState.IDLE or c.chat_left > 0.0:
			continue
		if _gestures.has(str(c.name)) or _posts.has(str(c.name)):
			continue
		var home: Vector3 = c.wander[0]
		if Vector2(c.global_position.x - home.x, c.global_position.z - home.z).length() > 0.6:
			continue
		c.rotation.y = lerp_angle(c.rotation.y, c.home_yaw, 1.0 - exp(-6.0 * delta))


## Tells (no model call): once the teller reaches the other NPC and it can hear
## them, the other NPC remembers it as HEARSAY.
func _step_tells(delta: float) -> void:
	for i in range(_tells.size() - 1, -1, -1):
		var t: Dictionary = _tells[i]
		t.left -= delta
		var a = t.from
		var b = t.to
		if not is_instance_valid(a) or not is_instance_valid(b) or t.left <= 0.0:
			_tells.remove_at(i)
			continue
		if a.global_position.distance_to(b.global_position) <= TELL_RANGE and TalkWitness.hears_speech(b, a.global_position, false):
			director.write_hearsay(b, a, t.text, int(t.about))
			_tells.remove_at(i)
