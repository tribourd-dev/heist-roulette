class_name Sfx
extends Node
## Sound effects for heist events (#150, audio spec
## docs/superpowers/specs/2026-11-29-audio-direction-design.md).
##
## The host hears every `heist_event`, looks the kind up in EVENTS, and tells
## every peer to play that sound: at the player or NPC it happened to (3D, on
## the World bus), or everywhere (the alarm). Sounds come from
## assets/audio/shared/sfx_<sound>.ogg|.wav (every event sound has a file since
## 2026-11-30, and test_sfx asks a new sound id for its file in the same PR; a
## short generated placeholder tone covers it during local work). An event done quietly (data `silent: true`, or `loud: false`)
## plays the same sound softer and only up close (QUIET_RANGE).
##
## No sound depends on anyone's role, and the alarm sound doesn't depend on its
## reason or who caused it.

## kind -> {sound, at}. `at`: a data key holding a peer id ("by", "id"), an
## NPC node name ("civilian", "camera") or a position (a Vector3, "spot"), or
## "" for a non-positional sound.
## sound "" = deliberately silent.
const EVENTS := {
	"alarm_raised": {"sound": "alarm_bell", "at": ""},
	"assault_started": {"sound": "assault_siren", "at": ""},
	"assault_sealed": {"sound": "", "at": ""},
	# The saboteur's levers (saboteur_levers.gd): heard where they happen, so the
	# crew can tell where. Placeholders until a stall/restart sound exists.
	"van_stalled": {"sound": "drill_jam", "at": "by"},
	"van_restarted": {"sound": "drill_restart", "at": "by"},
	"officers_arrived": {"sound": "door_break", "at": "officer"},
	# The ride (#400): the van brakes with a squeal and a jingle of tools, and its
	# roller door goes up at the job (#444). Everyone's in the van: heard flat.
	"van_braking": {"sound": "van_brake", "at": ""},
	"van_arrived": {"sound": "van_doors_open", "at": ""},
	"bag_grabbed": {"sound": "bag_pickup", "at": "by"},
	"bag_dropped": {"sound": "bag_drop", "at": "by"},  # a soft thud (#444), see drop_entry(); the blooper reel counts them
	"bag_secured": {"sound": "bag_secure", "at": "by"},
	# The news chopper (#502): a bag on its hook is secured like one in the van; the
	# flare hisses like smoke. No rotor sound yet (docs/ASSET_MANIFEST.md): silent.
	"bag_secured_elsewhere": {"sound": "bag_secure", "at": "by"},
	"flare_lit": {"sound": "smoke_hiss", "at": "by"},
	"chopper_arrived": {"sound": "", "at": ""},
	"chopper_left": {"sound": "", "at": ""},
	"news_van_called": {"sound": "", "at": ""},  # High Street (#613): the fire bell already rang (night_fire_bell)
	"news_van_arrived": {"sound": "", "at": ""},  # its engine: ASSET_MANIFEST
	"news_bag": {"sound": "", "at": ""},  # the bag itself is bag_secured_elsewhere
	# The armoured car backs into the bay (#497): its own engine and doors play in
	# bay_delivery.gd; the event is for the HUD and the log, silent here.
	"delivery_docked": {"sound": "", "at": ""},
	"bag_taken": {"sound": "bag_handover", "at": "by"},
	"bag_thrown": {"sound": "bag_throw", "at": "by"},
	"camera_jammed": {"sound": "camera_jam", "at": "camera"},
	"jammer_whine": {"sound": "camera_zap", "at": "by"},  # the jammer's feedback whine (#636): a zap until its own whine (ASSET_MANIFEST)
	"cameras_enabled": {"sound": "cameras_on", "at": "by"},
	"cameras_disabled": {"sound": "cameras_off", "at": "by"},
	"case_cut": {"sound": "glass_cut", "at": "by"},
	"case_smashed": {"sound": "glass_smash", "at": "by"},
	"caught": {"sound": "handcuffs", "at": "id"},
	"civilian_grabbed": {"sound": "civilian_gasp", "at": "civilian"},
	"civilian_reported": {"sound": "phone_dial", "at": "civilian"},
	"dispatch_read": {"sound": "", "at": ""},
	"door_broken": {"sound": "door_break", "at": "by"},
	"door_picked": {"sound": "lock_pick", "at": "by"},
	"job_done": {"sound": "job_done", "at": "by"},
	"job_lost": {"sound": "glass_smash", "at": ""},
	"drill_jammed": {"sound": "drill_jam", "at": "by"},
	"drill_restarted": {"sound": "drill_restart", "at": "by"},
	"drill_clank": {"sound": "prop_knock", "at": "by"},  # a jammed drill rocked too hard (#637): a knock until its own clank (ASSET_MANIFEST)
	"emp_hit_camera": {"sound": "camera_zap", "at": "camera"},
	"emp_used": {"sound": "emp_blast", "at": "by"},
	"freed": {"sound": "cuffs_off", "at": "id"},
	"untied_self": {"sound": "cuffs_off", "at": "id"},  # worked the ropes loose (the pick-up spec)
	# Guards grab, then cuff (guard-catch): a tackle thud, a wriggle that sends
	# him into the furniture, a bonk. A rescue is heard as whatever did it.
	"nabbed": {"sound": "takedown_thud", "at": "id"},
	"wriggled_free": {"sound": "prop_knock", "at": "id"},
	"limp_thud": {"sound": "body_thud", "at": "body"},  # a limp body lands hard (#412, #444)
	"knocked_down": {"sound": "takedown_thud", "at": "who"},  # a hard hit knocks someone flat (#416)
	"body_picked_up": {"sound": "body_pickup", "at": "by"},  # over the shoulder with a grunt (#410, #444)
	"body_thrown": {"sound": "body_throw", "at": "by"},  # a heave and a whoosh (#410, #444)
	"guard_bonked": {"sound": "bonk", "at": "guard"},
	"rescued": {"sound": "", "at": ""},
	# Bonk and tumble (#335): a thrown thing hits someone (#444: one bonk for now;
	# by-object variants are in ASSET_MANIFEST).
	"guard_staggered": {"sound": "bonk", "at": "guard"},
	"civilian_bonked": {"sound": "civilian_tumble", "at": "civilian"},
	"teammate_bonked": {"sound": "bonk", "at": "id"},
	# A double bonk (#417): the bonk, then knocked_down's thud.
	"guard_flattened": {"sound": "bonk", "at": "guard"},
	"civilian_flattened": {"sound": "bonk", "at": "civilian"},
	"teammate_flattened": {"sound": "bonk", "at": "id"},
	"gate_cut": {"sound": "bolt_cut", "at": "by"},
	# Big maps (#259).
	"vent_opened": {"sound": "vent_unscrew", "at": "by"},
	# High Street's café back (#823): stand-ins until their own sounds (docs/ASSET_MANIFEST.md).
	"freezer_hatch_opened": {"sound": "gate_force", "at": "by"},  # a heavy hatch heaved up on a cold hinge
	"cellar_boards_pulled": {"sound": "door_force", "at": "by"},  # old planks squealing off their nails
	# Warnings before an alarm (playtest 2026-11-29): the guard's shout is its line;
	# cameras beep.
	"guard_warning": {"sound": "", "at": ""},
	"camera_warning": {"sound": "camera_beep", "at": "camera"},
	"skylight_cut": {"sound": "glass_cut", "at": "by"},
	"skylight_smashed": {"sound": "glass_smash", "at": "by"},
	"wall_drilled": {"sound": "drill_breakthrough", "at": "by"},
	# Desert Chemical Supply (#259).
	"thermal_charge_lit": {"sound": "thermal_fuse", "at": "by"},
	"rollup_burned": {"sound": "thermal_burnout", "at": "spot"},  # at the door, not whoever lit it
	"rollup_drilled": {"sound": "drill_breakthrough", "at": "by"},
	"rollup_raised": {"sound": "rollup_rattle", "at": "by"},
	"hand_truck_grabbed": {"sound": "hand_truck_roll", "at": "spot"},
	"hand_truck_parked": {"sound": "hand_truck_park", "at": "spot"},
	"gate_forced": {"sound": "gate_force", "at": "by"},
	"guard_tied": {"sound": "zip_tie", "at": "by"},
	"guard_untied": {"sound": "untie", "at": "by"},
	"held_up": {"sound": "hands_up", "at": "by"},
	"hostage_bonus": {"sound": "", "at": ""},
	"hostage_tied": {"sound": "zip_tie", "at": "civilian"},
	"hostage_untied": {"sound": "untie", "at": "civilian"},
	"hostage_yelped": {"sound": "civilian_gasp", "at": "who"},  # a slipped knot (#279), at the hostage
	"keycard_cloned": {"sound": "keycard_clone", "at": "by"},
	"keycard_door_forced": {"sound": "door_force", "at": "by"},
	"keycard_door_opened": {"sound": "keycard_beep", "at": "by"},
	"keyholder_opened": {"sound": "door_unlock", "at": "by"},
	"masked_up": {"sound": "mask_on", "at": "by"},
	"lasers_tripped": {"sound": "laser_trip", "at": "by"},
	"prop_knocked": {"sound": "prop_knock", "at": "prop"},
	"cart_joined": {"sound": "bag_pickup", "at": "by"},  # the gold cart (#339)
	"cart_lurched": {"sound": "cart_lurch", "at": "by"},  # gold bars clanking on the bed (#444)
	"jack_clatter": {"sound": "jack_clatter", "at": "by"},  # the pallet jack (#506, #444)
	"cart_let_go": {"sound": "", "at": ""},  # the bullion cart's helper lets go (#506): silent
	# The saboteur's slapstick (#341): the swap and the rig are silent (deniable).
	"lemon_swapped": {"sound": "", "at": ""},
	"bag_rigged": {"sound": "", "at": ""},
	"bag_burst": {"sound": "confetti_pop", "at": "by"},  # the rigged bag (#444)
	"tripped": {"sound": "slip", "at": "by"},  # slip and trip (#337, #444)
	# A lemon tool each run (#336), with its own comic sounds (#444).
	"lemon_snapped": {"sound": "lemon_snap", "at": "by"},
	"laptop_bluescreen": {"sound": "laptop_bluescreen", "at": "by"},
	"laptop_smacked": {"sound": "laptop_smack", "at": "by"},
	"lemon_squeak": {"sound": "cutter_squeak", "at": "by"},
	"cutter_squeak": {"sound": "cutter_squeak", "at": "by"},  # bolt cutters squeezed too fast (#632)
	"lemon_drill_stuck": {"sound": "", "at": ""},  # DrillHeat's own loop already screams
	"phone_cut": {"sound": "phone_cut", "at": "by"},
	# A repaired line (#512): a splice twist / a rewire clunk to come (ASSET_MANIFEST); silent until then.
	"phone_repaired": {"sound": "", "at": ""},
	"phone_ring": {"sound": "phone_ring", "at": "by"},  # a wrong wire snipped in the phone's tangle (#633): one loud ring
	"handset_clatter": {"sound": "tool_drop", "at": "by"},  # the handset dropped short of its cradle (#633); its own clatter to come (ASSET_MANIFEST)
	"wire_spark": {"sound": "camera_zap", "at": "by"},  # a wrong wire while splicing (#628); its own zap to come (ASSET_MANIFEST)
	"laptop_beep": {"sound": "mantrap_buzzer", "at": "by"},  # a wrong laptop password (#630): the man-trap buzzer until its own (ASSET_MANIFEST)
	"glass_crack": {"sound": "lemon_snap", "at": "by"},  # a crack while tracing the glass cutter's circle (#631): a snap, not the alarmed smash; its own crack to come (ASSET_MANIFEST)
	"pin_boing": {"sound": "confetti_pop", "at": "by"},  # a lockpick pin pushed too far (#629); its own boing to come (ASSET_MANIFEST)
	"phone_call": {"sound": "phone_dial", "at": "by"},  # a call home (#513) or the informant's (#515): coin and dial, quiet (6 m), never a name
	"police_called": {"sound": "phone_dial", "at": "civilian"},
	"safe_drilled": {"sound": "drill_done", "at": "by"},
	# Tools with personality: placeholders from the existing clips (ASSET_MANIFEST).
	"drill_jumped": {"sound": "prop_knock", "at": "by"},
	"safe_click": {"sound": "lock_pick", "at": "by"},
	"safe_click_missed": {"sound": "", "at": ""},
	"safe_click_masked": {"sound": "keycard_beep", "at": "by"},
	"safe_cracked": {"sound": "safe_open", "at": "by"},
	"charge_fizzled": {"sound": "smoke_hiss", "at": "spot"},
	"charge_relit": {"sound": "thermal_fuse", "at": "by"},
	"plug_blown": {"sound": "door_break", "at": "spot"},
	"safe_opened_by_keyholder": {"sound": "safe_open", "at": "by"},
	"smoke_used": {"sound": "smoke_hiss", "at": "by"},
	"takedown": {"sound": "takedown_thud", "at": "by"},
	"push_bar_opened": {"sound": "door_unlock", "at": "by"},  # a shortcut opened from inside (Grand Bank, #351)
	"punched": {"sound": "", "at": "by"},  # #332: by result, see punch_entry()
	"demand_made": {"sound": "phone_ring", "at": ""},
	"demand_failed": {"sound": "", "at": ""},
	"hostage_released": {"sound": "untie", "at": "by"},
	"frisked": {"sound": "frisk", "at": "by"},
	"job_frisked": {"sound": "frisk", "at": "by"},
	"surprise": {"sound": "surprise_sting", "at": ""},
	# Bank nights (placeholders from existing clips: see ASSET_MANIFEST).
	"night_power_cut": {"sound": "surprise_sting", "at": ""},
	"night_power_back": {"sound": "keycard_beep", "at": ""},
	"night_fire_bell": {"sound": "phone_ring", "at": ""},
	"night_fire_over": {"sound": "", "at": ""},
	"balloon_popped": {"sound": "prop_knock", "at": "balloon"},
	"face_taped": {"sound": "", "at": ""},
	"tapes_taken": {"sound": "tape_eject", "at": "by"},
	"tape_wrong": {"sound": "prop_knock", "at": "by"},  # a wrong tape ejected (#634): a clunk unlike the real take's, no noise; its own silly clip sound to come (ASSET_MANIFEST)
	"tased": {"sound": "taser_zap", "at": "by"},
	"teller_grabbed": {"sound": "teller_gasp", "at": "by"},
	"tool_dropped": {"sound": "tool_drop", "at": "by"},
	"tool_picked": {"sound": "tool_pickup", "at": "by"},
	"tool_taken": {"sound": "tool_handover", "at": "by"},
	"truck_opened": {"sound": "truck_doors", "at": "by"},
	"van_left": {"sound": "van_depart", "at": "by"},
	"vault_cracked": {"sound": "vault_open", "at": "by"},
	"vault_opened_by_teller": {"sound": "vault_open", "at": "by"},
	"warning_shot": {"sound": "gunshot", "at": "by"},
	"holdup_line": {"sound": "", "at": "by"},  # #267: the line is shown as a bubble and caption
	"witnessed": {"sound": "civilian_gasp", "at": "civilian"},
	"npc_chat": {"sound": "", "at": ""},  # a chat (NpcTalk): the speech bubble and caption say it
	"civilian_screamed": {"sound": "civilian_gasp", "at": "civilian"},
	# The Founder's Statue (founder_statue.gd): its own brass clang, crash, a palm
	# stopping the ring, and a thump into the van with a fanfare (#444).
	"statue_clang": {"sound": "statue_clang", "at": "by"},
	"statue_crashed": {"sound": "statue_crash", "at": "by"},
	"statue_steadied": {"sound": "statue_steady", "at": "by"},
	"statue_secured": {"sound": "statue_secured", "at": "by"},
	# The Grand Bank's vault layers and machines (stage 2, #352; their own
	# sounds since #444). The buzzer, the hoist's bell and the time lock sound
	# where the machine is (`spot`, a position).
	"bank_phase": {"sound": "clock_chime", "at": ""},  # the bank clock strikes (#444): everywhere, quiet
	"clock_wound": {"sound": "clock_wind", "at": "by"},
	"timelock_opened": {"sound": "timelock_open", "at": "spot"},
	"timelock_shut": {"sound": "", "at": ""},
	"timelock_forced": {"sound": "door_force", "at": "by"},
	"terminal_used": {"sound": "keycard_beep", "at": "by"},
	"door_unlocked": {"sound": "door_unlock", "at": "by"},
	"door_opened_remotely": {"sound": "", "at": ""},
	"key_taken": {"sound": "tool_pickup", "at": "by"},
	"key_frisked": {"sound": "", "at": ""},
	# Vault routes (#462, #463): the crew's notebook, key passes, levers and errands.
	# Levers make their own noise (heist.make_noise); a room's own sound comes with its
	# script (docs/ASSET_MANIFEST.md).
	"note_taken": {"sound": "tool_pickup", "at": "by"},
	"key_used": {"sound": "door_unlock", "at": "by"},
	"lever_pulled": {"sound": "", "at": ""},
	"lever_ended": {"sound": "", "at": ""},
	"errand_ended": {"sound": "", "at": ""},
	# Vault routes, KEY and CODE rooms (#475): the ATM spits out the engineer's card.
	"atm_card": {"sound": "tool_pickup", "at": "by"},
	# (#479) the president's vault inspection starts: silent (the man-trap's doors have their own).
	"inspection": {"sound": "", "at": ""},
	# (#481) Mr Fennimore wakes up (a snort; docs/ASSET_MANIFEST.md): silent until it exists.
	"vip_woke": {"sound": "", "at": ""},
	"route_voted": {"sound": "", "at": ""},
	"route_chosen": {"sound": "", "at": ""},
	"route_step_done": {"sound": "", "at": ""},
	"manual_read": {"sound": "", "at": ""},
	"manual_shut": {"sound": "", "at": ""},
	"map_read": {"sound": "", "at": ""},  # the bank's map (#575): a paper rustle in ASSET_MANIFEST
	"map_shut": {"sound": "", "at": ""},
	"manual_confiscated": {"sound": "", "at": ""},
	# Stage 3 (#353): the Clink and the pigeons. Silent until their own sounds
	# (docs/ASSET_MANIFEST.md: a cell door's clang, a flock taking off); the
	# pigeons' noise already brings the guards.
	"clinked": {"sound": "", "at": ""},
	"clink_escape": {"sound": "", "at": ""},
	"pigeons": {"sound": "", "at": ""},
	"false_alarm": {"sound": "keycard_beep", "at": "by"},
	"mantrap_cycled": {"sound": "keycard_beep", "at": "by"},
	"mantrap_released": {"sound": "door_unlock", "at": "by"},
	"mantrap_held": {"sound": "camera_jam", "at": "by"},
	"mantrap_override": {"sound": "keycard_beep", "at": "by"},
	"mantrap_squeezed": {"sound": "mantrap_buzzer", "at": "spot"},
	"vault_unlocked": {"sound": "safe_open", "at": "by"},
	"vault_key_turned": {"sound": "door_unlock", "at": "by"},
	"vault_lock_drilled": {"sound": "drill_breakthrough", "at": "by"},
	"vault_door_opened": {"sound": "vault_door_swing", "at": "by"},
	"wheel_solo": {"sound": "vault_wheel_clank", "at": "by"},
	"cage_unlocked": {"sound": "door_unlock", "at": "by"},
	"bar_through_bars": {"sound": "cage_bar_scrape", "at": "by"},
	"cart_loaded": {"sound": "bag_secure", "at": "by"},
	"box_opened": {"sound": "safe_open", "at": "by"},
	"lift_sent": {"sound": "keycard_beep", "at": "by"},
	"lift_loaded": {"sound": "bag_secure", "at": "by"},
	"lift_refused": {"sound": "camera_beep", "at": "by"},
	"lift_arrived": {"sound": "hoist_bell", "at": "spot"},
	# The Grand Bank's set pieces and gags (stage 4, #354). Placeholders from the
	# existing set until their own sounds (docs/ASSET_MANIFEST.md: a revolving
	# door's clunk, a tube's whoosh and thunk, a polisher's drone, a conveyor
	# bell, a chandelier's crash, a deposit box's bell, a freezer's thump, a
	# metal detector's beep, an ATM's chirp, piano notes, a stack's crank).
	"door_jammed": {"sound": "gate_force", "at": "by"},
	"door_flung": {"sound": "takedown_thud", "at": "id"},
	"tube_sent": {"sound": "vent_unscrew", "at": "by"},
	"tube_wrong_room": {"sound": "", "at": ""},
	"polisher_runaway": {"sound": "hand_truck_roll", "at": "by"},
	"slipped": {"sound": "slip", "at": "guard"},  # a guard on the wet trail; see slip_entry()
	"conveyor_rode": {"sound": "hand_truck_roll", "at": "by"},
	"conveyor_reversed": {"sound": "keycard_beep", "at": "by"},
	"conveyor_jammed": {"sound": "alarm_bell", "at": ""},
	"door_bonk": {"sound": "takedown_thud", "at": "id"},
	"chandelier_fell": {"sound": "glass_smash", "at": ""},
	"ledger_read": {"sound": "tool_pickup", "at": "by"},
	"freezer_friend": {"sound": "door_unlock", "at": "by"},
	"freezer_guard": {"sound": "door_unlock", "at": "by"},
	"freezer_banged_out": {"sound": "", "at": ""},  # vault routes (#491): the rover bangs out (its sound: ASSET_MANIFEST)
	"freezer_lure": {"sound": "", "at": ""},  # the thrown thing's own landing is the sound
	"sign_edited": {"sound": "door_break", "at": "by"},
	"sell_bell": {"sound": "alarm_bell", "at": ""},
	"stampede_bowled": {"sound": "takedown_thud", "at": ""},
	"hoist_stolen": {"sound": "", "at": ""},
	"detector_beep": {"sound": "camera_beep", "at": "by"},
	"atm_thumped": {"sound": "prop_knock", "at": "by"},
	"piano_played": {"sound": "surprise_sting", "at": "by"},
	"stacks_cranked": {"sound": "rollup_rattle", "at": "by"},
	"laundry_hid": {"sound": "bag_pickup", "at": "by"},
	# Stage 6 (#356): the deposit appointment, the renovation's stud wall and the
	# Head Office's nights. Placeholders from the existing set.
	"grille_appointment": {"sound": "door_unlock", "at": "by"},
	"deposit_viewing": {"sound": "door_unlock", "at": "by"},  # High Street: the clerk lets a booked viewing through the day gate (#601)
	"counterweight_loaded": {"sound": "", "at": ""},  # the coin store (#503): clanks in ASSET_MANIFEST
	"hoist_fast": {"sound": "", "at": ""},
	"viewing_booked": {"sound": "", "at": ""},  # the SDR desk (#499): the gate opening is keyholder_opened
	"keyholder_trusts": {"sound": "", "at": ""},  # High Street (#611): a keyholder trusts a customer; the opening is keyholder_opened
	"viewing_escort": {"sound": "", "at": ""},
	"viewing_off": {"sound": "", "at": ""},
	"rope_tied": {"sound": "", "at": ""},  # the bridge rope (#501): placeholders, ASSET_MANIFEST
	"rope_slid": {"sound": "", "at": ""},
	"wall_kicked": {"sound": "door_break", "at": "by"},
	"night_roller_up": {"sound": "rollup_rattle", "at": ""},
	"night_audit_open": {"sound": "keycard_beep", "at": ""},
	"night_audit_shut": {"sound": "", "at": ""},
	"night_mail_emptied": {"sound": "truck_doors", "at": ""},
}
## How far each sound carries (metres), by sound; others use DEFAULT_RANGE.
const RANGES := {"gunshot": 70.0, "glass_smash": 50.0, "van_depart": 50.0, "drill_done": 25.0, "vault_open": 40.0, "statue_crash": 40.0}
const DEFAULT_RANGE := 25.0
## Loot kinds that make no duffel thud when let go of (drop_entry).
const NO_DROP_THUD := ["gold_cart", "statue"]
## A quiet action (a silent takedown, a quiet line cut): heard this far, this much softer.
const QUIET_RANGE := 6.0
const QUIET_DB := -4.0
const SOUND_DIR := "res://assets/audio/shared/"
## Loose things landing hard (#444, Carryable._thud): kind -> its variants
## (sfx_impact_<kind>_<n>, n from 1), heard this far.
const IMPACT_VARIANTS := {"soft": 3, "bag": 3, "wood": 3}
const IMPACT_RANGE := 15.0
## At most this many thuds start in IMPACT_WINDOW seconds (a pile knocked
## over makes a clatter, not a wall of sound).
const IMPACT_BURST := 4
const IMPACT_WINDOW := 0.25

