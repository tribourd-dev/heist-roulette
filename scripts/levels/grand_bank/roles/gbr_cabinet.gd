extends RefCounted
## The guards' break room (GBR, first floor; vault routes #483, spec section
## 3a), its key half: the guards' key cabinet. Take the man-trap's override
## key (hold E 2 s): key `override_key`. With it, the override in the control
## booth holds both doors for 30 s without anyone holding up the booth guard
## (ManTrapOverride; then 90 s to reset). The donut lever in the same room is
## gbr_donuts.gd's.

const TAKE_TIME := 2.0
## On the east wall, at chest height.
const CABINET := Vector3(27.85, 3.7 + 1.4, -42.5)
const SIZE := Vector3(0.2, 0.6, 0.5)


static func build(lvl: GrandBankLevel) -> void:
	var s := GBRoomSpot.add(lvl, GBRoomSpot.new(), "gbr_cabinet", "GBRKeyCabinet", CABINET, SIZE, Color(0.3, 0.35, 0.3))
	s.action_text = I18n.t("Take the override key from the key cabinet")
	s.use_time = TAKE_TIME
	s.key_id = "override_key"
	s.after_text = I18n.t("An empty hook marked OVERRIDE")
	# A plate on the cabinet's door, which faces into the room (-x; +x mirrored).
	var mx := -1.0 if lvl.mirrored else 1.0
	WorldSign.flat(s, "Plate", I18n.t("KEYS"), Vector3(-SIZE.x / 2.0 * mx, 0.2, 0), -PI / 2.0 * mx, 18)  # i18n-ignore (node name)


## The scripted route run (--dev-vault-route-run): take the override key.
static func drive(run, _step: Dictionary) -> void:
	await GBRoomSpot.drive_use(run, "gbr_cabinet", "GBR")
