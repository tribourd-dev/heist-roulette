class_name ObjectiveTracker
extends Node
## Decides, on the host, whether each crew member completed their secret
## objective (Objectives.POOL). The level reports what happened through its
## heist_event(kind, data) signal; this keeps the facts and, at heist end,
## Roles asks for results() to put ✓/✗ in the reveal.
##
## Events (all host-only; `by`/`id` are peer ids, 0 = nobody in particular):
##   vault_cracked {by}            cameras_disabled {by}
##   bag_grabbed {by, bag, kind, value}
##   bag_secured {by, bag, kind, value, max_value}
##   alarm_raised {by}             caught {id}         freed {id, by}
##
## Who tripped the alarm is only ever used here and shown at the reveal:
## alarm messages during the heist stay anonymous.

## Objective ids this tracker knows how to judge (a test checks the whole pool).
const HANDLED := [
	"vault_cracker", "bag_runner", "ghost", "panel_pro", "no_one_left",
	"alarm_raiser", "heavy_lifter", "drawer_thief", "jailbreak",
	"jewel_runner", "case_smasher",
]
const STATE_ESCAPED := 3  # heist.gd State.ESCAPED (STAGING, CASING, ALARM, ESCAPED, FAILED)

var _facts := new_facts()
var _level: Node


func _ready() -> void:
	add_to_group("objective_tracker")
	_level = get_tree().get_first_node_in_group("heist")
	if _level:
		_level.heist_started.connect(func() -> void: _facts = new_facts())
		_level.heist_event.connect(on_heist_event)


func on_heist_event(kind: String, data: Dictionary) -> void:
	record(_facts, kind, data)


## peer id -> completed?, for every peer in `objectives` (peer -> objective id).
func results(outcome: Dictionary, objectives: Dictionary, player_ids: Array) -> Dictionary:
	var out := {}
	for peer in objectives:
		out[peer] = evaluate(objectives[peer], peer, _facts, outcome, player_ids)
	return out


# --- Pure (unit-tested) ------------------------------------------------------------

static func new_facts() -> Dictionary:
	return {
		"vault_by": [], "cameras_by": [], "secured": {}, "drawers": {},
		"alarm_ever": false, "alarm_by": 0, "caught": [], "jailbreak": [], "max_value": 0,
		"jewels": {}, "smashed": [],
	}


static func record(f: Dictionary, kind: String, d: Dictionary) -> void:
	match kind:
		"vault_cracked":
			f.vault_by.append(d.get("by", 0))
		"cameras_disabled":
			f.cameras_by.append(d.get("by", 0))
		"bag_grabbed":
			if d.get("kind", "") == "drawer":
				var mine: Array = f.drawers.get(d.by, [])
				if not d.bag in mine:
					mine.append(d.bag)
				f.drawers[d.by] = mine
		"bag_secured":
			var values: Array = f.secured.get(d.by, [])
			values.append(d.get("value", 0))
			f.secured[d.by] = values
			if d.get("kind", "") == "jewelry":
				f.jewels[d.by] = f.jewels.get(d.by, 0) + 1
			f.max_value = maxi(f.max_value, d.get("max_value", 0))
		"alarm_raised":
			if not f.alarm_ever:
				f.alarm_ever = true
				f.alarm_by = d.get("by", 0)
		"case_smashed":
			if not d.get("by", 0) in f.smashed:
				f.smashed.append(d.get("by", 0))
		"caught":
			if not d.id in f.caught:
				f.caught.append(d.id)
		"freed":
			if d.id in f.caught and not d.id in f.jailbreak and d.get("by", 0) != d.id:
				f.jailbreak.append(d.id)


static func evaluate(objective: String, peer: int, f: Dictionary, outcome: Dictionary, player_ids: Array) -> bool:
	var escaped: Array = Array(outcome.get("escaped_ids", []))
	var success: bool = outcome.get("state", -1) == STATE_ESCAPED
	match objective:
		"vault_cracker":
			return peer in f.vault_by
		"bag_runner":
			return f.secured.get(peer, []).size() >= 2
		"ghost":
			return success and peer in escaped and not f.alarm_ever
		"panel_pro":
			return peer in f.cameras_by
		"no_one_left":
			if not success:
				return false
			for p in player_ids:
				if not p in escaped:
					return false
			return true
		"alarm_raiser":
			return peer != 0 and f.alarm_by == peer
		"heavy_lifter":
			return f.max_value > 0 and f.max_value in f.secured.get(peer, [])
		"drawer_thief":
			return f.drawers.get(peer, []).size() >= 2
		"jailbreak":
			return peer in f.jailbreak
		"jewel_runner":
			return f.jewels.get(peer, 0) >= 3
		"case_smasher":
			return peer in f.smashed
	return false
