extends Node
## Global networking singleton (autoload "Network").
##
## Milestone 1 uses ENet so we can test on LAN / two local windows.
## Later this gets a Steam backend (GodotSteam lobbies + P2P) behind the same API,
## so gameplay code never has to care which transport is in use.

signal player_connected(peer_id: int)
signal player_disconnected(peer_id: int)
signal connection_succeeded
signal connection_failed
signal server_disconnected
## Emitted when this machine is in a game (hosting, or joined successfully).
signal session_started
## Emitted when this machine leaves a game for any reason.
signal session_ended

const DEFAULT_PORT := 7777
## dev_saboteur value when --saboteur isn't given (-1 means "none").
const NOT_FORCED := -2
const MAX_PLAYERS := 4
## Bump whenever RPC signatures or synced properties change: peers on different
## versions can't play together (checked in SteamPeer's handshake and lobby data).
const PROTOCOL_VERSION := 7  # 7: recorded NPC line takes (clip ids) in TalkNet

## Dev/test flags, set from command-line user args (after `--`):
##   --host            start hosting immediately
##   --join[=ADDRESS]  join immediately (default 127.0.0.1)
##   --bot             local player walks in a circle on its own
##   --log             print every player's position once per second
##   --shot=PATH       save a screenshot of the window after ~4 s
##   --shot-at=SECONDS when to take that screenshot instead of 4 s (#68)
##   --quit-after=SEC  leave the game and quit after SEC seconds (clean exit for scripts/CI)
##   --port=N          host/join on port N instead of DEFAULT_PORT
##   --start-at=X,Z    put your player here when it spawns (X,Y,Z: on an upper floor or a basement)
##   --dev-heist-run   (host) teleport through a scripted successful heist (implies --start-heist)
##   --start-heist     (host) skip staging: start the heist as soon as you're hosting
##   --dev-restraint-run (host) once 2 clients join: knock out, tie, pick up, loosen, wriggle free
##   --dev-stealth-run (host) scripted stealth run on the bank: takedown, tie, drag, phone, van (implies --start-heist)
##   --dev-tools-run   (host) scripted run through every tool path and the teller route (implies --start-heist)
##   --perf=SECONDS    sample frame/process/physics times and print a summary (#97)
##   --tutorial        host the solo tutorial (practice warehouse, 3 bots)
##   --dev-tutorial-run  play the whole tutorial headless and print each step
##   --seed=N          (host) layout seed (0 = the original layout; odd = mirrored)
##   --difficulty=ID   (host) easy, normal or hard
##   --night=ID|none   (host) force tonight's bank night (BankNights.IDS), or none
##   --lemon=ID|none   (host) force tonight's lemon tool (LemonTools.LEMONS), or none (#336)
##   --dev-award=ID    pretend your crew award at the next results was ID (AwardLocker, #443)
##   --customize[=TAB] open the Character screen at the menu (on tab TAB, e.g. awards)
##   --profile=NAME    use user://profile_NAME.json (two windows on one machine)
##   --level=ID        (host) start on target ID (see scripts/levels/levels.gd)
##   --saboteur=PEER|none  (host) force who the saboteur is (testing)
##   --net-delay=MS    pretend synced movement arrives MS ms late (try interpolation under lag)
var dev_bot := false
## --crouch: your player starts crouched (screenshots and checks of the stance).
var dev_crouch := false
var dev_log_positions := false
## Vector3 from --start-at, or null.
var dev_start_at = null
## The facing (degrees, yaw: 0 looks north, -z; 90 west) from --start-at's fourth number, or NAN.
var dev_start_yaw := NAN
## The camera's pitch (degrees, + looks up) from --start-at's fifth number, or NAN.
var dev_start_pitch := NAN
## Obstacle ids --dev-open opens as the heist starts (host).
var dev_open: Array[String] = []
var dev_heist_run := false
var dev_restraint_run := false
var dev_tools_run := false
## --dev-assault-run (#226): scripted check of the police assault (host).
var dev_assault_run := false
## --dev-job-run (#227): scripted run through every job of every target (host).
var dev_job_run := false
## --dev-route-run (#259): check every way in of the current target (host).
var dev_route_run := false
## --dev-walk-run (Grand Bank stage 0): measure the target's shell, paths and walk (host).
var dev_walk_run := false
## --dev-setpiece-run=ID (Grand Bank stage 4, #354): play one set piece by script, or "all" (host).
var dev_setpiece_run := ""
## --dev-grand-run[=CREW] (Grand Bank stage 6, #356): a scripted full run at real
## walking speeds by a crew of CREW (default 3: the host and bots), timed (host).
var dev_grand_run := 0
## --dev-vault-route-run[=ROUTE] (vault routes, #468): play each of the Grand Bank's three
## routes (or route 1-3) step by step (host); -1 all three, 0 off.
var dev_vault_route_run := 0
## --dev-route-vote=N (#580): vote for route card N at the van and print what this peer sees (DevRouteVote; -1: off).
var dev_route_vote := -1
## --dev-manual[=N] (#571): open Heisting for Dummies on route 1 with N steps done (-1: off).
var dev_manual := -1
var dev_stealth_run := false
## --dev-informant-run (#519): the Informant's loop by script on the bank (dev_informant_run.gd):
## missions, the call, the sting, the stall, and its three endings. Forces the host as saboteur.
var dev_informant_run := false
## --one-more-thing (host): the bank's Founder's Statue encounter, playable at
## once (dev_statue_run.gd). --dev-statue-run: both peers play it by script.
var dev_one_more_thing := false
var dev_statue_run := false
## --dev-cart-run (host and a client, #339): the two-person gold cart by script (dev_cart_run.gd).
var dev_cart_run := false
## --dev-ride-run (#400): the ride to the job by script (dev_ride_run.gd), host and any joined clients.
var dev_ride_run := false
## From --level: the target to load when hosting, or "".
var dev_level := ""
## From --difficulty: the tier to start on when hosting, or "".
var dev_difficulty := ""
## From --seed: the layout seed to use, or -1 (random each heist).
var dev_seed := -1
## From --night: the bank night to force (BankNights.IDS), "none", or "" (from the seed).
var dev_night := ""
## --lemon=ID|none (#336): force tonight's lemon tool (LemonTools), or none.
var dev_lemon := ""
## --dev-lineup-vote=PEER|none (#376): this machine votes for PEER (or "no
## saboteur") a second after the Lineup opens, for headless runs.
var dev_lineup_vote := ""
## --dev-end-heist-after=SECONDS (host, #376): the van leaves that long after a
## heist starts (a quick end for multi-instance checks of what follows it).
var dev_end_heist_after := 0.0
var dev_start_heist := false
## From --saboteur: a peer id, -1 for none, or NOT_FORCED.
var dev_saboteur := NOT_FORCED
## From --net-delay: extra milliseconds added to every received movement update.
var dev_net_delay_ms := 0.0
## --open-mic: voice is always on (no push-to-talk; #62).
var dev_open_mic := false
## --voice-test: voice sends a test tone instead of the microphone, on any
## transport (ENet too), so the voice path can be checked without Steam (#62).
var dev_voice_test := false
## --dev-stt-file=PATH (#383): once in the heist, transcribe this WAV through the
## push-to-talk path (whisper.cpp) and say it to everyone nearby. Works in
## exported builds too (tools/release_check.sh can check local AI there).
var dev_stt_file := ""
## --dev-talk-voices (#383, host): two NPCs in different rooms speak test lines
## every few seconds through TalkNet, to measure NPC voices (--perf), exported builds too.
var dev_talk_voices := false
## --voice-shout (#340): the test tone is a shout (implies --voice-test), so a
## shout's noise can be checked without a microphone. Debug builds only.
var dev_voice_shout := false

