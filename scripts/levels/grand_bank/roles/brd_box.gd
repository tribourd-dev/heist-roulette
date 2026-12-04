extends RefCounted
## The boardroom (BRD, executive floor; vault routes #478, spec section 3a):
## the ceremonial box on the boardroom table. On a keys night with the
## `second_key` choice on option 2 the cabinet's vault key is in it (open it,
## hold E 3 s, and a music-box chime carries 6 m: the gallery guard's loop
## hears it); otherwise it holds a ribbon. While this script exists GBLayers
## places no fallback hook for option 2.

const OPEN_TIME := 3.0
const CHIME := 6.0
## On the boardroom table's near end (GBDressing's grand table: z -10 to -5.6).
const BOX := Vector3(-16.0, 7.4 + 1.08, -9.6)
const SIZE := Vector3(0.45, 0.25, 0.3)


static func build(lvl: GrandBankLevel) -> void:
	var s := GBRoomSpot.add(lvl, GBRoomSpot.new(), "brd_box", "BRDCeremonialBox", BOX, SIZE, Color(0.55, 0.15, 0.2))
	s.action_text = I18n.t("Open the ceremonial box")
	s.use_time = OPEN_TIME
	s.noise = CHIME
	if GBRoomRoles.available(lvl, "BRD"):
		s.key_id = "cabinet_key"
		s.after_text = I18n.t("Empty but for the ribbon")
	else:
		s.after_text = I18n.t("A ceremonial ribbon. Very ceremonial.")
	GBRoomSpot.tag(s, I18n.t("CEREMONIAL"), 0.4, 18)


## The scripted route run (--dev-vault-route-run): open the box.
static func drive(run, _step: Dictionary) -> void:
	await GBRoomSpot.drive_use(run, "brd_box", "BRD")
