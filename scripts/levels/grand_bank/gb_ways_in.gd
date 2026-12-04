class_name GBWaysIn
extends RefCounted
## The Grand Bank's 12 ways in (stage 1, #351; spec section 3, "The 12 ways
## in"), their gates, and the shortcuts that open from the inside.
##
## Stage 1's gates are placeholders built from the existing obstacles: a
## chained gate where the spec has lockpicks or a chain (force works too), a
## keycard door where it has a card, the roll-up door, a hatch, the drill's
## thin wall, a skylight. Stage 2 gives each layer its real answers. Every
## path runs from the street to the middle of the vault through stage 1's open
## door gaps (the vault's own layers are stage 2's); ApproachCheck sweeps them.
##
## Paths are unmirrored floor points: [Vector3, "climb"] is a point on a ladder
## (Ladder), [Vector3, "drop"] one you reach by dropping.
##
## Stage 2b (#373) moved five gates with the outline: the cafe's door is in the
## round corner, the kitchen's east of the north-west chamfer, the roller door in
## the notch (through the yard's gateway), the dock door into the pallet store and
## the fire escape's window off the corner. Paths start from the van's side of
## the portico and keep clear of its columns and the colonnade's.

const B1 := -3.7
const B2 := -7.4
const ONE := 3.7
const TWO := 7.4
const ROOF := 11.1
## The switchback stairwells' flights (GBShell: a wall's half, then half the flight).
const A_W := -10.975
const A_E := -9.025
const B_W := 9.025
const B_E := 10.975
const VAN := Vector3(0, 0, 4.4)
## Round the portico's columns, west and east (stage 2b).
const PORTICO_W: Array = [Vector3(-9, 0, 4.4), Vector3(-12, 0, 1.2)]
## Up the alley, clear of the colonnade (x -32.5) and of the scaffolding's foot (x -31).
const ALLEY := -32.5
const C_GATE := Color(0.32, 0.34, 0.36)
const C_DOOR := Color(0.45, 0.36, 0.26)


