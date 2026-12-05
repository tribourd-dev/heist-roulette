class_name HSRouteProps
extends RefCounted
## The things on High Street's vault routes (#610-#613) that no layer of the
## vault puts there (HSLayers, HSLoot): the Customer's staff rota in the break
## room (#611). Every position is unmirrored; Level._add_scripted_obstacle
## mirrors it.

## The staff rota, pinned to the break room's fridge (BRK, ground floor, the
## north wall): whose locker has the spare badge (The Customer's prep step).
const STAFF_ROTA := Vector3(-8, 1.4, -33.7)
const C_PAPER := Color(0.92, 0.9, 0.8)


static func build(lvl: HighStreetLevel) -> void:
	var rota := HSNoteSpot.new()
	rota.keyring = lvl.keyring
	rota.note_id = "staff_rota"
	rota.use_time = 2.0
	rota.action_text = I18n.t("Read the staff rota")
	rota.after_text = I18n.t("The staff rota: the spare badge is in the lockers")
	lvl._add_scripted_obstacle(rota, "staff_rota", "StaffRota", STAFF_ROTA, Vector3(0.6, 0.8, 0.1), C_PAPER)
