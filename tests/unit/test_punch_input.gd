extends GutTest
## The punch on the player's side (#332): who may punch (masked, free, empty
## hands, no weapon: LMB stays a weapon's fire), a stagger walks, the punch
## press leaves hold-to-toggle latches alone, and the "{fire} punch" hint.

const PlayerScript := preload("res://scripts/gameplay/player.gd")


func test_can_punch_rules() -> void:
	assert_true(PlayerScript.can_punch(true, false, true, true), "masked, free, empty hands")
	assert_false(PlayerScript.can_punch(false, false, true, true), "hands full")
	assert_false(PlayerScript.can_punch(true, true, true, true), "a weapon in hand: LMB fires it")
	assert_false(PlayerScript.can_punch(true, false, false, true), "caught, tied, held or punched")
	assert_false(PlayerScript.can_punch(true, false, true, false), "unmasked: mask up first")


func test_staggered_walks_only() -> void:
	assert_eq(PlayerScript.punch_speed_cap(true, PlayerScript.SPRINT_SPEED), PlayerScript.WALK_SPEED * 0.5)
	assert_eq(PlayerScript.punch_speed_cap(false, PlayerScript.SPRINT_SPEED), PlayerScript.SPRINT_SPEED)


## Stands in for the heist: a free, masked player with empty hands, and a
## Punches that records the requests.
class PunchStub:
	extends Node
	var aims: Array = []

	@rpc("any_peer", "call_local", "reliable")
	func request_punch(aim: Vector3) -> void:
		aims.append(aim)


class HeistStub:
	extends Node
	var punches := PunchStub.new()

	func _ready() -> void:
		add_child(punches)

	func get_punches():
		return punches

	func can_act(_p: int) -> bool:
		return true

	func is_unmasked(_p: int) -> bool:
		return false

	func is_cuffed(_p: int) -> bool:
		return false

	func carried_item(_p: int):
		return null

	func carried_bag(_p: int):
		return null

	func carried_tool(_p: int) -> String:
		return ""

	func pushing_truck(_p: int) -> bool:
		return false


func _player() -> Node3D:
	var h := HeistStub.new()
	h.add_to_group("heist")
	add_child_autofree(h)
	var p: Node3D = load("res://scenes/player.tscn").instantiate()
	p.name = str(multiplayer.get_unique_id())
	add_child_autofree(p)
	p.set_physics_process(false)  # only the punch path, not the whole controller
	p.set_process(false)
	return p


func test_punch_press_leaves_toggle_latches() -> void:
	var p := _player()
	await wait_process_frames(2)
	p._latched["interact"] = true
	p._latched["take"] = true
	assert_true(p._try_punch(true), "the punch is thrown")
	assert_eq(p._heist.get_punches().aims.size(), 1, "and sent to the host")
	assert_true(p._latched.get("interact", false), "E stays latched")
	assert_true(p._latched.get("take", false), "T stays latched")


func test_the_mitts_keep_the_hosts_cooldown() -> void:
	var p := _player()
	await wait_process_frames(2)
	assert_true(p._try_punch(true))
	assert_false(p._try_punch(true), "inside the cooldown: no swing the host would drop")


func test_a_click_with_the_mouse_free_isnt_a_punch() -> void:
	var p := _player()
	await wait_process_frames(2)
	Network.dev_virtual_capture = false
	var ev := InputEventAction.new()
	ev.action = "fire"
	ev.pressed = true
	p._unhandled_input(ev)
	assert_false(p._punch_queued, "the click that recaptures the mouse doesn't punch")


func test_punch_hint_rules() -> void:
	assert_true("fire" in HudDeclutter.hints({"punchable": true}, {}), "something punchable in reach")
	assert_false("fire" in HudDeclutter.hints({"punchable": false}, {}))
	assert_false("fire" in HudDeclutter.hints({"punchable": true}, {"fire": true}), "dropped once used")
	assert_string_contains(HudDeclutter.hint_text(["fire"] as Array[String]), "punch")
