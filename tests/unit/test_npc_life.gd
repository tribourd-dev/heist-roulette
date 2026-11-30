extends GutTest
## NPC life: rigged bodies (NpcBody), poses from synced state, NPC-to-NPC chats
## with overheard intel, and chatting NPCs up (NpcTalk, NpcLines).

const HeistScript := preload("res://scripts/gameplay/heist.gd")
const GuardScript := preload("res://scripts/gameplay/guard.gd")
const JOB := {"item": "The vault key card", "where": "on the antechamber guard"}
## Every fact intel can use (NpcTalk.facts_for).
const FACTS := {"item": "The vault key card", "where": "on the antechamber guard", "guards": "3",
	"shift_change": "yes", "patrol_car": "yes", "power_flicker": "yes"}

var heist: Node
var me: Node3D


func before_each() -> void:
	heist = HeistScript.new()
	add_child_autofree(heist)
	heist.players_root = Node3D.new()
	add_child_autofree(heist.players_root)
	me = Node3D.new()
	me.name = str(multiplayer.get_unique_id())
	heist.players_root.add_child(me)
	me.global_position = Vector3(20, 0, 20)
	heist._swap_level("bank")
	heist.reset_state()
	heist.casing_enabled = true
	heist.start_heist()
	for g in heist.get_guards():
		g.process_mode = Node.PROCESS_MODE_DISABLED
	for c in heist.get_civilians():
		c.process_mode = Node.PROCESS_MODE_DISABLED


func _talk() -> NpcTalk:
	return heist.get_node("NpcTalk")


# --- Bodies -------------------------------------------------------------------------

func test_every_clip_the_game_asks_for_exists() -> void:
	var lib := NpcBody.library()
	for pose: String in NpcBody.POSES:
		assert_true(lib.has_animation(NpcBody.clip_for(pose)), "pose %s -> %s" % [pose, NpcBody.clip_for(pose)])
	for role: String in NpcBody.ROLES:
		var r: Dictionary = NpcBody.ROLES[role]
		for k in ["idle", "walk", "run"]:
			assert_true(lib.has_animation(r[k]), "%s %s clip %s" % [role, k, r[k]])
	assert_gt(lib.get_animation_list().size(), 80, "both libraries merged")


func test_locomotion_by_speed() -> void:
	assert_eq(NpcBody.locomotion(0.0, "I", "W", "R"), "I")
	assert_eq(NpcBody.locomotion(NpcBody.WALK_AT, "I", "W", "R"), "W")
	assert_eq(NpcBody.locomotion(GuardScript.WALK_SPEED, "I", "W", "R"), "W", "a patrolling guard walks")
	assert_eq(NpcBody.locomotion(GuardScript.CHASE_SPEED, "I", "W", "R"), "R", "a chasing guard runs")
	assert_eq(NpcBody.locomotion(Civilian.WALK_SPEED, "I", "W", "R"), "W")


func test_same_npc_same_build_on_every_peer() -> void:
	var a := NpcBody.for_role("civilian", "Customer3", Color.RED)
	var b := NpcBody.for_role("civilian", "Customer3", Color.RED)
	assert_eq(a.female, b.female)
	assert_eq(a.height, b.height)
	assert_between(a.height, 0.93, 1.07)
	assert_eq(a.tint, Color.RED, "civilians keep their colour")
	var g := NpcBody.for_role("guard", "GuardHall")
	assert_eq(g.walk_clip, "Walk_Formal")
	assert_gt(g.cap_color.a, 0.0, "guards wear a cap")
	var seen := {}
	for i in 20:
		var n := NpcBody.for_role("civilian", "Customer%d" % i)
		seen[n.female] = true
		n.free()
	assert_eq(seen.size(), 2, "both bodies turn up in a crowd")
	for n in [a, b, g]:
		n.free()


