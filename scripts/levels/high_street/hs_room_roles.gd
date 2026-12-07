class_name HSRoomRoles
extends RefCounted
## The High Street Branch's room roles (#607; spec section 3 and 4): what each
## room gives the crew on the way to the vault, and which of the vault's layers
## it answers. Every room of HSRooms has a row, even when it only carries the
## crew through (ROUTE) or gives nothing (NONE): the route templates
## (HSVaultRoutes), the prep board and Heisting for Dummies read this.
##
## The vault's four layers (spec section 3), each with at least two answers on
## every seed, plus the cage inside the vault (layer 5):
##   1 the staff side (the tellers' gate, the staff corridor door)
##   2 the checkpoint at the vault stair's foot (B1)
##   3 the time-lock gate (B2)
##   4 the vault door
##   5 the bullion cage (inside: not one of the four, but routes and the board track it)
## Layer 0 is the way in, 7 the way out (as the Grand Bank's, so GBRouteTracker
## reads both).
##
## Tonight's choices (choices_for_seed, deterministic per layout): which upstairs
## room holds the combination's second digit, and where the bolt cutters are.
## The interactables that hand these over are built in stage 2 (#600-#604) and
## stage 3.3 (#608); the ids here are their contract.
##
## Pure data and rules (unit-tested without a scene). Names are translated where
## shown (I18n.t); this file is one of extract.py's data tables.

const ROLE_KEY := "KEY"
const ROLE_CODE := "CODE"
const ROLE_POWER := "POWER"
const ROLE_LURE := "LURE"
const ROLE_ROUTE := "ROUTE"
const ROLE_TOOL := "TOOL"
const ROLE_VAULT := "VAULT"
const ROLE_NONE := "NONE"

const LAYER_IN := 0
const LAYER_CAGE := 5
const LAYER_OUT := 7

## The vault's layers by name (the prep board's rows). The cage is listed too:
## the board shows it as the fifth pip, as the Grand Bank shows its cage.
const LAYER_NAMES := {1: {"name": "The staff side"}, 2: {"name": "The checkpoint"}, 3: {"name": "The time lock"},
	4: {"name": "The vault door"}, 5: {"name": "The bullion cage"}}

## The van's tools that answer each layer.
const LAYER_TOOLS := {
	1: ["lockpicks"],
	2: ["jammer"],
	3: ["drill"],
	4: ["drill", "thermal_charge"],
	5: ["bolt_cutters"],
}

## Keys (synced on the keyring), notes and levers (a window of seconds) this
## level hands out, by what players call them.
const KEYS := {
	"staff_badge": {"name": "a staff badge"},  # HSLayers' key_id too (2.1, #653)
	"day_gate_key": {"name": "the day-gate key"},
	"cage_key": {"name": "the counting room's cage key"},
}
const NOTES := {
	"staff_rota": {"name": "the staff rota"},
	"override_code": {"name": "the time lock's override code"},
	"timelock_window": {"name": "the time lock's window"},
	"digit_1": {"name": "a digit of the combination"},
	"digit_2": {"name": "a digit of the combination"},
	"digit_3": {"name": "a digit of the combination"},
}
const LEVERS := {
	"security_console": {"name": "the override, keyed in"},
	"plt_breaker": {"name": "the breaker: cameras dark"},
	"fire_alarm": {"name": "the fire drill"},
}

## Where tonight's second digit is (choice "digit_room") and the bolt cutters
## (choice "cutters").
const DIGIT_ROOMS: Array[String] = ["MTG", "LNG", "CNT1"]
const CUTTER_ROOMS: Array[String] = ["BOI", "DRF"]

