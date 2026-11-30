extends RefCounted
## An in-memory stand-in for the parts of GodotSteam's `Steam` singleton that
## SteamService uses (method names and signatures match GodotSteam 4.24), so CI
## can test Steam logic without Steam (online & voice spec §7).
##
## Several fakes share a Hub, one per simulated Steam user: messages sent with
## sendMessageToUser land in the receiver's inbox.
# Method names mirror the GodotSteam API, so the naming rule is off here.
# gdlint: disable=function-name

## Like GodotSteam's: someone wants to start a Steam Networking Messages session.
signal network_messages_session_request(remote_steam_id: int)
## Like GodotSteam's lobby callbacks (fired immediately here, not on a later frame).
signal lobby_created(connect: int, lobby_id: int)
signal lobby_joined(lobby: int, permissions: int, locked: bool, response: int)
## The Steam overlay: a friend's "Join game" or an accepted invite.
signal join_requested(lobby_id: int, steam_id: int)


class Hub:
	extends RefCounted
	var users := {}  # steam id -> fake
	## lobby id -> {owner, members: Array[int], data: {}, max, type}
	var lobbies := {}
	var next_lobby := 109775240000000001


var hub: Hub
var steam_id := 0
var persona := ""
var running := true
## What steamInitEx returns: status 0 = OK.
var init_result := {"status": 0, "verbal": "Steamworks active."}
var init_calls: Array = []  # [app_id, embed_callbacks] per call
var friend_names := {}  # steam id -> name
var inbox := {}  # channel -> Array[Dictionary]
var sent: Array = []  # every sendMessageToUser call, for assertions
var accepted: Array = []  # acceptSessionWithUser calls
var invite_dialogs: Array = []  # activateGameOverlayInviteDialog calls
var global_config := {}  # setGlobalConfigValueInt32 calls
var achievements := {}  # api name -> true (setAchievement)
var store_calls := 0
## Achievement names Steamworks knows (setAchievement fails for others); empty = all.
var known_achievements: Array = []
## The app this user is playing (getFriendGamePlayed): ours unless a test says otherwise.
var game_app_id := 480
var current_lobby := 0


func _init(the_hub: Hub, id: int, name := "Player") -> void:
	hub = the_hub
	steam_id = id
	persona = name
	hub.users[id] = self


func isSteamRunning() -> bool:
	return running


func steamInitEx(app_id: int, embed_callbacks: bool) -> Dictionary:
	init_calls.append([app_id, embed_callbacks])
	return init_result


func run_callbacks() -> void:
	pass


func getSteamID() -> int:
	return steam_id


func getPersonaName() -> String:
	return persona


func getFriendPersonaName(id: int) -> String:
	if hub.users.has(id):
		return hub.users[id].persona
	return friend_names.get(id, "")


## Returns 1 (k_EResultOK) or 3 (k_EResultNoConnection) like Steam.
func sendMessageToUser(remote_steam_id: int, data: PackedByteArray, flags: int, channel: int) -> int:
	sent.append({"to": remote_steam_id, "data": data, "flags": flags, "channel": channel})
	if not hub.users.has(remote_steam_id):
		return 3
	var other = hub.users[remote_steam_id]
	if not other.inbox.has(channel):
		other.inbox[channel] = []
	other.inbox[channel].append({"payload": data, "identity": steam_id, "channel": channel})
	return 1


func receiveMessagesOnChannel(channel: int, max_messages: int) -> Array:
	var q: Array = inbox.get(channel, [])
	var out := q.slice(0, max_messages)
	inbox[channel] = q.slice(max_messages)
	return out


func acceptSessionWithUser(remote_steam_id: int) -> bool:
	accepted.append(remote_steam_id)
	return true


func setAchievement(name: String) -> bool:
	if not known_achievements.is_empty() and not name in known_achievements:
		return false
	achievements[name] = true
	return true


func getAchievement(name: String) -> Dictionary:
	return {"ret": true, "achieved": achievements.get(name, false)}


var store_overlays: Array = []


func activateGameOverlayToStore(app_id: int, flag: int) -> void:
	store_overlays.append([app_id, flag])


func storeStats() -> bool:
	store_calls += 1
	return true


func setGlobalConfigValueInt32(config: int, value: int) -> bool:
	global_config[config] = value
	return true


func createLobby(lobby_type: int, max_members: int) -> void:
	var id: int = hub.next_lobby
	hub.next_lobby += 1
	hub.lobbies[id] = {"owner": steam_id, "members": [steam_id], "data": {}, "max": max_members, "type": lobby_type}
	current_lobby = id
	lobby_created.emit(1, id)