var _heist: Node
var _impact_times: Array[int] = []  # host: when recent thuds started (ms)
var _rng := RandomNumberGenerator.new()
var _cache := {}  # sound -> AudioStream


func _ready() -> void:
	add_to_group("sfx")  # Carryable finds us for its thuds (#444)
	_attach.call_deferred()
	var loops := Loops.new()  # looping sounds and ambience (loops.gd)
	loops.name = "Loops"
	add_child(loops)


func _attach() -> void:
	_heist = get_tree().get_first_node_in_group("heist")
	if _heist:
		_heist.heist_event.connect(_on_heist_event)


# --- Pure helpers (unit-tested) --------------------------------------------------------

## {sound, at} for an event kind, or {} if it has none.
static func entry_for(kind: String) -> Dictionary:
	return EVENTS.get(kind, {})


## The sound an event plays, given its data: punches by result, slips by who. Pure.
static func event_entry(kind: String, data: Dictionary) -> Dictionary:
	match kind:
		"punched":
			return punch_entry(data)
		"slipped":
			return slip_entry(data)
		"bag_dropped":
			return drop_entry(data)
	return entry_for(kind)


## Loot let go of with G (#444): a bag thuds; the gold cart rolls on and the
## statue has its own brass sounds, so they make no duffel thud. Pure.
static func drop_entry(data: Dictionary) -> Dictionary:
	if str(data.get("kind", "")) in NO_DROP_THUD:
		return {}
	return entry_for("bag_dropped")


