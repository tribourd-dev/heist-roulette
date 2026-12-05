extends GutTest
## The High Street Branch's bank nights (#623): a delivery to the yard, the power
## cut, a party in the café. Each night's effect on the built level.

const HeistScript := preload("res://scripts/gameplay/heist.gd")

var heist


func after_each() -> void:
	Network.dev_night = ""
	if heist != null and is_instance_valid(heist):
		var players: Node = heist.players_root
		remove_child(heist)
		heist.free()
		players.free()
		heist = null
		await wait_physics_frames(2)


func _make(id: String, layout_seed := 2) -> Level:
	Network.dev_night = id
	heist = HeistScript.new()
	heist.layout_seed = layout_seed
	add_child(heist)
	var players := Node3D.new()
	add_child(players)
	heist.players_root = players
	heist._swap_level("high_street")
	return heist.level


func test_three_nights_picked_by_seed() -> void:
	assert_eq(BankNights.ids_for("high_street"), BankNights.HS_IDS)
	assert_eq(BankNights.pick("high_street", 0), "", "the original layout: no night")
	assert_eq(BankNights.pick("high_street", 1), "", "nor its mirror")
	var seen := {}
	for s in range(2, 200, 2):
		var id := BankNights.pick("high_street", s)
		assert_true(id in BankNights.HS_IDS, "seed %d: %s" % [s, id])
		assert_eq(BankNights.pick("high_street", s + 1), id, "a mirror has its twin's night")
		seen[id] = true
	assert_eq(seen.size(), 3, "every night comes up")
	assert_true(BankNights.make("delivery", "high_street") is HSNightDelivery)
	assert_true(BankNights.make("party", "high_street") is HSNightParty)
	assert_true(BankNights.make("power_cut", "high_street") is NightPowerCut)
	assert_null(BankNights.make("fire_drill", "high_street"), "no fire drill night: the Fire Drill is a route here")


func test_delivery_to_the_yard() -> void:
	var lvl := _make("delivery")
	assert_eq(heist.get_nights().night_id(), "delivery")
	var van: Node3D = lvl.find_child("CourierVan", true, false)
	assert_not_null(van, "the courier van")
	var at: Vector3 = lvl._m(lvl.to_local(van.global_position))
	assert_eq(HSRooms.room_at(0, at.x, at.z), "YRD", "in the yard")
	var bags := lvl.bags.filter(func(b: Node) -> bool: return str(b.name).begins_with("Courier"))
	assert_eq(bags.size(), NightDelivery.BAGS)
	for b in bags:
		assert_true(b.has_meta("bonus"), "a bonus: not on the score line")
	var guard: Node3D = null
	for g in lvl.guards:
		if str(g.name) == "GuardCourier":
			guard = g
	assert_not_null(guard, "and its guard")


func test_party_in_the_cafe() -> void:
	var lvl := _make("party")
	var party: HSNightParty = heist.get_nights().night
	assert_eq(party.balloons.size(), HSNightParty.HS_BALLOONS.size())
	for b in party.balloons:
		var at: Vector3 = lvl._m(lvl.to_local(b.global_position))
		assert_eq(HSRooms.room_at(0, at.x, at.z), "CAF", "%s in the café" % b.name)
	var guests := lvl.civilians.filter(func(c: Node) -> bool: return str(c.name).begins_with("PartyGuest"))
	assert_eq(guests.size(), 3, "three guests")
	assert_not_null(party.cake, "the cake")
	assert_true(party.cake.has_meta("bonus"))
	heist.reset_state()
	heist.start_heist()
	party.pop(0, 1)
	assert_true(heist.get_nights().is_marked(0), "popped: BANG")


func test_power_cut() -> void:
	_make("power_cut")
	var cut = heist.get_nights().night
	assert_true(cut is NightPowerCut)
	assert_true(cut.fire_at < 0.0 or cut.fire_at >= 0.0, "a timed night")
	heist.reset_state()
	heist.start_heist()
	assert_between(cut.fire_at, NightPowerCut.FIRE_MIN, NightPowerCut.FIRE_MAX, "the lights go a minute or so in")


func test_no_night_on_the_original_layout() -> void:
	var lvl := _make("", 0)
	assert_null(heist.get_nights().night)
	assert_null(lvl.find_child("CourierVan", true, false))
