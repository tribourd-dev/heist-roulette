extends RefCounted
## HAL, the grand hall (vault routes #485; spec section 3b): the chandelier's
## crash (the existing set piece, chandelier.gd) is now also a lure. When it
## comes down, GuardHall and GuardFront go and gawp at the wreck for 20 s
## (an errand: they still see). Once a heist, like the crash itself; nothing
## in the alarm (GBLever refuses). The crash's own noise is its cost.
##
## Two ways to bring it down: ride it (the set piece's own way: it snaps under
## two), or let its winch go on the mezzanine (hold E 2 s): the chain runs out
## and it drops. GuardHall comes up to look at the winch afterwards.

const WINDOW := 20.0
## Where the two hall guards stand and stare (unmirrored): a step south of the wreck.
const AT := Vector3(0, 0, -13.0)
const GUARDS: Array[String] = ["GuardHall", "GuardFront"]
## The chandelier's winch on the mezzanine (unmirrored floor point).
const WINCH := Vector3(0, 3.7, -2.0)


class HalCrash:
	extends GBLever
	const BANNER_TEXT := "The hall guards are gawping at the chandelier"
	const WINCH_TEXT := "Let the chandelier's winch go"
	var banner_text := BANNER_TEXT

	func _init() -> void:
		lever_id = "hal_crash"
		use_time = 2.0  # the winch (riding it down takes as long as it takes)
		window = WINDOW
		cooldown = 0.0
		uses = 1
		noise = 0.0  # the crash makes its own
		checker = "GuardHall"
		prompt = WINCH_TEXT

	func _ready() -> void:
		super._ready()
		if heist != null:
			heist.heist_event.connect(_on_event)

	func build_look() -> void:
		# The winch's drum and crank on a stand (placeholder boxes); the first target, so spot().
		var w := WINCH - AT
		boxes("ChandelierWinch", [[w + Vector3(0, 0.5, 0), Vector3(0.3, 1.0, 0.3)], [w + Vector3(0, 1.05, 0), Vector3(0.5, 0.3, 0.3)]],
			Color(0.35, 0.3, 0.22), false, 30.0)  # i18n-ignore (node names)
		boxes("WinchCrank", [[w + Vector3(0.3, 1.05, 0), Vector3(0.06, 0.06, 0.3)]], Color(0.75, 0.6, 0.2), false, 30.0)  # i18n-ignore (node names)
		target_body("hal_crash", "ChandelierWinch", w + Vector3(0, 1.0, 0), Vector3(0.6, 0.6, 0.6))  # i18n-ignore (node names)

	func chandelier() -> Node:
		return lvl.set_pieces.chandelier if lvl != null and lvl.set_pieces != null else null

	func _offer(_target: String, peer: int) -> Dictionary:
		var ch := chandelier()
		if ch != null and ch.fallen:
			return {"prompt": USED_UP_TEXT, "time": 0.0, "info_only": true}
		return lever_offer(peer)

	## Host: the winch let go: the chain runs out and the chandelier drops (its
	## crash pulls the lever, _on_event).
	func _use(_target: String, peer: int) -> void:
		var ch := chandelier()
		if ch == null or ch.fallen or not ready() or (heist != null and heist.is_alarm()):
			return
		ch.set("_first", peer)
		ch.fallen = true
		print("[lever] hal_crash: %d let the chandelier's winch go" % peer)

	func _on_event(kind: String, _data: Dictionary) -> void:
		if kind == "chandelier_fell" and is_inside_tree() and multiplayer.is_server():
			pull(int(_data.get("by", 0)))

	func _apply(_by: int) -> void:
		GBLeverRoom.gather(lvl, GUARDS, AT, window, "chandelier")

	func _end() -> void:
		GBLeverRoom.release(lvl, "chandelier")


static func build(lvl: GrandBankLevel) -> void:
	GBLever.add(lvl, HalCrash.new(), "HalCrash", AT)
