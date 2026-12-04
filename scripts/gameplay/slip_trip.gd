class_name SlipTrip
extends Node
## Slip and trip (#337). The basement mop bucket leaves a spill beside it, a
## knocked-over bucket spreads a bigger one, and a knocked-over prop lying on
## the floor is in the way. Sprint over one and you go flat: a quiet
## knock-down (KnockDownWatch, #416): you ragdoll along your run for FALL_TIME,
## drop what you carry, and get up where you land. If a knock-down is refused
## (no KnockDownWatch, or they can't fall), it's the old stumble
## (Punches.stumble) and your view tips for a moment. Walking or crouching is safe; one trip per player per
## COOLDOWN.
##
## Host-authoritative: the host checks each player's own latest position and
## gait (both sent by that player, as Prop does) and syncs who's tripping. The
## hazards come from the props' synced state, so every peer draws the spills.
## Lives under the Heist (Heist.get_slip_trip()).

const NetUtil := preload("res://scripts/net_util.gd")

## Spill radius beside a standing bucket, and once it's knocked over (m).
const SPILL_R := 0.7
const SPILL_KNOCKED_R := 1.3
## How far from the bucket the spill's centre sits (m), standing / knocked:
## clear of the bucket's bump range (Prop.BUMP_RANGE plus a player's width), so
## crossing the small spill's middle doesn't knock the bucket over.
const SPILL_OFFSET := 1.3
const SPILL_KNOCKED_OFFSET := 1.7
## A fallen prop's footprint (m).
const PROP_R := 0.55
## One trip per player per this long (s), counted from getting up after a slip.
const COOLDOWN := 3.0
## How long the stumble lasts (s): the stagger and the tipped view.
const TRIP_TIME := 1.0
## How long a slip keeps you flat (s), and the shove along your run: forward
## (m/s) and up, so your feet go and you land a body length on.
const FALL_TIME := KnockDowns.SHORT
const SLIP_PUSH := 3.0
const SLIP_LIFT := 1.5
## The bucket prop's name in the levels.
const BUCKET := "MopBucket"

var heist: Node

## Synced: peer -> seconds left tipping (the host counts down).
var tripped := {}

var _last := {}  # host: peer -> heist clock of their last trip
var _prev := {}  # host: peer -> their own position last tick
var _run := {}  # host: peer -> their last real step (which way they run; positions arrive at network rate)
var _flat := {}  # host: peer -> true while a slip has them on the floor
var _clock := 0.0
var _spill_meshes: Array[MeshInstance3D] = []


func _ready() -> void:
	add_to_group("slip_trip")
	NetUtil.add_sync(self, [".:tripped"])


func reset() -> void:
	tripped = {}
	_last.clear()
	_prev.clear()
	_run.clear()
	_flat.clear()


func is_tripped(peer: int) -> bool:
	return tripped.has(peer)


# --- Pure rules (unit-tested) ---------------------------------------------------

## Does a player `dist` metres (flat) from a hazard of radius `r`, moving with
## `gait`, trip? `since_last`: seconds since their last trip.
static func trips(dist: float, r: float, gait: int, crouching: bool, since_last: float) -> bool:
	return dist <= r and gait == Footsteps.GAIT_SPRINT and not crouching and since_last >= COOLDOWN


## The hazards for props `list` ([{name, pos, home, knocked, carried, fall_yaw, size}]):
## [{kind: "spill"|"prop", pos, r, prop}] in the list's order. The spill stays
## where the bucket stood (`home`), whatever happens to the bucket; a fallen
## prop's zone is on its body (`lies_at`, where its rigid body lies, #414; without
## it: tipped over its base edge along fall_yaw), and isn't there while it's in
## someone's hands or in the air (`carried`).
static func hazards(list: Array) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for p: Dictionary in list:
		var knocked: bool = p.get("knocked", false)
		var pos: Vector3 = p.get("pos", Vector3.ZERO)
		var dir := Vector3(0, 0, 1).rotated(Vector3.UP, float(p.get("fall_yaw", 0.0)))
		if str(p.get("name", "")).begins_with(BUCKET):
			var off := SPILL_KNOCKED_OFFSET if knocked else SPILL_OFFSET
			var home: Vector3 = p.get("home", pos)
			out.append({"kind": "spill", "pos": home + dir * off, "r": SPILL_KNOCKED_R if knocked else SPILL_R,
				"prop": str(p.get("name", ""))})
		elif knocked and not p.get("carried", false):
			var size: Vector3 = p.get("size", Vector3.ZERO)
			out.append({"kind": "prop", "pos": p.get("lies_at", pos + dir * (size.x + size.y) / 2.0), "r": PROP_R, "prop": str(p.get("name", ""))})
	return out


# --- Every peer -------------------------------------------------------------------

## The level's props as hazard input.
func current_hazards() -> Array[Dictionary]:
	var list: Array = []
	var level = heist.get("level") if heist != null else null
	if level == null:
		return [] as Array[Dictionary]
	for p in level.props:
		if not is_instance_valid(p):
			continue
		var item = p.get("item")
		var held: bool = item != null and is_instance_valid(item) and (int(item.get("carried_by")) != 0 or item.get("flying") == true)
		var parent := p.get_parent() as Node3D
		var home: Vector3 = p.get("_home")
		list.append({"name": str(p.name), "pos": p.global_position, "lies_at": p.global_position, "knocked": bool(p.knocked), "carried": held,
			"home": parent.to_global(home) if parent != null else home, "fall_yaw": float(p.fall_yaw), "size": p.size})
	var out := hazards(list)
	if level.has_method("extra_hazards"):
		out.append_array(level.extra_hazards())  # the Grand Bank's wet floor (FloorPolisher)
	return out