## Why the last session ended on the host's side: "bye" (the host left or the
## connection closed) or "timeout" (the host went silent; set by the Steam
## transport, #61). "" for anything else. Read by the main menu.
var host_end_reason := ""
## Why the last Steam join failed (shown by the main menu), "" otherwise.
var join_failed_reason := ""
## From --start-heist-in=SECONDS: (host) start the heist that long after hosting.
var dev_start_heist_in := 0.0
## --restart-after=SECONDS: (host) press Play again, with a fresh layout, that
## long after hosting, and start the new heist 3 s later (checks clients follow
## a new layout).
var dev_restart_after := 0.0
## --dev-ping-after=SECONDS: ping straight ahead that long after joining a
## heist, so a headless check can follow a ping to every peer (#275).
var dev_ping_after := 0.0
## --challenge=ID (#277): this week's challenges include ID (dev runs and tests).
var dev_challenge := ""
## --dev-punch-after=SECONDS (#332): once in a heist, mask up and punch the nearest player twice.
var dev_punch_after := 0.0
## --dev-limp=N (#409): (host) once the heist runs, knock out N NPCs: limp bodies to watch and measure.
var dev_limp := 0
## --dev-carry (#411): with --dev-punch-after, the host then picks the knocked-out player up, walks 4 m and throws them.
var dev_carry := false
## --dev-knock-after=SECONDS (#416): (host) once in a heist with another player, wait, then knock every other player down as if hit by a thrown chair.
var dev_knock_after := 0.0
## --dev-sprint-at=SECONDS (#417): once in a heist with another player, wait, then sprint straight at the nearest other player (every peer with the flag), for the sprint-collision check (session check D5).
var dev_sprint_at := 0.0
## --dev-loose=N (#413): (host) once the heist runs, throw N loot bags about: loose things to watch and measure.
var dev_loose := 0
## --dev-beats-host (#279): guards still, civilians held, for `skill_beats` played by a client.
var dev_beats_host := false
## --talk-brain=scripted|llama (#383): who decides what NPCs say. Scripted (the
## default) answers from the recorded line table; llama is a dev experiment: the
## local model and live Kokoro voices (needs tools/fetch_local_ai.sh --live).
## "auto" is accepted and means scripted.
var dev_talk_brain := "scripted"
## --talk-lobby (host, #383): the statue lobby set up for talking (implies --one-more-thing).
var dev_talk_lobby := false
## --dev-talk-host (host, #383): the host's half of the talk_lobby scenario.
var dev_talk_host := false
## --dev-orders-host (host, #383): the host's half of the talk_orders scenario
## (spoken orders at gunpoint; implies --talk-lobby).
var dev_orders_host := false

