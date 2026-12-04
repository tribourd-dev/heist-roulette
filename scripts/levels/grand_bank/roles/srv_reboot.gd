extends RefCounted
## SRV, the server room (vault routes #493; spec section 3b): reboot the camera
## server. Hold E 5 s at the console and every Grand Bank camera goes dark for
## 45 s (GBLever.blind_cameras). Once a heist. The reboot's relay clicks loudly
## in the control room upstairs (a 6 m noise there, not here), and when the
## cameras come back the operator walks down to see what happened (the checker).

## The console (unmirrored floor point).
const AT := Vector3(0.0, 3.7, -44.0)
## Where the relay clicks: the control room's monitor wall (unmirrored).
const CLICK_AT := Vector3(24.0, 3.7, -22.0)
const CLICK_NOISE := 6.0


class SrvReboot:
	extends GBLever
	const BANNER_TEXT := "The camera server is rebooting"
	const REBOOT_TEXT := "Reboot the camera server"
	var banner_text := BANNER_TEXT

	func _init() -> void:
		lever_id = "srv_reboot"
		use_time = 5.0
		window = 45.0
		cooldown = 0.0
		uses = 1
		noise = 0.0  # not here: in the control room (_apply)
		checker = "GuardOperator"
		prompt = REBOOT_TEXT

	func build_look() -> void:
		# A console on a stand, a red power switch (placeholder boxes).
		boxes("RebootConsole", [[Vector3(0, 0.5, 0), Vector3(0.8, 1.0, 0.5)]], Color(0.18, 0.2, 0.24), false, 25.0)  # i18n-ignore (node names)
		boxes("RebootSwitch", [[Vector3(0, 1.05, 0.1), Vector3(0.2, 0.1, 0.12)]], Color(0.8, 0.12, 0.1), false, 25.0)  # i18n-ignore (node names)
		target_body("srv_reboot", "RebootConsole", Vector3(0, 0.9, 0), Vector3(0.9, 0.5, 0.6))

	## Level space: where the relay clicks.
	func click_point() -> Vector3:
		return lvl.to_global(lvl._m(CLICK_AT))

	func _apply(_by: int) -> void:
		if heist != null:
			heist.make_noise(click_point(), CLICK_NOISE)
		GBLever.blind_cameras(lvl, window)


static func build(lvl: GrandBankLevel) -> void:
	GBLever.add(lvl, SrvReboot.new(), "SrvReboot", AT)
