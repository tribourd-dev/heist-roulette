extends Node3D
## The heist rules, for whichever target is loaded. The target itself (layout,
## guards, cameras, loot, obstacles, brief) is a Level child built from
## scripts/levels/ (levels + hostages spec); the van's tool rack and the brief
## board are shared and built here.
##
## Host-authoritative: only the host changes heist state. Clients read the
## synced variables below and ask the host to act through RPCs
## (request_interact / request_drop), which the host re-checks.
##
## Every session and every Play again starts in STAGING: the crew gathers at the
## van, guards and cameras are idle, and only the host can start the heist
## (hold E on the van). See docs/superpowers/specs/2026-11-28-saboteur-design.md.

## Host only: the heist went from STAGING to CASING. Roles are dealt on this.
signal heist_started
## Host only: the heist ended. outcome = {state, result_text, escaped_ids}.
signal heist_ended(outcome: Dictionary)
## Host: Play again is about to reset the heist (Roles ends an open Lineup first, #376).
signal restarting
## Host only: something an objective might care about happened. See
## objective_tracker.gd for the kinds and their data. Never shown to players
## during the heist (e.g. who tripped the alarm stays secret until the reveal).
signal heist_event(kind: String, data: Dictionary)
## The host pressed E on the job board at staging: game.gd opens the JobPicker.
## Only ever emitted on the host's own machine (the host is the server).
signal job_board_opened
## Host: a noise at `point` that carries `radius` metres (every make_noise call,
## alarm or not), for whoever is listening hard (SafeEar).
signal noise_made(point: Vector3, radius: float, through_walls: bool)

## ASSAULT (#226): overtime after the police timer, last so saved numbers stay put.
enum State { STAGING, CASING, ALARM, ESCAPED, FAILED, ASSAULT }

const NetUtil := preload("res://scripts/net_util.gd")
const ToolScript := preload("res://scripts/gameplay/tool_item.gd")

## Tools in this level's van (M4). The bank carries all six; only some are
## needed here (see docs/superpowers/specs/2026-11-28-van-tools-design.md).
const VAN_TOOLS: Array[String] = ["drill", "laptop", "lockpicks", "bolt_cutters", "glass_cutter", "jammer",
	"keycard_cloner", "spreader", "emp", "smoke", "pistol", "taser", "thermal_charge"]

## EMP and smoke (M9): what a thrown consumable does where it lands.
const EMP_RADIUS := 6.0
const EMP_TIME := 20.0
const SMOKE_RADIUS := 5.0
const SMOKE_TIME := 15.0
## The tool rack (#395): inside the dispatch van, against its west wall (x < 0),
## under the pegboard's painted slots (DispatchVan's toolboard). Two rows of
## RACK_PER_ROW, rear to cab: the near row (RACK_X) on a knee-high cabinet (under
## the bottom row's painted labels), the far row on a shelf RACK_TIER higher and
## RACK_ROW_GAP nearer the wall, each square-on from the aisle down the cargo's
## middle (rack_aisle_x). A middle row could only be aimed at past a full row's
## pick-up spheres (#259 had three).
const RACK_X := -1.72
const RACK_Z0 := 8.26
const RACK_STEP := 0.77
const RACK_TOP := 0.38
const RACK_PER_ROW := 7
const RACK_ROW_GAP := 0.14
const RACK_TIER := 1.12
## The cargo's left wall, inside (DispatchVan.INNER_X, parked at x 0).
const VAN_LEFT_X := -1.98
## The crew radio on the cargo's east wall ("van_radio"): the van's own target from inside, to
## start the job (host) and to leave, like its open back.
const VAN_RADIO := Vector3(1.84, 1.39, DispatchVan.REAR_Z + 4.93)

const POLICE_TIME := 90.0
## The score line (saboteur win plan): a getaway only counts for the crew with
## the job done or at least this share of the target's loot (not counting the
## job's own item) secured, rounded down to SCORE_ROUND.
const SCORE_SHARE := 0.25
const SCORE_ROUND := 500
const INTERACT_RANGE := 3.5
const VAULT_CRACK_TIME := 6.0
const PANEL_HACK_TIME := 4.0
const DOOR_PICK_TIME := 3.0    # office door with lockpicks: quiet
const DOOR_BREAK_TIME := 1.5   # office door without: loud
const DOOR_NOISE_RADIUS := 15.0
const FREE_TIME := 3.0
const START_TIME := 1.0
const JOB_TIME := 0.5     # hold E on the tier sign: next difficulty
const THROW_SPEED := 8.0  # along the view direction
const THROW_LIFT := 2.5   # extra upward kick, for an arc
const TAKE_TIME := 1.0    # hold T on a teammate to take the loot they carry
## Players standing in this box (behind the van) count as "in the van".
const VAN_ZONE := AABB(Vector3(-2.5, -1.0, 4.0), Vector3(5.0, 5.0, 3.6))
## So does the walk-in cargo, rear to bulkhead (#395).
const VAN_CARGO := AABB(Vector3(-1.98, -1.0, DispatchVan.REAR_Z), Vector3(3.96, 5.0, DispatchVan.BULKHEAD_Z))
## On the pavement just short of the van zone (z 4), a capsule radius clear of
## every target's entrance columns (z 2.5 stood 0.6 m from the bank's portico;
## x ±3 stood in the Head Office's portico columns at x ±2.4, z 3.55: stage 6).
const SPAWN_POINTS: Array[Vector3] = [
	Vector3(-4.8, 0.1, 3.2), Vector3(-1, 0.1, 3.2), Vector3(1, 0.1, 3.2), Vector3(4.8, 0.1, 3.2),
]
## Everyone spawns looking here: into the van's open back, a little left, so the
## van, the rack on its left wall and the boards on its bulkhead are the first
## thing on screen and "Hold E on the van" points at something you can see.
const SPAWN_LOOK_AT := Vector3(-0.6, 0.0, 10.5)
## By the van: the full brief shows here (HUD brief panel). The van zone and the
## cargo (the rack, the boards); 0.8 m past the spawn points (z 3.2).
const BRIEF_ZONE := AABB(Vector3(-2.5, -1.0, 4.0), Vector3(5.0, 5.0, 9.5))
## Once showing, the panel stays until you're this much further out (m).
const BRIEF_MARGIN := 0.4
## On the ride (#400) a newcomer's cargo spot is free if nobody stands this near (m).
const RIDE_SPOT_CLEAR := 0.7

# --- Synced state (host -> everyone) -----------------------------------------
var state: int = State.STAGING
var time_left := POLICE_TIME  # reset to police_time() for the tier
## Synced: seconds left in the police assault (#226); 0 outside it.
var assault_left := 0.0
var cameras_on := true
var vault_open := false
var office_door_open := false
var cash := 0
var cuffed_ids := PackedInt32Array()
## Casing (casing spec): players still unmasked. Synced. Empty = everyone masked
## (tests, dev runs, the tutorial). Unmasked players can't act; guards and cameras
## ignore them in public areas.
var unmasked_ids := PackedInt32Array()
## Set by the game for real sessions: start_heist() unmasks everyone.
var casing_enabled := false
## Synced: the tutorial shows the score line in the practice warehouse (parts
## 1-2), so the getaway rule is taught where it's learned.
var practice_score_line := false
const MASK_TIME := 1.0
## Leaving in the van: a deliberate 2 s while casing, 0.75 s once the alarm
## rings (K10: a guard chasing at 4 m/s covered 8 m during a 2 s hold).
const VAN_TIME := 2.0
const VAN_ALARM_TIME := 0.75
## Loud balance (docs/DECISIONS.md 2026-11-30): when the alarm rings on a real
## target the getaway driver panics and floods the engine. The van can't leave
## for this many seconds after the alarm; the 0.75 s hold stays (K10), so it's
## a wait the crew can fight through, not a long hold under a guard's hand. A
## smash-and-grab by the van waits it out with guards jogging in; an alarm
## tripped deep inside costs nothing extra (it's over by the time you're out).
const ENGINE_WARMUP := 5.0
## An override for the crew size (tests pin the base tuning); 0 = count it live (crew()).
var crew_size := 0
## A lone crew member caught while the saboteur is free (a duo, #378): the heist
## ends only if they stay caught this long, so the saboteur may free them.
const CREW_CAUGHT_GRACE := 8.0
var _caught_for := 0.0  # host: seconds the whole (lone) crew has been caught
const TRESPASS_RATE := 0.5
const SNOOPING_ALARM_TEXT := "A guard caught someone snooping!"
## Security tapes (#203): players whose face a camera recorded while unmasked. Synced.
var taped_ids := PackedInt32Array()
var escaped_ids := PackedInt32Array()
var alarm_reason := ""
## Seconds until the flooded engine starts (ENGINE_WARMUP after the alarm). Synced.
var engine_left := 0.0
## Host: did the alarm ever ring this heist? (The quiet-job bonus, Progression.)
var alarm_rang := false
## Host: seconds since the heist started (CASING onwards), for Progression's
## short-heist scaling of the flat rewards.
var heist_seconds := 0.0
var result_text := ""

## Set by game.gd: the node holding one Player per peer (named by peer id).
var players_root: Node3D

## The loaded target (scripts/levels/), a child named after its id.
var level: Level
## Synced: which target is loaded. Clients rebuild when it changes (job board).
var level_id := Levels.DEFAULT
## Synced: active EMP and smoke effects (M9): [{id, kind, pos, radius, left}].
var effects: Array = []
var _effect_id := 0
var _effect_nodes := {}  # every peer: effect id -> its visual

## Synced: the layout seed (#81). 0 = the original layout; odd seeds mirror it.
var layout_seed := 0
## Synced: the difficulty tier (#85), a Difficulty.ORDER id. Picked at staging.
var difficulty := Difficulty.DEFAULT
## Synced: the van paint (#78): the host's equipped one (it's their van).
var van_paint := "van_white"
var _painted := ""

var _vault_door: StaticBody3D
var _office_door: StaticBody3D
var _panel: StaticBody3D
var _van_door: Area3D
var _brief_board: Label3D
var _job_board: Area3D
var _van_radio: Area3D
var _tier_sign: Area3D
var _tier_label: Label3D
var _hostages: Hostages
var _takedowns: Takedowns
var _guard_catch: GuardCatch  # guards grab, then cuff
var _punches: Punches  # punching (#332)
var _limp_bodies: LimpBodies  # knocked-out bodies go limp (#409)
var _knock_downs: KnockDownWatch  # hard hits knock people flat for a moment (#416)
var _slip_trip: SlipTrip  # slip and trip (#337)
var _lemons: LemonTools  # a lemon tool each run (#336)
var _shouts: ShoutNoise  # shouting draws guards (#340)
var _slapstick: SlapstickSabotage  # the saboteur's slapstick tricks (#341)
var _puzzles: PuzzleHost  # tool puzzles: opening, steps, mistakes (#628)
var _bonk: Bonk  # thrown things hit people (#335)
var _weapons: Weapons
var _holdup_lines: HoldupLines
var _negotiation: Negotiation
var _planning: Planning
var _surprises: Surprises
var _nights: BankNights  # tonight's event on the bank (bank_nights.gd)
var _footsteps: Footsteps
var _skill: SkillChecks
var _drill_heat: DrillHeat
var _safe_ear: SafeEar
var _police: Police
var _job: Job
var _levers: SaboteurLevers
var _informant: Informant  # the saboteur's evidence missions (#514)
var _sting: Sting  # the informant's call brings it (#515)
var _ride: Ride  # the ride to the job (#400)
## Host: sender -> {target, t, pos}: when and where each player started holding
## E, and T for a take (K15, HoldGate).
var _hold_starts := {}
var _take_starts := {}
## Host: refuses a teleporter's actions for a moment (#255, MoveGuard).
var _move_watch: Node
## Host: peer -> the level id they last confirmed building (_level_built).
var _built_peers := {}
## Score lines by build key (#555): the ride's van-only level has no loot to
## count, so its brief shows the line from the last full build of that layout.
var _score_lines := {}
## Set by the game for real sessions (#207): one random surprise per heist.
var surprises_enabled := false
## Client: the level we last told the host we have built.
var _acked_level := ""
var _job_label: Label3D
var _bags: Array = []   # loot only
var _items: Array = []  # everything carryable (loot and tools), see carryable.gd
var _tools: Array = []  # tool items on the van rack
var _guards: Array = []
var _cameras: Array = []
var _teller: Node3D
var _secured_count := 0
var _time := 0.0


func _ready() -> void:
	add_to_group("heist")
	Network.player_disconnected.connect(_forget_starts)  # K15
	_move_watch = preload("res://scripts/gameplay/move_watch.gd").new()
	_move_watch.name = "MoveWatch"
	_move_watch.heist = self
	add_child(_move_watch)
	add_to_group("interaction_providers")  # player.gd routes "Hold E" through this group
	NetUtil.add_sync(self, [".:level_id", ".:layout_seed", ".:effects", ".:difficulty", ".:van_paint", ".:state", ".:time_left", ".:assault_left", ".:cameras_on", ".:vault_open", ".:office_door_open", ".:cash",
		".:cuffed_ids", ".:unmasked_ids", ".:taped_ids", ".:escaped_ids", ".:alarm_reason", ".:result_text", ".:engine_left", ".:practice_score_line"])
	_build_shared()
	_load_level(level_id)


# --- Queries (safe on every peer) ----------------------------------------------

## True while the heist is running (guards, cameras and heist actions are live).
func is_active() -> bool:
	return state == State.CASING or state == State.ALARM or state == State.ASSAULT


func is_staging() -> bool:
	return state == State.STAGING


## True while players may walk around: staging at the van, or a running heist.
func can_move() -> bool:
	if _ride != null and _ride.revealing():
		return false  # the arrival's shot (#400): a second's stillness, then the cut lands where you stood
	return state == State.STAGING or is_active()


## True in the alarm and in the police assault that follows it (#226).
func is_alarm() -> bool:
	return state == State.ALARM or state == State.ASSAULT


## The police assault (#226): overtime after the police timer ran out.
func is_assault() -> bool:
	return state == State.ASSAULT


## Does running out of police time start an assault here? Not in the tutorial
## or the practice warehouse, where it fails as before.
func assault_enabled() -> bool:
	return real_heist() or training_extras


