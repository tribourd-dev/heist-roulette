extends GutTest
## Steam lobbies (#61): create/join/leave, tags, friends' lobbies, invites,
## relay-only, and Network hosting/joining over Steam — against FakeSteam.

const FakeSteam := preload("res://tests/unit/fake_steam.gd")
const SteamServiceScript := preload("res://scripts/autoload/steam_service.gd")

const HOST := 11
const FRIEND := 22

var hub
var host_svc
var friend_svc
var events: Array = []


func _svc(sid: int, name: String):
	var svc = SteamServiceScript.new()
	add_child_autofree(svc)
	svc.use_steam(FakeSteam.new(hub, sid, name))
	svc.ensure_init()
	return svc


func before_each() -> void:
	hub = FakeSteam.Hub.new()
	host_svc = _svc(HOST, "Alice")
	friend_svc = _svc(FRIEND, "Bob")
	events = []
	friend_svc.lobby_joined.connect(func(id: int, ok: bool, reason: String) -> void: events.append(["joined", id, ok, reason]))


func _host_lobby() -> int:
	var made := [0]
	host_svc.lobby_created.connect(func(id: int) -> void: made[0] = id)
	host_svc.create_lobby()
	return made[0]


func test_host_creates_friends_only_lobby_of_4_with_tags() -> void:
	var id := _host_lobby()
	assert_gt(id, 0, "lobby_created fired with an id")
	var lobby: Dictionary = hub.lobbies[id]
	assert_eq(lobby.type, SteamServiceScript.LOBBY_FRIENDS_ONLY)
	assert_eq(lobby.max, Network.MAX_PLAYERS)
	assert_eq(lobby.data.get("game"), "heist_roulette")
	assert_eq(lobby.data.get("version"), str(Network.PROTOCOL_VERSION))
	assert_eq(host_svc.lobby_members(id), [HOST] as Array[int])
	assert_eq(host_svc.lobby_owner(id), HOST)


func test_friend_joins_and_is_a_member() -> void:
	var id := _host_lobby()
	friend_svc.join_lobby(id)
	assert_eq(events, [["joined", id, true, ""]])
	assert_eq(host_svc.lobby_members(id), [HOST, FRIEND] as Array[int])


func test_join_wrong_version_fails_with_message() -> void:
	var id := _host_lobby()
	hub.lobbies[id].data["version"] = "99"
	friend_svc.join_lobby(id)
	assert_eq(events, [["joined", id, false, "Your game version doesn't match the host's"]])
	assert_false(FRIEND in hub.lobbies[id].members, "left the lobby again")


func test_join_a_lobby_from_another_game_fails() -> void:
	var id := _host_lobby()
	hub.lobbies[id].data.erase("game")
	friend_svc.join_lobby(id)
	assert_eq(events, [["joined", id, false, "That isn't a Heist Roulette game"]])


func test_full_lobby_refuses_fifth() -> void:
	var id := _host_lobby()
	for sid in [33, 44, 55]:
		_svc(sid, "P%d" % sid).join_lobby(id)
	friend_svc.join_lobby(id)
	assert_eq(events, [["joined", id, false, "That game is full"]])


func test_friend_lobbies_lists_friends_in_our_app() -> void:
	var id := _host_lobby()
	var stranger_game = FakeSteam.new(hub, 66, "Carol")
	stranger_game.game_app_id = 730  # a friend playing something else
	var list: Array[Dictionary] = friend_svc.friend_lobbies()
	assert_eq(list, [{"lobby_id": id, "steam_id": HOST, "name": "Alice"}] as Array[Dictionary])


func test_invite_opens_overlay_for_the_lobby() -> void:
	var id := _host_lobby()
	host_svc.open_invite_overlay(id)
	assert_eq(hub.users[HOST].invite_dialogs, [id])


func test_overlay_join_request_is_forwarded() -> void:
	var asked := []
	friend_svc.join_requested.connect(func(id: int) -> void: asked.append(id))
	hub.users[FRIEND].join_requested.emit(1234, HOST)
	assert_eq(asked, [1234])


func test_relay_only_on_init() -> void:
	assert_eq(hub.users[HOST].global_config.get(SteamServiceScript.CONFIG_P2P_ICE_ENABLE), 0,
		"direct/ICE routing off: Steam relay only, no IP exposed")


# --- Network over Steam (the autoloads, with fakes swapped in) -----------------------------

func test_parse_steam_flags() -> void:
	assert_true(Network.parse_dev_args(PackedStringArray(["--steam"])).steam)
	assert_eq(Network.parse_dev_args(PackedStringArray(["--join-lobby=123456"])).join_lobby, 123456)
	assert_eq(Network.parse_dev_args(PackedStringArray()).join_lobby, 0)


func test_network_hosts_on_steam() -> void:
	var real = SteamService._steam
	SteamService.use_steam(FakeSteam.new(hub, 77, "Hoster"))
	watch_signals(Network)
	assert_eq(Network.host_steam(), OK)
	assert_eq(Network.transport, "steam")
	assert_signal_emitted(Network, "session_started")
	assert_true(multiplayer.multiplayer_peer is SteamPeer)
	assert_eq(multiplayer.get_unique_id(), 1)
	assert_gt(Network.steam_lobby_id, 0)
	Network.leave_game()
	assert_eq(Network.transport, "enet", "back to the default after leaving")
	assert_false(77 in hub.lobbies.values()[0].members, "left the Steam lobby")
	SteamService.use_steam(real)


func test_network_steam_host_without_steam_fails_cleanly() -> void:
	var real = SteamService._steam
	SteamService.use_steam(null)
	assert_eq(Network.host_steam(), ERR_UNAVAILABLE)
	assert_eq(Network.transport, "enet")
	SteamService.use_steam(real)


func test_host_timeout_reason_reaches_network() -> void:
	# closed_by_host("timeout") must win over server_disconnected's default "bye".
	Network.host_end_reason = ""
	Network._on_steam_closed_by_host("timeout")
	Network._on_server_disconnected()
	assert_eq(Network.host_end_reason, "timeout")
