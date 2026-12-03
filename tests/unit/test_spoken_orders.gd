extends GutTest
## Spoken orders at gunpoint (#383): the phrase matcher, compliance by
## temperament, "there" validation, crowd vs single targeting, and the host
## path end to end on a real heist (said while aiming the pistol, it's an order;
## otherwise it's conversation). scripts/talk/spoken_orders.gd

const HeistScript := preload("res://scripts/gameplay/heist.gd")


class FakePlayer extends Node3D:
	var aiming := false

	func respawn(pos: Vector3, _yaw := 0.0) -> void:
		global_position = pos


var heist
var me: Node3D
var orders: SpokenOrders
var net: TalkNet
var civ: Civilian
var said: Array = []  # what TalkDirector let through as conversation
var lines: Array = []  # [npc name, action, target, text] sent to everyone


func before_all() -> void:
	TalkLog.quiet = true


func after_all() -> void:
	TalkLog.quiet = false


# --- The matcher (pure) ---------------------------------------------------------------------

## [text, expected id, sure]. "" = nothing recognised.
const PHRASINGS := [
	["Get on the floor!", "get_down", true],
	["get down", "get_down", true],
	["Down!", "get_down", true],
	["DOWN NOW", "get_down", true],
	["Hit the deck!", "get_down", true],
	["Lie down, please.", "get_down", true],
	["On the ground, pal!", "get_down", true],
	["Face down, hands out!", "get_down", true],
	["Kiss the floor", "get_down", true],
	["Could you get on the floor?", "get_down", true],
	["Hands where I can see them!", "hands_up", true],
	["Hands up!", "hands_up", true],
	["Reach for the sky, partner", "hands_up", true],
	["Stick 'em up!", "hands_up", true],
	["Don't move!", "freeze", true],
	["Freeze!", "freeze", true],
	["Nobody move!", "freeze", true],
	["Hold still.", "freeze", true],
	["Give me your phone.", "phone", true],
	["Phones on the floor, now!", "phone", true],
	["Hand over the mobile", "phone", true],
	["Open the vault.", "open_vault", true],
	["You, open the safe!", "open_safe", true],
	["Count to a hundred.", "count", true],
	["Walk with me.", "walk", true],
	["Follow me!", "walk", true],
	["Stay here.", "stay", true],
	["Stay put!", "stay", true],
	["Go over there!", "go_there", true],
	["Go stand over there.", "go_there", true],
	["Stand by the window.", "go_there", true],
	["Move!", "go_there", true],
	["Move it, move it!", "go_there", true],
	["Over by the door, now!", "go_there", true],
	# Negatives and questions.
	["Don't get down.", "confused", true],
	["Do not get on the floor", "confused", true],
	["Don't go over there!", "confused", true],
	["Should I get down?", "get_down", false],
	["Is the floor wet?", "", false],
	["I'm the floor inspector, here to check the shine.", "", false],
	["Everybody stay calm, it's just a drill!", "", false],
	["Calm down, everybody.", "", false],
	["Nice weather today.", "", false],
	["What's your name?", "", false],
	["Don't get down, just put your hands up!", "hands_up", true],
]


func test_matcher_phrasings() -> void:
	assert_gte(PHRASINGS.size(), 30)
	for p: Array in PHRASINGS:
		var c := SpokenOrders.classify(p[0])
		assert_eq(c.id, p[1], "\"%s\" means %s" % [p[0], p[1]])
		assert_eq(c.sure, p[2], "\"%s\" sure=%s" % [p[0], p[2]])


func test_matcher_crowd_and_anchor() -> void:
	assert_true(SpokenOrders.classify("Everybody on the floor!").crowd)
	assert_true(SpokenOrders.classify("All of you, hands up").crowd)
	assert_true(SpokenOrders.classify("Phones on the floor").crowd, "plural phones: everyone's")
	assert_false(SpokenOrders.classify("Get on the floor!").crowd)
	assert_eq(SpokenOrders.classify("Stand by the window.").anchor, "counter")
	assert_eq(SpokenOrders.classify("Over by the door").anchor, "door")
	assert_eq(SpokenOrders.classify("Go over there").anchor, "")


func test_normalise_and_questions() -> void:
	assert_eq(SpokenOrders.normalise("Don't  MOVE!!"), "dont move")
	assert_true(SpokenOrders.is_question("Why are you here?"))
	assert_true(SpokenOrders.is_question("where is the vault"))
	assert_false(SpokenOrders.is_question("Would you kindly lie down?"))
	assert_false(SpokenOrders.is_question("Get down!"))


func test_shouted() -> void:
	assert_true(SpokenOrders.shouted("Get down!"))
	assert_true(SpokenOrders.shouted("GET DOWN NOW"))
	assert_false(SpokenOrders.shouted("get down please"))


func test_scripted_guess_for_unsure_text() -> void:
	assert_eq(SpokenOrders.scripted_guess("Make yourself comfortable on the carpet").order, "get_down")
	assert_eq(SpokenOrders.scripted_guess("Is the floor wet?").order, "confused", "questions aren't orders")
	assert_eq(SpokenOrders.scripted_guess("Floor. Now.").order, "get_down", "the loose guess still reads a bare 'floor'")
	assert_eq(SpokenOrders.scripted_guess("Nice weather").order, "confused")
	var raw := BrainScripted.decide({"kind": "order", "text": "Kiss the carpet"})
	assert_eq(SpokenOrders.validate_answer(raw).order, "get_down", "the scripted brain answers orders")


func test_validate_brain_answer() -> void:
	assert_eq(SpokenOrders.validate_answer("{\"order\":\"go_there\",\"reply\":\"Fine, fine.\"}"), {"order": "go_there", "reply": "Fine, fine."})
	assert_eq(SpokenOrders.validate_answer("{\"order\":\"shoot\",\"reply\":\"x\"}").order, "confused", "not in the enum")
	assert_eq(SpokenOrders.validate_answer("garbage").order, "confused")
	var long := "word ".repeat(25)
	assert_eq(SpokenOrders.validate_answer("{\"order\":\"get_down\",\"reply\":\"%s\"}" % long).reply, "", "over 18 words")


# --- Targeting (pure) -----------------------------------------------------------------------

func test_resolve_crowd_vs_single() -> void:
	var free := {"free": true}
	assert_eq(SpokenOrders.resolve_id("get_down", true, "", {}), "crowd_floor")
	assert_eq(SpokenOrders.resolve_id("freeze", true, "", {}), "crowd_freeze")
	assert_eq(SpokenOrders.resolve_id("phone", true, "", {}), "crowd_phones")
	assert_eq(SpokenOrders.resolve_id("go_there", true, "", {}), "go_there")
	assert_eq(SpokenOrders.resolve_id("walk", true, "", {}), "confused", "walk with me: one at a time")
	assert_eq(SpokenOrders.resolve_id("crowd_floor", false, "calm", free), "get_down")
	assert_eq(SpokenOrders.resolve_id("freeze", false, "calm", free), "hands_up")
	assert_eq(SpokenOrders.resolve_id("stay", false, "calm", free), "hands_up", "stay = don't move for a free person")
	assert_eq(SpokenOrders.resolve_id("stay", false, "calm", {"surrendered": true, "going": true}), "stay")
	assert_eq(SpokenOrders.resolve_id("get_down", false, "guard", free), "hands_up", "guards keep their hold-up rules")
	assert_eq(SpokenOrders.resolve_id("go_there", false, "guard", free), "", "guards aren't ordered around")
	assert_eq(SpokenOrders.resolve_id("open_vault", false, "keyholder", {"opens_safe": true}), "open_safe")
	assert_eq(SpokenOrders.resolve_id("get_down", false, "keyholder", {}), "")
	assert_eq(SpokenOrders.resolve_id("", false, "calm", free), "confused")


# --- Compliance (pure) ----------------------------------------------------------------------

func test_get_down_by_temperament() -> void:
	var free := {"free": true}
	var none := {}
	assert_eq(SpokenOrders.order_reaction("get_down", "calm", free, false, none).do, "floor")
	assert_eq(SpokenOrders.order_reaction("get_down", "nosy", free, false, none).do, "floor")
	assert_eq(SpokenOrders.order_reaction("get_down", "staff", free, false, none).do, "floor")
	var nervous := SpokenOrders.order_reaction("get_down", "nervous", free, false, none)
	assert_eq(nervous.do, "floor", "nervous: comply at once")
	assert_eq(nervous.time, HoldupLines.FLOOR_TIME.nervous)
	var bold := SpokenOrders.order_reaction("get_down", "bold", free, false, none)
	assert_eq(bold.do, "refuse", "bold: refuses the first time")
	assert_eq(SpokenOrders.order_reaction("get_down", "bold", free, false, {"refused": true}).do, "floor", "…but not twice")
	assert_eq(SpokenOrders.order_reaction("get_down", "bold", free, true, none).do, "floor", "a warning shot convinces them")
	assert_eq(SpokenOrders.order_reaction("get_down", "calm", {"surrendered": true, "floored": true}, false, none),
		{"do": "", "reply": "already"})
	assert_eq(SpokenOrders.order_reaction("get_down", "calm", {"surrendered": true}, false, none).do, "floor", "hands up -> down")
	assert_eq(SpokenOrders.order_reaction("get_down", "calm", {"tied": true}, false, none).do, "", "tied: nothing")
	assert_eq(SpokenOrders.order_reaction("get_down", "guard", free, false, none).do, "")


