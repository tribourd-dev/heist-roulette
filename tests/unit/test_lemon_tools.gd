extends GutTest
## A lemon tool each run (#336; spec docs/superpowers/specs/2026-12-01-lemon-tool-design.md):
## one tool on the van's rack misbehaves, picked by the layout seed (none on
## seed 0), with a sticker. Lockpicks snap on the third miss (a spare comes
## back), the laptop blue-screens until smacked, the bolt cutters squeak, the
## drill sticks at full heat. None of it can soft-lock a heist.

const HeistScript := preload("res://scripts/gameplay/heist.gd")


class FakePlayer extends Node3D:
	var gait := 0
	var net_position := Vector3.ZERO

	func respawn(pos: Vector3, _yaw := 0.0) -> void:
		global_position = pos


var heist
var me: FakePlayer
var lt: LemonTools


func before_each() -> void:
	heist = HeistScript.new()
	add_child_autofree(heist)
	heist.players_root = Node3D.new()
	add_child_autofree(heist.players_root)
	me = FakePlayer.new()
	me.name = str(multiplayer.get_unique_id())
	heist.players_root.add_child(me)
	heist.reset_state()
	heist.start_heist()
	for g in heist._guards:
		g.process_mode = Node.PROCESS_MODE_DISABLED
		g.global_position = Vector3(-14, 0, -20)
	lt = heist.get_lemons()
	me.global_position = Vector3(0, 0.1, 6)


func after_each() -> void:
	Network.dev_lemon = ""


func _id() -> int:
	return me.name.to_int()


func _tool(id: String) -> Node3D:
	for t in heist.get_tools():
		if t.tool_id == id:
			return t
	return null


# --- The pick -----------------------------------------------------------------

func test_no_lemon_on_seed_zero() -> void:
	assert_eq(LemonTools.pick(0, ["drill", "laptop", "lockpicks", "bolt_cutters"]), "")


func test_the_pick_is_seeded_and_only_from_the_van() -> void:
	var have := ["drill", "laptop", "lockpicks", "bolt_cutters", "pistol"]
	var seen := {}
	for s in range(1, 60):
		var a := LemonTools.pick(s, have)
		assert_eq(a, LemonTools.pick(s, have), "the same seed, the same lemon")
		assert_true(a in LemonTools.LEMONS, a)
		seen[a] = true
	assert_eq(seen.size(), LemonTools.LEMONS.size(), "every lemon turns up across seeds")
	assert_eq(LemonTools.pick(7, ["pistol", "laptop"]), "laptop", "only what the van carries")
	assert_eq(LemonTools.pick(7, ["pistol"]), "")


func test_the_dev_flag_forces_one() -> void:
	Network.dev_lemon = "drill"
	lt.choose()
	assert_eq(lt.lemon, "drill")
	Network.dev_lemon = "none"
	lt.choose()
	assert_eq(lt.lemon, "")


func test_the_sticker_and_the_prompt() -> void:
	Network.dev_lemon = "lockpicks"
	lt.choose()
	await wait_process_frames(2)
	assert_not_null(_tool("lockpicks").get_node_or_null(LemonTools.STICKER), "a sticker on the lemon")
	assert_null(_tool("drill").get_node_or_null(LemonTools.STICKER), "not on the others")
	assert_string_contains(_tool("lockpicks").describe(), "lemon")


# --- Lockpicks ---------------------------------------------------------------------

func test_snaps_on_the_third_miss() -> void:
	assert_false(LemonTools.snaps(2))
	assert_true(LemonTools.snaps(3))


func test_lemon_picks_snap_and_a_spare_comes_back() -> void:
	Network.dev_lemon = "lockpicks"
	lt.choose()
	var picks := _tool("lockpicks")
	picks.carried_by = _id()
	for i in 3:
		lt.miss(_id())
	assert_eq(heist.carried_tool(_id()), "", "snapped out of your hands")
	assert_false(picks.visible, "gone")
	assert_eq(lt.lemon, "", "the spare isn't a lemon")
	lt.tick(LemonTools.SPARE_TIME + 0.1)
	assert_true(picks.visible, "a spare set on the rack")
	assert_lt(picks.position.distance_to(picks.home), 0.01)


func test_misses_with_plain_picks_do_nothing() -> void:
	Network.dev_lemon = "drill"
	lt.choose()
	_tool("lockpicks").carried_by = _id()
	for i in 5:
		lt.miss(_id())
	assert_eq(heist.carried_tool(_id()), "lockpicks")


# --- Laptop ---------------------------------------------------------------------

func test_the_laptop_blue_screens_until_smacked() -> void:
	Network.dev_lemon = "laptop"
	lt.choose()
	_tool("laptop").carried_by = _id()
	heist.cameras_on = true
	var before: Dictionary = heist.get_interaction("panel", _id())
	assert_gt(float(before.get("time", 0.0)), 0.0, "the hack is on offer")
	lt.on_hold_start(_id(), "panel")
	var blue: Dictionary = heist.get_interaction("panel", _id())
	assert_string_contains(str(blue.get("prompt", "")), "Blue screen")
	assert_eq(float(blue.get("time", 0.0)), 0.0, "can't finish the hack")
	assert_true(lt.smack(_id()))
	assert_gt(float(heist.get_interaction("panel", _id()).get("time", 0.0)), 0.0, "fixed")
	lt.on_hold_start(_id(), "panel")
	assert_false(lt.bluescreen, "only once a heist")


