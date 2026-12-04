class_name GBBayDelivery
extends RefCounted
## BAY, the armoured-car bay (vault routes #497; spec section 3c): the delivery
## window. On a `delivery` layout (option 1) or the armoured-car night, the
## armoured car docks at bank second AT_SECOND: both cash-hoist gates (the bay's
## and the lower ground floor's) stand open for WINDOW s with a public banner,
## then shut again, but not on someone (or the cart) standing in a doorway: they
## wait for it to clear. Once a heist. Nothing to pull: the bank's own timetable
## (a GBLever with no handle, so its window, banner and reset are the levers').

const AT_SECOND := 420.0
const WINDOW := 120.0
const GATES: Array[String] = ["hoist_gate", "hoist_gate_b1"]
## The bay's spot (unmirrored): where the car's crew stand.
const SPOT := Vector3(22, 0, -32.5)
## Half the doorway a gate waits for (m, across x by along z).
const DOORWAY := Vector3(0.9, 1.2, 1.0)


## Does the car come tonight? (`delivery` 1, or the armoured-car night.)
static func comes(lvl: Level) -> bool:
	if lvl.choice("delivery", GBRoomRoles.CHOICES.delivery) == 1:
		return true
	var nights = lvl.heist.get_nights() if lvl.heist != null and lvl.heist.has_method("get_nights") else null
	return nights != null and nights.night_id() == "armoured_car"


class Delivery:
	extends GBLever
	const BANNER_TEXT := "The armoured car is unloading: the hoist gates are open"
	var banner_text := BANNER_TEXT
	## Host: a gate still open after the window, waiting for its doorway to clear.
	var _closing: Array[String] = []

	func _init() -> void:
		lever_id = "bay_delivery"
		window = WINDOW
		uses = 1
		noise = 0.0

	## Nobody pulls it: E offers nothing.
	func _offer(_target: String, _peer: int) -> Dictionary:
		return {}

	## Nobody comes to look when it's over.
	func checker_guard() -> Node3D:
		return null

	func _physics_process(delta: float) -> void:
		super._physics_process(delta)
		if not multiplayer.is_server() or heist == null or not heist.is_active():
			return
		if used == 0 and now() >= AT_SECOND and GBBayDelivery.comes(lvl):
			if pull(0):
				print("[bay] the armoured car docks: hoist gates open %d s" % int(window))
				heist.heist_event.emit("delivery_docked", {})
		for id in _closing.duplicate():
			if _try_close(id):
				_closing.erase(id)

	func _apply(_by: int) -> void:
		_closing.clear()
		for id in GATES:
			var g = lvl.obstacles.get(id)
			if g != null and not g.open:
				g.open = true
				g.how = "delivery"

	func _end() -> void:
		for id in GATES:
			if not _try_close(id):
				_closing.append(id)

	## Host: shut gate `id` if the delivery opened it and its doorway is clear.
	## True when there's nothing left to do.
	func _try_close(id: String) -> bool:
		var g = lvl.obstacles.get(id)
		if g == null or not g.open or g.how != "delivery":
			return true
		if GBBayDelivery.blocked(lvl, g):
			return false
		g.open = false
		g.how = ""
		return true

	func reset() -> void:
		super.reset()
		_closing.clear()


## Is anyone (a player, the cart, a guard) in gate `g`'s doorway? (Host.)
static func blocked(lvl: Level, g: Node3D) -> bool:
	var who: Array = []
	if lvl.heist != null and lvl.heist.players_root != null:
		who.append_array(lvl.heist.players_root.get_children())
	who.append_array(lvl.guards)
	var cart = lvl.get("cart")
	if cart != null:
		who.append(cart)
	var c := g.global_position
	for n in who:
		if n is Node3D and is_instance_valid(n):
			var d: Vector3 = (n as Node3D).global_position - c
			if absf(d.x) <= DOORWAY.x and absf(d.z) <= DOORWAY.z and d.y > -DOORWAY.y - 0.3 and d.y < DOORWAY.y:
				return true
	return false


static func build(lvl: GrandBankLevel) -> void:
	GBLever.add(lvl, Delivery.new(), "BayDelivery", SPOT)
