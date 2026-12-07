extends GutTest
## The pay phone's own puzzles (#633, spec #627). Cut: a seeded tangle of 4
## wires, follow the phone's and snip its end; a wrong snip rings the phone (an
## 8 m noise) and that wire stays gone. Rewire: 6 pairs of wires, then hang the
## handset on its cradle; short clatters (3 m). A repair makes fresh wiring.
## The views with the mouse and the pad, and the host at the bank's phone.

const HeistScript := preload("res://scripts/gameplay/heist.gd")
const CLIENT := 5


class FakePlayer extends Node3D:
	var public_profile := {}
	var puzzle_free := true
	var _heist: Node

	func respawn(pos: Vector3, _yaw := 0.0) -> void:
		global_position = pos


## How many other wires the phone's wire crosses (every wire is at the same
## height at the same t, so a crossing is a change of side).
func _crossings(s: Dictionary) -> int:
	var me := int(s.socket)
	var n := 0
	for k in PuzzleTangle.WIRES:
		if k == me:
			continue
		var side := 0.0
		for step in 41:
			var t := step / 40.0
			var d := PuzzleTangle.point(s, me, t).x - PuzzleTangle.point(s, k, t).x
			if side != 0.0 and signf(d) != side and absf(d) > 0.0001:
				n += 1
			if absf(d) > 0.0001:
				side = signf(d)
	return n


# --- The tangle's rules ------------------------------------------------------------

func test_same_seed_same_tangle_and_targets_differ() -> void:
	assert_eq(PuzzleTangle.make("phone", 7), PuzzleTangle.make("phone", 7))
	var differ := false
	for i in 20:
		if PuzzleTangle.make("phone", i).ends != PuzzleTangle.make("phone_2", i).ends or \
				PuzzleTangle.make("phone", i).socket != PuzzleTangle.make("phone_2", i).socket:
			differ = true
	assert_true(differ)


func test_never_straight_down_and_always_a_tangle() -> void:
	var crossed := 0
	for i in 200:
		var s := PuzzleTangle.make("phone", i)
		assert_ne(int(s.ends[int(s.socket)]), int(s.socket), "seed %d: the phone's wire moves over" % i)
		if _crossings(s) >= 1:
			crossed += 1
		assert_true(PuzzleTangle.readable(s), "seed %d: no bunching, no grazing, no shallow crossings" % i)
	assert_eq(crossed, 200, "the phone's wire crosses another in every layout")


func test_wires_run_from_socket_to_their_end() -> void:
	var s := PuzzleTangle.make("phone", 3)
	for i in PuzzleTangle.WIRES:
		assert_almost_eq(PuzzleTangle.point(s, i, 0.0), Vector2(PuzzleTangle.column(i), PuzzleTangle.TOP), Vector2.ONE * 0.001)
		assert_almost_eq(PuzzleTangle.point(s, i, 1.0), Vector2(PuzzleTangle.column(int(s.ends[i])), PuzzleTangle.BOTTOM), Vector2.ONE * 0.001)
		var y := -1.0
		for k in 11:
			var p := PuzzleTangle.point(s, i, k / 10.0)
			assert_gt(p.y, y, "straight down, never back up")
			y = p.y
			assert_between(p.x, 0.0, 1.0, "inside the panel")


func test_the_right_snip_cuts_it() -> void:
	var s := PuzzleTangle.snip(PuzzleTangle.make("phone", 1), PuzzleTangle.answer(PuzzleTangle.make("phone", 1)))
	assert_eq(s.last, "cut")
	assert_true(PuzzleTangle.solved(s))
	assert_eq(PuzzleTangle.steps(s), 1)
	assert_eq(int(s.mistakes), 0)


func test_a_wrong_snip_rings_and_that_wire_stays_gone() -> void:
	var s := PuzzleTangle.make("phone", 2)
	var wrong := (PuzzleTangle.answer(s) + 1) % PuzzleTangle.WIRES
	s = PuzzleTangle.snip(s, wrong)
	assert_eq(s.last, "ring")
	assert_true(s.snipped[wrong])
	assert_false(PuzzleTangle.solved(s))
	assert_eq(PuzzleTangle.snip(s, wrong).last, "", "snipped already: nothing")
	assert_eq(PuzzleTangle.snip(s, -1).last, "")
	assert_eq(PuzzleTangle.snip(s, PuzzleTangle.WIRES).last, "")