## Every gate and inside-opening shortcut, as obstacles (interact ids are the
## ways in's gates).
static func build(lvl: Level) -> void:
	var g := 1.2  # a door leaf's centre height (2.4 m doors)
	# The ways in.
	_gate(lvl, AppointmentGrille.new(), "deposit_grille", "DepositGrille", Vector3(12, B1 + g, -18), "z", 1.8)
	lvl._add_scripted_obstacle(Hatch.new(), "cellar_hatch", "CellarHatch", Vector3(-23, -0.05, -10), Vector3(2, 0.1, 2), C_DOOR)
	lvl._add_drill_wall("cellar_wall", "CellarWall", Vector3(-12, B1, -6), false, 2.0)
	_gate(lvl, ChainedGate.new(), "mail_door", "MailDoor", Vector3(-28, g, -30), "z", 1.8)
	_gate(lvl, ChainedGate.new(), "kitchen_door", "KitchenDoor", Vector3(-19.5, g, -48), "x", 1.8)
	_push(lvl, "staff_door", "StaffDoor", Vector3(28, g, -18), "z", Vector3(-1, 0, 0), true)
	var roller := RollUpDoor.new()
	roller.inside = _dir(lvl, Vector3(-1, 0, 0))
	_gate(lvl, roller, "roller_door", "RollerDoor", Vector3(22, g, -37.25), "z", 2.8)
	_gate(lvl, ChainedGate.new(), "dock_door", "DockDoor", Vector3(17.1, g, -48), "x", 1.8)
	var flight := _push(lvl, "escape_flight", "EscapeFlight", Vector3(31, ONE + 1.1, -15.55), "x", Vector3(0, 0, -1), false, 1.9)
	flight.push_text = PushBarDoor.LOWER_TEXT
	lvl._add_scripted_obstacle(GlassDoor.new(), "escape_window", "EscapeWindow", Vector3(28, ONE + g, -20), Vector3(0.12, 2.4, 1.8), Color(0.6, 0.8, 0.95, 0.55))
	_push(lvl, "bulkhead", "RoofBulkhead", Vector3(-8, ROOF + g, -34), "z", Vector3(-1, 0, 0), true)
	_gate(lvl, ChainedGate.new(), "stair_a_chain", "StairAChain", Vector3(A_W, B1 + g, -35.95), "x", 1.75)
	_gate(lvl, ChainedGate.new(), "kiosk_gate", "KioskGate", Vector3(-21, g, 1.95), "x", 2.0)
	_gate(lvl, ChainedGate.new(), "tunnel_grille", "TunnelGrille", Vector3(-20, B2 + g, -42), "z", 1.8)
	# The other doors to the outside that the spec locks: the terraces' glass
	# doors (the glass cutter, or a smash), the back lane's staff door (a key
	# card; a push-bar inside), the safe-deposit hall's staff door (keyed). Every
	# door in the outer walls is public or has a gate (test_grand_bank_routes).
	for t: Array in [["terrace_door_board", Vector3(-20, TWO + g, -12)], ["terrace_door_dining", Vector3(-20, TWO + g, -34)],
			["terrace_door_vp", Vector3(20, TWO + g, -34)], ["terrace_door_gal_w", Vector3(-8, TWO + g, -2)],
			["terrace_door_gal_e", Vector3(8, TWO + g, -2)]]:
		lvl._add_scripted_obstacle(GlassDoor.new(), t[0], "TerraceDoor", t[1], Vector3(0.12, 2.4, 1.8), Color(0.6, 0.8, 0.95, 0.55))
	# Stage 2b: the front terrace's doors from the boardroom and the secretary's room.
	for t: Array in [["terrace_door_front_w", Vector3(-16, TWO + g, -4)], ["terrace_door_front_e", Vector3(16, TWO + g, -4)]]:
		lvl._add_scripted_obstacle(GlassDoor.new(), t[0], "TerraceDoor", t[1], Vector3(1.8, 2.4, 0.12), Color(0.6, 0.8, 0.95, 0.55))
	# The courts (stage 2b): the mail room's back door into Pigeon Court
	# (lockpicks), the trading floor's French window onto its balcony (the glass
	# cutter), the Clink's barred window onto Staff Court's balcony (cut the bars
	# from outside) and the control room's balcony door (opens from inside).
	_gate(lvl, ChainedGate.new(), "mail_back_door", "MailBackDoor", Vector3(-18, g, -24), "x", 1.8)
	lvl._add_scripted_obstacle(GlassDoor.new(), "pigeon_window", "PigeonWindow", Vector3(-20, ONE + g, -21), Vector3(0.12, 2.4, 1.8),
		Color(0.6, 0.8, 0.95, 0.55))
	lvl._add_scripted_obstacle(ChainedGate.new(), "clink_window", "ClinkWindow", Vector3(18, ONE + 1.55, -27), Vector3(1.4, 1.3, 0.15), C_GATE)
	_push(lvl, "control_balcony_door", "ControlBalconyDoor", Vector3(22, ONE + g, -21), "z", Vector3(1, 0, 0), false)
	# Staff Court is reached from the terraces (the ladder down to its balcony),
	# so its ground-floor doors are staff doors: the security lobby's opens with a
	# card from the court (a push-bar inside), the bay's is locked (lockpicks).
	# Without these the court was a 13th way in that skipped every gate (QA, 2b).
	_push(lvl, "staff_court_door", "StaffCourtDoor", Vector3(19, g, -18), "x", Vector3(0, 0, 1), true)
	_gate(lvl, ChainedGate.new(), "staff_court_bay", "StaffCourtBayDoor", Vector3(19, g, -27), "x", 1.8)
	_push(lvl, "back_door", "BackLaneDoor", Vector3(0, g, -48), "x", Vector3(0, 0, 1), true)
	_push(lvl, "deposit_staff_door", "DepositStaffDoor", Vector3(14, B1 + g, -24), "x", Vector3(0, 0, -1), true)
	# Shafts nobody should fall down by accident: the laundry chute's hatches
	# (in the janitor's closet and the executive washroom) and the hoist's doors
	# (its platform is stage 2's; with hands full the rungs won't hold you).
	for k in [1, 2]:
		lvl._add_scripted_obstacle(Hatch.new(), "chute_hatch_%d" % k, "ChuteHatch%d" % k, Vector3(-7, Storey.y(k) - 0.05, -39),
			Vector3(2, 0.1, 2), C_DOOR)
	_gate(lvl, ChainedGate.new(), "hoist_gate", "HoistGate", Vector3(18, g, -39), "z", 1.8)
	_gate(lvl, ChainedGate.new(), "hoist_gate_b1", "HoistGateB1", Vector3(18, B1 + g, -39), "z", 1.8)
	# Shortcuts that open from the inside (spec: "a shortcut back").
	_push(lvl, "escape_door", "EscapeDoor", Vector3(28, ONE + g, -18), "z", Vector3(-1, 0, 0), false)
	_push(lvl, "president_door", "PresidentStairDoor", Vector3(22, ONE + g, -10.5), "z", Vector3(-1, 0, 0), false)
	_push(lvl, "booth_door", "BoothBackDoor", Vector3(-8, B2 + g, -34), "z", Vector3(1, 0, 0), false)  # stage 2: from the booth only (spec: "if someone inside opens it")
	for k in [0, 1, 2]:
		_push(lvl, "lift_door_%d" % k, "LiftDoor%d" % k, Vector3(-2, Storey.y(k) + g, -36), "x", Vector3(0, 0, -1), false)
	lvl._add_scripted_obstacle(Hatch.new(), "lmr_hatch", "MachineRoomHatch", Vector3(-2, ROOF - 0.05, -39), Vector3(2, 0.1, 2), C_DOOR)


