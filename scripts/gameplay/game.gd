extends Node3D
## Root game scene: session flow, player spawning, mouse capture, and feeding
## the UI scenes. Heist rules live in the level's heist.gd ($Level).
##
## The host spawns one Player per connected peer through the MultiplayerSpawner
## (which replicates them to every client). Each player looks through their own
## first-person camera; the scene's Camera3D is only the overview shot behind
## the main menu.
##
## Mouse: captured while playing. Esc frees it and opens the pause menu.
## The results screen also frees it.

const PLAYER_SCENE := preload("res://scenes/player.tscn")
const HeistScript := preload("res://scripts/gameplay/heist.gd")
const NetUtil := preload("res://scripts/net_util.gd")

@onready var _players: Node3D = $Players
@onready var _spawner: MultiplayerSpawner = $PlayerSpawner
@onready var _overview_camera: Camera3D = $Camera3D
@onready var _heist = $Level
@onready var _menu: Control = $UI/MainMenu
@onready var _hud: Hud = $UI/Hud
@onready var _pause: PauseMenu = $UI/PauseMenu
@onready var _results: ResultsScreen = $UI/ResultsScreen
@onready var _role_card: RoleCard = $UI/RoleCard
@onready var _session: Session = $Session
@onready var _spectator_cam: SpectatorCamera = $SpectatorCamera

var _last_state := -1
## K3 (#73): the key hints on the status line show in staging and for this long
## after the heist starts, then the line shortens to who's hosting and the crew.
const CONTROL_HINTS_MS := 20000
var _hints_until_ms := 0
## The brief panel showed last frame (HeistScript.reads_brief's hysteresis).
var _at_van := false
var _brief_facing := false  # the ride: last frame's facing test (hysteresis)
## The roles dealt so far (a role arriving during the arrival's shot waits; a
## newer one, or the end of the heist, drops it).
var _role_seq := 0
var _secret_args := []  # [role, objective, tasks, colour]: the corner, redrawn as the informant progresses
## #278: the stats block's text when this heist started (hidden until it
## changes), the language it was in, and whether it has shown (then it stays).
var _stats_start := ""
var _stats_locale := ""
var _stats_revealed := false
## The mode badge's mode last frame; the mode being explained and since when
## (HudMode.explain_shown); the modes explained this heist (each once).
var _mode_id := ""
var _explain_mode := ""
var _explain_since_ms := 0
var _explained := {}
var _log_timer := 0.0
## The job board's target list (host, staging): built in code, under the pause menu.
var _picker: JobPicker


func _ready() -> void:
	_heist.players_root = _players
	# Every peer builds players from the same {id, pos} data, so the spawn point
	# applies everywhere before the owning peer's synchronizer takes over (#30).
	_spawner.spawn_function = build_player
	_pause.resume_pressed.connect(_set_paused.bind(false))
	_pause.leave_pressed.connect(Network.leave_game)
	_results.play_again_pressed.connect(func() -> void: _heist.restart_heist(_heist.pick_seed()))
	_results.leave_pressed.connect(Network.leave_game)
	Network.session_started.connect(_on_session_started)
	Network.session_ended.connect(_on_session_ended)
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	var roles := get_tree().get_first_node_in_group("roles")  # roles.gd (#18), if present
	if roles:
		roles.role_received.connect(_on_role_received)
		roles.reveal_received.connect(_results.set_reveal)
		roles.payout_received.connect(_results.set_payout)
	if _heist.get_informant():
		_heist.get_informant().missions_changed.connect(_refresh_secret)  # #517
	_spectator_cam.players_root = _players
	add_child(MomentReplay.new())  # the slow-mo replay's recorder (#426; host only)
	_picker = JobPicker.new()
	_picker.name = "JobPicker"
	$UI.add_child(_picker)
	$UI.move_child(_picker, _pause.get_index())  # the pause menu and captions draw over it
	_heist.job_board_opened.connect(_open_picker)
	_picker.picked.connect(func(id: String) -> void: _heist.request_job.rpc_id(1, id))
	_picker.closed.connect(_apply_mouse)
	_role_card.collapsed.connect(_hud.reveal_secret)
	add_child(HudDeclutter.new())  # tracks which keys were used (#278)
	var pings := Pings.new()  # ping / mark (#275): same path on every peer
	pings.name = "Pings"
	add_child(pings)
	_hud.add_child(PingMarker.new())
	Network.apply_dev_args()
	if Network.dev_perf > 0.0:
		PerfProbe.start(self, Network.dev_perf, Network.dev_perf_after)  # (#97; --perf-after #581)
	# Developer-only tools (Phase 3): never in a release export.
	if OS.is_debug_build():
		DebugOverlay.install(self, _heist, Network.dev_debug_overlay)
		if Network.dev_scenario != "":
			ScenarioRunner.start(self, Network.dev_scenario, Network.dev_report)


