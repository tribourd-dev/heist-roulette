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
## Steps are in walking order (#827): each route goes through the building
## once, picking its errands up on the way, instead of doubling back across
## storeys. A layer's errands come before the step that gets the crew past it
## (the tracker skips a step still undone once its layer is behind them), and
## a code is learnt before it is keyed. The texts say only what is built: no
## compass points (an odd seed mirrors the layout), no revolving door, no
## skylight, no lane hatch.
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

## The café, the hall and the staff side on the ground floor; down to B1 for the
## cage key and the viewing (the clerk opens the checkpoint's gate); up to the
## first floor for the console and the manager, who walks the crew down to the
## vault; out by the yard.
const CUSTOMER := [
	[{"id": "cu_rota", "short": "Read the staff rota in the café next door", "room": "CAF", "layer": 1, "prep": true,
		"done": {"kind": "note", "id": "staff_rota"},
		"long": "The café, next door to the bank: its staff take their breaks here, and someone's left the rota on a table. There's a new starter at the tellers' this week. Now there is."}],
	[{"id": "cu_front", "short": "Walk in the front door as customers", "room": "HAL", "layer": 0, "done": {"kind": "zone", "room": "HAL"},
		"long": "The hall, ground floor: in through the front door, masks in your pockets. Queue. Smile. Look up: every floor is in sight."}],
	[{"id": "cu_teller", "short": "Be the new starter: the head teller lets you in", "room": "TLR", "layer": 1,
		"done": {"kind": "event", "id": "keyholder_opened", "data": {"door": "teller_gate"}},
		"long": "The tellers' line, ground floor: tell the head teller you're the new starter on the rota, unmasked, and she walks you through the staff gate herself."}],
	[{"id": "cu_badge", "short": "Take the spare badge from the lockers", "room": "LOK", "layer": 4, "prep": true,
		"done": {"kind": "key", "id": "staff_badge"},
		"long": "The staff lockers, at the far end of the staff corridor, ground floor: the spare badge on its hook. Head office's people wear one."}],
	[{"id": "cu_code", "short": "Copy the override code in the cash office", "room": "CSH", "layer": 3, "prep": true,
		"done": {"kind": "note", "id": "override_code"},
		"long": "The cash office, off the same staff corridor: the safe book's back page has the time lock's override. Read it like you belong."}],
	[{"id": "cu_cage", "short": "Take the cage key from the counting room", "room": "CNT", "layer": 5, "prep": true,
		"done": {"kind": "key", "id": "cage_key"},
		"long": "The counting room, B1: down the staff stair and along the service corridor. The cage key hangs by the counting machine; the bullion's behind that cage, in the vault. Pocket it on the way to the viewing."}],
	[{"id": "cu_viewing", "short": "Book a deposit viewing downstairs", "room": "DEP", "layer": 2,
		"done": {"kind": "gate", "id": "day_gate"},
		"long": "The deposit hall, B1, through the door off the service corridor: book a viewing, unmasked, and the clerk unlocks the checkpoint's day gate for you like royalty. It stays open for later."}],
	[{"id": "cu_console", "short": "Key the override in at the security console", "room": "SEC", "layer": 3,
		"done": {"kind": "gate", "id": "security_console"},
		"long": "The security room, first floor, up the staff stair and off the office corridor: key the code in at the console, unmasked (you work here now), and the time-lock gate opens."}],
	[{"id": "cu_manager", "short": "Show the manager the badge: off to the vault", "room": "MGR", "layer": 4,
		"done": {"kind": "event", "id": "vault_unlocked", "data": {"how": "keyholder"}},
		"long": "The manager's office, along the office corridor from security: show him the badge and he walks you down through the open gates and opens the vault door for head office. Today, you're head office. Masks on once you're in."}],
	[{"id": "cu_out", "short": "Out through the yard to the van", "room": "YRD", "layer": 7, "done": {"kind": "escaped"},
		"long": "The yard: bags up the staff stair, out over the loading dock and up the alley to the van. Everyone in, and it leaves. That's the job."}],
]