## Field training (#280): the practice warehouse gets the planning board, the
## negotiator and the police assault for that lesson only (set by Tutorial).
var training_extras := false


## A real target (not the tutorial or the practice warehouse): the assault, the
## score line and the van's quorum apply.
func real_heist() -> bool:
	return level_id != "training" and not Network.dev_tutorial


## The score line in $ (0 = none: practice, where any getaway counts, unless
## the tutorial is teaching it).
## From the target's loot, the same on every peer (the same build); worked out
## each time, so a job switched after the build (setup_index) is accounted for.
func score_line() -> int:
	if not real_heist() and not practice_score_line:
		return 0
	var fixed := Pacing.score_line(level_pacing(), get_players().size())  # the Grand Bank's fixed line
	if fixed >= 0:
		return fixed
	if level != null and is_instance_valid(level) and not level.full:
		return int(_score_lines.get(_full_build(), 0))  # the ride's level has no loot to count (#555)
	var values: Array = []
	for b in _bags:
		# Not the job's item, nor a bonus: the Founder's Statue, a bank night's extras (never required).
		if is_instance_valid(b) and not b.get("job") and not b.get("bonus") and not b.has_meta("bonus"):
			values.append(b.value)
	return score_line_for(values)


## The ride's brief (#555): a target whose score line comes from its loot, on
## the van-only level, before this layout has been built once.
func _score_line_on_arrival() -> bool:
	if level == null or not is_instance_valid(level) or level.full or not real_heist():
		return false
	return Pacing.score_line(level_pacing(), get_players().size()) < 0 and not _score_lines.has(_full_build())


## Does the haul count? The job done, or the score line's worth secured.
func haul_ok() -> bool:
	return score_line() <= 0 or job_done() or cash >= score_line()


## Does an alarm ringing now flood the van's engine (ENGINE_WARMUP)? On a real
## target, unless the crew already has the score and someone is in the green
## zone: they're leaving, and an alarm (a late spot, the saboteur's shot) as
## they climb in shouldn't strand an honest getaway.
func floods_engine() -> bool:
	if not real_heist():
		return false
	if haul_ok():
		for p in get_free_players():
			if in_van_zone(p.global_position):
				return false
	return true


## The saboteur's levers once the alarm rings (saboteur_levers.gd).
func get_levers() -> SaboteurLevers:
	return _levers


## The informant's evidence missions (#514).
func get_informant() -> Informant:
	return _informant


## The sting the informant's call starts (sting.gd, #515).
func get_sting() -> Sting:
	return _sting


## Can `item` be thrown (Q)? Not a Blue Ember drum (#259) nor the Founder's
## Statue: those are carried. The HUD's carry line asks too (#342).
static func throwable(item) -> bool:
	return item != null and not HandTruck.is_drum(item) and item.get("unthrowable") != true


## Pure: the score line for loot worth `values`.
static func score_line_for(values: Array) -> int:
	var total := 0
	for v in values:
		total += int(v)
	return int(total * SCORE_SHARE) / SCORE_ROUND * SCORE_ROUND


## Pure: how many free players must be in the green zone for the van to leave
## (half, rounded up): one player can't drive off alone and strand the crew.
## A duo (`players` in the heist, 2 or fewer): everyone (#378: a duo saboteur
## mustn't drive off alone). A bigger crew down to two free keeps the half, so
## a saboteur holding someone can't veto the van by staying away.
static func van_quorum(free: int, players := -1) -> int:
	if (players if players >= 0 else free) <= 2:
		return maxi(1, free)
	return maxi(1, ceili(free / 2.0))


## Pure: how many of the `free` (not held) players must be aboard: the quorum
## with the score made; everyone when it's short, so nobody (the saboteur
## least of all) can drive the crew off to a loss.
static func van_need(free: int, haul_made: bool, players := -1) -> int:
	return van_quorum(free, players) if haul_made else maxi(1, free)


func is_cuffed(id: int) -> bool:
	return id in cuffed_ids


## Host-side gate for every action a player asks for: not caught by a guard,
## not tied up, not held by a teammate. (player.gd blocks these locally too, but
## the host can't trust a client.)
func can_act(peer: int) -> bool:
	return can_act_unmasked(peer) and not is_unmasked(peer)


## can_act without the mask: what an unmasked customer may still do (High
## Street's social errands, Obstacle.casual and a trusting keyholder, #611).
func can_act_unmasked(peer: int) -> bool:
	if _punches != null and (_punches.is_staggered(peer) or _punches.is_knocked_out(peer)):
		return false  # punched (#332)
	if _knock_downs != null and _knock_downs.is_down(get_player(peer)):
		return false  # knocked flat, or slipped (#416, #337)
	return not is_cuffed(peer) and not _is_tied(peer) and not _is_held(peer) and not is_nabbed(peer)


## In a guard's grip, cuffs closing (GuardCatch)?
func is_nabbed(peer: int) -> bool:
	return _guard_catch != null and _guard_catch.is_nabbed(peer)


func get_guard_catch() -> GuardCatch:
	return _guard_catch


## Host, from a flying item each tick (#335): did it bonk someone between `from` and `to`?
func thrown_hit(item: Node3D, from: Vector3, to: Vector3) -> bool:
	return _bonk != null and _bonk.hit(item, from, to)


## Host: a chasing guard reaches `peer`: he grabs them (the cuffs close over
## time, GuardCatch). False if he can't (they're slipping away, or held).
func guard_grab(peer: int, guard: Node3D) -> bool:
	return _guard_catch != null and _guard_catch.grab(guard, peer)


## Casing: still unmasked (a member of the public)?
func is_unmasked(peer: int) -> bool:
	return peer in unmasked_ids


## How much `p` draws a guard's or camera's suspicion: 1 masked; unmasked, 0 in
## public and TRESPASS_RATE in a restricted area.
func spot_factor(p: Node3D) -> float:
	if not is_unmasked(p.name.to_int()):
		return _nights.masked_factor(p) if _nights != null else 1.0  # a mask in a fire drill's crowd
	if ManualItem.reading_by(self, p.name.to_int()):
		return TRESPASS_RATE  # a customer reading Heisting for Dummies draws attention anywhere (#470)
	if _nights != null and _nights.blends_in(p):
		return 0.0  # a fire drill: one of the crowd, wherever they walk
	if level != null and level.is_restricted(p.global_position):
		return TRESPASS_RATE * (Perks.SMOOTH_TALKER if Perks.has(p, "perk_smooth_talker") else 1.0)
	return 0.0


## How far guards see now (guard.gd): x1.2 for a minute after one found Heisting
## for Dummies (ManualWatch, #470).
func guard_view_boost() -> float:
	var w := ManualWatch.of(self)
	return w.boost() if w != null else 1.0


## Casing: is unmasked `peer` standing somewhere staff-only (drawing attention)?
func trespassing(peer: int) -> bool:
	var p := get_player(peer)
	return p != null and is_unmasked(peer) and level != null and level.is_restricted(p.global_position) \
		and not (_nights != null and _nights.blends_in(p))


## Security tapes (#203): is `peer`'s face on the tapes?
func is_taped(peer: int) -> bool:
	return peer in taped_ids


## The level's tape recorder, or null (the training warehouse has none).
func get_tape_recorder():
	var r = level.obstacles.get("tapes") if level != null else null
	return r if r != null and is_instance_valid(r) else null


## Host: a camera saw unmasked `peer`. Recorded unless the tapes are gone.
func record_face(peer: int) -> void:
	if not multiplayer.is_server() or not is_active() or is_taped(peer):
		return
	var rec = get_tape_recorder()
	if rec == null or not rec.recording():
		return
	taped_ids.append(peer)
	heist_event.emit("face_taped", {"id": peer})
	print("[heist] %s is on the security tapes" % peer)


## Host: `by` took the tapes. Every recorded face goes with them.
func take_tapes(by: int) -> void:
	if not multiplayer.is_server():
		return
	taped_ids = PackedInt32Array()
	heist_event.emit("tapes_taken", {"by": by})


## Extra HUD banner lines for `peer` from the heist's add-ons (tapes, the
## negotiator, surprises): each module adds its own.
func banner_extras(peer: int) -> PackedStringArray:
	var out := PackedStringArray()
	if is_taped(peer) and is_active():
		out.append(tr("Your face is on the security tapes — take them before you leave"))
	if _negotiation != null:
		out.append_array(_negotiation.banner_lines())
	if _surprises != null:
		out.append_array(_surprises.banner_lines())
	if _nights != null:
		out.append_array(_nights.banner_lines())  # a power cut, a fire drill
	if _job != null:
		out.append_array(_job.banner_lines())  # the job is off (#227)
	if _levers != null:
		out.append_array(_levers.banner_lines())  # a stalled van, a tip (saboteur levers)
	if _guard_catch != null and is_active():
		out.append_array(_guard_catch.banner_lines(peer))  # a teammate is being cuffed
	if engine_left > 0.0 and is_active():
		out.append(tr("The driver panicked and flooded the engine! The van can leave in %d s") % ceili(engine_left))
	if level != null and is_instance_valid(level) and level.has_method("banner_lines"):
		out.append_array(level.banner_lines(peer))  # a level's own (the Grand Bank's Clink)
	return out


func get_negotiation() -> Negotiation:
	return _negotiation


func get_planning() -> Planning:
	return _planning


func get_surprises() -> Surprises:
	return _surprises


## Tonight's event on the bank (bank_nights.gd).
func get_nights() -> BankNights:
	return _nights


## An interaction offer, or "no power" in its place while a power cut stops
## its tool (bank nights).
func powered(offer: Dictionary) -> Dictionary:
	return _nights.powered(offer) if _nights != null else offer


func get_footsteps() -> Footsteps:
	return _footsteps


## Drill jams and lockpick pins (#228).
func get_skill_checks() -> SkillChecks:
	return _skill


## The drill's heat meter on the vault door and thin walls (DrillHeat).
func get_drill_heat() -> DrillHeat:
	return _drill_heat


## Safes cracked by ear (SafeEar).
func get_safe_ear() -> SafeEar:
	return _safe_ear


## Host: the drill targets that can jam (the trucks' locks; the vault door and
## thin walls have the heat meter instead, and safes aren't drilled).
## None on layout seed 0 (tests, dev runs, --seed=0), in the tutorial warehouse,
## or in scripted dev runs: those must play the same every time.
func drill_targets() -> Array[String]:
	var out: Array[String] = []
	if level == null or layout_seed == 0 or level_id == "training" or Network.dev_heist_run or Network.dev_tools_run or Network.dev_stealth_run or Network.dev_tutorial_run or Network.dev_restraint_run:
		return out
	for id: String in level.obstacles:
		var o = level.obstacles[id]
		if o is ArmoredTruck:
			out.append(id)
	return out


## Seconds until the police arrive if the alarm trips now: the tier's, halved
## while a patrol car is cruising past (#207).
func alarm_police_time() -> float:
	return police_time() * (_surprises.police_factor() if _surprises != null else 1.0)


## How fast guards grow suspicious right now (a shift change halves it, #207).
func guard_focus() -> float:
	var f: float = _surprises.guard_focus() if _surprises != null else 1.0
	if level != null and is_instance_valid(level) and level.has_method("guard_focus"):
		f *= level.guard_focus()  # a level's own (the Grand Bank's false alarm: on edge)
	return f


## Any peer: put my mask on (after holding the key MASK_TIME). One-way.
@rpc("any_peer", "call_local", "reliable")
func request_mask_up() -> void:
	if not multiplayer.is_server() or not is_active():
		return
	var id := _sender()
	var i := unmasked_ids.find(id)
	if i < 0:
		return
	unmasked_ids.remove_at(i)
	print("[heist] %s masked up" % id)
	heist_event.emit("masked_up", {"by": id})


func get_players() -> Array[Node]:
	if players_root == null:
		return []
	return players_root.get_children()


## The level's guards and loot bags (read-only use: music tension, #72).
func get_guards() -> Array:
	if _police != null and not _police.officers.is_empty():
		var out: Array = _guards.duplicate()
		for o in _police.officers:
			if is_instance_valid(o):
				out.append(o)  # officers are guards too (#226)
		return out
	return _guards


## The job (#227).
func get_job() -> Job:
	return _job


## Is this heist's job done? (Leaving with it counts, even with no cash.)
func job_done() -> bool:
	return _job != null and _job.done


## The police assault's officers (#226).
func get_police() -> Police:
	return _police


## Host: the peers that have built the current level (they can take its syncs).
func built_peers() -> Array[int]:
	var out: Array[int] = []
	for p: int in _built_peers:
		if _built_peers[p] == _current_build():
			out.append(p)
	return out


func get_bags() -> Array:
	return _bags


func get_player(id: int) -> Node3D:
	if players_root == null:
		return null
	return players_root.get_node_or_null(str(id)) as Node3D


## Still in the game: not guard-caught and not tied up. A merely *held* player
## still counts (otherwise one grab could end the heist). Used for end
## conditions and for who escapes in the van.
func get_free_players() -> Array[Node3D]:
	var out: Array[Node3D] = []
	for p in get_players():
		var id := p.name.to_int()
		if not is_cuffed(id) and not _is_tied(id):
			out.append(p as Node3D)
	return out


## Who guards and cameras can spot: everyone except guard-caught players.
## Tied or held players can still be seen, so getting tied up in view of a
## camera is a deniable way to trip the alarm.
func get_visible_players() -> Array[Node3D]:
	var out: Array[Node3D] = []
	for p in get_players():
		if not is_cuffed(p.name.to_int()):
			out.append(p as Node3D)
	return out


## Who guards chase and catch: not caught, tied, held or already nabbed.
func get_catchable_players() -> Array[Node3D]:
	var out: Array[Node3D] = []
	for p in get_players():
		var id := p.name.to_int()
		if not is_cuffed(id) and not _is_tied(id) and not _is_held(id) and not is_nabbed(id):
			out.append(p as Node3D)
	return out


