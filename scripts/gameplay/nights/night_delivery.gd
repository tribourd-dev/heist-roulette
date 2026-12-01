class_name NightDelivery
extends BankNight
## Bank night: the armoured delivery. A courier van is backed into the corner
## of the back lane behind the bank, by the loading dock's alley, with BAGS
## bags of cash (BAG_VALUE each) on a cart beside it and a guard pacing the
## lane in front of them: one more (GuardCourier), or the layout's own alley or
## basement guard re-posted there when it has one (the NPC budget).
##
## Greed against the clock: the bags count towards the take but not towards
## the score line (meta "bonus"), they're heavy, and the lane is staff-only
## and a dead end. The guard walks BEAT, so his back is turned half the time.
## Nothing here is timed: it's all built in setup().

const BAGS := 3
const BAG_VALUE := 1500
## The van's box (unmirrored): tucked into the lane's north-east corner, clear
## of the alley guard's corner waypoint (17.5, -24).
const VAN_AT := Vector3(19.35, 1.05, -24.9)
const VAN_SIZE := Vector3(3.0, 2.1, 1.8)
const CART_AT := Vector3(16.6, 0.3, -25.3)
const CART_SIZE := Vector3(1.3, 0.6, 0.8)
## The courier guard's beat along the lane, west of the cart and back.
const BEAT: Array[Vector3] = [Vector3(16.8, 0, -23.3), Vector3(8.5, 0, -24.0)]

## Guards a layout may already have outside the building's main rooms.
const ROVERS: Array[String] = ["GuardAlley", "GuardBasement"]

var bags: Array = []
var guard: Node3D


func id() -> String:
	return "delivery"


func brief() -> String:
	return tr("TONIGHT: an armoured delivery out back — $%s on the cart, one more guard") % heist().money(BAGS * BAG_VALUE)


func setup() -> void:
	var green := Color(0.16, 0.3, 0.24)
	var van := level._box(level._nav, "CourierVan", VAN_AT, VAN_SIZE, green)
	van.set_meta("no_batch", true)
	# Cab windows, wheels, the open rear doors (towards the cart) and a sign.
	var side := -1.0 if level.mirrored else 1.0
	mesh(van, _box_mesh(Vector3(0.9, 0.6, 1.82)), Vector3(0.8 * side, 0.45, 0), Color(0.55, 0.75, 0.85))
	for wx in [-0.95, 0.95]:
		mesh(van, _box_mesh(Vector3(0.7, 0.7, 1.9)), Vector3(wx, -0.75, 0), Color(0.07, 0.07, 0.07))
	for dz in [-1.1, 1.1]:
		mesh(van, _box_mesh(Vector3(0.9, 1.7, 0.06)), Vector3(-1.9 * side, 0.0, dz), green.lightened(0.15))
	label(van, tr("COURIER"), Vector3(0, 1.5, 0), Color(1, 0.9, 0.5))
	var cart := level._box(level._nav, "CashCart", CART_AT, CART_SIZE, Color(0.5, 0.52, 0.55))
	cart.set_meta("no_batch", true)
	bags.clear()
	var top := CART_AT.y + CART_SIZE.y / 2.0 + 0.25
	var spots: Array[Vector3] = [Vector3(CART_AT.x - 0.33, top, CART_AT.z), Vector3(CART_AT.x + 0.33, top, CART_AT.z),
		Vector3(CART_AT.x - 1.2, 0.25, CART_AT.z + 0.1)]
	for i in BAGS:
		var bag = level._add_loot("Courier%d" % i, spots[i % spots.size()], BAG_VALUE, "vault")
		bag.set_meta("bonus", true)  # counts for the take, not for the score line
		bags.append(bag)
	# The NPC budget (12 rigged bodies): a layout that already has a roving
	# guard (the alley's or the basement's) posts HIM at the van; only a layout
	# without one gets a new guard.
	for g in level.guards:
		if str(g.name) in ROVERS:
			guard = g
			var beat: Array[Vector3] = []
			for p: Vector3 in BEAT:
				beat.append(m(p))
			g.waypoints = beat
			g.position = beat[0]
			g.net_position = beat[0]
			g._home = beat[0]
			return
	level._add_guard("GuardCourier", BEAT)
	guard = level.guards[-1]


static func _box_mesh(size: Vector3) -> BoxMesh:
	var b := BoxMesh.new()
	b.size = size
	return b
