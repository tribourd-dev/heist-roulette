class_name HSWaysIn
extends RefCounted
## The High Street Branch's ways in (#597; Level.approaches()): seven paths from
## the street to the vault, through the room table's own doors (HSRooms.DOORS,
## so a moved door moves its path) and the links' flights (HSLinks), with the
## vault layers' gates each passes (HSLayers; layer 1 #600, the rest to come)
## and the yard's gate. Pure.

const B1 := -3.7
const B2 := -7.4
const ONE := 3.7
const ROOF := 7.4
## The staff stair's two lanes (HSLinks: the west flights rise south, the east north).
const LANE_W := 13.25
const LANE_E := 15.75


## Two points either side of the door between rooms `a` and `b` on storey k,
## 0.8 m off its centre, `a`'s side first. Pure.
static func through(k: int, a: String, b: String) -> Array:
	for d: Array in HSRooms.DOORS:
		if int(d[0]) != k or not ((d[1] == a and d[2] == b) or (d[1] == b and d[2] == a)):
			continue
		var c := HSShell.door_centre(d)
		var perp := Vector2(1, 0) if HSShell.door_span(d)[2] else Vector2(0, 1)
		var p := c - perp * 0.8
		var q := c + perp * 0.8
		if HSRooms.room_at(k, p.x, p.y) != a:
			var t := p
			p = q
			q = t
		var y := Storey.y(k)
		return [Vector3(p.x, y, p.y), Vector3(q.x, y, q.y)]
	push_error("HSWaysIn: no door %s-%s on storey %d" % [a, b, k])
	return []


## From the café's kitchen (just through its swing door) to the coal workings
## (#823): into the walk-in freezer, down its floor hatch's ladder (a drop onto
## the rungs, the climb down) into the wine cellar, through the boarded
## doorway (open) into the workings, past the coal cart to the tunnel's mouth.
static func cafe_down() -> Array:
	var p: Array = []
	var frz := through(0, "CAK", "FRZ")
	p.append_array([Vector3(frz[0].x, 0, -16), frz[0], frz[1]])
	var h := HSCafeBack.HATCH.get_center()
	p.append_array([Vector3(h.x, 0, -23.9), [Vector3(h.x, 0.3, -24.8), "drop"], [Vector3(h.x, 0.3, -25.3), "drop"],
		[Vector3(h.x, B1, -25.3), "climb"], Vector3(h.x, B1, -24.4)])
	var boards := through(-1, "CEL", "MIN")
	# #863: west of the barrier and the first set, onto the haulage road, along it to the squeeze's mouth
	p.append_array([Vector3(boards[0].x, B1, -24.4), boards[0], boards[1], Vector3(-27.4, B1, -30.3),
		Vector3(HSMineshaft.MAIN_X, B1, -31.3), Vector3(HSMineshaft.MAIN_X, B1, -34.6)])
	return p


## From the vault lobby's floor to the vault: the time-lock gate, the gate
## hall, the vault door.
static func tail() -> Array:
	var p: Array = []
	p.append_array(through(-2, "VLB", "GTH"))
	p.append_array(through(-2, "GTH", "VLT"))
	p.append(Vector3(-14, B2, -26))
	return p


## From the antechamber (just in from the staff corridor) down the vault stair
## to the checkpoint, across it, and down to the vault lobby.
static func vault_stair() -> Array:
	return [Vector3(6.5, 0, -21.4), Vector3(6.5, 0, -22), Vector3(6.5, B1, -30), Vector3(6.5, B1, -31),
		Vector3(8.6, B1, -31), Vector3(8.6, B1, -23.4), Vector3(10.5, B1, -23.4)] + checkpoint_down()


## From the top of the checkpoint's flight down to the vault lobby.
static func checkpoint_down() -> Array:
	return [Vector3(10.5, B1, -24), Vector3(10.5, B2, -32), Vector3(10.5, B2, -33)]


## Down the staff stair from the ground floor's landing to the vault lobby's door.
static func staff_down_from_g() -> Array:
	var p: Array = [Vector3(LANE_W, 0, -33.3), Vector3(LANE_W, 0, -32), Vector3(LANE_W, B1, -24), Vector3(LANE_W, B1, -23),
		Vector3(LANE_E, B1, -23), Vector3(LANE_E, B1, -24), Vector3(LANE_E, B2, -32), Vector3(LANE_E, B2, -33),
		Vector3(LANE_W, B2, -33), Vector3(LANE_W, B2, -26)]
	p.append(through(-2, "SST2", "VLB")[1])
	return p


## The front door into the hall, round the grand stair's foot.
static func front_door() -> Array:
	var p: Array = [Vector3(-5.5, 0, 4)]
	p.append_array(through(0, "", "HAL"))
	return p


## Up the alley from the street and through its gap into the yard.
static func alley_to_yard() -> Array:
	return [Vector3(25, 0, 4), Vector3(25, 0, -13), Vector3(25, 0, -15)]