## Who won, given how the heist ended. Pure. The Informant's table (#516,
## docs/superpowers/specs/2026-12-03-informant-design.md "Win and lose"):
## s = {state, saboteur (peer id or -1), escaped_ids, haul_ok (default true),
##      sting_in_place (default false), informant_aboard (default: the saboteur
##      is in escaped_ids)}.
## - no saboteur: "none" (the plain result);
## - the van left, the sting is in place and the informant is aboard and free:
##   "saboteur", haul or no haul;
## - the van left with a non-saboteur aboard and the haul counts: "crew" (the
##   informant left behind beats the sting);
## - anything else (short, busted, SWAT, everyone tied): "none". A crew that
##   fails on its own no longer hands the saboteur the win.
static func decide_winner(s: Dictionary) -> String:
	var saboteur: int = s.saboteur
	if saboteur == -1:
		return "none"
	if s.state != State.ESCAPED:
		return "none"
	var aboard: bool = s.get("informant_aboard", saboteur in s.escaped_ids)
	if s.get("sting_in_place", false) and aboard:
		return "saboteur"
	if s.get("haul_ok", true):
		for id in s.escaped_ids:
			if id != saboteur:
				return "crew"
	return "none"


## The loot bag `peer` is carrying, or null. Loot only: securing, carry speed
## and objectives use this. For "is their hand full?" use carried_item().
func carried_bag(peer: int):
	for b in _bags:
		if b.carried_by == peer:
			return b
	return null


## True if `peer` carries loot that slows them down (not light jewelry).
func carrying_heavy(peer: int) -> bool:
	if _hostages != null and _hostages.dragging(peer) != "":
		return true  # dragging a hostage: carry speed, no sprint or jump
	if _limp_bodies != null and _limp_bodies.carried_by(peer) != null:
		return true  # a body over the shoulder (#410)
	if HandTruck.of_peer(level, peer) != null:
		return true  # wheeling the hand truck (#259): no sprint or jump
	if GoldCart.helping(self, peer) != null or BullionCart.helping(level, peer) != null:
		return true  # on the other side of the gold cart (#339) or the bullion cart (#506)
	var bag = carried_bag(peer)
	return bag != null and not bag.light


## How fast `peer` moves while carrying_heavy(): `normal` (player.gd's), except
## a Blue Ember drum by hand crawls and the hand truck rolls (#259, HandTruck).
func carry_speed(peer: int, normal: float) -> float:
	var cart := GoldCart.helping(self, peer)
	if cart != null:
		return cart.carry_speed(normal)  # the helper goes at the cart's pace (#339)
	var bullion := BullionCart.helping(level, peer)
	if bullion != null:
		return bullion.pace_for(bullion.pushed_by)  # the bullion cart's other side (#506)
	var truck := HandTruck.of_peer(level, peer)
	var speed := _carry_speed_with(peer, normal, truck)
	if truck is BullionCart:
		return minf(speed, truck.pace_for(peer))  # loot in hand or a hostage too: never faster than its load (#506)
	return speed


func _carry_speed_with(peer: int, normal: float, truck: HandTruck) -> float:
	var bag = carried_bag(peer)
	if bag != null and bag.has_method("carry_speed"):
		return bag.carry_speed(normal)  # the Founder's Statue (founder_statue.gd), a gold bar
	var dragging := _hostages != null and _hostages.dragging(peer) != ""
	if truck != null and not dragging and (bag == null or HandTruck.is_drum(bag)):
		return truck.pace_for(peer)  # the truck rolls a drum (or nothing), not other loot or a hostage
	return HandTruck.DRUM_SPEED if HandTruck.is_drum(bag) else normal


## Is `peer` wheeling a hand truck (#259)? G lets go of it.
func pushing_truck(peer: int) -> bool:
	return HandTruck.of_peer(level, peer) != null


## Is `peer` doing something a civilian would notice (#54)? Carrying a tool or
## loot, grabbing/tying/untying someone, or escorting staff. Walking around
## empty-handed isn't: the crew look like customers until they act.
func is_acting(peer: int) -> bool:
	if carried_item(peer) != null:
		return true
	var r := get_tree().get_first_node_in_group("restraints")
	if r != null and (r.actions.has(peer) or peer in r.held_by.values()):
		return true
	if _takedowns != null and _takedowns.actions.has(peer):
		return true  # taking someone down
	if _weapons != null and _weapons.actions.has(peer):
		return true  # holding someone up, tasing, firing
	if _hostages != null and (_hostages.actions.has(peer) or _hostages.dragging(peer) != ""):
		return true  # grabbing, tying, untying or dragging a civilian
	return _teller != null and (_teller.escorted_by == peer or _teller.grabbing_by == peer)


func get_takedowns() -> Takedowns:
	return _takedowns


func get_punches() -> Punches:
	return _punches


## Knock-downs (#416): KnockDownWatch, or null.
func get_knock_downs() -> KnockDownWatch:
	return _knock_downs


## Knocked-out bodies (#409): LimpBodies, or null before the level is built.
func get_limp_bodies() -> LimpBodies:
	return _limp_bodies


## Where body `b` (a character from get_bodies()) lies: its LimpBody while it's
## limp (#409), otherwise where the character is.
func body_position(b: Node3D) -> Vector3:
	var lb: LimpBody = _limp_bodies.body_for(b) if _limp_bodies != null else null
	return lb.global_position if lb != null else b.global_position


func get_slip_trip() -> SlipTrip:
	return _slip_trip


func get_puzzles() -> PuzzleHost:
	return _puzzles


func get_lemons() -> LemonTools:
	return _lemons


func get_shouts() -> ShoutNoise:
	return _shouts


func get_slapstick() -> SlapstickSabotage:
	return _slapstick


## Is `npc` one of the assault's police officers (#226)? Punches only stagger them.
func is_officer(npc: Node) -> bool:
	return _police != null and npc in _police.officers


func get_weapons() -> Weapons:
	return _weapons


func get_holdup_lines() -> HoldupLines:
	return _holdup_lines


func get_hostages() -> Hostages:
	return _hostages


## Dragging someone (#55) fills your one free hand too.
## Public (#339): punches, takedowns and drags ask too.
func hands_full(peer: int) -> bool:
	return _hands_full(peer)


func _hands_full(peer: int) -> bool:
	return carried_item(peer) != null or (_hostages != null and _hostages.dragging(peer) != "") \
		or (_limp_bodies != null and _limp_bodies.carried_by(peer) != null) \
		or GoldCart.helping(self, peer) != null or BullionCart.helping(level, peer) != null  # both hands on a cart (#339, #506)


func get_civilians() -> Array:
	return level.civilians if level else []


## The level's pay phone (#186), or null.
func get_pay_phone():
	return level.pay_phone if level != null and is_instance_valid(level.pay_phone) else null


## Host (#186): a civilian got through to the police. The alarm goes, and the
## police are already `head_start` seconds closer.
func police_called(civilian: String, by: int, head_start: float, reason: String) -> void:
	if not multiplayer.is_server() or state != State.CASING:
		return
	raise_alarm(reason, by)
	time_left = maxf(10.0, alarm_police_time() - head_start)
	heist_event.emit("police_called", {"civilian": civilian, "on": by})


## Bodies (#185): guards and civilians who are out cold or tied up. Guards who
## see one get suspicious; civilians who see one run for help.
func get_bodies() -> Array[Node3D]:
	var out: Array[Node3D] = []
	if level == null:
		return out
	for g in level.guards:
		if is_instance_valid(g) and g.is_out() and not g.has_meta("dev_unseen") 				and not (_knock_downs != null and _knock_downs.is_down(g)):  # (--dev-grand-run counts its own: #429; knocked flat for a second isn't a body, #416)
			out.append(g)
	for c in level.civilians:
		if is_instance_valid(c) and (c.is_out() or c.cstate == Civilian.CState.TIED):
			out.append(c)
	return out


## Whatever `peer` holds in their one free hand (loot or tool), or null.
func carried_item(peer: int):
	for it in _items:
		if it.carried_by == peer:
			return it
	return null


func get_items() -> Array:
	return _items


func get_tools() -> Array:
	return _tools


## The id of the tool `peer` holds (a Tools.DEFS key), or "" if none.
func carried_tool(peer: int) -> String:
	var item = carried_item(peer)
	return item.tool_id if item != null and item in _tools else ""


## Where a player stands for any tool: in the cargo, a capsule and a hand's
## width off the cabinet, square-on to both rows.
static func rack_aisle_x() -> float:
	return rack_rect().end.x + 0.65


## How many rows the rack has (RACK_PER_ROW tools each).
static func rack_rows() -> int:
	return ceili(VAN_TOOLS.size() / float(RACK_PER_ROW))


## The rack cabinet's footprint on the ground (x, z): from the van's left wall
## to 0.2 m past the near row.
static func rack_rect() -> Rect2:
	return Rect2(VAN_LEFT_X, RACK_Z0 - RACK_STEP / 2.0, RACK_X + 0.2 - VAN_LEFT_X, RACK_STEP * RACK_PER_ROW)


## Where tool `i` of VAN_TOOLS sits on the rack (the far row on its step).
static func rack_slot(i: int) -> Vector3:
	var row := i / RACK_PER_ROW
	return Vector3(RACK_X - RACK_ROW_GAP * row, RACK_TOP + RACK_TIER * row + 0.2, RACK_Z0 + RACK_STEP * (i % RACK_PER_ROW))


## What a player standing at `pos` aims through: in the van's cargo, its open
## back (the "van" target, the whole width of the opening) so nothing outside is
## blocked from inside (#395). From the street it stays: aim at the van to leave;
## inside, the crew radio does the van's job.
func aim_excludes(pos: Vector3) -> Array[RID]:
	var out: Array[RID] = []
	if level != null and level.van_door != null and VAN_CARGO.has_point(pos + Vector3(0, 0.5, 0)):
		out.append(level.van_door.get_rid())
	if _limp_bodies != null:
		out.append_array(_limp_bodies.carried_rids())  # a body over someone's shoulder (#410)
	return out


func in_van_zone(pos: Vector3) -> bool:
	var at := pos + Vector3(0, 0.5, 0)
	return VAN_ZONE.has_point(at) or VAN_CARGO.has_point(at)


## Where player `index` (re)spawns: in the moving van's cargo when this session
## rides to the job (#400), else on the pavement behind the van (the tutorial).
func spawn_point(index: int) -> Vector3:
	if ride_enabled():
		return Ride.spawn_point(index)
	return SPAWN_POINTS[maxi(index, 0) % SPAWN_POINTS.size()]


## The body's yaw at spawn_point(index): out of the open back on the ride, else
## at the van (spawn_yaw).
func spawn_facing(index: int) -> float:
	return Ride.spawn_yaw(index) if ride_enabled() else spawn_yaw(index)


## Where a newcomer spawns: {pos, yaw}. On the ride the cargo is tight and a job
## switch leaves everyone where they stand, so it's the first cargo spot (from
## `index` on) with nobody within RIDE_SPOT_CLEAR; else spawn_point(index).
func join_spot(index: int) -> Dictionary:
	if ride_enabled():
		for k in Ride.SPAWNS.size():
			var sp := Ride.spawn_point(index + k)
			var taken := false
			for p in get_players():
				if _flat_dist((p as Node3D).global_position, sp) < RIDE_SPOT_CLEAR:
					taken = true
			if not taken:
				return {"pos": sp, "yaw": Ride.yaw_from(sp)}
		# Every spot crowded: the one farthest from everyone.
		var best := Ride.spawn_point(index)
		var best_gap := -1.0
		for sp: Vector3 in Ride.SPAWNS:
			var gap := INF
			for p in get_players():
				gap = minf(gap, _flat_dist((p as Node3D).global_position, sp))
			if gap > best_gap:
				best_gap = gap
				best = sp
		return {"pos": best, "yaw": Ride.yaw_from(best)}
	return {"pos": spawn_point(index), "yaw": spawn_facing(index)}


## The ride (#400): does this session ride to the job (the target loaded now)?
func ride_enabled() -> bool:
	return _ride != null and _ride.enabled()


## Riding in the moving van right now (this peer): STAGING on a target that rides.
func riding() -> bool:
	return _ride != null and _ride.riding()


## "riding", "braking" (the host called the driver) or "" (not riding).
func ride_phase() -> String:
	if not riding():
		return ""
	return "braking" if _ride.braking() else "riding"


func get_ride() -> Ride:
	return _ride


## Host, from the ride on arrival (Ride._arrive_now): the doors open on the
## target. The crew has just been placed in the cargo; the heist starts.
func arrive_at_target() -> void:
	if not multiplayer.is_server() or not is_staging():
		return
	_move_watch.grace_all()  # the arrival's turn and step aren't a teleport (#255)
	start_heist()
	heist_event.emit("van_arrived", {})


## Host: connected players still loading the job (no body yet, or not done
## building the target): the radio says so before anyone leaves without them.
## `only`: count just these peers (the brake's crew, #555: someone who joins at
## the black catches up once the heist starts, like a mid-heist joiner).
func crew_loading(only := PackedInt32Array()) -> int:
	if not multiplayer.is_server():
		return 0
	var n := 0
	for peer in multiplayer.get_peers():
		if Network.is_bot(peer) or (not only.is_empty() and not peer in only):
			continue
		if get_player(peer) == null or _built_peers.get(peer, "") != _current_build():
			n += 1
	return n


## The body's yaw at spawn point `index`: facing SPAWN_LOOK_AT (forward is -Z).
static func spawn_yaw(index: int) -> float:
	var sp: Vector3 = SPAWN_POINTS[maxi(index, 0) % SPAWN_POINTS.size()]
	var d := SPAWN_LOOK_AT - sp
	return atan2(-d.x, -d.z)


