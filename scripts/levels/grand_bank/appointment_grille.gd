class_name AppointmentGrille
extends ChainedGate
## The safe-deposit hall's grille into the archives (Grand Bank way in 2, "a
## safe-deposit appointment"; spec section 3: "the clerk (chat)"; stage 6, K42).
## A customer (unmasked) asks the clerk for their box: a hold of APPOINTMENT_TIME
## while the register is signed and the keys found, and the grille swings open
## for them. Masked, it's a chained grille like any other (bolt cutters quietly,
## or forced, loud). The appointment was free before stage 6, and the planner
## picked this way in on 17 layouts of 20.

const APPOINTMENT_TIME := 12.0
const APPOINTMENT_TEXT := "Ask the clerk for your box (she signs you in and opens the grille)"


## A customer can't act on obstacles (heist.can_act: masks off is casing), but
## the appointment is the one thing a customer does here.
func get_interaction(target: String, peer: int) -> Dictionary:
	if target == interact_id and not open and heist != null and heist.is_active() and heist.is_unmasked(peer) \
			and not heist.is_cuffed(peer):
		return _offer(peer)
	return super.get_interaction(target, peer)


func _offer(peer: int) -> Dictionary:
	if heist.has_method("is_unmasked") and heist.is_unmasked(peer):
		return {"prompt": APPOINTMENT_TEXT, "time": APPOINTMENT_TIME}
	return super._offer(peer)


func _use(peer: int) -> void:
	if heist.has_method("is_unmasked") and heist.is_unmasked(peer):
		how = "appointment"
		print("[heist] the deposit clerk lets %d through the grille" % peer)
		heist.heist_event.emit("grille_appointment", {"by": peer})
		_open()
		return
	super._use(peer)
