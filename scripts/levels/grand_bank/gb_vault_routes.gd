class_name GBVaultRoutes
extends RefCounted
## Three routes into the Grand Bank's vault, per layout (vault-routes spec
## section 5, #465): "The Smooth Talk" (social), "The Quiet Professional"
## (stealth and tools) and "The Circus" (loud and goofy). Each is 8 to 14
## ordered steps from the kerb to the van leaving, built from the room roles
## (GBRoomRoles) and tonight's choices (the vault's lock, where the second key
## is, the stores' cutters, when the inspection is): the van's route board
## offers them, the chosen one is the crew's main objective (GBRouteTracker),
## and Heisting for Dummies prints it.
##
## Pure and deterministic: the same layout gives the same routes on every peer.
##
## A template is an ordered list of slots; a slot lists candidate steps, and the
## first whose room is available tonight (GBRoomRoles.available_on) and whose
## `when` matches the choices wins (no match: the slot is left out). If a route
## comes out longer than MAX_STEPS, its optional slots go, last first.
##
## A step: {id, short (the HUD line, at most 48 characters in English), long
## (the manual's line), room (a GBRoomRoles code), layer (0 the way in, 1-6 the
## vault's, 7 the way out), [skips] (layers it goes round), [prep] (an errand
## before its layer's step), done}. `done` kinds: key {id}, note {id}, event
## {id, [data]}, gate {id}, zone {room}, layer {layer}, lever {id}, loot {count},
## escaped. Texts are translated where shown (I18n.t); this file is one of
## extract.py's data tables.

const MIN_STEPS := 8
const MAX_STEPS := 14
const SHORT_MAX := 48

const VAN := {"id": "van", "short": "Everyone in the van", "long": "The van, out front: everyone aboard and it leaves. That's the job.",
	"room": "HAL", "layer": 7, "done": {"kind": "escaped"}}

## The three routes' names and styles, in card order.
const STYLES := [
	{"id": "smooth_talk", "style": "social", "name": "The Smooth Talk"},
	{"id": "quiet_pro", "style": "quiet", "name": "The Quiet Professional"},
	{"id": "circus", "style": "loud", "name": "The Circus"},
]

