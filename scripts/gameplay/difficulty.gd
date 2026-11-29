class_name Difficulty
extends RefCounted
## Difficulty tiers (#85): one table, read by the rules, guards, cameras,
## civilians and payouts. The host picks a tier at the van (the tier sign).
## Values: docs/superpowers/specs/2026-11-29-content-complete-design.md

const ORDER: Array[String] = ["easy", "normal", "hard"]
const DEFAULT := "normal"

## detect: guard/camera suspicion speed ×; police: seconds; assault: seconds of
## overtime and officers: per wave (#226); extra_guard: one more
## patrol; witness: seconds to fill a civilian's meter; payout: take + job done ×.
const TABLE := {
	"easy": {"name": "Easy", "detect": 0.7, "police": 120.0, "assault": 75.0, "officers": 2, "extra_guard": false, "witness": 2.0, "payout": 0.75},
	"normal": {"name": "Normal", "detect": 1.0, "police": 90.0, "assault": 60.0, "officers": 2, "extra_guard": false, "witness": 1.5, "payout": 1.0},
	"hard": {"name": "Hard", "detect": 1.35, "police": 70.0, "assault": 45.0, "officers": 3, "extra_guard": true, "witness": 1.0, "payout": 1.5},
}


static func get_tier(id: String) -> Dictionary:
	return TABLE.get(id, TABLE[DEFAULT])


static func value(id: String, key: String) -> Variant:
	return get_tier(id)[key]


static func next_id(id: String) -> String:
	return ORDER[(ORDER.find(id) + 1) % ORDER.size()]


## The tier of whatever heist `node` belongs to (group "heist"), for guards,
## cameras and civilians that only hold a reference to the heist node.
static func of(heist: Node) -> String:
	var d = heist.get("difficulty") if heist != null else null
	return d if d is String else DEFAULT