# --- Mouse / pause ---------------------------------------------------------------

## Mouse captured + crosshair only while actually playing (online, not paused,
## not on the results screen).
func _apply_mouse() -> void:
	var playing := Network.is_online() and not _pause.visible and not _results.visible and not _picker.visible
	# Captions move to the top while a menu or the results are up (K12).
	get_tree().call_group("captions", "dock_top", _pause.visible or _results.visible or _picker.visible)
	_hud.set_crosshair_visible(playing)
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if playing else Input.MOUSE_MODE_VISIBLE
	elif Network.dev_scenario != "" and OS.is_debug_build():
		Network.dev_virtual_capture = playing  # headless scenarios play as if the mouse were captured


func _set_paused(paused: bool) -> void:
	if paused:
		_picker.close()  # alt-tab: one menu at a time
		get_tree().call_group("puzzle_panels", "close", "paused")  # a tool puzzle steps away (#628)
	_pause.visible = paused
	_apply_mouse()


func _unhandled_input(event: InputEvent) -> void:
	if not Network.is_online() or _results.visible:
		return
	if event.is_action_pressed("ui_cancel"):
		_set_paused(not _pause.visible)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("toggle_secret"):
		if _hud.toggle_secret():
			_role_card.recall()  # showing the corner again recalls the card (#278)
		elif _role_card.is_showing():
			_role_card.collapse_now()
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and event.pressed and not _pause.visible \
			and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		_apply_mouse()  # click back into the game window


func _notification(what: int) -> void:
	# Alt-tabbing away frees the mouse, so show the pause menu to match.
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and Network.is_online() and not _results.visible and not Network.dev_shot:
		_set_paused(true)


# --- Session -------------------------------------------------------------------

