class_name HSNightDelivery
extends NightDelivery
## High Street night (#623): a delivery to the yard. A courier van stands in
## the yard by the loading dock with BAGS bags of cash on a cart beside it
## (bonus: they count towards the take, not the score line) and a courier guard
## walking the yard. The bank's NightDelivery, moved to this building; nothing
## timed, all built in setup().

## The van (unmirrored), along the yard's east side; the cart west of it.
const HS_VAN_AT := Vector3(29.5, 1.05, -24)
const HS_CART_AT := Vector3(26.6, 0.3, -24.2)
## The courier guard's beat up and down the yard.
const HS_BEAT: Array[Vector3] = [Vector3(26, 0, -19), Vector3(26, 0, -31)]


func brief() -> String:
	return tr("TONIGHT: a delivery in the yard — $%s on the cart, and its guard") % heist().money(BAGS * BAG_VALUE)


func setup() -> void:
	var green := Color(0.16, 0.3, 0.24)
	var van := level._box(level._nav, "CourierVan", HS_VAN_AT, VAN_SIZE, green)
	van.set_meta("no_batch", true)
	var side := -1.0 if level.mirrored else 1.0
	# #807: the courier's van from the street props' kit, its bonnet where the stand-in's windscreen was
	if not HSYardArt.has(HSYardArt.COURIER_VAN) or HSArtProps.dress(van, HSYardArt.COURIER_VAN, Basis.IDENTITY, level.mirrored) == null:
		mesh(van, _box_mesh(Vector3(0.9, 0.6, 1.82)), Vector3(0.8 * side, 0.45, 0), Color(0.55, 0.75, 0.85))
		for wx in [-0.95, 0.95]:
			mesh(van, _box_mesh(Vector3(0.7, 0.7, 1.9)), Vector3(wx, -0.75, 0), Color(0.07, 0.07, 0.07))
	var cart := level._box(level._nav, "CashCart", HS_CART_AT, CART_SIZE, Color(0.5, 0.52, 0.55))
	cart.set_meta("no_batch", true)
	if HSYardArt.has(HSYardArt.CART):
		HSArtProps.dress(cart, HSYardArt.CART, Basis.IDENTITY, level.mirrored)  # #808: its deck is the box's top
	bags.clear()
	var top := HS_CART_AT.y + CART_SIZE.y / 2.0 + 0.25
	var spots: Array[Vector3] = [Vector3(HS_CART_AT.x - 0.33, top, HS_CART_AT.z), Vector3(HS_CART_AT.x + 0.33, top, HS_CART_AT.z),
		Vector3(HS_CART_AT.x - 1.2, 0.25, HS_CART_AT.z + 0.1)]
	for i in BAGS:
		var bag = level._add_loot("Courier%d" % i, spots[i % spots.size()], BAG_VALUE, "vault")
		bag.set_meta("bonus", true)
		bags.append(bag)
	level._add_guard("GuardCourier", HS_BEAT)
	guard = level.guards[-1]
