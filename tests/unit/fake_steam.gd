extends RefCounted
## An in-memory stand-in for the parts of GodotSteam's `Steam` singleton that
## SteamService uses (method names and signatures match GodotSteam 4.24), so CI
## can test Steam logic without Steam (online & voice spec §7).
##
## Several fakes share a Hub, one per simulated Steam user: messages sent with
## sendMessageToUser land in the receiver's inbox.

## Like GodotSteam's: someone wants to start a Steam Networking Messages session.
signal network_messages_session_request(remote_steam_id: int)


class Hub:
	extends RefCounted
	var users := {}  # steam id -> fake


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