## What `peer` can do with `target` right now: {prompt, time} or {} for nothing.
## Targets are the "interact_id" metadata on colliders: vault, panel, van,
## item:<name> (bag:<name> is an older alias), player:<peer id>.
func get_interaction(target: String, peer: int) -> Dictionary:
	if is_staging():
		# Before the job, only the host acts: start it at the van (its back, or the
		# crew radio inside), or pick the target.
		if ride_enabled():
			# The ride (#400): the van is moving, its back netted; the radio tells the
			# driver to go to the job. Nothing more once the van is braking.
			if _ride.braking():
				return {}
			if target == "van_radio" and peer == 1:
				var loading := crew_loading()
				if loading > 0:  # "not everyone's here": the hold still goes
					return {"prompt": tr("Drive to the job (%d still climbing in)") % loading, "time": START_TIME}
				return {"prompt": tr("Drive to the job"), "time": START_TIME}
			if target == "van":
				return {}
		elif target in ["van", "van_radio"] and peer == 1:
			return {"prompt": "Start heist", "time": START_TIME}
		# The host picks the target at the job board (levels + hostages spec).
		if target == "tier_sign" and peer == 1:
			return {"prompt": tr("Difficulty: %s → %s") % [tr(Difficulty.get_tier(difficulty).name),
				Difficulty.get_tier(Difficulty.next_id(difficulty)).name], "time": JOB_TIME}
		# A press opens the picker (JobPicker); the crew sees who decides. Not in the
		# tutorial's warehouse (not on the board: one press would leave the lesson).
		if target == "job_board" and level_id in Levels.available():
			if peer == 1:
				return {"prompt": "Pick the job", "time": 0.0}
			return {"prompt": "The host picks the job", "time": 0.0, "info_only": true}
		return {}
	if not is_active() or not can_act(peer) or target == "":
		return {}
	if target in ["vault", "office_door", "panel"] and not level.obstacles.has(target):
		return {}
	if target == "vault":
		if vault_open:
			return {}
		# The clean way in needs the drill (#43), and the drill runs hot (DrillHeat:
		# a host-timed hold); the dirty way is the teller (teller.gd). A power cut
		# (bank nights) kills it: powered() and DrillHeat.host_step agree.
		return powered(_drill_heat.offer("vault", peer)) if _drill_heat else {}
	if target == "office_door":
		if office_door_open:
			return {}
		# Lockpicks open it quietly; anyone can break it, but guards hear that (#44).
		if carried_tool(peer) == "lockpicks":
			return {"prompt": "Pick the lock", "time": DOOR_PICK_TIME, "puzzle": "pins", "tool": "lockpicks"}  # springy pins (#629)
		return {"prompt": "Break the door open (loud)", "time": DOOR_BREAK_TIME,
			"hint": "Needs lockpicks to open quietly"}
	if target == "panel":
		# Needs the laptop, both ways: anyone holding it can turn the cameras back on
		# (a deniable sabotage).
		if carried_tool(peer) != "laptop":
			return {"prompt": "Needs a laptop", "time": 0.0, "info_only": true}
		if _lemons != null and _lemons.bluescreen:
			return _lemons.panel_offer()  # the lemon laptop (#336): smack it first
		var prompt := tr("Disable security cameras") if cameras_on else tr("Turn security cameras back on")
		# The password puzzle (#630; a sticky note nearby gives it away).
		return powered({"prompt": prompt, "time": PANEL_HACK_TIME, "tool": "laptop", "puzzle": "password"})
	if target == "van" or target == "van_radio":  # the crew radio in the cargo is the van's too (#395)
		if cash <= 0 and not is_assault() and not job_done():  # overtime, or the job done: a way out (#226, #227)
			# Otherwise the saboteur could end the heist in the first second.
			return {"prompt": "Secure some loot first", "time": 0.0, "info_only": true}
		if _levers != null and _levers.stalled():  # the saboteur pulled a spark plug
			return {"prompt": tr("The engine's stalled! %d s (or kick it at the hood)") % ceili(_levers.stall_left),
				"time": 0.0, "info_only": true}
		if engine_left > 0.0:  # the alarm made the driver flood it (loud balance)
			return {"prompt": tr("The driver flooded the engine! %d s — hold the street") % ceili(engine_left),
				"time": 0.0, "info_only": true}
		# The alarm is ringing: the driver has the engine running (K10). The
		# prompt says who's aboard, so a quick exit doesn't strand anyone.
		var free := get_free_players()
		var aboard := 0
		for p in free:
			if in_van_zone(p.global_position):
				aboard += 1
		# Who gets a say: free and not held (a grabbed teammate can't veto).
		var voters := get_catchable_players()
		var voters_aboard := 0
		for p in voters:
			if in_van_zone(p.global_position):
				voters_aboard += 1
		var need := van_need(voters.size(), haul_ok(), get_players().size()) if real_heist() else 1
		if need > 1 and voters_aboard < need:
			if not haul_ok():  # a short getaway is a loss: nobody does it to the others
				return {"prompt": tr("Leave in the van — SHORT of the score ($%s of $%s): all %d must be aboard, %d are") % [
					money(cash), money(score_line()), need, voters_aboard], "time": 0.0, "info_only": true}
			return {"prompt": tr("Leave in the van — %d of %d aboard (needs %d in the green zone)") % [voters_aboard, voters.size(), need],
				"time": 0.0, "info_only": true}
		return {"prompt": tr("Leave in the van — %d of %d aboard (everyone in the green zone escapes)") % [aboard, free.size()],
			"time": VAN_ALARM_TIME if is_alarm() else VAN_TIME}
	var item = _item_for_target(target)
	if item != null:
		# One free hand: nothing to pick up while you're holding something.
		if not item.is_pickable() or _hands_full(peer):
			return {}
		var pick_time: float = item.pickup_time() * (Perks.QUICK_HANDS if item in _bags and Perks.has(get_player(peer), "perk_quick_hands") else 1.0)
		return {"prompt": item.pickup_prompt(), "time": pick_time}
	if target.begins_with("player:"):
		var id := target.substr(7).to_int()
		var me := get_player(peer)
		var them := get_player(id)
		if id != peer and is_cuffed(id) and (me == null or them == null or Storey.same(me.global_position, them.global_position)):
			return {"prompt": "Free teammate", "time": FREE_TIME}  # a floor apart, not offered (the host refuses it)
	return {}


## The HUD banner during staging (first impression): at most three short lines.
## The main job (packed, #227; or "STAGING" when there's none), how many ways in
## and where the full brief is, then what to do next. The full brief is the
## brief panel by the van (brief_panel_lines, reads_brief).
## `at_van`: the brief panel is up, so the pointer to it goes (one line fewer).
## `ride` (#400, ride_phase()): "riding" in the moving van, "braking" on the way
## in, "" at a parked van (the tutorial).
static func staging_banner(is_host: bool, job_line: String, ways: int, at_van := false, ride := "") -> String:
	var lines := PackedStringArray()
	lines.append(I18n.show(job_line) if job_line != "" else I18n.t("STAGING — the crew gathers at the van"))
	if ride == "braking":
		lines.append(I18n.t("Pulling up at the job…"))
		return "\n".join(lines)
	if ride == "riding":
		if not at_van:
			lines.append(I18n.t("Ways in: %d — full brief on the van's wall") % ways if ways > 0 else I18n.t("Full brief on the van's wall"))
		lines.append(Glyphs.fill(I18n.t("Pick the job on the board, then hold {interact} on the radio to drive there")) if is_host
			else I18n.t("Riding to the job: the host picks it and calls the driver"))
		return "\n".join(lines)
	if not at_van:
		lines.append(I18n.t("Ways in: %d — full brief at the van") % ways if ways > 0 else I18n.t("Full brief at the van"))
	lines.append(Glyphs.fill(I18n.t("Hold {interact} on the van to start the heist")) if is_host else I18n.t("Waiting for the host to start the heist"))
	return "\n".join(lines)


## The full brief for the HUD's brief panel: a heading with the tier, then
## every brief() line unpacked (the target, the ways in, hired help) but the
## main job's, which the banner above it already shows.
func brief_panel_lines() -> PackedStringArray:
	var out := PackedStringArray([tr("THE JOB") + "   ·   " + tr(Difficulty.get_tier(difficulty).name)])
	if _nights != null and _nights.brief_line() != "":
		out.append(_nights.brief_line())  # tonight's bank night: plan around it
	var job := job_brief_line()
	for b in brief():
		if job == "" or b != job:
			out.append(I18n.show(b))
	return out


## The main job's brief line (packed), or "" when the target has none.
func job_brief_line() -> String:
	return _job.brief_line() if _job != null else ""


## How many ways in the current target has (#259).
func ways_in_count() -> int:
	return level.approaches().size() if level != null else 0


## Is a player at `pos` by the van, where the full brief shows? Its back (the
## van zone) and its cargo, with the tool rack and the brief board. `was`: it showed
## last frame, so the zone is BRIEF_MARGIN bigger (stepping about on its edge
## doesn't flicker the panel and the banner).
static func reads_brief(pos: Vector3, was := false) -> bool:
	var zone := BRIEF_ZONE.grow(BRIEF_MARGIN) if was else BRIEF_ZONE
	return zone.has_point(pos + Vector3(0, 0.5, 0))


static func money(v: int) -> String:
	var s := str(absi(v))
	var out := ""
	while s.length() > 3:
		out = "," + s.right(3) + out
		s = s.left(s.length() - 3)
	return s + out


# --- Requests from players (run on the host) ---------------------------------------

## Any peer -> host: I started holding E on `target` (K15: the host times holds).
@rpc("any_peer", "call_local", "reliable")
func request_hold_start(target: String) -> void:
	_record_start(_hold_starts, target)


## Any peer -> host: I started holding T on `target` (taking a bag, K15).
@rpc("any_peer", "call_local", "reliable")
func request_take_start(target: String) -> void:
	_record_start(_take_starts, target)


func _record_start(table: Dictionary, target: String) -> void:
	if not multiplayer.is_server() or target.length() > 128:
		return
	var sender := _sender()
	var p := get_player(sender)
	if p == null or not move_ok(sender):
		return  # spectators and players who left have nothing to hold; teleporters wait (#255)
	HoldGate.record(table, sender, target, Time.get_ticks_msec() / 1000.0, p.global_position)
	if table == _hold_starts and _lemons != null:
		_lemons.on_hold_start(sender, target)  # a lemon blue-screens or squeaks (#336)


## Host: may `sender` have what `info` offers on `target` now? The hold's time
## through HoldGate (hold_ok); a tool puzzle (#628) played as one needs its
## minimum open there (PuzzleHost.solve_ok); "Hold instead" is the slower hold.
func interact_ok(sender: int, target: String, info: Dictionary) -> bool:
	if _puzzles == null or not ToolPuzzles.is_puzzle(info):
		return hold_ok(sender, target, float(info.get("time", 0.0)))
	if _puzzles.hold_instead(sender):
		return hold_ok(sender, target, ToolPuzzles.hold_time(info, true))
	if not move_ok(sender):
		return false
	if sender == multiplayer.get_unique_id() or Network.is_bot(sender):
		_puzzles.forget(sender)  # the host's own panel, dev runs, bots: untimed, as holds are
		_puzzles.tell_solved(sender, target)
		return true
	if not _puzzles.solve_ok(sender, target):
		return false
	_puzzles.tell_solved(sender, target)  # its panel closes, even if the target offers the puzzle again
	return true


## Where an interaction target is (host), or null.
func target_position(target: String):
	return _target_position(target)


## Host: did `sender` really hold E (or T, `take`) on `target` for `time`
## seconds, recently, from about where they stand now? The host and tutorial
## bots act through the host and aren't timed (K15, HoldGate). A passing check
## uses the hold up.
func hold_ok(sender: int, target: String, time: float, take := false) -> bool:
	if not move_ok(sender):
		return false  # just moved further than anyone could (#255)
	if time <= 0.0 or sender == multiplayer.get_unique_id() or Network.is_bot(sender):
		return true
	var p := get_player(sender)
	return HoldGate.consume(_take_starts if take else _hold_starts, sender, target, time,
		Time.get_ticks_msec() / 1000.0, p.global_position if p else null)


func _forget_starts(peer: int) -> void:
	_hold_starts.erase(peer)
	if _puzzles:
		_puzzles.forget(peer)
	_take_starts.erase(peer)
	_move_watch.forget(peer)


## Host: `peer` just moved further than anyone could (#255). Whatever they
## carry stays where they last stood honestly, so teleporting loot is pointless.
func on_move_violation(peer: int, last_honest: Vector3) -> void:
	var item = carried_item(peer)
	if item != null:
		_drop_item(item, last_honest)


## Host: may `sender` act? Not for a moment after moving further than any
## honest player could (#255). The host and tutorial bots are always trusted.
func move_ok(sender: int) -> bool:
	if sender == multiplayer.get_unique_id() or Network.is_bot(sender):
		return true
	return not _move_watch.is_paused(sender)


## Any peer -> host: I started / stopped holding E on a host-timed hold of
## mine (the drill on the vault door: DrillHeat runs it).
@rpc("any_peer", "call_local", "reliable")
func request_action_start(kind: String, _target_id: int) -> void:
	if multiplayer.is_server() and _drill_heat and kind.get_slice(":", 1) == "vault":
		_drill_heat.start(_sender(), kind)


@rpc("any_peer", "call_local", "reliable")
func request_action_end() -> void:
	if multiplayer.is_server() and _drill_heat:
		_drill_heat.stop(_sender())


## What the HUD shows `peer` while that hold runs.
func hold_status(peer: int) -> Dictionary:
	return _drill_heat.hold_status(peer) if _drill_heat else {}


