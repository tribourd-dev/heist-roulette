extends GutTest
## SteamService (#125): availability, lazy init, names, messages — against FakeSteam.

const FakeSteam := preload("res://tests/unit/fake_steam.gd")
const SteamServiceScript := preload("res://scripts/autoload/steam_service.gd")

var hub
var svc


func before_each() -> void:
	hub = FakeSteam.Hub.new()
	svc = SteamServiceScript.new()
	add_child_autofree(svc)


func _with_fake(id := 76561190000000001, name := "Alice"):
	var fake = FakeSteam.new(hub, id, name)
	svc.use_steam(fake)
	return fake


func test_unavailable_without_extension() -> void:
	svc.use_steam(null)
	assert_false(svc.available)
	assert_string_contains(svc.unavailable_reason, "GodotSteam")


func test_unavailable_when_steam_client_not_running() -> void:
	var fake = FakeSteam.new(hub, 1, "A")
	fake.running = false
	svc.use_steam(fake)
	assert_false(svc.available)
	assert_string_contains(svc.unavailable_reason, "Steam isn't running")


func test_available_with_fake_but_not_initialised_yet() -> void:
	var fake = _with_fake()
	assert_true(svc.available)
	assert_eq(fake.init_calls, [], "no Steam start-up until first real use")


func test_ensure_init_starts_steam_once_with_app_480() -> void:
	var fake = _with_fake()
	assert_true(svc.ensure_init())
	assert_true(svc.ensure_init())
	assert_eq(fake.init_calls, [[480, false]], "initialised once, as app 480")


func test_init_failure_gives_reason() -> void:
	var fake = _with_fake()
	fake.init_result = {"status": 2, "verbal": "No Steam client found"}
	assert_false(svc.ensure_init())
	assert_false(svc.available)
	assert_string_contains(svc.unavailable_reason, "No Steam client found")


func test_names_from_fake() -> void:
	_with_fake(11, "Alice")
	FakeSteam.new(hub, 22, "Bob")
	svc.ensure_init()
	assert_eq(svc.my_steam_id(), 11)
	assert_eq(svc.persona_name(11), "Alice")
	assert_eq(svc.persona_name(22), "Bob")


func test_messages_round_trip_between_two_fakes() -> void:
	_with_fake(11, "Alice")
	var bob_svc = SteamServiceScript.new()
	add_child_autofree(bob_svc)
	bob_svc.use_steam(FakeSteam.new(hub, 22, "Bob"))
	svc.ensure_init()
	bob_svc.ensure_init()
	svc.send_message(22, PackedByteArray([1, 2, 3]), 2, true)
	var got: Array[Dictionary] = bob_svc.receive_messages(2, 10)
	assert_eq(got, [{"steam_id": 11, "data": PackedByteArray([1, 2, 3])}] as Array[Dictionary])
	assert_eq(bob_svc.receive_messages(2, 10), [] as Array[Dictionary], "drained")


func test_send_uses_reliable_and_unreliable_flags() -> void:
	var fake = _with_fake(11)
	FakeSteam.new(hub, 22, "Bob")
	svc.ensure_init()
	svc.send_message(22, PackedByteArray([1]), 1, true)
	svc.send_message(22, PackedByteArray([2]), 1, false)
	assert_eq(fake.sent[0].flags, SteamServiceScript.SEND_RELIABLE)
	assert_eq(fake.sent[1].flags, SteamServiceScript.SEND_UNRELIABLE_NO_NAGLE)


func test_nothing_outside_steam_service_names_the_steam_singleton() -> void:
	# The project must parse and run without GodotSteam loaded (spec anti-goal).
	var offenders := []
	for path in _gd_files("res://scripts"):
		if path.ends_with("steam_service.gd"):
			continue
		var text := FileAccess.get_file_as_string(path)
		var re := RegEx.create_from_string("(?<![A-Za-z_])Steam\\.[A-Za-z_]")  # a call, not "...on Steam."
		if re.search(text) != null:
			offenders.append(path)
	assert_eq(offenders, [], "only SteamService may use Steam.*")


func _gd_files(dir: String) -> Array:
	var out := []
	for f in DirAccess.get_files_at(dir):
		if f.ends_with(".gd"):
			out.append(dir.path_join(f))
	for d in DirAccess.get_directories_at(dir):
		out.append_array(_gd_files(dir.path_join(d)))
	return out


func test_status_line_for_the_menu() -> void:
	svc.use_steam(null)
	assert_eq(svc.status_line(), "Steam: off — GodotSteam isn't loaded")
	_with_fake()
	assert_eq(svc.status_line(), "Steam: ready")


# --- Steam Deck helpers (#97) ---------------------------------------------------------------

func test_on_screen_keyboard_over_the_field() -> void:
	var fake = _with_fake()
	assert_true(svc.show_keyboard(Rect2(100, 200, 300, 40)))
	assert_eq(fake.keyboards, [[0, 100, 200, 300, 40]])


func test_no_keyboard_without_steam() -> void:
	svc.use_steam(null)
	assert_false(svc.show_keyboard(Rect2(0, 0, 10, 10)))


func test_on_deck() -> void:
	var fake = _with_fake()
	assert_false(svc.on_deck())
	fake.deck = true
	assert_true(svc.on_deck())