## Responses like Steam's EChatRoomEnterResponse: 1 success, 2 doesn't exist, 4 full.
func joinLobby(lobby_id: int) -> void:
	if not hub.lobbies.has(lobby_id):
		lobby_joined.emit(lobby_id, 0, false, 2)
		return
	var lobby: Dictionary = hub.lobbies[lobby_id]
	if lobby.members.size() >= lobby.max:
		lobby_joined.emit(lobby_id, 0, false, 4)
		return
	lobby.members.append(steam_id)
	current_lobby = lobby_id
	lobby_joined.emit(lobby_id, 0, false, 1)


func leaveLobby(lobby_id: int) -> void:
	if hub.lobbies.has(lobby_id):
		hub.lobbies[lobby_id].members.erase(steam_id)
	if current_lobby == lobby_id:
		current_lobby = 0


func setLobbyData(lobby_id: int, key: String, value: String) -> bool:
	hub.lobbies[lobby_id].data[key] = value
	return true


func getLobbyData(lobby_id: int, key: String) -> String:
	return hub.lobbies.get(lobby_id, {}).get("data", {}).get(key, "")


func getNumLobbyMembers(lobby_id: int) -> int:
	return hub.lobbies.get(lobby_id, {}).get("members", []).size()


func getLobbyMemberByIndex(lobby_id: int, member: int) -> int:
	return hub.lobbies[lobby_id].members[member]


func getLobbyOwner(lobby_id: int) -> int:
	return hub.lobbies.get(lobby_id, {}).get("owner", 0)


var keyboards: Array = []  # showFloatingGamepadTextInput calls: [mode, x, y, w, h]
var deck := false


func showFloatingGamepadTextInput(mode: int, x: int, y: int, w: int, h: int) -> bool:
	keyboards.append([mode, x, y, w, h])
	return true


func isSteamRunningOnSteamDeck() -> bool:
	return deck


func activateGameOverlayInviteDialog(lobby_id: int) -> void:
	invite_dialogs.append(lobby_id)


## Everyone else on the hub is a friend.
func getFriendCount(_flags: int) -> int:
	return hub.users.size() - 1


func getFriendByIndex(index: int, _flags: int) -> int:
	return hub.users.keys().filter(func(id: int) -> bool: return id != steam_id)[index]


func getFriendGamePlayed(id: int) -> Dictionary:
	var other = hub.users.get(id)
	if other == null:
		return {}
	return {"id": other.game_app_id, "lobby": other.current_lobby}


# --- Voice -----------------------------------------------------------------------------------
# The fake's "codec" is no codec: what you queue with queue_voice() comes out of
# getVoice, and decompressVoice hands the bytes back as PCM.

var recording := false
var speaking_calls: Array = []  # setInGameVoiceSpeaking calls: [steam_id, speaking]
var voice_out: Array = []  # PackedByteArray chunks waiting for getVoice
var optimal_rate := 24000
## Force decompressVoice to say "buffer too small" for buffers under this size.
var decompress_min_buffer := 0


func startVoiceRecording() -> void:
	recording = true


func stopVoiceRecording() -> void:
	recording = false


func setInGameVoiceSpeaking(id: int, speaking: bool) -> void:
	speaking_calls.append([id, speaking])


func queue_voice(data: PackedByteArray) -> void:
	voice_out.append(data)


## Like GodotSteam: {result, buffer, size}; 2 = not recording, 3 = no data.
func getVoice(buffer_size: int = 1024) -> Dictionary:
	if not recording:
		return {"result": 2, "buffer": PackedByteArray(), "size": 0}
	if voice_out.is_empty():
		return {"result": 3, "buffer": PackedByteArray(), "size": 0}
	var d: PackedByteArray = voice_out.pop_front()
	d = d.slice(0, buffer_size)
	return {"result": 0, "buffer": d, "size": d.size()}


func getVoiceOptimalSampleRate() -> int:
	return optimal_rate


## Like GodotSteam: {result, size, uncompressed}, the buffer padded to buffer_size.
func decompressVoice(voice_data: PackedByteArray, _sample_rate: int = 11025, buffer_size: int = 20480) -> Dictionary:
	if buffer_size < decompress_min_buffer:
		return {"result": 4, "size": 0, "uncompressed": PackedByteArray()}
	var out := voice_data.duplicate()
	var n := out.size()
	out.resize(maxi(n, buffer_size))
	return {"result": 0, "size": n, "uncompressed": out}