func test_nervous_panics_when_shouted_at_again_and_again() -> void:
	var free := {"free": true}
	assert_eq(SpokenOrders.order_reaction("get_down", "nervous", free, false, {"repeats": 2, "shouted": true}).do, "run")
	assert_eq(SpokenOrders.order_reaction("get_down", "nervous", free, false, {"repeats": 2, "shouted": false}).do, "floor",
		"said calmly, they keep it together")
	assert_eq(SpokenOrders.order_reaction("get_down", "nervous", free, false, {"repeats": 1, "shouted": true}).do, "floor")
	assert_eq(SpokenOrders.order_reaction("get_down", "calm", free, false, {"repeats": 5, "shouted": true}).do, "floor",
		"calm people don't panic")


func test_go_there_by_temperament() -> void:
	var free := {"free": true}
	var none := {}
	var calm := SpokenOrders.order_reaction("go_there", "calm", free, false, none)
	assert_eq(calm.do, "go_there")
	assert_eq(calm.time, SpokenOrders.GO_TIME.calm)
	assert_eq(SpokenOrders.order_reaction("go_there", "nervous", free, false, none).do, "go_there")
	assert_eq(SpokenOrders.order_reaction("go_there", "bold", free, false, none).do, "refuse")
	assert_eq(SpokenOrders.order_reaction("go_there", "bold", {"surrendered": true}, false, none).do, "go_there",
		"already held at gunpoint: bold goes")
	var staff := SpokenOrders.order_reaction("go_there", "staff", free, false, none)
	assert_eq(staff, {"do": "refuse", "reply": "go_argue"}, "staff argue about their post")
	assert_eq(SpokenOrders.order_reaction("go_there", "staff", free, false, {"refused": true}).do, "go_there")
	assert_eq(SpokenOrders.order_reaction("go_there", "staff", free, true, none).do, "go_there", "unless a shot went off")
	assert_eq(SpokenOrders.order_reaction("go_there", "calm", {"free": true, "point_ok": false}, false, none),
		{"do": "", "reply": "where"}, "no fair point: 'go where?'")


func test_replies_exist_for_every_reaction_key() -> void:
	for key: String in ["get_down_refuse", "go_refuse", "go_argue", "panic", "already", "where", "confused"]:
		assert_ne(SpokenOrders.reply_for(key, "*", 0.5), "", key)
	for who: String in ["calm", "nervous", "bold", "nosy", "staff"]:
		assert_ne(SpokenOrders.reply_for("get_down", who, 0.0), "", "get_down " + who)
		assert_ne(SpokenOrders.reply_for("go_there", who, 0.99), "", "go_there " + who)


# --- "There" (pure) ---------------------------------------------------------------------------

func test_point_problem() -> void:
	var at := Vector3(0, 0, 0)
	assert_eq(SpokenOrders.point_problem(at, Vector3(3, 0, -2), Vector3(3, 0, -2), false), "")
	assert_eq(SpokenOrders.point_problem(at, Vector3.INF, Vector3.INF, false), "none")
	assert_eq(SpokenOrders.point_problem(at, Vector3(16, 0, 0), Vector3(16, 0, 0), false), "far")
	assert_eq(SpokenOrders.point_problem(at, Vector3(3, 0, 0), Vector3(3, 0, 2), false), "off_mesh")
	assert_eq(SpokenOrders.point_problem(at, Vector3(3, 0, 0), Vector3(3, 0, 0), true), "restricted")
	assert_eq(SpokenOrders.point_problem(at, Vector3(3, 4.5, 0), Vector3(3, 4.5, 0), false), "floor", "another storey")


# --- The host path on a real heist ---------------------------------------------------------------

func _setup() -> void:
	heist = HeistScript.new()
	add_child_autofree(heist)
	heist.players_root = Node3D.new()
	add_child_autofree(heist.players_root)
	me = FakePlayer.new()
	me.name = str(multiplayer.get_unique_id())
	heist.players_root.add_child(me)
	heist.reset_state()
	heist.start_heist()
	orders = heist.get_node("SpokenOrders")
	orders.no_brain = true
	net = heist.get_node("TalkNet")
	var director: TalkDirector = heist.get_node("TalkDirector")
	director.brain = director.fallback
	said.clear()
	lines.clear()
	net.say_requested.connect(func(_p: int, t: String, _path: NodePath, _m: int, _delivery: String) -> void: said.append(t))
	net.line_received.connect(func(_u: int, path: NodePath, _v: String, text: String, a: String, tg: String) -> void:
		lines.append([TalkLog.npc_name(path), a, tg, text]))
	for g in heist._guards:
		g.process_mode = Node.PROCESS_MODE_DISABLED
		g.global_position = Vector3(14, 0, -20)
	for c in heist.get_civilians():
		c.process_mode = Node.PROCESS_MODE_DISABLED
		c.global_position = Vector3(14, 0, -18)
	civ = heist.get_civilians()[0]
	civ.temperament = "calm"
	civ.global_position = Vector3(-3, 0, -3)
	me.global_position = Vector3(2, 0, -3)
	me.rotation.y = PI / 2.0  # facing -X: civ is 5 m straight ahead
	me.aiming = true
	_hold("pistol")
	await wait_physics_frames(2)


func _hold(tool: String) -> void:
	for t in heist.get_tools():
		if t.tool_id == tool:
			t.carried_by = me.name.to_int()


func _cool() -> void:
	heist.get_holdup_lines().host_step(HoldupLines.CROWD_COOLDOWN + 0.1)


func _say(text: String, target: Node = null, aim := Vector3.INF) -> void:
	net.say(text, target.get_path() if target != null else NodePath(), TalkNet.MODE_DIRECT, aim)
	await wait_physics_frames(2)  # the lines are RPCs (call_local)


func test_not_aiming_is_conversation() -> void:
	await _setup()
	me.aiming = false
	await _say("Get on the floor!", civ)
	assert_eq(said, ["Get on the floor!"], "not at gunpoint: TalkDirector gets it (for the words)")
	assert_true(civ.floored, "a pistol in hand, not aimed: still scary enough (the reflex layer)")
	assert_false(lines.filter(func(l: Array) -> bool: return l[2] == "reflex:get_down").is_empty(), "the reflex went out")


func test_get_down_puts_them_on_the_floor() -> void:
	await _setup()
	await _say("Get on the floor!", civ)
	assert_eq(said, [], "an order, not conversation")
	assert_true(civ.is_out() and civ.surrendered and civ.floored, "down and held")
	assert_eq(lines.size(), 1)
	assert_eq(lines[0][1], "floor")
	assert_eq(lines[0][2], "get_down")
	assert_ne(lines[0][3], "", "they answer")


func test_bold_refuses_once() -> void:
	await _setup()
	civ.temperament = "bold"
	await _say("Get down!", civ)
	assert_false(civ.is_out(), "bold: not the first time")
	assert_eq(lines[-1][1], "refuse")
	heist.get_holdup_lines().host_step(HoldupLines.LINE_COOLDOWN + 0.1)
	await _say("I said get DOWN!", civ)
	assert_true(civ.floored, "second time: down")


func test_cooldown_and_one_in_flight() -> void:
	await _setup()
	await _say("Hands up!", civ)
	assert_true(civ.surrendered)
	var n := lines.size()
	await _say("Get down!", civ)
	assert_eq(lines.size(), n, "within the hold-up cooldown: dropped")
	assert_false(civ.floored)


func test_go_there_walks_to_the_point() -> void:
	await _setup()
	var spot := Vector3(-1.0, 0.0, -5.0)
	assert_eq(orders.resolve_point(me.name.to_int(), civ, spot, "").reason, "ok", "a fair spot in the hall (snaps to %s)" % orders.snap(spot))
	await _say("Go stand over there.", civ, spot)
	assert_true(orders.going(civ), "walking there")
	assert_true(civ.surrendered and not civ.floored, "held, on their feet")
	assert_eq(lines[-1][1], "go_there")
	var left: float = civ.down_left
	var start := civ.global_position.distance_to(spot)
	civ.process_mode = Node.PROCESS_MODE_INHERIT  # a body in the physics space, to walk
	for i in 240:
		await wait_physics_frames(1)
		if not orders.going(civ):
			break
	assert_false(orders.going(civ), "arrived")
	assert_lt(Vector2(civ.global_position.x - spot.x, civ.global_position.z - spot.z).length(), SpokenOrders.ARRIVE + 0.1,
		"there (from %.1f m)" % start)
	assert_almost_eq(civ.down_left, left, 0.1, "the timer waited while they walked")
	assert_true(civ.surrendered and civ.is_out(), "and they stay there, held")


func test_go_there_needs_a_fair_point() -> void:
	await _setup()
	await _say("Go over there!", civ, Vector3(-40, 0, -3))  # far beyond POINT_RANGE
	assert_false(orders.going(civ))
	assert_false(civ.is_out(), "nothing happens")
	assert_eq(lines[-1][1], "ignore")
	assert_eq(lines[-1][2], "go_there")


