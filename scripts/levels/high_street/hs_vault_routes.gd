class_name HSVaultRoutes
extends RefCounted
## Three routes into the High Street Branch's vault (#607; spec section 4),
## picked on the van's route board as on the Grand Bank: "The Customer"
## (social), "The Night Shift" (quiet) and "The Fire Drill" (loud). Each is 7
## to 10 ordered steps from the kerb to the van leaving, with errands on at
## least three storeys; no two routes share more than 40 % of their steps
## (GBVaultRoutes.jaccard). The van's board offers them, the chosen one is the
## crew's main objective (GBRouteTracker reads any level's routes, #606) and
## Heisting for Dummies prints it.
##
## Pure and deterministic: the same layout gives the same routes on every peer.
## Steps are in GBVaultRoutes' format ({id, short, long, room, layer, [skips],
## [prep], done}); a slot lists candidates and the first whose room gives on
## tonight's choices (HSRoomRoles.available_on) wins. Texts are translated
## where shown (I18n.t); this file is one of extract.py's data tables.

const MIN_STEPS := 7
const MAX_STEPS := 10
const SHORT_MAX := 48
## Heisting for Dummies' chapters are the Grand Bank's six layers
## (ManualItem.CHAPTERS); High Street's vault door and cage read the Grand
## Bank's door and gold chapters (a step's "chapter", #609).
const CHAPTER := {4: 5, 5: 6}

## The three routes' names and styles, in card order.
const STYLES := [
	{"id": "customer", "style": "social", "name": "The Customer"},
	{"id": "night_shift", "style": "quiet", "name": "The Night Shift"},
	{"id": "fire_drill", "style": "loud", "name": "The Fire Drill"},
]

const CUSTOMER := [
	[{"id": "cu_front", "short": "Walk in the front door as customers", "room": "HAL", "layer": 0, "done": {"kind": "zone", "room": "HAL"},
		"long": "The hall, ground floor: in through the revolving door, masks in your pockets. Queue. Smile. Look up: every floor is in sight."}],
	[{"id": "cu_rota", "short": "Read the staff rota in the café next door", "room": "CAF", "layer": 1, "prep": true,
		"done": {"kind": "note", "id": "staff_rota"},
		"long": "The café, next door: the bank's staff take their breaks here, and someone's left the rota on a table. There's a new starter at the tellers' this week. Now there is."}],
	[{"id": "cu_teller", "short": "Be the new starter: the head teller lets you in", "room": "TLR", "layer": 1,
		"done": {"kind": "event", "id": "keyholder_opened", "data": {"door": "teller_gate"}},
		"long": "The tellers' line, ground floor: tell the head teller you're the new starter on the rota, unmasked, and she walks you through the staff gate herself."}],
	[{"id": "cu_badge", "short": "Take the spare badge from the lockers", "room": "LOK", "layer": 4, "prep": true,
		"done": {"kind": "key", "id": "staff_badge"},
		"long": "The staff lockers, ground floor, north-west corner, off the staff corridor: the spare badge on its hook. Head office's people wear one."}],
	[{"id": "cu_viewing", "short": "Book a deposit viewing downstairs", "room": "DEP", "layer": 2,
		"done": {"kind": "layer", "layer": 2},
		"long": "The deposit hall, B1: book a viewing, unmasked, and the clerk walks you past the checkpoint like royalty."}],
	[{"id": "cu_code", "short": "Copy the override code in the cash office", "room": "CSH", "layer": 3, "prep": true,
		"done": {"kind": "note", "id": "override_code"},
		"long": "The cash office, ground floor, off the staff corridor: the safe book's back page has the time lock's override. Read it like you belong."}],
	[{"id": "cu_console", "short": "Key the override in at the security console", "room": "SEC", "layer": 3,
		"done": {"kind": "gate", "id": "security_console"},
		"long": "The security room, first floor, off the staff corridor: key the code in at the console, unmasked (you work here now), and the time-lock gate opens."}],
	[{"id": "cu_manager", "short": "Show the manager the badge: off to the vault", "room": "MGR", "layer": 4,
		"done": {"kind": "event", "id": "vault_unlocked", "data": {"how": "keyholder"}},
		"long": "The manager's office, first floor: show him the badge and he opens the vault door for head office. Today, you're head office. Masks on once you're in."}],
	[{"id": "cu_cage", "short": "Open the cage with the counting room's key", "room": "CNT", "layer": 5, "prep": true,
		"done": {"kind": "key", "id": "cage_key"},
		"long": "The counting room, B1: the cage key hangs by the counting machine. The bullion's behind that cage."}],
	[{"id": "cu_out", "short": "Out through the yard to the van", "room": "YRD", "layer": 7, "done": {"kind": "escaped"},
		"long": "The yard, east: bags out over the loading dock, everyone in the van, and it leaves. That's the job."}],
]

