class_name GBRoomRoles
extends Node
## Every major room of the Grand Bank serves the vault (vault-routes spec,
## docs/superpowers/specs/2026-12-03-grand-bank-vault-routes-design.md, section
## 1; #461): one data row per room (62), with what it contributes (a key, a
## fact, a lever, a way, a tool or a vault layer), which layers it answers, the
## seed choice that moves it, its interactable's floor point and the scripts
## that build it (one per room, under scripts/levels/grand_bank/roles/).
##
## The room tracks write those scripts; this table already lists their paths,
## so a room built later just appears: build() loads every row's scripts that
## exist and calls their `static func build(lvl: GrandBankLevel) -> void`.
## Keep rows (status "T", no new mechanic) point at the existing machine and
## have no scripts.
##
## Pure data and rules (unit-tested without scenes), plus one node in the level
## ("RoomRoles") that later tasks hang synced state on.

const ROLE_KEY := "KEY"
const ROLE_CODE := "CODE"
const ROLE_POWER := "POWER"
const ROLE_LURE := "LURE"
const ROLE_ROUTE := "ROUTE"
const ROLE_TOOL := "TOOL"
const ROLE_VAULT := "VAULT"
const ROLES: Array[String] = [ROLE_KEY, ROLE_CODE, ROLE_POWER, ROLE_LURE, ROLE_ROUTE, ROLE_TOOL, ROLE_VAULT]

## Layers: 1-6 are the vault's (GBLayers); 0 the way in, 7 the way out, 8 a rescue (the Clink).
const LAYER_IN := 0
const LAYER_OUT := 7
const LAYER_RESCUE := 8

const ROLES_DIR := "res://scripts/levels/grand_bank/roles/"

## Keyring keys a room can give (GBKeyring.NAMES covers every one).
const KEYS: Array[String] = ["day_gate_key", "badge", "president_key", "cabinet_key", "clerk_key", "engineer_card",
	"appointment_slip", "vip_pass", "inspection_order", "maintenance_key", "override_key", "cuff_keys"]
## Notebook facts (GBKeyring.NOTES covers every one).
const NOTES: Array[String] = ["digit_1", "digit_2", "digit_3", "dial_manual", "locker_no", "timelock_code", "inspection_time"]
## Lever ids (GBLever.lever_id), one per LURE and POWER room: the room's script name.
const LEVERS: Array[String] = ["hal_crash", "caf_decaf", "can_bell", "trd_rush", "gbr_donuts", "lng_anthem", "cld_cold",
	"pmp_valve", "srv_reboot", "ctl_lasers", "pln_breaker"]
## What players call each lever (the prep board: "the breaker: 41 s").
const LEVER_NAMES := {
	"hal_crash": {"name": "the chandelier"}, "caf_decaf": {"name": "the decaf"}, "can_bell": {"name": "the lunch bell"},
	"trd_rush": {"name": "the SELL! bell"}, "gbr_donuts": {"name": "the donuts"}, "lng_anthem": {"name": "the anthem"},
	"cld_cold": {"name": "the freezer"}, "pmp_valve": {"name": "the flood"}, "srv_reboot": {"name": "the camera reboot"},
	"ctl_lasers": {"name": "the laser switch"}, "pln_breaker": {"name": "the breaker"},
}
## Tools and items found on site: the van's tools (Tools.DEFS) plus these.
const SITE_ITEMS: Array[String] = ["pallet_jack", "spare_radio", "coffee_tray", "donut_box", "flare"]

## The new seed choices (spec section 1): name -> option count. `second_key` grew from 2 (GBLayers).
const CHOICES := {"digits": 3, "badge_locker": 12, "lost_property": 3, "stores_cutters": 2, "second_key": 3,
	"inspection": 3, "delivery": 2}

## The tools that answer each vault layer (GBLayers' table), for answers_for().
const LAYER_TOOLS := {
	1: ["lockpicks", "keycard_cloner"],
	2: ["laptop", "lockpicks"],
	3: ["laptop", "thermal_charge", "drill"],
	4: ["laptop", "jammer"],
	5: ["drill"],
	6: ["bolt_cutters"],
}