## "enet" (LAN, dev, CI) or "steam" (online through Steam lobbies, #61).
var transport := "enet"
## The Steam lobby we're in (host or client), 0 when not on Steam.
var steam_lobby_id := 0

## Tutorial bots (#152): host-local fake players. Never network peers: no RPC
## is ever sent to them. While one acts (act_as_bot), the host's request
## handlers attribute the request to it, so bots play by the same rules.
var bot_ids: Array[int] = []
var bot_names := {}
var bot_sender := 0
## From --tutorial / --dev-tutorial-run (#152).
var dev_tutorial := false
var dev_tutorial_run := false
## Which tutorial part to start at (1, or 3 = Advanced training, #232).
var tutorial_part := 1
## From --perf: seconds to sample performance for (#97), or 0.
var dev_perf := 0.0
## From --perf-after: seconds to wait before --perf starts sampling (#581: past
## the ride's brake, where the target builds in one long frame), or 0 for the
## probe's own 2 s warm-up.
var dev_perf_after := 0.0
## --scenario=NAME: an input-driven end-to-end scenario (scripts/dev/scenarios.gd).
var dev_scenario := ""
## --report=PATH: where the scenario writes its JSON report.
var dev_report := ""
## --debug-overlay: start with the F3 developer overlay on (debug builds only).
var dev_debug_overlay := false
## --shot=PATH given: a screenshot run, so losing window focus doesn't pause the game.
var dev_shot := false
## The port for hosting from the menu (--port=N), so parallel runs don't collide.
var dev_port := DEFAULT_PORT
## Headless scenarios: stands in for a captured mouse while playing (game.gd).
var dev_virtual_capture := false

var _in_session := false
## Steam names seen this session (peer id -> name), so someone who left is
## still named in the reveal. Cleared when the session ends.
var _name_cache := {}


func _ready() -> void:
	# Read now, not in apply_dev_args(): the level list is needed before the game scene runs.
	Demo.forced = Demo.forced or parse_dev_args(OS.get_cmdline_user_args()).demo
	Levels.all_levels = Levels.all_levels or parse_dev_args(OS.get_cmdline_user_args()).all_levels
	multiplayer.peer_connected.connect(func(id: int) -> void: player_connected.emit(id))
	multiplayer.peer_disconnected.connect(func(id: int) -> void: player_disconnected.emit(id))
	multiplayer.connected_to_server.connect(_on_connected_to_server)
	multiplayer.connection_failed.connect(_on_connection_failed)
	multiplayer.server_disconnected.connect(_on_server_disconnected)


