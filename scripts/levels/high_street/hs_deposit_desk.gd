class_name HSDepositDesk
extends Obstacle
## The deposit hall's desk on the High Street Branch (#601; layer 2's social
## answer, HSRoomRoles' "appointment"): a customer (unmasked) books a deposit
## viewing with the clerk, a hold of BOOK_TIME while she finds the register,
## and she lets them through the checkpoint's day gate (gate.open_by). Only
## while the clerk is at work (calm, not tied, out or running) and there's no
## alarm; masked, there's nothing to book. The desk itself stays.

const BOOK_TIME := 8.0
## How far from the desk the clerk can be and still book you in (m): out on the
## street for the fire drill (#613), she can't.
const AT_DESK := 4.0
const BOOK_TEXT := "Book a deposit viewing (the clerk lets you through the checkpoint)"
## The clerk's node (HSLayers places her).
const CLERK := "DepositClerk"  # i18n-ignore (a node name)

## The checkpoint's day gate (HSDayGate).
var gate: Node3D
## The deposit hall's staff door too (HSDoors.CLERK_OPENS, #847): she lets you through both.
var doors: Array[Node3D] = []


## A customer can't act on obstacles (masks off is casing); booking a viewing is
## the one thing a customer does here.
func get_interaction(target: String, peer: int) -> Dictionary:
	if target != interact_id or heist == null or not heist.is_active() or gate == null or gate.open:
		return {}
	if not heist.is_unmasked(peer) or not booking_ok(peer):
		return {}
	return {"prompt": BOOK_TEXT, "time": BOOK_TIME}


## Can unmasked `peer` book a viewing now?
func booking_ok(peer: int) -> bool:
	if heist.is_alarm() or heist.is_cuffed(peer) or heist.is_nabbed(peer) or heist._is_tied(peer) or heist._is_held(peer):
		return false
	return clerk_at_work()


## Is the clerk here, calm and free to see a customer?
func clerk_at_work() -> bool:
	var lvl: Node = get_parent()
	if lvl == null or not "civilians" in lvl:
		return false
	for c in lvl.civilians:
		if is_instance_valid(c) and str(c.name) == CLERK:
			return c.cstate in [c.CState.IDLE, c.CState.WITNESS] and not c.is_restrained() and not c.is_out() 				and Storey.near(c.global_position, global_position, AT_DESK)
	return false


func _use(peer: int) -> void:
	print("[heist] the deposit clerk lets %d through the day gate" % peer)
	heist.heist_event.emit("deposit_viewing", {"by": peer})
	gate.open_by("appointment", peer)
	for d in doors:
		if is_instance_valid(d) and not d.open:
			d.open_by("appointment", peer)


func _process(_delta: float) -> void:
	collision_layer = 1  # a desk: it never opens