func _on_session_started() -> void:
	_menu.hide()
	_hud.show()
	if multiplayer.is_server():
		_heist.reset_state()
		# --level, or back on the job board after the tutorial's warehouse (#406);
		# before spawning, so --start-at still applies. A fresh layout each
		# session (#81): its seed set first, so a level switch builds once.
		var start_level := Levels.session_level(_heist.level_id, Network.dev_level, Network.dev_tutorial)
		var start_seed: int = _heist.pick_seed()
		if start_level != "":
			_heist.layout_seed = start_seed
			_heist.set_level(start_level)
		_heist.set_seed(start_seed)
		if Network.dev_difficulty != "":
			_heist.set_difficulty(Network.dev_difficulty)
		_spawn_player(1)
		# Casing (masks off at the start) for real heists, not dev runs or the tutorial.
		_heist.casing_enabled = not (Network.dev_tutorial or Network.dev_heist_run or Network.dev_tools_run
			or Network.dev_stealth_run or Network.dev_restraint_run or Network.dev_assault_run or Network.dev_job_run
			or Network.dev_statue_run or Network.dev_cart_run or Network.dev_informant_run or Network.dev_setpiece_run != "" or Network.dev_grand_run > 0)
		_heist.surprises_enabled = _heist.casing_enabled  # mid-heist surprises (#207): same sessions
		if Network.dev_tutorial:
			var tut := Tutorial.start(self, _heist)  # the training heist (#152)
			if Network.dev_tutorial_run:
				DevTutorialRun.start(self, tut, _players.get_node("1"))
		if Network.dev_start_heist:
			_heist.start_heist()
		elif Network.dev_start_heist_in > 0.0:
			get_tree().create_timer(Network.dev_start_heist_in).timeout.connect(_heist.start_heist)
		if Network.dev_restart_after > 0.0:  # Play again with a fresh layout (desync check)
			get_tree().create_timer(Network.dev_restart_after).timeout.connect(func() -> void:
				print("[dev] play again (new layout)")
				_heist.restart_heist(_heist.pick_seed())
				get_tree().create_timer(3.0).timeout.connect(_heist.start_heist))
		if Network.dev_heist_run:
			_dev_heist_run()
		if Network.dev_tools_run:
			DevToolsRun.start(self, _heist, _players.get_node("1"))
		if Network.dev_assault_run:
			preload("res://scripts/gameplay/dev_assault_run.gd").start(self, _heist, _players.get_node("1"))  # the police assault (#226)
		if Network.dev_route_run:
			preload("res://scripts/gameplay/dev_route_run.gd").start(self, _heist)  # big maps (#259)
		if Network.dev_walk_run:
			preload("res://scripts/gameplay/dev_walk_run.gd").start(self, _heist)  # Grand Bank stage 0
		var hs_crew_run := Network.dev_grand_run > 0 and start_level == "high_street"
		if hs_crew_run:  # High Street's timed crew run (#624); --dev-vault-route-run=N picks one route
			preload("res://scripts/levels/high_street/dev_hs_crew_run.gd").start(self, _heist, Network.dev_grand_run, maxi(0, Network.dev_vault_route_run))
		elif Network.dev_grand_run > 0:
			preload("res://scripts/levels/grand_bank/dev_grand_run.gd").start(self, _heist, Network.dev_grand_run)  # stage 6
		if Network.dev_vault_route_run != 0 and not hs_crew_run:
			preload("res://scripts/levels/grand_bank/dev_vault_route_run.gd").start(self, _heist, Network.dev_vault_route_run)  # vault routes (#468)
		if Network.dev_manual >= 0:
			preload("res://scripts/levels/grand_bank/dev_manual.gd").start(self, _heist, Network.dev_manual)  # the book (#571)
		if Network.dev_beats_host:
			preload("res://scripts/gameplay/dev_beats_host.gd").start(self, _heist)  # skill beats by a client (#279)
		if Network.dev_talk_lobby:
			preload("res://scripts/talk/talk_lobby.gd").start(self, _heist, _players)  # talk to anyone (#383)
		if Network.dev_job_run:
			preload("res://scripts/gameplay/dev_job_run.gd").start(self, _heist, _players.get_node("1"))  # the job (#227)
		if Network.dev_stealth_run:
			DevStealthRun.start_stealth(self, _heist, _players.get_node("1"))
		if Network.dev_informant_run:
			DevInformantRun.start_informant(self, _heist, _players.get_node("1"))  # the Informant (#519)
	if Network.dev_informant_run and not multiplayer.is_server():
		DevInformantRun.start_client(self, _heist, _players)  # sees the florist van and the sign (#519)
	if Network.dev_cart_run:
		DevCartRun.start(self, _heist, _players)  # the two-person gold cart (#339)
	if Network.dev_setpiece_run != "":  # stage 4; a joined client watches the synced state (K35)
		preload("res://scripts/levels/grand_bank/dev_setpiece_run.gd").start(self, _heist, Network.dev_setpiece_run)
	if Network.dev_ride_run:
		DevRideRun.start(self, _heist, _players)  # the ride to the job (#400)
	if Network.dev_route_vote >= 0:
		DevRouteVote.start(self, _heist, Network.dev_route_vote)  # the route vote on every peer (#580)
	if Network.dev_statue_run or (Network.dev_one_more_thing and multiplayer.is_server()):
		DevStatueRun.start(self, _heist, _players)  # "One More Thing": the Founder's Statue
	_apply_mouse()


## The host pressed E on the job board (Heist.job_board_opened).
func _open_picker() -> void:
	if _pause.visible or _results.visible:
		return
	var cleared := JobListings.cleared_from(Profile.data)  # this player's own record
	_picker.open(JobListings.entries(_heist.level_id, cleared), tr(Difficulty.get_tier(_heist.difficulty).name))
	_apply_mouse()


func _on_session_ended() -> void:
	_secret_args = []
	_picker.close()
	for p in _players.get_children():
		p.queue_free()
	_hud.hide()
	_pause.hide()
	_results.hide()
	_last_state = -1
	_overview_camera.make_current()
	_menu.show()
	_apply_mouse()


func _on_peer_connected(id: int) -> void:
	# Joining mid-heist makes you a spectator: no body until back at the van (#63).
	# (--one-more-thing: the heist is already on, and late joiners play.)
	if multiplayer.is_server() and (Network.dev_one_more_thing or not _session.admit(id)):
		_spawn_player(id)


