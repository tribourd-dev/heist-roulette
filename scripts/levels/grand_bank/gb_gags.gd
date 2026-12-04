class_name GBGags
extends GBSetPiece
## The Grand Bank's smaller gags (stage 4, #354; spec section 5, "Smaller
## gags"): props and a rule each, in one script (the spec gives them none of
## their own).
## - The metal detector (security lobby): walk through it carrying a tool and
##   it beeps (DETECTOR_NOISE). Throw the tool round it to a friend instead.
## - The ATM (ATM lobby): thump it. One time in three it pays out $200 (three
##   times at most), otherwise it chirps.
## - The boardroom table: long and solid, a run-up for a jump at the front
##   terrace door.
## - The grand piano (executive lounge): play a note (PIANO_NOISE).
## - The rolling archive stacks (archives, B1): crank an aisle shut on
##   yourself and nobody sees you in it.
## - The laundry cart (laundry, B1): climb in and nobody sees you while you
##   stay put.
##
## Blooper events: `detector_beep`, `atm_thumped` {paid}, `piano_played`,
## `stacks_cranked`, `laundry_hid`.
##
## Host-authoritative: the stacks, the ATM's payouts and who is in the cart are
## synced; hiding is read by guards' sight on every peer (spot_reach).

const B1 := -3.7
const TWO := 7.4
## The detector's arch (unmirrored floor point): across the security lobby's passage.
const DETECTOR := Vector3(20.0, 0, -15.0)
const DETECTOR_HALF := Vector2(0.35, 0.6)
const DETECTOR_NOISE := 6.0
## The ATM, against the ATM lobby's west wall, facing east.
const ATM := Vector3(-15.65, 0, -3.0)
const ATM_PAYOUTS := 3
const ATM_VALUE := 200
const ATM_NOISE := 3.0
const ATM_TIME := 0.5
## The boardroom table (centre, size): pointing at the front terrace door
## (z -4), south of the way across the room (z -12).
const TABLE := [Vector3(-16.0, TWO + 0.39, -7.8), Vector3(1.4, 0.78, 4.0)]
## The grand piano in the executive lounge.
const PIANO := Vector3(5.0, TWO, -27.0)
const PIANO_NOISE := 8.0
## The archive stacks: a fixed unit and a rolling one (unmirrored, B1); the
## aisle between them closes to AISLE_SHUT wide.
const STACK_X := Vector2(2.0, 8.0)
const STACK_FIXED_Z := -15.0
const STACK_OPEN_Z := -11.2
const STACK_SHUT_Z := -13.3
const STACK_DEPTH := 0.8
const STACK_H := 2.2
const CRANK_TIME := 1.2
## The laundry cart.
const CART := Vector3(-6.0, B1, -38.5)
const CART_REACH := 0.7

# Synced
var stacks_shut := false
var atm_paid := 0
var in_cart := PackedInt32Array()

var atm_bags: Array = []
var _stack_body: Node3D
var _stack_t := 0.0                # every peer: 0 open .. 1 shut
var _detected := {}                # host: peer -> true while in the arch


func _ready() -> void:
	super._ready()
	NetUtil.add_sync(self, [".:stacks_shut", ".:atm_paid", ".:in_cart"])


func reset() -> void:
	stacks_shut = false
	atm_paid = 0
	in_cart = PackedInt32Array()
	_detected.clear()