## The vault's layers by name (the prep board's rows).
const LAYER_NAMES := {1: {"name": "The staff line"}, 2: {"name": "The day gate"}, 3: {"name": "The time lock"},
	4: {"name": "The man-trap"}, 5: {"name": "The vault door"}, 6: {"name": "The bullion cage"}}

## One row per major room (spec section 3 and Appendix A): {name, storey, roles,
## layers, gives, choice ([name, options] or []), spot (unmirrored floor point of
## its interactable, on the navmesh), scripts, status (before this work: T tied,
## W weak, N none)}.
const ROWS := {
	# --- The roof (3) ---
	"BEL": {"name": "The belvedere", "storey": 3, "roles": [ROLE_ROUTE], "layers": [LAYER_IN], "gives": [], "choice": [],
		"spot": Vector3(0, 11.1, -0.5), "scripts": [], "status": "T"},
	"HEL": {"name": "Helipad", "storey": 3, "roles": [ROLE_ROUTE], "layers": [LAYER_OUT], "gives": ["flare"], "choice": [],
		"spot": Vector3(14, 11.1, -38), "scripts": [ROLES_DIR + "hel_chopper.gd"], "status": "N"},
	"PLN": {"name": "Plant deck", "storey": 3, "roles": [ROLE_POWER], "layers": [4], "gives": ["pln_breaker"], "choice": [],
		"spot": Vector3(-16, 11.1, -34), "scripts": [ROLES_DIR + "pln_breaker.gd"], "status": "N"},
	# --- The executive floor (2) ---
	"BRD": {"name": "Boardroom", "storey": 2, "roles": [ROLE_KEY], "layers": [5], "gives": ["cabinet_key"], "choice": ["second_key", 3],
		"spot": Vector3(-16, 7.4, -11), "scripts": [ROLES_DIR + "brd_box.gd"], "status": "W"},
	"CMP": {"name": "Company secretary", "storey": 2, "roles": [ROLE_KEY], "layers": [4, 5], "gives": ["inspection_order", "cabinet_key"],
		"choice": [], "spot": Vector3(0, 7.4, -42), "scripts": [ROLES_DIR + "cmp_seal.gd"], "status": "N"},
	"DIN": {"name": "Executive dining", "storey": 2, "roles": [ROLE_ROUTE], "layers": [LAYER_OUT], "gives": [], "choice": [],
		"spot": Vector3(-14, 7.4, -42), "scripts": [], "status": "N"},
	"GAL": {"name": "Executive gallery", "storey": 2, "roles": [ROLE_ROUTE], "layers": [1], "gives": [], "choice": [],
		"spot": Vector3(0, 7.4, -22), "scripts": [ROLES_DIR + "gal_rope.gd"], "status": "W"},
	"LNG": {"name": "Executive lounge", "storey": 2, "roles": [ROLE_LURE], "layers": [5], "gives": ["lng_anthem"], "choice": [],
		"spot": Vector3(-1, 7.4, -28), "scripts": [ROLES_DIR + "lng_anthem.gd"], "status": "W"},
	"PRS": {"name": "President's office", "storey": 2, "roles": [ROLE_KEY], "layers": [5], "gives": ["president_key"], "choice": [],
		"spot": Vector3(16, 7.4, -13), "scripts": [], "status": "T"},
	"PVU": {"name": "The Founder's Room", "storey": 2, "roles": [ROLE_CODE], "layers": [5], "gives": ["digit_3"], "choice": [],
		"spot": Vector3(0, 7.4, 1.5), "scripts": [ROLES_DIR + "pvu_plaque.gd"], "status": "N"},
	"SCY": {"name": "Secretary's room", "storey": 2, "roles": [ROLE_CODE], "layers": [4], "gives": ["inspection_time"],
		"choice": ["inspection", 3], "spot": Vector3(16, 7.4, -6), "scripts": [ROLES_DIR + "scy_diary.gd"], "status": "N"},
	"VPO": {"name": "Vice-presidents' offices", "storey": 2, "roles": [ROLE_CODE], "layers": [5], "gives": ["digit_1", "digit_2"],
		"choice": ["digits", 3], "spot": Vector3(15, 7.4, -42), "scripts": [ROLES_DIR + "vpo_digits.gd"], "status": "N"},
	# --- The first floor (1) ---
	"ARM": {"name": "Armoury", "storey": 1, "roles": [ROLE_TOOL, ROLE_KEY], "layers": [LAYER_RESCUE, 5], "gives": ["cuff_keys", "spare_radio", "cabinet_key"],
		"choice": [], "spot": Vector3(21.3, 3.7, -36.8), "scripts": [ROLES_DIR + "arm_locker.gd"], "status": "N"},
	"BRK": {"name": "Staff break room", "storey": 1, "roles": [ROLE_CODE], "layers": [4], "gives": ["locker_no"], "choice": ["shift_change", 2],
		"spot": Vector3(6, 3.7, -28), "scripts": [ROLES_DIR + "brk_rota.gd"], "status": "N"},
	"CLK": {"name": "The Clink", "storey": 1, "roles": [ROLE_VAULT], "layers": [LAYER_RESCUE], "gives": [], "choice": [],
		"spot": Vector3(22, 3.7, -29.5), "scripts": [], "status": "T"},
	"CTL": {"name": "Security control room", "storey": 1, "roles": [ROLE_POWER], "layers": [4], "gives": ["ctl_lasers"], "choice": [],
		"spot": Vector3(22, 3.7, -15), "scripts": [ROLES_DIR + "ctl_lasers.gd"], "status": "T"},
	"GBR": {"name": "Guards' break room", "storey": 1, "roles": [ROLE_LURE, ROLE_KEY], "layers": [4], "gives": ["gbr_donuts", "override_key"],
		"choice": [], "spot": Vector3(17.5, 3.7, -44.5), "scripts": [ROLES_DIR + "gbr_donuts.gd", ROLES_DIR + "gbr_cabinet.gd"], "status": "N"},
	"MEZ": {"name": "Mezzanine gallery", "storey": 1, "roles": [ROLE_ROUTE], "layers": [1], "gives": [], "choice": [],
		"spot": Vector3(0, 3.7, -2), "scripts": [], "status": "T"},
	"MGR": {"name": "Branch manager's office", "storey": 1, "roles": [ROLE_CODE], "layers": [1, 5], "gives": [], "choice": [],
		"spot": Vector3(-6, 3.7, -28), "scripts": [], "status": "T"},
	"PAV": {"name": "Pavilion room", "storey": 1, "roles": [ROLE_CODE], "layers": [LAYER_OUT], "gives": [], "choice": [],
		"spot": Vector3(0, 3.7, 1.5), "scripts": [ROLES_DIR + "pav_lookout.gd"], "status": "N"},
	"PVT": {"name": "Private banking lounge", "storey": 1, "roles": [ROLE_KEY], "layers": [4], "gives": ["vip_pass"], "choice": [],
		"spot": Vector3(20, 3.7, -4.5), "scripts": [ROLES_DIR + "pvt_fennimore.gd"], "status": "N"},
	"REN": {"name": "Wing under renovation", "storey": 1, "roles": [ROLE_TOOL], "layers": [3, 5], "gives": ["drill", "thermal_charge"],
		"choice": [], "spot": Vector3(-22, 3.7, -42), "scripts": [ROLES_DIR + "ren_kit.gd"], "status": "N"},
	"SRV": {"name": "Server room", "storey": 1, "roles": [ROLE_POWER], "layers": [3, 4], "gives": ["srv_reboot"], "choice": [],
		"spot": Vector3(0, 3.7, -44), "scripts": [ROLES_DIR + "srv_reboot.gd"], "status": "T"},
	"TRD": {"name": "Trading floor", "storey": 1, "roles": [ROLE_LURE], "layers": [1, 2], "gives": ["trd_rush"], "choice": [],
		"spot": Vector3(-24, 3.7, -12), "scripts": [ROLES_DIR + "trd_rush.gd"], "status": "W"},
	"TUB": {"name": "Tube Exchange", "storey": 1, "roles": [ROLE_ROUTE], "layers": [3, 4, 5], "gives": [], "choice": [],
		"spot": Vector3(-22, 3.7, -30), "scripts": [ROLES_DIR + "tub_station.gd"], "status": "W"},
	# --- The ground floor (G) ---
	"ATM": {"name": "ATM lobby", "storey": 0, "roles": [ROLE_KEY], "layers": [2], "gives": ["engineer_card"], "choice": [],
		"spot": Vector3(-14, 0, -6), "scripts": [ROLES_DIR + "atm_card.gd"], "status": "W"},
	"BAY": {"name": "Armoured-car bay", "storey": 0, "roles": [ROLE_ROUTE], "layers": [LAYER_IN, 2, LAYER_OUT], "gives": [],
		"choice": ["delivery", 2], "spot": Vector3(22, 0, -32.5), "scripts": [ROLES_DIR + "bay_delivery.gd"], "status": "W"},
	"CAF": {"name": "Penny's Cafe", "storey": 0, "roles": [ROLE_LURE], "layers": [4], "gives": ["caf_decaf", "coffee_tray"], "choice": [],
		"spot": Vector3(-22, 0, -6), "scripts": [ROLES_DIR + "caf_decaf.gd"], "status": "N"},
	"CAN": {"name": "Canteen and kitchen", "storey": 0, "roles": [ROLE_LURE], "layers": [1, 2], "gives": ["can_bell", "donut_box"],
		"choice": [], "spot": Vector3(-22, 0, -42), "scripts": [ROLES_DIR + "can_bell.gd"], "status": "N"},
	"CSH": {"name": "Cash office", "storey": 0, "roles": [ROLE_CODE], "layers": [3], "gives": ["timelock_code"], "choice": [],
		"spot": Vector3(0, 0, -28), "scripts": [ROLES_DIR + "csh_diary.gd"], "status": "W"},
	"HAL": {"name": "Grand hall", "storey": 0, "roles": [ROLE_LURE], "layers": [1], "gives": ["hal_crash"], "choice": [],
		"spot": Vector3(0, 0, -10), "scripts": [ROLES_DIR + "hal_crash.gd"], "status": "T"},
	"LOA": {"name": "Loans hall", "storey": 0, "roles": [ROLE_KEY], "layers": [2], "gives": ["appointment_slip"], "choice": [],
		"spot": Vector3(-16, 0, -15), "scripts": [ROLES_DIR + "loa_loan.gd"], "status": "N"},
	"LOK": {"name": "Staff lockers", "storey": 0, "roles": [ROLE_KEY], "layers": [4], "gives": ["badge"], "choice": ["badge_locker", 12],
		"spot": Vector3(0, 0, -44), "scripts": [ROLES_DIR + "lok_lockers.gd"], "status": "N"},
	"MAI": {"name": "Mail room", "storey": 0, "roles": [ROLE_KEY], "layers": [6], "gives": ["clerk_key"], "choice": [],
		"spot": Vector3(-22, 0, -30), "scripts": [ROLES_DIR + "mai_parcel.gd"], "status": "W"},
	"PGC": {"name": "Pigeon Court", "storey": 0, "roles": [ROLE_ROUTE], "layers": [LAYER_OUT], "gives": [], "choice": [],
		"spot": Vector3(-17, 0, -21), "scripts": [ROLES_DIR + "pgc_skip.gd"], "status": "W"},
	"PLS": {"name": "Pallet store", "storey": 0, "roles": [ROLE_TOOL], "layers": [6, LAYER_OUT], "gives": ["pallet_jack"], "choice": [],
		"spot": Vector3(22.5, 0, -45.5), "scripts": [ROLES_DIR + "pls_jack.gd"], "status": "N"},
	"SDR": {"name": "Safe-deposit reception", "storey": 0, "roles": [ROLE_ROUTE], "layers": [2], "gives": [], "choice": [],
		"spot": Vector3(20, 0, -6), "scripts": [ROLES_DIR + "sdr_desk.gd"], "status": "N"},
	"SEC": {"name": "Security lobby", "storey": 0, "roles": [ROLE_TOOL], "layers": [3, 5, 6], "gives": ["lockpicks", "bolt_cutters", "jammer"],
		"choice": ["lost_property", 3], "spot": Vector3(14, 0, -18), "scripts": [ROLES_DIR + "sec_lost_property.gd"], "status": "W"},
	"TLR": {"name": "Teller aisle", "storey": 0, "roles": [ROLE_KEY], "layers": [1], "gives": [], "choice": [],
		"spot": Vector3(0, 0, -22), "scripts": [], "status": "T"},
	# --- The lower ground floor (B1) ---
	"ARC": {"name": "Archives", "storey": -1, "roles": [ROLE_CODE], "layers": [5], "gives": [], "choice": [],
		"spot": Vector3(0.3, -3.7, -12), "scripts": [], "status": "T"},
	"CEL": {"name": "Cafe cellar", "storey": -1, "roles": [ROLE_ROUTE], "layers": [LAYER_IN, 2], "gives": [], "choice": [],
		"spot": Vector3(-18, -3.7, -6.8), "scripts": [ROLES_DIR + "cel_ramp.gd"], "status": "N"},
	"CHK": {"name": "Checkpoint", "storey": -1, "roles": [ROLE_VAULT], "layers": [2], "gives": ["day_gate_key"], "choice": [],
		"spot": Vector3(4, -3.7, -38), "scripts": [], "status": "T"},
	"CLD": {"name": "Cold store", "storey": -1, "roles": [ROLE_LURE], "layers": [3, 4, 5], "gives": ["cld_cold"], "choice": [],
		"spot": Vector3(-20.3, -3.7, -42.3), "scripts": [ROLES_DIR + "cld_cold.gd"], "status": "W"},
	"CNT": {"name": "Counting room", "storey": -1, "roles": [ROLE_KEY], "layers": [6], "gives": ["clerk_key"], "choice": [],
		"spot": Vector3(23, -3.7, -39), "scripts": [], "status": "T"},
	"COI": {"name": "Coin store", "storey": -1, "roles": [ROLE_ROUTE], "layers": [LAYER_OUT], "gives": [], "choice": [],
		"spot": Vector3(22, -3.7, -44), "scripts": [ROLES_DIR + "coi_counterweight.gd"], "status": "W"},
	"LAU": {"name": "Laundry", "storey": -1, "roles": [ROLE_ROUTE], "layers": [2], "gives": [], "choice": [],
		"spot": Vector3(-6, -3.7, -38), "scripts": [], "status": "T"},
	"RDG": {"name": "Reading room", "storey": -1, "roles": [ROLE_CODE], "layers": [5], "gives": ["dial_manual"], "choice": [],
		"spot": Vector3(0, -3.7, -28), "scripts": [ROLES_DIR + "rdg_catalogue.gd"], "status": "N"},
	"SDH": {"name": "Safe-deposit hall", "storey": -1, "roles": [ROLE_VAULT], "layers": [2], "gives": [], "choice": [],
		"spot": Vector3(20, -3.7, -12), "scripts": [], "status": "T"},
	"STR": {"name": "Stores", "storey": -1, "roles": [ROLE_TOOL], "layers": [6], "gives": ["bolt_cutters"], "choice": ["stores_cutters", 2],
		"spot": Vector3(-20, -3.7, -30.8), "scripts": [ROLES_DIR + "str_cutters.gd"], "status": "N"},
	"VLB": {"name": "Vault lobby", "storey": -1, "roles": [ROLE_VAULT], "layers": [2, 3], "gives": [], "choice": [],
		"spot": Vector3(0.5, -3.7, -44), "scripts": [], "status": "T"},
	# --- The vault level (B2) ---
	"BTH": {"name": "Control booth", "storey": -2, "roles": [ROLE_VAULT], "layers": [4], "gives": [], "choice": [],
		"spot": Vector3(-5, -7.4, -34), "scripts": [], "status": "T"},
	"BUL": {"name": "Bullion passage", "storey": -2, "roles": [ROLE_VAULT], "layers": [6, LAYER_OUT], "gives": [], "choice": [],
		"spot": Vector3(12, -7.4, -38), "scripts": [], "status": "T"},
	"CHT": {"name": "Cart hatch", "storey": -2, "roles": [ROLE_VAULT], "layers": [4], "gives": [], "choice": [],
		"spot": Vector3(3.8, -7.4, -34), "scripts": [], "status": "T"},
	"GTH": {"name": "Gate hall", "storey": -2, "roles": [ROLE_VAULT], "layers": [3], "gives": [], "choice": [],
		"spot": Vector3(0, -7.4, -38), "scripts": [], "status": "T"},
	"LLB": {"name": "Lower lobby", "storey": -2, "roles": [ROLE_VAULT], "layers": [3], "gives": [], "choice": [],
		"spot": Vector3(-0.2, -7.4, -43.9), "scripts": [], "status": "T"},
	"MTR": {"name": "Man-trap", "storey": -2, "roles": [ROLE_VAULT], "layers": [4], "gives": [], "choice": [],
		"spot": Vector3(0, -7.4, -34), "scripts": [], "status": "T"},
	"PLT": {"name": "Plant room", "storey": -2, "roles": [ROLE_KEY], "layers": [4], "gives": ["maintenance_key"], "choice": [],
		"spot": Vector3(20, -7.4, -44), "scripts": [ROLES_DIR + "plt_key.gd"], "status": "N"},
	"PMP": {"name": "Pump room", "storey": -2, "roles": [ROLE_LURE], "layers": [3, 4], "gives": ["pmp_valve"], "choice": [],
		"spot": Vector3(-16, -7.4, -40), "scripts": [ROLES_DIR + "pmp_valve.gd"], "status": "N"},
	"ROT": {"name": "The rotunda", "storey": -2, "roles": [ROLE_VAULT], "layers": [5], "gives": [], "choice": [],
		"spot": Vector3(0, -7.4, -28), "scripts": [], "status": "T"},
	"SPR": {"name": "The spur", "storey": -2, "roles": [ROLE_ROUTE], "layers": [5], "gives": [], "choice": [],
		"spot": Vector3(-14, -7.4, -14), "scripts": [], "status": "T"},
	"TUN": {"name": "The old bullion tunnel", "storey": -2, "roles": [ROLE_ROUTE], "layers": [2, 5], "gives": [], "choice": [],
		"spot": Vector3(-22, -7.4, -17), "scripts": [], "status": "T"},
	"VLT": {"name": "The vault", "storey": -2, "roles": [ROLE_VAULT], "layers": [5, 6], "gives": [], "choice": [],
		"spot": Vector3(0, -7.4, -16), "scripts": [], "status": "T"},
}