const NIGHT_SHIFT := [
	[{"id": "ns_hatch", "short": "Shift the freezer's boxes, down its hatch", "room": "CEL", "layer": 0, "done": {"kind": "zone", "room": "CEL"},
		"long": "The café's walk-in freezer, behind its kitchen: someone stacked the frozen peas on the floor hatch. Shift every box off it, heave it open and climb down into the old wine cellar, B1. Nobody's been down there in years."}],
	[{"id": "ns_tunnel", "short": "Find the boarded door, crawl the old mine", "room": "TUN", "layer": 2, "skips": [1],
		"done": {"kind": "zone", "room": "CST"},
		"long": "The wine cellar, B1: feel that draught behind the wine rack? Drag it aside and pull the boards off. Behind them, the forgotten coal workings, and the old tunnel east under the back lane to the coal store, behind the checkpoint and the staff side both. Crouch where the roof comes down."}],
	[{"id": "ns_breaker", "short": "Throw the breaker in the plant room", "room": "PLT", "layer": 3, "prep": true,
		"done": {"kind": "lever", "id": "plt_breaker"},
		"long": "The plant room, on the roof: the breaker puts the cameras dark for a minute. Up the staff stair, quietly."}],
	[{"id": "ns_window", "short": "Find the time lock's window in the archive", "room": "ARC", "layer": 3, "prep": true,
		"done": {"kind": "note", "id": "timelock_window"},
		"long": "The archive, B1, north-west: the time lock's schedule is filed under T. It opens for a minute at a time nobody remembers."}],
	[{"id": "ns_slip", "short": "Slip through the time lock in its window", "room": "GTH", "layer": 3,
		"done": {"kind": "layer", "layer": 3},
		"long": "The gate hall, B2: watch the lobby's clocks, and when the window opens, walk through. Don't dawdle."}],
	[{"id": "ns_digit_desk", "short": "Copy the digit on the manager's desk", "room": "MGR", "layer": 4, "prep": true,
		"done": {"kind": "note", "id": "digit_1"},
		"long": "The manager's office, first floor: the first digit of the combination, on a sticky note. Of course."}],
	[{"id": "ns_digit_mtg", "short": "Find the second digit in the meeting room", "room": "MTG", "layer": 4, "prep": true,
		"done": {"kind": "note", "id": "digit_2"},
		"long": "The meeting room, first floor: the second digit's on the whiteboard, in last quarter's minutes."},
		{"id": "ns_digit_lng", "short": "Find the second digit in the lounge", "room": "LNG", "layer": 4, "prep": true,
		"done": {"kind": "note", "id": "digit_2"},
		"long": "The executive lounge, first floor, over loans: the second digit's under the decanter."},
		{"id": "ns_digit_cnt", "short": "Find the second digit in the canteen", "room": "CNT1", "layer": 4, "prep": true,
		"done": {"kind": "note", "id": "digit_2"},
		"long": "The staff canteen, first floor, north-east: the second digit's on the birthday list."}],
	[{"id": "ns_dial", "short": "Dial the vault with the records' last digit", "room": "VLT", "layer": 4,
		"done": {"kind": "layer", "layer": 4},
		"long": "The records room has the last digit (first floor, under the skylight); then the vault door, B2: dial all three."}],
	[{"id": "ns_cutters_boi", "short": "Bolt cutters from the boiler room", "room": "BOI", "layer": 5, "prep": true,
		"done": {"kind": "gate", "id": "bullion_cage"},
		"long": "The boiler room, B1, under the yard: the bolt cutters on the pipe rack. Then the cage, quietly."},
		{"id": "ns_cutters_cst", "short": "Bolt cutters from the coal store", "room": "CST", "layer": 5, "prep": true,
		"done": {"kind": "gate", "id": "bullion_cage"},
		"long": "The coal store, B1, at the tunnel's end: the bolt cutters behind the coal. Then the cage, quietly."}],
	[{"id": "ns_out", "short": "Bags up the dumbwaiter, out by the back lane", "room": "LNE", "layer": 7, "done": {"kind": "escaped"},
		"long": "The dumbwaiter takes the bags up; the back lane takes you round to the van. Everyone aboard, and it leaves."}],
]