## In under the café and down the forgotten coal mine, which runs under the
## vault (#830): the freezer's hatch, the cellar's boards, the crawl and the
## inclines to the old working under the vault; drill up through its floor
## (no door, no dial, no time lock: the bank never knew the mine was there),
## cut the cage; bags down the hole and back up the mine, up the old coal
## shaft's hoist to the café's bin yard, and away round the back lane.
const NIGHT_SHIFT := [
	[{"id": "ns_hatch", "short": "Shift the freezer's boxes, down its hatch", "room": "CEL", "layer": 0, "done": {"kind": "zone", "room": "CEL"},
		"long": "The café's walk-in freezer, behind its kitchen: someone stacked the frozen peas on the floor hatch. Shift every box off it, heave it open and climb down into the old wine cellar, B1. Bring the van's drill: it rides in a pocket down the ladder, and you'll want it under the vault."}],
	[{"id": "ns_boards", "short": "Pull the boards off behind the wine rack", "room": "CEL", "layer": 0,
		"done": {"kind": "gate", "id": "cellar_boards"},
		"long": "The wine cellar, B1: feel that draught behind the wine rack? Drag it aside and pull the boards off. Behind them, the old coal workings: a builder walled the mine up when the bank went up on top of it, and everyone forgot it was there."}],
	[{"id": "ns_tunnel", "short": "Crawl the old mine down under the vault", "room": "UVL", "layer": 0,
		"done": {"kind": "zone", "room": "UVL"},
		"long": "Through the forgotten coal workings, crouch along the old tunnel and go down two inclines older than the bank. Squeeze round the bank's footing in the drift, and you're in an old working right under the vault. Its floor is your roof."}],
	[{"id": "ns_drill", "short": "Drill up through the vault's floor", "room": "UVL", "layer": 4, "skips": [1, 2, 3],
		"done": {"kind": "gate", "id": "vault_floor"},
		"long": "Under the vault, B3: climb the crates under the red cross and drill. It's a whole floor: half a minute of drilling, and the drill runs hot. Upstairs they can hear it, so ease off before it bucks and let a friend brace it. Once it's through, climb the rope ladder into the vault. No door, no dial, no time lock."}],
	[{"id": "ns_cutters_drf", "short": "Bolt cutters from the old drift", "room": "DRF", "layer": 5, "prep": true,
		"done": {"kind": "gate", "id": "bullion_cage"},
		"long": "The old drift, B3, at the foot of the bank's footing: the builders left their bolt cutters down here. Take them on the way past; then, in the vault, the cage, quietly."},
		{"id": "ns_cutters_van", "short": "Bring the van's bolt cutters for the cage", "room": "VLT", "layer": 5, "prep": true,
		"done": {"kind": "gate", "id": "bullion_cage"},
		"long": "No cutters left down the mine tonight: bring the van's, and let somebody else carry the drill. In the vault, the cage, quietly."}],
	[{"id": "ns_hoist", "short": "Bags up the old coal shaft to the bin yard", "room": "MIN", "layer": 7,
		"done": {"kind": "event", "id": "lift_sent", "data": {"lift": "coal_hoist"}},
		"long": "Drop the bags down the hole onto the crates (nobody climbs with full hands), then carry them back up the inclines and the crawl to the coal workings. The old coal shaft's hoist lifts one bag at a time to the café's bin yard. Gold's too heavy for it: carry gold out through the bank, or leave it."}],
	[{"id": "ns_out", "short": "Out through the bin yard to the van", "room": "BIN", "layer": 7, "done": {"kind": "escaped"},
		"long": "Up the freezer's ladder and out the kitchen's back door to the bin yard. Take the bags off the hoist, then go along the back lane and round to the van. Everyone aboard, and it leaves."}],
]

## In by the yard gate and the loading dock, up to the mezzanine for the
## alarm, down through the checkpoint, the time lock and the vault door; out
## the front with the evacuated staff, past the news van.
const FIRE_DRILL := [
	[{"id": "fd_gate", "short": "Thermal charge on the yard gate", "room": "YRD", "layer": 0,
		"done": {"kind": "gate", "id": "yard_gate"},
		"long": "The yard gate, off the back lane: a thermal charge on its lock: very bright, very fast, very much tonight's theme. (The drill works too. Loudly.) Then force the loading dock's door: it is that kind of night."}],
	[{"id": "fd_alarm", "short": "Pull the fire alarm on the mezzanine", "room": "MEZ", "layer": 2, "prep": true, "skips": [1],
		"done": {"kind": "lever", "id": "fire_alarm"},
		"long": "The mezzanine, first floor: up the staff stair and out through the office corridor's staff door. Break the glass. The staff file out to the street, and the staff side stands open."}],
	[{"id": "fd_jam", "short": "Jam the checkpoint", "room": "CHK", "layer": 2,
		"done": {"kind": "layer", "layer": 2},
		"long": "The checkpoint, B1, down the staff stair and along the service corridor: a jammer on the day gate's lock and the gate gives up."}],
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
		"long": "Out front, the news van covers the fire drill. On the way out, hand its crew a bag: it drives off with it. Live television!"}],
	[{"id": "fd_out", "short": "Out the front door with the evacuees", "room": "HAL", "layer": 7, "done": {"kind": "escaped"},
		"long": "Up the vault stair, through the antechamber's glass door and out the front with the evacuated staff. Everyone in the van, and it leaves."}],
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