func test_a_plain_laptop_never_blue_screens() -> void:
	Network.dev_lemon = "none"
	lt.choose()
	_tool("laptop").carried_by = _id()
	lt.on_hold_start(_id(), "panel")
	assert_false(lt.bluescreen)
	assert_false(lt.smack(_id()), "nothing to smack")


# --- Bolt cutters and the drill --------------------------------------------------------

func test_lemon_cutters_squeak() -> void:
	Network.dev_lemon = "bolt_cutters"
	lt.choose()
	_tool("bolt_cutters").carried_by = _id()
	var events := []
	heist.heist_event.connect(func(k: String, d: Dictionary) -> void: events.append(k))
	lt.on_hold_start(_id(), str(_phone().interact_id))  # cutting the phone line
	assert_has(events, "lemon_squeak")


func test_the_lemon_drill_sticks_at_full_heat() -> void:
	var cooled := DrillHeat.step(1.0, 1.0, 0.0, false, false, 0.5)
	assert_lt(float(cooled.h), 1.0, "a plain drill cools")
	var stuck := DrillHeat.step(1.0, 1.0, 0.0, false, false, 0.5, true)
	assert_eq(float(stuck.h), 1.0, "a stuck one doesn't")
	assert_eq(LemonTools.STICK_TIME, 5.0)


func test_play_again_clears_it() -> void:
	Network.dev_lemon = "laptop"
	lt.choose()
	_tool("laptop").carried_by = _id()
	lt.on_hold_start(_id(), "panel")
	heist.reset_state()
	assert_false(lt.bluescreen)


func test_the_player_reports_misses_and_smacks() -> void:
	var src := FileAccess.get_file_as_string("res://scripts/gameplay/player.gd")
	assert_false("_report_pick_miss" in src, "misses come only through the pins puzzle's host check (#629)")
	assert_string_contains(src, "_smack_laptop()")


func test_the_reel_tells_it() -> void:
	var f := BlooperReel.new_facts()
	BlooperReel.record(f, "lemon_snapped", {"by": 1}, 30.0)
	BlooperReel.record(f, "laptop_smacked", {"by": 2}, 40.0)
	var texts := []
	for c: Dictionary in BlooperReel.candidates(f, {"players": [{"id": 1, "name": "Mo"}, {"id": 2, "name": "Ace"}], "duration": 90.0}):
		texts.append(I18n.show(c.text))
	assert_has(texts, "Mo snapped the lemon lockpicks.")
	assert_has(texts, "Ace fixed the laptop with a slap.")


# --- Review fixes (#336) ----------------------------------------------------------

func _phone() -> Node:
	for o in heist.level.obstacles.values():
		if o.get_script() != null and str(o.get_script().resource_path).ends_with("pay_phone.gd"):
			return o
	return null


func test_cutters_squeak_only_on_a_cut() -> void:
	Network.dev_lemon = "bolt_cutters"
	lt.choose()
	_tool("bolt_cutters").carried_by = _id()
	var events := []
	heist.heist_event.connect(func(k: String, _d: Dictionary) -> void: events.append(k))
	lt.on_hold_start(_id(), "van")
	assert_false(events.has("lemon_squeak"), "holding E on the van with the cutters in hand: quiet")
	var phone := _phone()
	assert_not_null(phone, "the bank's pay phone")
	lt.on_hold_start(_id(), str(phone.interact_id))
	assert_has(events, "lemon_squeak", "cutting the phone line squeaks")


func test_lemon_shows_in_the_prompt_and_name() -> void:
	Network.dev_lemon = "lockpicks"
	lt.choose()
	assert_string_contains(_tool("lockpicks").pickup_prompt(), "lemon")
	assert_string_contains(_tool("lockpicks").display_name(), "lemon")
	assert_false(_tool("drill").pickup_prompt().contains("lemon"))


func test_only_lemons_that_do_something_here() -> void:
	assert_true(lt.useful_here("lockpicks"), "the bank has the office door")
	assert_true(lt.useful_here("laptop"), "and the panel")
	heist.level.obstacles.erase("office_door")
	assert_false(lt.useful_here("lockpicks"), "no lock to pick: not a lemon here")


func test_the_drill_sticks_after_letting_go_for_five_seconds() -> void:
	Network.dev_lemon = "drill"
	lt.choose()
	assert_false(lt.drill_stuck("vault", 0.5, 0.1, true), "not hot yet")
	assert_false(lt.drill_stuck("vault", 0.95, 0.1, true), "hot: it sticks, but you're still drilling")
	var stuck_for := 0.0
	while lt.drill_stuck("vault", 1.0, 0.1, false) and stuck_for < 10.0:
		stuck_for += 0.1
	assert_almost_eq(stuck_for, LemonTools.STICK_TIME, 0.15, "stuck for STICK_TIME once you let go")
	assert_false(lt.drill_stuck("safe", 0.5, 0.1, false), "each target on its own")
	lt.drill_stuck("vault", 0.0, 0.1, false)
	assert_false(lt.drill_stuck("vault", 0.95, 0.1, true), "cooled off: it can stick again")
	assert_true(lt.drill_stuck("vault", 0.95, 0.1, false))


func test_a_braced_drill_still_sticks() -> void:
	assert_lt(LemonTools.STICK_AT, 0.94, "a braced drill tops out about 0.94")


func test_no_smack_or_miss_when_you_cant_act() -> void:
	Network.dev_lemon = "laptop"
	lt.choose()
	_tool("laptop").carried_by = _id()
	lt.on_hold_start(_id(), "panel")
	var pn: Punches = heist.get_punches()
	var st := pn.staggered.duplicate()
	st[_id()] = 2.0
	pn.staggered = st
	assert_false(lt.smack(_id()), "staggered: can't smack")
