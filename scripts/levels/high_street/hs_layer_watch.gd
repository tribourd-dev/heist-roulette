class_name HSLayerWatch
extends Node
## Which of the High Street Branch's vault layers the crew has got past (#608;
## spec section 3): the host checks where every player stands PASS_HZ times a
## second, and standing in a room past a layer passes it and every layer before
## it (they nest, as on the Grand Bank: GBRoomRoles.passed_layers). Once past,
## always past this heist. The prep board shows it; the route tracker skips a
## route's undone steps for a layer the crew got past some other way.
##
## Host-authoritative; `passed` is synced. Rooms are HSRooms codes, unmirrored.

const NetUtil := preload("res://scripts/net_util.gd")
const PASS_HZ := 4.0
## The bullion cage's obstacle id (built in stage 2, #604): open, the crew is past layer 5.
const CAGE_GATE := "bullion_cage"

## Where the crew stands once it is past each layer: [storey, room code]. The
## staff side (1) is the tellers' line, the staff corridor and the rooms past
## it on the way to the vault (not the break room or the lockers: a route's own
## layer-1 errands are there, and walking in to do them mustn't skip them); the
## checkpoint (2) is behind you in the vault lobby (not the staff stair's
## landing beside it: its door is stage 2's, #601; the old coal store went in
## #830, and the mine under the vault passes no layer until you're in the
## vault, which passes them all); the time lock (3) in the gate hall or the box room beyond it; the
## vault door (4) in the vault; the cage (5) once its gate is open (CAGE_GATE).
const LAYER_BEYOND := {
	1: [[0, "TLR"], [0, "COR"], [0, "CSH"], [0, "ANT"], [0, "STE"]],
	2: [[-2, "VLB"]],
	3: [[-2, "GTH"], [-2, "BOX"]],
	4: [[-2, "VLT"]],
}

var lvl: Level
var heist: Node

# Synced
var passed := PackedInt32Array()

var _acc := 0.0


static func build(level: Level) -> HSLayerWatch:
	var w := HSLayerWatch.new()
	w.name = "LayerWatch"
	w.lvl = level
	w.heist = level.heist
	level.add_child(w, true)
	return w


func _ready() -> void:
	NetUtil.add_sync(self, [".:passed"])


## Every peer, on Play again.
func reset() -> void:
	passed = PackedInt32Array()
	_acc = 0.0


func _physics_process(delta: float) -> void:
	if heist == null or lvl == null or not multiplayer.is_server() or not heist.is_active():
		return
	_acc += delta
	if _acc < 1.0 / PASS_HZ:
		return
	_acc = 0.0
	var at: Array[Vector3] = []
	for p in heist.get_players():
		at.append(lvl.to_local((p as Node3D).global_position))
	var layers := passed_layers(lvl.mirrored, at)
	var cage = lvl.obstacles.get(CAGE_GATE)
	if is_instance_valid(cage) and cage.get("open") == true:
		layers.assign([1, 2, 3, 4, 5])
	record(layers)


## Host: add `layers` to the passed set (each once, in order).
func record(layers: Array[int]) -> void:
	var out := passed.duplicate()
	for l in layers:
		if not l in out:
			out.append(l)
	if out.size() != passed.size():
		out.sort()
		passed = out
		print("[hs-layers] the crew is past layer(s) %s" % [Array(passed)])


## The layers someone standing at any of `crew` (level space) is past: the
## deepest one they reach, and every layer before it. Pure.
static func passed_layers(mirrored: bool, crew: Array[Vector3]) -> Array[int]:
	var deepest := 0
	for p in crew:
		deepest = maxi(deepest, layer_past(mirrored, p))
	var out: Array[int] = []
	for l in range(1, deepest + 1):
		out.append(l)
	return out


## The deepest layer a point (level space) is past, 0 for none. Pure.
static func layer_past(mirrored: bool, p: Vector3) -> int:
	var k := Storey.of(p.y)
	var code := HSRooms.room_at(k, -p.x if mirrored else p.x, p.z)
	var best := 0
	for layer: int in LAYER_BEYOND:
		for e: Array in LAYER_BEYOND[layer]:
			if e[0] == k and e[1] == code:
				best = maxi(best, layer)
	return best