@rpc("any_peer", "call_local", "reliable")
func request_interact(target: String) -> void:
	if not multiplayer.is_server():
		return
	var sender := _sender()
	var p := get_player(sender)
	var info := get_interaction(target, sender)
	if p == null or info.is_empty() or info.get("info_only", false):
		return  # nothing to do, or just a hint like "Needs a thermal drill"
	var target_pos = _target_position(target)
	if target_pos == null or _flat_dist(p.global_position, target_pos) > INTERACT_RANGE + 1.0:
		return
	if target.begins_with("player:") and not Storey.same(p.global_position, target_pos):
		return  # a floor apart: no freeing anyone through it (the Grand Bank's Clink, #353)
	if not interact_ok(sender, target, info):
		return  # the hold wasn't really held (K15), or the puzzle was too quick (#628)

	if target == "job_board":
		if sender == multiplayer.get_unique_id():
			job_board_opened.emit()  # the host's own picker; request_job does the switch
	elif target == "tier_sign":
		set_difficulty(Difficulty.next_id(difficulty))
	elif target == "vault":
		# Players drill through DrillHeat's hold; only scripted actors (dev runs,
		# tutorial bots) get here and through.
		if _drill_heat:
			_drill_heat.finish_scripted("vault", sender)
	elif target == "office_door":
		office_door_open = true
		if carried_tool(sender) == "lockpicks":
			print("[heist] office door picked")
			heist_event.emit("door_picked", {"by": sender})
		else:
			print("[heist] office door broken open")
			heist_event.emit("door_broken", {"by": sender})
			make_noise(_office_door.global_position, DOOR_NOISE_RADIUS)
	elif target == "panel":
		cameras_on = not cameras_on
		print("[heist] cameras %s" % ("enabled" if cameras_on else "disabled"))
		heist_event.emit("cameras_enabled" if cameras_on else "cameras_disabled", {"by": sender})
	elif target == "van" or target == "van_radio":
		if is_staging():
			if ride_enabled():
				_ride.depart()  # the van brakes; the heist starts on arrival (#400)
			else:
				start_heist()
		elif cash > 0 or is_assault() or job_done():
			heist_event.emit("van_left", {"by": sender})
			_escape()
	elif _item_for_target(target) != null:
		var item = _item_for_target(target)
		item.carried_by = sender
		if item in _bags:
			heist_event.emit("bag_grabbed", {"by": sender, "bag": str(item.name), "kind": item.kind, "value": item.value})
		elif item in _tools:
			heist_event.emit("tool_picked", {"by": sender, "tool": item.tool_id})
	elif target.begins_with("player:"):
		var id := target.substr(7).to_int()
		var i := cuffed_ids.find(id)
		if i >= 0:
			cuffed_ids.remove_at(i)
			print("[heist] %d freed by %d" % [id, sender])
			heist_event.emit("freed", {"id": id, "by": sender})


@rpc("any_peer", "call_local", "reliable")
func request_drop() -> void:
	if not multiplayer.is_server():
		return
	var sender := _sender()
	if _hostages.dragging(sender) != "":
		_hostages.stop_drag(sender)  # G puts a dragged hostage down
		return
	if _limp_bodies != null and _limp_bodies.carried_by(sender) != null:
		_limp_bodies.drop(sender)  # G puts a carried body down (#410)
		return
	var item = carried_item(sender)
	var p := get_player(sender)
	if item != null and p != null:
		_drop_item(item, p.global_position - p.global_basis.z * 0.8)
		_emit_tool_dropped(item, sender)
		if item in _bags:
			heist_event.emit("bag_dropped", {"by": sender, "kind": str(item.get("kind"))})  # the blooper reel counts them
	elif HandTruck.of_peer(level, sender) != null:
		HandTruck.of_peer(level, sender).let_go("dropped")  # G with empty hands (#259)
	elif GoldCart.helping(self, sender) != null:
		GoldCart.helping(self, sender).release_helper(sender)  # G: let go of the cart's other side (#339)
	elif BullionCart.helping(level, sender) != null:
		BullionCart.helping(level, sender).release_helper(sender)  # G: and the bullion cart's (#506)


## What `peer` can take from `target` with the T key: {prompt, time} or {}.
## Hold-to-take a teammate's loot: a hand-off or a theft (it's a separate key
## because E on a player is grab/tie). You must be free and empty-handed; they
## must be carrying and not guard-caught (being held is fine).
func get_take(target: String, peer: int) -> Dictionary:
	var limp := _limp_bodies.body_for_target(target) if _limp_bodies != null and is_active() else null
	if limp != null:
		return _limp_bodies.offer(peer, limp)  # a limp body: over the shoulder, not dragged (#410)
	if _hostages != null:
		var drag := _hostages.get_drag(target, peer)  # T on a tied civilian or player: drag them
		if not drag.is_empty():
			return drag
	if _informant != null and target.begins_with("item:"):
		var tag := _informant.get_offer(target, peer)  # the informant's tracker (#514): only they see it
		if not tag.is_empty():
			return tag
	if _slapstick != null and target.begins_with("item:"):
		return _slapstick.get_offer(target, peer)  # the saboteur's tricks (#341): nobody else sees one
	if not is_active() or not target.begins_with("player:"):
		return {}
	var from := target.substr(7).to_int()
	if from == peer or is_cuffed(peer) or _is_tied(peer) or _is_held(peer) or _hands_full(peer):
		return {}
	if is_cuffed(from) or _is_tied(from):
		return {}
	var item = carried_item(from)
	if item == null:
		return {}
	return {"prompt": tr("Take their %s") % item.describe(), "time": TAKE_TIME}


## Hold T on `target` (what player.gd sends): drag a tied civilian or player
## (#55), or take what a teammate holds.
@rpc("any_peer", "call_local", "reliable")
func request_take_target(target: String) -> void:
	if not multiplayer.is_server():
		return
	var sender := _sender()
	var limp := _limp_bodies.body_for_target(target) if _limp_bodies != null else null
	if limp != null:
		var pick := _limp_bodies.offer(sender, limp)
		var me := get_player(sender)
		if not pick.is_empty() and me != null and hold_ok(sender, target, float(pick.time), true) \
				and _flat_dist(me.global_position, limp.global_position) <= INTERACT_RANGE + 1.0:
			_limp_bodies.pick_up(sender, limp)  # (#410)
		return
	var drag := _hostages.get_drag(target, sender)
	if not drag.is_empty():
		if not hold_ok(sender, target, float(drag.get("time", 0.0)), true):
			return  # the T hold wasn't really held (K15)
		var p := get_player(sender)
		var at = _target_position(target)
		if p != null and at != null and _flat_dist(p.global_position, at) <= INTERACT_RANGE:
			_hostages.start_drag(sender, target)
		return
	if target.begins_with("item:") and _informant != null and _informant.use(target, sender):
		return  # the tracker (#514): re-checks the role, the hold and the range
	if target.begins_with("item:") and _slapstick != null:
		_slapstick.use(target, sender)  # re-checks the role, the hold and the range
		return
	if target.begins_with("player:"):
		var take := get_take(target, sender)
		if take.is_empty() or not hold_ok(sender, target, float(take.get("time", 0.0)), true):
			return  # nothing to take, or the T hold wasn't really held (K15)
		_take(sender, target.substr(7).to_int())


func _take(sender: int, from: int) -> void:
	var p := get_player(sender)
	var q := get_player(from)
	if p == null or q == null or get_take("player:%d" % from, sender).is_empty():
		return
	if _flat_dist(p.global_position, q.global_position) > INTERACT_RANGE:
		return
	var item = carried_item(from)
	item.carried_by = sender
	print("[heist] %d took %s from %d" % [sender, item.describe(), from])
	if item in _bags:
		heist_event.emit("bag_taken", {"by": sender, "from": from, "bag": str(item.name), "kind": item.kind, "value": item.value})
	elif item in _tools:
		heist_event.emit("tool_taken", {"by": sender, "from": from, "tool": item.tool_id})


## Throw whatever you're carrying where you're looking. The host aims with the
## thrower's synced head (yaw from the body, pitch from Head) and simulates the
## flight in carryable.gd. A thrown bag that lands in the green zone is *not*
## secured: only carrying it in does that.
@rpc("any_peer", "call_local", "reliable")
func request_throw() -> void:
	if not multiplayer.is_server() or not is_active():
		return
	var sender := _sender()
	if _limp_bodies != null and _limp_bodies.carried_by(sender) != null:
		if can_act(sender):
			_limp_bodies.throw(sender)  # a body, thrown like a sack (#410)
		return
	var bag = carried_item(sender)
	var p := get_player(sender)
	if bag == null or p == null or not can_act(sender):
		return
	if not throwable(bag):
		return  # nobody throws a drum of Blue Ember (#259) or the Founder's Statue: carry it
	var head := p.get_node_or_null("Head") as Node3D
	var aim: Node3D = head if head != null else p
	var forward := -aim.global_basis.z
	var start := aim.global_position + forward * 0.6
	if head == null:
		start += Vector3.UP * 1.5
	if _slapstick != null and _slapstick.burst_if_rigged(bag, sender, forward):
		return  # a rigged bag bursts into confetti instead (#341)
	bag.launch(start, forward * THROW_SPEED + Vector3.UP * THROW_LIFT, sender)
	if bag in _bags:
		heist_event.emit("bag_thrown", {"by": sender, "bag": str(bag.name), "kind": bag.kind, "value": bag.value})


# --- Host-only rule changes ------------------------------------------------------

## `by` = the player who was spotted (0 if nobody in particular). It only goes to
## heist_event for objective tracking; `reason` (shown to everyone) never names anyone.
func raise_alarm(reason: String, by := 0) -> void:
	if not multiplayer.is_server() or state != State.CASING:
		return
	state = State.ALARM
	time_left = alarm_police_time()
	alarm_reason = reason
	alarm_rang = true
	engine_left = CrewScale.engine_warmup(crew()) if floods_engine() else 0.0  # the driver floods the engine (shorter for a small crew, #377)
	print("[heist] ALARM: ", reason)
	heist_event.emit("alarm_raised", {"by": by})


## Host, training only (#152): call off an alarm the learner tripped too early,
## so the tutorial can carry on. Nobody stays caught; guards calm down.
func cancel_alarm() -> void:
	if not multiplayer.is_server() or state != State.ALARM:
		return
	state = State.CASING
	alarm_reason = ""
	engine_left = 0.0  # alarm_rang stays: an alarm called off was still an alarm
	time_left = police_time()
	cuffed_ids = PackedInt32Array()
	if _guard_catch:
		_guard_catch.reset()  # nobody stays nabbed either
	for g in _guards:
		g.suspicion = 0.0
		g.warning = 0.0
		g.alerted = false
	for c in _cameras:
		c.suspicion = 0.0
		c.warning = 0.0
	for c in get_civilians():
		if c.is_released() or c.is_out():
			continue  # gone home, or still out cold: a call-off brings nobody back (QA, #353)
		c.cstate = Civilian.CState.IDLE if not c.is_restrained() else c.cstate
		c.witness = 0.0


## The teller (teller.gd, #46): she opened the vault for `by`. Host only. This is
## not "cracking" it: no vault_cracked event, so vault_cracker doesn't count it.
func open_vault_by_teller(by: int) -> void:
	if not multiplayer.is_server() or not is_active() or vault_open:
		return
	vault_open = true
	print("[heist] the teller opened the vault")
	heist_event.emit("vault_opened_by_teller", {"by": by})


func get_teller() -> Node3D:
	return _teller


func vault_door_position() -> Vector3:
	return _vault_door.global_position if _vault_door else Vector3.INF


## Host: a thrown consumable went off at `pos` (tool_item.gd). EMP: cameras in
## range are jammed and laser grids go dark (LaserGrid asks emp_covers()).
## Smoke: a cloud that blocks sight lines (smoke_blocks()).
func spawn_effect(kind: String, pos: Vector3, by: int) -> void:
	if not multiplayer.is_server() or not is_active():
		return
	var radius := EMP_RADIUS if kind == "emp" else SMOKE_RADIUS
	_effect_id += 1
	effects.append({"id": _effect_id, "kind": kind, "pos": pos, "radius": radius,
		"left": EMP_TIME if kind == "emp" else SMOKE_TIME})
	effects = effects.duplicate(true)  # reassign so the synchronizer sees it
	print("[heist] %s at (%.1f, %.1f)" % [kind, pos.x, pos.z])
	heist_event.emit(kind + "_used", {"by": by})
	if kind == "emp":
		for c in _cameras:
			if Storey.near(c.global_position - Vector3(0, 3.0, 0), pos, radius + 1.0):  # cameras hang ~3 m up, on its floor
				c.jam(EMP_TIME)
				heist_event.emit("emp_hit_camera", {"by": by, "camera": str(c.name)})


## Is `point` inside an active EMP's radius?
func emp_covers(point: Vector3) -> bool:
	for e in effects:
		if e.kind == "emp" and Storey.near(point, e.pos, e.radius):
			return true
	return false


## Does a smoke cloud block the line from `a` to `b`? (Guards, cameras, civilians.)
func smoke_blocks(a: Vector3, b: Vector3) -> bool:
	for e in effects:
		if e.kind != "smoke":
			continue
		var ab := b - a
		var t := clampf((e.pos - a).dot(ab) / maxf(ab.length_squared(), 0.0001), 0.0, 1.0)
		if (a + ab * t).distance_to(e.pos + Vector3.UP * 1.0) <= e.radius:
			return true
	return false


func _step_effects(delta: float) -> void:
	if effects.is_empty():
		return
	var kept: Array = []
	for e in effects:
		e.left -= delta
		if e.left > 0.0:
			kept.append(e)
	effects = kept


## Every peer: one visual per active effect (a grey cloud, a brief blue dome).
func _draw_effects() -> void:
	var live := {}
	for e in effects:
		live[e.id] = e
		if not _effect_nodes.has(e.id):
			var mi := MeshInstance3D.new()
			var sm := SphereMesh.new()
			sm.radius = e.radius
			sm.height = e.radius * (2.0 if e.kind == "smoke" else 1.0)
			var mat := StandardMaterial3D.new()
			mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			mat.albedo_color = Color(0.7, 0.7, 0.72, 0.3) if e.kind == "smoke" else Color(0.3, 0.6, 1.0, 0.18)
			mat.cull_mode = BaseMaterial3D.CULL_DISABLED
			sm.material = mat
			mi.mesh = sm
			mi.position = e.pos + (Vector3.UP * 1.0 if e.kind == "smoke" else Vector3.ZERO)
			add_child(mi)
			_effect_nodes[e.id] = mi
	for id in _effect_nodes.keys():
		if not live.has(id):
			_effect_nodes[id].queue_free()
			_effect_nodes.erase(id)


## Host: a loud noise at `point`. Guards within `radius` go to check it out
## (only while the heist is quiet; during the alarm they're already chasing).
## Host: guards within `radius` of `point` come to look. `through_walls` false
## (footsteps): a wall between them muffles it.
func make_noise(point: Vector3, radius: float, through_walls := true) -> void:
	noise_made.emit(point, radius, through_walls)
	if state != State.CASING or (level != null and level.has_method("masks_noise") and level.masks_noise(point, radius)):
		return  # (the Grand Bank's floor polisher drowns out footsteps and picks)
	for g in _guards:
		if not Storey.hears(point, g.global_position, radius):
			continue  # muffled through floors
		if not through_walls and is_inside_tree():
			var q := PhysicsRayQueryParameters3D.create(point + Vector3(0, 1.0, 0), g.global_position + Vector3(0, 1.0, 0), DoorSwing.SIGHT_MASK)
			if not get_world_3d().direct_space_state.intersect_ray(q).is_empty():
				continue
		g.investigate(point)
	for c in get_civilians():  # nosy civilians come and look (Phase 6)
		if is_instance_valid(c):
			c.hear(point, radius, through_walls)