func test_headless_builds_no_model_but_forced_build_animates() -> void:
	var lazy := NpcBody.for_role("guard", "G")
	add_child_autofree(lazy)
	assert_false(lazy.is_built(), "headless: no model (servers, CI)")
	var body := NpcBody.for_role("civilian", "C")
	body.force_build = true
	add_child_autofree(body)
	assert_true(body.is_built())
	assert_not_null(body.find_child("GeneralSkeleton", true, false), "retargeted to the humanoid profile")
	body.set_pose("tied")
	body._process(1.0 / 60.0)  # one frame, not timing-dependent
	assert_eq(body.current_clip(), "LayToIdle@0.00", "tied: held face down")
	body.set_pose("phone")
	body._process(1.0 / 60.0)  # one frame, not timing-dependent
	assert_eq(body.current_clip(), "Idle_TalkingPhone")
	body.set_pose("")
	body._process(1.0 / 60.0)  # one frame, not timing-dependent
	assert_eq(body.current_clip(), "Idle", "standing still: idle")


func test_npcs_get_a_body() -> void:
	for g in heist.get_guards():
		assert_not_null(g.npc_body, g.name)
	for c in heist.get_civilians():
		assert_not_null(c.npc_body, c.name)


# --- Poses from synced state --------------------------------------------------------

func test_guard_poses() -> void:
	assert_eq(GuardScript.pose_for(true, false, true, false), "tied")
	assert_eq(GuardScript.pose_for(false, true, true, false), "hands_up")
	assert_eq(GuardScript.pose_for(false, false, true, false), "out")
	assert_eq(GuardScript.pose_for(false, false, false, true), "talk")
	assert_eq(GuardScript.pose_for(false, false, false, false), "", "patrolling: walk/idle by speed")


func test_civilian_poses_and_activities() -> void:
	assert_eq(Civilian.pose_for(Civilian.CState.PANIC, false, "", false), "cower")
	assert_eq(Civilian.pose_for(Civilian.CState.TIED, false, "", false), "tied")
	assert_eq(Civilian.pose_for(Civilian.CState.TIED, false, "", true), "phone", "sneaking a call while tied")
	assert_eq(Civilian.pose_for(Civilian.CState.CALL, false, "", false), "phone")
	assert_eq(Civilian.pose_for(Civilian.CState.OUT, true, "", false), "hands_up")
	assert_eq(Civilian.pose_for(Civilian.CState.OUT, false, "", false), "out")
	assert_eq(Civilian.pose_for(Civilian.CState.IDLE, false, "lean", false), "lean")
	assert_eq(Civilian.pose_for(Civilian.CState.RUN, false, "lean", false), "", "running: sprint by speed")
	for t: String in Civilian.ACTIVITIES:
		for roll in [0.0, 0.5, 0.999]:
			var a := Civilian.activity_for(t, roll)
			assert_true(a == "" or NpcBody.POSES.has(a), "%s %s" % [t, a])
			assert_ne(a, "phone", "a phone always means calling the police")


func test_staff_poses() -> void:
	assert_eq(Teller.pose_for(0.5, true, 0.0), "work", "opening the vault")
	assert_eq(Teller.pose_for(1.0, false, 0.0), "", "done opening: back on their feet")
	assert_eq(Teller.pose_for(0.0, true, 0.0), "hands_up")
	assert_eq(Teller.pose_for(0.0, true, 2.0), "", "walking along when escorted")


# --- Lines --------------------------------------------------------------------------

func _placeholders(fmt: String) -> int:
	return fmt.count("%s")


func test_every_line_has_the_facts_it_needs() -> void:
	var all: Array = NpcLines.GUARD_CHATS + NpcLines.GUARD_INTEL + NpcLines.CIVILIAN_CHATS + NpcLines.CIVILIAN_INTEL
	for chat in all:
		var filled := NpcLines.fill_chat(chat, FACTS)
		assert_false(filled.is_empty(), str(chat))
		for l in filled:
			assert_eq(_placeholders(l[0]), l[1].size(), l[0])
			assert_false((l[0] % l[1]).contains("%s"))
	for line in NpcLines.CHAT_INTEL:
		var f := NpcLines.fill(line, FACTS)
		assert_eq(_placeholders(f[0]), f[1].size())
		assert_true(NpcLines.fill(line, {}).is_empty(), "no facts: no intel line")
	assert_eq(NpcLines.fill(["Shift's soon.", "?shift_change"], {"shift_change": "yes"}), ["Shift's soon.", []], "a ?fact is needed, not filled in")


