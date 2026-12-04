class_name AppointmentGrille
extends ChainedGate
## The safe-deposit hall's grille into the archives (Grand Bank way in 2, "a
## safe-deposit appointment"; spec section 3: "the clerk (chat)"; stage 6, K42).
## A customer (unmasked) asks the clerk for their box: a hold of APPOINTMENT_TIME
## while the register is signed and the keys found, and the grille swings open
## for them. Masked, it's a chained grille like any other (bolt cutters quietly,
## or forced, loud). The appointment was free before stage 6, and the planner
## picked this way in on 17 layouts of 20.
##
## An approved loan application from the loans hall (key `appointment_slip`,
## vault routes #476) gets you seen at once: SLIP_TIME instead.

const APPOINTMENT_TIME := 12.0
const SLIP_TIME := 3.0
const APPOINTMENT_TEXT := "Ask the clerk for your box (she signs you in and opens the grille)"


## The clerk who keeps the register (GBPopulation's vault clerk, D9's deposit hall).
const CLERK := "VaultClerk"  # i18n-ignore (a node name)


## A customer can't act on obstacles (heist.can_act: masks off is casing), but
## the appointment is the one thing a customer does here: free to act but for
## the mask (not cuffed, tied, held, nabbed, punched), no alarm, and the clerk
## at work (QA, gb-grand: a knocked-out or tied clerk still opened it).
func get_interaction(target: String, peer: int) -> Dictionary:
	if target == interact_id and not open and heist != null and heist.is_active() and heist.is_unmasked(peer):
		return _offer(peer) if appointment_ok(peer) else {}
	return super.get_interaction(target, peer)


## Can unmasked `peer` keep an appointment now?
func appointment_ok(peer: int) -> bool:
	if heist.is_alarm() or heist.is_cuffed(peer) or heist.is_nabbed(peer) or heist._is_tied(peer) or heist._is_held(peer):
		return false
	var punches = heist.get_punches() if heist.has_method("get_punches") else null
	if punches != null and (punches.is_staggered(peer) or punches.is_knocked_out(peer)):
		return false
	return clerk_at_work()


## Is the deposit clerk here and free to sign someone in?
func clerk_at_work() -> bool:
	var lvl: Node = get_parent()
	while lvl != null and not "civilians" in lvl:
		lvl = lvl.get_parent()
	if lvl == null:
		return true  # built outside a level
	var nights = heist.get_nights() if heist.has_method("get_nights") else null
	if nights != null and nights.is_on("fire_drill"):
		return false  # she's out on the pavement with everyone else (QA 2)
	for c in lvl.civilians:
		if is_instance_valid(c) and str(c.name) == CLERK:
			# Calm or just watching; not running to a guard, panicking, on the
			# phone, restrained, out or gone (QA 2: a clerk reporting you still
			# signed you in).
			return c.cstate in [c.CState.IDLE, c.CState.WITNESS]
	return false


func _offer(peer: int) -> Dictionary:
	if heist.has_method("is_unmasked") and heist.is_unmasked(peer):
		return {"prompt": APPOINTMENT_TEXT, "time": appointment_time()}
	return super._offer(peer)


## How long the appointment takes: quicker with the crew's approved loan slip.
func appointment_time() -> float:
	var lvl: Node = heist.level if heist != null else null
	var ring = lvl.get("keyring") if lvl != null else null
	return SLIP_TIME if ring is GBKeyring and ring.has_key("appointment_slip") else APPOINTMENT_TIME


func _use(peer: int) -> void:
	if heist.has_method("is_unmasked") and heist.is_unmasked(peer):
		how = "appointment"
		print("[heist] the deposit clerk lets %d through the grille" % peer)
		heist.heist_event.emit("grille_appointment", {"by": peer})
		_open()
		return
	super._use(peer)
