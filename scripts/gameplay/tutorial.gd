class_name Tutorial
extends Node
## The tutorial heist (#152): a guided heist in the practice warehouse.
## Spec: docs/superpowers/specs/2026-11-29-tutorial-heist-design.md
##
## Part 1: you're crew, and the bot Rook is secretly the saboteur.
## Part 2: you're the saboteur, and the bots are the crew.
##
## The host owns the step machine. A step is done when its heist event happens
## (made by a player, not a bot) or its check passes. A hint shows after
## HINT_AFTER seconds, and "skip this step" (F2) after SKIP_AFTER. The prompt is
## synced, so co-op players all see it; any player can complete a step.
##
## Solo, three bots (Rook, Ace, Mouse) fill the crew: host-local fake peers with
## real player bodies. They act through the same host requests as players
## (Network.act_as_bot), so they follow the same rules. They're scripted: they
## teleport between waypoints rather than path-find. Co-op has no bots.

signal part_finished(part: int)

const NetUtil := preload("res://scripts/net_util.gd")

const ROOK := 9101
const ACE := 9102
const MOUSE := 9103
const BOTS := {ROOK: "Rook", ACE: "Ace", MOUSE: "Mouse"}  # i18n-ignore (names)
## Where idle bots wait: on the street, out of the training guard's sight.
const PARK := Vector3(-4.5, 0.1, 3.0)
const HINT_AFTER := 20.0
const SKIP_AFTER := 60.0
## The guard lesson (spec step 4): the first time the training guard gets this
## suspicious, the prompt explains its "?" for GUARD_TIP_TIME seconds.
const GUARD_TIP_AT := 0.3
const GUARD_TIP_TIME := 6.0