const SOCIAL := [
	[{"id": "st_front", "short": "Walk in the front door as customers", "room": "HAL", "layer": 0, "done": {"kind": "zone", "room": "HAL"},
		"long": "The grand hall, ground floor: in through the revolving door, masks in your pockets. You're customers until you aren't."}],
	[{"id": "st_rota", "short": "Read the rota in the staff break room", "room": "BRK", "layer": 4, "prep": true,
		"done": {"kind": "note", "id": "locker_no"},
		"long": "The staff break room, first floor, behind the mezzanine: the rota names the locker with a spare badge in it."}],
	# On a busy night (two keys to fetch upstairs) the diary is the one that goes.
	[{"id": "st_diary", "short": "Read the president's diary upstairs", "room": "SCY", "layer": 4, "prep": true, "optional": true,
		"done": {"kind": "note", "id": "inspection_time"},
		"long": "The secretary's room, executive floor, south-east corner: the diary says when the president inspects the vault."}],
	[{"id": "st_badge", "short": "Get a staff badge from the lockers", "room": "LOK", "layer": 4, "prep": true,
		"done": {"kind": "key", "id": "badge"},
		"long": "The staff lockers, ground floor, back of the core: open the right locker (the rota says which) and take the badge."}],
	[{"id": "st_teller", "short": "Walk the head teller to the staff gate", "room": "TLR", "layer": 1,
		"done": {"kind": "gate", "id": "teller_gate_e"},
		"long": "The teller aisle, ground floor: the head teller opens the east staff gate for anyone she trusts. Be trustworthy."}],
	[{"id": "st_escort", "short": "Book a box viewing at the appointment desk", "room": "SDR", "layer": 2,
		"done": {"kind": "gate", "id": "day_gate"},
		"long": "Safe-deposit reception, ground floor, east: book a viewing, unmasked, and the vault clerk walks you past the day gate."},
		{"id": "st_frisk", "short": "Frisk the checkpoint guard for his key", "room": "CHK", "layer": 2,
		"done": {"kind": "key", "id": "day_gate_key"},
		"long": "The checkpoint, lower ground floor: the guard at the day gate carries its key. Persuade him to part with it."}],
	[{"id": "st_code", "short": "Copy the override code in the cash office", "room": "CSH", "layer": 3, "prep": true,
		"done": {"kind": "note", "id": "timelock_code"},
		"long": "The cash office, ground floor, behind the tellers: the cash officer's desk diary has the time lock's override code."}],
	[{"id": "st_controller", "short": "Key the code into the time-lock controller", "room": "SRV", "layer": 3,
		"done": {"kind": "gate", "id": "timelock_gate"},
		"long": "The server room, first floor, north: the controller takes the code and opens the time-lock gate downstairs. No laptop."}],
	[{"id": "st_inspection", "when": {"inspection": [0, 1]}, "short": "Slip through during the vault inspection", "room": "MTR", "layer": 4,
		"done": {"kind": "layer", "layer": 4},
		"long": "The man-trap, vault level: at the diary's time the booth guard holds both doors for the president. Walk through behind him."},
		{"id": "st_swipe", "short": "Swipe the badge through the man-trap", "room": "MTR", "layer": 4, "done": {"kind": "layer", "layer": 4},
		"long": "The man-trap, vault level: one at a time. Swipe, wait for the outer door to shut, and the inner one opens."}],
	[{"id": "st_president_key", "when": {"lock": "keys"}, "short": "Take the president's vault key", "room": "PRS", "layer": 5, "prep": true,
		"done": {"kind": "key", "id": "president_key"},
		"long": "The president's office, executive floor, east: his key is in his desk, or in his pocket if he's in tonight."}],
	[{"id": "st_cabinet_arm", "when": {"lock": "keys", "second_key": 0}, "short": "Take the cabinet key from the armoury", "room": "ARM",
		"layer": 5, "prep": true, "done": {"kind": "key", "id": "cabinet_key"},
		"long": "The armoury, first floor, east: the cabinet's vault key hangs in the guards' key cabinet."},
		{"id": "st_cabinet_cmp", "when": {"lock": "keys", "second_key": 1}, "short": "Take the cabinet key from the company secretary",
		"room": "CMP", "layer": 5, "prep": true, "done": {"kind": "key", "id": "cabinet_key"},
		"long": "The company secretary's office, executive floor, north: the cabinet's vault key is on a hook by the door."},
		{"id": "st_cabinet_brd", "when": {"lock": "keys", "second_key": 2}, "short": "Open the boardroom's box for the cabinet key",
		"room": "BRD", "layer": 5, "prep": true, "done": {"kind": "key", "id": "cabinet_key"},
		"long": "The boardroom, executive floor, west: the cabinet's vault key sits in the ceremonial box. It chimes."}],
	[{"id": "st_drill", "when": {"lock": "thermal"}, "short": "Borrow the builders' drill upstairs", "room": "REN", "layer": 5, "prep": true,
		"done": {"kind": "zone", "room": "REN"},
		"long": "The wing under renovation, first floor, north-west: the builders left a heavy drill on site."}],
	[{"id": "st_manager", "when": {"lock": "dial"}, "short": "Walk the manager down to the vault dial", "room": "MGR", "layer": 5,
		"done": {"kind": "gate", "id": "vault_door"},
		"long": "The branch manager's office, first floor: he knows the combination. Walk him all the way down and let him dial."},
		{"id": "st_two_keys", "when": {"lock": "keys"}, "short": "Turn both vault keys together", "room": "ROT", "layer": 5,
		"done": {"kind": "gate", "id": "vault_door"},
		"long": "The rotunda, vault level: two keyholes, two people, one count of three. Then heave the wheel."},
		{"id": "st_thermal", "when": {"lock": "thermal"}, "short": "Drill the vault door's thermal lock", "room": "ROT", "layer": 5,
		"done": {"kind": "gate", "id": "vault_door"},
		"long": "The rotunda, vault level: drill the thermal lock and mind the heat. Then heave the wheel."}],
	[{"id": "st_parcel", "short": "Grab the registered parcel in the mail room", "room": "MAI", "layer": 6, "prep": true,
		"done": {"kind": "key", "id": "clerk_key"},
		"long": "The mail room, ground floor, west: the clerk's spare cage key comes in the internal post. Get it before he sorts it."},
		{"id": "st_clerk", "short": "Take the clerk's cage key in the counting room", "room": "CNT", "layer": 6, "prep": true,
		"done": {"kind": "key", "id": "clerk_key"},
		"long": "The counting room, lower ground floor, east: the vault clerk's cage key hangs on the wall."}],
	[{"id": "st_cage", "short": "Unlock the bullion cage with the clerk's key", "room": "VLT", "layer": 6,
		"done": {"kind": "gate", "id": "bullion_cage"},
		"long": "The vault, at the back: the clerk's key opens the bullion cage. The gold is heavy; take the cart."}],
	[{"id": "st_hoist", "short": "Send the gold up the hoist to the car bay", "room": "BAY", "layer": 7, "optional": true,
		"done": {"kind": "loot", "count": 1},
		"long": "The cash hoist, from the bullion passage up to the armoured-car bay: the gold rides, you walk it to the van."}],
	[VAN],
]