## Where the crew stands once it is past each vault layer (#464): [storey,
## room code] pairs (unmirrored plan codes). The layers nest, so standing past
## layer N passes every layer before it too. Layer 6 is the cage itself (GBLayers.CAGE).
const LAYER_BEYOND := {
	1: [[0, "TLR"], [0, "CSH"], [0, "WCO"], [0, "LOK"], [1, "MGR"], [1, "BRK"]],
	2: [[-1, "VLB"]],
	3: [[-2, "GTH"], [-2, "BUL"]],
	4: [[-2, "ROT"]],
	5: [[-2, "VLT"]],
}
## How often the host checks where the crew stands (Hz).
const PASS_HZ := 4.0

var lvl: GrandBankLevel
var heist: Node

# Synced
## The vault layers the crew has got past (once past, always past this heist).
var passed := PackedInt32Array()

var _acc := 0.0


## Build the "RoomRoles" node, then every room's scripts that exist.
static func build(level: GrandBankLevel) -> GBRoomRoles:
	var node := GBRoomRoles.new()
	node.name = "RoomRoles"
	node.lvl = level
	node.heist = level.heist
	level.add_child(node, true)
	build_rooms(level, ROWS)
	return node


func _ready() -> void:
	preload("res://scripts/net_util.gd").add_sync(self, [".:passed"])