func _on_peer_disconnected(id: int) -> void:
	if multiplayer.is_server():
		_session.remove(id)
		var p := _players.get_node_or_null(str(id))
		if p:
			p.queue_free()


func _spawn_player(id: int) -> void:
	if _players.has_node(str(id)):
		return
	var index := _players.get_child_count()
	var at: Dictionary = _heist.join_spot(index)  # a free spot in the moving van's cargo (#400)
	if Network.dev_one_more_thing:
		at = DevStatueRun.hall_spawn(index)  # in the hall, by the statue
	_spawner.spawn({"id": id, "pos": at.pos, "yaw": at.yaw})


## Host: spawn a tutorial bot's body (#152). Same as a player's.
func spawn_bot(id: int) -> void:
	_spawn_player(id)


## The spawner's spawn_function: runs on every peer with the host's data.
static func build_player(data: Dictionary) -> Node3D:
	var p: Node3D = PLAYER_SCENE.instantiate()
	p.name = str(data.id)
	p.position = data.pos
	p.rotation.y = data.get("yaw", 0.0)  # facing the van
	return p


# --- Per-frame UI ---------------------------------------------------------------------

func _process(delta: float) -> void:
	if not Network.is_online():
		return
	var my_id := multiplayer.get_unique_id()
	var me = _players.get_node_or_null(str(my_id))
	_hud.visible = _heist.get_ride() == null or not _heist.get_ride().revealing()  # the arrival's shot, clean (#400)

	if _heist.state != _last_state:
		if hints_restart(_last_state, _heist.state):
			_hints_until_ms = Time.get_ticks_msec() + CONTROL_HINTS_MS
			_stats_start = ""
			_stats_revealed = false
			_explained.clear()
		_on_heist_state_changed(_heist.state)

	_hud.set_crew(_players.get_child_count(), Network.MAX_PLAYERS, multiplayer.is_server())
	var hint_keys: Array[String] = []
	if status_shows_hints(_heist.state, Time.get_ticks_msec(), _hints_until_ms):
		var my_body := _players.get_node_or_null(str(my_id))
		var held = _heist.carried_item(my_id)
		hint_keys = HudDeclutter.hints({"holding": held != null, "throwable": HeistScript.throwable(held),
			"staging": _heist.is_staging(), "punchable": my_body != null and my_body.get("punch_hint") == true}, HudDeclutter.used)
	_hud.set_hints(HudDeclutter.hint_pairs(hint_keys))  # keycaps, at most 3, until used (#278)
	var banner := ""
	var mode := ""
	# By the van in staging the full brief sits beside the view (the brief panel).
	_at_van = me != null and _heist.is_staging() and HeistScript.reads_brief(me.global_position, _at_van)
	if _at_van and _heist.riding():  # in the moving van (#400): the brief is on the bulkhead, when you face it
		_at_van = Ride.faces_bulkhead(-me.global_basis.z, _at_van and _brief_facing)
	_brief_facing = _at_van
	var at_van := _at_van
	if _session.is_spectator(my_id):
		var watching: Node = _players.get_node_or_null(str(_spectator_cam.target()))
		banner = tr("SPECTATING %s — click to switch · you can talk to other spectators") % (
			watching.display_name() if watching else "…")
	elif _heist.is_staging():
		banner = HeistScript.staging_banner(multiplayer.is_server(), _heist.job_brief_line(), _heist.ways_in_count(), at_van, _heist.ride_phase())
	elif _heist.is_active():
		mode = HudMode.mode_for(_heist.is_assault(), _heist.is_alarm(), _heist.trespassing(my_id), _heist.is_unmasked(my_id))
		if mode != _mode_id and not _explained.has(mode):
			_explained[mode] = true  # once a heist: crossing a staff door again doesn't repeat it
			_explain_mode = mode
			_explain_since_ms = Time.get_ticks_msec()
		banner = _banner_text(my_id, mode == _explain_mode and HudMode.explain_shown(_explain_since_ms, Time.get_ticks_msec()))
	_mode_id = mode
	_hud.set_mode(mode, _mode_timer(mode))
	_hud.set_banner(banner, _heist.is_alarm())
	_hud.set_brief(_heist.brief_panel_lines() if at_van else PackedStringArray())
	var stat_data := _stats_data() if _heist.is_active() and not _session.is_spectator(my_id) else {}
	var stats := JSON.stringify(stat_data) if not stat_data.is_empty() else ""
	if _stats_start == "" or _stats_locale != TranslationServer.get_locale():
		_stats_start = stats  # a language change re-reads the start, it's no change
		_stats_locale = TranslationServer.get_locale()
	_stats_revealed = HudDeclutter.stats_shown(stats, _stats_start, _heist.is_alarm(), _stats_revealed)
	_hud.set_stat_data(stat_data if _stats_revealed else {})
	if me:
		_hud.set_prompt(me.interact_prompt, me.interact_progress)
		_hud.set_gauge(me.interact_gauge)
		_hud.set_lines(me.holdup_lines, me.holdup_pick)
	else:
		_hud.set_prompt("")
		_hud.set_gauge({})
		_hud.set_lines([] as Array[String], 0)
	if _results.visible:
		_results.update_body(_heist.result_text, _player_outcomes())

	if Network.dev_log_positions:
		_log_timer += delta
		if _log_timer >= 1.0:
			_log_timer = 0.0
			for p: Node3D in _players.get_children():
				print("[pos] me=%d player=%s at (%.2f, %.2f) yaw=%.0f state=%s level=%s profile=%s" % [
					my_id, p.name, p.position.x, p.position.z, rad_to_deg(p.rotation.y),
					HeistScript.State.keys()[_heist.state], _heist.level.level_id(), p.get("public_profile")])
			for g: Node3D in _heist.level.guards:
				print("[guard] me=%d %s at (%.2f, %.2f) %s sus=%.2f warn=%.2f" % [my_id, g.name, g.position.x, g.position.z,
					g.activity() if multiplayer.is_server() else "", g.suspicion, g.warning])
			print(NetUtil.traffic_line(multiplayer, _heist.level.guards + _heist.level.civilians))  # [net]: bytes a second, stale NPCs


