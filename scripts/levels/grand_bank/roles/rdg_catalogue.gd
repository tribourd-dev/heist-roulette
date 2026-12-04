extends RefCounted
## The reading room (RDG, lower ground; vault routes #472, spec section 3a):
## the card catalogue. Look the vault's maker up (hold E 4 s): note
## `dial_manual`, the maker's manual, which takes one tumbler off the dial
## (VaultDial.tumblers_needed). A quiet room; the archivist wanders through.
##
## Only the "dial" lock has a dial: on a thermal or keys night the card says so.

const STOREY_Y := -3.7
const READ_TIME := 4.0
## The catalogue cabinet against the back wall, between the map drawers.
const CATALOGUE := Vector3(0.0, STOREY_Y + 0.6, -31.45)  # its back clear of the south wall (#567)
const SIZE := Vector3(1.2, 1.2, 0.7)


static func build(lvl: GrandBankLevel) -> void:
	var s := GBRoomSpot.add(lvl, GBRoomSpot.new(), "rdg_catalogue", "RDGCatalogue", CATALOGUE, SIZE, Color(0.45, 0.32, 0.2))
	s.action_text = I18n.t("Look up the vault's maker in the card catalogue")
	s.use_time = READ_TIME
	s.note_id = "dial_manual"
	if GBRoomRoles.available(lvl, "RDG"):
		s.after_text = I18n.t("The maker's manual is in your notebook")
	else:
		s.dud = true
		s.after_text = I18n.t("Manual for a dial. Tonight's vault doesn't have one.")
	WorldSign.flat(s, "Plate", I18n.t("CATALOGUE"), Vector3(0, 0.45, SIZE.z / 2.0), 0.0, 18, Color(0.25, 0.17, 0.05), Color(0.78, 0.62, 0.25))  # a brass plate on its front (i18n-ignore: node name)


## The scripted route run (--dev-vault-route-run): look the manual up.
static func drive(run, _step: Dictionary) -> void:
	await GBRoomSpot.drive_use(run, "rdg_catalogue", "RDG")