func test_focus_carries_to_the_next_order() -> void:
	await _setup()
	await _say("Hands up!", civ)
	heist.get_holdup_lines().host_step(HoldupLines.LINE_COOLDOWN + 0.1)
	me.rotation.y = 0.0  # now pointing at the floor elsewhere, at nobody
	await _say("Go over there.", null, Vector3(1.0, 0.0, -6.0))
	assert_true(orders.going(civ), "'there' goes to the person you just held up")


func test_crowd_everybody_down() -> void:
	await _setup()
	var people: Array = []
	for i in 3:
		var c: Civilian = heist.get_civilians()[i]
		c.temperament = "calm"
		c.global_position = Vector3(-3, 0, -2.0 - i)
		people.append(c)
	await wait_physics_frames(2)
	await _say("Everybody on the floor!")
	for c: Civilian in people:
		assert_true(c.floored, "%s down" % c.name)
	assert_eq(said, [])


func test_unsure_without_brain_is_confused() -> void:
	await _setup()
	await _say("Would you like a biscuit?", civ)
	assert_false(civ.is_out())
	assert_eq(lines[-1][1], "ignore")
	assert_eq(lines[-1][2], "confused")


func test_unsure_asks_the_brain() -> void:
	await _setup()
	orders.no_brain = false
	var before := TalkLog.requests
	await _say("Make yourself comfy on the carpet, pal", civ)
	await wait_frames(4)
	assert_eq(TalkLog.requests, before + 1, "one model request, counted")
	assert_true(civ.floored, "the scripted brain read it as get down")


func test_guard_keeps_hold_up_rules() -> void:
	await _setup()
	var g: Node3D = heist._guards[0]
	g.global_position = Vector3(-3, 0, -3)
	civ.global_position = Vector3(14, 0, -18)
	await wait_physics_frames(2)
	await _say("Go over there!", g, Vector3(-1, 0, -5))
	assert_false(orders.going(g), "guards aren't ordered around")
	heist.get_holdup_lines().host_step(HoldupLines.LINE_COOLDOWN + 0.1)
	await _say("Get down!", g)
	assert_true(g.is_out(), "but 'get down' is a hold-up for a guard")


# --- The reflex layer: every utterance (#383 playtest) ---------------------------------------------

func test_matcher_without_a_gun() -> void:
	var c := SpokenOrders.classify("Everybody get down!")
	assert_eq([c.id, c.crowd, c.sure], ["get_down", true, true])
	c = SpokenOrders.classify("Everybody on the ground in the corner over there")
	assert_eq([c.id, c.crowd, c.go], ["get_down", true, true], "down, but over there first")
	c = SpokenOrders.classify("This is a robbery!")
	assert_true(c.robbery)
	assert_eq(c.id, "")
	assert_true(SpokenOrders.classify("I'm gonna rob this bank.").robbery)
	assert_false(SpokenOrders.classify("Is this a robbery?").robbery, "a question isn't an announcement")
	assert_false(SpokenOrders.classify("Relax, this is not a robbery").robbery)
	assert_eq(SpokenOrders.classify("Come with me.").id, "walk")
	assert_eq(SpokenOrders.classify("Come here, please").id, "come_here")
	c = SpokenOrders.classify("Could you step aside?")
	assert_eq([c.id, c.sure], ["step_aside", true], "a polite request is an order too")
	assert_eq(SpokenOrders.classify("Wait here.").id, "stay")


func test_reflex_verbs() -> void:
	assert_eq(SpokenOrders.reflex_verb("get_down"), "get_down")
	assert_eq(SpokenOrders.reflex_verb("freeze"), "hands_up")
	assert_eq(SpokenOrders.reflex_verb("go_there"), "go_to")
	assert_eq(SpokenOrders.reflex_verb("walk"), "follow")
	assert_eq(SpokenOrders.reflex_verb("stay"), "wait_here")
	assert_eq(SpokenOrders.reflex_verb("come_here"), "approach")
	assert_eq(SpokenOrders.reflex_verb("phone"), "give")
	assert_eq(SpokenOrders.reflex_verb("count"), "", "not a behaviour")
	for v: String in ["get_down", "hands_up", "go_to", "follow", "wait_here", "approach", "give"]:
		assert_true(v in NpcRoles.BEHAVIOURS, v)
		assert_ne(SpokenOrders.reflex_line(v), "", v)


func test_threat_level() -> void:
	assert_eq(SpokenOrders.threat_level(true, true, true, false, false), "high")
	assert_eq(SpokenOrders.threat_level(false, true, false, false, false), "medium", "masked")
	assert_eq(SpokenOrders.threat_level(false, false, true, false, false), "medium", "a weapon in hand")
	assert_eq(SpokenOrders.threat_level(false, false, false, true, false), "medium", "the alarm")
	assert_eq(SpokenOrders.threat_level(false, false, false, false, true), "medium", "announced a robbery")
	assert_eq(SpokenOrders.threat_level(false, false, false, false, false), "low")


func test_reflex_compliance_by_threat_and_temperament() -> void:
	var free := {"free": true}
	var none := {}
	# Low threat: harmless favours yes, odd ones no.
	assert_eq(SpokenOrders.reflex_reaction("approach", "calm", "low", free, none).do, "approach")
	assert_eq(SpokenOrders.reflex_reaction("wait_here", "nervous", "low", free, none).do, "wait_here")
	assert_eq(SpokenOrders.reflex_reaction("step_aside", "bold", "low", free, none).do, "step_aside")
	assert_eq(SpokenOrders.reflex_reaction("follow", "bold", "low", free, none).do, "argue", "bold won't be led about")
	assert_eq(SpokenOrders.reflex_reaction("get_down", "calm", "low", free, none).do, "argue", "an odd request")
	assert_eq(SpokenOrders.reflex_reaction("give", "nosy", "low", free, none).do, "argue")
	# Medium: the scared comply, bold refuse once, nervous panic when shouted at again and again.
	assert_eq(SpokenOrders.reflex_reaction("get_down", "calm", "medium", free, none).do, "get_down")
	assert_eq(SpokenOrders.reflex_reaction("get_down", "staff", "medium", free, none).do, "get_down")
	assert_eq(SpokenOrders.reflex_reaction("get_down", "bold", "medium", free, none).do, "argue")
	assert_eq(SpokenOrders.reflex_reaction("get_down", "bold", "medium", free, {"refused": true}).do, "get_down")
	assert_eq(SpokenOrders.reflex_reaction("get_down", "nervous", "medium", free, {"repeats": 2, "shouted": true}).do, "panic")
	assert_eq(SpokenOrders.reflex_reaction("get_down", "calm", "medium", {"tied": true, "restrained": true}, none).do, "")
	assert_eq(SpokenOrders.reflex_reaction("get_down", "guard", "medium", free, none).do, "", "guards keep their rules")


func test_robbery_reactions() -> void:
	var free := {"free": true}
	assert_eq(SpokenOrders.robbery_reaction("nervous", free).do, "panic")
	assert_eq(SpokenOrders.robbery_reaction("bold", free).do, "run_to_guard")
	assert_eq(SpokenOrders.robbery_reaction("staff", free).do, "hands_up", "staff cooperate fearfully")
	assert_eq(SpokenOrders.robbery_reaction("calm", free).do, "hide")
	assert_eq(SpokenOrders.robbery_reaction("keyholder", free).do, "hands_up", "the teller cooperates fearfully (playtest 3)")
	assert_eq(SpokenOrders.robbery_reaction("calm", {"surrendered": true}).do, "", "already held")


func test_player_numbers_not_host() -> void:
	assert_eq(TalkDirector.player_number(1, [1, 897308058, 513398395]), 1)
	assert_eq(TalkDirector.player_number(897308058, [1, 897308058, 513398395]), 3)
	assert_eq(TalkDirector.player_number(513398395, [1, 897308058, 513398395]), 2)
	assert_eq(TalkDirector.player_number(42, []), 1, "a lone speaker")


func _unarmed() -> void:
	for t in heist.get_tools():
		t.carried_by = 0
	me.aiming = false


func test_unarmed_group_order_acts_at_once() -> void:
	await _setup()
	_unarmed()
	var people: Array = []
	for i in 3:
		var c: Civilian = heist.get_civilians()[i]
		c.temperament = "calm"
		c.staff = false
		c.global_position = Vector3(-1, 0, -2.0 - i)
		people.append(c)
	await wait_physics_frames(2)
	net.say("This is a robbery! Everybody get on the ground!", NodePath(), TalkNet.MODE_GROUP)
	await wait_physics_frames(2)
	for c: Civilian in people:
		assert_true(c.floored and c.is_out(), "%s down at once (before any model line)" % c.name)
	assert_eq(said.size(), 1, "and it still reaches the director, for the words")
	var director: TalkDirector = heist.get_node("TalkDirector")
	assert_eq(orders.reflex_of(people[0]), "get_down", "the model may only voice it")
	var req := director.build_turn({"primary": people[0], "bystanders": [] as Array[Node3D], "peer": me.name.to_int(),
		"text": "x", "group": true, "depth": 0})
	assert_eq(req.allowed, ["get_down"], "the action is fixed")
	assert_string_contains(req.user, "announced a robbery")