## Our own role for this heist (only ever ours: Roles sends it by rpc_id).
func _on_role_received(role: String, objective_id: String, task_lines: PackedStringArray) -> void:
	_role_seq += 1
	var seq := _role_seq
	var ride: Ride = _heist.get_ride()
	var saw_heist := false
	while ride != null and (ride.braking() or ride.revealing()):  # the arrival's shot of the target first (#400)
		await get_tree().process_frame
		saw_heist = saw_heist or _heist.is_active()  # (a client may see CASING after its role)
		var over: bool = _heist.state in [HeistScript.State.ESCAPED, HeistScript.State.FAILED] or (saw_heist and _heist.is_staging())
		if seq != _role_seq or not Network.is_online() or over:
			return  # a newer deal, the menu, or the heist ended (or Play again) meanwhile
	_role_card.show_role(role, objective_id)
	var card := RoleCard.card_for(role, objective_id, Palette.enabled())
	_secret_args = [role, objective_id, task_lines, card.color]
	_hud.set_secret(_secret_lines(), card.color, _role_card.is_showing())


## Redraw our secret corner's text: the informant's missions, call and sting (#517).
## Only for this heist's role, while it runs: never a stale corner (#517 review).
func _refresh_secret() -> void:
	if not _secret_args.is_empty() and _heist.is_active():
		_hud.update_secret_lines(_secret_lines())


func _secret_lines() -> PackedStringArray:
	var inf: Informant = _heist.get_informant()
	var progress := {}
	if inf != null and _secret_args[0] == "saboteur":
		progress = {"missions": inf.my_missions, "done": inf.my_done, "called": inf.my_called, "sting": inf.my_sting,
			"stalled": inf.my_stalled}
	return RoleCard.secret_lines(_secret_args[0], _secret_args[1], _secret_args[2], progress)


## Pure (K3, #73): whether the status line still lists the keys.
## Pure (tested): a heist just started, so the key hints show again: leaving
## staging, joining, or straight into casing after an end (a client can miss
## the STAGING step of a quick Play again). The alarm doesn't re-arm them.
static func hints_restart(last_state: int, state: int) -> bool:
	if last_state == -1 or last_state == HeistScript.State.STAGING:
		return true
	var ended := last_state in [HeistScript.State.ESCAPED, HeistScript.State.FAILED]
	return ended and state == HeistScript.State.CASING


static func status_shows_hints(state: int, now_ms: int, hints_until_ms: int) -> bool:
	return state == HeistScript.State.STAGING or now_ms < hints_until_ms


