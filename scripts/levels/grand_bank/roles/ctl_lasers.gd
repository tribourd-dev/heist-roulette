extends RefCounted
## CTL, the security control room (vault routes #494; spec section 3b): the
## vault laser's switch. Flick it (1 s) and the cart hatch's laser stays dark
## for 30 s (GBLever.lasers_off); again a minute after, as often as you like.
## Its cost is where it is: on the monitor room's end wall, in front of the
## camera operator at his post, so whoever flicks it is in his view (he's a
## guard and he sees: nothing here blinds him).

## The switch (unmirrored floor point): by the monitor room's east end wall.
const AT := Vector3(26.5, 3.7, -21.4)


class CtlLasers:
	extends GBLever
	const BANNER_TEXT := "The vault laser is switched off"
	const SWITCH_TEXT := "Switch the vault laser off"
	var banner_text := BANNER_TEXT

	func _init() -> void:
		lever_id = "ctl_lasers"
		use_time = 1.0
		window = 30.0
		cooldown = 60.0
		uses = 0
		noise = 0.0
		checker = "GuardOperator"
		prompt = SWITCH_TEXT

	func build_look() -> void:
		# A key-switch plate on the wall, a red lamp (placeholder boxes).
		boxes("LaserSwitchPlate", [[Vector3(0.52, 1.3, 0), Vector3(0.04, 0.4, 0.3)]], Color(0.75, 0.75, 0.72), false, 20.0)  # i18n-ignore (node names)
		boxes("LaserSwitchLamp", [[Vector3(0.5, 1.45, 0), Vector3(0.04, 0.06, 0.06)]], Color(0.9, 0.1, 0.1), false, 20.0)  # i18n-ignore (node names)
		target_body("ctl_lasers", "LaserSwitch", Vector3(0.45, 1.3, 0), Vector3(0.2, 0.5, 0.4))

	func _apply(_by: int) -> void:
		GBLever.lasers_off(lvl, window)


static func build(lvl: GrandBankLevel) -> void:
	GBLever.add(lvl, CtlLasers.new(), "CtlLasers", AT)