func test_unmasked_polite_odd_request_is_refused() -> void:
	await _setup()
	_unarmed()
	heist.unmasked_ids = [me.name.to_int()]
	civ.global_position = Vector3(0, 0, -3)
	await wait_physics_frames(2)
	net.say("Get on the floor.", civ.get_path(), TalkNet.MODE_DIRECT)
	await wait_physics_frames(2)
	assert_false(civ.is_out(), "an unmasked stranger asking: no")
	assert_eq(orders.reflex_of(civ), "argue")
	net.say("Could you wait here a moment?", civ.get_path(), TalkNet.MODE_DIRECT)
	await wait_physics_frames(2)
	assert_eq(orders.reflex_of(civ), "wait_here", "a harmless favour: yes")
	assert_gt(civ.chat_left, 0.0, "standing still for them")


func test_robbery_announcement_scares_by_temperament() -> void:
	await _setup()
	_unarmed()
	var tempers := ["nervous", "bold", "calm"]
	var people: Array = []
	for i in 3:
		var c: Civilian = heist.get_civilians()[i]
		c.temperament = tempers[i]
		c.staff = false
		c.global_position = Vector3(-1, 0, -2.0 - i)
		people.append(c)
	await wait_physics_frames(2)
	net.say("I'm gonna rob this bank.", NodePath(), TalkNet.MODE_DIRECT)
	await wait_physics_frames(2)
	assert_eq(orders.reflex_of(people[0]), "panic", "nervous: screams")
	assert_eq(orders.reflex_of(people[1]), "run_to_guard", "bold: runs for a guard")
	assert_eq(people[1].cstate, Civilian.CState.RUN)
	assert_eq(orders.reflex_of(people[2]), "hide", "calm: hides")


func test_no_hearsay_of_the_primarys_own_line() -> void:
	await _setup()
	_unarmed()
	var director: TalkDirector = heist.get_node("TalkDirector")
	var a: Civilian = heist.get_civilians()[0]
	var b: Civilian = heist.get_civilians()[1]
	a.global_position = Vector3(1, 0, -3)
	b.global_position = Vector3(1.5, 0, -4)
	await wait_physics_frames(2)
	net.say("Lovely weather for a parrot.", a.get_path(), TalkNet.MODE_DIRECT)
	await wait_physics_frames(8)
	assert_true(director.lines_sent > 0, "the primary answered")
	for e in director.mind_for(b).all_entries():
		assert_ne(e.kind, NpcMind.HEARSAY, "no hearsay of the primary's reply: %s" % e.text)
	for e in director.mind_for(a).all_entries():
		assert_false(str(e.text).contains("Host"), "players are 'Player N': %s" % e.text)


func test_group_down_reaches_people_with_hands_up() -> void:
	await _setup()
	_unarmed()
	var c: Civilian = heist.get_civilians()[0]
	c.temperament = "calm"
	c.staff = true
	c.global_position = Vector3(-1, 0, -2)
	await wait_physics_frames(2)
	net.say("This is a robbery!", NodePath(), TalkNet.MODE_GROUP)
	await wait_physics_frames(2)
	assert_true(c.surrendered and not c.floored, "staff: hands up")
	net.say("Everybody get on the ground!", NodePath(), TalkNet.MODE_GROUP)
	await wait_physics_frames(2)
	assert_true(c.floored, "hands already up still hears 'get on the ground' (playtest run: they were skipped)")


func test_a_good_line_survives_a_bad_target() -> void:
	var req := {"allowed": ["face", "point_at", "continue_task"], "targets": {"face": [""], "point_at": ["door"],
		"continue_task": [""]}, "bystanders": {}}
	var v := TalkDirector.validate_turn("{\"primary\":{\"action\":\"point_at\",\"target\":\"player:1\",\"line\":\"You're lying.\",\"suspicion\":1},\"bystanders\":{}}", req)
	assert_eq([v.primary.action, v.primary.line], ["face", "You're lying."], "the words stay; the action is only a glance")
	assert_false(v.primary.valid)


func test_bystanders_get_no_behaviour_verbs() -> void:
	for a in TalkDirector.bystander_actions("customer"):
		assert_false(a in NpcRoles.BEHAVIOURS, "%s comes from the reflex layer, not chat" % a)


func test_no_surrender_menu_for_an_unthreatening_chat() -> void:
	await _setup()
	_unarmed()
	heist.unmasked_ids = [me.name.to_int()]
	var director: TalkDirector = heist.get_node("TalkDirector")
	var req := director.build_turn({"primary": civ, "bystanders": [] as Array[Node3D], "peer": me.name.to_int(),
		"text": "I'm from the statue polishing union.", "group": false, "depth": 0})
	for a in TalkDirector.SCARED_ONLY:
		assert_false(a in req.allowed, "%s isn't offered to an unmasked, unarmed chat" % a)
	assert_true("follow" in req.allowed and "argue" in req.allowed, "favours and arguments are")
	heist.unmasked_ids = []
	req = director.build_turn({"primary": civ, "bystanders": [] as Array[Node3D], "peer": me.name.to_int(),
		"text": "x", "group": false, "depth": 0})
	assert_true("hands_up" in req.allowed, "masked: the scared verbs are back")


func test_step_aside_only_when_in_the_way() -> void:
	await _setup()
	_unarmed()
	var director: TalkDirector = heist.get_node("TalkDirector")
	var other: Civilian = heist.get_civilians()[1]
	other.global_position = Vector3(-2, 0, -6)  # ~5 m from the speaker
	civ.global_position = Vector3(1.0, 0, -3)  # 1 m: in the way
	await wait_physics_frames(2)
	var req := director.build_turn({"primary": civ, "bystanders": [other] as Array[Node3D], "peer": me.name.to_int(),
		"text": "Hello", "group": true, "depth": 0})
	assert_true("step_aside" in req.allowed, "the one right by the speaker may step aside")
	assert_false("step_aside" in req.bystanders[TalkDirector.npc_id(other)], "the one across the room may not")


# --- Playtest 3 fixes -----------------------------------------------------------------------------

func _teller() -> Node3D:
	var t: Node3D = heist.get_teller()
	t.global_position = Vector3(-1, 0, -4)
	return t


func test_teller_takes_reflex_orders() -> void:
	await _setup()
	_unarmed()
	var t := _teller()
	await wait_physics_frames(2)
	net.say("Everybody on the ground!", NodePath(), TalkNet.MODE_GROUP)  # masked: medium threat
	await wait_physics_frames(2)
	assert_eq(t.cowering, "down", "the teller gets down too (playtest 3: only the model got her)")
	assert_eq(orders.reflex_of(t), "get_down")
	var director: TalkDirector = heist.get_node("TalkDirector")
	var req := director.build_turn({"primary": t, "bystanders": [] as Array[Node3D], "peer": me.name.to_int(),
		"text": "x", "group": true, "depth": 0})
	assert_eq(req.allowed, ["get_down"], "the model only voices it")


func test_teller_argues_with_an_unmasked_stranger() -> void:
	await _setup()
	_unarmed()
	heist.unmasked_ids = [me.name.to_int()]
	var t := _teller()
	await wait_physics_frames(2)
	net.say("Get down.", t.get_path(), TalkNet.MODE_DIRECT)
	await wait_physics_frames(2)
	assert_eq(t.cowering, "", "no")
	assert_eq(orders.reflex_of(t), "argue")


func test_keyholder_reactions() -> void:
	assert_eq(SpokenOrders.reflex_reaction("get_down", "keyholder", "medium", {}, {}).do, "get_down")
	assert_eq(SpokenOrders.reflex_reaction("hands_up", "keyholder", "medium", {}, {}).do, "hands_up")
	assert_eq(SpokenOrders.reflex_reaction("follow", "keyholder", "medium", {}, {}).do, "follow", "led away from her post when it is scary (playtest 6)")
	assert_eq(SpokenOrders.reflex_reaction("get_down", "keyholder", "low", {}, {}).do, "argue")
	assert_eq(SpokenOrders.reflex_reaction("get_down", "keyholder", "medium", {"restrained": true}, {}).do, "", "escorted")
	assert_eq(SpokenOrders.robbery_reaction("keyholder", {}).do, "hands_up")


func test_assistant_refusals_are_never_spoken() -> void:
	assert_true(BrainLlama.is_refusal("I'm sorry, but I can't help with that."))
	assert_true(BrainLlama.is_refusal("As an AI, I cannot do that."))
	assert_true(BrainLlama.is_refusal("I cannot assist with robbing a bank."))
	assert_false(BrainLlama.is_refusal("I'm sorry, but the vault is closed on Sundays."), "in character")
	assert_false(BrainLlama.is_refusal("I can't do that, I'm on my break!"), "in character")
	var raw := "{\"primary\":{\"action\":\"tell\",\"line\":\"I'm sorry, but I can't help with that.\",\"suspicion\":0,\"target\":\"player:1\"},\"bystanders\":{}}"
	var out = TalkDirector.parse_json(BrainLlama.scrub(raw, {"primary_role": "teller"}))
	assert_eq(out.primary.line, BrainScripted.default_line("teller"), "the role's own line instead")
	out = TalkDirector.parse_json(BrainLlama.scrub(raw, {"primary_role": "teller", "fixed": "get_down"}))
	assert_eq(out.primary.line, SpokenOrders.reflex_line("get_down"), "a line that fits the reflex")
	assert_eq(BrainLlama.scrub("{\"primary\":{\"line\":\"Hi!\"}}", {}), "{\"primary\":{\"line\":\"Hi!\"}}", "untouched")
	assert_string_contains(TalkDirector.SYSTEM_PROMPT, "never refuse")


