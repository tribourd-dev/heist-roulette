extends RefCounted
## CAF, Penny's Cafe (vault routes #486; spec section 3b): the decaf swap. The
## control room's coffee order is up on the cafe's board between bank seconds
## 240 and 300: swap it for decaf there (hold E 2 s) and a coffee tray appears
## on the shelf. Carry it (one hand, like any item) up to the control room and
## put it on the monitor desk (hold E 2 s): the camera operator dozes off for
## 60 s, so every camera is dark (GBLever.blind_cameras) and nobody watches the
## monitors (GrandBankLevel.cameras_watched); he stands at his post meanwhile,
## still a guard who sees. Once a heist. The cost is the walk: a masked player
## with a tray is as suspicious as one with loot (anyone masked is spotted), and
## the control room is staff only.
##
## The tray is a light FurnitureItem (physical, thrown with Q); it doesn't ride
## the dumbwaiter (that takes loot bags only; it doesn't reach the control room).

## The order board (unmirrored floor point): in the cafe, by the counter.
const AT := Vector3(-22.0, 0, -6.0)
## Where the tray waits once the order's swapped (unmirrored): on the board's shelf.
const TRAY_AT := Vector3(-21.4, 1.05, -6.0)
## The monitor desk in the control room (unmirrored floor point).
const DESK := Vector3(24.5, 3.7, -19.4)
## Where the operator dozes: his post at the monitors (unmirrored).
const POST := Vector3(23.4, 3.7, -22.4)
## When the order is up (bank-clock seconds, BankClock.elapsed).
const ORDER_FROM := 240.0
const ORDER_TO := 300.0


## The coffee tray: a light physical item, shown once the order's swapped.
class Tray:
	extends FurnitureItem
	var lever: CafDecaf

	func _def() -> Dictionary:
		return {"mass": 1.0, "size": Vector3(0.45, 0.12, 0.32), "color": Color(0.55, 0.36, 0.2)}

	func display_name() -> String:
		return tr("coffee tray")

	func shove_at_home() -> bool:
		return false

	func is_pickable() -> bool:
		return super.is_pickable() and lever != null and lever.swapped and lever.used == 0

	func _build_visual() -> void:
		var tray := MeshInstance3D.new()
		var b := BoxMesh.new()
		b.size = Vector3(0.45, 0.03, 0.32)
		b.material = GBSetPiece.material(Color(0.55, 0.36, 0.2))
		tray.mesh = b
		tray.position = Vector3(0, -0.045, 0)
		add_child(tray)
		for x in [-0.1, 0.1]:
			var cup := MeshInstance3D.new()
			var c := BoxMesh.new()
			c.size = Vector3(0.08, 0.09, 0.08)
			c.material = GBSetPiece.material(Color(0.95, 0.95, 0.92))
			cup.mesh = c
			cup.position = Vector3(x, 0.015, 0)
			add_child(cup)

	func _process(delta: float) -> void:
		super._process(delta)
		var shown: bool = lever != null and lever.swapped
		visible = shown
		collision_layer = 4 if is_pickable() else 0  # hidden, it mustn't catch the aim at the board


