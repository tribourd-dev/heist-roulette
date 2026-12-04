class_name GBVaultDoor
extends Obstacle
## The vault door (Grand Bank layer 5, B2 (0, -24); stage 2, #352): the round
## door between the rotunda and the vault. Two steps, as in the spec:
##
## 1. Unlock it. Tonight's lock is the layout's "vault_lock" choice:
##    - "dial": a combination, cracked by ear (VaultDial, a Safe: SafeEar);
##      the branch manager knows it (open_by_keyholder; his NPC is stage 3's);
##    - "thermal": a thermal lock the drill burns through (VaultThermalLock,
##      DrillHeat: the heat meter);
##    - "keys": two keyholes turned together (VaultKeyhole): the president's
##      key and the cabinet's.
## 2. Turn the wheel (VaultWheel): two handles 2.4 m apart. Both held: the door
##    swings in TWO_TIME. One person alone: SOLO_TIME, and it clanks
##    (CLANK_RADIUS every CLANK_EVERY s). Progress is kept if they let go.
##
## From inside the vault (the spur's drill wall comes out there) a lever opens
## it at once: nobody is ever shut in. Open, it stays open.
##
## The swing (stage 4, #354, set piece 5): the door sweeps a SWEEP-metre arc
## into the vault and shoves whoever stands in it (`door_bonk`; GBShove).
##
## Host-authoritative: `unlocked`, `wheel` (0..1) and `turning` (who holds
## which handle) are synced for the prompts.

const TWO_TIME := 4.0
const SOLO_TIME := 12.0
const CLANK_RADIUS := 12.0
const CLANK_EVERY := 1.5
const RELEASE_TIME := 0.6
const WHEEL_REACH := 2.0
const SWEEP := 3.0
const SWEEP_SPEED := 6.0
const SWEEP_TIME := 0.4

## "dial", "thermal" or "keys".
var lock := "dial"
## Unit vector from the door into the vault (level space).
var inside := Vector3(0, 0, 1)
## The two wheel handles (VaultWheel).
var handles: Array[Node3D] = []
## What a keyholder's prompts call it.
var lock_name := "vault door"

# Synced
var unlocked := false
var wheel := 0.0
## peer id -> handle interact id, for everyone holding a handle now.
var turning := {}
var wheel_visual: Node3D
var face_bolts: Array[MeshInstance3D] = []
var lock_lamps: Array[MeshInstance3D] = []

var _clank_t := 0.0


func _ready() -> void:
	super._ready()
	NetUtil.add_sync(self, [".:unlocked", ".:wheel", ".:turning"])


func reset() -> void:
	super.reset()
	unlocked = false
	wheel = 0.0
	turning = {}
	_clank_t = 0.0


## Is it open? (A keyholder asks: for him, "done" is unlocked.)
func is_open() -> bool:
	return open or unlocked


func _offer(peer: int) -> Dictionary:
	var p: Node3D = heist.get_player(peer)
	if p != null and PushBarDoor.from_inside(global_position, inside, p.global_position):
		return {"prompt": "Pull the inside release", "time": RELEASE_TIME}
	if unlocked:
		return {"prompt": "Unlocked: turn the wheel (two handles)", "time": 0.0, "info_only": true}
	return {"prompt": lock_text(lock), "time": 0.0, "info_only": true, "hint": lock_hint(lock)}


## What the door says while it's locked, by lock, and how it's beaten
## (prompts: translated where shown).
const LOCKS := {
	"dial": {"text": "The vault door: a combination lock", "hint": "Listen to the dial, or ask the branch manager"},
	"thermal": {"text": "The vault door: a thermal lock", "hint": "A thermal drill burns through it"},
	"keys": {"text": "The vault door: two keys, turned together", "hint": "The president carries one; the other is in a cabinet"},
}
const TOGETHER_TEXT := "Turning the wheel together…"
const ALONE_TEXT := "Turning the wheel alone: slow and loud (a friend on the other handle helps)"


## What the door says while it's locked. Pure.
static func lock_text(which: String) -> String:
	return LOCKS.get(which, LOCKS.dial).text


static func lock_hint(which: String) -> String:
	return LOCKS.get(which, LOCKS.dial).hint


func _use(peer: int) -> void:
	var p: Node3D = heist.get_player(peer)
	if p != null and PushBarDoor.from_inside(global_position, inside, p.global_position):
		_swing("release", peer)


## Host: tonight's lock is beaten (`why`: "dial", "drill", "keys", "keyholder").
func unlock(why: String, by := 0) -> void:
	if not multiplayer.is_server() or unlocked:
		return
	unlocked = true
	print("[heist] the vault door is unlocked (%s)" % why)
	heist.heist_event.emit("vault_unlocked", {"by": by, "how": why})


## Host: the branch manager (stage 3) knows the combination.
func open_by_keyholder(by: int) -> void:
	if lock == "dial" and heist.is_active():
		unlock("keyholder", by)