func test_small_talk_doesnt_stir_bystanders() -> void:
	await _setup()
	_unarmed()
	heist.unmasked_ids = [me.name.to_int()]
	var director: TalkDirector = heist.get_node("TalkDirector")
	var other: Civilian = heist.get_civilians()[1]
	civ.global_position = Vector3(0.5, 0, -3)
	other.global_position = Vector3(0, 0, -5)
	await wait_physics_frames(2)
	var req := director.build_turn({"primary": civ, "bystanders": [other] as Array[Node3D], "peer": me.name.to_int(),
		"text": "Hello.", "group": false, "depth": 0})
	assert_false("call_guard" in req.allowed, "no guard called over a hello")
	assert_false("steady_statue" in req.allowed, "no statue to steady")
	assert_false("call_guard" in req.bystanders[TalkDirector.npc_id(other)])
	director.mind_for(civ).adjust_suspicion(me.name.to_int(), 1)
	req = director.build_turn({"primary": civ, "bystanders": [] as Array[Node3D], "peer": me.name.to_int(),
		"text": "Hello.", "group": false, "depth": 0})
	assert_eq("call_guard" in req.allowed, "call_guard" in NpcRoles.get_role(NpcRoles.role_of(civ)).actions,
		"suspicious of them: calling a guard is fair")


func test_hello_sends_no_bystanders_to_the_model() -> void:
	await _setup()
	_unarmed()
	heist.unmasked_ids = [me.name.to_int()]
	var director: TalkDirector = heist.get_node("TalkDirector")
	civ.global_position = Vector3(1.0, 0, -3)
	heist.get_civilians()[1].global_position = Vector3(1.5, 0, -4)
	await wait_physics_frames(2)
	var seen: Array = []
	director.brain = BrainSpy.new(seen)
	net.say("Hello.", civ.get_path(), TalkNet.MODE_DIRECT)
	await wait_physics_frames(4)
	assert_eq(seen.size(), 1)
	assert_eq(seen[0].bystanders, {}, "the others only glance")


class BrainSpy extends RefCounted:
	var seen: Array

	func _init(s: Array) -> void:
		seen = s

	func brain_name() -> String:
		return "spy"

	func is_ready() -> bool:
		return true

	func request(req: Dictionary, done: Callable) -> void:
		seen.append(req)
		done.call_deferred(BrainScripted.decide(req), 0, "")


func test_ordered_down_is_the_speakers_hostage() -> void:
	await _setup()
	await _say("Get on the floor!", civ)
	assert_eq(civ.captor, me.name.to_int(), "held by whoever ordered them down")
	var GuardScript := preload("res://scripts/gameplay/guard.gd")
	assert_eq(GuardScript.captor_of(civ), me.name.to_int())
	assert_eq(GuardScript.body_alarm_text(civ), GuardScript.BODY_HOSTAGE_ALARM_TEXT, "a hostage, not an orphan surrender")
	civ.knock_out(5.0)
	assert_eq(civ.captor, 0, "out cold: nobody's hostage")
	assert_eq(GuardScript.body_alarm_text(civ), GuardScript.BODY_OUT_COLD_ALARM_TEXT)


func test_unarmed_order_down_is_a_hostage_too() -> void:
	await _setup()
	_unarmed()
	civ.temperament = "calm"
	civ.staff = false
	civ.global_position = Vector3(0, 0, -3)
	await wait_physics_frames(2)
	net.say("Everybody get down!", NodePath(), TalkNet.MODE_GROUP)
	await wait_physics_frames(2)
	assert_true(civ.floored)
	assert_eq(civ.captor, me.name.to_int())


func test_talk_log_writer_thread_drains_and_stops() -> void:
	TalkLog.quiet = false
	TalkLog.threaded = true
	TalkLog.out("test line one (talk log writer)")
	TalkLog.out("test line two (talk log writer)")
	TalkLog.shutdown()
	assert_null(TalkLog._thread, "stopped")
	assert_eq(TalkLog._queue.size(), 0, "drained")
	TalkLog.quiet = true


func test_whisper_server_helpers() -> void:
	var wav := WhisperServer.silent_wav(0.5)
	assert_eq(wav.size(), 44 + 16000, "header + 0.5 s of 16-bit mono at 16 kHz")
	assert_eq(wav.slice(0, 4).get_string_from_ascii(), "RIFF")
	var body := WhisperServer.multipart(PackedByteArray([1, 2, 3]), "B")
	var text := body.get_string_from_ascii()
	assert_string_contains(text, "--B\r\nContent-Disposition: form-data; name=\"file\"")
	assert_string_contains(text, "name=\"response_format\"\r\n\r\ntext\r\n--B--")
	assert_eq(WhisperServer.clean(" Everybody on\n the ground. \n"), "Everybody on the ground.")
	assert_eq(WhisperServer.clean(" [BLANK_AUDIO]\n"), "")


func test_stt_mishears_still_order() -> void:
	assert_eq(SpokenOrders.classify("Hence where I can see them, nobody move.").id, "freeze", "freeze wins (it's first)")
	assert_eq(SpokenOrders.classify("Hence up!").id, "hands_up")
	assert_eq(SpokenOrders.classify("Hans up, everybody!").id, "hands_up")


func test_stt_routing() -> void:
	assert_eq(SttWhisper.route(true, false), "server")
	assert_eq(SttWhisper.route(false, true), "wait", "a warming server is worth a short wait")
	assert_eq(SttWhisper.route(false, false), "cli", "no server or it failed: whisper-cli")


func test_stt_short_to_tiny_long_to_base() -> void:
	assert_false(SttWhisper.pick_long(1.2, true, true), "a short order goes to the fast model")
	assert_true(SttWhisper.pick_long(SttWhisper.LONG_SECONDS, true, true), "a long sentence goes to the accurate model")
	assert_false(SttWhisper.pick_long(6.0, true, false), "no accurate server: the fast one takes everything")
	assert_true(SttWhisper.pick_long(1.0, false, true), "no fast server: the accurate one takes everything")
	var clip := PackedFloat32Array()
	clip.resize(16000 * 3)  # 3 s: 1 s quiet, 1 s speech, 1 s quiet
	for i in range(16000, 32000):
		clip[i] = 0.3 if i % 2 == 0 else -0.3
	assert_almost_eq(SttWhisper.speech_seconds(clip, 16000), 1.0, 0.01, "quiet held before and after doesn't count")
	assert_eq(SttWhisper.speech_seconds(PackedFloat32Array([0.0, 0.0]), 16000), 0.0, "silence is no speech")


func test_talk_box_paths_relative_to_the_heist() -> void:
	await _setup()
	_unarmed()
	civ.temperament = "calm"
	civ.staff = false
	civ.global_position = Vector3(0, 0, -3)
	await wait_physics_frames(2)
	var rel: NodePath = heist.get_path_to(civ)  # what the talk box sends
	assert_false(rel.is_absolute())
	net.say("Hands up!", rel, TalkNet.MODE_DIRECT)
	await wait_physics_frames(2)
	assert_eq(orders.reflex_of(civ), "hands_up", "a heist-relative target path reaches the reflex layer")


func test_stt_model_prefers_tiny() -> void:
	assert_eq(TalkLocalAI.pick_model(true, "C:/x/local_ai"), "C:/x/local_ai/models/ggml-tiny.en.bin")
	assert_eq(TalkLocalAI.pick_model(false, "C:/x/local_ai"), "C:/x/local_ai/models/ggml-base.en.bin", "base.en if tiny's missing")


# --- Playtest 5 fixes -----------------------------------------------------------------------------

func test_talk_only_verbs_become_speak() -> void:
	for v: String in ["tell", "say", "speak", "answer", "reply", "greet", "talk"]:
		assert_eq(NpcRoles.normalise_action(v, false), "speak", v)
	assert_eq(NpcRoles.normalise_action("tell", true), "tell", "a real tell (to another NPC) stays")
	assert_eq(NpcRoles.normalise_action("nod", false), "nod")
	assert_eq(NpcRoles.target_kind("speak"), "")
	for role: String in NpcRoles.ROLES:
		assert_true("speak" in NpcRoles.get_role(role).actions, "%s can just talk" % role)


