extends RefCounted
## LNG, the executive lounge (vault routes #490; spec section 3b): the
## Founder's anthem. The sheet music on the grand piano's stand: play it
## (hold E 5 s) and the executive floor's guard, the secretary and the
## president (if he's in tonight) come to the lounge and stand for the anthem,
## 40 s. Twice a heist, 300 s apart; heard 12 m off, and GuardExec comes back
## to look at the piano afterwards. A tap on the piano itself still plays one
## note (gb_gags.gd's gag, untouched: it's its own target).

## The grand piano (gb_gags.gd's GBGags.PIANO, unmirrored).
const PIANO := Vector3(5.0, 7.4, -27.0)
## Where they stand for the anthem (unmirrored): the middle of the lounge.
const GATHER := Vector3(-1.0, 7.4, -28.0)
const PEOPLE: Array[String] = ["GuardExec", "Secretary", "President"]  # i18n-ignore (node names)


class LngAnthem:
	extends GBLever
	const BANNER_TEXT := "The Founder's anthem: all rise!"
	const PLAY_TEXT := "Play the Founder's anthem"
	var banner_text := BANNER_TEXT

	func _init() -> void:
		lever_id = "lng_anthem"
		use_time = 5.0
		window = 40.0
		cooldown = 300.0
		uses = 2
		noise = 12.0
		checker = "GuardExec"
		prompt = PLAY_TEXT

	func build_look() -> void:
		# The sheet music on its stand above the keys (placeholder boxes).
		boxes("AnthemStand", [[Vector3(0, 1.05, 0.82), Vector3(0.7, 0.04, 0.06)]], Color(0.08, 0.08, 0.09), false, 20.0)  # i18n-ignore (node names)
		boxes("AnthemSheet", [[Vector3(0, 1.22, 0.8), Vector3(0.5, 0.32, 0.02)]], Color(0.95, 0.92, 0.8), false, 20.0)  # i18n-ignore (node names)
		target_body("lng_anthem", "AnthemSheet", Vector3(0, 1.22, 0.8), Vector3(0.6, 0.4, 0.12))

	func _apply(_by: int) -> void:
		GBLeverRoom.gather(lvl, PEOPLE, GATHER, window, "anthem")

	func _end() -> void:
		GBLeverRoom.release(lvl, "anthem")


static func build(lvl: GrandBankLevel) -> void:
	GBLever.add(lvl, LngAnthem.new(), "LngAnthem", PIANO)