func cuff(id: int) -> void:
	if not multiplayer.is_server() or is_cuffed(id) or not is_active():
		return
	cuffed_ids.append(id)
	drop_item_of(id)
	print("[heist] %d was caught" % id)
	heist_event.emit("caught", {"id": id})


## Host: `id` drops whatever they carry (loot or tool), where they stand
## (e.g. on being tied up or caught). `at`: where they really are, if known
## (a remote player's own position, ahead of the host's delayed copy; #337).
func drop_item_of(id: int, at := Vector3.INF) -> void:
	if not multiplayer.is_server():
		return
	var item = carried_item(id)
	var p := get_player(id)
	if item != null and p != null:
		_drop_item(item, at if at != Vector3.INF else p.global_position)
		_emit_tool_dropped(item, id)


func _emit_tool_dropped(item, by: int) -> void:
	if item in _tools:
		heist_event.emit("tool_dropped", {"by": by, "tool": item.tool_id})


## Older name for drop_item_of(), kept for existing callers.
func drop_bag_of(id: int) -> void:
	drop_item_of(id)


## Host: STAGING -> CASING. Guards and cameras come alive, and roles get dealt
## (by whoever listens to heist_started).
## How many are in the crew right now (host): the bodies in the heist, tutorial
## bots included (the tutorial plays as its crew of four). Counted live, so a
## crew that loses players gets the small-crew break (CrewScale, #377).
func crew() -> int:
	return crew_size if crew_size > 0 else get_players().size()


func start_heist() -> void:
	if not multiplayer.is_server() or state != State.STAGING:
		return
	if level != null and not level.full:
		_swap_level(level_id, Build.FULL)  # started without the brake (--start-heist, dev runs): build it now (#555)
	state = State.CASING
	unmasked_ids = PackedInt32Array()
	if casing_enabled and level_id != "training":
		for p in get_players():
			unmasked_ids.append(p.name.to_int())
	if _skill:
		_skill.reset(drill_targets(), layout_seed)
	print("[heist] started")
	if _lemons:
		_lemons.choose()  # tonight's lemon, before anyone can pick a tool up (#336)
	heist_started.emit()
	for id: String in Network.dev_open:  # --dev-open (#830): opened from the start, for screenshots
		if level != null and level.obstacles.has(id) and level.obstacles[id].get("open") != null:
			level.obstacles[id].open = true


## Back to a fresh heist in STAGING: everything reset, guards and cameras idle.
func reset_state() -> void:
	state = State.STAGING
	time_left = police_time()
	assault_left = 0.0
	_hold_starts.clear()  # a hold from the last heist counts for nothing (K15)
	if _puzzles:
		_puzzles.reset()  # puzzle progress lasts until Play again (#628)
	_take_starts.clear()
	if _move_watch:
		_move_watch.reset()
	cameras_on = true
	vault_open = false
	office_door_open = false
	cash = 0
	cuffed_ids = PackedInt32Array()
	unmasked_ids = PackedInt32Array()
	taped_ids = PackedInt32Array()
	escaped_ids = PackedInt32Array()
	effects = []
	alarm_reason = ""
	result_text = ""
	engine_left = 0.0
	alarm_rang = false
	heist_seconds = 0.0
	_secured_count = 0
	if _job:
		_job.reset()  # first: a frisked card's home goes back under the floor (#227)
	if _limp_bodies:
		_limp_bodies.reset()  # first: the bodies give their characters back (#409)
	if _knock_downs:
		_knock_downs.reset()
	for it in _items:
		it.reset()
	for g in _guards:
		g.reset()
	for c in _cameras:
		c.reset()
	if _teller:
		_teller.reset()
	for c in get_civilians():
		c.reset()
	if level:
		for p in level.props:
			p.reset()  # knocked-over props stand back up (#229)
	if _hostages:
		_hostages.reset()
	if _takedowns:
		_takedowns.reset()
	if _guard_catch:
		_guard_catch.reset()
	if _punches:
		_punches.reset()
	if _slip_trip:
		_slip_trip.reset()
	if _lemons:
		_lemons.reset()
	if _shouts:
		_shouts.reset()
	if _slapstick:
		_slapstick.reset()
	if _informant:
		_informant.reset()
	if _sting:
		_sting.reset()
	if _bonk:
		_bonk.reset()
	if _weapons:
		_weapons.reset()
	if _holdup_lines:
		_holdup_lines.reset()
	if _negotiation:
		_negotiation.reset()
	if _surprises:
		_surprises.reset()
	if _nights:
		_nights.reset()
	if _footsteps:
		_footsteps.reset()
	if _skill:
		_skill.drills = {}
	if _drill_heat:
		_drill_heat.reset()
	if _safe_ear:
		_safe_ear.reset()
	if _police:
		_police.reset()
	if _levers:
		_levers.reset()
	if _ride:
		_ride.reset()  # no brake or arrival left over (#400)
	# Nobody stays tied or held into the next heist (Play again, job switch).
	var r := get_tree().get_first_node_in_group("restraints") if is_inside_tree() else null
	if r != null and multiplayer.is_server():
		r.clear_all()
	if level:
		for o in level.obstacles.values():
			if o.has_method("reset"):
				o.reset()
		if level.has_method("reset_target"):
			level.reset_target()  # a level's own machines (the Grand Bank's clock, lifts, man-trap)


## Host: reset everything and put every player back at the van, in STAGING.
func restart_heist(new_seed := -1) -> void:
	if not multiplayer.is_server():
		return
	restarting.emit()
	if new_seed >= 0 and new_seed != layout_seed:
		layout_seed = new_seed
		# A new layout for the next heist (#81); back on the ride, the van only (#555).
		var ride_on := _ride != null and _ride.enabled()
		_swap_level(level_id, Build.FULL if TargetLoad.wants_full_for(ride_on, Network.is_online(), true, false) else Build.RIDE)
	reset_state()
	_move_watch.grace_all()  # the respawn jump isn't a teleport (#255)
	_respawn_players.rpc()
	print("[heist] restarted")


## Every peer: put our own player back at their spawn point. `keep_aboard`: on
## the ride (#400) a job or tier switch leaves anyone in the cargo where they
## stand (the van just keeps driving); Play again always moves everyone.
@rpc("authority", "call_local", "reliable")
func _respawn_players(keep_aboard := false) -> void:
	var my_id := multiplayer.get_unique_id()
	var me = get_player(my_id)
	if me == null:
		return
	if keep_aboard and riding() and Ride.in_cargo(me.global_position):
		return
	var ids: Array[int] = []
	for p in get_players():
		ids.append(p.name.to_int())
	ids.sort()
	var index := ids.find(my_id)
	me.respawn(spawn_point(index), spawn_facing(index))


func _physics_process(delta: float) -> void:
	if not multiplayer.is_server() or not is_active():
		return
	_step_effects(delta)
	heist_seconds += delta
	engine_left = maxf(0.0, engine_left - delta)

	if state == State.ALARM:
		time_left = maxf(0.0, time_left - delta)
		if time_left <= 0.0:
			if assault_enabled():
				_start_assault()
			else:
				_end(State.FAILED, I18n.pack("The police arrived. The crew is busted."))
				return
	elif state == State.ASSAULT:
		assault_left = maxf(0.0, assault_left - delta)
		if assault_left <= 0.0:
			heist_event.emit("assault_sealed", {})
			_end(State.FAILED, I18n.pack("SWAT sealed the building. The crew is busted."))
			return

	for item in _items:
		if item.carried_by == 0:
			continue
		var p := get_player(item.carried_by)
		if p == null:
			_drop_item(item, item.global_position)  # carrier disconnected
		elif item in _bags and in_van_zone(p.global_position) and move_ok(item.carried_by):
			_secure(item)  # only loot is secured

	# Everyone who isn't the saboteur is tied up or caught at the same time.
	var saboteur := _saboteur()
	var crew_free := 0
	for p in get_free_players():
		if p.name.to_int() != saboteur:
			crew_free += 1
	var crew_here := 0
	for p in get_players():
		if p.name.to_int() != saboteur:
			crew_here += 1
	if not get_players().is_empty() and crew_here == 0:
		# Everyone but the saboteur left (#378): nobody beat anybody.
		_end(State.FAILED, I18n.pack("The crew walked out."), true)
	elif not get_players().is_empty() and crew_free == 0:
		var saboteur_free: bool = saboteur != -1 and get_free_players().any(func(p: Node3D) -> bool: return p.name.to_int() == saboteur)
		_caught_for += delta
		if crew_here > 1 or not saboteur_free or _caught_for >= CREW_CAUGHT_GRACE:
			_end(State.FAILED, I18n.pack("The whole crew got caught or tied up."))
	else:
		_caught_for = 0.0


## Host: the police timer ran out: they storm the building (#226).
func _start_assault() -> void:
	state = State.ASSAULT
	time_left = 0.0
	engine_left = 0.0  # it's had the whole police timer to start
	assault_left = Pacing.tier_value(level_pacing(), "assault", difficulty)
	print("[heist] ASSAULT: the police are storming the building (%d s)" % int(assault_left))
	heist_event.emit("assault_started", {})
	if _police:
		_police.begin()


func _escape() -> void:
	var escaped := PackedInt32Array()
	for p in get_free_players():
		if in_van_zone(p.global_position) and move_ok(p.name.to_int()):
			escaped.append(p.name.to_int())  # a teleporter misses the van (#255)
	escaped_ids = escaped
	# A lone informant ends like any lone escape (#519 review): its own line, or
	# its own state, would name them to the Lineup. decide_winner() tells the
	# sting's win (informant aboard and free) from nobody's.
	if escaped.is_empty():
		_end(State.FAILED, I18n.pack("The van left without anyone in it."))
	elif not haul_ok():
		# Out, but short (saboteur win plan): no job and under the score line.
		_end(State.ESCAPED, I18n.pack("Got away short! No job done, and $%s of the $%s score line. That's not a score.",
			[money(cash), money(score_line())]))
	elif is_assault():
		_end(State.ESCAPED, I18n.pack("Escaped during the assault! The crew got away with $%s.", [money(cash)]))
	elif cash > 0:
		_end(State.ESCAPED, I18n.pack("Clean getaway! The crew escaped with $%s.", [money(cash)]))
	else:
		_end(State.ESCAPED, I18n.pack("You got away... with nothing. $0 secured."))


## `no_winner`: nobody won (the crew walked out, #378).
func _end(new_state: int, text: String, no_winner := false) -> void:
	state = new_state
	# The difficulty is for players; the layout seed is for bug reports (the log).
	result_text = "%s\n%s" % [text, difficulty_packed()]
	# Untranslated, for bug reports (the F3 overlay shows the seed too).
	print("[heist] layout seed %d%s" % [layout_seed, " (mirrored)" if level != null and level.mirrored else ""])
	if _job and _job.result_line() != "":
		result_text += "\n" + _job.result_line()  # the job (#227)
	for b in _bags:
		if is_instance_valid(b) and b.has_method("result_line") and b.result_line() != "":
			result_text += "\n" + b.result_line()  # the Founder's Statue
	var ok := haul_ok()
	var sab := _saboteur()
	# "Aboard and free": got away, and not held down in the van either (#516).
	var aboard: bool = sab != -1 and sab in escaped_ids and _informant_free(sab)
	var winner := "none" if no_winner else decide_winner({"state": new_state, "saboteur": sab, "escaped_ids": escaped_ids,
		"haul_ok": ok, "sting_in_place": _sting != null and _sting.in_place(), "informant_aboard": aboard})
	# The Informant's ending (#517): it names a winner, so it travels with the
	# reveal (Roles), never in the synced result_text the Lineup voters can read.
	var practice: bool = Network.dev_tutorial or (level != null and level.level_id() == "training")
	var ending := "" if no_winner or practice else Sting.result_line(winner, new_state == State.FAILED, sab,
		_sting != null and _sting.in_place(), aboard, sab in escaped_ids)
	print("[heist] END (%s, winner %s, haul %s): %s" % [State.keys()[new_state], winner, "ok" if ok else "short", I18n.show(text)])  # unpacked (a packed line printed raw)
	heist_ended.emit({"state": new_state, "result_text": text, "escaped_ids": escaped_ids, "winner": winner, "haul_ok": ok,
		"ending": ending})


## The saboteur's peer id (host only, from Roles), or -1 if there is none or
## they left the game: a saboteur who left counts as no saboteur.
func _saboteur() -> int:
	var roles := get_tree().get_first_node_in_group("roles")
	if roles == null:
		return -1
	var id: int = roles.saboteur_id()
	return id if id != -1 and get_player(id) != null else -1


func _is_tied(id: int) -> bool:
	var r := get_tree().get_first_node_in_group("restraints")
	return r != null and r.is_tied(id)


## The informant can ride into the sting only on their own feet (#516, #519
## review): not held by the crew, not in a guard's grip, not punched out (a
## limp body carried aboard is the crew's catch, not the informant's ride).
func _informant_free(id: int) -> bool:
	if _punches != null and _punches.is_knocked_out(id):
		return false
	return not _is_held(id) and not is_nabbed(id)


func _is_held(id: int) -> bool:
	var r := get_tree().get_first_node_in_group("restraints")
	return r != null and r.is_held(id)


func _drop_item(item, pos: Vector3) -> void:
	item.carried_by = 0
	item.flying = false
	if item.has_method("carried_on_back") and not item.carried_on_back():
		return  # the rolling gold cart (#415): let go, it rolls on where it is
	item.global_position = _floor_below(pos) + Vector3(0, 0.25, 0)  # on the floor under them (storeys)


## The floor under `pos` (a drop at an atrium edge falls to the floor below;
## mid-jump or a disconnect at carry height lands where they stood). Host.
func _floor_below(pos: Vector3) -> Vector3:
	if is_inside_tree():
		var q := PhysicsRayQueryParameters3D.create(pos + Vector3(0, 0.5, 0), pos - Vector3(0, 40.0, 0), 1)
		var hit := get_world_3d().direct_space_state.intersect_ray(q)
		if not hit.is_empty():
			return hit.position
	return Vector3(pos.x, pos.y, pos.z)