## done: "event:a|b" (a heist event by a player), "started", "ended", "check:<name>", "wait:<s>".
const PART1: Array[Dictionary] = [
	{"id": "to_van", "prompt": "Walk to the green zone behind the van. {move} to move, {sprint} to sprint, {jump} to jump.",
		"hint": "The van is right behind you.", "done": "check:in_van_zone"},
	{"id": "start", "prompt": "Hold {interact} on the van's back doors to start the heist.",
		"hint": "Look at the van's back doors and hold E.", "done": "started"},
	{"id": "lockpicks", "prompt": "Take the lockpicks from the tool rack (hold {interact}), then pick the office lock.",
		"hint": "Follow the orange arrows to the office door.", "done": "event:door_picked|door_broken"},
	{"id": "camera", "prompt": "Drop the lockpicks ({drop}), take the laptop, and turn off the camera at the office panel.",
		"hint": "The panel is on the office's back wall.", "done": "event:cameras_disabled"},
	{"id": "vault", "prompt": "Swap the laptop for the drill and crack the mock vault.",
		"hint": "Drop with {drop}; the drill is on the rack. The vault is at the back of the warehouse.", "done": "event:vault_cracked"},
	{"id": "bag", "prompt": "Carry a bag to the green zone behind the van. Loot slows you down.",
		"hint": "Bags are in the vault. {drop} drops one if a guard is coming.", "done": "event:bag_secured"},
	{"id": "take", "prompt": "Ace is holding a bag. Hold {take} on Ace to take it, then secure it.",
		"hint": "Look at Ace and hold {take}.", "done": "event:bag_taken"},
	{"id": "tie", "prompt": "Grab the mannequin (keep holding {interact}). Mouse will tie it up while you hold it.",
		"hint": "Tying takes two people unless they're cowering in an alarm.", "done": "event:hostage_tied", "any": true},
	{"id": "untie", "prompt": "Ace got tied up while nobody was looking! Hold {interact} on Ace to untie him.",
		"hint": "Untying takes one person, 5 seconds.", "done": "check:ace_free"},
	{"id": "alarm", "prompt": "The camera is back ON, so someone switched it on. The alarm is going: get everyone to the van and leave!",
		"hint": "Hold {interact} on the van's back doors once you're in the green zone.", "done": "ended"},
	{"id": "reveal_1", "prompt": "Rook was the saboteur: he turned the camera back on and tied up Ace. Anyone can be the saboteur, and some heists have none at all. Watch who's alone.",
		"hint": "", "done": "wait:10"},
]
const PART2: Array[Dictionary] = [
	{"id": "sab_start", "prompt": "Part 2: this time YOU are the saboteur. Your tasks are in the corner ({toggle_secret}). Start the heist at the van.",
		"hint": "Hold {interact} on the van's back doors.", "done": "started"},
	{"id": "sab_camera", "prompt": "The crew turns the camera off. Once they've moved on, sneak in and turn it back ON with the laptop.",
		"hint": "Ace left the laptop by the office panel.", "done": "event:cameras_enabled"},
	{"id": "sab_alarm", "prompt": "Now get the alarm tripped: let the camera on the pole see you.",
		"hint": "Stand in front of the camera by the roller door.", "done": "event:alarm_raised", "any": true},
	{"id": "sab_clock", "prompt": "Run out the clock! Here the police arriving ends it. On a real job they storm in: stall the van, tip off the cops, keep the crew short of the score.",
		"hint": "Keep away from the crew and the guard.", "done": "ended"},
	{"id": "reveal_2", "prompt": "The saboteur wins. On a real job you win if the crew is caught, sealed in by SWAT, or drives off without the score. Now try it with friends!", "hint": "", "done": "wait:10"},
]
## Advanced training (#232): its own entry in the main menu, no bots.
const PART3: Array[Dictionary] = [
	{"id": "adv_start", "prompt": "Advanced training: you start UNMASKED, like a customer. Start the heist at the van.",
		"hint": "Hold {interact} on the van's back doors.", "done": "started"},
	{"id": "adv_tapes", "prompt": "The camera on the pole recorded your face as you walked in. Mask up out of sight ({mask}), then take the tapes from the recorder by the office panel.",
		"hint": "The office is staff-only: walk in like a customer, then mask up inside, away from the camera. The recorder is next to the panel.", "done": "event:tapes_taken", "any": true},
	{"id": "adv_takedown", "prompt": "The training guard has his back to you. Sneak up behind him and take him down ({takedown}).",
		"hint": "From behind and unseen, a takedown is silent. Crouch to sneak, and mind the camera on the pole: the laptop at the panel turns it off.", "done": "event:takedown", "any": true},
	{"id": "adv_done", "prompt": "That's the advanced course: casing, masks, tapes and takedowns. Good luck out there.",
		"hint": "", "done": "wait:8"},
]

# --- Synced (host -> everyone) -------------------------------------------------------
var part := 1
var step := 0
var prompt_text := ""
var hint_text := ""
var can_skip := false
var finished := false

var heist: Node
var game: Node

var _t := 0.0
var _busy := false  # host: a bot script is running
var _guard_tip_shown := false  # host: once per tutorial
var _ui: Label


## Host: set up the tutorial in this session (practice warehouse, bots if solo).
static func start(game_node: Node, heist_node: Node) -> Tutorial:
	var t := Tutorial.new()
	t.name = "Tutorial"
	t.game = game_node
	t.heist = heist_node
	game_node.add_child(t)
	return t


func _ready() -> void:
	add_to_group("tutorial")
	NetUtil.add_sync(self, [".:part", ".:step", ".:prompt_text", ".:hint_text", ".:can_skip", ".:finished"])
	_build_ui()
	if heist == null:
		heist = get_tree().get_first_node_in_group("heist")
	Network.session_ended.connect(queue_free)
	if multiplayer.is_server() and heist != null:
		heist.heist_event.connect(_on_event)
		heist.heist_started.connect(func() -> void: _on_event("started", {}))
		heist.heist_ended.connect(func(outcome: Dictionary) -> void: _on_event("ended", outcome))
		_setup_part(3 if Network.tutorial_part == 3 else 1)