func test_teller_tell_to_the_player_is_valid_speech() -> void:
	var req := {"allowed": ["face", "speak", "tell", "nod"], "targets": {"face": [""], "speak": [""], "tell": ["janitor"], "nod": [""]},
		"bystanders": {}}
	var raw := "{\"primary\":{\"action\":\"tell\",\"line\":\"Hello! How can I help you today?\",\"suspicion\":0,\"target\":\"player:1\"},\"bystanders\":{}}"
	var v := TalkDirector.validate_turn(raw, req)
	assert_eq([v.primary.action, v.primary.target, v.primary.valid], ["speak", "", true], "valid, not logged as invalid (playtest 5)")
	assert_eq(v.primary.line, "Hello! How can I help you today?")
	raw = "{\"primary\":{\"action\":\"tell\",\"line\":\"Hey!\",\"suspicion\":0,\"target\":\"janitor\"},\"bystanders\":{}}"
	assert_eq(TalkDirector.validate_turn(raw, req).primary.action, "tell", "telling the janitor is still a tell")


func test_teller_is_friendly() -> void:
	var p: String = NpcRoles.get_role("teller").personality
	assert_string_contains(p, "only asks for ID when someone wants money or an account")


func test_seeing_a_mask_is_a_reflex() -> void:
	await _setup()
	_unarmed()
	var director: TalkDirector = heist.get_node("TalkDirector")
	var tempers := ["calm", "nervous", "bold", "nosy"]
	var people: Array = []
	for i in 4:
		var c: Civilian = heist.get_civilians()[i]
		c.temperament = tempers[i]
		c.staff = false
		c.global_position = Vector3(-1, 0, -2.0 - i)
		people.append(c)
	await wait_physics_frames(2)
	var me_id := me.name.to_int()
	for c: Civilian in people:
		director.write_seen(c, "You saw Player 1 pull on a mask!", me_id, true, "masked_up")
	assert_eq(orders.reflex_of(people[0]), "hide", "calm: hides")
	assert_eq(orders.reflex_of(people[1]), "panic", "nervous: screams")
	assert_eq(orders.reflex_of(people[2]), "run_to_guard", "bold: runs for a guard")
	assert_eq(orders.reflex_of(people[3]), "call_police", "nosy: reaches for a phone")
	var req := director.build_turn({"primary": people[0], "bystanders": [] as Array[Node3D], "peer": me_id,
		"text": "(Nobody spoke.)", "group": false, "depth": 0, "reaction": true})
	assert_eq(req.allowed, ["hide"], "the model only voices it")
	assert_eq(orders.perceive(people[0], "masked_up", me_id), "", "once per NPC per player")


func test_mask_reactions() -> void:
	assert_eq(SpokenOrders.mask_reaction("staff", {}).do, "hands_up")
	assert_eq(SpokenOrders.mask_reaction("keyholder", {}).do, "hands_up")
	assert_eq(SpokenOrders.mask_reaction("calm", {"surrendered": true}).do, "", "already held")
	assert_eq(SpokenOrders.mask_reaction("guard", {}).do, "", "guards have their own rules")


func test_gpu_turn_taking() -> void:
	assert_true(TalkDirector.wait_for_voice(true, true, 0.2), "a model turn waits for a voice being synthesised")
	assert_false(TalkDirector.wait_for_voice(true, true, TalkDirector.VOICE_WAIT + 0.1), "but not for ever")
	assert_false(TalkDirector.wait_for_voice(false, true, 0.0), "the scripted brain needs no GPU")
	assert_false(TalkDirector.wait_for_voice(true, false, 0.0))
	assert_true(NpcVoice.hold_for_model(true, 0.5), "a new voice waits while this PC's model answers")
	assert_false(NpcVoice.hold_for_model(true, NpcVoice.HOLD_MAX + 0.1))
	assert_false(NpcVoice.hold_for_model(false, 0.0))


func test_hands_up_hostages_still_watch() -> void:
	await _setup()
	var director: TalkDirector = heist.get_node("TalkDirector")
	civ.surrender(20.0)
	assert_true(civ in director.perceivers(), "hands up, still watching (a mask reflex mustn't blind them)")
	civ.knock_out(20.0)
	assert_false(civ in director.perceivers(), "out cold sees nothing")


# --- Playtest 6 fixes -----------------------------------------------------------------------------

func test_toon_speed_never_goes_nan() -> void:
	var body := ToonNpc.for_role("civilian", "Probe", Color.WHITE)
	add_child_autofree(body)
	await wait_physics_frames(1)
	body._last_p = Vector3.ZERO
	body.global_position = Vector3(1.0e30, 0, 0)  # a teleport across the universe
	body._process(1.0e-30)  # in a near-zero frame
	assert_true(is_finite(body.speed), "speed stays finite")
	assert_lte(body.speed, ToonNpc.MAX_SPEED)
	body.speed = NAN
	body._process(0.016)
	assert_eq(body.speed, 0.0, "a NaN speed is dropped, not carried along by the lerp")


func test_toon_parts_recover_from_nan() -> void:
	var body := ToonNpc.for_role("civilian", "Probe2", Color.WHITE)
	add_child_autofree(body)
	await wait_physics_frames(1)
	if not body.built:
		pass_test("no toon model in this checkout")
		return
	body._gait_t = NAN
	body.apply_state({"npc_pose": "", "speed": NAN}, 0.016)
	for n: String in ToonBody.PARTS:
		var part: Node3D = body._parts[n]
		assert_true(part.position.is_finite() and part.rotation.is_finite() and part.scale.is_finite(), "%s stays finite" % n)


func test_finite_watch_names_the_bad_node() -> void:
	assert_true(FiniteWatch.finite(Transform3D()))
	assert_false(FiniteWatch.finite(Transform3D(Basis(), Vector3(NAN, 0, 0))))
	var root := Node3D.new()
	add_child_autofree(root)
	var parent := Node3D.new()
	parent.name = "Parent"
	root.add_child(parent)
	var mesh := MeshInstance3D.new()
	mesh.name = "Limb"
	parent.add_child(mesh)
	var w := FiniteWatch.install(self, root)
	assert_eq(w.scan(root), 0)
	parent.position = Vector3(INF, 0, 0)
	assert_eq(w.scan(root), 1, "the visual under a bad parent is reported")
	assert_string_contains(FiniteWatch.first_bad(mesh), "Parent")
	assert_eq(w.scan(root), 0, "once per node")
	w.queue_free()


func test_movement_ignores_non_finite_targets() -> void:
	await _setup()
	civ.process_mode = Node.PROCESS_MODE_INHERIT
	var at := civ.global_position
	civ._move_to(Vector3.INF, 2.0, 0.016)
	civ._move_to(Vector3(NAN, 0, 0), 2.0, 0.016)
	assert_true(civ.global_position.is_finite())
	assert_eq(civ.global_position, at, "no step at all")
	var director: TalkDirector = heist.get_node("TalkDirector")
	director.actions._walk(civ, Vector3.INF)
	director.actions.glance(civ, Vector3(NAN, 0, 0), 2.0)
	assert_true(civ.rotation.is_finite())
	assert_false(orders.verb(civ, "go_to", "nowhere", me.name.to_int(), false, Vector3.INF), "no place, no walk")


func test_teller_who_complied_doesnt_hit_the_panic_button() -> void:
	assert_true(Teller.complies_with("down", 7, 7))
	assert_false(Teller.complies_with("", 7, 7), "not cowering any more")
	assert_false(Teller.complies_with("down", 7, 8), "someone else grabbing her")
	await _setup()
	_unarmed()
	var t := _teller()
	me.global_position = t.global_position + Vector3(0, 0, 1.2)
	await wait_physics_frames(2)
	net.say("Everybody on the ground!", NodePath(), TalkNet.MODE_GROUP)  # masked: she gets down
	await wait_physics_frames(2)
	assert_eq(t.cowering, "down")
	assert_eq(t.complied_with, me.name.to_int())
	t._start(me.name.to_int(), "grab")
	for i in 60:
		t._host_step(1.0 / 60.0)
	assert_eq(t.escorted_by, me.name.to_int(), "grabbed and coming along")
	assert_false(heist.is_alarm(), "no panic button: she's already their hostage")


func test_a_surprised_teller_still_hits_the_panic_button() -> void:
	await _setup()
	var t := _teller()
	me.global_position = t.global_position + Vector3(0, 0, 1.2)
	await wait_physics_frames(2)
	t._start(me.name.to_int(), "grab")
	for i in 60:
		t._host_step(1.0 / 60.0)
	assert_true(heist.is_alarm(), "the existing rule for a teller grabbed out of the blue")


func test_teller_come_with_me_under_threat() -> void:
	await _setup()
	_unarmed()
	var t := _teller()
	me.global_position = t.global_position + Vector3(0, 0, 1.2)
	await wait_physics_frames(2)
	net.say("Everybody on the ground!", NodePath(), TalkNet.MODE_GROUP)
	await wait_physics_frames(2)
	net.say("Tell her, come with me.", NodePath(), TalkNet.MODE_GROUP)  # whisper's mishear of "Teller, ..."
	await wait_physics_frames(2)
	assert_eq(orders.reflex_of(t), "follow", "the address finds her; the order leads her")
	assert_eq(t.escorted_by, me.name.to_int())
	assert_false(heist.is_alarm(), "she complied: no panic button")