## Start hosting. The host is also a player (peer id 1).
func host_game(port: int = DEFAULT_PORT) -> Error:
	host_end_reason = ""
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_server(port, MAX_PLAYERS - 1)
	if err != OK:
		return err
	multiplayer.multiplayer_peer = peer
	_in_session = true
	session_started.emit()
	return OK


func join_game(address: String, port: int = DEFAULT_PORT) -> Error:
	host_end_reason = ""
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_client(address, port)
	if err != OK:
		return err
	multiplayer.multiplayer_peer = peer
	return OK


## Host online: create a friends-only Steam lobby, then serve it over SteamPeer.
## session_started fires once the lobby exists. ERR_UNAVAILABLE without Steam.
func host_steam() -> Error:
	host_end_reason = ""
	if not SteamService.ensure_init():
		return ERR_UNAVAILABLE
	if not SteamService.lobby_created.is_connected(_on_steam_lobby_created):
		SteamService.lobby_created.connect(_on_steam_lobby_created, CONNECT_ONE_SHOT)
	SteamService.create_lobby()
	return OK


## Join a friend's Steam lobby; connects to its owner over SteamPeer.
func join_steam_lobby(lobby_id: int) -> Error:
	host_end_reason = ""
	if not SteamService.ensure_init():
		return ERR_UNAVAILABLE
	if not SteamService.lobby_joined.is_connected(_on_steam_lobby_joined):
		SteamService.lobby_joined.connect(_on_steam_lobby_joined, CONNECT_ONE_SHOT)
	SteamService.join_lobby(lobby_id)
	return OK


func leave_game() -> void:
	if multiplayer.multiplayer_peer:
		multiplayer.multiplayer_peer.close()
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	_name_cache.clear()
	if _in_session:
		_in_session = false
		session_ended.emit()
	if steam_lobby_id != 0:
		SteamService.leave_lobby(steam_lobby_id)
		steam_lobby_id = 0
	transport = "enet"


func is_online() -> bool:
	var peer := multiplayer.multiplayer_peer
	return peer != null and not (peer is OfflineMultiplayerPeer) \
		and peer.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED


# --- Names (#128) ---------------------------------------------------------------------

const NAME_MAX := 16


## How to name `peer_id` everywhere (nameplates, reveal, spectator banner...):
## the Steam persona name in Steam games, "Host" / "Crew N" otherwise.
func display_name(peer_id: int) -> String:
	if bot_names.has(peer_id):
		return bot_names[peer_id]
	var map := {}
	if transport == "steam" and multiplayer.multiplayer_peer is SteamPeer:
		map = multiplayer.multiplayer_peer.steam_to_peer
	return resolve_name(peer_id, map, SteamService.persona_name, _name_cache)


func is_bot(peer_id: int) -> bool:
	return peer_id in bot_ids


## Run `action` as tutorial bot `id`: host requests made inside it count as the bot's.
func act_as_bot(id: int, action: Callable) -> void:
	bot_sender = id
	action.call()
	bot_sender = 0


## The LAN rule: "Host" for peer 1, "Crew N" (last 3 digits) for everyone else.
static func lan_name(peer_id: int) -> String:
	return I18n.t("Host") if peer_id == 1 else I18n.t("Crew %d") % (peer_id % 1000)


## Pure: the name for `peer_id`. steam_to_peer: Steam id -> peer id ({} off Steam);
## persona(steam_id) -> String; `cache` remembers names of peers who left.
static func resolve_name(peer_id: int, steam_to_peer: Dictionary, persona: Callable, cache: Dictionary) -> String:
	for sid in steam_to_peer:
		if steam_to_peer[sid] == peer_id:
			var n: String = String(persona.call(sid)).strip_edges()
			if n != "":
				cache[peer_id] = short_name(n)
			break
	return cache.get(peer_id, lan_name(peer_id))


## At most NAME_MAX characters, cut with an ellipsis.
static func short_name(n: String) -> String:
	return n if n.length() <= NAME_MAX else n.substr(0, NAME_MAX - 1) + "…"


## The main menu's message for host_end_reason.
static func host_end_message(reason: String) -> String:
	match reason:
		"bye":
			return I18n.t("The host ended the game.")
		"timeout":
			return I18n.t("Lost connection to the host.")
	return ""


