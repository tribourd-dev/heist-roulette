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
	"quiet_entry", "tool_master", "hostage_taker", "negotiator", "packer", "big_score", "safecracker",
	"card_shark", "dispatcher", "loudmouth", "butterfingers", "smoke_show", "freed_hostage", "hands_full",
	"getaway_driver", "lights_out", "crowd_pleaser", "wrong_truck",
	"silent_pro", "line_cutter", "brawler", "crowd_control", "zapper", "trigger_happy",
	"tape_thief", "movie_star", "deal_maker", "pickpocket", "call_home",
]

## Which tool a heist event shows someone used (for tool_master).
const TOOL_EVENTS := {
	"vault_cracked": "drill", "safe_drilled": "drill", "cameras_disabled": "laptop", "cameras_enabled": "laptop",
	"door_picked": "lockpicks", "gate_cut": "bolt_cutters", "case_cut": "glass_cutter", "camera_jammed": "jammer",
	"keycard_cloned": "keycard_cloner", "keycard_door_opened": "keycard_cloner", "emp_used": "emp", "smoke_used": "smoke",
	"skylight_cut": "glass_cutter", "wall_drilled": "drill",  # big maps (#259)
	"thermal_charge_lit": "thermal_charge", "rollup_drilled": "drill",
	"plug_blown": "thermal_charge",
}
const QUIET_EVENTS: Array[String] = ["door_picked", "gate_cut", "keycard_door_opened", "vent_opened", "skylight_cut",
	"rollup_burned"]
const LOUD_EVENTS: Array[String] = ["door_broken", "gate_forced", "case_smashed", "keycard_door_forced", "skylight_smashed",
	"wall_drilled", "rollup_drilled", "plug_blown"]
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
		"tools": {}, "quiet": [], "loud": [], "tied": {}, "tied_by": {}, "negotiated": [], "bags": {}, "cash": 0,
		"safe": [], "cloned": [], "card_door": [], "dispatch": [], "thrown": [], "smoke": [], "untied": [],
		"silent": {}, "brute": [], "line_cut": [], "line_back": false, "called": false, "held_up": {}, "zapped": [], "shots": [],
		"took": [], "drove": 0, "blackout": [], "noticed": [], "reported_on": [], "empty_truck": [],
		"tapes": 0, "taped": [], "deals": [], "phones": [], "called_home": [],
	}