func test_teller_argues_come_with_me_from_a_stranger() -> void:
	await _setup()
	_unarmed()
	heist.unmasked_ids = [me.name.to_int()]
	var t := _teller()
	await wait_physics_frames(2)
	net.say("Teller, come with me.", NodePath(), TalkNet.MODE_GROUP)
	await wait_physics_frames(2)
	assert_eq(orders.reflex_of(t), "argue", "a refusal, not silence")
	assert_eq(t.escorted_by, 0)


func test_address_parsing() -> void:
	assert_eq(SpokenOrders.addressee_in("Teller, come with me."), "teller")
	assert_eq(SpokenOrders.addressee_in("Tell her, come with me."), "teller", "the STT mishear")
	assert_eq(SpokenOrders.addressee_in("Janitor! Get down!"), "janitor")
	assert_eq(SpokenOrders.addressee_in("Tell her to come here."), "", "an instruction about her, not an address")
	assert_eq(SpokenOrders.addressee_in("Come with me, teller."), "", "only a leading name counts")
	assert_eq(SpokenOrders.classify("Tell her, come with me.").id, "walk", "the order still parses")
	assert_eq(SpokenOrders.reflex_reaction("follow", "keyholder", "medium", {}, {}).do, "follow")
	assert_eq(SpokenOrders.reflex_reaction("follow", "keyholder", "low", {}, {}).do, "argue")


func test_filler_for_a_slow_model() -> void:
	assert_false(TalkDirector.filler_due(1.0, true))
	assert_true(TalkDirector.filler_due(TalkDirector.FILLER_AFTER, true))
	assert_false(TalkDirector.filler_due(10.0, false), "the scripted brain answers at once")
	for role: String in ["teller", "concierge", "janitor", "customer", "unknown"]:
		assert_ne(TalkDirector.filler_line(role, 3), "", role)
	await _setup()
	_unarmed()
	var director: TalkDirector = heist.get_node("TalkDirector")
	var slow := SlowBrain.new()
	add_child_autofree(slow)
	director.brain = slow
	director.clock = 100.0
	civ.global_position = Vector3(1.0, 0, -3)
	await wait_physics_frames(2)
	net.say("Lovely weather.", civ.get_path(), TalkNet.MODE_DIRECT)
	await wait_physics_frames(2)
	assert_true(lines.filter(func(l: Array) -> bool: return l[1] == "filler").is_empty(), "not yet")
	director.clock = 100.0 + TalkDirector.FILLER_AFTER + 0.1
	await wait_physics_frames(3)
	var fillers := lines.filter(func(l: Array) -> bool: return l[1] == "filler")
	assert_eq(fillers.size(), 1, "one filler while the model thinks")
	director.clock = 120.0
	await wait_physics_frames(3)
	assert_eq(lines.filter(func(l: Array) -> bool: return l[1] == "filler").size(), 1, "once per turn")


## A model that never answers (in the test's time).
class SlowBrain extends BrainLlama:
	func brain_name() -> String:
		return "slow"

	func is_ready() -> bool:
		return true

	func request(_req: Dictionary, _done: Callable) -> void:
		pass


# --- Playtest 7: talking to hostages, "open the vault" ------------------------------------------

func test_hostages_are_talk_capable() -> void:
	await _setup()
	civ.surrender(20.0)
	assert_true(TalkDirector.talk_capable(civ), "hands up: can be talked to")
	assert_true(TalkDirector.is_hostage(civ))
	civ.floored = true
	assert_true(TalkDirector.talk_capable(civ), "on the floor too")
	civ.set_tied(true)
	assert_true(TalkDirector.talk_capable(civ), "tied: yes")
	civ.reset()
	civ.knock_out(20.0)
	assert_false(TalkDirector.talk_capable(civ), "out cold: no")
	civ.reset()
	civ.cstate = Civilian.CState.RUN
	assert_false(TalkDirector.talk_capable(civ), "running for a guard: gone")
	civ.cstate = Civilian.CState.PANIC
	assert_true(TalkDirector.talk_capable(civ), "cowering: yes")
	var t := _teller()
	t.escorted_by = me.name.to_int()
	assert_true(TalkDirector.talk_capable(t), "a led teller can be talked to")
	assert_true(TalkDirector.is_hostage(t))
	t.escorted_by = 0


func test_hostage_menu_and_knowledge() -> void:
	await _setup()
	_unarmed()
	var director: TalkDirector = heist.get_node("TalkDirector")
	var t := _teller()
	me.global_position = t.global_position + Vector3(0, 0, 1.2)
	t.escorted_by = me.name.to_int()
	await wait_physics_frames(2)
	var req := director.build_turn({"primary": t, "bystanders": [] as Array[Node3D], "peer": me.name.to_int(),
		"text": "How do I get into the vault?", "group": false, "depth": 0})
	for a: String in req.allowed:
		assert_true(a in TalkDirector.HOSTAGE_ACTIONS, "%s is a hostage's action" % a)
	assert_true("speak" in req.allowed)
	assert_false("call_manager" in req.allowed, "no wandering off")
	assert_string_contains(req.user, "being led along by Player 1")
	assert_string_contains(req.system, "only with your key", "the teller knows how the vault opens")
	t.escorted_by = 0


func test_talking_to_a_led_teller_isnt_dropped() -> void:
	await _setup()
	_unarmed()
	var t := _teller()
	me.global_position = t.global_position + Vector3(0, 0, 1.2)
	await wait_physics_frames(2)
	net.say("Everybody on the ground!", NodePath(), TalkNet.MODE_GROUP)
	await wait_physics_frames(2)
	net.say("Teller, come with me.", NodePath(), TalkNet.MODE_GROUP)
	await wait_physics_frames(2)
	assert_eq(t.escorted_by, me.name.to_int())
	var before := lines.size()
	await wait_physics_frames(60)  # the director's rate gap
	var director: TalkDirector = heist.get_node("TalkDirector")
	director._peer_last.clear()
	net.say("How do I get into the vault?", heist.get_path_to(t), TalkNet.MODE_DIRECT)
	await wait_physics_frames(4)
	var hers := lines.slice(before).filter(func(l: Array) -> bool: return l[0] == "Teller" and l[3] != "")
	assert_false(hers.is_empty(), "she answers (the scripted brain: her key)")
	assert_string_contains(str(hers[-1][3]), "key")


func test_unheard_speech_tells_the_speaker() -> void:
	await _setup()
	_unarmed()
	for c in heist.get_civilians():
		c.global_position = Vector3(14, 0, -18)
	heist.get_teller().global_position = Vector3(14, 0, -19)
	for g in heist._guards:
		g.global_position = Vector3(14, 0, -20)
	var heard: Array = []
	net.unheard.connect(func(reason: String) -> void: heard.append(reason))
	await wait_physics_frames(2)
	net.say("Anybody there?", civ.get_path(), TalkNet.MODE_DIRECT)  # far away: not silence
	await wait_physics_frames(3)
	assert_eq(heard, ["nobody"], "the talk box can say nobody heard")


func test_open_the_vault_is_an_order() -> void:
	assert_eq(SpokenOrders.reflex_verb("open_vault"), "open_vault")
	assert_eq(SpokenOrders.reflex_verb("open_safe"), "open_vault")
	assert_eq(SpokenOrders.reflex_reaction("open_vault", "keyholder", "medium", {}, {}).do, "open_vault")
	assert_eq(SpokenOrders.reflex_reaction("open_vault", "keyholder", "low", {}, {}).do, "argue", "unthreatened: no")
	assert_eq(SpokenOrders.reflex_reaction("open_vault", "calm", "medium", {"free": true}, {}).do, "", "only the keyholder")
	await _setup()
	_unarmed()
	var t := _teller()
	me.global_position = t.global_position + Vector3(0, 0, 1.2)
	await wait_physics_frames(2)
	net.say("Open the vault!", heist.get_path_to(t), TalkNet.MODE_DIRECT)  # masked: medium threat
	await wait_physics_frames(2)
	assert_eq(orders.reflex_of(t), "open_vault")
	assert_eq(t.escorted_by, me.name.to_int(), "she comes along to the vault")


func test_unmasked_open_the_vault_is_refused() -> void:
	await _setup()
	_unarmed()
	heist.unmasked_ids = [me.name.to_int()]
	var t := _teller()
	me.global_position = t.global_position + Vector3(0, 0, 1.2)
	await wait_physics_frames(2)
	net.say("Open the vault, please.", heist.get_path_to(t), TalkNet.MODE_DIRECT)
	await wait_physics_frames(2)
	assert_eq(orders.reflex_of(t), "argue")
	assert_eq(t.escorted_by, 0)


func test_led_to_the_door_she_opens_the_vault() -> void:
	await _setup()
	_unarmed()
	var t := _teller()
	var door: Vector3 = heist.vault_door_position()
	if not door.is_finite():
		pass_test("no vault on this level")
		return
	me.global_position = t.global_position + Vector3(0, 0, 1.2)
	await wait_physics_frames(2)
	net.say("Open the vault!", heist.get_path_to(t), TalkNet.MODE_DIRECT)
	await wait_physics_frames(2)
	me.global_position = door + Vector3(0, 0.1, 0.8)
	t.global_position = door + Vector3(0.6, 0, 1.2)
	for i in int((Teller.OPEN_TIME + 1.0) * 30):
		t._host_step(1.0 / 30.0)
	assert_true(heist.vault_open, "the existing teller-opens-the-vault path (escort, timing)")
	assert_true(heist.is_alarm(), "the existing rule: the first escort trips the panic button (as at gunpoint)")


