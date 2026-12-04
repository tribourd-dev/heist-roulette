extends RefCounted
## TRD, the trading floor (vault routes #488; spec section 3b): the SELL!
## bell's stampede (the existing set piece, sell_bell.gd) now draws every eye.
## When it rings, the camera operator watches the trading floor: for 20 s
## every camera but the trading floor's and the mezzanine's is unwatched
## (jammed), and the tea-round guard goes to the floor (an errand: he still
## sees). As often as the bell rings (its own cooldown, 45 s); nothing in the
## alarm (GBLever refuses).

const WINDOW := 20.0
## The cameras still watched: the two that look at the floor.
const WATCHING: Array[String] = ["CamTrading", "CamMezzanine"]
## Where GuardTea goes (unmirrored): the trading floor, by the pit.
const AT := Vector3(-24.0, 3.7, -12.0)


class TrdRush:
	extends GBLever
	const BANNER_TEXT := "SELL! Every eye is on the trading floor"
	var banner_text := BANNER_TEXT

	func _init() -> void:
		lever_id = "trd_rush"
		use_time = 0.0
		window = WINDOW
		cooldown = 0.0  # the bell keeps its own (45 s, longer than the window)
		uses = 0
		noise = 0.0  # the bell makes its own
		checker = "GuardTea"

	func _ready() -> void:
		super._ready()
		if heist != null:
			heist.heist_event.connect(_on_event)

	func _on_event(kind: String, data: Dictionary) -> void:
		if kind == "sell_bell" and is_inside_tree() and multiplayer.is_server():
			pull(int(data.get("by", 0)))

	func _apply(_by: int) -> void:
		for c in lvl.cameras:
			if is_instance_valid(c) and not str(c.name) in WATCHING and c.has_method("jam"):
				c.jam(window)
		GBLeverRoom.gather(lvl, ["GuardTea"] as Array[String], AT, window, "stampede")

	func _end() -> void:
		GBLeverRoom.release(lvl, "stampede")


static func build(lvl: GrandBankLevel) -> void:
	GBLever.add(lvl, TrdRush.new(), "TrdRush", AT)