func build_look() -> void:
	# The metal detector: an arch, and a pair of velvet ropes (walk-through).
	boxes("Detector", [[DETECTOR + Vector3(0, 1.1, -0.65), Vector3(0.3, 2.2, 0.12)], [DETECTOR + Vector3(0, 1.1, 0.65), Vector3(0.3, 2.2, 0.12)],  # i18n-ignore (node names)
		[DETECTOR + Vector3(0, 2.25, 0), Vector3(0.3, 0.2, 1.42)]], Color(0.7, 0.72, 0.75), false, 30.0)
	standing_sign("DetectorSign", I18n.t("METAL DETECTOR"), DETECTOR + Vector3(0, 2.46, 0), 2.35, PI / 2.0, 18)
	# The ATM: solid, thumpable.
	target_body("atm", "ATMBody", ATM + Vector3(0, 0.8, 0), Vector3(0.6, 1.6, 0.8), true)
	boxes("ATMLook", [[ATM + Vector3(0, 0.8, 0), Vector3(0.6, 1.6, 0.8)], [ATM + Vector3(0.31, 1.15, 0), Vector3(0.04, 0.35, 0.5)]],
		Color(0.3, 0.45, 0.55), false, 25.0)
	flat_sign("ATMSign", I18n.t("ATM"), ATM + Vector3(0.3, 1.47, 0), PI / 2.0, 22, Color(0.95, 0.95, 0.9), Color(0.12, 0.3, 0.45))
	# The boardroom table.
	var table := StaticBody3D.new()
	table.name = "BoardroomTable"
	table.position = m(TABLE[0])
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = TABLE[1]
	cs.shape = sh
	table.add_child(cs)
	add_child(table)
	boxes("TableLook", [[TABLE[0], TABLE[1]]], Color(0.35, 0.2, 0.1), false, 30.0)
	# The grand piano.
	target_body("piano", "Piano", PIANO + Vector3(0, 0.5, 0), Vector3(1.5, 1.0, 1.9), true)  # i18n-ignore (node names)
	boxes("PianoLook", [[PIANO + Vector3(0, 0.55, 0), Vector3(1.5, 0.35, 1.9)], [PIANO + Vector3(0, 0.2, 0.7), Vector3(0.1, 0.4, 0.1)],
		[PIANO + Vector3(0.6, 0.2, -0.7), Vector3(0.1, 0.4, 0.1)], [PIANO + Vector3(-0.6, 0.2, -0.7), Vector3(0.1, 0.4, 0.1)],
		[PIANO + Vector3(0, 0.75, 0.95), Vector3(1.4, 0.05, 0.2)]], Color(0.08, 0.08, 0.09), false, 25.0)
	# The archive stacks.
	var len := STACK_X.y - STACK_X.x
	var mid := (STACK_X.x + STACK_X.y) / 2.0
	var fixed := StaticBody3D.new()
	fixed.name = "StackFixed"
	_box_shape(fixed, Vector3(mid, B1 + STACK_H / 2.0, STACK_FIXED_Z), Vector3(len, STACK_H, STACK_DEPTH))
	add_child(fixed)
	boxes("StackFixedLook", [[Vector3(mid, B1 + STACK_H / 2.0, STACK_FIXED_Z), Vector3(len, STACK_H, STACK_DEPTH)]], Color(0.4, 0.42, 0.38), false, 30.0)
	var rolling := StaticBody3D.new()
	rolling.name = "StackRolling"
	_box_shape(rolling, Vector3(0, STACK_H / 2.0, 0), Vector3(len, STACK_H, STACK_DEPTH))
	rolling.position = m(Vector3(mid, B1, STACK_OPEN_Z))
	add_child(rolling)
	boxes("StackRollingLook", [[Vector3(0, STACK_H / 2.0, 0), Vector3(len, STACK_H, STACK_DEPTH)],
		[Vector3(-len / 2.0 - 0.1, 1.0, 0), Vector3(0.12, 0.5, 0.12)]], Color(0.45, 0.47, 0.42), false, 30.0, rolling)
	_stack_body = rolling
	target_body("stacks_crank", "StacksCrank", Vector3(STACK_X.x - 0.3, B1 + 1.0, (STACK_FIXED_Z + STACK_OPEN_Z) / 2.0), Vector3(0.6, 1.0, 2.0))
	# The laundry cart (walk-in: you climb into it).
	target_body("laundry_cart", "LaundryCart", CART + Vector3(0, 0.45, 0), Vector3(1.0, 0.9, 0.7))
	boxes("CartLook", [[CART + Vector3(0, 0.1, 0), Vector3(1.0, 0.06, 0.7)], [CART + Vector3(0, 0.5, 0.34), Vector3(1.0, 0.8, 0.03)],
		[CART + Vector3(0, 0.5, -0.34), Vector3(1.0, 0.8, 0.03)], [CART + Vector3(0.49, 0.5, 0), Vector3(0.03, 0.8, 0.7)],
		[CART + Vector3(-0.49, 0.5, 0), Vector3(0.03, 0.8, 0.7)]], Color(0.75, 0.75, 0.68), false, 25.0)


func _box_shape(body: StaticBody3D, at: Vector3, size: Vector3) -> void:
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = size
	cs.shape = sh
	cs.position = m(at)
	body.add_child(cs)


## The ATM's payouts: locked $200 bags inside it (built with the loot).
func add_atm_cash() -> void:
	for i in ATM_PAYOUTS:
		atm_bags.append(lvl._add_loot("ATMCash%d" % (i + 1), ATM + Vector3(-0.15, 0.45, 0), ATM_VALUE, "petty", true, true))


# --- Pure (tested) ------------------------------------------------------------------------------

## Is floor point `p` (unmirrored) in the detector's arch? Pure.
static func in_arch(p: Vector3) -> bool:
	return absf(p.y) < 1.0 and absf(p.x - DETECTOR.x) <= DETECTOR_HALF.x and absf(p.z - DETECTOR.z) <= DETECTOR_HALF.y


## Does a thump pay? A roll 0..1, and how many times it has paid. Pure.
static func atm_pays(roll: float, paid: int) -> bool:
	return paid < ATM_PAYOUTS and roll < 1.0 / 3.0


## Is floor point `p` (unmirrored) in the shut aisle? Pure.
static func in_aisle(p: Vector3, shut: bool) -> bool:
	return shut and absf(p.y - B1) < 1.5 and p.x >= STACK_X.x and p.x <= STACK_X.y \
		and p.z > STACK_FIXED_Z + STACK_DEPTH / 2.0 and p.z < STACK_SHUT_Z - STACK_DEPTH / 2.0


## Would the rolling stack, closing, run into someone at `p` (unmirrored)? Pure.
static func in_stack_path(p: Vector3) -> bool:
	return absf(p.y - B1) < 1.5 and p.x >= STACK_X.x - 0.3 and p.x <= STACK_X.y + 0.3 \
		and p.z >= STACK_SHUT_Z - STACK_DEPTH / 2.0 - 0.3 and p.z <= STACK_OPEN_Z + STACK_DEPTH / 2.0


