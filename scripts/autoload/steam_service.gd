extends Node
## Everything Steam (online & voice spec §1–2, #125/#61). The ONLY script that
## touches GodotSteam's `Steam` singleton; everyone else goes through this autoload.
##
## - `available`: GodotSteam is loaded and the Steam client is running. Checking
##   it doesn't start Steam.
## - `ensure_init()`: starts Steam (as app APP_ID) on the first real use (hosting,
##   joining, the lobby list). Starting it at launch would mark you "In-Game" on
##   Steam during every test and headless run. Init also turns direct (ICE)
##   connections off: everything goes through Steam's relay, so no IP is exposed.
## - The `Steam` object is reached through `_steam`, swapped by use_steam() so
##   tests run against tests/unit/fake_steam.gd.
##
## The project must parse and run without GodotSteam (CI, LAN-only setups), so
## nothing names `Steam` directly: Engine.get_singleton("Steam") only.

## Valve's shared test app ("Spacewar") until Heist Roulette has its own App ID.
const APP_ID := 480
## sendMessageToUser flags (Steam networking: k_nSteamNetworkingSend_*).
const SEND_UNRELIABLE_NO_NAGLE := 1  # Unreliable | NoNagle
const SEND_RELIABLE := 8
## k_ESteamNetworkingConfig_P2P_Transport_ICE_Enable; 0 = no direct routes (relay only).
const CONFIG_P2P_ICE_ENABLE := 104
const LOBBY_FRIENDS_ONLY := 1
const FRIEND_FLAG_IMMEDIATE := 4
## EChatRoomEnterResponse
const ENTER_SUCCESS := 1
const ENTER_FULL := 4
## Lobby data that marks a Heist Roulette lobby.
const LOBBY_GAME := "heist_roulette"

signal lobby_created(lobby_id: int)
## ok = false: `reason` is the message to show.
signal lobby_joined(lobby_id: int, ok: bool, reason: String)
## The Steam overlay asked to join a lobby (a friend's "Join game", or an invite).
signal join_requested(lobby_id: int)
signal lobby_members_changed(lobby_id: int)
## A Steam user wants to open a Steam Networking Messages session with us. Steam
## drops their messages until someone calls accept_session() (SteamPeer decides).
signal session_requested(steam_id: int)

var available := false
var unavailable_reason := ""

var _steam: Object = null
var _initialised := false

## GodotSteam signal -> our handler, connected whenever a Steam object is set.
var _wiring := {
	"network_messages_session_request": _on_session_request,
	"lobby_created": _on_lobby_created,
	"lobby_joined": _on_lobby_joined,
	"join_requested": _on_join_requested,
	"lobby_chat_update": _on_lobby_chat_update,
}


func _ready() -> void:
	use_steam(Engine.get_singleton("Steam") if Engine.has_singleton("Steam") else null)


## Use `api` as the Steam object (the real singleton, a fake, or null for none).
func use_steam(api: Object) -> void:
	_wire(false)
	_steam = api
	_initialised = false
	_refresh_availability()
	_wire(true)


## Start Steam if it isn't yet. Returns whether Steam is usable.
func ensure_init() -> bool:
	if _initialised:
		return true
	if not available:
		return false
	var result: Dictionary = _steam.steamInitEx(APP_ID, false)
	if int(result.get("status", -1)) != 0:
		available = false
		unavailable_reason = tr("Steam didn't start: %s") % result.get("verbal", "unknown error")  # i18n-ignore (Steam's own text)
		return false
	_steam.setGlobalConfigValueInt32(CONFIG_P2P_ICE_ENABLE, 0)  # relay only
	_initialised = true
	return true


func _process(_delta: float) -> void:
	if _initialised:
		_steam.run_callbacks()


## One line for the main menu.
func status_line() -> String:
	return tr("Steam: ready") if available else tr("Steam: off — %s") % unavailable_reason


# --- Identity -------------------------------------------------------------------------

func my_steam_id() -> int:
	return _steam.getSteamID() if ensure_init() else 0


func persona_name(steam_id: int) -> String:
	if not ensure_init():
		return ""
	if steam_id == _steam.getSteamID():
		return _steam.getPersonaName()
	return _steam.getFriendPersonaName(steam_id)