## Item names are capitalised and places are bare ("vault", "count room"), so
## every %s for one sits at the start of a line or after a colon or dash.
func test_intel_reads_right_with_every_levels_jobs() -> void:
	var lines: Array = []
	for chat in NpcLines.GUARD_INTEL + NpcLines.CIVILIAN_INTEL:
		lines.append_array(chat)
	lines.append_array(NpcLines.CHAT_INTEL)
	for line in lines:
		if line is String:
			continue
		var fmt: String = line[0]
		var at := fmt.find("%s")
		while at != -1:
			var before := fmt.substr(maxi(0, at - 2), mini(at, 2))
			assert_true(at == 0 or before in [": ", "— "], "'%s' before %%s in: %s" % [before, fmt])
			at = fmt.find("%s", at + 2)
	for id: String in Levels.ORDER:
		var lvl := Levels.create(id)
		for job in lvl.jobs():
			var facts := NpcTalk.job_facts(job)
			assert_false(facts.is_empty(), "%s %s has a name and a place" % [id, job.id])
			for line in lines:
				var f := NpcLines.fill(line, facts)
				if not f.is_empty():
					assert_false((f[0] % f[1]).contains("%s"))
		lvl.free()


func test_line_time_is_readable() -> void:
	assert_between(NpcLines.line_time("Hm?"), 2.2, 2.3)
	assert_eq(NpcLines.line_time("x".repeat(500)), 6.0)


func test_intel_is_true_and_only_with_a_job() -> void:
	var job_chat: Array = NpcLines.GUARD_INTEL.filter(func(c: Array) -> bool: return not NpcLines.fill_chat(c, JOB).is_empty())
	assert_eq(job_chat.size(), 1, "one guard chat needs only the job")
	var text := ""
	for l in NpcLines.fill_chat(job_chat[0], JOB):
		text += (l[0] % l[1]) + " "
	assert_string_contains(text, JOB.item)
	assert_string_contains(text, JOB.where)
	var shift := NpcTalk.pick_chat("guard", {"shift_change": "yes"}, 0.0, 0.0)
	assert_string_contains(shift[0][0], "shift change", "the planned surprise: news the brief doesn't give")
	var banter := NpcTalk.pick_chat("guard", {}, 0.0, 0.0)
	assert_eq(banter, NpcLines.fill_chat(NpcLines.GUARD_CHATS[0], {}), "no facts: banter")
	assert_eq(NpcTalk.pick_chat("guard", FACTS, 0.99, 0.0), banter, "unlucky roll: banter")
	assert_eq(NpcTalk.job_facts({"name": "The tiara", "where": "stock room"}), {"item": "The tiara", "where": "stock room"})
	assert_eq(NpcTalk.job_facts({}), {})


func test_facts_stay_true() -> void:
	var job := {"name": "The tiara", "where": "stock room"}
	assert_eq(NpcTalk.facts_for(job, true, "", 0), {"item": "The tiara", "where": "stock room"})
	assert_false(NpcTalk.facts_for(job, false, "", 0).has("item"), "the job's done or lost: nobody says it's still there")
	assert_eq(NpcTalk.facts_for({}, true, "patrol_car", 2), {"patrol_car": "yes", "guards": "2"})
	assert_eq(NpcTalk.facts_for({}, true, "", 0), {}, "nothing to tell")


func test_chat_replies() -> void:
	var busy := NpcTalk.reply("guard", "", FACTS, true, 0.0, 0.0)
	assert_true(busy[0] in NpcLines.CHAT_GUARD_BUSY, "a pestered guard brushes you off")
	var tired := NpcTalk.reply("civilian", "nosy", FACTS, true, 0.0, 0.0)
	assert_true(tired[0] in NpcLines.CHAT_CIVILIAN_BUSY, "so does a pestered customer: no intel to farm")
	var bold := NpcTalk.reply("civilian", "bold", FACTS, false, 0.0, 0.0)
	assert_true(bold[0] in NpcLines.CHAT_CIVILIAN.bold, "bold people give nothing away")
	var slip := NpcTalk.reply("civilian", "nosy", JOB, false, 0.0, 0.0)
	assert_eq(slip[1], [JOB.item, JOB.where], "a lucky chat lets the job slip")
	var news := NpcTalk.reply("civilian", "calm", {"power_flicker": "yes"}, false, 0.0, 0.0)
	assert_string_contains(news[0], "flickering")
	var roll := (NpcTalk.CHAT_INTEL_CHANCE + NpcTalk.SMOOTH_INTEL_CHANCE) / 2.0
	assert_true(NpcTalk.reply("guard", "", JOB, false, roll, 0.0)[0] in NpcLines.CHAT_GUARD)
	assert_eq(NpcTalk.reply("guard", "", JOB, false, roll, 0.0, true)[1].size(), 2, "a Smooth Talker hears more")
	assert_true(NpcTalk.reply("staff", "manager", {}, false, 0.0, 0.0)[0] in NpcLines.CHAT_STAFF.manager)
	assert_true(NpcTalk.reply("staff", "clerk", {}, false, 0.0, 0.0)[0] in NpcLines.CHAT_STAFF.clerk)
	assert_eq(NpcTalk.speaker_name("staff", "pit boss"), "Pit boss")
	assert_eq(NpcTalk.speaker_name("staff", "dealer"), "Dealer")
	assert_eq(NpcTalk.speaker_name("guard", ""), "Guard")
	var clerk := Civilian.new()
	clerk.staff = true
	assert_eq(NpcTalk.kind_of(clerk), "staff", "dealers, clerks and mechanics chat as staff")
	clerk.free()