## Parses the dev flags above from a list of user args (pure; unit-tested).
static func parse_dev_args(args: PackedStringArray) -> Dictionary:
	var result := {"host": false, "join": "", "bot": false, "log": false, "shot": "", "shot_at": 4.0, "quit_after": 0.0,
		"port": DEFAULT_PORT, "start_at": null, "heist_run": false, "start_heist": false, "restraint_run": false, "saboteur": NOT_FORCED, "net_delay": 0.0, "tools_run": false, "assault_run": false, "job_run": false, "route_run": false, "stealth_run": false, "level": "", "start_heist_in": 0.0, "restart_after": 0.0, "ping_after": 0.0, "challenge": "", "punch_after": 0.0, "limp": 0, "loose": 0, "carry": false, "knock_after": 0.0, "sprint_at": 0.0, "beats_host": false, "profile": "", "steam": false, "join_lobby": 0, "difficulty": "", "night": "", "seed": -1, "telemetry": false, "crash_test": false, "native_crash_test": false, "tutorial": false, "tutorial_run": false, "tutorial_part": 1, "demo": false, "all_levels": false, "perf": 0.0, "perf_after": 0.0, "crouch": false, "scenario": "", "report": "", "debug_overlay": false, "open_mic": false, "voice_test": false, "one_more_thing": false, "statue_run": false, "walk_run": false, "bean_bodies": false, "customize": false, "cart_run": false, "ride_run": false, "lemon": "", "voice_shout": false, "lineup_vote": "", "end_heist_after": 0.0, "setpiece_run": "", "grand_run": 0, "vault_route_run": 0, "manual": -1, "route_vote": -1, "talk_brain": "scripted", "talk_lobby": false, "talk_host": false, "stt_file": "", "talk_voices": false, "orders_host": false, "customize_tab": "", "dev_award": "", "informant_run": false}
	for arg in args:
		if arg == "--host":
			result.host = true
		elif arg == "--join":
			result.join = "127.0.0.1"
		elif arg.begins_with("--join="):
			result.join = arg.get_slice("=", 1)
		elif arg == "--bot":
			result.bot = true
		elif arg == "--crouch":
			result.crouch = true
		elif arg == "--log":
			result.log = true
		elif arg.begins_with("--shot="):
			result.shot = arg.get_slice("=", 1)
		elif arg.begins_with("--shot-at="):
			result.shot_at = maxf(0.5, arg.get_slice("=", 1).to_float())
		elif arg.begins_with("--quit-after="):
			result.quit_after = arg.get_slice("=", 1).to_float()
		elif arg.begins_with("--port="):
			result.port = arg.get_slice("=", 1).to_int()
		elif arg.begins_with("--start-at="):
			var xz := arg.get_slice("=", 1).split(",")
			if xz.size() >= 3:  # X,Y,Z (#259): a storey's floor height
				result.start_at = Vector3(xz[0].to_float(), xz[1].to_float() + 0.1, xz[2].to_float())
				if xz.size() >= 4:  # X,Y,Z,YAW (#836): facing that way (screenshots from a chosen angle)
					result["start_yaw"] = xz[3].to_float()
				if xz.size() >= 5:  # X,Y,Z,YAW,PITCH (#830): looking up (+) or down (-) that far
					result["start_pitch"] = xz[4].to_float()
			else:
				result.start_at = Vector3(xz[0].to_float(), 0.1, xz[1].to_float())
		elif arg.begins_with("--dev-open="):  # (host) these obstacles open as the heist starts (#830: screenshots)
			var ids: Array[String] = []
			for id in arg.get_slice("=", 1).split(",", false):
				ids.append(id.strip_edges())
			result["dev_open"] = ids
		elif arg == "--dev-heist-run":
			result.heist_run = true
			result.start_heist = true
		elif arg == "--dev-informant-run":
			result.informant_run = true
		elif arg == "--dev-stealth-run":
			result.stealth_run = true
			result.start_heist = true
		elif arg == "--dev-tools-run":
			result.tools_run = true
			result.start_heist = true
		elif arg == "--dev-assault-run":
			result.assault_run = true
			result.start_heist = true
		elif arg == "--dev-job-run":
			result.job_run = true
			result.start_heist = true
		elif arg == "--dev-route-run":
			result.route_run = true
			result.start_heist = true
		elif arg == "--dev-walk-run":
			result.walk_run = true
		elif arg == "--bean-bodies":
			result.bean_bodies = true
		elif arg == "--toon-kit":
			pass  # the kit is the default look now (#423); kept so old scripts still run
		elif arg == "--customize":
			result.customize = true
		elif arg.begins_with("--customize="):
			result.customize = true
			result.customize_tab = arg.trim_prefix("--customize=").to_lower()
		elif arg.begins_with("--dev-award="):
			result.dev_award = arg.trim_prefix("--dev-award=")
		elif arg == "--dev-vault-route-run" or arg.begins_with("--dev-vault-route-run="):
			result.vault_route_run = clampi(arg.get_slice("=", 1).to_int(), 1, 3) if arg.contains("=") else -1
			result.start_heist = true
		elif arg.begins_with("--dev-route-vote="):
			result.route_vote = clampi(arg.get_slice("=", 1).to_int(), 0, 2)
		elif arg == "--dev-manual" or arg.begins_with("--dev-manual="):
			result.manual = clampi(arg.get_slice("=", 1).to_int(), 0, 13) if arg.contains("=") else 2
			result.start_heist = true
			if result.level == "":
				result.level = "grand_bank"
		elif arg == "--dev-grand-run" or arg.begins_with("--dev-grand-run="):
			result.grand_run = clampi(arg.get_slice("=", 1).to_int(), 1, 4) if arg.contains("=") else 3
			if result.level == "":
				result.level = "grand_bank"
		elif arg.begins_with("--dev-setpiece-run="):
			result.setpiece_run = arg.get_slice("=", 1)
			result.start_heist = true
			if result.level == "":
				result.level = "grand_bank"
		elif arg == "--one-more-thing":
			result.one_more_thing = true
			result.start_heist = true
		elif arg == "--dev-ride-run":
			result.ride_run = true  # rides, picks, brakes, arrives; never --start-heist
		elif arg == "--dev-cart-run":
			result.cart_run = true  # the host starts the heist once the client is in
		elif arg == "--dev-statue-run":
			result.statue_run = true
			result.one_more_thing = true
			result.start_heist = true
		elif arg.begins_with("--scenario="):
			result.scenario = arg.get_slice("=", 1)
		elif arg == "--debug-overlay":
			result.debug_overlay = true
		elif arg.begins_with("--report="):
			result.report = arg.get_slice("=", 1)
		elif arg.begins_with("--perf="):
			result.perf = maxf(0.0, arg.get_slice("=", 1).to_float())
		elif arg.begins_with("--perf-after="):
			result.perf_after = maxf(0.0, arg.get_slice("=", 1).to_float())
		elif arg == "--tutorial":
			result.tutorial = true
			result.host = true
		elif arg == "--dev-tutorial-run":
			result.tutorial = true
			result.tutorial_run = true
			result.host = true
		elif arg.begins_with("--tutorial-part="):
			var tp := arg.get_slice("=", 1).to_int()
			result.tutorial_part = tp if tp in [3, 4] else 1  # 3 Advanced, 4 Field training (#280)
			result.tutorial = true
			result.host = true
		elif arg.begins_with("--seed="):
			result.seed = maxi(0, arg.get_slice("=", 1).to_int())
		elif arg.begins_with("--night="):
			result.night = arg.get_slice("=", 1)
		elif arg.begins_with("--dev-end-heist-after="):
			result.end_heist_after = maxf(0.0, arg.get_slice("=", 1).to_float())
		elif arg.begins_with("--dev-lineup-vote="):
			result.lineup_vote = arg.get_slice("=", 1)
		elif arg.begins_with("--lemon="):
			result.lemon = arg.get_slice("=", 1)
		elif arg.begins_with("--difficulty="):
			result.difficulty = arg.get_slice("=", 1)
		elif arg.begins_with("--profile="):
			result.profile = arg.get_slice("=", 1).validate_filename()
		elif arg.begins_with("--level="):
			result.level = arg.get_slice("=", 1)
		elif arg == "--start-heist":
			result.start_heist = true
		elif arg == "--dev-restraint-run":
			result.restraint_run = true
		elif arg.begins_with("--saboteur="):
			var who := arg.get_slice("=", 1)
			result.saboteur = -1 if who == "none" else who.to_int()
		elif arg.begins_with("--net-delay="):
			result.net_delay = maxf(0.0, arg.get_slice("=", 1).to_float())
		elif arg.begins_with("--start-heist-in="):
			result.start_heist_in = maxf(0.0, arg.get_slice("=", 1).to_float())
		elif arg.begins_with("--restart-after="):
			result.restart_after = maxf(0.0, arg.get_slice("=", 1).to_float())
		elif arg == "--dev-beats-host":
			result.beats_host = true
		elif arg.begins_with("--talk-brain="):
			var b := arg.get_slice("=", 1)
			result.talk_brain = "llama" if b == "llama" else "scripted"  # "auto" (older runs) is scripted now
		elif arg == "--talk-lobby":
			result.talk_lobby = true
			result.one_more_thing = true
			result.start_heist = true
		elif arg == "--dev-orders-host":
			result.orders_host = true
			result.talk_lobby = true
			result.one_more_thing = true
			result.start_heist = true
		elif arg == "--dev-talk-host":
			result.talk_host = true
			result.talk_lobby = true
			result.one_more_thing = true
			result.start_heist = true
		elif arg.begins_with("--challenge="):
			result.challenge = arg.get_slice("=", 1)
		elif arg.begins_with("--dev-ping-after="):
			result.ping_after = maxf(0.0, arg.get_slice("=", 1).to_float())
		elif arg.begins_with("--dev-punch-after="):
			result.punch_after = maxf(0.0, arg.get_slice("=", 1).to_float())
		elif arg.begins_with("--dev-knock-after="):
			result.knock_after = maxf(0.0, arg.get_slice("=", 1).to_float())
		elif arg.begins_with("--dev-sprint-at="):
			result.sprint_at = maxf(0.0, arg.get_slice("=", 1).to_float())
		elif arg == "--dev-carry":
			result.carry = true
		elif arg.begins_with("--dev-limp="):
			result.limp = maxi(0, arg.get_slice("=", 1).to_int())
		elif arg.begins_with("--dev-loose="):
			result.loose = maxi(0, arg.get_slice("=", 1).to_int())
		elif arg == "--steam":
			result.steam = true
		elif arg == "--open-mic":
			result.open_mic = true
		elif arg == "--voice-test":
			result.voice_test = true
		elif arg == "--voice-shout":
			result.voice_test = true
			result.voice_shout = true
		elif arg == "--telemetry":
			result.telemetry = true
		elif arg == "--crash-test":
			result.crash_test = true
		elif arg == "--native-crash-test":
			result.native_crash_test = true
		elif arg == "--demo":
			result.demo = true
		elif arg == "--all-levels":
			result.all_levels = true
		elif arg.begins_with("--join-lobby="):
			result.join_lobby = arg.get_slice("=", 1).to_int()
		elif arg.begins_with("--dev-stt-file="):
			result.stt_file = arg.substr(arg.find("=") + 1)
		elif arg == "--dev-talk-voices":
			result.talk_voices = true
	if result.setpiece_run != "" and result.start_heist_in > 0.0:
		result.start_heist = false  # K35: wait for a joined client, then play the set pieces
	if result.one_more_thing:
		# The Founder's Statue is in the bank; layout 0 and no saboteur unless asked.
		result.level = "bank"
		if result.seed < 0:
			result.seed = 0
		if result.saboteur == NOT_FORCED:
			result.saboteur = -1
	if result.talk_lobby and result.night == "":
		result.night = "none"  # a plain night: nothing rearranges the lobby
	return result