## Open our store page in the Steam overlay. Returns false without Steam.
func open_store_page() -> bool:
	if not ensure_init():
		return false
	_steam.activateGameOverlayToStore(APP_ID, 0)
	return true


# --- Achievements (#90) ------------------------------------------------------------------

## Unlock achievement `api_name` on Steam and store it. Does nothing without
## Steam (it's already saved in the profile, and sync_achievements() catches up).
## Returns whether Steam took it.
func unlock_achievement(api_name: String) -> bool:
	if not ensure_init():
		return false
	var ok: bool = _steam.setAchievement(api_name)
	_steam.storeStats()
	return ok


## Push every achievement in `ids` (the profile's) to Steam, e.g. ones earned
## while Steam was off. Returns how many Steam accepted.
func sync_achievements(ids: Array) -> int:
	if not ensure_init():
		return 0
	var n := 0
	for id in ids:
		if _steam.setAchievement(str(id)):
			n += 1
	_steam.storeStats()
	return n


# --- Lobbies (#61) ----------------------------------------------------------------------

## Create a friends-only lobby for MAX_PLAYERS; lobby_created(id) follows.
func create_lobby() -> void:
	if ensure_init():
		_steam.createLobby(LOBBY_FRIENDS_ONLY, Network.MAX_PLAYERS)


## Join a lobby; lobby_joined(id, ok, reason) follows.
func join_lobby(lobby_id: int) -> void:
	if ensure_init():
		_steam.joinLobby(lobby_id)
	else:
		lobby_joined.emit(lobby_id, false, status_line())


func leave_lobby(lobby_id: int) -> void:
	if lobby_id != 0 and ensure_init():
		_steam.leaveLobby(lobby_id)


func lobby_members(lobby_id: int) -> Array[int]:
	var out: Array[int] = []
	if ensure_init():
		for i in _steam.getNumLobbyMembers(lobby_id):
			out.append(_steam.getLobbyMemberByIndex(lobby_id, i))
	return out


func lobby_owner(lobby_id: int) -> int:
	return _steam.getLobbyOwner(lobby_id) if ensure_init() else 0


## Friends who are in a lobby of our app: [{lobby_id, steam_id, name}, ...].
## (Steam's lobby list doesn't return friends-only lobbies, so we ask each friend
## what they're playing. The game/version tags are checked when joining.)
func friend_lobbies() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if not ensure_init():
		return out
	for i in _steam.getFriendCount(FRIEND_FLAG_IMMEDIATE):
		var friend: int = _steam.getFriendByIndex(i, FRIEND_FLAG_IMMEDIATE)
		var game: Dictionary = _steam.getFriendGamePlayed(friend)
		if int(game.get("id", 0)) == APP_ID and int(game.get("lobby", 0)) != 0:
			out.append({"lobby_id": int(game.lobby), "steam_id": friend, "name": _steam.getFriendPersonaName(friend)})
	return out


## Open the Steam overlay's "invite friends" dialog for our lobby.
## Running on a Steam Deck? (False without Steam.)
func on_deck() -> bool:
	return available and ensure_init() and bool(_steam.isSteamRunningOnSteamDeck())


## Steam's floating on-screen keyboard over `rect` (screen pixels), for typing
## with a gamepad on a Deck or in Big Picture. Returns false if Steam can't show it.
func show_keyboard(rect: Rect2) -> bool:
	if not available or not ensure_init():
		return false
	# 0 = k_EFloatingGamepadTextInputModeModeSingleLine
	return bool(_steam.showFloatingGamepadTextInput(0, int(rect.position.x), int(rect.position.y),
		int(rect.size.x), int(rect.size.y)))


func open_invite_overlay(lobby_id: int) -> void:
	if ensure_init():
		_steam.activateGameOverlayInviteDialog(lobby_id)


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


# --- Voice (Steam Voice; used by voice.gd, #127/#62) ----------------------------------------

## EVoiceResult values we look at.
const VOICE_OK := 0
const VOICE_NO_DATA := 3
const VOICE_BUFFER_TOO_SMALL := 4

var _recording := false


## Start or stop the microphone. Steam does the noise suppression and gain.
## Also tells Steam we're talking in game, so its own friends-chat voice stays out.
func set_voice_recording(on: bool) -> void:
	if on == _recording or not ensure_init():
		return
	_recording = on
	if on:
		_steam.startVoiceRecording()
	else:
		_steam.stopVoiceRecording()
	_steam.setInGameVoiceSpeaking(_steam.getSteamID(), on)