## The steps of the current part.
func steps() -> Array[Dictionary]:
	match part:
		1: return PART1
		3: return PART3
	return PART2


func current() -> Dictionary:
	var s := steps()
	return s[step] if step < s.size() else {}


func _index_of(id: String) -> int:
	var s := steps()
	for i in s.size():
		if s[i].id == id:
			return i
	return step


func is_solo() -> bool:
	return multiplayer.get_peers().is_empty()


# --- Host: parts and steps -------------------------------------------------------------

func _setup_part(p: int) -> void:
	part = p
	finished = false
	var roles := get_tree().get_first_node_in_group("roles")
	if p == 3:
		# Advanced training (#232): the warehouse as drawn, no bots, no saboteur.
		heist.set_seed(0)
		heist.set_level("training")
		Network.bot_ids.clear()
		if roles:
			roles.forced_saboteur = -1
	elif p == 1:
		heist.set_seed(0)  # the warehouse as drawn: the prompts' directions stay true
		heist.set_level("training")
		if is_solo():
			_spawn_bots()
		if roles:
			roles.forced_saboteur = ROOK if is_solo() else Network.NOT_FORCED
	else:
		var first_sab: int = roles.current_saboteur() if roles else -1
		if roles:
			roles.forced_saboteur = _part2_saboteur(first_sab)
		heist.restart_heist()
		_place_bots_at_van()
	_enter(0)


## Part 2's saboteur: solo, you; co-op, someone other than part 1's (the host with 2).
func _part2_saboteur(first: int) -> int:
	if is_solo():
		return multiplayer.get_unique_id()
	var ids: Array[int] = [multiplayer.get_unique_id()]
	for peer in multiplayer.get_peers():
		ids.append(peer)
	ids.sort()
	for id in ids:
		if id != first:
			return id
	return ids[0]


func _enter(i: int) -> void:
	step = i
	_t = 0.0
	var s := current()
	prompt_text = s.get("prompt", "")
	hint_text = ""
	can_skip = false
	if s.is_empty():
		return
	print("[tutorial] part %d step %d: %s" % [part, step + 1, s.id])
	_on_enter(s.id)


func _advance() -> void:
	print("[tutorial] done: %s" % current().get("id", "?"))
	if step + 1 < steps().size():
		_enter(step + 1)
		return
	part_finished.emit(part)
	_part_done.rpc(part)
	if part == 1:
		_setup_part(2)
	elif part == 3:
		finished = true
		prompt_text = I18n.pack("Advanced training complete! Leave from the pause menu, or play again.")
		print("[tutorial] finished")
	else:
		finished = true
		prompt_text = I18n.pack("Tutorial complete! Advanced training is in the main menu when you want it. Leave from the pause menu, or play again.")
		print("[tutorial] finished")


## Every player: a part is finished. Saved to the profile, rewarded once (#153).
@rpc("authority", "call_local", "reliable")
func _part_done(p: int) -> void:
	if p == 3:
		if Profile.complete_advanced():
			print("[tutorial] advanced training complete: rewards granted")
		return
	if Profile.complete_tutorial(p):
		print("[tutorial] part %d complete: rewards granted" % p)


## Host: skip the current step (offered after SKIP_AFTER seconds).
func skip_step() -> void:
	if multiplayer.is_server() and not finished:
		print("[tutorial] skipped: %s" % current().get("id", "?"))
		_advance()


@rpc("any_peer", "call_local", "reliable")
func request_skip() -> void:
	if multiplayer.is_server() and can_skip:
		skip_step()


