extends RefCounted
## The Founder's Room (PVU, executive floor; vault routes #472, spec section
## 3a): the Founder's portrait has a brass plaque with his riddle on it. Read
## it (3 s): note `digit_3`, the combination's third digit (the VPs' desks
## have the other two; VaultDial.tumblers_needed).
##
## Only the "dial" lock has a combination: on a thermal or keys night the
## plaque is just the Founder's motto, and gives nothing.

const STOREY_Y := 7.4
const READ_TIME := 3.0
## The plaque on the room's inner wall (its face at z = WALL_T / 2), at eye height, clear of
## the middle door (#567: it was inside the wall).
const PLAQUE := Vector3(-5.5, STOREY_Y + 1.5, Level.WALL_T / 2.0 + 0.05)
const SIZE := Vector3(0.7, 0.45, 0.08)


static func build(lvl: GrandBankLevel) -> void:
	var s := GBRoomSpot.add(lvl, GBRoomSpot.new(), "pvu_plaque", "PVUPlaque", PLAQUE, SIZE, Color(0.78, 0.62, 0.25))
	s.action_text = I18n.t("Read the Founder's plaque")
	s.use_time = READ_TIME
	s.note_id = "digit_3"
	if GBRoomRoles.available(lvl, "PVU"):
		s.after_text = I18n.t("The Founder's riddle: its answer is in your notebook")
	else:
		s.dud = true
		s.after_text = I18n.t("The Founder's motto: 'Never trust a lock with no numbers'")
	WorldSign.flat(s, "Engraving", I18n.t("THE FOUNDER"), Vector3(0, 0.1, SIZE.z / 2.0), 0.0, 20, Color(0.25, 0.17, 0.05), Color(0.78, 0.62, 0.25))  # engraved on the brass (i18n-ignore: node name)


## The scripted route run (--dev-vault-route-run): read the plaque.
static func drive(run, _step: Dictionary) -> void:
	await GBRoomSpot.drive_use(run, "pvu_plaque", "PVU")