func is_recording() -> bool:
	return _recording


## The compressed voice captured since the last call (empty if none).
func read_voice(max_bytes: int) -> PackedByteArray:
	if not ensure_init():
		return PackedByteArray()
	var r: Dictionary = _steam.getVoice(max_bytes)
	if int(r.get("result", -1)) != VOICE_OK:
		return PackedByteArray()
	var buf: PackedByteArray = r.get("buffer", PackedByteArray())
	return buf.slice(0, int(r.get("size", buf.size())))


## The sample rate Steam's decoder works best at (0 without Steam).
func voice_sample_rate() -> int:
	return int(_steam.getVoiceOptimalSampleRate()) if ensure_init() else 0


## Decompress a voice packet to 16-bit mono PCM at `rate` (empty on failure).
## Grows the output buffer once if Steam says it's too small.
func decompress_voice(data: PackedByteArray, rate: int) -> PackedByteArray:
	if data.is_empty() or not ensure_init():
		return PackedByteArray()
	var size := maxi(rate, 11025)  # half a second of 16-bit audio
	for _attempt in 2:
		var r: Dictionary = _steam.decompressVoice(data, rate, size)
		var result := int(r.get("result", -1))
		if result == VOICE_OK:
			var pcm: PackedByteArray = r.get("uncompressed", PackedByteArray())
			return pcm.slice(0, int(r.get("size", pcm.size())))
		if result != VOICE_BUFFER_TOO_SMALL:
			break
		size *= 4
	return PackedByteArray()


# --- Steam callbacks ------------------------------------------------------------------------

func _on_session_request(steam_id: int) -> void:
	session_requested.emit(steam_id)


func _on_lobby_created(result: int, lobby_id: int) -> void:
	if result != 1:
		return
	_steam.setLobbyData(lobby_id, "game", LOBBY_GAME)
	_steam.setLobbyData(lobby_id, "version", str(Network.PROTOCOL_VERSION))
	lobby_created.emit(lobby_id)


func _on_lobby_joined(lobby_id: int, _permissions: int, _locked: bool, response: int) -> void:
	if _steam.getLobbyOwner(lobby_id) == _steam.getSteamID():
		return  # our own lobby, just created
	var reason := join_failure(response, _steam.getLobbyData(lobby_id, "game"), _steam.getLobbyData(lobby_id, "version"))
	if reason != "" and response == ENTER_SUCCESS:
		_steam.leaveLobby(lobby_id)
	lobby_joined.emit(lobby_id, reason == "", reason)


func _on_join_requested(lobby_id: int, _steam_id: int) -> void:
	join_requested.emit(lobby_id)


func _on_lobby_chat_update(lobby_id: int, _changed: int, _making_change: int, _state: int) -> void:
	lobby_members_changed.emit(lobby_id)


## Pure: why joining failed ("" = it worked), from Steam's response and the lobby's tags.
static func join_failure(response: int, game: String, version: String) -> String:
	if response == ENTER_FULL:
		return I18n.t("That game is full")
	if response != ENTER_SUCCESS:
		return I18n.t("Couldn't join that game (it may have ended)")
	if game != LOBBY_GAME:
		return I18n.t("That isn't a Heist Roulette game")
	if version != str(Network.PROTOCOL_VERSION):
		return I18n.t("Your game version doesn't match the host's")
	return ""


# --- Internals ---------------------------------------------------------------------------

func _wire(on: bool) -> void:
	if _steam == null:
		return
	for sig: String in _wiring:
		if not _steam.has_signal(sig):
			continue
		var handler: Callable = _wiring[sig]
		if on and not _steam.is_connected(sig, handler):
			_steam.connect(sig, handler)
		elif not on and _steam.is_connected(sig, handler):
			_steam.disconnect(sig, handler)


func _refresh_availability() -> void:
	if _steam == null:
		available = false
		unavailable_reason = tr("GodotSteam isn't loaded")
	elif not _steam.isSteamRunning():
		available = false
		unavailable_reason = tr("Steam isn't running")
	else:
		available = true
		unavailable_reason = ""