func _process(_delta: float) -> void:
	_draw_spills()


## A flat blue-grey puddle per spill (code-built placeholder; ASSET_MANIFEST).
func _draw_spills() -> void:
	if heist == null or DisplayServer.get_name() == "headless":
		return
	var spills := current_hazards().filter(func(h: Dictionary) -> bool: return h.kind == "spill")
	while _spill_meshes.size() < spills.size():
		var m := MeshInstance3D.new()
		var disc := CylinderMesh.new()
		disc.top_radius = 1.0
		disc.bottom_radius = 1.0
		disc.height = 0.01
		m.mesh = disc
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(0.35, 0.5, 0.65, 0.55)
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.roughness = 0.05
		m.material_override = mat
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(m)
		_spill_meshes.append(m)
	for i in _spill_meshes.size():
		var m := _spill_meshes[i]
		m.visible = i < spills.size()
		if m.visible:
			var r: float = spills[i].r
			m.global_position = spills[i].pos + Vector3(0, 0.012, 0)
			m.scale = Vector3(r, 1.0, r)


# --- Host -------------------------------------------------------------------------------

func _physics_process(delta: float) -> void:
	if heist == null or not multiplayer.is_server():
		return
	_clock += delta
	if not tripped.is_empty():
		var d := tripped.duplicate()
		for k in tripped:
			d[k] = float(d[k]) - delta
			if d[k] <= 0.0 and _flat.has(k) and _still_flat(k):
				d[k] = 0.05  # "Slipped!" until they're up (a body can take a while to settle)
			elif d[k] <= 0.0:
				d.erase(k)
				if _flat.erase(k):
					_last[k] = _clock  # the cooldown runs from getting up, not from the fall
		tripped = d
	if not heist.is_active():
		return
	var hz := current_hazards()
	if hz.is_empty():
		return
	for p in heist.get_free_players():
		var id: int = p.name.to_int()
		var gait = p.get("gait")
		if gait == null:
			continue
		var at = p.get("net_position")
		var pos: Vector3 = at if at is Vector3 and at != Vector3.ZERO else p.global_position
		var since := _clock - float(_last.get(id, -INF))
		var step: Vector3 = pos - _prev.get(id, pos)
		_prev[id] = pos
		if Vector2(step.x, step.z).length() > 0.01:
			_run[id] = step
		for h: Dictionary in hz:
			var hp: Vector3 = h.pos
			if not Storey.same(pos, hp):
				continue
			var dist := Vector2(pos.x - hp.x, pos.z - hp.z).length()
			if trips(dist, float(h.r), int(gait), p.get("crouching") == true, since):
				_trip(id, h, pos)
				break


## The shove for a slip: along `run` (which way they moved, any length), or
## their facing `yaw` (radians) if they barely moved; and up.
static func slip_push(yaw: float, run := Vector3.ZERO) -> Vector3:
	var flat := Vector3(run.x, 0, run.z)
	var dir := flat.normalized() if flat.length() > 0.01 else Basis(Vector3.UP, yaw) * Vector3(0, 0, -1)
	return dir * SLIP_PUSH + Vector3.UP * SLIP_LIFT


## Host: is `peer`'s body still on the floor?
func _still_flat(peer: int) -> bool:
	var limp = heist.get_limp_bodies() if heist.has_method("get_limp_bodies") else null
	var p = heist.get_player(peer) if heist.has_method("get_player") else null
	return limp != null and p != null and limp.body_for(p) != null


func _trip(id: int, h: Dictionary, at: Vector3) -> void:
	_last[id] = _clock
	var t := tripped.duplicate()
	var flat := false
	var kd = heist.get_knock_downs() if heist.has_method("get_knock_downs") else null
	var p = heist.get_player(id) if heist.has_method("get_player") else null
	if kd != null and p != null:
		heist.drop_item_of(id, at)  # where they really are (their own position), before the fall
		var yaw = p.get("net_yaw")
		var run: Vector3 = _run.get(id, Vector3.ZERO)  # which way they really ran (sideways, backwards too)
		# Flat on the floor, quietly: a ragdoll along the run (they drop what they carry).
		flat = kd.knock_down(p, slip_push(float(yaw) if yaw != null else p.global_rotation.y, run), FALL_TIME, 0, Vector3.INF, -1.0, true)
		if flat:
			_flat[id] = true
	t[id] = FALL_TIME if flat else TRIP_TIME
	tripped = t
	if not flat:
		var punches = heist.get_punches() if heist.has_method("get_punches") else null
		if punches != null:
			punches.stumble(id, TRIP_TIME, at)  # stagger, interrupt, drop what they carry where they are
		else:
			heist.drop_item_of(id, at)
	print("[trip] %d tripped on %s (%s)%s" % [id, h.kind, h.prop, " flat" if flat else ""])
	heist.heist_event.emit("tripped", {"by": id, "on": h.kind, "prop": h.prop})
	if h.kind == "wet":
		heist.heist_event.emit("slipped", {"by": id, "on": "wet"})  # the polisher's trail (Grand Bank)
