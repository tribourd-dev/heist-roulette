class_name GBRoutes
extends RefCounted
## The Grand Bank's jobs and the paths that prove its layers and jobs are
## reachable (stage 2, #352).
##
## - jobs(): the six jobs (spec section 7, "the job"), four of them outside
##   the vault, as Level.jobs() wants them.
## - layer_routes(): each layer's alternative answers as short paths through
##   the layer, in approaches()' format (spec section 8: "ApproachCheck sweeps
##   those too"); `gates` are what that answer opens or passes.
## - job_routes(): for each job, at least two ways from the van to it, each
##   starting along a different way in (test_grand_bank_layers).
##
## Paths are unmirrored floor points: [Vector3, "crouch"] in a duct,
## [Vector3, "climb"] on a ladder or a hop, [Vector3, "drop"] in the air.

const B1 := -3.7
const B2 := -7.4
const ONE := 3.7
const TWO := 7.4
const VAN := Vector3(0, 0, 3)

## The jobs: [id, name, where, floor point (unmirrored), lying on (height over the floor), locked by].
const JOBS := [
	["box_404", "Box 404", "the safe-deposit hall, downstairs", Vector3(26.4, B1, -7), 0.0, ""],
	["founders_ledger", "The Founder's ledger", "the archives", Vector3(-8, B1, -4), 0.0, ""],
	["signet_stamp", "The president's signet stamp", "the president's desk, top floor", Vector3(16.6, TWO, -20), 0.8, ""],
	["timelock_tape", "The time-lock tape", "the server room, first floor", Vector3(5, ONE, -46), 0.0, ""],
	["misprint_sheet", "The misprinted banknote sheet", "the counting room, downstairs", Vector3(26, B1, -26), 0.0, ""],
	["bond_plate", "The bond plate", "the bullion cage, in the vault", Vector3(0, B2, -9.4), 0.0, "bullion_cage"],
]


## The six jobs in Level.jobs()' format, `pos` mirrored by `lvl`.
static func jobs(lvl: Level) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for j: Array in JOBS:
		var d := {"id": j[0], "name": j[1], "where": j[2], "kind": "item",
			"pos": lvl._m(j[3] + Vector3(0, float(j[4]) + 0.25, 0)), "value": 0, "light": true}
		if j[5] != "":
			d["locked_by"] = j[5]
		out.append(d)
	return out


# --- The layers' answers ----------------------------------------------------------------