func test_always_solvable_200_layouts_even_snipping_blind() -> void:
	for i in 200:
		var s := PuzzleTangle.make("phone", i)
		var rings := 0
		for j in PuzzleTangle.WIRES:  # left to right, whatever the wire
			s = PuzzleTangle.snip(s, j)
			if s.last == "ring":
				rings += 1
			if PuzzleTangle.solved(s):
				break
		assert_true(PuzzleTangle.solved(s), "seed %d" % i)
		assert_lte(rings, PuzzleTangle.WIRES - 1)
		assert_eq(PuzzleTangle.snip(s, 0).last, "", "done: nothing more")


func test_a_repair_is_fresh_wiring() -> void:
	var differ := false
	for i in 20:
		var a := PuzzleTangle.make("phone", i)
		var b := PuzzleTangle.make("phone", i, 1)
		assert_eq(int(b.rev), 1)
		if a.ends != b.ends or a.socket != b.socket or a.ctrl != b.ctrl:
			differ = true
	assert_true(differ)


# --- The rewire's rules ------------------------------------------------------------

func _wire_all(s: Dictionary) -> Dictionary:
	for i in int(s.pairs):
		s = PuzzleWires.connect_wire(s, i, PuzzleWires.partner_slot(s, i))
	return s


func test_rewire_is_six_wires_then_the_handset() -> void:
	var s := PuzzleRewire.make("phone", 4)
	assert_eq(int(s.pairs), PuzzleRewire.PAIRS)
	assert_eq(PuzzleRewire.drop(s, 0.0).last, "", "wires first")
	s = _wire_all(s)
	assert_true(PuzzleRewire.wired(s))
	assert_false(PuzzleRewire.solved(s), "the handset is still dangling")
	assert_eq(PuzzleRewire.steps(s), PuzzleRewire.PAIRS)
	var short := PuzzleRewire.drop(s, PuzzleRewire.CLIP_R * 2.0)
	assert_eq(short.last, "clatter")
	assert_eq(int(short.mistakes), 1)
	assert_false(PuzzleRewire.solved(short))
	var on := PuzzleRewire.drop(short, PuzzleRewire.CLIP_R * 0.5)
	assert_eq(on.last, "clip")
	assert_true(PuzzleRewire.solved(on))
	assert_eq(PuzzleRewire.steps(on), PuzzleRewire.PAIRS + 1)
	assert_eq(PuzzleRewire.drop(on, 0.0).last, "", "on already")


func test_rewire_easier_has_a_wider_cradle_and_seeds_differ() -> void:
	var s := _wire_all(PuzzleRewire.make("phone", 4))
	var d := (PuzzleRewire.CLIP_R + PuzzleRewire.EASY_CLIP_R) / 2.0
	assert_eq(PuzzleRewire.drop(s, d).last, "clatter")
	assert_eq(PuzzleRewire.drop(s, d, true).last, "clip")
	assert_eq(PuzzleRewire.make("phone", 4), PuzzleRewire.make("phone", 4))
	var differ := false
	for i in 20:
		if PuzzleRewire.make("phone", i).right != PuzzleRewire.make("phone", i, 1).right:
			differ = true
	assert_true(differ, "a repair is fresh wiring")


func test_the_framework_knows_them() -> void:
	assert_almost_eq(float(ToolPuzzles.MIN.tangle), 0.8, 0.001)
	assert_almost_eq(float(ToolPuzzles.MIN.rewire), 5.0, 0.001)
	assert_true(ToolPuzzles.HELP.has("tangle") and ToolPuzzles.HELP.has("rewire"))
	assert_almost_eq(ToolPuzzles.lock_after("tangle"), PuzzleTangle.RING_LOCK, 0.001)
	assert_true(autofree(PuzzlePanel.make_view("tangle")) is TangleView)
	assert_true(autofree(PuzzlePanel.make_view("rewire")) is RewireView)
	assert_eq(PuzzlePanel.make_state("tangle", "phone", 3, 2), PuzzleTangle.make("phone", 3, 2))
	assert_eq(PuzzlePanel.make_state("wires", "phone", 3), PuzzleWires.make("phone", 3).merged({"rev": 0}),
		"the splice is the same as before a repair")