## Reads the dev flags from the command line. Called by the game scene once it is ready.
func apply_dev_args() -> void:
	var args := parse_dev_args(OS.get_cmdline_user_args())
	dev_bot = args.bot
	dev_crouch = args.crouch
	dev_log_positions = args.log
	dev_start_at = args.start_at
	dev_start_yaw = float(args.get("start_yaw", NAN))
	dev_start_pitch = float(args.get("start_pitch", NAN))
	dev_open.assign(args.get("dev_open", []))
	dev_heist_run = args.heist_run
	dev_restraint_run = args.restraint_run
	dev_tools_run = args.tools_run
	dev_assault_run = args.assault_run
	dev_job_run = args.job_run
	dev_route_run = args.route_run
	dev_walk_run = args.walk_run
	ToonKitSkin.enabled = not args.bean_bodies
	dev_setpiece_run = args.setpiece_run
	dev_grand_run = args.grand_run
	dev_vault_route_run = args.vault_route_run
	dev_manual = args.manual
	dev_route_vote = args.route_vote
	dev_stealth_run = args.stealth_run
	dev_one_more_thing = args.one_more_thing
	dev_statue_run = args.statue_run
	dev_cart_run = args.cart_run
	dev_ride_run = args.ride_run
	dev_level = args.level
	dev_difficulty = args.difficulty
	dev_seed = args.seed
	dev_night = args.night
	dev_lemon = args.lemon
	dev_lineup_vote = args.lineup_vote
	dev_end_heist_after = args.end_heist_after
	dev_tutorial = args.tutorial
	dev_tutorial_run = args.tutorial_run
	tutorial_part = args.tutorial_part
	dev_perf = args.perf
	dev_perf_after = args.perf_after
	dev_start_heist = args.start_heist
	dev_start_heist_in = args.start_heist_in
	dev_restart_after = args.restart_after
	dev_ping_after = args.ping_after
	dev_challenge = args.challenge
	dev_punch_after = args.punch_after
	dev_limp = args.limp
	dev_carry = args.carry
	dev_knock_after = args.knock_after
	dev_sprint_at = args.sprint_at
	dev_loose = args.loose
	dev_beats_host = args.beats_host
	dev_talk_brain = args.talk_brain
	dev_talk_lobby = args.talk_lobby
	dev_talk_host = args.talk_host
	dev_orders_host = args.orders_host
	dev_saboteur = args.saboteur
	dev_informant_run = args.informant_run
	if dev_informant_run and dev_saboteur == NOT_FORCED:
		dev_saboteur = 1  # the host is the informant
	dev_net_delay_ms = args.net_delay
	dev_open_mic = args.open_mic
	dev_voice_test = args.voice_test and OS.is_debug_build()
	dev_stt_file = args.stt_file
	dev_talk_voices = args.talk_voices
	dev_voice_shout = args.voice_shout and OS.is_debug_build()
	dev_scenario = args.scenario
	dev_report = args.report
	dev_debug_overlay = args.debug_overlay
	dev_port = args.port if args.port > 0 and args.port < 65536 else DEFAULT_PORT
	dev_shot = args.shot != ""
	if args.shot != "":
		_save_screenshot_later(args.shot, args.shot_at)
	if args.quit_after > 0.0:
		_quit_later(args.quit_after)
	if args.host and args.steam:
		host_steam()
	elif args.host:
		host_game(args.port)
	elif args.join_lobby != 0:
		join_steam_lobby(args.join_lobby)
	elif args.join != "":
		join_game(args.join, args.port)