## One row per room: {roles, layers (what it answers), gives (ids), choice
## ([choice, index] when tonight decides whether it gives)}, with why it's there
## as a comment. Every HSRooms code has a row.
const ROWS := {
	# --- Ground (0) ---
	"HAL": {"roles": [ROLE_ROUTE], "layers": [LAYER_IN, LAYER_OUT], "gives": [], "choice": []},  # the front door, customers in; the van out front
	"TLR": {"roles": [ROLE_KEY], "layers": [1], "gives": ["teller_gate"], "choice": []},  # the head teller opens the staff gate
	"LOA": {"roles": [ROLE_LURE], "layers": [1], "gives": [], "choice": []},  # the loans officer's queue: a distraction
	"COR": {"roles": [ROLE_ROUTE], "layers": [1], "gives": [], "choice": []},  # the staff corridor behind the tellers
	"LOK": {"roles": [ROLE_KEY], "layers": [1, 4], "gives": ["staff_badge"], "choice": []},  # the spare badge: the staff door, and the manager trusts it
	"BRK": {"roles": [], "layers": [], "gives": [], "choice": []},  # the break room
	"CSH": {"roles": [ROLE_CODE], "layers": [3], "gives": ["override_code"], "choice": []},  # the override code in the cash office's safe book
	"ANT": {"roles": [ROLE_ROUTE], "layers": [2], "gives": [], "choice": []},  # the vault stair down, behind glass
	"STE": {"roles": [ROLE_ROUTE], "layers": [], "gives": [], "choice": []},  # the staff stair
	"CAF": {"roles": [ROLE_ROUTE, ROLE_CODE], "layers": [LAYER_IN, 1], "gives": ["staff_rota"], "choice": []},  # the café next door; the staff rota on a table
	"CAK": {"roles": [ROLE_ROUTE], "layers": [LAYER_IN], "gives": [], "choice": []},  # the café kitchen, through to its freezer
	"FRZ": {"roles": [ROLE_ROUTE], "layers": [LAYER_IN], "gives": [], "choice": []},  # the walk-in freezer: boxes off the floor hatch, down its ladder (#823)
	"BIN": {"roles": [ROLE_ROUTE], "layers": [LAYER_IN, LAYER_OUT], "gives": [], "choice": []},  # the café's bin yard: its back door off the lane
	"YRD": {"roles": [ROLE_ROUTE], "layers": [LAYER_IN, LAYER_OUT], "gives": [], "choice": []},  # the yard gate, the loading dock
	"ALY": {"roles": [ROLE_ROUTE], "layers": [LAYER_OUT], "gives": [], "choice": []},  # the alley, the fire escape
	"LNE": {"roles": [ROLE_ROUTE], "layers": [LAYER_IN, LAYER_OUT], "gives": [], "choice": []},  # the back lane, by the café's bin yard
	# --- First floor (1) ---
	"MEZ": {"roles": [ROLE_LURE], "layers": [1], "gives": ["fire_alarm"], "choice": []},  # the fire alarm's call point
	"ATR": {"roles": [ROLE_NONE], "layers": [], "gives": [], "choice": []},  # the hall's void
	"COR1": {"roles": [ROLE_ROUTE], "layers": [], "gives": [], "choice": []},  # the office corridor behind the staff door
	"LWL": {"roles": [ROLE_ROUTE], "layers": [], "gives": [], "choice": []},  # the light-well over the antechamber
	"REC": {"roles": [ROLE_CODE], "layers": [4], "gives": ["digit_3"], "choice": []},  # the third digit in the records
	"MGR": {"roles": [ROLE_CODE, ROLE_KEY], "layers": [4], "gives": ["digit_1", "manager"], "choice": []},  # a digit on the desk; the manager himself
	"MTG": {"roles": [ROLE_CODE], "layers": [4], "gives": ["digit_2"], "choice": ["digit_room", 0]},  # the second digit, some nights
	"SEC": {"roles": [ROLE_POWER], "layers": [3], "gives": ["security_console"], "choice": []},  # the console: the override keyed in; the tapes
	"SS1": {"roles": [ROLE_ROUTE], "layers": [], "gives": [], "choice": []},  # the staff stair
	"CNT1": {"roles": [ROLE_CODE], "layers": [4], "gives": ["digit_2"], "choice": ["digit_room", 2]},  # the second digit, some nights
	"LNG": {"roles": [ROLE_CODE], "layers": [4], "gives": ["digit_2"], "choice": ["digit_room", 1]},  # the second digit, some nights
	"CFU": {"roles": [ROLE_NONE], "layers": [], "gives": [], "choice": []},  # the café's shut upper storey: no way in (#823)
	# --- B1, cash services (-1) ---
	"DEP": {"roles": [ROLE_KEY], "layers": [2], "gives": ["appointment"], "choice": []},  # the clerk walks a booked viewing past the checkpoint
	"SDR": {"roles": [ROLE_NONE], "layers": [], "gives": [], "choice": []},  # the strongroom: the public boxes on show (#836)
	"DST": {"roles": [ROLE_ROUTE], "layers": [], "gives": [], "choice": []},  # the deposit stair
	"SVC": {"roles": [ROLE_ROUTE], "layers": [], "gives": [], "choice": []},  # the service corridor
	"ARC": {"roles": [ROLE_CODE], "layers": [3], "gives": ["timelock_window"], "choice": []},  # the time lock's schedule, filed
	"CNT": {"roles": [ROLE_KEY], "layers": [5], "gives": ["cage_key"], "choice": []},  # the counting room's cage key
	"CHK": {"roles": [ROLE_KEY], "layers": [2], "gives": ["day_gate_key"], "choice": []},  # the checkpoint guard's key, frisked
	"SST": {"roles": [ROLE_ROUTE], "layers": [], "gives": [], "choice": []},  # the staff stair
	"BOI": {"roles": [ROLE_TOOL], "layers": [5], "gives": ["bolt_cutters"], "choice": ["cutters", 0]},  # bolt cutters, some nights
	"CEL": {"roles": [ROLE_ROUTE], "layers": [LAYER_IN], "gives": [], "choice": []},  # the old wine cellar: the boarded doorway behind its rack (#823)
	"MIN": {"roles": [ROLE_ROUTE], "layers": [LAYER_IN, LAYER_OUT], "gives": [], "choice": []},  # the forgotten coal workings; the old coal shaft up to the bin yard (#830)
	"TUN": {"roles": [ROLE_ROUTE], "layers": [LAYER_IN], "gives": [], "choice": []},  # the old coal tunnel, a crawl to the incline (#830)
	"HED": {"roles": [ROLE_ROUTE], "layers": [LAYER_IN], "gives": [], "choice": []},  # the incline's head, past the squeeze (#863)
	# --- B2, the vault level (-2) ---
	"VLB": {"roles": [ROLE_ROUTE], "layers": [3], "gives": [], "choice": []},  # the vault lobby, the wall clocks
	"GTH": {"roles": [ROLE_VAULT], "layers": [3], "gives": [], "choice": []},  # the time-lock gate
	"VLT": {"roles": [ROLE_VAULT], "layers": [4, 5], "gives": [], "choice": []},  # the vault door, the cash, the cage
	"BOX": {"roles": [ROLE_VAULT], "layers": [], "gives": [], "choice": []},  # the deposit boxes
	"SST2": {"roles": [ROLE_ROUTE], "layers": [], "gives": [], "choice": []},  # the staff stair
	"INC": {"roles": [ROLE_ROUTE], "layers": [LAYER_IN], "gives": [], "choice": []},  # the old incline's landing gallery, beside the vault (#830)
	# --- B3, the old mine (-3; #830) ---
	"DRF": {"roles": [ROLE_ROUTE, ROLE_TOOL], "layers": [5], "gives": ["bolt_cutters"], "choice": ["cutters", 1]},  # the old drift: the bank's builders poured a footing across it and left their bolt cutters, some nights
	"UVL": {"roles": [ROLE_ROUTE, ROLE_VAULT], "layers": [2, 3, 4], "gives": [], "choice": []},  # under the vault: drill up through its floor (the van's drill)
	# --- The roof (2) ---
	"ROF": {"roles": [ROLE_ROUTE], "layers": [LAYER_IN], "gives": [], "choice": []},  # the roof: up the fire escape, in by the stair bulkhead (no skylight)
	"PLT": {"roles": [ROLE_POWER], "layers": [3], "gives": ["plt_breaker"], "choice": []},  # the breaker: the cameras dark a minute
	"BLK": {"roles": [ROLE_ROUTE], "layers": [], "gives": [], "choice": []},  # the stair bulkhead
}