func test_progress_is_forgotten_after_a_repair() -> void:
	var s := PuzzleTangle.snip(PuzzleTangle.make("phone", 2), (PuzzleTangle.answer(PuzzleTangle.make("phone", 2)) + 1) % 4)
	var kept := {"state": s, "spent": 0.3, "closed_ms": 1000}
	assert_eq(PuzzlePanel.kept_state(kept, "tangle", 2000, 0), s, "the same phone: snipped wires stay gone")
	assert_eq(PuzzlePanel.kept_state(kept, "tangle", 2000, 1), {}, "repaired since: a fresh tangle")
	kept.puzzle = "tangle"
	assert_eq(PuzzlePanel.kept_state(kept, "tangle", 2000, 0), s)
	assert_eq(PuzzlePanel.kept_state(kept, "wires", 2000, 0), {}, "the tangle's snips are no splice (#633 review)")
	assert_eq(PuzzlePanel.kept_state(kept, "rewire", 2000, 0), {})


func test_tangles_after_repairs_read_too() -> void:
	for rev in range(1, 4):
		for i in 60:
			var s := PuzzleTangle.make("phone", i, rev)
			assert_true(PuzzleTangle.readable(s) and PuzzleTangle.crossings(s, int(s.socket)) >= 1, "rev %d seed %d" % [rev, i])


func test_hold_instead_on_the_phone() -> void:
	_host()
	var held := ToolPuzzles.as_hold(_offer())
	assert_false(held.has("puzzle"))
	assert_eq(held.get("tool"), "bolt_cutters", "still the cutters' cut")
	assert_almost_eq(float(held.time), PayPhone.CUT_TIME * ToolPuzzles.HOLD_INSTEAD, 0.001)


# --- The views ---------------------------------------------------------------------

func _click(v: Control, at: Vector2, pressed := true) -> void:
	var b := InputEventMouseButton.new()
	b.button_index = MOUSE_BUTTON_LEFT
	b.pressed = pressed
	b.position = at
	v._gui_input(b)


func _motion(v: Control, at: Vector2) -> void:
	var m := InputEventMouseMotion.new()
	m.position = at
	v._gui_input(m)


func _tangle_view(easy := false, s := {}) -> TangleView:
	var v := TangleView.new()
	v.setup(s if not s.is_empty() else PuzzleTangle.make("phone", 2), easy)
	v.size = Vector2(400, 300)
	add_child_autofree(v)
	return v


func test_the_tangle_view_snips_with_the_mouse() -> void:
	var v := _tangle_view()
	var kinds := []
	v.mistake.connect(func(k: String) -> void: kinds.append(k))
	var right := PuzzleTangle.answer(v.state)
	var wrong := (right + 1) % PuzzleTangle.WIRES
	_click(v, v.snip_pos(wrong) + Vector2(5, -5))
	assert_eq(kinds, ["ring"])
	v.locked = true
	_click(v, v.snip_pos(right))
	assert_false(PuzzleTangle.solved(v.state), "locked after a ring: nothing")
	v.locked = false
	_click(v, Vector2(v.size.x / 2.0, v.size.y / 2.0))
	assert_false(PuzzleTangle.solved(v.state), "the middle of the tangle snips nothing")
	_click(v, v.snip_pos(right))
	assert_true(PuzzleTangle.solved(v.state))
	assert_eq(kinds, ["ring"])


func test_easier_lights_the_whole_wire_under_the_mouse() -> void:
	var v := _tangle_view(true)
	var me := int(v.state.socket)
	_motion(v, v.socket_pos(me) + Vector2(0, 4))  # the top of the phone's wire: nobody else's
	assert_eq(v.lit_wire(), me)
	_motion(v, v.snip_pos(PuzzleTangle.answer(v.state)))
	assert_eq(v.lit_wire(), me, "its snip point lights it too")
	var plain := _tangle_view(false)
	_motion(plain, plain.socket_pos(me) + Vector2(0, 4))
	assert_eq(plain.lit_wire(), -1, "normal timing: you follow it yourself")


func test_the_tangle_with_a_pad() -> void:
	var v := _tangle_view(true)
	var right := PuzzleTangle.answer(v.state)
	for k in right:
		v.pad_move(Vector2i(1, 0))
	assert_eq(v.lit_wire(), int(v.state.socket), "the pad's pick lights its wire (Easier)")
	v.pad_move(Vector2i(0, 1))  # up and down do nothing
	v.pad_pick()
	assert_true(PuzzleTangle.solved(v.state))


