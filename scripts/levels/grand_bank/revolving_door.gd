class_name RevolvingDoor
extends GBSetPiece
## The revolving door in the front gap (Grand Bank set piece 1; stage 4, #354;
## spec section 5). Four glass wings turn in a glass drum whenever anyone is
## near. The rules (a fictional slapstick door, not a model of a real one):
## - One person per quarter. Two people in one quarter, or anything wide in it
##   (the Founder's Statue, the painting), JAMS it for JAM_TIME with a clunk
##   guards hear at JAM_NOISE: the wings lock solid and whoever is inside is on
##   show in a glass box. A wide thing jams it folded flat (book-fold), so the
##   statue still gets out.
## - Sprint in and it SPINS for SPIN_TIME: the next person to step in is flung
##   out the other side.
## Physically the wings are glass you can clip while it turns (nobody can ever
## be shut in: the jam ends by itself), and solid only while jammed.
##
## Host-authoritative: `angle`, `spin_left`, `jam_left` and `folded` are synced;
## every peer turns its own wings smoothly towards `angle`.

## The drum's radius (m): the front gap is 3.2 m.
const RADIUS := 1.5
## Someone this close (flat) keeps it turning.
const NEAR := 3.0
## Degrees a second: turning for walkers, spinning after a sprinter.
const TURN_SPEED := 70.0
const SPIN_SPEED := 420.0
const SPIN_TIME := 2.5
const JAM_TIME := 5.0
const JAM_NOISE := 9.0
## A fling: this fast, this long, out the far side.
const FLING_SPEED := 9.0
const FLING_TIME := 0.45
## Each person is flung at most once per this long.
const FLING_COOLDOWN := 2.0
## Loot kinds too wide for a quarter.
const WIDE_KINDS: Array[String] = ["statue", "painting"]

## Unit vector out of the bank, through the door (level space).
var outward := Vector3(0, 0, 1)

# Synced
var angle := 0.0        # radians
var spin_left := 0.0
var jam_left := 0.0
var folded := false

var _shown := 0.0       # every peer: the wings' drawn angle
var _wings: Node3D
var _wing_body: StaticBody3D
var _inside := {}       # host: peer -> true, inside the drum last frame
var _spinner := 0       # host: who set it spinning
var _jam_armed := true  # host: the jam's cause cleared since the last jam
var _flung := {}        # host: peer -> seconds since their fling
var _clock := 0.0


func _ready() -> void:
	super._ready()
	NetUtil.add_sync(self, [".:angle", ".:spin_left", ".:jam_left", ".:folded"], NetUtil.SMOOTH_EVERY)


func reset() -> void:
	angle = 0.0
	spin_left = 0.0
	jam_left = 0.0
	folded = false
	_inside.clear()
	_flung.clear()
	_spinner = 0
	_jam_armed = true


## Every peer: the drum (glass sides and a canopy), the wings on their post,
## and the wings' collider (solid only while jammed). Placeholders (ASSET_MANIFEST).
func build_look() -> void:
	var sides: Array = []
	for side: float in [1.0, -1.0]:
		for k in 3:
			var th := deg_to_rad(62.0 + k * 28.0) * side + (PI if side < 0.0 else 0.0)
			var c := Vector3(sin(th) * RADIUS, 1.2, cos(th) * RADIUS)
			sides.append([c, Vector3(2.0 * RADIUS * sin(deg_to_rad(14.0)), 2.4, 0.05), Basis(Vector3.UP, th)])
	boxes("Drum", sides, Color(0.75, 0.9, 1.0, 0.25), true, 45.0)  # i18n-ignore (node names)
	var cap := Arch.Buf.new(mirrored)
	cap.cylinder(Vector3(0, 2.4, 0), RADIUS + 0.1, RADIUS + 0.1, 0.3, 16, true, true)
	mesh_of("Canopy", cap, Color(0.16, 0.14, 0.12), false, 45.0)  # i18n-ignore (node names)
	var wings := Node3D.new()
	wings.name = "Wings"
	add_child(wings)
	var w := RADIUS - 0.1
	var list: Array = [[Vector3(0, 1.2, 0), Vector3(0.14, 2.4, 0.14)]]
	var body := StaticBody3D.new()
	body.name = "WingBody"
	body.collision_layer = 0
	body.collision_mask = 0
	add_child(body)
	for k in 4:
		var b := Basis(Vector3.UP, k * PI / 2.0)
		list.append([b * Vector3(w / 2.0, 1.15, 0), Vector3(w, 2.2, 0.05), b])
		var cs := CollisionShape3D.new()
		var sh := BoxShape3D.new()
		sh.size = Vector3(w, 2.2, 0.08)
		cs.shape = sh
		cs.transform = Transform3D(b, b * Vector3(w / 2.0, 1.15, 0))
		body.add_child(cs)
	boxes("WingGlass", list, Color(0.7, 0.85, 0.95, 0.35), true, 45.0, wings)
	_dress_brass(wings, w)