## Every peer, on Play again.
func reset() -> void:
	passed = PackedInt32Array()
	_acc = 0.0


func _physics_process(delta: float) -> void:
	if heist == null or lvl == null or not multiplayer.is_server() or not heist.is_active():
		return
	_acc += delta
	if _acc < 1.0 / PASS_HZ:
		return
	_acc = 0.0
	var at: Array[Vector3] = []
	for p in heist.get_players():
		at.append(lvl.to_local((p as Node3D).global_position))
	record(passed_layers(lvl.mirrored, at))


## Host: add `layers` to the passed set (each once, in order).
func record(layers: Array[int]) -> void:
	var out := passed.duplicate()
	for l in layers:
		if not l in out:
			out.append(l)
	if out.size() != passed.size():
		out.sort()
		passed = out
		print("[roles] the crew is past layer(s) %s" % [Array(passed)])


## The vault layers someone standing at any of `crew` (level space) is past:
## the deepest one they reach, and every layer before it. Pure.
static func passed_layers(mirrored: bool, crew: Array[Vector3]) -> Array[int]:
	var deepest := 0
	for p in crew:
		deepest = maxi(deepest, layer_past(mirrored, p))
	var out: Array[int] = []
	for l in range(1, deepest + 1):
		out.append(l)
	return out


