extends GutTest
## Steam names everywhere (#128): one rule, Network.resolve_name(), used by
## Network.display_name() and so by every place a player is named.

const PlayerScript := preload("res://scripts/gameplay/player.gd")

const HOST_SID := 11
const BOB_SID := 22
const BOB := 123456789


func _persona(names: Dictionary) -> Callable:
	return func(sid: int) -> String: return names.get(sid, "")


func test_lan_names_unchanged() -> void:
	assert_eq(Network.lan_name(1), "Host")
	assert_eq(Network.lan_name(BOB), "Crew 789")
	assert_eq(Network.resolve_name(BOB, {}, _persona({}), {}), "Crew 789", "no Steam map: LAN rule")
	assert_eq(PlayerScript.name_for(1), "Host", "player.gd still names the host")


func test_steam_persona_names() -> void:
	var map := {HOST_SID: 1, BOB_SID: BOB}
	var names := _persona({HOST_SID: "Alice", BOB_SID: "Bob"})
	assert_eq(Network.resolve_name(1, map, names, {}), "Alice")
	assert_eq(Network.resolve_name(BOB, map, names, {}), "Bob")


func test_long_and_emoji_names_truncate_to_16() -> void:
	assert_eq(Network.short_name("ABCDEFGHIJKLMNOPQRST"), "ABCDEFGHIJKLMNO…")
	assert_eq(Network.short_name("ABCDEFGHIJKLMNOP"), "ABCDEFGHIJKLMNOP", "exactly 16 stays")
	var emoji := "😀".repeat(20)
	var cut := Network.short_name(emoji)
	assert_eq(cut.length(), 16)
	assert_true(cut.ends_with("…"))
	assert_eq(Network.resolve_name(BOB, {BOB_SID: BOB}, _persona({BOB_SID: "x".repeat(40)}), {}).length(), 16)


func test_left_peer_still_named() -> void:
	var cache := {}
	var names := _persona({BOB_SID: "Bob"})
	assert_eq(Network.resolve_name(BOB, {BOB_SID: BOB}, names, cache), "Bob")
	# Bob left: he's no longer in the map, but the reveal still names him.
	assert_eq(Network.resolve_name(BOB, {}, names, cache), "Bob")


func test_empty_persona_falls_back_to_crew_n() -> void:
	assert_eq(Network.resolve_name(BOB, {BOB_SID: BOB}, _persona({BOB_SID: ""}), {}), "Crew 789")
	assert_eq(Network.resolve_name(1, {HOST_SID: 1}, _persona({HOST_SID: "   "}), {}), "Host", "blank counts as empty")


func test_display_name_on_lan_session() -> void:
	assert_eq(Network.transport, "enet")
	assert_eq(Network.display_name(1), "Host")
	assert_eq(Network.display_name(BOB), "Crew 789")