## Stage 5 (#355): the brass that makes it read as a bank's revolving door: a
## threshold ring, posts at the drum's openings and a banded canopy; on each
## wing a top rail, a kick plate, an outer stile and a push bar (they turn with
## it), round a brass centre post. Visual only: the rules and colliders above.
func _dress_brass(wings: Node3D, w: float) -> void:
	var brass := Arch.mat(Color(0.86, 0.66, 0.32), 0.3, 0.75)
	var drum := Arch.Buf.new(mirrored)
	drum.cylinder(Vector3(0, 0.0, 0), RADIUS + 0.08, RADIUS + 0.08, 0.025, 24, true)
	drum.cylinder(Vector3(0, 2.37, 0), RADIUS + 0.13, RADIUS + 0.13, 0.1, 24, true, true)
	for side: float in [1.0, -1.0]:
		for deg: float in [48.0, 132.0]:
			var th := deg_to_rad(deg) * side + (PI if side < 0.0 else 0.0)
			drum.cylinder(Vector3(sin(th) * RADIUS, 0.0, cos(th) * RADIUS), 0.055, 0.055, 2.4, 8)
	mesh_with("DrumBrass", drum, brass, 45.0)  # i18n-ignore (node names)
	var leaf := Arch.Buf.new(mirrored)
	leaf.cylinder(Vector3.ZERO, 0.09, 0.09, 2.4, 10)
	for k in 4:
		var b := Basis(Vector3.UP, k * PI / 2.0)
		leaf.box(b * Vector3(w / 2.0, 2.23, 0), Vector3(w, 0.06, 0.08), b)
		leaf.box(b * Vector3(w / 2.0, 0.12, 0), Vector3(w, 0.22, 0.08), b)
		leaf.box(b * Vector3(w - 0.03, 1.15, 0), Vector3(0.06, 2.2, 0.08), b)
		leaf.box(b * Vector3(w * 0.55, 1.05, 0), Vector3(w * 0.6, 0.045, 0.14), b)
	mesh_with("WingBrass", leaf, brass, 45.0, wings)  # i18n-ignore (node names)


# --- Pure rules (tested) ------------------------------------------------------------

## Which quarter (0..3) a point at flat offset `rel` (from the centre) is in,
## with the wings turned `turned` radians. Pure.
static func quarter(rel: Vector2, turned: float) -> int:
	var a := wrapf(atan2(rel.x, rel.y) - turned, 0.0, TAU)
	return mini(3, floori(a / (PI / 2.0)))


## Is `rel` (flat offset from the centre) inside the drum? Pure.
static func inside(rel: Vector2) -> bool:
	return rel.length() <= RADIUS


## Does a crowd jam it? `quarters`: each occupant's quarter; `wide`: someone
## inside carries something wide. Pure.
static func jams(quarters: Array, wide: bool) -> bool:
	if wide:
		return true
	var seen := {}
	for q in quarters:
		if seen.has(q):
			return true
		seen[q] = true
	return false


## The direction someone entering from `rel` is flung: straight out the far
## side (along `out`, away from the side they came in). Pure.
static func fling_dir(rel: Vector3, out: Vector3) -> Vector3:
	var side := signf(rel.dot(out))
	if side == 0.0:
		side = 1.0
	return -out * side