func _on_event(kind: String, data: Dictionary) -> void:
	if not multiplayer.is_server() or finished:
		return
	if kind == "started" and part == 3:
		_unmask_everyone()  # Advanced training: casing, this part only (#232)
		heist.office_door_open = true  # the lesson is masks and tapes, not lockpicks
	# Too early an alarm in part 1 (or any in part 3): say so, then call it off so
	# the lesson can go on.
	if kind == "alarm_raised" and ((part == 1 and current().get("id", "") != "alarm") or part == 3):
		_calm_alarm()
		return
	# Part 3 teaches the quiet takedown: a loud one doesn't count (#232).
	if kind == "takedown" and part == 3 and not data.get("silent", false):
		_interject(I18n.pack("That was loud. From behind and unseen, a takedown is silent: try again."), 4.0)
		return
	# Part 3: the heist ended early (busted, or escaped before the end): back to
	# the start of the course, no reward (#232).
	if kind == "ended" and part == 3 and current().get("id", "") != "adv_done":
		_restart_advanced.call_deferred()
		return
	if kind == "alarm_raised" and part == 2:
		heist.time_left = minf(heist.time_left, 6.0 if Network.dev_tutorial_run else 30.0)
		if current().get("id", "") == "sab_camera":
			_enter(_index_of("sab_clock"))  # tripped it early: straight to running the clock
			return
	# The heist ended before its step (escaped early, or everyone got caught):
	# go to the part's reveal instead of getting stuck.
	if kind == "ended" and current().get("done", "") != "ended" and not current().get("id", "").begins_with("reveal"):
		_enter(steps().size() - 1)
		return
	var done: String = current().get("done", "")
	if done == kind or (done.begins_with("event:") and kind in done.substr(6).split("|")):
		if done.begins_with("event:") and not current().get("any", false) and Network.is_bot(int(data.get("by", 0))):
			return  # the bots don't do your steps for you
		_advance()


func _calm_alarm() -> void:
	var msg := I18n.pack("Spotted! In a real heist that starts the police timer. (Training: calling it off.)")
	prompt_text = msg
	await get_tree().create_timer(3.0).timeout
	heist.cancel_alarm()
	if prompt_text == msg:  # not already replaced by the next step
		prompt_text = current().get("prompt", "")


## Host: show `text` in place of the step's prompt for a while, then put it back.
func _interject(text: String, seconds: float) -> void:
	prompt_text = text
	await get_tree().create_timer(seconds).timeout
	if prompt_text == text:
		prompt_text = current().get("prompt", "")


## Host: is a guard getting suspicious (its "?" filling) but not yet alarmed?
func _guard_suspicious() -> bool:
	for g in heist.get_guards():
		if is_instance_valid(g) and not g.alerted and g.suspicion >= GUARD_TIP_AT:
			return true
	return false


func _process(delta: float) -> void:
	_draw_ui()
	if not multiplayer.is_server() or finished or current().is_empty():
		return
	_t += delta
	var s := current()
	if _t >= HINT_AFTER and hint_text == "" and s.hint != "":
		hint_text = s.hint
	can_skip = _t >= SKIP_AFTER
	var done: String = s.done
	if done.begins_with("wait:") and _t >= (2.0 if Network.dev_tutorial_run else done.substr(5).to_float()):
		_advance()
	elif done == "check:in_van_zone" and _a_player_in_van_zone():
		_advance()
	elif done == "check:ace_free" and not _is_tied(ACE) and _t > 0.5:
		_advance()
	if not _guard_tip_shown and _guard_suspicious():
		_guard_tip_shown = true
		_interject(I18n.pack("The ? over the guard means it has seen you. Step out of its sight and it calms down; stay, and it raises the alarm."), GUARD_TIP_TIME)
	_bots_tick()
	if can_skip and (Input.is_key_pressed(KEY_F2) or Input.is_joy_button_pressed(0, JOY_BUTTON_DPAD_DOWN)):
		skip_step()


func _a_player_in_van_zone() -> bool:
	for p in heist.get_players():
		if not Network.is_bot(p.name.to_int()) and heist.in_van_zone(p.global_position):
			return true
	return false


func _is_tied(id: int) -> bool:
	var r := get_tree().get_first_node_in_group("restraints")
	return r != null and r.is_tied(id)