## {layer, id, answer ("tool", "social", "physical"), gates, path} for every
## answer that is a different way through (answers at the same gate, like the
## lockpicks and the key on the day gate, share one).
static func layer_routes() -> Array[Dictionary]:
	var stair_a: Array = [Vector3(-10.5, B1, -34)]
	stair_a.append_array(GBWaysIn.stair_down(GBWaysIn.A_W, GBWaysIn.A_E, -1, -2))
	stair_a.append_array([Vector3(-10.5, B2, -34), Vector3(-13.5, B2, -34), Vector3(-13.5, B2, -46), Vector3(-10, B2, -46), Vector3(-7, B2, -46)])
	var hoist := [Vector3(21, 0, -39), Vector3(19.5, 0, -39), [Vector3(17, 0, -39), "climb"], [Vector3(17, B2, -39), "climb"],
		Vector3(14.5, B2, -39), Vector3(9.5, B2, -38), Vector3(4, B2, -38)]
	return [
		# 1: the staff line.
		_r(1, "teller_gate", "tool", ["teller_gate_e"], [Vector3(10.8, 0, -18.4), Vector3(10.8, 0, -21.6)]),
		_r(1, "counter", "physical", [], [Vector3(4, 0, -18.6), [Vector3(4, 1.1, -18.6), "climb"], [Vector3(4, 1.1, -20.7), "drop"],
			[Vector3(4, 0, -20.7), "drop"], Vector3(4, 0, -22.5)]),
		_r(1, "mezzanine_drop", "physical", [], [Vector3(5, ONE, -20.9), [Vector3(5, ONE + 0.95, -20.9), "climb"],
			[Vector3(5, ONE + 0.95, -19.5), "drop"], [Vector3(5, 1.1, -19.5), "drop"], [Vector3(5, 1.1, -20.7), "drop"],
			[Vector3(5, 0, -20.7), "drop"], Vector3(5, 0, -22.5)]),
		_r(1, "janitor_vent", "physical", ["janitor_vent"], [Vector3(-14, 0, -21.5), [Vector3(-14, 0, -23.2), "crouch"],
			[Vector3(-14, 0, -24.8), "crouch"], Vector3(-14, 0, -27)]),
		_r(1, "staff_upstairs", "tool", ["staff_mez_mgr"], [Vector3(-6, ONE, -21.6), Vector3(-6, ONE, -26)]),
		# 2: the day gate.
		_r(2, "day_gate", "tool", ["day_gate"], [Vector3(4, B1, -38.5), Vector3(4, B1, -41.5)]),
		_r(2, "laundry_vent", "physical", ["laundry_vent"], [Vector3(-6, B1, -38), [Vector3(-6, B1, -39.3), "crouch"],
			[Vector3(-6, B1, -40.7), "crouch"], Vector3(-6, B1, -42)]),
		_r(2, "stair_a_chain", "physical", ["stair_a_chain"], stair_a),
		_r(2, "hoist_shaft", "physical", ["hoist_gate"], hoist),
		_r(2, "tunnel", "physical", ["tunnel_grille"], [Vector3(-22, B2, -30), Vector3(-22, B2, -42), Vector3(-18.5, B2, -42),
			Vector3(-13.5, B2, -46), Vector3(-7, B2, -46)]),
		# 3: the time-lock gate (the window, the clock, the laptop, the drill, the
		# charge and the inside release all open the gate itself).
		_r(3, "timelock_gate", "tool", ["timelock_gate"], [Vector3(0, B2, -42), Vector3(0, B2, -38.5)]),
		_r(3, "hoist_shaft", "physical", ["hoist_gate"], hoist),
		# 4: the man-trap (cycled, held by its panel or the override).
		_r(4, "man_trap", "tool", ["mantrap_out", "mantrap_in"], [Vector3(0, B2, -37.5), Vector3(0, B2, -30.5)]),
		_r(4, "cart_hatch", "physical", ["cart_hatch"], [Vector3(5, B2, -38), [Vector3(5, B2, -36.8), "crouch"],
			[Vector3(5, B2, -31.2), "crouch"], Vector3(5, B2, -30)]),
		_r(4, "booth_door", "physical", ["booth_door"], [Vector3(-10.5, B2, -34), Vector3(-5, B2, -34), Vector3(-5, B2, -30.5)]),
		# 5: the vault door (whatever the lock, then the wheel), or the spur's wall.
		_r(5, "vault_door", "tool", ["vault_door"], [Vector3(0, B2, -26), Vector3(0, B2, -21)]),
		_r(5, "spur_wall", "physical", ["spur_wall"], [Vector3(-22, B2, -10), Vector3(-22, B2, -14), Vector3(-18, B2, -14),
			Vector3(-9, B2, -14), Vector3(-5, B2, -14)]),
		# 6: the cage (cut, unlocked or forced), or a bar through the bars.
		_r(6, "cage_gate", "tool", ["bullion_cage"], [Vector3(0, B2, -14), Vector3(0, B2, -10)]),
		_r(6, "through_the_bars", "physical", [], [Vector3(3.5, B2, -14.5), Vector3(3.5, B2, -12.7)]),
	]


static func _r(layer: int, id: String, answer: String, gates: Array, path: Array) -> Dictionary:
	return {"layer": layer, "id": id, "answer": answer, "gates": gates, "path": path}


# --- The jobs' routes -------------------------------------------------------------------

## A way in's path up to (not including) point index `upto`.
static func _head(approach_id: String, upto: int) -> Array:
	for a in GBWaysIn.approaches():
		if a.id == approach_id:
			return a.path.slice(0, upto)
	return []


static func _cat(parts: Array) -> Array:
	var out: Array = []
	for p: Array in parts:
		out.append_array(p)
	return out


