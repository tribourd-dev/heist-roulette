extends RefCounted
## HAL, the grand hall (vault routes #485; spec section 3b): the chandelier's
## crash (the existing set piece, chandelier.gd) is now also a lure. When it
## comes down, GuardHall and GuardFront go and gawp at the wreck for 20 s
## (an errand: they still see). Once a heist, like the crash itself; nothing
## in the alarm (GBLever refuses). The crash's own noise is its cost.

const WINDOW := 20.0
## Where the two hall guards stand and stare (unmirrored): a step south of the wreck.
const AT := Vector3(0, 0, -13.0)
const GUARDS: Array[String] = ["GuardHall", "GuardFront"]


class HalCrash:
	extends GBLever
	const BANNER_TEXT := "The hall guards are gawping at the chandelier"
	var banner_text := BANNER_TEXT

	func _init() -> void:
		lever_id = "hal_crash"
		use_time = 0.0
		window = WINDOW
		cooldown = 0.0
		uses = 1
		noise = 0.0  # the crash makes its own
		checker = "GuardHall"

	func _ready() -> void:
		super._ready()
		if heist != null:
			heist.heist_event.connect(_on_event)

	func _on_event(kind: String, _data: Dictionary) -> void:
		if kind == "chandelier_fell" and is_inside_tree() and multiplayer.is_server():
			pull(int(_data.get("by", 0)))

	func _apply(_by: int) -> void:
		GBLeverRoom.gather(lvl, GUARDS, AT, window, "chandelier")

	func _end() -> void:
		GBLeverRoom.release(lvl, "chandelier")


static func build(lvl: GrandBankLevel) -> void:
	GBLever.add(lvl, HalCrash.new(), "HalCrash", AT)
