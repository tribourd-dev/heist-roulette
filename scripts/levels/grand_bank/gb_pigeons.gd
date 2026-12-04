class_name GBPigeons
extends Node3D
## The pigeons of Pigeon Court (Grand Bank stage 3, #353; silhouette addendum,
## "Pigeon Court": the court's joke). A small flock pecks about the court.
## Anyone who runs through it (faster than a walk) puts them up: a flapping
## cloud everyone at the windows sees, and a noise at the guards' hearing
## radius (heist.make_noise), like a slammed door. Walk or creep through and
## they only shuffle. They settle back after SETTLE_TIME.
##
## Host-authoritative: the host
## watches the players and starts the scatter; `flying` is synced and every peer
## animates the same flight from it.

const NetUtil := preload("res://scripts/net_util.gd")

## The court's floor (unmirrored), and how fast counts as running (m/s): a walk
## is 4.5, a sprint 7.
const COURT := Rect2(-20, -24, 6, 6)
const RUN_SPEED := 5.2
## The noise (m): a door forced open is 12.
const NOISE_RADIUS := 12.0
## Seconds in the air, and until they're back on the ground.
const FLY_TIME := 3.0
const SETTLE_TIME := 25.0
const FLOCK := 7
# Clear of the bins and loft, with room between adjacent folded wings.
const PERCHES := [Vector2(-18.65, -21.65), Vector2(-17.80, -21.2), Vector2(-16.85, -22.40),
	Vector2(-16.0, -21.5), Vector2(-17.15, -20.4), Vector2(-18.35, -19.55), Vector2(-16.15, -23.0)]

var heist: Node
var mirrored := false

# Synced: seconds since they went up (negative: on the ground).
var flying := -1.0

var _birds: Array[Node3D] = []
var _homes: Array[Vector3] = []
var _heads: Array[Node3D] = []
var _wings: Array[Array] = []
var _headings := PackedFloat32Array()
var _idle := 0.0
var _last := {}  # host: peer -> [position, seconds] for speed


func _ready() -> void:
	for i in FLOCK:
		var bird := Node3D.new()
		var perch: Vector2 = PERCHES[i]
		var at := Vector3(perch.x, 0.025, perch.y)
		if mirrored:
			at.x = -at.x
		bird.position = at
		add_child(bird)
		_birds.append(bird)
		_homes.append(at)
		_headings.append(float(i) * 2.4)
		# Build the flock from shared low-poly shapes so wing pivots can flap
		# independently of the head, and the network event still drives takeoff.
		_shape(bird, Vector3(0, 0.102, 0), Vector3(0.148, 0.145, 0.28), Color("#858991"))
		_shape(bird, Vector3(0, 0.085, 0.143), Vector3(0.10, 0.043, 0.12), Color("#434756"))
		var head := Node3D.new()
		bird.add_child(head)
		_heads.append(head)
		_shape(head, Vector3(0, -0.026, 0.027), Vector3(0.092, 0.10, 0.09), Color("#48736a"))
		_shape(head, Vector3.ZERO, Vector3(0.086, 0.081, 0.092), Color("#596574"))
		_shape(head, Vector3(0, -0.009, -0.054), Vector3(0.032, 0.022, 0.050), Color("#eac5a0"))
		var wings := []
		for side: float in [-1.0, 1.0]:
			_shape(head, Vector3(side * 0.034, 0.006, -0.019), Vector3(0.018, 0.018, 0.018), Color("#eab15d"))
			_shape(head, Vector3(side * 0.041, 0.006, -0.020), Vector3(0.008, 0.009, 0.009), Color("#272428"))
			_shape(bird, Vector3(side * 0.043, 0.012, -0.018), Vector3(0.027, 0.022, 0.098), Color("#be796d"))
			var wing := Node3D.new()
			wing.position = Vector3(side * 0.050, 0.125, 0.012)
			bird.add_child(wing)
			wings.append(wing)
			_shape(wing, Vector3(side * 0.085, 0, 0.043), Vector3(0.25, 0.030, 0.16), Color("#596272"))
			_shape(wing, Vector3(side * 0.136, 0.008, 0.054), Vector3(0.056, 0.018, 0.13), Color("#292d3a"))
		_wings.append(wings)
	NetUtil.add_sync(self, [".:flying"])