func _on_heist_state_changed(new_state: int) -> void:
	var ended := new_state == HeistScript.State.ESCAPED or new_state == HeistScript.State.FAILED
	var was_ended := _last_state == HeistScript.State.ESCAPED or _last_state == HeistScript.State.FAILED
	_last_state = new_state
	if ended or new_state == HeistScript.State.STAGING:
		_secret_args = []  # the informant's progress redraws only this heist's corner (#517)
	if new_state == HeistScript.State.STAGING:
		_hud.clear_secret()  # no stale role from the last heist
		_role_card.hide_card()
		if multiplayer.is_server():
			for id in _session.take_spectators():  # spectators join the crew at the van
				if id in multiplayer.get_peers():
					_spawn_player(id)
	if ended:
		_role_card.hide_card()  # never over the results
		_hud.reveal_secret()  # the card didn't land: don't leave the corner held
		_pause.hide()
		# A getaway short of the score isn't a success (saboteur win plan).
		_results.show_result(new_state == HeistScript.State.ESCAPED and _heist.haul_ok(), multiplayer.is_server())
	else:
		_results.hide()
		_results.clear_reveal()
	if ended or was_ended:
		_apply_mouse()


## The banner (#225): at most 2 lines. The heist state first, then the one
## thing that matters most to you right now. The stats live top right
## (_stats_data, drawn as HudStatChips).
func _banner_text(my_id: int, explain := true) -> String:
	# The mode itself is the badge above (HudMode): the headline explains it
	# for a few seconds the first time this heist (`explain`). The alarm's
	# reason stays for the whole alarm (the badge has the countdown).
	var headline := ""
	if _heist.is_alarm() and not _heist.is_assault():
		headline = I18n.show(_heist.alarm_reason)
	elif not explain:
		pass
	elif _heist.is_assault():
		headline = tr("The police are storming the building!")
	elif _heist.trespassing(my_id):
		headline = tr("You're trespassing: guards and cameras notice you here")
	elif _heist.is_unmasked(my_id):
		headline = tr("Look around like a customer; staff-only rooms draw attention")
	else:
		headline = tr("Stay out of sight of guards and cameras")
	# Timed, team-wide warnings (a negotiator's demand, a surprise's countdown)
	# outrank everything; standing notes (your face on the tapes, the
	# negotiator's hint) come after being caught.
	var urgent: Array[String] = []
	var notes: Array[String] = []
	var extras: PackedStringArray = _heist.banner_extras(my_id)  # tapes first (when taped), then negotiator, then surprises
	var i := 0
	if _heist.is_taped(my_id) and _heist.is_active() and not extras.is_empty():
		notes.append(extras[0])
		i = 1
	var neg = _heist.get_negotiation()
	var neg_lines: PackedStringArray = neg.banner_lines() if neg != null else PackedStringArray()
	for line in extras.slice(i):
		if line in neg_lines and neg.demand_left <= 0.0:
			notes.append(line)  # "drag a tied hostage out": a standing hint
		else:
			urgent.append(line)
	var caught := ""
	var holding := ""
	if _heist.is_cuffed(my_id):
		caught = tr("CUFFED! Waddle to a teammate: they can free you (hold E on you)")
	else:
		var bag = _heist.carried_bag(my_id)
		var tool_id: String = _heist.carried_tool(my_id)
		if bag != null:
			holding = CarryLine.text(bag.value, HeistScript.throwable(bag))  # no "throw" for the statue (#342)
		elif tool_id != "":
			var held = _heist.carried_item(my_id)
			var tname: String = held.display_name() if held != null and held.has_method("display_name") else Tools.name_of(tool_id)
			holding = Glyphs.fill(tr("Holding: %s  ({drop} drop · {throw} throw)")) % tname  # "(lemon)" (#336)
	return compose_banner(headline, urgent, caught, notes, holding)


## Pure (tested): the headline, then the first of: the timed warnings (all of
## them, joined), being caught, a standing note, what you're holding.
static func compose_banner(headline: String, urgent: Array[String], caught: String, notes: Array[String], holding: String) -> String:
	var second := "   ·   ".join(PackedStringArray(urgent))
	if second == "":
		second = caught
	if second == "" and not notes.is_empty():
		second = notes[0]
	if second == "":
		second = holding
	if headline == "":
		return second  # the mode badge stands for the headline
	return headline if second == "" else headline + "\n" + second