func _secure(bag) -> void:
	var carrier: int = bag.carried_by
	bag.carried_by = 0
	bag.secured = true
	cash += bag.value
	# Stack secured loot on the van roof where everyone can see it (roof top 3.05 m).
	var i := _secured_count
	bag.global_position = Vector3(-0.7 + (i % 3) * 0.7, 3.3 + (i / 9) * 0.45, 8.6 + ((i / 3) % 3) * 1.2)
	_secured_count += 1
	print("[heist] secured $%d (total $%d)" % [bag.value, cash])
	var most := 0
	for b in _bags:
		if not b.get("bonus"):  # the Founder's Statue isn't "the biggest bag"
			most = maxi(most, b.value)
	heist_event.emit("bag_secured", {"by": carrier, "bag": str(bag.name), "kind": bag.kind,
		"value": bag.value, "max_value": most})
	if bag.get("job") == true and _job:
		_job.mark_done(carrier)  # the job's item (#227)


## Host: secure `bag` somewhere other than the van (the Grand Bank's news
## chopper, vault routes #502): as the van would, carried by `by`, plus a
## style bonus of `bonus` times its value.
func secure_elsewhere(bag, by: int, bonus: float) -> void:
	bag.carried_by = by
	_secure(bag)
	var extra := roundi(float(bag.value) * bonus)
	cash += extra
	heist_event.emit("bag_secured_elsewhere", {"by": by, "bag": str(bag.name), "bonus": extra})


func _sender() -> int:
	if Network.bot_sender != 0:
		return Network.bot_sender  # a tutorial bot acting (#152)
	var id := multiplayer.get_remote_sender_id()
	return id if id != 0 else multiplayer.get_unique_id()


## The carryable an interaction target names: "item:<name>", or the older
## alias "bag:<name>". Null for any other target.
func _item_for_target(target: String):
	var n := ""
	if target.begins_with("item:"):
		n = target.substr(5)
	elif target.begins_with("bag:"):
		n = target.substr(4)
	else:
		return null
	for it in _items:
		if it.name == n:
			return it
	return null


func _target_position(target: String):
	if target in ["vault", "office_door", "panel"]:
		var o: Node3D = level.obstacles.get(target)
		return o.global_position if o else null
	if target == "van":
		return _van_door.global_position
	if target == "van_radio":
		return _van_radio.global_position
	if target == "job_board":
		return _job_board.global_position
	if target == "tier_sign":
		return _tier_sign.global_position
	var item = _item_for_target(target)
	if item != null:
		return item.global_position
	if target.begins_with("player:"):
		var p := get_player(target.substr(7).to_int())
		return p.global_position if p != null else null
	if target.begins_with("guard:"):
		for g in _guards:
			if is_instance_valid(g) and g.name == target.substr(6):
				return g.global_position
	if target.begins_with("civ:"):
		for c in get_civilians():
			if is_instance_valid(c) and c.name == target.substr(4):
				return c.global_position
	return null


## Flat distance, or INF across floors (storeys: no reaching through a floor).
static func _flat_dist(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x, a.z).distance_to(Vector2(b.x, b.z)) if Storey.same(a, b) else INF


# --- Visuals (every peer) ----------------------------------------------------------

func _process(delta: float) -> void:
	_time += delta
	_draw_effects()
	if multiplayer.is_server():
		van_paint = Profile.data.get("equipped", {}).get("van", "van_white")
	if _painted != van_paint + level_id and level != null:
		_painted = van_paint + level_id
		level.paint_van(Unlocks.get_def(van_paint).get("look", {}).get("color", Color(0.85, 0.85, 0.88)))
	if not multiplayer.is_server() and (level_id != level.level_id() or difficulty != level.built_difficulty \
			or layout_seed != level.built_seed or (_nights != null and _nights.stale())):
		_swap_level(level_id)  # the host switched targets or tiers (or we joined after it did)
	elif level.full != TargetLoad.wants_full(self):
		_swap_level(level_id)  # the brake's black builds the target; back on the ride, the van only (#555)
	# Ack every rebuild: a new layout (Play again) or tier rebuilds the same
	# target, and the host hides the new level's synchronizers until we ack it.
	var built := stage_key(build_key(level.level_id(), level.built_seed, level.built_difficulty), level.full)
	if not multiplayer.is_server() and _online() and _acked_level != built and (_nights == null or _nights.synced()):
		_acked_level = built
		_level_built.rpc_id(1, level.level_id(), level.built_seed, level.built_difficulty, level.full)
		# Our copy of the level hid its synchronizers too (built offline, or by
		# _load_level). On a client that also blocks RPCs to the host on those
		# nodes ("a peer that cannot see this node"): no client could use the
		# tapes, the pay phone or any scripted obstacle (found by #279's client run).
		for sync in _level_syncs():
			sync.set_visibility_for(1, true)
	# Doors swing open on their hinges (#229); open = walk-through, as before.
	if _vault_door:
		DoorSwing.step(_vault_door, vault_open, delta)
		_vault_door.collision_layer = DoorSwing.layer_for(vault_open)
	if _office_door:
		DoorSwing.step(_office_door, office_door_open, delta)
		_office_door.collision_layer = DoorSwing.layer_for(office_door_open)
	# The alarm lights (beacons) are driven by Lighting (#149).


# --- Level ---------------------------------------------------------------------------

## The current target's job brief (for the staging banner).
func brief() -> Array[String]:
	var lines: Array[String] = level.brief().duplicate()
	lines.append_array(level.ways_in())  # big maps (#259)
	if score_line() > 0 and level.jobs().is_empty():
		lines.push_front(I18n.pack("SCORE LINE: $%s secured. Less is a loss.", [money(score_line())]))  # no job here (High Street)
	elif score_line() > 0:
		lines.push_front(I18n.pack("SCORE LINE: the job, or $%s secured. Less is a loss.", [money(score_line())]))
	elif _score_line_on_arrival():
		lines.push_front(I18n.pack("SCORE LINE: the job, or a share of the loot, sized up when you get there."))
	if _job != null and _job.brief_line() != "":
		lines.push_front(_job.brief_line())  # the job (#227) comes first, then the score line
	if _planning != null:
		lines.append_array(_planning.brief_lines())  # hired help (#206)
	return lines


## The seed for the next heist (#81): --seed=N if given, 0 for scripted dev
## runs (their coordinates assume the original layout), otherwise random.
static func pick_seed() -> int:
	if Network.dev_seed >= 0:
		return Network.dev_seed
	if Network.dev_heist_run or Network.dev_tools_run or Network.dev_stealth_run or Network.dev_restraint_run or Network.dev_tutorial \
			or Network.dev_assault_run or Network.dev_job_run or Network.dev_grand_run > 0:
		return 0
	return randi_range(1, 99999)


## Host, at session start: build the layout for `s`.
func set_seed(s: int) -> void:
	if not multiplayer.is_server() or not is_staging():
		return
	if s == layout_seed and (_nights == null or not _nights.replan_needed()):
		return  # (a night forced by --night, read after the first build, still needs a rebuild)
	layout_seed = s
	_swap_level(level_id)


## "Layout 4821 (mirrored)" for the results screen.
func layout_text() -> String:
	return I18n.show(_layout_pack())


## The results' second line, packed for I18n.show() (synced from the host): the
## difficulty only. The layout seed is developer text; it goes to the log.
func difficulty_packed() -> String:
	return I18n.pack("Difficulty: %s", [Difficulty.get_tier(difficulty).name])


func _layout_pack() -> String:
	var mirrored: bool = level != null and level.mirrored
	return I18n.pack("Layout %s (mirrored)", [str(layout_seed)]) if mirrored else I18n.pack("Layout %s", [str(layout_seed)])


## Seconds until the police arrive once the alarm trips, for this tier.
func police_time() -> float:
	return Pacing.tier_value(level_pacing(), "police", difficulty)


## The level's pacing overrides (Level.pacing(): the Grand Bank's), {} for none.
func level_pacing() -> Dictionary:
	return level.pacing() if level != null and is_instance_valid(level) else {}


## Host, during staging: pick the difficulty tier. The level is rebuilt (Hard
## adds a guard) and the crew goes back to the van.
func set_difficulty(id: String) -> void:
	if not multiplayer.is_server() or not is_staging() or not Difficulty.TABLE.has(id) or _ride_braking():
		return
	difficulty = id
	_swap_level(level_id)
	reset_state()
	_move_watch.grace_all()  # the respawn jump isn't a teleport (#255)
	_respawn_players.rpc(true)
	print("[heist] difficulty: %s" % Difficulty.get_tier(id).name)


## Host -> host: the job picked in the JobPicker. Only the host (the server's own
## peer) may, only at staging, only a target this build offers; the loaded one
## again changes nothing (no rebuild). set_level does the rest, synced as before.
@rpc("any_peer", "call_local", "reliable")
func request_job(id: String) -> void:
	if not multiplayer.is_server():
		return
	if not job_pick_ok(_sender(), multiplayer.get_unique_id(), is_staging() and not _ride_braking(), id, level_id):
		return
	set_level(id)


## The van is braking for the job (#400): the pick and the tier are settled.
func _ride_braking() -> bool:
	return _ride != null and _ride.braking()


## Pure: may `sender` switch the job to `id`? The host, at staging, to another
## target on the board (Levels.available()), from one on it (never out of the
## tutorial's warehouse).
static func job_pick_ok(sender: int, host: int, staging: bool, id: String, current: String) -> bool:
	return sender == host and staging and id != current and id in Levels.available() \
		and current in Levels.available()


## Host, during staging: switch to target `id` (job board, --level). Clients
## follow the synced level_id. Everything resets and the crew goes back to the van.
func set_level(id: String) -> void:
	if not multiplayer.is_server() or not is_staging() or not Levels.has(id):
		return
	_swap_level(id)
	reset_state()
	_move_watch.grace_all()  # the respawn jump isn't a teleport (#255)
	_respawn_players.rpc(true)  # on the ride, nobody moves: the van drives on (#400)
	print("[heist] next job: %s" % level.display_name())


## How _load_level builds (#555): as TargetLoad says for now, the target in
## full, or the ride's van-only level.
enum Build { AUTO, FULL, RIDE }


func _swap_level(id: String, how := Build.AUTO) -> void:
	if level != null:
		remove_child(level)  # now, so the new level can take the same node names
		level.queue_free()
	_load_level(id, how)


## Client -> host: "I've built level `id`". Until then the host keeps the level's
## synchronizers hidden from that peer, so it never gets updates for nodes it
## doesn't have yet (joining, or right after a job-board switch).
@rpc("any_peer", "call_remote", "reliable")
func _level_built(id: String, built_seed := 0, tier := "", full := true) -> void:
	if not multiplayer.is_server():
		return
	var peer := multiplayer.get_remote_sender_id()
	# Kept even if we haven't caught up: at the brake a client can finish the
	# target before the host does (#555); _load_level shows it then.
	_built_peers[peer] = stage_key(build_key(id, built_seed, tier), full)
	if _built_peers[peer] == _current_build():
		_show_level_to(peer)  # else stale (an older layout or tier): they'll ack again once they've caught up


## Host: `peer` has built what we have; its synchronizers and replays start.
func _show_level_to(peer: int) -> void:
	if _limp_bodies:
		_limp_bodies.replay_to(peer)  # bodies lying about (#409): built there before their syncs show
	for sync in _level_syncs():
		sync.set_visibility_for(peer, true)
	if _police:
		_police.replay_to(peer)  # an assault already under way (#226)


## The full target's build key for what's loaded (the ride's level too).
func _full_build() -> String:
	return build_key(level_id, layout_seed, difficulty)


## Host: what's built here now (a client's ack must match it).
func _current_build() -> String:
	return stage_key(build_key(level_id, layout_seed, difficulty), level == null or not is_instance_valid(level) or level.full)


## A build key for the ride's van-only level, or the full target's. Pure.
static func stage_key(key: String, full: bool) -> String:
	return key if full else key + "/ride"


## What a client has built, for its ack: target, layout and tier. Pure.
static func build_key(id: String, built_seed: int, tier: String) -> String:
	return "%s/%d/%s" % [id, built_seed, tier]


func _level_syncs() -> Array[MultiplayerSynchronizer]:
	var out: Array[MultiplayerSynchronizer] = []
	var stack: Array[Node] = [level]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is MultiplayerSynchronizer:
			out.append(n)
		stack.append_array(n.get_children())
	return out


func _online() -> bool:
	var peer := multiplayer.multiplayer_peer
	return peer != null and not (peer is OfflineMultiplayerPeer) 		and peer.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED


## Builds `id` (see Levels) as the Level child and points the rules at it.
func _load_level(id: String, how := Build.AUTO) -> void:
	level_id = id if Levels.has(id) else Levels.DEFAULT
	level = Levels.create(level_id)
	level.name = level_id
	level.heist = self
	_painted = ""  # the new level's van wants the paint too (the same target rebuilt: the brake, #555)
	add_child(level)
	if _nights:
		_nights.plan(level_id, layout_seed)  # before the build: the bank builds tonight's night in
	if how == Build.FULL or (how == Build.AUTO and TargetLoad.wants_full(self)):
		level.build()
		if Network.is_online():
			print("[ride] built %s in %d ms" % [level_id, roundi(level.build_ms)])
	else:
		level.build_ride()  # riding: the brake builds the target (#555)
	if _move_watch:
		_move_watch.grace_all()  # a new level: everyone moves (#255)
	if _job:
		_job.setup(level, layout_seed)  # the job (#227), same on every peer
	for sync in _level_syncs():
		sync.public_visibility = false  # per peer, once they've built it (_level_built)
	_guards = level.guards
	_cameras = level.cameras
	_bags = level.bags
	# Tools found on site (vault routes: GBSiteTool) count as tools, after the van's own.
	_tools = _tools.filter(func(t) -> bool: return is_instance_valid(t) and not t.has_meta("site_tool"))
	_tools.append_array(level.site_tools)
	_items = _bags + _tools + level.prop_items  # prop_items: knocked-over props to throw (#335)
	ManualItem.place(self)  # vault routes (#469): Heisting for Dummies on the rack, on a level with routes
	MapItem.place(self)  # the bank's map beside it, on a level with a room plan (#575)
	_vault_door = level.obstacles.get("vault")
	_office_door = level.obstacles.get("office_door")
	_panel = level.obstacles.get("panel")
	_van_door = level.van_door
	_teller = level.keyholder
	if level.full:
		_score_lines[_current_build()] = score_line()  # for the ride's brief next time (#555)
	var brief_lines := PackedStringArray([tr("THE JOB")])
	for b in brief():
		brief_lines.append(I18n.show(b))
	_brief_board.text = "\n".join(brief_lines)
	fit_brief_board(_brief_board, BRIEF_BOARD_SIZE)
	_job_label.text = tr("JOB: %s") % tr(level.display_name())
	_tier_label.text = tr("TIER: %s\n(host: hold E)") % tr(Difficulty.get_tier(difficulty).name)
	if level_id in Levels.available():
		_job_label.text += "\n" + tr("(the host picks the job here)")
	fit_brief_board(_job_label, JOB_LABEL_SIZE)  # a long name (the Head Office) wraps and shrinks
	if multiplayer.is_server() and _online():
		_reshow_acked()


