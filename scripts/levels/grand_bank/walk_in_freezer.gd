class_name WalkInFreezer
extends GBSetPiece
## The walk-in freezer (Grand Bank set piece 11; stage 4, #354; spec section
## 5): the cold store (CLD, B1), whose one door, from the stores, latches from
## outside. It stands propped open; from outside anyone can swing it shut and
## latch it (SHUT_TIME), and unlatch it again.
## - Shut a guard in: he's out of the run (out cold, for the rules), and he
##   thumps on the door (THUMP_NOISE every THUMP_EVERY s) while it's latched.
##   After GUARD_TIME he bangs it open himself and, cross, searches the cold
##   store (vault routes #491, cold storage: roles/cld_cold.gd lures him in).
## - Shut a friend in: they shiver, their view frosts over, and someone has to
##   come and let them out. Nobody is shut in for good: after ESCAPE_TIME the
##   latch rattles loose by itself.
##
## Blooper events: `freezer_friend` {by, id}, `freezer_guard` {by, guard}.
##
## Host-authoritative: `latched` is synced; every peer swings its own door and
## frosts its own view.

const B1 := -3.7
## The door gap (unmirrored floor point; the gap runs along x).
const DOOR_AT := Vector3(-20.0, B1, -36.0)
const DOOR_W := 1.8
## The cold store (unmirrored, B1): x, z, width, depth.
const ROOM := Rect2(-28, -48, 16, 12)
const SHUT_TIME := 1.0
const OPEN_TIME := 0.6
const THUMP_NOISE := 4.0
const THUMP_EVERY := 4.0
const ESCAPE_TIME := 45.0
## A guard shut in bangs the door open after this long (s), then investigates
## the cold store (vault routes #491; the spec's cold storage, section 3b).
const GUARD_TIME := 120.0
## Where he looks round once he's out (unmirrored floor point): the cold store.
const SEARCH_AT := Vector3(-20.0, B1, -42.0)
## How long he has to come round and start looking (s), before giving up.
const ANGRY_WAIT := 10.0
const OUT_COLD := 100000.0
## A guard let out comes round this long after the door opens (s): he was out
## of the run only while it stayed latched (QA, gb-grand: latch and unlatch
## took him out for good).
const THAW_TIME := 3.0
## The doorway the leaf swings through (m either side of the gap's line): the
## latch won't close on someone standing in it.
const DOORWAY_DEPTH := 0.7

# Synced
var latched := false

var _door: StaticBody3D
var _swing := 1.0                # every peer: 0 shut .. 1 open (propped)
var _latched_for := 0.0          # host
var _thump_t := 0.0              # host
var _frozen_guards: Array = []   # host: guards shut in this time
var _angry: Array = []           # host: guards who banged out, to start searching once they're up
var _angry_t := 0.0              # host
var _frost: ColorRect


func _ready() -> void:
	super._ready()
	NetUtil.add_sync(self, [".:latched"])


func reset() -> void:
	latched = false
	_latched_for = 0.0
	_frozen_guards.clear()
	_angry.clear()