## The mode badge's countdown: the police's arrival in an alarm, the assault's seconds.
func _mode_timer(mode: String) -> String:
	if mode == "alarm":
		return HudMode.countdown(_heist.time_left)
	if mode == "assault":
		return HudMode.countdown(_heist.assault_left)
	return ""


## Heist stats for the top-right corner: secured cash, cameras, vault/safe, hostage time.
func _stats_data() -> Dictionary:
	return stats_data(_heist.cash, _heist.score_line(), _heist.cameras_on, _heist.level.obstacles, _heist.vault_open,
		int(_heist.get_hostages().hostage_bonus) if _heist.get_hostages() != null else 0, _heist.get_job())


## Pure (tested): the stat chips' data (HudStatChips) from the heist's state.
static func stats_data(cash: int, line: int, cameras: bool, obstacles: Dictionary, vault_open: bool, hostage_s: int, job) -> Dictionary:
	var d := {"cash": cash, "line": line, "cameras": cameras, "hostage_s": hostage_s, "job": ""}
	if obstacles.has("vault"):
		d.vault = "open" if vault_open else "locked"
	if obstacles.has("safe"):
		d.safe = "open" if obstacles.safe.open else "locked"
	if job != null and not job.current.is_empty():
		d.job = "done" if job.done else "todo"
	return d


## [{id, name, status}] for the results screen.
func _player_outcomes() -> Array:
	var restraints := get_tree().get_first_node_in_group("restraints")
	var out := []
	for p in _players.get_children():
		var pid := p.name.to_int()
		var status := ResultsScreen.player_status(pid in _heist.escaped_ids, _heist.is_cuffed(pid),
			restraints != null and restraints.is_tied(pid), not _heist.escaped_ids.is_empty())
		out.append({"id": pid, "name": p.display_name(), "status": status})
	return out


# --- Dev test ------------------------------------------------------------------------

## Host only: teleports through a whole successful heist, calling the same
## request functions a real player triggers, and prints what happened.
func _dev_heist_run() -> void:
	await get_tree().create_timer(1.0).timeout
	var me = _players.get_node("1")
	# [tool to fetch from the van rack first ("" = none), target, where to stand]
	var steps := [
		["laptop", "panel", Vector3(-8, 0.1, -20.5)],
		["drill", "vault", Vector3(8, 0.1, -12.8)],
		["", "item:Loot2", Vector3(9, 0.1, -19.5)],
	]
	for s in steps:
		if _heist.carried_item(1) != null:
			_heist.request_drop()  # one free hand
		if s[0] != "":
			for t in _heist.get_tools():
				if t.tool_id == s[0]:
					me.global_position = Vector3(_heist.rack_aisle_x(), 0.1, t.global_position.z)  # in the van (#395)
					await get_tree().physics_frame
					_heist.request_interact("item:" + t.name)
		me.global_position = s[2]
		await get_tree().physics_frame
		await get_tree().physics_frame
		_heist.request_interact(s[1])
		print("[dev] %s (holding %s) -> cameras_on=%s vault_open=%s carrying=%s" % [
			s[1], s[0] if s[0] != "" else "-", _heist.cameras_on, _heist.vault_open, _heist.carried_bag(1) != null])
	me.global_position = Vector3(0, 0.1, 5.5)
	await get_tree().create_timer(0.3).timeout
	# A second bag: one isn't the score line (saboteur win plan).
	me.global_position = Vector3(7, 0.1, -19.5)
	await get_tree().physics_frame
	await get_tree().physics_frame
	_heist.request_interact("item:Loot1")
	me.global_position = Vector3(0, 0.1, 5.5)
	await get_tree().create_timer(0.3).timeout
	print("[dev] at van -> cash=$%d score_line=$%d carrying=%s" % [_heist.cash, _heist.score_line(), _heist.carried_bag(1) != null])
	_heist.request_interact("van")
	print("[dev] leave -> state=%s escaped=%s" % [HeistScript.State.keys()[_heist.state], _heist.escaped_ids])
	# With --shot, keep the results screen up long enough to photograph it
	# (e.g. --shot-at=6); otherwise restart at once.
	await get_tree().create_timer(8.0 if Network.dev_shot else 0.5).timeout
	_heist.restart_heist()
	await get_tree().create_timer(0.3).timeout
	print("[dev] restart -> state=%s cash=%d vault_open=%s player_at=%s" % [
		HeistScript.State.keys()[_heist.state], _heist.cash, _heist.vault_open, me.global_position])