const QUIET := [
	[{"id": "qp_cellar", "short": "Slip into the cafe cellar from the street", "room": "CEL", "layer": 0, "done": {"kind": "zone", "room": "CEL"},
		"long": "The cafe cellar, lower ground floor, under Penny's: in by the street hatch, nobody upstairs any the wiser."},
		{"id": "qp_subway", "short": "Go down the old subway kiosk", "room": "TUN", "layer": 0, "done": {"kind": "zone", "room": "TUN"},
		"long": "The old subway kiosk across the street: down the stairs and into the bank's forgotten bullion tunnel."}],
	[{"id": "qp_ramp", "when": {"way": "qp_cellar"}, "short": "Crawl the barrel ramp into the old tunnel", "room": "CEL", "layer": 2,
		"skips": [1, 2], "done": {"kind": "zone", "room": "TUN"},
		"long": "The cellar's back wall, crouched: the barrel ramp runs to the old tunnel, under the staff line and the day gate."},
		{"id": "qp_tunnel", "short": "Follow the old tunnel under the bank", "room": "TUN", "layer": 2, "skips": [1, 2],
		"done": {"kind": "zone", "room": "LLB"},
		"long": "The old bullion tunnel, vault level: it goes under the staff line and the day gate to the lower lobby."}],
	[{"id": "qp_window", "short": "Slip through the time lock in its window", "room": "GTH", "layer": 3,
		"done": {"kind": "gate", "id": "timelock_gate"},
		"long": "The gate hall, vault level: any wall clock tells you when the time lock opens. Be there when it does."}],
	[{"id": "qp_breaker", "short": "Throw the breaker on the plant deck", "room": "PLN", "layer": 4, "prep": true,
		"done": {"kind": "lever", "id": "pln_breaker"},
		"long": "The plant deck, on the roof: a minute of emergency lighting. The cameras and the lasers go dark; a guard comes up."},
		{"id": "qp_switch", "short": "Flip the laser switch in the control room", "room": "CTL", "layer": 4, "prep": true,
		"done": {"kind": "lever", "id": "ctl_lasers"},
		"long": "The security control room, first floor: the cart hatch's laser switch. The operator sees whoever flips it."}],
	[{"id": "qp_hatch", "short": "Crawl the cart hatch while the lasers are dark", "room": "CHT", "layer": 4,
		"done": {"kind": "layer", "layer": 4},
		"long": "The cart hatch, beside the man-trap: crawl through under the dark laser to the rotunda."}],
	[{"id": "qp_digits", "when": {"lock": "dial"}, "short": "Find a digit on the vice-presidents' desks", "room": "VPO", "layer": 5,
		"prep": true, "done": {"kind": "note", "id": "digit_1"},
		"long": "The vice-presidents' offices, executive floor, north-east: two of the three desks have a sticky note with a digit."}],
	[{"id": "qp_plaque", "when": {"lock": "dial"}, "short": "Read the Founder's plaque for a digit", "room": "PVU", "layer": 5,
		"prep": true, "done": {"kind": "note", "id": "digit_3"},
		"long": "The Founder's Room, executive floor, front: the portrait's plaque hides the third digit in plain sight."}],
	[{"id": "qp_manual", "when": {"lock": "dial"}, "short": "Find the vault maker's manual in the catalogue", "room": "RDG", "layer": 5,
		"prep": true, "done": {"kind": "note", "id": "dial_manual"},
		"long": "The reading room, lower ground floor: the card catalogue finds the vault door's manual. One fewer tumbler to find."}],
	[{"id": "qp_drill", "when": {"lock": ["thermal", "keys"]}, "short": "Borrow the builders' drill upstairs", "room": "REN", "layer": 5,
		"prep": true, "done": {"kind": "zone", "room": "REN"},
		"long": "The wing under renovation, first floor, north-west: the builders left a heavy drill on site."}],
	[{"id": "qp_dial", "when": {"lock": "dial"}, "short": "Dial in the combination", "room": "ROT", "layer": 5,
		"done": {"kind": "gate", "id": "vault_door"},
		"long": "The rotunda, vault level: every digit you found sets a tumbler. Listen for the rest, then heave the wheel."},
		{"id": "qp_thermal", "when": {"lock": "thermal"}, "short": "Drill the thermal lock, quietly", "room": "ROT", "layer": 5,
		"done": {"kind": "gate", "id": "vault_door"},
		"long": "The rotunda, vault level: drill the thermal lock in short bursts so it doesn't overheat. Then heave the wheel."},
		{"id": "qp_spur", "when": {"lock": "keys"}, "short": "Drill through the spur's wall from the tunnel", "room": "SPR", "layer": 5,
		"done": {"kind": "gate", "id": "spur_wall"},
		"long": "The spur, off the old tunnel: its wall is the vault's back wall. Two keys? Nobody said you had to use the door."}],
	[{"id": "qp_cutters", "short": "Take the bolt cutters off the stores' shelf", "room": "STR", "layer": 6, "prep": true,
		"done": {"kind": "zone", "room": "STR"},
		"long": "The stores, lower ground floor, west: tonight there's a pair of bolt cutters on the shelf."}],
	[{"id": "qp_cage", "short": "Cut the bullion cage open", "room": "VLT", "layer": 6, "done": {"kind": "gate", "id": "bullion_cage"},
		"long": "The vault, at the back: bolt cutters through the cage's padlock. Bring your own if the stores had none."}],
	[{"id": "qp_counterweight", "short": "Load coin sacks on the hoist's counterweight", "room": "COI", "layer": 7, "prep": true,
		"done": {"kind": "zone", "room": "COI"},
		"long": "The coin store, lower ground floor, east: three coin sacks on the counterweight cage and the hoist runs twice as fast."}],
	[{"id": "qp_hoist", "short": "Ride the gold up the hoist to the car bay", "room": "BAY", "layer": 7, "optional": true,
		"done": {"kind": "loot", "count": 1},
		"long": "The cash hoist, from the bullion passage to the armoured-car bay: the gold rides up, you walk it to the van."}],
	[VAN],
]