func build_look() -> void:
	_door = StaticBody3D.new()
	_door.name = "FreezerDoor"
	_door.position = m(DOOR_AT + Vector3(-DOOR_W / 2.0, 0, 0))  # at its hinge
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = Vector3(DOOR_W, 2.3, 0.12)
	cs.shape = sh
	cs.position = m(Vector3(DOOR_W / 2.0, 1.15, 0))
	_door.add_child(cs)
	_door.collision_layer = 0
	add_child(_door)
	boxes("Leaf", [[Vector3(DOOR_W / 2.0, 1.15, 0), Vector3(DOOR_W, 2.3, 0.12)], [Vector3(DOOR_W - 0.2, 1.1, -0.1), Vector3(0.1, 0.3, 0.08)]],  # i18n-ignore (node names)
		Color(0.82, 0.86, 0.9), false, 50.0, _door)
	# The polish pass: a cold-room door, not a plain slab. Embossed panels, a
	# rubber gasket, big hinges, a lever latch both sides; a frosted frame, a
	# hazard-striped kick plate and a dial thermometer reading far too cold.
	var panels: Array = []
	for side in [-1.0, 1.0]:
		for y in [0.62, 1.68]:
			panels.append([Vector3(DOOR_W / 2.0, y, side * 0.068), Vector3(DOOR_W - 0.36, 0.82, 0.016)])
	boxes("LeafPanels", panels, Color(0.7, 0.75, 0.8), false, 50.0, _door)  # i18n-ignore (node names)
	var dark: Array = [[Vector3(0.02, 1.15, 0), Vector3(0.04, 2.3, 0.14)], [Vector3(DOOR_W - 0.02, 1.15, 0), Vector3(0.04, 2.3, 0.14)]]
	for y in [0.4, 1.9]:
		dark.append([Vector3(0.06, y, 0), Vector3(0.2, 0.16, 0.18)])  # the hinges
	for side in [-1.0, 1.0]:
		dark.append([Vector3(DOOR_W - 0.32, 1.12, side * 0.11), Vector3(0.36, 0.06, 0.06)])  # the levers
		dark.append([Vector3(DOOR_W - 0.16, 1.12, side * 0.08), Vector3(0.08, 0.12, 0.04)])
	boxes("LeafGasket", dark, Color(0.12, 0.13, 0.14), false, 50.0, _door)  # i18n-ignore (node names)
	var stripes: Array = []
	for i in 6:
		stripes.append([Vector3(0.15 + i * 0.3, 0.12, 0.07), Vector3(0.14, 0.2, 0.01), Basis(Vector3.BACK, 0.6)])
	boxes("LeafKick", stripes, Color(0.95, 0.75, 0.1), false, 50.0, _door)  # i18n-ignore (node names)
	# The frame and its frost (outside the doorway's width: nothing to walk into).
	var frame: Array = []
	for x in [-DOOR_W / 2.0 - 0.07, DOOR_W / 2.0 + 0.07]:
		frame.append([DOOR_AT + Vector3(x, 1.22, 0), Vector3(0.12, 2.44, 0.34)])
	frame.append([DOOR_AT + Vector3(0, 2.5, 0), Vector3(DOOR_W + 0.26, 0.14, 0.34)])
	boxes("FreezerFrame", frame, Color(0.86, 0.9, 0.94), false, 50.0)  # i18n-ignore (node names)
	var frost: Array = []
	for i in 7:
		var x := -DOOR_W / 2.0 - 0.07 + (DOOR_W + 0.14) * (i % 2)
		frost.append([DOOR_AT + Vector3(x, 0.3 + i * 0.32, 0.18), Vector3(0.14, 0.12 + 0.05 * (i % 3), 0.02)])
	frost.append([DOOR_AT + Vector3(0, 2.58, 0.18), Vector3(DOOR_W + 0.2, 0.05, 0.03)])
	boxes("FreezerFrost", frost, Color(0.92, 0.97, 1.0), false, 50.0)  # i18n-ignore (node names)
	boxes("FreezerDial", [[DOOR_AT + Vector3(DOOR_W / 2.0 + 0.4, 1.6, 0.2), Vector3(0.22, 0.22, 0.04)]], Color(0.95, 0.95, 0.92), false, 30.0)  # i18n-ignore (node names)
	boxes("FreezerNeedle", [[DOOR_AT + Vector3(DOOR_W / 2.0 + 0.36, 1.62, 0.225), Vector3(0.08, 0.012, 0.01), Basis(Vector3.BACK, -0.9)]], Color(0.8, 0.1, 0.1), false, 30.0)  # i18n-ignore (node names)
	target_body("freezer_latch", "FreezerLatch", DOOR_AT + Vector3(0, 1.2, -0.25), Vector3(DOOR_W, 2.0, 0.3))
	target_body("freezer_inside", "FreezerInside", DOOR_AT + Vector3(0, 1.2, 0.25), Vector3(DOOR_W, 2.0, 0.3))
	flat_sign("FreezerSign", I18n.t("WALK-IN FREEZER"), DOOR_AT + Vector3(0, 2.5, Level.WALL_T / 2.0), 0.0, 22, Color(0.1, 0.2, 0.35), Color(0.8, 0.92, 1.0))
	flat_sign("FreezerSignOut", I18n.t("WALK-IN FREEZER"), DOOR_AT + Vector3(0, 2.5, -Level.WALL_T / 2.0), PI, 22, Color(0.1, 0.2, 0.35), Color(0.8, 0.92, 1.0))


# --- Pure (tested) ---------------------------------------------------------------------------

## Is floor point `p` (unmirrored, level space) inside the cold store? Pure.
static func inside(p: Vector3) -> bool:
	return absf(p.y - B1) < 1.8 and ROOM.has_point(Vector2(p.x, p.z))


## Does the latch rattle loose? A player shut in for `secs`. Pure.
static func rattles_loose(friend_inside: bool, secs: float) -> bool:
	return friend_inside and secs >= ESCAPE_TIME


func _unm(p: Vector3) -> Vector3:
	var l := lvl.to_local(p)
	return Vector3(-l.x, l.y, l.z) if mirrored else l


## Is floor point `p` (unmirrored, level space) in the doorway, where the
## leaf would close on it? Pure.
static func in_doorway(p: Vector3) -> bool:
	return absf(p.y - B1) < 1.8 and absf(p.x - DOOR_AT.x) <= DOOR_W / 2.0 + 0.3 and absf(p.z - DOOR_AT.z) <= DOORWAY_DEPTH


func _doorway_blocked() -> bool:
	for p in heist.get_players():
		if in_doorway(_unm(p.global_position)):
			return true
	return false


## Every peer: is `peer`'s player shut in?
func shut_in(peer: int) -> bool:
	var p: Node3D = heist.get_player(peer) if heist != null else null
	return latched and p != null and inside(_unm(p.global_position))