const FIRE_DRILL := [
	[{"id": "fd_gate", "short": "Thermal charge on the yard gate", "room": "YRD", "layer": 0,
		"done": {"kind": "gate", "id": "yard_gate"},
		"long": "The yard, east: a thermal charge on the gate's lock: very bright, very fast, very much tonight's theme. (The drill works too. Loudly.)"}],
	[{"id": "fd_alarm", "short": "Pull the fire alarm on the mezzanine", "room": "MEZ", "layer": 2, "prep": true, "skips": [1],
		"done": {"kind": "lever", "id": "fire_alarm"},
		"long": "The mezzanine, first floor: break the glass. The staff file out to the street, and the staff side stands open."}],
	[{"id": "fd_jam", "short": "Jam the checkpoint", "room": "CHK", "layer": 2,
		"done": {"kind": "layer", "layer": 2},
		"long": "The checkpoint, B1, at the vault stair's foot: a jammer on its panel and the gate gives up."}],
	[{"id": "fd_timelock", "short": "Drill the time-lock gate", "room": "GTH", "layer": 3,
		"done": {"kind": "layer", "layer": 3},
		"long": "The gate hall, B2: the drill on the time lock. It's loud. Everyone already knows you're here."}],
	[{"id": "fd_door", "short": "Drill the vault door", "room": "VLT", "layer": 4,
		"done": {"kind": "layer", "layer": 4},
		"long": "The vault door, B2: the drill on the thermal lock, or a thermal charge if you brought one."}],
	[{"id": "fd_cage", "short": "Loot through the cage", "room": "VLT", "layer": 5,
		"done": {"kind": "gate", "id": "bullion_cage"},
		"long": "Inside the vault: bolt cutters through the bullion cage, and bag everything that isn't nailed down."}],
	[{"id": "fd_news", "short": "Give the news van out front a bag", "room": "HAL", "layer": 7, "prep": true,
		"done": {"kind": "event", "id": "news_bag"},
		"long": "Out front, the news van covers the fire drill. Hand the crew a bag: it drives off with it. Live television!"}],
	[{"id": "fd_out", "short": "Out by the alley to the van", "room": "ALY", "layer": 7, "done": {"kind": "escaped"},
		"long": "The alley, east: down the fire escape and round to the van. Everyone aboard, and it leaves."}],
]


## The three routes for a layout seed. Pure.
static func routes_for_seed(layout_seed: int) -> Array[Dictionary]:
	return routes_for(HSRoomRoles.choices_for_seed(layout_seed))


## The three routes for tonight's choices. Pure.
static func routes_for(ch: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var templates := [CUSTOMER, NIGHT_SHIFT, FIRE_DRILL]
	for i in STYLES.size():
		var r: Dictionary = STYLES[i].duplicate()
		r["steps"] = build_steps(templates[i], ch)
		out.append(r)
	return out


## One template's steps on these choices: per slot, the first candidate whose
## room gives tonight (a slot with no such candidate is left out). Pure.
static func build_steps(template: Array, ch: Dictionary) -> Array[Dictionary]:
	var steps: Array[Dictionary] = []
	for slot: Array in template:
		for cand: Dictionary in slot:
			if HSRoomRoles.available_on(cand.room, ch):
				var s: Dictionary = cand.duplicate(true)
				if CHAPTER.has(int(s.layer)):
					s["chapter"] = CHAPTER[int(s.layer)]
				steps.append(s)
				break
	return steps


## The storeys a route's errands (prep steps) and steps visit. Pure.
static func storeys_of(route: Dictionary) -> Array[int]:
	var out: Array[int] = []
	for s: Dictionary in route.steps:
		var k := int(HSRooms.room(s.room).get("k", 0))
		if not k in out:
			out.append(k)
	return out
