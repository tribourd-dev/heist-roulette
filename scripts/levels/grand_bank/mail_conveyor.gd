class_name MailConveyor
extends GBSetPiece
## The mail conveyor (Grand Bank set piece 4; stage 4, #354; spec section 5):
## a belt across the mail room floor from the mail chute's foot to a flap in
## the west wall, and out into the mail cage in the alley. Bags and parcels
## lying on it ride out; so does anyone crouched on it.
##
## The price: a wall switch reverses it (anyone can flip it: a deniable lever),
## and a pile-up at the flap (PILE things within PILE_TIME) jams it with a bell
## guards hear at JAM_NOISE.
##
## The flap (MailFlap, a PushBarDoor) opens from inside only: the belt bumps it
## open for anything it carries out, and then it stays open (a shortcut back,
## like every push-bar door). From the alley it's shut.
##
## Blooper events: `conveyor_rode` (a crouched player went out the flap),
## `conveyor_reversed`, `conveyor_jammed`.
##
## Host-authoritative: the belt's direction and jam are synced; the host moves
## loot on it; each player's own peer moves its own body on it.

## The belt (unmirrored, floor points): from the chute's foot to the flap.
const FROM := Vector3(-18.0, 0, -34.0)
const TO := Vector3(-27.9, 0, -34.0)
const HALF_WIDTH := 0.55
## Past the flap: the slide down into the mail cage.
const CAGE := Vector3(-28.95, 0, -34.0)  # tight to the wall: the alley lane runs past it
const SWITCH_AT := Vector3(-16.3, 1.3, -34.7)
const SPEED := 1.6
const PILE := 3
const PILE_TIME := 1.5
const JAM_TIME := 4.0
const JAM_NOISE := 9.0
## Belt directions: OUT carries towards the flap, IN back to the chute.
const OUT := 1
const IN := -1

# Synced
var dir := OUT
var jam_left := 0.0

var flap: PushBarDoor
var _arrivals: Array[float] = []   # host: clock of each arrival at the flap
var _clock := 0.0
var _riders := {}                  # host: peer -> their x on the belt last check (unmirrored)
var _belt_mesh: MeshInstance3D


func _ready() -> void:
	super._ready()
	NetUtil.add_sync(self, [".:dir", ".:jam_left"])


func reset() -> void:
	dir = OUT
	jam_left = 0.0
	_arrivals.clear()
	_riders.clear()