## The deepest layer a point (level space) is past, 0 for none. Pure.
static func layer_past(mirrored: bool, p: Vector3) -> int:
	var x := -p.x if mirrored else p.x
	var k := Storey.of(p.y)
	if k == -2 and GBLayers.CAGE.has_point(Vector2(x, p.z)):
		return 6
	var code := GrandBankRooms.room_at(k, x, p.z)
	var best := 0
	for layer: int in LAYER_BEYOND:
		for e: Array in LAYER_BEYOND[layer]:
			if e[0] == k and e[1] == code:
				best = maxi(best, layer)
	return best


## Load each row's scripts that exist and call their static build(lvl). A
## script not written yet is skipped quietly (the room tracks add them).
static func build_rooms(lvl: GrandBankLevel, rows: Dictionary) -> void:
	for code: String in rows:
		for path: String in rows[code].scripts:
			if not ResourceLoader.exists(path):
				continue
			var s: Script = load(path)
			if s != null:
				s.call("build", lvl)


## Does `code`'s contribution work on this layout? Most always do; a few only
## on tonight's lock or a seed choice (spec section 1).
static func available(lvl: GrandBankLevel, code: String) -> bool:
	return available_on(code, choices_of(lvl))


## The choices available_on() reads, from a built (or probe) level.
static func choices_of(lvl: GrandBankLevel) -> Dictionary:
	var lock: String = lvl.vault_door.lock if lvl.vault_door != null else GBLayers.LOCKS[lvl.choice("vault_lock", GBLayers.LOCKS.size())]
	return {"lock": lock, "second_key": lvl.choice("second_key", CHOICES.second_key),
		"stores_cutters": lvl.choice("stores_cutters", CHOICES.stores_cutters), "inspection": lvl.choice("inspection", CHOICES.inspection)}