## Host: the wheel's last turn, or the inside release.
func _swing(why: String, by := 0) -> void:
	if open:
		return
	how = why
	turning = {}
	print("[heist] the vault door swings open (%s)" % why)
	heist.heist_event.emit("vault_door_opened", {"by": by, "how": why})
	if why == "wheel_solo":
		heist.heist_event.emit("wheel_solo", {"by": by})
	_open()
	_sweep(by)


## Host: the door swings through its arc: whoever stands in it is shoved out of the way.
func _sweep(by: int) -> void:
	var lvl = heist.get("level")
	var sp = lvl.get("set_pieces") if lvl != null else null
	var hinge := to_global(DoorSwing.hinge(DoorSwing._size_of(self)))
	for p in heist.get_free_players():
		if not GBShove.in_sweep(p.global_position, hinge, inside, SWEEP):
			continue
		var id: int = p.name.to_int()
		var away: Vector3 = p.global_position - hinge
		away.y = 0.0
		var dir: Vector3 = (away.normalized() + inside).normalized()
		if sp != null:
			sp.shove.shove(id, dir * SWEEP_SPEED, SWEEP_TIME)
		print("[setpiece] the vault door bonked %d" % id)
		heist.heist_event.emit("door_bonk", {"by": by, "id": id})
	for g in heist.get_guards():
		if is_instance_valid(g) and not g.is_out() and GBShove.in_sweep(g.global_position, hinge, inside, SWEEP):
			g.shake_off(hinge, 1.0, 0.8)


# --- The wheel (VaultWheel hands its holds here) ---------------------------------------

## Host: `peer` took hold of handle `handle_id`.
func grab_handle(peer: int, handle_id: String) -> void:
	if not unlocked or open:
		return
	var t := turning.duplicate()
	for k in t.keys():
		if t[k] == handle_id:
			return  # someone has that one
	t[peer] = handle_id
	turning = t


func let_go(peer: int) -> void:
	if turning.has(peer):
		var t := turning.duplicate()
		t.erase(peer)
		turning = t


## How many handles are held. Pure over `turning`.
static func hands_on(turning_now: Dictionary) -> int:
	var seen := {}
	for k in turning_now:
		seen[turning_now[k]] = true
	return seen.size()


## Seconds the whole turn takes with `hands` handles held (0: it doesn't turn). Pure.
static func turn_time(hands: int) -> float:
	if hands >= 2:
		return TWO_TIME
	return SOLO_TIME if hands == 1 else 0.0


func hold_status(peer: int) -> Dictionary:
	if not turning.has(peer):
		return {}
	var prompt := TOGETHER_TEXT if hands_on(turning) >= 2 else ALONE_TEXT
	return {"prompt": prompt, "progress": wheel}


func _physics_process(delta: float) -> void:
	if heist == null or not multiplayer.is_server() or not heist.is_active() or open or turning.is_empty():
		return
	# Anyone who walked off or got caught lets go.
	for k in turning.keys():
		var p: Node3D = heist.get_player(int(k))
		var h := _handle(str(turning[k]))
		if p == null or h == null or not heist.can_act(int(k)) or not Storey.near(p.global_position, h.global_position, WHEEL_REACH + 1.0):
			let_go(int(k))
	var hands := hands_on(turning)
	var t := turn_time(hands)
	if t <= 0.0:
		return
	wheel = minf(1.0, wheel + delta / t)
	if hands == 1:
		_clank_t -= delta
		if _clank_t <= 0.0:
			_clank_t = CLANK_EVERY
			heist.make_noise(global_position, CLANK_RADIUS)
	if wheel >= 1.0:
		var by := int(turning.keys()[0])
		_swing("wheel" if hands >= 2 else "wheel_solo", by)


func _handle(id: String) -> Node3D:
	for h in handles:
		if h.get("interact_id") == id:
			return h
	return null


## Every peer: the round door swings on its hinge.
func _process(delta: float) -> void:
	collision_layer = DoorSwing.layer_for(open)
	# The four lugs retract in opposed pairs as the wheel finishes its turn.
	var bolt_progress := 1.0 if open else wheel
	for i in face_bolts.size():
		var phase := 0.52 if i % 2 == 0 else 0.70
		var side := -1.0 if i < 2 else 1.0
		var target := side * lerpf(1.28, 1.035, smoothstep(phase, phase + 0.23, bolt_progress))
		face_bolts[i].position.x = move_toward(face_bolts[i].position.x, target, delta * 1.9)
	for lamp in lock_lamps:
		var tint := Color("#84db91") if unlocked else Color("#d9864a")
		(lamp.material_override as StandardMaterial3D).albedo_color = tint
		(lamp.material_override as StandardMaterial3D).emission = tint
	DoorSwing.step(self, open, delta)
	if is_instance_valid(wheel_visual):
		wheel_visual.rotation.z = lerpf(wheel_visual.rotation.z, wheel * TAU, 1.0 - exp(-delta * 18.0))