func build_look() -> void:
	var mid := (FROM + TO) / 2.0
	var len := absf(FROM.x - TO.x)
	_belt_mesh = boxes("Belt", [[mid + Vector3(0, 0.03, 0), Vector3(len, 0.06, HALF_WIDTH * 2.0)]], Color(0.18, 0.18, 0.2), false, 30.0)  # i18n-ignore (node names)
	boxes("BeltSides", [[mid + Vector3(0, 0.08, HALF_WIDTH + 0.05), Vector3(len, 0.16, 0.08)],
		[mid + Vector3(0, 0.08, -HALF_WIDTH - 0.05), Vector3(len, 0.16, 0.08)],
		[Vector3((TO.x + CAGE.x) / 2.0, 0.2, TO.z), Vector3(absf(TO.x - CAGE.x), 0.06, HALF_WIDTH * 2.0)],
		[SWITCH_AT, Vector3(0.1, 0.3, 0.2)]], Color(0.45, 0.45, 0.4), false, 30.0)
	# The mail cage: a wire pen in the alley, open on its west side.
	var cage: Array = [[CAGE + Vector3(0, 0.6, 1.0), Vector3(1.6, 1.2, 0.05)], [CAGE + Vector3(0, 0.6, -1.0), Vector3(1.6, 1.2, 0.05)],
		[CAGE + Vector3(-0.8, 0.6, 0.7), Vector3(0.05, 1.2, 0.6)], [CAGE + Vector3(-0.8, 0.6, -0.7), Vector3(0.05, 1.2, 0.6)]]
	boxes("MailCage", cage, Color(0.6, 0.62, 0.65, 0.5), true, 35.0)
	var body := StaticBody3D.new()
	body.name = "MailCageBody"
	for c: Array in cage:
		var cs := CollisionShape3D.new()
		var sh := BoxShape3D.new()
		sh.size = c[1]
		cs.shape = sh
		cs.position = m(c[0])
		body.add_child(cs)
	add_child(body)
	# Stage 5 (#355): slats across the belt, hazard stripes on the rails, the
	# end drums and a switch box with a lamp. Visual only.
	var slats := Arch.Buf.new(mirrored)
	var x := TO.x + 0.25
	while x < FROM.x - 0.1:
		slats.box(Vector3(x, 0.062, FROM.z), Vector3(0.05, 0.004, HALF_WIDTH * 2.0 - 0.06))
		x += 0.5
	for end: float in [FROM.x, TO.x]:
		slats.box(Vector3(end, 0.07, FROM.z), Vector3(0.16, 0.14, HALF_WIDTH * 2.0 + 0.2))
	mesh_of("BeltSlats", slats, Color(0.08, 0.08, 0.09), false, 30.0)  # i18n-ignore (node names)
	var stripes := Arch.Buf.new(mirrored)
	x = TO.x + 0.15
	while x < FROM.x:
		for side: float in [1.0, -1.0]:
			stripes.box(Vector3(x, 0.165, FROM.z + side * (HALF_WIDTH + 0.05)), Vector3(0.2, 0.01, 0.085))
		x += 0.4
	stripes.box(SWITCH_AT + Vector3(0.06, 0.2, 0), Vector3(0.06, 0.06, 0.06))  # the switch's lamp
	mesh_of("BeltStripes", stripes, Color(0.95, 0.75, 0.1), false, 30.0)  # i18n-ignore (node names)
	target_body("conveyor_switch", "ConveyorSwitch", SWITCH_AT, Vector3(0.3, 0.45, 0.4))
	standing_sign("ConveyorSign", I18n.t("MAIL OUT"), mid + Vector3(0, 1.2, HALF_WIDTH + 0.35), 0.0, 0.0, 22)


## The flap in the west wall (an obstacle, so the level's gate list knows it).
func build_flap() -> void:
	flap = PushBarDoor.new()
	flap.inside = Vector3(-1, 0, 0) if mirrored else Vector3(1, 0, 0)
	flap.card_outside = false
	lvl._add_scripted_obstacle(flap, "mail_flap", "MailFlap", Vector3(-28.0, 0.5, -34.0), Vector3(0.12, 1.0, 1.1), Color(0.4, 0.35, 0.25))


# --- Pure (tested) ------------------------------------------------------------------

## Is floor point `p` (unmirrored) on the belt? Pure.
static func on_belt(p: Vector3) -> bool:
	return absf(p.y) < 0.6 and absf(p.z - FROM.z) <= HALF_WIDTH and p.x <= FROM.x + 0.2 and p.x >= CAGE.x


## The belt's carry (unmirrored m/s) at `p` for direction `d`: out towards
## the flap and down the slide; in, back to the chute's foot, where it stops. Pure.
static func carry(p: Vector3, d: int, jammed: bool) -> Vector3:
	if jammed or d == 0 or not on_belt(p):
		return Vector3.ZERO
	if d == IN and (p.x >= FROM.x - 0.3 or p.x < TO.x):
		return Vector3.ZERO  # at the chute's end; or outside: the slide doesn't run back up
	return Vector3(-SPEED * d, 0, 0)


## A pile-up: PILE arrivals within PILE_TIME of the last. Pure.
static func piled(arrivals: Array[float], now: float) -> bool:
	var n := 0
	for t in arrivals:
		if now - t <= PILE_TIME:
			n += 1
	return n >= PILE