## The same, for layout seed `layout_seed`, without building it. Pure.
static func choices_for_seed(layout_seed: int) -> Dictionary:
	var probe := GrandBankLevel.new()
	probe.built_seed = layout_seed
	var out := choices_of(probe)
	probe.free()
	return out


## available() on a choices dictionary ({lock, second_key, stores_cutters}). Pure.
static func available_on(code: String, ch: Dictionary) -> bool:
	if not ROWS.has(code):
		return false
	match code:
		"VPO", "PVU", "RDG":
			return ch.get("lock", "") == "dial"  # the combination's digits and the maker's manual
		"PRS":
			return ch.get("lock", "") == "keys"
		"BRD":
			return ch.get("lock", "") == "keys" and ch.get("second_key", 0) == 2
		"STR":
			return ch.get("stores_cutters", 0) == 1
	return true


## Every key, note, lever and tool id that answers vault layer `layer` (1-6),
## from every room's row and the layer's tools. Pure.
static func answers_for(layer: int) -> Array[String]:
	var out: Array[String] = []
	for code: String in ROWS:
		var r: Dictionary = ROWS[code]
		if layer in r.layers:
			for id: String in r.gives:
				if not id in out:
					out.append(id)
	for id: String in LAYER_TOOLS.get(layer, []):
		if not id in out:
			out.append(id)
	return out


## The rooms whose contribution answers `layer` on these choices. Pure.
static func rooms_for(layer: int, ch: Dictionary) -> Array[String]:
	var out: Array[String] = []
	for code: String in ROWS:
		if layer in ROWS[code].layers and available_on(code, ch):
			out.append(code)
	return out


## `code`'s interactable's floor point in this layout (mirrored on odd seeds).
static func spot(lvl: Level, code: String) -> Vector3:
	return lvl._m(ROWS[code].spot) if ROWS.has(code) else Vector3.ZERO


## Is `id` something a room can give (a key, a note, a lever or an item)? Pure.
static func defined(id: String) -> bool:
	return id in KEYS or id in NOTES or id in LEVERS or id in SITE_ITEMS or Tools.DEFS.has(id)