## Degrees a second it turns: spinning, jammed, someone near, or nobody. Pure.
static func speed_for(jammed: bool, spinning: bool, anyone_near: bool) -> float:
	if jammed:
		return 0.0
	if spinning:
		return SPIN_SPEED
	return TURN_SPEED if anyone_near else 0.0


# --- Host ------------------------------------------------------------------------------

func _physics_process(delta: float) -> void:
	if heist == null or not multiplayer.is_server():
		return
	_clock += delta
	spin_left = maxf(0.0, spin_left - delta)
	if jam_left > 0.0:
		jam_left = maxf(0.0, jam_left - delta)
		if jam_left <= 0.0:
			folded = false
	if not heist.is_active():
		return
	var c := global_position
	var near := false
	var quarters: Array = []
	var wide_by := 0
	var now_inside := {}
	for p in heist.get_free_players():
		var id: int = p.name.to_int()
		var rel: Vector3 = p.global_position - c
		if absf(rel.y) > 1.5:
			continue
		var flat := Vector2(rel.x, rel.z)
		if flat.length() <= NEAR:
			near = true
		if not inside(flat):
			continue
		now_inside[id] = true
		quarters.append(quarter(flat, angle))
		var item = heist.carried_item(id)
		if item != null and str(item.get("kind")) in WIDE_KINDS:
			wide_by = id
		# A sprinter sets it spinning; the next one in gets flung.
		if spin_left <= 0.0 and p.get("gait") == Footsteps.GAIT_SPRINT and jam_left <= 0.0:
			spin_left = SPIN_TIME
			_spinner = id
		elif spin_left > 0.0 and id != _spinner and not _inside.has(id) and jam_left <= 0.0:
			_fling(id, rel)
	_inside = now_inside
	# The jam: two to a quarter, or something wide.
	var jammed_now := jams(quarters, wide_by != 0)
	if jammed_now and _jam_armed and jam_left <= 0.0:
		_jam(wide_by if wide_by != 0 else int(now_inside.keys()[0]), "wide" if wide_by != 0 else "two")
		folded = wide_by != 0
	elif not jammed_now:
		_jam_armed = true
	angle = wrapf(angle + deg_to_rad(speed_for(jam_left > 0.0, spin_left > 0.0, near)) * delta, 0.0, TAU)


func _jam(by: int, why: String) -> void:
	jam_left = JAM_TIME
	spin_left = 0.0
	_jam_armed = false
	heist.make_noise(global_position, JAM_NOISE)
	print("[setpiece] the revolving door jammed (%s, %d)" % [why, by])
	heist.heist_event.emit("door_jammed", {"by": by, "why": why})


func _fling(id: int, rel: Vector3) -> void:
	if _clock - float(_flung.get(id, -INF)) < FLING_COOLDOWN or shove == null:
		return
	_flung[id] = _clock
	var dir := fling_dir(Vector3(rel.x, 0, rel.z), outward)
	shove.shove(id, dir * FLING_SPEED, FLING_TIME)
	print("[setpiece] %d flung out of the revolving door (spun by %d)" % [id, _spinner])
	heist.heist_event.emit("door_flung", {"by": _spinner, "id": id})


# --- Every peer --------------------------------------------------------------------------

func _process(delta: float) -> void:
	if _wings == null:
		_wings = get_node_or_null("Wings") as Node3D
		_wing_body = get_node_or_null("WingBody") as StaticBody3D
	# Ease towards the synced angle (it's sent a few times a second).
	var d := wrapf(angle - _shown, -PI, PI)
	var spd := deg_to_rad(SPIN_SPEED if spin_left > 0.0 else TURN_SPEED) * 1.5
	_shown = wrapf(_shown + clampf(d, -spd * delta, spd * delta) if absf(d) < 1.2 else angle, 0.0, TAU)
	var fold := 1.0 if folded else 0.0
	if _wings != null:
		_wings.rotation.y = _shown
		_wings.scale = Vector3(1.0, 1.0, lerpf(_wings.scale.z, 1.0 - 0.85 * fold, minf(1.0, delta * 6.0)))
	if _wing_body != null:
		_wing_body.rotation.y = _shown
		_wing_body.collision_layer = 1 if jam_left > 0.0 and not folded else 0