static func record(f: Dictionary, kind: String, d: Dictionary) -> void:
	if TOOL_EVENTS.has(kind):
		_used(f, d.get("by", 0), TOOL_EVENTS[kind])
	if kind in QUIET_EVENTS:
		f.quiet.append(d.get("by", 0))
	if kind in LOUD_EVENTS and kind != "case_smashed":
		f.loud.append(d.get("by", 0))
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
			f.bags[d.by] = f.bags.get(d.by, 0) + 1
			f.cash += int(d.get("value", 0))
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
			f.loud.append(d.get("by", 0))
		"hostage_tied":
			f.tied[d.by] = f.tied.get(d.by, 0) + 1
			f.tied_by[d.get("civilian", "")] = d.by
		"hostage_untied":
			f.untied.append(d.get("by", 0))
		"hostage_bonus":
			if d.get("seconds", 0) > 0 and f.tied_by.has(d.get("civilian", "")):
				f.negotiated.append(f.tied_by[d.civilian])
		"safe_drilled", "safe_cracked":
			f.safe.append(d.get("by", 0))
		"truck_opened":
			if d.get("empty", false):
				f.empty_truck.append(d.get("by", 0))
			else:
				f.safe.append(d.get("by", 0))
			if d.get("tool", "") == "drill":
				f.loud.append(d.get("by", 0))
			if d.get("tool", "") != "":
				_used(f, d.get("by", 0), d.tool)
		"keycard_cloned":
			f.cloned.append(d.get("by", 0))
		"keycard_door_opened":
			f.card_door.append(d.get("by", 0))
		"dispatch_read":
			f.dispatch.append(d.get("by", 0))
		"bag_thrown":
			f.thrown.append(d.get("by", 0))
		"smoke_used":
			f.smoke.append(d.get("by", 0))
		"bag_taken", "tool_taken":
			f.took.append(d.get("by", 0))
		"van_left":
			f.drove = d.get("by", 0)
		"takedown":
			var by: int = d.get("by", 0)
			if d.get("silent", false):
				f.silent[by] = int(f.silent.get(by, 0)) + 1
			elif not by in f.brute:
				f.brute.append(by)
		"phone_cut":
			f.line_back = false
			if not f.called:
				f.line_cut.append(d.get("by", 0))
		"phone_call":
			if d.get("kind", "") == "home" and not d.get("by", 0) in f.called_home:
				f.called_home.append(d.get("by", 0))
		"phone_repaired":
			f.line_back = true  # the line works again (#512)
		"police_called":
			f.called = true
			if f.get("line_back", false):
				f.line_cut.clear()  # cut, repaired, then a call: the cut stopped nothing
		"held_up":
			f.held_up[d.get("by", 0)] = int(f.held_up.get(d.get("by", 0), 0)) + 1
		"tased":
			if d.get("chasing", false) and str(d.get("target", "")).begins_with("guard:"):
				f.zapped.append(d.get("by", 0))
		"warning_shot":
			f.shots.append(d.get("by", 0))
		"camera_jammed", "emp_hit_camera":
			f.blackout.append(d.get("by", 0))
		"witnessed":
			f.noticed.append(d.get("on", 0))
		"hostage_released":
			if d.get("demanded", false):
				f.deals.append(d.get("by", 0))
		"frisked":
			if d.get("found", false):
				f.phones.append(d.get("by", 0))
		"tapes_taken":
			f.tapes = d.get("by", 0)
			f.taped = []
		"face_taped":
			if not d.get("id", 0) in f.taped:
				f.taped.append(d.get("id", 0))
		"civilian_reported":
			f.reported_on.append(d.get("on", 0))
		"caught":
			if not d.id in f.caught:
				f.caught.append(d.id)
		"freed":
			if d.id in f.caught and not d.id in f.jailbreak and d.get("by", 0) != d.id:
				f.jailbreak.append(d.id)


static func _used(f: Dictionary, by: int, tool: String) -> void:
	var mine: Array = f.tools.get(by, [])
	if not tool in mine:
		mine.append(tool)
	f.tools[by] = mine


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
		"quiet_entry":
			return peer in f.quiet
		"tool_master":
			return f.tools.get(peer, []).size() >= 3
		"hostage_taker":
			return f.tied.get(peer, 0) >= 2
		"negotiator":
			return peer in f.negotiated
		"packer":
			return f.bags.get(peer, 0) >= 3
		"big_score":
			return f.cash >= 30000
		"safecracker":
			return peer in f.safe
		"card_shark":
			return peer in f.cloned and peer in f.card_door
		"dispatcher":
			return peer in f.dispatch
		"loudmouth":
			return peer in f.loud
		"butterfingers":
			return peer in f.thrown
		"smoke_show":
			return peer in f.smoke
		"freed_hostage":
			return peer in f.untied
		"hands_full":
			return peer in f.took
		"getaway_driver":
			return success and f.drove == peer
		"lights_out":
			return peer in f.blackout
		"crowd_pleaser":
			return peer in f.noticed and not peer in f.reported_on
		"wrong_truck":
			return peer in f.empty_truck
		"case_smasher":
			return peer in f.smashed
		"silent_pro":
			return int(f.silent.get(peer, 0)) >= 2
		"line_cutter":
			return peer in f.line_cut
		"brawler":
			return peer in f.brute
		"crowd_control":
			return int(f.held_up.get(peer, 0)) >= 3
		"zapper":
			return peer in f.zapped
		"trigger_happy":
			return peer in f.shots
		"deal_maker":
			return peer in f.deals
		"pickpocket":
			return peer in f.phones
		"call_home":
			return peer in f.get("called_home", [])
		"tape_thief":
			return f.tapes == peer
		"movie_star":
			return success and peer in escaped and peer in f.taped
	return false
