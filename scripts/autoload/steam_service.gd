extends Node
## Everything Steam (online & voice spec §1, #125). The ONLY script that touches
## GodotSteam's `Steam` singleton; everyone else goes through this autoload.
##
## - `available`: GodotSteam is loaded and the Steam client is running. Checking
##   it doesn't start Steam.
## - `ensure_init()`: starts Steam (as app APP_ID) on the first real use (hosting,
##   joining, the lobby list). Starting it at launch would mark you "In-Game" on
##   Steam during every test and headless run.
## - The `Steam` object is reached through `_steam`, swapped by use_steam() so
##   tests run against tests/unit/fake_steam.gd.
##
## The project must parse and run without GodotSteam (CI, LAN-only setups), so
## nothing names `Steam` directly: Engine.get_singleton("Steam") only.

## Valve's shared test app ("Spacewar") until Heist Roulette has its own App ID.
const APP_ID := 480
## sendMessageToUser flags (Steam networking: k_nSteamNetworkingSend_*). Every
## send is relayed through Steam Datagram Relay; we never connect by IP.
const SEND_UNRELIABLE_NO_NAGLE := 1  # Unreliable | NoNagle
const SEND_RELIABLE := 8

signal lobby_created(lobby_id: int)
signal lobby_joined(lobby_id: int, ok: bool, reason: String)
signal join_requested(lobby_id: int)
signal lobby_members_changed(lobby_id: int)
## A Steam user wants to open a Steam Networking Messages session with us. Steam
## drops their messages until someone calls accept_session() (SteamPeer decides).
signal session_requested(steam_id: int)

var available := false
var unavailable_reason := ""

var _steam: Object = null
var _initialised := false


func _ready() -> void:
	use_steam(Engine.get_singleton("Steam") if Engine.has_singleton("Steam") else null)


## Use `api` as the Steam object (the real singleton, a fake, or null for none).
func use_steam(api: Object) -> void:
	if _steam != null and _steam.has_signal("network_messages_session_request") 			and _steam.is_connected("network_messages_session_request", _on_session_request):
		_steam.disconnect("network_messages_session_request", _on_session_request)
	_steam = api
	_initialised = false
	_refresh_availability()
	if _steam != null and _steam.has_signal("network_messages_session_request"):
		_steam.connect("network_messages_session_request", _on_session_request)


## Start Steam if it isn't yet. Returns whether Steam is usable.
func ensure_init() -> bool:
	if _initialised:
		return true
	if not available:
		return false
	var result: Dictionary = _steam.steamInitEx(APP_ID, false)
	if int(result.get("status", -1)) != 0:
		available = false
		unavailable_reason = "Steam didn't start: %s" % result.get("verbal", "unknown error")
		return false
	_initialised = true
	return true


func _process(_delta: float) -> void:
	if _initialised:
		_steam.run_callbacks()


## One line for the main menu.
func status_line() -> String:
	return "Steam: ready" if available else "Steam: off — " + unavailable_reason


# --- Identity -------------------------------------------------------------------------

func my_steam_id() -> int:
	return _steam.getSteamID() if ensure_init() else 0


func persona_name(steam_id: int) -> String:
	if not ensure_init():
		return ""
	if steam_id == _steam.getSteamID():
		return _steam.getPersonaName()
	return _steam.getFriendPersonaName(steam_id)


# --- Messages (Steam Networking Messages; used by SteamPeer, #126) ---------------------

## Send `data` to `steam_id` on `channel`, relayed through Steam.
func send_message(steam_id: int, data: PackedByteArray, channel: int, reliable: bool) -> void:
	if not ensure_init():
		return
	_steam.sendMessageToUser(steam_id, data, SEND_RELIABLE if reliable else SEND_UNRELIABLE_NO_NAGLE, channel)


## Up to `max_count` messages waiting on `channel`: [{steam_id, data}, ...].
func receive_messages(channel: int, max_count: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if not ensure_init():
		return out
	for m in _steam.receiveMessagesOnChannel(channel, max_count):
		out.append({"steam_id": int(m.get("identity", 0)), "data": m.get("payload", PackedByteArray())})
	return out


## Let `steam_id`'s messages through (answer to session_requested).
func accept_session(steam_id: int) -> void:
	if ensure_init():
		_steam.acceptSessionWithUser(steam_id)


# --- Internals ---------------------------------------------------------------------------

func _on_session_request(steam_id: int) -> void:
	session_requested.emit(steam_id)



func _refresh_availability() -> void:
	if _steam == null:
		available = false
		unavailable_reason = "GodotSteam isn't loaded"
	elif not _steam.isSteamRunning():
		available = false
		unavailable_reason = "Steam isn't running"
	else:
		available = true
		unavailable_reason = ""