## A gate filling a door gap `width` wide at `center` (unmirrored), in a wall along `along`.
static func _gate(lvl: Level, o: Obstacle, id: String, n: String, center: Vector3, along: String, width: float) -> Obstacle:
	var size := Vector3(width, 2.4, 0.15) if along == "x" else Vector3(0.15, 2.4, width)
	lvl._add_scripted_obstacle(o, id, n, center, size, C_GATE if o is ChainedGate else C_DOOR)
	return o


## A push-bar door (PushBarDoor) opening from the `inside` side (unmirrored).
static func _push(lvl: Level, id: String, n: String, center: Vector3, along: String, inside: Vector3, card: bool, width := 1.8) -> PushBarDoor:
	var d := PushBarDoor.new()
	d.inside = _dir(lvl, inside)
	d.card_outside = card
	var size := Vector3(width, 2.4, 0.15) if along == "x" else Vector3(0.15, 2.4, width)
	lvl._add_scripted_obstacle(d, id, n, center, size, C_DOOR)
	return d


## A direction in this layout (x flips when mirrored).
static func _dir(lvl: Level, v: Vector3) -> Vector3:
	return Vector3(-v.x, v.y, v.z) if lvl.mirrored else v


# --- The paths -------------------------------------------------------------------------

## Down a switchback stairwell from storey `k_from`'s landing to `k_to`'s: the
## west flight down to the half landing, across, the east flight down. Starts
## and ends on the landing's south side, clear of the divider between the flights.
static func stair_down(xw: float, xe: float, k_from: int, k_to: int) -> Array:
	var pts: Array = []
	for k in range(k_from, k_to, -1):
		var y := Storey.y(k)
		var half := Storey.y(k - 1) + Storey.HEIGHT / 2.0
		var low := Storey.y(k - 1)
		pts.append_array([Vector3(xw, y, -35.4), Vector3(xw, y, -36), Vector3(xw, half, -42), Vector3(xw, half, -42.9),
			Vector3(xe, half, -42.9), Vector3(xe, half, -42), Vector3(xe, low, -36), Vector3(xe, low, -35.4)])
	return pts