## Dev: leave the session and quit cleanly after a delay.
func _quit_later(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout
	leave_game()
	get_tree().quit()


## Dev: save a PNG of the window after a few seconds (for automated visual checks).
func _save_screenshot_later(path: String, delay := 4.0) -> void:
	await get_tree().create_timer(delay).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(path)
	print("[dev] screenshot saved: ", path)


func _on_connected_to_server() -> void:
	_in_session = true
	connection_succeeded.emit()
	session_started.emit()


func _on_connection_failed() -> void:
	leave_game()
	connection_failed.emit()


func _on_server_disconnected() -> void:
	if host_end_reason == "":
		host_end_reason = "bye"  # a Steam host's "timeout" (set just before) wins
	leave_game()
	server_disconnected.emit()


# --- Steam (#61) -----------------------------------------------------------------------

func _on_steam_lobby_created(lobby_id: int) -> void:
	steam_lobby_id = lobby_id
	var peer := SteamPeer.new()
	peer.create_host(func() -> Array[int]: return SteamService.lobby_members(steam_lobby_id))
	multiplayer.multiplayer_peer = peer
	transport = "steam"
	_in_session = true
	print("[steam] lobby=%d" % lobby_id)
	session_started.emit()


func _on_steam_lobby_joined(lobby_id: int, ok: bool, reason: String) -> void:
	if not ok:
		print("[steam] join failed: %s" % reason)
		join_failed_reason = reason
		connection_failed.emit()
		return
	steam_lobby_id = lobby_id
	var peer := SteamPeer.new()
	peer.closed_by_host.connect(_on_steam_closed_by_host)
	peer.rejected.connect(func(why: String) -> void:
		join_failed_reason = tr("The host turned us away (%s)") % why
		leave_game()
		connection_failed.emit())
	peer.create_client(SteamService.lobby_owner(lobby_id))
	multiplayer.multiplayer_peer = peer
	transport = "steam"


func _on_steam_closed_by_host(reason: String) -> void:
	host_end_reason = reason