## A slip on the polisher's wet trail (#444): a player's slip already squeaks
## through its `tripped` event, so only a guard's (no `by`) plays here, at him. Pure.
static func slip_entry(data: Dictionary) -> Dictionary:
	if data.has("by") or not data.has("guard"):
		return {}
	return entry_for("slipped")


## The file for `sound` if one exists, else "".
static func file_for(sound: String) -> String:
	for ext in ["ogg", "wav"]:
		var p := SOUND_DIR + "sfx_%s.%s" % [sound, ext]
		if ResourceLoader.exists(p):
			return p
	return ""


## A short placeholder blip (16-bit mono), pitched from the sound's name so
## different sounds are told apart.
static func placeholder(sound: String) -> AudioStreamWAV:
	var rate := 22050
	var freq := 300.0 + float(absi(hash(sound)) % 900)
	var length := 0.6 if sound == "alarm_bell" else 0.18
	var n := int(rate * length)
	var data := PackedByteArray()
	data.resize(n * 2)
	for i in n:
		var t := float(i) / rate
		var env := minf(1.0, (1.0 - t / length) * 4.0)  # quick fade out
		data.encode_s16(i * 2, int(sin(TAU * freq * t) * env * 9000.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = rate
	w.data = data
	return w


## A punch's sound (#332), by what it did: a whiff whooshes at the puncher; a
## crewmate's bonk thuds on them; an NPC knocked out already thuds through its
## takedown event; an alarmed guard or officer reeling thuds at the puncher. Pure.
static func punch_entry(data: Dictionary) -> Dictionary:
	match str(data.get("kind", "")):
		"whiff":
			return {"sound": "bag_throw", "at": "by"}
		"crew":
			return {"sound": "takedown_thud", "at": "victim"}
		"limp":
			return {"sound": "bonk", "at": "by"}  # a limp body punched: its landing thuds through limp_thud (#409, #444)
	if data.get("result", "") == "stagger":
		return {"sound": "takedown_thud", "at": "by"}
	return {}


## The sound id of variant `n` (from 1) of an impact kind, or "" for none. Pure.
static func impact_sound(kind: String, n: int) -> String:
	var count: int = IMPACT_VARIANTS.get(kind, 0)
	if count <= 0:
		return ""
	return "impact_%s_%d" % [kind, clampi(n, 1, count)]


## Keeps only the start times (ms) within `window` s of `now_ms`, and says
## whether one more may start under `burst`. Pure.
static func burst_ok(times: Array[int], now_ms: int, burst: int, window: float) -> bool:
	var keep: Array[int] = []
	for t in times:
		if now_ms - t < int(window * 1000.0):
			keep.append(t)
	times.assign(keep)
	return times.size() < burst


## True when the event says it was done quietly: `silent: true` (takedowns) or
## `loud: false` (the pay phone's line cut).
static func is_quiet(data: Dictionary) -> bool:
	return data.get("silent", false) == true or data.get("loud", true) == false


# --- Host: events -> every peer --------------------------------------------------------

func _on_heist_event(kind: String, data: Dictionary) -> void:
	if not multiplayer.is_server():
		return
	var e := event_entry(kind, data)
	if e.is_empty() or e.sound == "":
		return
	var pos = _position(e.at, data)
	if pos == null:
		play.rpc(e.sound, Vector3.ZERO, false, is_quiet(data))
	else:
		play.rpc(e.sound, pos, true, is_quiet(data))


func _position(at: String, data: Dictionary):
	if at == "" or not data.has(at) or _heist == null:
		return null
	var v = data[at]
	if typeof(v) == TYPE_VECTOR3:
		return v
	var node: Node3D = null
	if typeof(v) == TYPE_INT:
		node = _heist.get_player(v)
	else:
		node = _heist.find_child(str(v), true, false) as Node3D
	return node.global_position if node else null


## Host: a loose thing of `kind` landed hard at `at` (Carryable._thud, #444):
## a random variant, heard by everyone there; `soft` = a light landing (quiet).
func impact(kind: String, at: Vector3, soft: bool) -> void:
	if not multiplayer.has_multiplayer_peer() or not multiplayer.is_server():
		return
	var sound := impact_sound(kind, _rng.randi_range(1, IMPACT_VARIANTS.get(kind, 1)))
	if sound == "" or not burst_ok(_impact_times, Time.get_ticks_msec(), IMPACT_BURST, IMPACT_WINDOW):
		return
	_impact_times.append(Time.get_ticks_msec())
	play.rpc(sound, at, true, soft)


# --- Every peer: play ---------------------------------------------------------------------

@rpc("authority", "call_local", "reliable")
func play(sound: String, pos: Vector3, positional: bool, quiet := false) -> void:
	var stream := _stream(sound)
	var player: Node
	if positional:
		var p3 := AudioStreamPlayer3D.new()
		p3.max_distance = QUIET_RANGE if quiet else RANGES.get(sound, IMPACT_RANGE if sound.begins_with("impact_") else DEFAULT_RANGE)
		p3.bus = "World"
		p3.stream = stream
		add_child(p3)
		p3.global_position = pos
		player = p3
	else:
		var p := AudioStreamPlayer.new()
		p.bus = "World"
		p.stream = stream
		add_child(p)
		player = p
	if quiet:
		player.volume_db = QUIET_DB
	player.finished.connect(player.queue_free)
	player.play()
	if Network.dev_log_positions:  # --log: which file each event played (real-run checks)
		var f := file_for(sound)
		print("[sfx] %s %s %.2fs%s" % [sound, f.get_file() if f != "" else "placeholder", stream.get_length(), " quiet" if quiet else ""])


func _stream(sound: String) -> AudioStream:
	if not _cache.has(sound):
		var f := file_for(sound)
		_cache[sound] = load(f) if f != "" else placeholder(sound)
	return _cache[sound]
