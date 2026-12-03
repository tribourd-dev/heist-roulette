class_name GBPigeons
extends Node3D
## The pigeons of Pigeon Court (Grand Bank stage 3, #353; silhouette addendum,
## "Pigeon Court": the court's joke). A small flock pecks about the court.
## Anyone who runs through it (faster than a walk) puts them up: a flapping
## cloud everyone at the windows sees, and a noise at the guards' hearing
## radius (heist.make_noise), like a slammed door. Walk or creep through and
## they only shuffle. They settle back after SETTLE_TIME.
##
## A game abstraction: a few boxes and a noise. Host-authoritative: the host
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

var heist: Node
var mirrored := false

# Synced: seconds since they went up (negative: on the ground).
var flying := -1.0

var _birds: Array[Node3D] = []
var _homes: Array[Vector3] = []
var _last := {}  # host: peer -> [position, seconds] for speed


func _ready() -> void:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.55, 0.56, 0.6)
	var rng := RandomNumberGenerator.new()
	rng.seed = 404
	for i in FLOCK:
		var b := MeshInstance3D.new()
		var m := BoxMesh.new()
		m.size = Vector3(0.18, 0.16, 0.3)
		m.material = mat
		b.mesh = m
		b.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var at := Vector3(COURT.position.x + 0.8 + rng.randf() * (COURT.size.x - 1.6), 0.08, COURT.position.y + 0.8 + rng.randf() * (COURT.size.y - 1.6))
		if mirrored:
			at.x = -at.x
		b.position = at
		add_child(b)
		_birds.append(b)
		_homes.append(at)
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


## Every peer: the flight, from `flying`.
func _process(_delta: float) -> void:
	for i in _birds.size():
		var home := _homes[i]
		if flying < 0.0:
			_birds[i].position = home
			_birds[i].visible = true
			continue
		var t := clampf(flying / FLY_TIME, 0.0, 1.0)
		var swirl := Vector3(cos(flying * 4.0 + i), 0, sin(flying * 4.0 + i)) * 1.2 * t
		_birds[i].position = home + swirl + Vector3(0, t * 13.0, 0)
		_birds[i].visible = flying < FLY_TIME + 0.2
		_birds[i].rotation.z = sin(flying * 30.0 + i) * 0.6  # flapping