class CafDecaf:
	extends GBLever
	const BANNER_TEXT := "The camera operator is dozing"
	const SWAP_TEXT := "Swap the control room's order for decaf"
	const DESK_TEXT := "Put the decaf on the monitor desk"
	const EARLY_TEXT := "The control room's coffee order isn't up yet"
	const LATE_TEXT := "Too late: the control room's coffee went up"
	const SWAPPED_TEXT := "Decaf it is: take the tray up to the control room"
	var banner_text := BANNER_TEXT
	var tray: Tray
	# Synced: the order's been swapped (the tray is out).
	var swapped := false

	func _init() -> void:
		lever_id = "caf_decaf"
		use_time = 2.0
		window = 60.0
		cooldown = 0.0
		uses = 1
		noise = 0.0
		checker = "GuardOperator"
		prompt = DESK_TEXT

	func _ready() -> void:
		super._ready()
		NetUtil.add_sync(self, [".:swapped"])

	func build_look() -> void:
		# The desk first: spot() is where the operator looks when he wakes.
		var desk := DESK - AT
		boxes("DecafDesk", [[desk + Vector3(0, 0.4, 0), Vector3(1.4, 0.8, 0.7)]], Color(0.3, 0.26, 0.22), false, 25.0)  # i18n-ignore (node names)
		target_body("caf_desk", "DecafDesk", desk + Vector3(0, 0.9, 0), Vector3(1.4, 0.3, 0.7))
		# The cafe's order board on a post, and the shelf the tray waits on.
		boxes("OrderBoard", [[Vector3(0, 0.8, 0), Vector3(0.08, 1.6, 0.08)], [Vector3(0, 1.75, 0), Vector3(0.9, 0.6, 0.05)],
			[Vector3(0.6, 1.0, 0), Vector3(0.6, 0.04, 0.4)]], Color(0.15, 0.14, 0.12), false, 25.0)  # i18n-ignore (node names)
		flat_sign("OrderText", I18n.t("ORDERS:\nCONTROL ROOM\n2 COFFEES"), Vector3(0, 1.75, 0.025), 0.0, 16, Color(0.95, 0.95, 0.85), Color(0.1, 0.1, 0.09))
		target_body("caf_order", "OrderBoard", Vector3(0, 1.75, 0), Vector3(0.9, 0.6, 0.3))

	func order_up() -> bool:
		return now() >= ORDER_FROM and now() <= ORDER_TO

	func _offer(target: String, peer: int) -> Dictionary:
		if target == "caf_desk":
			if tray == null or tray.carried_by != peer or not swapped:
				return {}
			return lever_offer(peer)
		if heist != null and heist.is_alarm():
			return {"prompt": REFUSE_TEXT, "time": 0.0, "info_only": true}
		if swapped or used_up():
			return {"prompt": SWAPPED_TEXT, "time": 0.0, "info_only": true}
		if now() < ORDER_FROM:
			return {"prompt": EARLY_TEXT, "time": 0.0, "info_only": true}
		if now() > ORDER_TO:
			return {"prompt": LATE_TEXT, "time": 0.0, "info_only": true}
		return {"prompt": SWAP_TEXT, "time": use_time}

	func _use(target: String, peer: int) -> void:
		if target == "caf_order":
			swap(peer)
		elif target == "caf_desk":
			deliver(peer)

	## Host: the order's swapped: the tray is out on the shelf.
	func swap(by: int) -> bool:
		if swapped or not order_up() or (heist != null and heist.is_alarm()):
			return false
		swapped = true
		print("[lever] caf_decaf: %d swapped the control room's order" % by)
		return true

	## Host: `by` puts the tray on the monitor desk: the operator dozes.
	func deliver(by: int) -> bool:
		if tray == null or tray.carried_by != by or not swapped:
			return false
		if not pull(by):
			return false
		tray.carried_by = 0
		tray.global_position = spot() + Vector3(0, 0.1, 0)  # on the desk (the body follows, parked)
		return true

	func _apply(_by: int) -> void:
		GBLever.blind_cameras(lvl, window)
		GBLeverRoom.gather(lvl, ["GuardOperator"] as Array[String], POST, window, "doze")

	func _end() -> void:
		GBLeverRoom.release(lvl, "doze")

	func reset() -> void:
		super.reset()
		swapped = false


static func build(lvl: GrandBankLevel) -> void:
	var lever := CafDecaf.new()
	GBLever.add(lvl, lever, "CafDecaf", AT)
	var tray := Tray.new()
	tray.name = "CoffeeTray"
	tray.heist = lvl.heist
	tray.lever = lever
	tray.furniture = "parcel"
	tray.position = lvl._m(TRAY_AT)
	lvl.add_child(tray, true)
	lvl.prop_items.append(tray)
	lever.tray = tray