# --- In the heist -------------------------------------------------------------------

func test_no_chats_on_the_scripted_layouts() -> void:
	assert_false(NpcTalk.meets_allowed(0, "bank"), "seed 0: tests and dev runs play the same every time")
	assert_false(NpcTalk.meets_allowed(5, "training"))
	assert_true(NpcTalk.meets_allowed(5, "bank"))


func test_two_guards_who_meet_stop_and_chat_then_walk_on() -> void:
	heist.layout_seed = 7
	var gs: Array = heist.get_guards()
	var a: Node3D = gs[0]
	var b: Node3D = gs[1]
	b.global_position = a.global_position + Vector3(1.5, 0, 0)
	assert_true(a.can_chat() and b.can_chat())
	var talk := _talk()
	talk._rng.seed = 1
	for i in 40:
		talk._try_meet([a, b], "guard")
		if talk.chat_count() > 0:
			break
	assert_eq(talk.chat_count(), 1, "they strike up a chat")
	assert_true(a.chatting and b.chatting)
	for i in 20:
		talk._try_meet([a, b], "guard")
	assert_eq(talk.chat_count(), 1, "already chatting: no second, overlapping chat")
	assert_eq(GuardScript.pose_for(false, false, false, a.chatting), "talk")
	talk._step_chats(0.0)  # the first line
	var bubble := a.get_node_or_null("SpeechBubble") as Label3D
	assert_not_null(bubble, "the first speaker's line shows over his head")
	assert_ne(bubble.text, "")
	# A chat ends when one of them is pulled away (an alarm, a noise, a takedown).
	b.knock_out(5.0)
	talk._step_chats(0.1)
	assert_eq(talk.chat_count(), 0)
	assert_false(a.chatting, "his partner went down: he stops talking")
	assert_false(talk._free(a), "and won't chat again for a while")


func test_no_chat_through_a_wall() -> void:
	var gs: Array = heist.get_guards()
	var a: Node3D = gs[0]
	var b: Node3D = gs[1]
	a.process_mode = Node.PROCESS_MODE_INHERIT
	b.process_mode = Node.PROCESS_MODE_INHERIT
	b.global_position = a.global_position + Vector3(2.0, 0, 0)
	await wait_physics_frames(2)
	var talk := _talk()
	assert_true(talk._in_sight(a, b), "nothing between them")
	var wall := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.2, 3, 3)
	shape.shape = box
	wall.add_child(shape)
	add_child_autofree(wall)
	wall.global_position = a.global_position + Vector3(1.0, 1.5, 0)
	await wait_physics_frames(2)
	assert_false(talk._in_sight(a, b), "a wall between them: no chat")


func test_held_poses_dont_loop() -> void:
	var lib := NpcBody.library()
	assert_eq(lib.get_animation("Death01").loop_mode, Animation.LOOP_NONE, "out cold: collapses once and stays down")
	assert_ne(lib.get_animation("Idle").loop_mode, Animation.LOOP_NONE, "idles loop")


func test_a_guard_in_a_chat_isnt_pulled_into_another() -> void:
	var g: Node3D = heist.get_guards()[0]
	assert_true(g.can_chat())
	g.start_chat(g.global_position + Vector3(2, 0, 0), 10.0)
	assert_false(g.can_chat(), "already talking")