## From the lower ground floor's core corridor (on the checkpoint's line) to the
## vault: the checkpoint, the day gate, across the vault lobby, down the vault
## stair, the time-lock gate, the man-trap, the rotunda and the vault door.
static func tail_b1() -> Array:
	return [Vector3(4, B1, -33.5), Vector3(4, B1, -41), Vector3(-7, B1, -42.5), Vector3(-7, B1, -45), Vector3(-6, B1, -45),
		Vector3(0, B2, -45), Vector3(1.2, B2, -45), Vector3(1.2, B2, -43), Vector3(0, B2, -40.8), Vector3(0, B2, -16)]


## From the passage off the pump room into the lower lobby, then to the vault.
static func tail_b2_west() -> Array:
	return [Vector3(-13.5, B2, -46), Vector3(-10, B2, -46), Vector3(-7, B2, -46), Vector3(-6.5, B2, -47), Vector3(2.5, B2, -47), Vector3(1.2, B2, -43),
		Vector3(0, B2, -40.8), Vector3(0, B2, -16)]


## Stair A from storey `k` down to B1, then along the core corridor to the tail.
static func _via_stair_a(k: int) -> Array:
	var p := stair_down(A_W, A_E, k, -1)
	p.append_array([Vector3(A_E, B1, -34), Vector3(-6, B1, -34)])
	p.append_array(tail_b1())
	return p


## Stair B from storey `k` down to B1, then the same.
static func _via_stair_b(k: int) -> Array:
	var p := stair_down(B_W, B_E, k, -1)
	p.append_array([Vector3(B_E, B1, -34), Vector3(6, B1, -34)])
	p.append_array(tail_b1())
	return p


## Up the alley's scaffolding to the west terrace (by the parapet gap).
static func _scaffold_up() -> Array:
	return [VAN, PORTICO_W[0], PORTICO_W[1], Vector3(-33, 0, 1.2), Vector3(-33, 0, -36), Vector3(-33, ONE, -42), Vector3(-33, ONE, -43.3), Vector3(-30.6, ONE, -43.3),
		Vector3(-30.6, ONE, -42), Vector3(-30.6, TWO, -36), Vector3(-30.6, TWO, -35), Vector3(-26.5, TWO, -35)]


## The barrel ramp (vault routes, #500; GBCelRamp): from the cafe cellar (at the
## foot of its ladder) through the hatch in its west wall, a crouched crawl
## down the ramp to the old tunnel, along the tunnel and through its grille to
## the lower lobby (tail_b2_west's start). Skips layers 1 and 2.
static func barrel_ramp() -> Array:
	var m := GBCelRamp.MOUTH
	var f := GBCelRamp.FOOT
	var x := GBCelRamp.LINE_X
	return [Vector3(-20, B1, -10), Vector3(m.x + 1.4, B1, m.z), [Vector3(m.x + 0.6, B1, m.z), "crouch"],
		[Vector3(x, B1, m.z), "crouch"], [GBCelRamp.HIGH, "crouch"], [GBCelRamp.LOW, "crouch"], [Vector3(x, B2, f.z), "crouch"],
		[Vector3(f.x + 0.6, B2, f.z), "crouch"], Vector3(-22, B2, f.z), Vector3(-22, B2, -42), Vector3(-18.5, B2, -42),
		Vector3(-13.5, B2, -46), Vector3(-10, B2, -46), Vector3(-7, B2, -46)]


static func _p(head: Array, tail: Array) -> Array:
	var out := head.duplicate()
	out.append_array(tail)
	return out