func reset() -> void:
	flying = -1.0
	_last.clear()


## Is `p` (level space) in the court, on its ground floor? Pure.
func in_court(p: Vector3) -> bool:
	var x := -p.x if mirrored else p.x
	return absf(p.y) < 1.5 and COURT.has_point(Vector2(x, p.z))


func _physics_process(delta: float) -> void:
	if flying >= 0.0:
		flying += delta
		if flying > SETTLE_TIME and multiplayer.is_server():
			flying = -1.0
	if heist == null or not multiplayer.is_server() or not heist.is_active():
		return
	for p: Node3D in heist.get_players():
		var id := str(p.name).to_int()
		var pos := p.global_position
		var was: Array = _last.get(id, [pos, 0.0])
		_last[id] = [pos, delta]
		var speed := Vector2(pos.x - was[0].x, pos.z - was[0].z).length() / maxf(delta, 0.001)
		if flying < 0.0 and in_court(pos) and speed >= RUN_SPEED:
			scatter(id)


## Host: up they go.
func scatter(by: int) -> void:
	if flying >= 0.0:
		return
	flying = 0.0
	var c := Vector3(COURT.get_center().x * (-1.0 if mirrored else 1.0), 1.0, COURT.get_center().y)
	heist.make_noise(c, NOISE_RADIUS)
	heist.heist_event.emit("pigeons", {"by": by})
	print("[pigeons] %d put the pigeons up" % by)


static var _shapes := {}


static func _shape(parent: Node3D, at: Vector3, size: Vector3, tint: Color) -> void:
	if not _shapes.has(tint):
		var shape := SphereMesh.new()
		shape.radial_segments = 8
		shape.rings = 4
		shape.material = Arch.mat(tint, 0.85)
		_shapes[tint] = shape
	var piece := MeshInstance3D.new()
	piece.mesh = _shapes[tint]
	piece.position = at
	piece.scale = size
	piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(piece)


## Every peer: idle birds peck out of step, then launch into the court's open
## centre. The orbit is narrower than the well even at the highest wingtip.
func _process(delta: float) -> void:
	_idle += delta
	# Fly up the east side of the well, clear of the first-floor balcony and
	# the roof plank. Bank the orbit along the length of the open shaft.
	var centre := Vector3(15.65 if mirrored else -15.65, 0, -21.35)
	for i in _birds.size():
		var bird := _birds[i]
		var home := _homes[i]
		var elapsed := flying - i * 0.085
		var airborne := flying >= 0.0 and elapsed > 0.0
		var peck := pow(maxf(0.0, sin(_idle * 3.1 + i * 1.7)), 8.0)
		if airborne:
			var t := clampf(elapsed / FLY_TIME, 0.0, 1.0)
			var phase := elapsed * 3.5 + i * TAU / FLOCK
			var orbit := centre + Vector3(cos(phase) * 0.54, 0, sin(phase) * 0.98)
			bird.position = home.lerp(orbit, smoothstep(0.0, 0.22, t)) + Vector3.UP * (t * 13.0)
			bird.rotation.y = -phase
			bird.visible = elapsed < FLY_TIME
			peck = 0.0
		else:
			bird.position = home
			bird.rotation.y = _headings[i] + sin(_idle * 0.9 + i) * 0.15
			bird.visible = true
		_heads[i].position = Vector3(0, 0.174 - peck * 0.095, -0.095 - peck * 0.026)
		_heads[i].rotation.x = -peck * 0.85
		for wing_id in 2:
			var side := -1.0 if wing_id == 0 else 1.0
			var wing: Node3D = _wings[i][wing_id]
			wing.rotation.z = side * sin(elapsed * 30.0) * 0.9 if airborne else 0.0
			wing.rotation.y = 0.0 if airborne else -side * 1.27