func _rewire_view(easy := false) -> RewireView:
	var v := RewireView.new()
	v.setup(PuzzleRewire.make("phone", 4), easy)
	v.size = v.custom_minimum_size
	add_child_autofree(v)
	return v


func test_the_rewire_view_hangs_the_handset_with_the_mouse() -> void:
	var v := _rewire_view()
	var kinds := []
	v.mistake.connect(func(k: String) -> void: kinds.append(k))
	_click(v, v.handset_pos())
	_motion(v, v.cradle_pos())
	_click(v, v.cradle_pos(), false)
	assert_false(bool(v.state.clipped), "the handset waits for the wires")
	for i in PuzzleRewire.PAIRS:
		v.try_connect(i, PuzzleWires.partner_slot(v.state, i))
	assert_true(PuzzleRewire.wired(v.state))
	assert_lt(v.stub_pos(PuzzleRewire.PAIRS - 1).y, v.wires_height(), "the wires keep above the strip")
	var start := v.handset_pos()
	_click(v, start)
	_motion(v, start + Vector2(20, -10))
	_click(v, start + Vector2(20, -10), false)
	assert_eq(kinds, ["clatter"], "let go short: it clatters")
	assert_false(bool(v.state.clipped))
	_click(v, v.handset_pos())
	_motion(v, v.cradle_pos() + Vector2(6, 4))
	_click(v, v.cradle_pos() + Vector2(6, 4), false)
	assert_true(PuzzleRewire.solved(v.state))
	assert_eq(v.handset_pos(), v.cradle_pos())


func test_the_rewire_with_a_pad() -> void:
	var v := _rewire_view()
	for i in PuzzleRewire.PAIRS:
		v.try_connect(i, PuzzleWires.partner_slot(v.state, i))
	v.pad_pick()  # pick the handset up
	var steps := 0
	while v.handset_pos().distance_to(v.cradle_pos()) > RewireView.PAD_STEP * 0.75 and steps < 60:
		var d := v.cradle_pos() - v.handset_pos()
		v.pad_move(Vector2i(signi(int(signf(d.x))), 0) if absf(d.x) > absf(d.y) else Vector2i(0, int(signf(d.y))))
		steps += 1
	v.pad_pick()  # let go
	assert_true(PuzzleRewire.solved(v.state), "%d steps" % steps)


# --- The host, at the bank's pay phone --------------------------------------------

var heist
var client: FakePlayer
var puzzles: PuzzleHost
var noises: Array = []
var events: Array = []


func _host() -> void:
	heist = HeistScript.new()
	add_child_autofree(heist)
	heist.players_root = Node3D.new()
	add_child_autofree(heist.players_root)
	var me := FakePlayer.new()
	me.name = str(multiplayer.get_unique_id())
	me._heist = heist
	heist.players_root.add_child(me)
	client = FakePlayer.new()
	client.name = str(CLIENT)
	heist.players_root.add_child(client)
	heist.reset_state()
	heist.start_heist()
	heist.unmasked_ids.erase(CLIENT)
	for g in heist._guards:
		g.process_mode = Node.PROCESS_MODE_DISABLED
		g.global_position = Vector3(-14, 0, -20)
	for c in heist.get_civilians():
		c.process_mode = Node.PROCESS_MODE_DISABLED
	client.global_position = _phone().global_position + Vector3(-1, -1.2, 0)
	var cutters = null
	for t in heist.get_tools():
		if t.tool_id == "bolt_cutters":
			cutters = t
	if cutters == null:  # the bank has none: make some
		cutters = heist.get_tools()[0]
		cutters.tool_id = "bolt_cutters"
	cutters.carried_by = CLIENT
	puzzles = heist.get_puzzles()
	noises = []
	events = []
	heist.heist_event.connect(func(kind: String, _d: Dictionary) -> void: events.append(kind))
	heist.noise_made.connect(func(_p: Vector3, r: float, _w: bool) -> void: noises.append(r))


func _phone() -> PayPhone:
	return heist.get_pay_phone()


func _offer() -> Dictionary:
	return _phone().get_interaction("phone", CLIENT)