func test_a_customer_chat_breaks_off_when_they_leave_idle() -> void:
	var civs: Array = []
	for c in heist.get_civilians():
		if not c.staff:
			civs.append(c)
	var talk := _talk()
	talk._begin([civs[0], civs[1]], NpcLines.fill_chat(NpcLines.CIVILIAN_CHATS[1], {}))
	talk._step_chats(0.0)
	assert_eq(talk.chat_count(), 1)
	civs[0].cstate = Civilian.CState.HELD  # held up mid-sentence
	talk._step_chats(0.1)
	assert_eq(talk.chat_count(), 0, "the chat ends")
	assert_eq(civs[1].activity, "", "and the other one stops talking to them")


func test_a_chatting_guard_is_slower_to_notice() -> void:
	assert_eq(GuardScript.noticing_rate(2.0, false), 2.0)
	assert_eq(GuardScript.noticing_rate(2.0, true), 2.0 * GuardScript.CHAT_FOCUS, "distracted: slower")
	assert_lt(GuardScript.CHAT_FOCUS, 1.0)
	assert_true(GuardScript.keeps_chatting(true, 0.1), "a glimpse doesn't break off the chat")
	assert_false(GuardScript.keeps_chatting(true, GuardScript.CHAT_BREAK), "suspicious enough: he stops and looks")
	assert_false(GuardScript.keeps_chatting(false, 0.0))
	var g: Node3D = heist.get_guards()[0]
	g.start_chat(g.global_position + Vector3(2, 0, 0), 10.0)
	g.suspicion = 0.5
	assert_false(g.can_chat(), "a suspicious guard doesn't stop for chats")
	g.suspicion = 0.0
	g.process_mode = Node.PROCESS_MODE_INHERIT  # back in the physics world
	await wait_physics_frames(1)
	g.start_chat(g.global_position + Vector3(2, 0, 0), 10.0)
	heist.raise_alarm("test")
	await wait_physics_frames(2)
	assert_false(g.chatting, "the alarm ends any small talk")


func test_chatting_up_a_customer_and_a_guard() -> void:
	heist.unmasked_ids.append(multiplayer.get_unique_id())
	var talk := _talk()
	var c: Civilian = null
	for civ in heist.get_civilians():
		if not civ.staff:
			c = civ
	me.global_position = c.global_position + Vector3(1.5, 0, 0)
	talk.chat_with(multiplayer.get_unique_id(), c)
	assert_eq(c.activity, "talk", "they stop to answer")
	assert_not_null(c.get_node_or_null("SpeechBubble"))
	var g: Node3D = heist.get_guards()[0]
	me.global_position = g.global_position + Vector3(1.5, 0, 0)
	var info := talk.get_interaction("guard:" + g.name, multiplayer.get_unique_id())
	assert_eq(info.get("time", -1.0), NpcTalk.CHAT_TIME, "unmasked and close: chat with the guard")
	for i in NpcTalk.CHAT_LIMIT:
		talk.chat_with(multiplayer.get_unique_id(), g)
	assert_true(g.chatting, "he stops for you")
	g.end_chat()
	talk.chat_with(multiplayer.get_unique_id(), g)
	assert_false(g.chatting, "pestered: he walks on")
	var text: String = (g.get_node("SpeechBubble") as Label3D).text
	var busy := []
	for l in NpcLines.CHAT_GUARD_BUSY:
		busy.append(I18n.t(l))
	assert_true(text in busy, text)
	# Customers have the same limit: nobody can be pinned in place.
	for i in NpcTalk.CHAT_LIMIT - 1:
		c.end_chat()
		talk.chat_with(multiplayer.get_unique_id(), c)
	c.end_chat()
	talk.chat_with(multiplayer.get_unique_id(), c)
	assert_eq(c.chat_left, 0.0, "pestered: they don't stop for you")
	var said: String = (c.get_node("SpeechBubble") as Label3D).text
	var brush := []
	for l in NpcLines.CHAT_CIVILIAN_BUSY:
		brush.append(I18n.t(l))
	assert_true(said in brush, said)
	heist.unmasked_ids.clear()
	assert_eq(talk.get_interaction("guard:" + g.name, multiplayer.get_unique_id()), {}, "masked: no small talk")