# --- Bots ---------------------------------------------------------------------------------

func _exit_tree() -> void:
	Network.dev_tutorial = false  # a later session is a normal heist again
	Network.tutorial_part = 1
	for id: int in BOTS:
		Network.bot_ids.erase(id)
		Network.bot_names.erase(id)

func _spawn_bots() -> void:
	Network.bot_ids.clear()
	for id: int in BOTS:
		Network.bot_ids.append(id)
		Network.bot_names[id] = BOTS[id]
		if game != null and game.has_method("spawn_bot"):
			game.spawn_bot(id)
	_place_bots_at_van()


func _bot(id: int) -> Node3D:
	return heist.get_player(id)


func _put(id: int, pos: Vector3) -> void:
	var b := _bot(id)
	if b != null:
		b.global_position = pos


func _place_bots_at_van() -> void:
	var i := 0
	for id: int in BOTS:
		_put(id, PARK + Vector3(-1.5 * i, 0, 0))
		i += 1


## A bot uses `target` via the host's normal request (as if it held E).
func _bot_interact(id: int, target: String) -> void:
	Network.act_as_bot(id, func() -> void: heist.request_interact(target))


func _bot_drop(id: int) -> void:
	Network.act_as_bot(id, func() -> void: heist.request_drop())


## Bring bot `id` next to a carryable and pick it up. Returns false if it's gone.
func _bot_pick(id: int, item: Node3D) -> bool:
	if item == null or not item.is_pickable():
		return false
	_put(id, item.global_position + Vector3(0.8, 0.1 - item.global_position.y, 0))
	_bot_interact(id, "item:" + item.name)
	return heist.carried_item(id) == item


func _tool(tool_id: String) -> Node3D:
	for t in heist.get_tools():
		if t.tool_id == tool_id:
			return t
	return null


## Advanced training (#232): the heist ended before the course did. A fresh
## heist, back to the first step.
func _restart_advanced() -> void:
	if finished or part != 3:
		return
	heist.restart_heist()
	_enter(0)


## The prompt's heading: "TRAINING 1/2 — " for the tutorial, "ADVANCED
## TRAINING — " for Part 3 (translated).
func heading() -> String:
	if part == 3:
		return tr("ADVANCED TRAINING — %s") % I18n.show(prompt_text)
	return tr("TRAINING %d/2 — %s") % [part, I18n.show(prompt_text)]


## Advanced training (#232): every player starts unmasked, like a customer.
func _unmask_everyone() -> void:
	var ids := PackedInt32Array()
	for p in heist.get_players():
		var id: int = p.name.to_int()
		if not Network.is_bot(id):
			ids.append(id)
	heist.unmasked_ids = ids


## Advanced training: the pole camera "saw" everyone who walked in unmasked.
func _tape_the_unmasked() -> void:
	for id: int in heist.unmasked_ids:
		heist.record_face(id)


## What the bots do when a step starts (solo only).
func _on_enter(id: String) -> void:
	if id == "adv_tapes":
		_tape_the_unmasked()
	if Network.bot_ids.is_empty():
		return
	match id:
		"bag":
			_rook_sabotages()
		"take":
			_ace_carries_a_bag()
		"untie":
			_ace_gets_tied()
		"alarm":
			heist.raise_alarm("A security camera spotted the crew!")
			heist.time_left = minf(heist.time_left, 45.0)
			for b: int in BOTS:
				_put(b, Vector3(-1.5 + (b - ROOK) * 1.5, 0.1, 5.2))  # waiting in the green zone
		"sab_camera":
			_crew_turns_cameras_off()