## Host, after a build (#555): a client whose latest ack is what we've just
## built (the full target acked before we built it, or a job board flipped back
## and forth faster than it could follow) sees it now.
func _reshow_acked() -> void:
	for peer: int in _built_peers.keys():
		if _built_peers[peer] != _current_build():
			continue
		_show_level_to(peer)  # its latest ack: it has exactly this build


## What every target shares in the van: the tool rack with the van tools, the
## boards on its bulkhead, the crew radio. (The ground, van and green zone are in Level,
## because the navmesh needs them.)
func _build_shared() -> void:
	# Hostages (#55): grab/tie/drag civilians and the hostage-area bonus.
	_hostages = Hostages.new()
	_hostages.name = "Hostages"
	_hostages.heist = self
	add_child(_hostages)
	# Takedowns (#184): F on guards and civilians.
	_takedowns = Takedowns.new()
	_takedowns.name = "Takedowns"
	_takedowns.heist = self
	add_child(_takedowns)
	# Guards grab, then cuff: wriggle free or get rescued.
	_guard_catch = GuardCatch.new()
	_guard_catch.name = "GuardCatch"
	_guard_catch.heist = self
	add_child(_guard_catch)
	# Punches (#332): LMB with empty hands; the loud way to knock someone out.
	_punches = Punches.new()
	_punches.name = "Punches"
	_punches.heist = self
	add_child(_punches)
	_limp_bodies = LimpBodies.new()  # anyone out cold goes limp (#409)
	_limp_bodies.name = "LimpBodies"
	_limp_bodies.heist = self
	add_child(_limp_bodies)
	var shoves := Shoves.new()  # walking into loose things shoves them (#414)
	shoves.name = "Shoves"
	shoves.heist = self
	add_child(shoves)
	_knock_downs = KnockDownWatch.new()  # knock-downs (#416)
	_knock_downs.name = "KnockDownWatch"
	_knock_downs.heist = self
	add_child(_knock_downs)
	_slip_trip = SlipTrip.new()  # spills and fallen props trip sprinters (#337)
	_slip_trip.name = "SlipTrip"
	_slip_trip.heist = self
	add_child(_slip_trip)
	_lemons = LemonTools.new()  # a lemon tool each run (#336)
	_lemons.name = "LemonTools"
	_lemons.heist = self
	add_child(_lemons)
	_shouts = ShoutNoise.new()  # shouting draws guards (#340)
	_shouts.name = "ShoutNoise"
	_shouts.heist = self
	add_child(_shouts)
	_slapstick = SlapstickSabotage.new()  # swap in a lemon, rig a bag (#341)
	_slapstick.name = "SlapstickSabotage"
	_slapstick.heist = self
	add_child(_slapstick)
	_puzzles = PuzzleHost.new()  # tool puzzles (#628)
	_puzzles.name = "PuzzleHost"
	_puzzles.heist = self
	add_child(_puzzles)
	_bonk = Bonk.new()  # bonk and tumble (#335)
	_bonk.name = "Bonk"
	_bonk.heist = self
	add_child(_bonk)
	# Weapons (weapons spec): the pistol and the taser, also on F.
	_weapons = Weapons.new()
	_weapons.name = "Weapons"
	_weapons.heist = self
	add_child(_weapons)
	# Hold-up lines (#267): what the crew shouts while aiming the pistol.
	_holdup_lines = HoldupLines.new()
	_holdup_lines.name = "HoldupLines"
	_holdup_lines.heist = self
	add_child(_holdup_lines)
	# Hostage negotiation (#204): releases and the negotiator's demands.
	_negotiation = Negotiation.new()
	_negotiation.name = "Negotiation"
	_negotiation.heist = self
	add_child(_negotiation)
	# The planning board (#206): hired help, on the van's east side.
	_planning = Planning.new()
	_planning.name = "Planning"
	_planning.heist = self
	add_child(_planning)
	RouteBoard.attach(self)  # vault routes (#466): the van's three routes into the vault (Grand Bank)
	# Drill jams and lockpick pins (#228).
	_skill = SkillChecks.new()
	_skill.name = "SkillChecks"
	_skill.heist = self
	add_child(_skill)
	# Tools with personality: the drill's heat meter, and safes cracked by ear.
	_drill_heat = DrillHeat.new()
	_drill_heat.name = "DrillHeat"
	_drill_heat.heist = self
	add_child(_drill_heat)
	_safe_ear = SafeEar.new()
	_safe_ear.name = "SafeEar"
	_safe_ear.heist = self
	add_child(_safe_ear)
	# Reading the crowd while casing (Phase 6): civilians' temperaments.
	var crowd := CrowdRead.new()
	crowd.name = "CrowdRead"
	crowd.heist = self
	add_child(crowd)
	# NPC conversations, overheard intel and chatting NPCs up (NpcTalk).
	var talk := NpcTalk.new()
	talk.name = "NpcTalk"
	talk.heist = self
	add_child(talk)
	# Talking to NPCs in free text or by voice (#383): the network contract.
	var talk_net := TalkNet.new()
	talk_net.name = "TalkNet"
	talk_net.heist = self
	add_child(talk_net)
	var talk_log := TalkLog.new()  # "[talk] recv" on every peer
	talk_log.name = "TalkLog"
	talk_log.net = talk_net
	add_child(talk_log)
	var talk_director := TalkDirector.new()  # the host decides who answers and what they do
	talk_director.name = "TalkDirector"
	talk_director.heist = self
	add_child(talk_director)
	var orders := SpokenOrders.new()  # said at gunpoint, it's an order (#383)
	orders.name = "SpokenOrders"
	orders.heist = self
	orders.holdup = _holdup_lines
	orders.director = talk_director
	add_child(orders)
	talk_net.interceptor = orders.intercept
	talk_director.orders = orders
	# Footstep noise (audit P1): walking and sprinting are heard; crouching isn't.
	_footsteps = Footsteps.new()
	_footsteps.name = "Footsteps"
	_footsteps.heist = self
	add_child(_footsteps)
	# Talking to NPCs, every peer (#383): their voices, the text box and push-to-talk.
	NpcVoice.attach(self)
	# Mid-heist surprises (#207).
	# The job (#227): picked when each level is built.
	_job = Job.new()
	_job.name = "Job"
	_job.heist = self
	add_child(_job)
	# The police assault's officers (#226).
	_police = Police.new()
	_police.name = "Police"
	_police.heist = self
	add_child(_police)
	# The saboteur's levers once the alarm rings: stall the van, call in a tip.
	_levers = SaboteurLevers.new()
	_levers.name = "SaboteurLevers"
	_levers.heist = self
	add_child(_levers)
	_informant = Informant.new()  # the saboteur's evidence missions (#514)
	_informant.name = "Informant"
	_informant.heist = self
	add_child(_informant)
	_sting = Sting.new()
	_sting.name = "Sting"
	_sting.heist = self
	add_child(_sting)
	# Bank nights: one event on the bank's map per heist, from the layout seed.
	_nights = BankNights.new()
	_nights.name = "BankNights"
	_nights.heist = self
	add_child(_nights)
	_surprises = Surprises.new()
	_surprises.name = "Surprises"
	_surprises.heist = self
	add_child(_surprises)
	# Visual effects for heist events (#119).
	var vfx := Vfx.new()
	vfx.name = "Vfx"
	vfx.heist = self
	add_child(vfx)
	# The ride (#400): STAGING in the moving van's cargo, the road set round it.
	_ride = Ride.new()
	_ride.name = "Ride"
	_ride.heist = self
	add_child(_ride)

	# The dispatch board (#395): the van's bulkhead, facing the open back. The job
	# board and the tier sign across the top, under DISPATCH; the brief below.
	var face := DispatchVan.REAR_Z + DispatchVan.BULKHEAD_Z - 0.02
	_brief_board = Label3D.new()
	_brief_board.name = "BriefBoard"
	_brief_board.font_size = 36
	_brief_board.outline_size = 8
	_brief_board.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_brief_board.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	_brief_board.position = Vector3(0, 1.7, face)
	_brief_board.rotation.y = PI  # readable from the back of the van
	_brief_board.double_sided = false  # backed by the bulkhead: never mirrored
	add_child(_brief_board)

	# The job board, top left of the bulkhead: the host picks the target.
	_job_board = _board_area("JobBoard", "job_board", Vector3(-0.6, 1.78, face), Vector3(2.0, 0.5, 0.1))
	_job_label = Label3D.new()
	_job_label.name = "JobLabel"
	_job_label.font_size = 36
	_job_label.outline_size = 8
	_job_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_job_label.modulate = Color(1, 0.85, 0.3)
	_job_label.position = _job_board.position + Vector3(0, 0.14, -0.01)  # its area is lower: within a floor of the street
	_job_label.rotation.y = PI
	add_child(_job_label)

	# The tier sign, top right: the host picks the difficulty (#85).
	_tier_sign = _board_area("TierSign", "tier_sign", Vector3(1.1, 1.78, face), Vector3(1.2, 0.5, 0.1))
	_tier_label = Label3D.new()
	_tier_label.name = "TierLabel"
	_tier_label.font_size = 28
	_tier_label.outline_size = 8
	_tier_label.pixel_size = 0.0032
	_tier_label.modulate = Color(0.6, 0.9, 1.0)
	_tier_label.position = _tier_sign.position + Vector3(0, 0.14, -0.01)
	_tier_label.rotation.y = PI
	add_child(_tier_label)

	# The crew radio on the east wall ("HOLD TO DISPATCH"): the van's target from inside.
	_van_radio = _board_area("VanRadio", "van_radio", VAN_RADIO, Vector3(0.3, 0.6, 0.95))

	# The tool rack: a cabinet along the cargo's left wall (rack_rect), the near
	# row on it, the far row on a shelf above under the pegboard's top slots.
	var foot := rack_rect()
	var rack := StaticBody3D.new()
	rack.name = "ToolRack"
	rack.position = Vector3(foot.get_center().x, RACK_TOP / 2.0, foot.get_center().y)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = DispatchVan.IRON
	_rack_box(rack, Vector3.ZERO, Vector3(foot.size.x, RACK_TOP, foot.size.y), mat)
	for row in range(1, rack_rows()):
		# A shelf: thin, against the wall, out of reach over the cabinet (visual).
		var top := RACK_TOP + RACK_TIER * row
		var depth := RACK_X - RACK_ROW_GAP * row + 0.12 - VAN_LEFT_X
		var shelf := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(depth, 0.04, foot.size.y)
		bm.material = mat
		shelf.mesh = bm
		shelf.position = Vector3(VAN_LEFT_X + depth / 2.0 - rack.position.x, top - 0.02 - rack.position.y, 0)
		rack.add_child(shelf)
	add_child(rack)
	for i in VAN_TOOLS.size():
		var t = ToolScript.new()
		t.name = "Tool_" + VAN_TOOLS[i]
		t.heist = self
		t.tool_id = VAN_TOOLS[i]
		t.position = rack_slot(i)
		add_child(t)
		_tools.append(t)


## An interaction target on a board: an Area3D on the interactables layer.
func _board_area(node_name: String, id: String, at: Vector3, size: Vector3) -> Area3D:
	var area := Area3D.new()
	area.name = node_name
	area.position = at
	area.collision_layer = 4
	area.collision_mask = 0
	area.set_meta("interact_id", id)
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	area.add_child(shape)
	add_child(area)
	return area


## The brief board's text area on the bulkhead (m): under the job board, down
## to knee height.
const BRIEF_BOARD_SIZE := Vector2(3.3, 1.15)
## The job board's text area, left of the tier sign (m).
const JOB_LABEL_SIZE := Vector2(2.1, 0.36)
## The brief board's largest and smallest text (m a pixel).
const BRIEF_PX := 0.0026
const BRIEF_PX_MIN := 0.0014


## Sizes `label`'s text to fill `size` (m): as large as reads well (BRIEF_PX),
## smaller for a long brief so every line stays on the board. Lines wrap at the
## board's width; a character is taken as half the font size wide.
static func fit_brief_board(label: Label3D, size: Vector2) -> void:
	var px := BRIEF_PX
	while px > BRIEF_PX_MIN and brief_board_height(label.text, label.font_size, px, size.x) > size.y:
		px -= 0.0001
	label.pixel_size = px
	label.width = size.x / px


## The height (m) `text` takes at `px` metres a pixel on a board `width` m wide.
static func brief_board_height(text: String, font_size: int, px: float, width: float) -> float:
	var per_line := maxi(1, floori(width / px / (font_size * 0.5)))
	var lines := 0
	for line in text.split("\n"):
		lines += maxi(1, ceili(line.length() / float(per_line)))
	return lines * font_size * 1.45 * px  # a line with its spacing and outline


## One solid box of the tool rack (the cabinet), with its mesh.
func _rack_box(rack: StaticBody3D, at: Vector3, size: Vector3, mat: Material) -> void:
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	shape.position = at
	rack.add_child(shape)
	var mesh := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	bm.material = mat
	mesh.mesh = bm
	mesh.position = at
	rack.add_child(mesh)
