extends RefCounted
## CAN, the canteen (vault routes #487; spec section 3b): the lunch bell.
## Ring it (hold E 1 s) and the tea-round guard and the staff of the ground
## and first floors (the teller, the barista, the loan officer, the mail clerk,
## the trader) down tools and go to lunch in the canteen for 90 s. The head
## teller and the branch manager stay at their posts. Twice a heist, 240 s
## apart; the bell is heard 15 m off, and GuardTea comes back to look at it
## when lunch is over.

## The bell, on its post by the east wall (unmirrored).
const AT := Vector3(-16.6, 0, -42.0)
## Where lunch is served (unmirrored): the middle of the canteen.
const TABLE := Vector3(-22.0, 0, -42.0)
const PEOPLE: Array[String] = ["GuardTea", "Teller", "Barista", "LoanOfficer", "MailClerk", "Trader"]  # i18n-ignore (node names)


class CanBell:
	extends GBLever
	const BANNER_TEXT := "Lunch is served!"
	const RING_TEXT := "Ring the lunch bell"
	var banner_text := BANNER_TEXT

	func _init() -> void:
		lever_id = "can_bell"
		use_time = 1.0
		window = 90.0
		cooldown = 240.0
		uses = 2
		noise = 15.0
		checker = "GuardTea"
		prompt = RING_TEXT

	func build_look() -> void:
		# A brass bell on a post by the serving hatch (placeholder boxes).
		boxes("BellBracket", [[Vector3(-0.3, 0.78, 0), Vector3(0.08, 1.56, 0.08)], [Vector3(-0.15, 1.52, 0), Vector3(0.3, 0.06, 0.06)]], Color(0.2, 0.2, 0.22), false, 25.0)  # i18n-ignore (node names)
		boxes("Bell", [[Vector3(0, 1.38, 0), Vector3(0.22, 0.22, 0.22)]], Color(0.85, 0.66, 0.2), false, 25.0)  # i18n-ignore (node names)
		target_body("can_bell", "LunchBell", Vector3(0, 1.4, 0), Vector3(0.5, 0.5, 0.5))

	func _apply(_by: int) -> void:
		GBLeverRoom.gather(lvl, PEOPLE, TABLE, window, "lunch")

	func _end() -> void:
		GBLeverRoom.release(lvl, "lunch")


static func build(lvl: GrandBankLevel) -> void:
	GBLever.add(lvl, CanBell.new(), "CanBell", AT)
