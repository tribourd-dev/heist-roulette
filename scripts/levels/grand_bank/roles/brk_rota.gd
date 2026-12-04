extends RefCounted
## The staff break room (BRK, first floor; vault routes #474, spec section 3a):
## the rota pinned on the noticeboard. Read it (2 s): note `locker_no`, the
## number of the locker with the spare staff badge (lok_lockers.gd then names
## it in that locker's prompt). The prep board (#464) adds the next shift
## change from the same note.

const STOREY_Y := 3.7
const READ_TIME := 2.0
## A sheet pinned on the noticeboard (GBDressing: x 1.5, against the back wall).
const ROTA := Vector3(1.5, STOREY_Y + 1.3, -31.76)
const SIZE := Vector3(0.45, 0.6, 0.06)


static func build(lvl: GrandBankLevel) -> void:
	var s := GBRoomSpot.add(lvl, GBRoomSpot.new(), "brk_rota", "BRKRota", ROTA, SIZE, Color(0.95, 0.95, 0.88))
	s.action_text = I18n.t("Read the staff rota")
	s.use_time = READ_TIME
	s.note_id = "locker_no"
	s.after_text = I18n.t("The spare badge's locker number is in your notebook")
	WorldSign.flat(s, "Heading", I18n.t("STAFF ROTA"), Vector3(0, 0.2, SIZE.z / 2.0), 0.0, 18)  # printed on the sheet (i18n-ignore: node name)


## The scripted route run (--dev-vault-route-run): read the rota.
static func drive(run, _step: Dictionary) -> void:
	await GBRoomSpot.drive_use(run, "brk_rota", "BRK")
