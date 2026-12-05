class_name HSNightParty
extends NightParty
## High Street night (#623): a birthday party in the café next door. A table
## with the cake (a bonus "loot": $50, light) and a banner, balloons that bang
## when anyone pops one or hits one with something thrown (guards come to look,
## guests jump), and three guests round the table, brought in by the night
## (the building's own customers are #615). The bank's NightParty, moved here.

const HS_TABLE_AT := Vector3(-29, 0.4, -6)
const HS_BALLOONS: Array[Vector3] = [
	Vector3(-29.6, 1.75, -6.0), Vector3(-28.2, 1.9, -6.0), Vector3(-30.5, 1.8, -4.0),
	Vector3(-25.0, 1.7, -3.0), Vector3(-24.5, 1.9, -10.0), Vector3(-27.0, 1.8, -11.5),
]
## The guests: [where they stand, where they wander to].
const HS_GUESTS: Array = [
	[Vector3(-29.5, 0, -4.4), Vector3(-30.5, 0, -7.5)],
	[Vector3(-27.6, 0, -7.6), Vector3(-26.4, 0, -5.2)],
	[Vector3(-30.6, 0, -8.2), Vector3(-28.6, 0, -8.6)],
]
const GUEST_COLORS: Array[Color] = [Color(0.85, 0.45, 0.5), Color(0.45, 0.6, 0.85), Color(0.9, 0.75, 0.35)]


func brief() -> String:
	return tr("TONIGHT: a birthday party in the café next door — a crowd, and balloons go bang")


func setup() -> void:
	level._box(level._nav, "PartyTable", HS_TABLE_AT, TABLE_SIZE, Color(0.85, 0.85, 0.9)).set_meta("no_batch", true)
	WorldSign.standing(level, "PartyBanner", tr("HAPPY BIRTHDAY"), m(HS_TABLE_AT + Vector3(0, 1.6, 0)), HS_TABLE_AT.y + TABLE_SIZE.y / 2.0,
		0.0, 40, Color(0.9, 0.2, 0.5), Color(1.0, 0.95, 0.98))
	cake = CakeScript.new()
	cake.name = "Cake"
	cake.heist = level.heist
	cake.value = CAKE_VALUE
	cake.kind = "cake"
	cake.light = true
	cake.position = m(HS_TABLE_AT + Vector3(0, TABLE_SIZE.y / 2.0 + 0.25, 0))
	cake.set_meta("bonus", true)
	level.add_child(cake)
	level.bags.append(cake)
	balloons.clear()
	for i in HS_BALLOONS.size():
		balloons.append(_add_hs_balloon(i))
	for i in HS_GUESTS.size():
		var g: Array = HS_GUESTS[i]
		level._add_civilian("PartyGuest%d" % (i + 1), g[0], [g[1]], GUEST_COLORS[i])


## A balloon at HS_BALLOONS[i] (NightParty._add_balloon reads the bank's spots).
func _add_hs_balloon(i: int) -> Area3D:
	var b := _add_balloon(i % BALLOONS.size())  # the bank's balloon (its colour), moved here
	b.name = "Balloon%d" % i
	b.position = m(HS_BALLOONS[i])
	b.set_meta("interact_id", "balloon:%d" % i)
	return b