func test_the_phone_offers_the_tangle_and_its_repairs_their_puzzles() -> void:
	_host()
	assert_eq(_offer().get("puzzle"), "tangle")
	assert_eq(_offer().get("tool"), "bolt_cutters")
	assert_eq(int(_offer().get("rev")), 0)
	assert_eq(PayPhone.repair_offer("ripped").get("puzzle"), "rewire")
	assert_eq(PayPhone.repair_offer("cut", 2).get("puzzle"), "wires")
	assert_eq(int(PayPhone.repair_offer("cut", 2).get("rev")), 2)
	_phone().repairs = 3
	assert_eq(int(_offer().get("rev")), 3, "each repair: fresh wiring")


func test_a_wrong_snip_rings_the_phone_never_the_alarm() -> void:
	_host()
	assert_true(puzzles.open_for(CLIENT, "phone"))
	assert_true(puzzles.mistake_for(CLIENT, "phone", "ring"))
	assert_eq(noises, [PayPhone.NOISE_RADIUS], "as loud as ripping it out")
	assert_has(events, "phone_ring")
	assert_false(heist.is_alarm())
	assert_true(_phone().works(), "still working: snip again")
	puzzles._mistakes.clear()
	puzzles.mistake_for(CLIENT, "phone", "clatter")
	assert_eq(noises.size(), 1, "the tangle has no handset to drop")
	for i in 5:
		puzzles._mistakes.clear()
		puzzles.mistake_for(CLIENT, "phone", "ring")
	assert_eq(noises.size(), PuzzleTangle.WIRES - 1, "at most a ring per wrong wire: no ringing on demand (#633 review)")


func test_a_forged_instant_cut_is_refused() -> void:
	_host()
	assert_true(puzzles.open_for(CLIENT, "phone"))
	puzzles._open[CLIENT].t = Time.get_ticks_msec() / 1000.0 - 0.1
	assert_false(heist.interact_ok(CLIENT, "phone", _offer()), "too quick")
	puzzles._open[CLIENT].t = Time.get_ticks_msec() / 1000.0 - ToolPuzzles.MIN.tangle
	assert_true(heist.interact_ok(CLIENT, "phone", _offer()), "at the minimum it works")


func test_the_rewire_sparks_and_clatters_small() -> void:
	_host()
	_phone().open = true
	_phone().how = "ripped"
	assert_eq(_offer().get("puzzle"), "rewire")
	assert_true(puzzles.open_for(CLIENT, "phone"))
	assert_true(puzzles.mistake_for(CLIENT, "phone", "spark"))
	puzzles._mistakes.clear()
	assert_true(puzzles.mistake_for(CLIENT, "phone", "clatter"))
	assert_eq(noises, [PuzzleWires.SPARK_NOISE, PuzzleRewire.CLATTER_NOISE])
	assert_has(events, "handset_clatter")
	assert_false(heist.is_alarm())
	puzzles._open[CLIENT].t = Time.get_ticks_msec() / 1000.0 - 1.0
	assert_false(heist.interact_ok(CLIENT, "phone", _offer()), "a rewire takes its minimum")


func test_time_in_the_tangle_doesnt_count_for_the_repair() -> void:
	_host()
	assert_true(puzzles.open_for(CLIENT, "phone"))
	puzzles._open[CLIENT].t = Time.get_ticks_msec() / 1000.0 - 20.0  # parked in the tangle
	puzzles.close_for(CLIENT, "phone")
	_phone().open = true
	_phone().how = "ripped"
	assert_true(puzzles.open_for(CLIENT, "phone"))
	assert_lt(puzzles.spent(CLIENT, "phone"), 1.0, "the rewire's clock starts at nothing (#633 review)")
	assert_false(heist.interact_ok(CLIENT, "phone", _offer()))


func test_the_lemon_cutters_squeak_at_the_first_snip_not_on_opening() -> void:
	_host()
	var lt: LemonTools = heist.get_lemons()
	lt.lemon = "bolt_cutters"
	puzzles.open_for(CLIENT, "phone")
	assert_eq(noises, [], "opening the tangle: nothing yet")
	assert_true(puzzles.mistake_for(CLIENT, "phone", "ring"))
	assert_eq(noises, [LemonTools.SQUEAK_RADIUS, PayPhone.NOISE_RADIUS], "the snip squeaks, then the phone rings")