const LOUD := [
	[{"id": "ci_bay", "short": "Blow the bay's roller door with a charge", "room": "BAY", "layer": 0, "done": {"kind": "zone", "room": "BAY"},
		"long": "The armoured-car bay, round the back: a thermal charge on the roller door. Subtle it isn't."}],
	[{"id": "ci_bell", "short": "Ring the canteen's lunch bell", "room": "CAN", "layer": 1, "prep": true,
		"done": {"kind": "lever", "id": "can_bell"},
		"long": "The canteen, ground floor, north-west: lunch is served. The tea-round guard and the staff go and eat."}],
	[{"id": "ci_chandelier", "short": "Drop the grand hall's chandelier", "room": "HAL", "layer": 1, "prep": true,
		"done": {"kind": "lever", "id": "hal_crash"},
		"long": "The grand hall: the chandelier's winch is on the mezzanine. Both hall guards come running to the crash."}],
	[{"id": "ci_card", "short": "Thump the ATM until it spits out a card", "room": "ATM", "layer": 3, "prep": true,
		"done": {"kind": "key", "id": "engineer_card"},
		"long": "The ATM lobby, ground floor, front: three good thumps and it coughs up an engineer's card for the hoist gates."}],
	[{"id": "ci_shaft", "short": "Climb down the hoist shaft", "room": "BAY", "layer": 3, "skips": [1, 2],
		"done": {"kind": "layer", "layer": 3},
		"long": "The cash hoist in the bay: open its gate with the card and climb down the rungs, under every gate to the gate hall."}],
	[{"id": "ci_flood", "short": "Flood the gate hall from the pump room", "room": "PMP", "layer": 4, "prep": true,
		"done": {"kind": "lever", "id": "pmp_valve"},
		"long": "The pump room, vault level, west: open the valve. The gate hall floods ankle-deep and the booth guard goes to mop."}],
	[{"id": "ci_panel", "short": "Jam the man-trap's panel open", "room": "MTR", "layer": 4, "done": {"kind": "layer", "layer": 4},
		"long": "The man-trap's panel, in the gate hall: a jammer or a laptop holds both doors open for a minute."}],
	[{"id": "ci_crack", "when": {"lock": "dial"}, "short": "Crack the dial and heave the wheel together", "room": "ROT", "layer": 5,
		"done": {"kind": "gate", "id": "vault_door"},
		"long": "The rotunda, vault level: listen to the dial, then two of you on the wheel. Heave!"},
		{"id": "ci_drill", "when": {"lock": "thermal"}, "short": "Drill the lock and heave the wheel together", "room": "ROT", "layer": 5,
		"done": {"kind": "gate", "id": "vault_door"},
		"long": "The rotunda, vault level: drill the thermal lock, then two of you on the wheel. Heave!"},
		{"id": "ci_spur", "when": {"lock": "keys"}, "short": "Drill through the spur's wall", "room": "SPR", "layer": 5,
		"done": {"kind": "gate", "id": "spur_wall"},
		"long": "The spur, off the old tunnel: forget the keys. Drill straight through the vault's back wall."}],
	[{"id": "ci_bars", "short": "Pass the gold out through the bars", "room": "VLT", "layer": 6, "done": {"kind": "loot", "count": 1},
		"long": "The bullion cage: a bar at a time through the slot in the bars. Nobody needs the gate."}],
	[{"id": "ci_chopper", "short": "Call the news chopper from the helipad", "room": "HEL", "layer": 7, "prep": true,
		"done": {"kind": "zone", "room": "HEL"},
		"long": "The helipad, on the roof: light a flare and a news chopper comes for the bags. You still leave in the van."},
		{"id": "ci_skip", "short": "Drop the bags down Pigeon Court", "room": "PGC", "layer": 7, "prep": true,
		"done": {"kind": "zone", "room": "PGC"},
		"long": "Pigeon Court: bags dropped from the balconies land in the skip by the van's back door."}],
	[{"id": "ci_loot", "short": "Get two bags away", "room": "HEL", "layer": 7, "done": {"kind": "loot", "count": 2},
		"long": "Two bags secured, by chopper or by van. More is better, but two is the plan."}],
	# GAL (#501, #564): the quick way back down from the top of the bank.
	[{"id": "ci_rope", "short": "Slide the bridge rope down to the hall", "room": "GAL", "layer": 7, "optional": true,
		"done": {"kind": "event", "id": "rope_slid"},
		"long": "The executive gallery's bridge, top floor: tie the rope off on the rail and slide to the grand hall, by the door."}],
	[VAN],
]