# --- Interaction ----------------------------------------------------------------------

func _offer(_target: String, _peer: int) -> Dictionary:
	if dir == OUT:
		return {"prompt": "Flip the conveyor's switch", "time": 0.3, "hint": "Running out to the alley"}
	return {"prompt": "Flip the conveyor's switch", "time": 0.3, "hint": "Running back in"}


func _use(_target: String, peer: int) -> void:
	dir = IN if dir == OUT else OUT
	print("[setpiece] %d flipped the mail conveyor (%s)" % [peer, "out" if dir == OUT else "in"])
	heist.heist_event.emit("conveyor_reversed", {"by": peer, "dir": "out" if dir == OUT else "in"})


func _unm(p: Vector3) -> Vector3:
	var l := lvl.to_local(p)
	return Vector3(-l.x, l.y, l.z) if mirrored else l


func _vel(v: Vector3) -> Vector3:
	return Vector3(-v.x, v.y, v.z) if mirrored else v


# --- Host: loot on the belt, riders, the pile-up -----------------------------------------

func _physics_process(delta: float) -> void:
	_ride_own(delta)
	if not multiplayer.is_server() or heist == null:
		return
	_clock += delta
	if jam_left > 0.0:
		jam_left = maxf(0.0, jam_left - delta)
		return
	if not heist.is_active():
		return
	for b in lvl.bags:
		if not is_instance_valid(b) or int(b.carried_by) != 0 or b.flying or b.locked or b.secured:
			continue
		var u: Vector3 = _unm(b.global_position)
		var v := carry(u - Vector3(0, 0.25, 0), dir, false)
		if v == Vector3.ZERO:
			continue
		var nu := u + v * delta
		if dir == OUT and u.x > TO.x and nu.x <= TO.x:
			_arrive(str(b.name))
		if nu.x <= CAGE.x + 0.3:
			nu.x = CAGE.x + randf_range(-0.5, 0.3)
			nu.z = CAGE.z + randf_range(-0.7, 0.7)
		b.global_position = lvl.to_global(Vector3(-nu.x, nu.y, nu.z) if mirrored else nu)
	# Riders: crouched players reaching the flap.
	var now := {}
	for p in heist.get_free_players():
		var id: int = p.name.to_int()
		var u: Vector3 = _unm(p.global_position)
		if p.get("crouching") != true or not on_belt(u) or dir != OUT:
			continue
		now[id] = u.x
		if u.x <= TO.x + 1.5 and flap != null and not flap.open:
			flap._open()
		if u.x <= TO.x and float(_riders.get(id, -INF)) > TO.x:
			print("[setpiece] %d rode the mail conveyor out" % id)
			heist.heist_event.emit("conveyor_rode", {"by": id})
	_riders = now


func _arrive(what: String) -> void:
	if flap != null and not flap.open:
		flap._open()
	_arrivals.append(_clock)
	while _arrivals.size() > 8:
		_arrivals.remove_at(0)
	if piled(_arrivals, _clock):
		_arrivals.clear()
		jam_left = JAM_TIME
		heist.make_noise(lvl.to_global(lvl._m(TO)), JAM_NOISE)
		print("[setpiece] the mail conveyor jammed at the flap (%s)" % what)
		heist.heist_event.emit("conveyor_jammed", {"what": what})


## Every peer: my own body rides the belt while I'm crouched on it.
func _ride_own(delta: float) -> void:
	if heist == null or not heist.is_active() or jam_left > 0.0:
		return
	var me: Node3D = heist.get_player(multiplayer.get_unique_id())
	if me == null or not me.is_multiplayer_authority() or me.get("crouching") != true:
		return
	var u: Vector3 = _unm(me.global_position)
	var v := carry(u, dir, false)
	if v != Vector3.ZERO and shove != null:
		shove._move(me as CharacterBody3D, _vel(v) * delta)