# --- Interaction -------------------------------------------------------------------------------

func _offer(target: String, peer: int) -> Dictionary:
	var p: Node3D = heist.get_player(peer)
	var in_here: bool = p != null and inside(_unm(p.global_position))
	if in_here or target == "freezer_inside":
		if in_here and latched:
			return {"prompt": "Latched from outside! Bang on the door and wait", "time": 0.0, "info_only": true}
		return {}
	if latched:
		return {"prompt": "Unlatch the freezer", "time": OPEN_TIME}
	if _doorway_blocked():
		return {"prompt": "Someone's in the doorway", "time": 0.0, "info_only": true}
	return {"prompt": "Shut and latch the freezer", "time": SHUT_TIME, "hint": "Whoever is inside stays inside"}


func _use(_target: String, peer: int) -> void:
	if latched:
		latched = false
		_thaw()
		print("[setpiece] %d unlatched the freezer" % peer)
		return
	if _doorway_blocked():
		return
	latched = true
	_latched_for = 0.0
	_thump_t = 0.0
	for p in heist.get_free_players():
		var id: int = p.name.to_int()
		if inside(_unm(p.global_position)):
			print("[setpiece] %d shut %d in the freezer" % [peer, id])
			heist.heist_event.emit("freezer_friend", {"by": peer, "id": id})
	for g in heist.get_guards():
		if is_instance_valid(g) and not g.is_out() and inside(_unm(g.global_position)):
			g.knock_out(OUT_COLD)  # shut in the cold: out of the run
			_frozen_guards.append(g)
			print("[setpiece] %d shut %s in the freezer" % [peer, g.name])
			heist.heist_event.emit("freezer_guard", {"by": peer, "guard": str(g.name)})
	print("[setpiece] %d latched the freezer" % peer)


# --- Host: thumping, the latch rattling loose --------------------------------------------------

func _physics_process(delta: float) -> void:
	if not multiplayer.is_server() or heist == null or not heist.is_active():
		return
	_step_angry(delta)
	if not latched:
		return
	_latched_for += delta
	_thump_t -= delta
	if _thump_t <= 0.0 and not _frozen_guards.is_empty():
		_thump_t = THUMP_EVERY
		heist.make_noise(lvl.to_global(lvl._m(DOOR_AT)), THUMP_NOISE)
	var friend := false
	for p in heist.get_players():
		if inside(_unm(p.global_position)):
			friend = true
	if rattles_loose(friend, _latched_for):
		latched = false
		_thaw()
		print("[setpiece] the freezer's latch rattled loose")
	elif not _frozen_guards.is_empty() and _latched_for >= GUARD_TIME:
		bang_out()


## Host: a guard shut in GUARD_TIME bangs the door open; once he's up, he
## searches the cold store.
func bang_out() -> void:
	latched = false
	_angry = _frozen_guards.duplicate()
	_angry_t = ANGRY_WAIT
	for g in _angry:
		if is_instance_valid(g):
			print("[setpiece] %s banged the freezer open" % g.name)
			heist.heist_event.emit("freezer_banged_out", {"guard": str(g.name)})
	_thaw()


## Host: the guards who banged out start searching as soon as they're up.
func _step_angry(delta: float) -> void:
	if _angry.is_empty():
		return
	_angry_t -= delta
	for g in _angry.duplicate():
		if not is_instance_valid(g) or _angry_t <= 0.0:
			_angry.erase(g)
		elif not g.is_out():
			g.investigate(lvl.to_global(lvl._m(SEARCH_AT)))
			_angry.erase(g)


## Host: the door's open again: whoever was shut in comes round, shivering.
func _thaw() -> void:
	for g in _frozen_guards:
		if is_instance_valid(g) and g.down_left > THAW_TIME:
			g.down_left = THAW_TIME
	_frozen_guards.clear()


# --- Every peer: the door swings, a frosty view ---------------------------------------------------

func _process(delta: float) -> void:
	_swing = move_toward(_swing, 0.0 if latched else 1.0, delta / 0.5)
	if _door != null:
		_door.rotation.y = deg_to_rad(95.0) * _swing * (-1.0 if mirrored else 1.0)
		_door.collision_layer = 1 if _swing < 0.05 else 0
	if heist == null or DisplayServer.get_name() == "headless":
		return
	var cold := shut_in(multiplayer.get_unique_id())
	if cold and _frost == null:
		var layer := CanvasLayer.new()
		layer.name = "Frost"
		layer.layer = 5
		_frost = ColorRect.new()
		_frost.color = Color(0.75, 0.9, 1.0, 0.0)
		_frost.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_frost.set_anchors_preset(Control.PRESET_FULL_RECT)
		layer.add_child(_frost)
		add_child(layer)
	if _frost != null:
		_frost.color.a = move_toward(_frost.color.a, 0.45 if cold else 0.0, delta * 0.15)