func _unm(p: Vector3) -> Vector3:
	var l := lvl.to_local(p)
	return Vector3(-l.x, l.y, l.z) if mirrored else l


## Every peer (spot_reach): is `peer` out of sight in the cart or a shut aisle?
func hidden(peer: int) -> bool:
	if peer in in_cart:
		return true
	var p: Node3D = heist.get_player(peer) if heist != null else null
	return p != null and in_aisle(_unm(p.global_position), stacks_shut)


# --- Interaction ------------------------------------------------------------------------------------

func _offer(target: String, peer: int) -> Dictionary:
	match target:
		"atm":
			return {"prompt": "Thump the ATM", "time": ATM_TIME, "hint": "It sometimes pays"}
		"piano":
			return {"prompt": "Play the grand piano", "time": 0.3, "hint": "Everyone will hear"}
		"stacks_crank":
			if stacks_shut:
				return {"prompt": "Crank the stacks open", "time": CRANK_TIME}
			return {"prompt": "Crank the aisle shut", "time": CRANK_TIME, "hint": "Whoever's in the aisle is hidden"}
		"laundry_cart":
			if peer in in_cart:
				return {"prompt": "Climb out of the laundry cart", "time": 0.3}
			if heist.carried_item(peer) != null and heist.carrying_heavy(peer):
				return {"prompt": "Hands full: put it down first", "time": 0.0, "info_only": true}
			return {"prompt": "Climb into the laundry cart", "time": 0.6, "hint": "Nobody looks in a laundry cart"}
	return {}


func _reach(target: String) -> float:
	return 2.5 if target == "laundry_cart" else INTERACT_RANGE


func _use(target: String, peer: int) -> void:
	match target:
		"atm":
			var pays := atm_pays(randf(), atm_paid)
			if pays and atm_paid < atm_bags.size():
				var b = atm_bags[atm_paid]
				b.locked = false
				b.global_position = lvl.to_global(lvl._m(ATM + Vector3(0.7, 0.25, 0)))
				atm_paid += 1
			else:
				heist.make_noise(lvl.to_global(lvl._m(ATM)), ATM_NOISE)
			print("[setpiece] %d thumped the ATM: %s" % [peer, "paid" if pays else "chirp"])
			heist.heist_event.emit("atm_thumped", {"by": peer, "paid": pays})
		"piano":
			heist.make_noise(lvl.to_global(lvl._m(PIANO)), PIANO_NOISE)
			heist.heist_event.emit("piano_played", {"by": peer})
		"stacks_crank":
			if not stacks_shut:
				for p in heist.get_players():
					if in_stack_path(_unm(p.global_position)):
						return  # someone's in the way: it won't close on them
			stacks_shut = not stacks_shut
			print("[setpiece] %d cranked the archive stacks %s" % [peer, "shut" if stacks_shut else "open"])
			heist.heist_event.emit("stacks_cranked", {"by": peer, "shut": stacks_shut})
		"laundry_cart":
			var c := in_cart.duplicate()
			if peer in c:
				c.remove_at(c.find(peer))
			else:
				c.append(peer)
				if shove != null:
					shove.place(peer, lvl.to_global(lvl._m(CART + Vector3(0, 0.3, 0))))
				heist.heist_event.emit("laundry_hid", {"by": peer})
			in_cart = c


# --- Host: the detector, the cart ---------------------------------------------------------------------

func _physics_process(_delta: float) -> void:
	if not multiplayer.is_server() or heist == null or not heist.is_active():
		return
	for p in heist.get_free_players():
		var id: int = p.name.to_int()
		var inside: bool = in_arch(_unm(p.global_position))
		var tool: String = heist.carried_tool(id)
		if inside and not _detected.has(id) and tool != "":
			heist.make_noise(lvl.to_global(lvl._m(DETECTOR)), DETECTOR_NOISE)
			print("[setpiece] the metal detector beeped at %d's %s" % [id, tool])
			heist.heist_event.emit("detector_beep", {"by": id, "tool": tool})
		if inside:
			_detected[id] = true
		else:
			_detected.erase(id)
	if in_cart.is_empty():
		return
	var keep := PackedInt32Array()
	for id in in_cart:
		var p: Node3D = heist.get_player(id)
		if p != null and heist.can_act(id) and near(p.global_position, lvl.to_global(lvl._m(CART)), CART_REACH):
			keep.append(id)
	if keep.size() != in_cart.size():
		in_cart = keep


# --- Every peer: the stack rolls --------------------------------------------------------------------------

func _process(delta: float) -> void:
	_stack_t = move_toward(_stack_t, 1.0 if stacks_shut else 0.0, delta / 1.2)
	if _stack_body != null:
		var mid := (STACK_X.x + STACK_X.y) / 2.0
		_stack_body.position = m(Vector3(mid, B1, lerpf(STACK_OPEN_Z, STACK_SHUT_Z, _stack_t)))