## {job, via (an approaches() id), gates, path}: two or more per job.
static func job_routes() -> Array[Dictionary]:
	var deposit_to_sdh := _head("deposit", 7)  # ... down the marble stair to (24, B1, -10)
	var stair_b_to_b1 := GBWaysIn.stair_down(GBWaysIn.B_W, GBWaysIn.B_E, 0, -1)
	var to_cnt := [Vector3(GBWaysIn.B_E, B1, -34), Vector3(13.5, B1, -34), Vector3(14, B1, -30), Vector3(14, B1, -28),
		Vector3(17.5, B1, -28), Vector3(25.4, B1, -26)]
	var gallery_to_prs := [Vector3(10.5, TWO, -2.2), Vector3(10.5, TWO, -4), Vector3(13.5, TWO, -4), Vector3(13, TWO, -7),
		Vector3(13, TWO, -9.2), Vector3(13, TWO, -21.2), Vector3(16.6, TWO, -21.2)]
	var core_to_srv := [Vector3(2, ONE, -34), Vector3(2, ONE, -38), Vector3(2, ONE, -41.5), Vector3(5, ONE, -45.4)]
	var vault_in_bay: Array = GBWaysIn.approaches()[6].path.duplicate()
	var vault_in_subway := _head("subway", 99)
	var routes: Array[Dictionary] = [
		{"job": "box_404", "via": "deposit", "gates": [], "path": _cat([deposit_to_sdh, [Vector3(26.4, B1, -10), Vector3(26.4, B1, -7.6)]])},
		{"job": "box_404", "via": "staff", "gates": ["staff_door", "staff_sdr_sec"], "path": _cat([_head("staff", 5),
			[Vector3(26, 0, -13.5), Vector3(26, 0, -10.5), Vector3(26.2, 0, -2), Vector3(24, 0, -2), Vector3(24, 0, -3), Vector3(24, B1, -9),
			Vector3(24, B1, -10), Vector3(26.4, B1, -10), Vector3(26.4, B1, -7.6)]])},
		{"job": "founders_ledger", "via": "deposit", "gates": ["deposit_grille"], "path": _cat([_head("deposit", 10), [Vector3(-8, B1, -4.6)]])},
		{"job": "founders_ledger", "via": "cellar", "gates": ["cellar_hatch", "cellar_wall"], "path": _cat([_head("cellar", 10), [Vector3(-8, B1, -4.6)]])},
		{"job": "signet_stamp", "via": "front", "gates": [], "path": _cat([_head("front", 3), [Vector3(4.5, 0, -13.2), Vector3(6.8, 0, -13.2), Vector3(6.8, 0, -12),
			Vector3(6.8, ONE, -4), Vector3(6.8, ONE, -2.4), Vector3(10, ONE, -2.4), Vector3(10, ONE, -20.8), Vector3(0, ONE, -20.8),
			Vector3(0, ONE, -22.5), Vector3(1, ONE, -22.5), Vector3(7, TWO, -22.5), Vector3(8.5, TWO, -22.5), Vector3(8.5, TWO, -13.5),
			Vector3(8.6, TWO, -12.58), Vector3(9.5, TWO, -12), Vector3(9.5, TWO, -2.2)], gallery_to_prs])},
		{"job": "signet_stamp", "via": "scaffold", "gates": ["terrace_door_board"], "path": _cat([GBWaysIn._scaffold_up(),
			[Vector3(-22, TWO, -30), Vector3(-22, TWO, -12), Vector3(-19, TWO, -12), Vector3(-13, TWO, -12), Vector3(-11, TWO, -12),
			Vector3(-9.5, TWO, -12), Vector3(-9.5, TWO, -2.2)], gallery_to_prs])},
		{"job": "timelock_tape", "via": "escape", "gates": ["escape_flight", "escape_window"], "path": _cat([_head("escape", 11),
			[Vector3(11.3, ONE, -34), Vector3(6.5, ONE, -34)], core_to_srv])},
		{"job": "timelock_tape", "via": "scaffold", "gates": ["skylight_trd"], "path": _cat([_head("scaffold", 18),
			[Vector3(-9.2, ONE, -34), Vector3(-6.5, ONE, -34)], core_to_srv])},
		{"job": "misprint_sheet", "via": "staff", "gates": ["staff_door"], "path": _cat([_head("staff", 8), stair_b_to_b1, to_cnt])},
		{"job": "misprint_sheet", "via": "dock", "gates": ["dock_door"], "path": _cat([_head("dock", 8), stair_b_to_b1, to_cnt])},
		{"job": "bond_plate", "via": "bay", "gates": ["roller_door", "hoist_gate", "mantrap_out", "mantrap_in", "vault_door", "bullion_cage"],
			"path": _cat([vault_in_bay, [Vector3(0, B2, -10)]])},
		{"job": "bond_plate", "via": "subway", "gates": ["kiosk_gate", "tunnel_grille", "timelock_gate", "mantrap_out", "mantrap_in",
			"vault_door", "bullion_cage"], "path": _cat([vault_in_subway, [Vector3(0, B2, -10)]])},
	]
	return routes