func test_a_teller_already_down_opens_it_without_the_alarm() -> void:
	await _setup()
	_unarmed()
	var t := _teller()
	me.global_position = t.global_position + Vector3(0, 0, 1.2)
	await wait_physics_frames(2)
	net.say("Everybody on the ground!", NodePath(), TalkNet.MODE_GROUP)
	await wait_physics_frames(2)
	orders._orders_at.clear()
	net.say("Open the vault!", heist.get_path_to(t), TalkNet.MODE_DIRECT)
	await wait_physics_frames(2)
	assert_eq(t.escorted_by, me.name.to_int())
	assert_false(heist.is_alarm(), "she complied first: their hostage, no panic button (playtest 6)")


func test_teller_keeps_up_with_a_sprint() -> void:
	assert_eq(Teller.catch_up_speed(1.0), Teller.SPEED)
	assert_gt(Teller.catch_up_speed(3.5), 7.0, "a 7 m/s sprint doesn't lose her before BREAK_RANGE")
	assert_lte(Teller.catch_up_speed(10.0), Teller.CATCH_UP_MAX)


func test_a_quick_second_utterance_waits_instead_of_vanishing() -> void:
	await _setup()
	_unarmed()
	var director: TalkDirector = heist.get_node("TalkDirector")
	var slow := SlowBrain.new()
	add_child_autofree(slow)
	director.brain = slow
	civ.global_position = Vector3(1.0, 0, -3)
	await wait_physics_frames(2)
	net.say("Hello there.", civ.get_path(), TalkNet.MODE_DIRECT)
	net.say("Who's in charge of the vault?", civ.get_path(), TalkNet.MODE_DIRECT)
	await wait_physics_frames(2)
	assert_true(director._deferred_say.has(me.name.to_int()), "kept, not dropped")
	director._busy = false  # the first answer came back
	director._peer_busy.clear()
	director._peer_last.clear()
	await wait_physics_frames(3)
	assert_false(director._deferred_say.has(me.name.to_int()), "handled once the first was answered")


# --- Line quality (#383: repeats, "I'm not a robber", answering the question) ---------------------

func test_near_repeats_are_caught() -> void:
	var recent := PackedStringArray(["I'm not a robber, I'm just the bank's friend", "I need to verify your union membership."])
	assert_true(LineQuality.near_repeat("I’m not a robber, I’m just the bank’s friend", recent), "curly quotes, same line")
	assert_true(LineQuality.near_repeat("I need to verify your union membership!", recent))
	assert_false(LineQuality.near_repeat("Only my key opens it, at the vault door.", recent))
	assert_false(LineQuality.near_repeat("", recent))


func test_bad_claims_are_caught() -> void:
	assert_true(LineQuality.bad_claim("I'm not a robber, I'm just the bank's friend", "teller"))
	assert_true(LineQuality.bad_claim("I'm just the teller here", "janitor"), "another role's job")
	assert_false(LineQuality.bad_claim("I'm just the teller here, please don't hurt me", "teller"), "her own role is fine")
	assert_false(LineQuality.bad_claim("Only my key opens the vault.", "teller"))


func test_articles_before_vowels() -> void:
	assert_eq(LineQuality.fix_articles("You're a inspector? Since when?"), "You're an inspector? Since when?", "the janitor's slip")
	assert_eq(LineQuality.fix_articles("A officer is coming."), "An officer is coming.", "keeps the capital")
	assert_eq(LineQuality.fix_articles("Show me a union card, a ID, a mop."), "Show me a union card, an ID, a mop.")
	assert_eq(LineQuality.fix_articles("Just a one-off. Plan a."), "Just a one-off. Plan a.", "a 'w' sound, and a last word")
	assert_eq(LineQuality.fix_articles("Grab a apple and an orange."), "Grab an apple and an orange.")


func test_knowledge_questions() -> void:
	assert_true(LineQuality.knowledge_asked("How do I get into the vault?"))
	assert_true(LineQuality.knowledge_asked("Who has the key?"))
	assert_false(LineQuality.knowledge_asked("Lovely weather today."))


func test_own_lines_and_pick_fresh() -> void:
	var entries := [
		{"kind": NpcMind.SEEN, "text": "You saw Player 1 pull on a mask!"},
		{"kind": NpcMind.SEEN, "text": "You said to Player 1: \"First line.\""},
		{"kind": NpcMind.CLAIM, "text": "Open the vault."},
		{"kind": NpcMind.SEEN, "text": "You said to Player 1: \"Second line.\""},
	]
	assert_eq(LineQuality.own_lines(entries), PackedStringArray(["First line.", "Second line."]))
	assert_true(LineQuality.is_own_line(entries[1]))
	assert_false(LineQuality.is_own_line(entries[0]))
	assert_eq(LineQuality.pick_fresh(["Second line.", "", "I'm not a robber!", "Something new."], PackedStringArray(["Second line."]), "teller"),
		"Something new.")


func test_prompt_puts_knowledge_first_and_lists_own_lines() -> void:
	await _setup()
	_unarmed()
	var director: TalkDirector = heist.get_node("TalkDirector")
	var t := _teller()
	me.global_position = t.global_position + Vector3(0, 0, 1.2)
	await wait_physics_frames(2)
	var m := director.mind_for(t)
	m.remember(NpcMind.SEEN, "You said to Player 1: \"I'm not a robber, I'm just the bank's friend\"", me.name.to_int(), "self", 1.0)
	var req := director.build_turn({"primary": t, "bystanders": [] as Array[Node3D], "peer": me.name.to_int(),
		"text": "How do I get into the vault?", "group": false, "depth": 0})
	assert_string_contains(req.user, "Use this first, briefly: You hold the vault key")
	assert_string_contains(req.user, "already said (never repeat these")
	assert_false(req.user.contains("- You said to Player 1"), "its own lines aren't in the memory list as a template")
	assert_string_contains(req.system, "never calls itself a robber")
	assert_string_contains(req.system, "Only my key opens it", "few-shot examples in the fixed prefix")
	req = director.build_turn({"primary": t, "bystanders": [] as Array[Node3D], "peer": me.name.to_int(),
		"text": "Lovely weather.", "group": false, "depth": 0})
	assert_false(req.user.contains("Use this first"), "small talk doesn't drag the vault in")


func test_a_repeated_model_line_is_replaced() -> void:
	await _setup()
	_unarmed()
	var director: TalkDirector = heist.get_node("TalkDirector")
	var t := _teller()
	director.mind_for(t).remember(NpcMind.SEEN, "You said to Player 1: \"I'm not a robber, I'm just the bank's friend\"",
		me.name.to_int(), "self", 1.0)
	var req := {"primary_role": "teller", "allowed": ["speak"], "text": "How do I get into the vault?", "peer": me.name.to_int(), "id": 9}
	var out := director._fresh_line(t, {"line": "I’m not a robber, I’m just the bank’s friend"}, req, "How do I get into the vault?")
	assert_ne(out, "")
	assert_false(LineQuality.near_repeat(out, PackedStringArray(["I'm not a robber, I'm just the bank's friend"])))
	assert_string_contains(out, "key", "the scripted vault answer stands in")
	assert_eq(director._fresh_line(t, {"line": "Only my key opens it."}, req, "x"), "Only my key opens it.", "a fresh line stays")


func test_accusations_are_not_bad_claims() -> void:
	assert_false(LineQuality.bad_claim("You're not the janitor. I saw you come in!", "concierge"))
	assert_true(LineQuality.bad_claim("I'm the janitor, honest.", "concierge"))


func test_a_repeated_key_answer_falls_back_to_knowledge() -> void:
	await _setup()
	var director: TalkDirector = heist.get_node("TalkDirector")
	var t := _teller()
	director.mind_for(t).remember(NpcMind.SEEN, "You said to Player 1: \"I can open it, but only with my key, and it takes a minute at the door.\"",
		me.name.to_int(), "self", 1.0)
	var req := {"primary_role": "teller", "allowed": ["speak"], "text": "Who has the key?", "peer": me.name.to_int(), "id": 4}
	var out := director._fresh_line(t, {"line": "I can open it, but only with my key, and it takes a minute at the door."}, req, "Who has the key?")
	assert_true(out in NpcRoles.knowledge_lines("teller"), "a knowledge answer, not 'Next in the queue': %s" % out)
	for role: String in ["teller", "concierge", "janitor", "customer", "guard", "manager"]:
		assert_false(NpcRoles.knowledge_lines(role).is_empty(), role)


func test_lines_drifting_into_another_script_are_caught() -> void:
	assert_true(LineQuality.foreign("I won't let you leave until you're干净"))
	assert_false(LineQuality.foreign("Okay, okay! Don’t hurt me… please."), "curly quotes and an ellipsis are fine")
	assert_false(LineQuality.foreign("Café au lait, señor?"), "accented Latin is fine")