## The ways in: {id, name, kind, enters (the storey), gates, path}.
static func approaches() -> Array[Dictionary]:
	var front := _p([VAN, Vector3(0, 0, 1), Vector3(0, 0, -2), Vector3(4, 0, -14), Vector3(10.8, 0, -18.8), Vector3(10.8, 0, -21.6),
		Vector3(10, 0, -22), Vector3(10, 0, -25.5), Vector3(0, 0, -30.5), Vector3(0, 0, -33.5), Vector3(-6.5, 0, -33.8),
		Vector3(-9.2, 0, -34.2)], _via_stair_a(0))
	var deposit := _p([VAN, Vector3(20, 0, 4.4), Vector3(20, 0, -1), Vector3(23.4, 0, -2.2), Vector3(24, 0, -3), Vector3(24, B1, -9),
		Vector3(24, B1, -10), Vector3(13.5, B1, -18), Vector3(10.5, B1, -18), Vector3(0, B1, -22), Vector3(0, B1, -26),
		Vector3(4, B1, -30.5)], tail_b1())
	var cellar := _p([VAN, PORTICO_W[0], PORTICO_W[1], Vector3(-20.67, 0, 1.2), Vector3(-19.33, 0, -2.57), Vector3(-23, 0, -8.6), [Vector3(-23, 0, -10), "climb"],
		[Vector3(-23, B1, -10), "climb"], Vector3(-20, B1, -10), Vector3(-13.6, B1, -6), Vector3(-10.5, B1, -6), Vector3(0, B1, -22),
		Vector3(0, B1, -26), Vector3(4, B1, -30.5)], tail_b1())
	var mail := _p([VAN, PORTICO_W[0], PORTICO_W[1], Vector3(ALLEY, 0, 1.2), Vector3(ALLEY, 0, -30), Vector3(-26.5, 0, -30), Vector3(-14, 0, -30),
		Vector3(-14, 0, -34), Vector3(-11.3, 0, -34)], _via_stair_a(0))
	var kitchen := _p([VAN, PORTICO_W[0], PORTICO_W[1], Vector3(ALLEY, 0, 1.2), Vector3(ALLEY, 0, -30), Vector3(-31, 0, -33),
		Vector3(-31, 0, -51), Vector3(-19.5, 0, -51), Vector3(-19.5, 0, -46.5), Vector3(-17, 0, -44), Vector3(-17, 0, -42),
		Vector3(-14, 0, -42), Vector3(-14, 0, -34), Vector3(-11.3, 0, -34)], _via_stair_a(0))
	var staff := _p([VAN, Vector3(34, 0, 4.4), Vector3(34, 0, -18), Vector3(29.5, 0, -18), Vector3(26, 0, -18), Vector3(26, 0, -16),
		Vector3(14, 0, -16), Vector3(14, 0, -26), Vector3(14, 0, -33.6)], _via_stair_b(0))
	var bay := [VAN, Vector3(34, 0, 4.4), Vector3(34, 0, -37.25), Vector3(24, 0, -37.25), Vector3(19.5, 0, -39), [Vector3(17, 0, -39), "climb"],
		[Vector3(17, B2, -39), "climb"], Vector3(14.5, B2, -39), Vector3(9.5, B2, -38), Vector3(6, B2, -38), Vector3(0, B2, -37.5),
		Vector3(0, B2, -16)]
	var dock := _p([VAN, Vector3(34, 0, 4.4), Vector3(34, 0, -51), Vector3(17.1, 0, -51), Vector3(17.1, 0, -46), Vector3(17.5, 0, -44),
		Vector3(14, 0, -44), Vector3(14, 0, -33.6)], _via_stair_b(0))
	var escape := _p([VAN, Vector3(33.5, 0, 4.4), Vector3(31, 0, -7), Vector3(31, 0, -9.5), Vector3(31, ONE, -15.5), Vector3(31, ONE, -16.5),
		Vector3(29.5, ONE, -20), Vector3(26.5, ONE, -20), Vector3(24, ONE, -16), Vector3(17.5, ONE, -16), Vector3(14, ONE, -16),
		Vector3(14, ONE, -33.6)], _via_stair_b(1))
	# Along the west terrace beside the Long Room's hump (x -26.8..-21.2), to the trading floor's lantern.
	var scaffold := _p(_scaffold_up(), [Vector3(-27.4, TWO, -30), Vector3(-27.4, TWO, -13.6), Vector3(-24, TWO, -13.6),
		[Vector3(-24, TWO, -12), "drop"], [Vector3(-24, ONE, -12), "drop"], Vector3(-13, ONE, -16), Vector3(-13, ONE, -26),
		Vector3(-14, ONE, -27), Vector3(-14, ONE, -34), Vector3(-11.3, ONE, -34)])
	scaffold.append_array(_via_stair_a(1))
	var roof := _p(_scaffold_up(), [Vector3(-22.5, TWO, -30), Vector3(-20.8, TWO, -28), Vector3(-20.8, TWO, -26),
		[Vector3(-20.8, ROOF + 0.1, -26), "climb"], [Vector3(-18.5, ROOF, -26), "climb"], Vector3(-6.5, ROOF, -30), Vector3(-6.5, ROOF, -33.8),
		Vector3(-9.2, ROOF, -34.2)])
	roof.append_array(stair_down(A_W, A_E, 3, -2))
	roof.append_array([Vector3(-10.5, B2, -34), Vector3(-13.5, B2, -34)])
	roof.append_array(tail_b2_west())
	var subway := _p([VAN, PORTICO_W[0], PORTICO_W[1], Vector3(-21, 0, 1.2), Vector3(-21, 0, 2), Vector3(-21, B1, 8), Vector3(-21, B1, 9), Vector3(-23, B1, 9),
		Vector3(-23, B1, 8), Vector3(-23, B2, 2), Vector3(-22, B2, 1), Vector3(-22, B2, -42), Vector3(-18.5, B2, -42)], tail_b2_west())
	return [
		{"id": "front", "name": "The revolving door", "kind": "social", "enters": 0, "gates": [], "path": front},
		{"id": "deposit", "name": "A safe-deposit appointment", "kind": "social", "enters": 0, "gates": ["deposit_grille"], "path": deposit},
		{"id": "cellar", "name": "The cafe's cellar", "kind": "quiet", "enters": -1, "gates": ["cellar_hatch", "cellar_wall"], "path": cellar},
		{"id": "mail", "name": "The mail door", "kind": "quiet", "enters": 0, "gates": ["mail_door"], "path": mail},
		{"id": "kitchen", "name": "The kitchen door", "kind": "quiet", "enters": 0, "gates": ["kitchen_door"], "path": kitchen},
		{"id": "staff", "name": "The staff entrance", "kind": "social", "enters": 0, "gates": ["staff_door"], "path": staff},
		{"id": "bay", "name": "The armoured-car bay", "kind": "loud", "enters": 0, "gates": ["roller_door", "hoist_gate"], "path": bay},
		{"id": "dock", "name": "The loading dock", "kind": "quiet", "enters": 0, "gates": ["dock_door"], "path": dock},
		{"id": "escape", "name": "The fire escape", "kind": "quiet", "enters": 1, "gates": ["escape_flight", "escape_window"], "path": escape},
		{"id": "scaffold", "name": "Scaffolding to the terrace", "kind": "quiet", "enters": 2, "gates": ["skylight_trd"], "path": scaffold},
		{"id": "roof", "name": "The roof bulkhead", "kind": "quiet", "enters": 3, "gates": ["bulkhead", "stair_a_chain"], "path": roof},
		{"id": "subway", "name": "The old tunnel", "kind": "quiet", "enters": -2, "gates": ["kiosk_gate", "tunnel_grille"], "path": subway},
	]
