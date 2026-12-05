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

## Where the crew stands once it is past each layer: [storey, room code]. The
## staff side (1) is the tellers' line and the staff rooms behind it; the
## checkpoint (2) is behind you in the coal store (the tunnel's end) or on the
## vault level; the time lock (3) in the gate hall or the box room beyond it;
## the vault door (4) in the vault.
const LAYER_BEYOND := {
	1: [[0, "TLR"], [0, "COR"], [0, "LOK"], [0, "BRK"], [0, "CSH"], [0, "ANT"], [0, "STE"]],
	2: [[-1, "CST"], [-2, "VLB"], [-2, "SST2"]],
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
	record(passed_layers(lvl.mirrored, at))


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