## Part 1, the saboteur's move: while you're busy, Rook turns the camera back on.
func _rook_sabotages() -> void:
	_busy = true
	await get_tree().create_timer(4.0).timeout
	var laptop := _tool("laptop")
	if laptop != null and heist.carried_item(ROOK) == null and _bot_pick(ROOK, laptop):
		var panel: Node3D = heist.level.obstacles.get("panel")
		_put(ROOK, Vector3(panel.global_position.x, 0.1, panel.global_position.z + 1.3))
		await get_tree().physics_frame
		if not heist.cameras_on:
			_bot_interact(ROOK, "panel")
		_bot_drop(ROOK)
	_put(ROOK, PARK + Vector3(-1.5, 0, 0))  # back outside, out of the guard's sight
	_busy = false


func _ace_carries_a_bag() -> void:
	for b in heist.level.bags:
		if b.is_pickable() and _bot_pick(ACE, b):
			break
	_put(ACE, Vector3(3.5, 0.1, 2.5))  # by the van, not in the green zone


func _ace_gets_tied() -> void:
	var r := get_tree().get_first_node_in_group("restraints")
	if heist.carried_item(ACE) != null:
		_bot_drop(ACE)
	_put(ACE, Vector3(-9, 0.1, -12.5))  # in the office, where the guard can't see
	if r != null and not r.is_tied(ACE):
		r.tied_ids.append(ACE)  # done off-screen, by the saboteur
		r.tied_ids = r.tied_ids.duplicate()


## Part 2: Rook picks the office lock, Ace kills the camera and leaves the laptop
## by the panel, then they all go to the vault.
func _crew_turns_cameras_off() -> void:
	_busy = true
	await get_tree().create_timer(1.0).timeout
	var o: Dictionary = heist.level.obstacles
	if _bot_pick(ROOK, _tool("lockpicks")):
		_put(ROOK, Vector3(o.office_door.global_position.x, 0.1, o.office_door.global_position.z + 1.2))
		await get_tree().physics_frame
		_bot_interact(ROOK, "office_door")
		_bot_drop(ROOK)
	await get_tree().create_timer(1.0).timeout
	if _bot_pick(ACE, _tool("laptop")):
		_put(ACE, Vector3(o.panel.global_position.x, 0.1, o.panel.global_position.z + 1.3))
		await get_tree().physics_frame
		_bot_interact(ACE, "panel")
		_bot_drop(ACE)
	for b: int in BOTS:
		_put(b, Vector3(1 + (b - ROOK) * 1.2, 0.1, -12.5))  # at the vault
	_busy = false


## Every frame on the host: Mouse ties the mannequin while you hold it.
func _bots_tick() -> void:
	if Network.bot_ids.is_empty():
		return
	if current().get("id", "") == "tie":
		var m: Civilian = null
		for c in heist.get_civilians():
			if c.inert:
				m = c
		var hostages = heist.get_hostages()
		if m != null and m.cstate == Civilian.CState.HELD and not hostages.actions.has(MOUSE):
			_put(MOUSE, m.global_position + Vector3(-1.0, 0.1, 0.4))
			hostages._start(MOUSE, "tie_civ:" + m.name)


# --- Every peer: the prompt -----------------------------------------------------------------

func _build_ui() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 5
	add_child(layer)
	_ui = Label.new()
	_ui.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_ui.autowrap_mode = TextServer.AUTOWRAP_WORD
	_ui.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_ui.offset_left = -420
	_ui.offset_right = 420
	_ui.offset_top = 300
	_ui.add_theme_font_size_override("font_size", 22)
	_ui.add_theme_color_override("font_color", Color(1, 0.88, 0.35))
	_ui.add_theme_color_override("font_outline_color", Color.BLACK)
	_ui.add_theme_constant_override("outline_size", 6)
	layer.add_child(_ui)


func _draw_ui() -> void:
	if _ui == null:
		return
	# Prompts are synced as English keys; each player sees their own language.
	var lines := PackedStringArray([heading()])
	if hint_text != "":
		lines.append(tr("Hint: %s") % I18n.show(hint_text))
	if can_skip:
		lines.append(tr("[{skip}] Skip this step"))
	_ui.text = Glyphs.fill("\n".join(lines))  # button names for the device in use