## Tonight's choices for a layout seed: {digit_room: 0-2, cutters: 0-1}.
## Deterministic, the same on every peer. An odd seed is its even twin
## mirrored, so the twins make the same choices (#827), as their deposit boxes
## do (HSLoot.rolls). Pure.
static func choices_for_seed(layout_seed: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	@warning_ignore("integer_division")
	rng.seed = hash("high_street_roles:%d" % (layout_seed / 2))
	return {"digit_room": rng.randi_range(0, DIGIT_ROOMS.size() - 1), "cutters": rng.randi_range(0, CUTTER_ROOMS.size() - 1)}


## Does room `code` give what its row says on these choices? Pure.
static func available_on(code: String, ch: Dictionary) -> bool:
	if not ROWS.has(code):
		return false
	var c: Array = ROWS[code].choice
	return c.is_empty() or int(ch.get(c[0], -1)) == int(c[1])


## Every id that answers `layer` (1-5): from every room's row and the layer's tools. Pure.
static func answers_for(layer: int) -> Array[String]:
	var out: Array[String] = []
	for code: String in ROWS:
		if layer in ROWS[code].layers:
			for id: String in ROWS[code].gives:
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
		if layer in ROWS[code].layers and not ROWS[code].gives.is_empty() and available_on(code, ch):
			out.append(code)
	return out


## What players call one of this level's ids (translated), "" for one it doesn't give.
static func name_of(id: String) -> String:
	for table: Dictionary in [KEYS, NOTES, LEVERS]:
		if table.has(id):
			return I18n.t(table[id].name)
	return ""


## The floor point at the middle of `code`'s biggest rect (level space,
## unmirrored), on its storey; Vector3.INF for no such room. Pure.
static func centre(code: String) -> Vector3:
	var r := HSRooms.room(code)
	if r.is_empty():
		return Vector3.INF
	var big: Rect2 = r.rects[0]
	for x: Rect2 in r.rects:
		if x.get_area() > big.get_area():
			big = x
	var c := big.get_center()
	return Vector3(c.x, Storey.y(int(r.k)), c.y)