## The three routes for this built level.
static func routes(lvl: GrandBankLevel) -> Array[Dictionary]:
	return routes_for(GBRoomRoles.choices_of(lvl))


## The three routes for tonight's choices ({lock, second_key, stores_cutters, inspection}). Pure.
static func routes_for(ch: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var templates := [SOCIAL, QUIET, LOUD]
	for i in STYLES.size():
		var r: Dictionary = STYLES[i].duplicate()
		r["steps"] = build_steps(templates[i], ch)
		out.append(r)
	return out


## One template's steps on these choices. Pure.
static func build_steps(template: Array, ch: Dictionary) -> Array[Dictionary]:
	var steps: Array[Dictionary] = []
	var c := ch.duplicate()
	for slot: Array in template:
		for cand: Dictionary in slot:
			if _fits(cand, c):
				var s := cand.duplicate(true)
				s.erase("when")
				steps.append(s)
				if s.layer == 0:
					c["way"] = s.id
				break
	while steps.size() > MAX_STEPS:
		var drop := -1
		for i in range(steps.size() - 1, -1, -1):
			if steps[i].get("optional", false):
				drop = i
				break
		if drop < 0:
			break
		steps.remove_at(drop)
	return steps


static func _fits(cand: Dictionary, ch: Dictionary) -> bool:
	if not GBRoomRoles.available_on(cand.room, ch):
		return false
	var when: Dictionary = cand.get("when", {})
	for k: String in when:
		var want = when[k]
		var have = ch.get(k)
		if want is Array:
			if not have in want:
				return false
		elif have != want:
			return false
	return true


## The layers a step covers: its own and the ones it goes round. Pure.
static func layers_of(step: Dictionary) -> Array[int]:
	var out: Array[int] = [int(step.layer)]
	for l in step.get("skips", []):
		if not int(l) in out:
			out.append(int(l))
	return out


## |a ∩ b| / |a ∪ b| of two id lists. Pure.
static func jaccard(a: Array, b: Array) -> float:
	var union := {}
	var both := 0
	for x in a:
		union[x] = true
	for x in b:
		if union.has(x) and x in a:
			both += 1
		union[x] = true
	return 0.0 if union.is_empty() else float(both) / float(union.size())


static func ids(route: Dictionary) -> Array[String]:
	var out: Array[String] = []
	for s: Dictionary in route.steps:
		out.append(s.id)
	return out