static func approaches() -> Array[Dictionary]:
	var front := front_door()
	front.append_array([Vector3(-3.5, 0, -5), Vector3(-3.5, 0, -13.2)])
	front.append_array(through(0, "HAL", "TLR"))
	front.append_array(through(0, "TLR", "COR"))
	front.append_array(through(0, "COR", "ANT"))
	front.append_array(vault_stair())
	front.append_array(tail())

	var deposit := front_door()
	deposit.append_array(through(0, "HAL", "LOA"))
	deposit.append_array([Vector3(14, 0, -2.5), Vector3(18.5, 0, -2.5), Vector3(18.5, 0, -4), Vector3(18.5, B1, -12), Vector3(18.5, B1, -14),
		Vector3(14, B1, -13)])
	deposit.append_array(through(-1, "DST", "DEP"))
	deposit.append(Vector3(-9.6, B1, -10.5))  # down the deposit hall's aisle to the strongroom's grille, then the staff door (#836)
	deposit.append_array(through(-1, "DEP", "SVC"))  # the staff door: the clerk lets a booked viewing through (HSDoors)
	deposit.append_array(through(-1, "SVC", "CHK"))
	deposit.append(Vector3(10.5, B1, -23.4))
	deposit.append_array(checkpoint_down())
	deposit.append_array(tail())

	var cafe: Array = [Vector3(-27, 0, 4)]
	cafe.append_array(through(0, "", "CAF"))
	cafe.append_array(through(0, "CAF", "CAK"))
	cafe.append_array(cafe_down())
	# #830: the mine runs under the vault; drill up through its floor (HSVaultFloor) and climb in.
	# #863: ducking in under the rock over the squeeze, along the rail past the roof fall
	cafe.append([Vector3(-22.8, B1, HSMineshaft.SQUEEZE_Z), "crouch"])
	cafe.append_array(HSMineBreach.walk_down(Vector3(-21.2, B1, HSMineshaft.SQUEEZE_Z)))
	cafe.append_array(HSMineBreach.climb_up())
	cafe.append(Vector3(-14, B2, -26))

	var staff: Array = [Vector3(-34, 0, 4), Vector3(-34, 0, -36)]
	var back := through(0, "LNE", "LOK")
	staff.append(Vector3(back[0].x, 0, -36))
	staff.append_array(back)
	staff.append_array(through(0, "LOK", "COR"))
	staff.append_array(through(0, "COR", "ANT"))
	staff.append_array(vault_stair())
	staff.append_array(tail())

	var dock := alley_to_yard()
	var bay := through(0, "YRD", "STE")  # the loading dock, yard side first
	dock.append(Vector3(25, 0, bay[0].z))
	dock.append_array(bay)
	dock.append(Vector3(17, 0, -33.3))
	dock.append_array(staff_down_from_g())
	dock.append_array(tail())

	var gate: Array = [Vector3(-34, 0, 4), Vector3(-34, 0, -36), Vector3(28, 0, -36), Vector3(28, 0, -32), Vector3(25, 0, bay[0].z)]
	gate.append_array(bay)
	gate.append(Vector3(17, 0, -33.3))
	gate.append_array(staff_down_from_g())
	gate.append_array(tail())

	var roof := alley_to_yard()
	roof.append_array([Vector3(25, 0, -33), Vector3(23, 0, -33), Vector3(23, 0, -32), Vector3(23, ROOF, -18),
		Vector3(23, ROOF, -17), Vector3(20, ROOF, -17)])
	var bulkhead := through(2, "ROF", "BLK")
	roof.append(Vector3(bulkhead[0].x, ROOF, bulkhead[0].z + 1.0))
	roof.append_array(bulkhead)
	roof.append_array([Vector3(LANE_E, ROOF, bulkhead[1].z - 1.0), Vector3(LANE_E, ROOF, -33), Vector3(LANE_W, ROOF, -33),
		Vector3(LANE_W, ROOF, -32), Vector3(LANE_W, ONE, -24), Vector3(LANE_W, ONE, -23), Vector3(LANE_E, ONE, -23),
		Vector3(LANE_E, ONE, -24), Vector3(LANE_E, 0, -32), Vector3(LANE_E, 0, -33.3)])
	roof.append_array(staff_down_from_g())
	roof.append_array(tail())

	var ways: Array[Dictionary] = [
		{"id": "front", "name": "The front door and the tellers' gate", "kind": "social", "gates": ["teller_gate", "day_gate"], "path": front},
		{"id": "deposit", "name": "Loans and the deposit stair", "kind": "social", "gates": ["day_gate", "hs_deposit_door"], "path": deposit},
		{"id": "cafe", "name": "The café freezer's hatch, the forgotten mine and up through the vault's floor", "kind": "quiet",
			"gates": [HSCafeBack.HATCH_ID, HSCafeBack.BOARDS_ID, HSVaultFloor.ID], "path": cafe},
		{"id": "staff_door", "name": "The back lane's staff door", "kind": "quiet", "gates": ["side_door", "day_gate"], "path": staff},
		{"id": "roof", "name": "The fire escape and the roof", "kind": "quiet", "gates": ["hs_alley_gate", "lobby_door"], "path": roof},
		# #847: the loading dock's door opens to force only (HSDoors), so both ways in through it are loud; the
		# alley's gate picks quietly, so the roof stays quiet.
		{"id": "dock", "name": "Up the alley and force the loading dock's door", "kind": "loud",
			"gates": ["hs_alley_gate", "hs_dock_door", "lobby_door"], "path": dock},
		{"id": "yard_gate", "name": "The yard gate off the back lane, then force the loading dock's door", "kind": "loud",
			"gates": ["yard_gate", "hs_dock_door", "lobby_door"], "path": gate},
	]
	for a in ways:  # every way but the mine ends through the time lock and the vault door (layers 3 and 4)
		if a.id != "cafe":  # #830: the mine comes up through the vault's floor instead
			a.gates.append_array(["timelock_gate", "vault_door"])
	return ways
