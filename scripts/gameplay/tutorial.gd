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
## Casing (part 1): a guard's or camera's meter this full while you trespass
## unmasked counts as "noticed" (about 1 s for the pole camera, 2 s for the guard).
const CASE_NOTICED := 0.25
## Where the tied mannequin gets propped up for the body step: in front of the
## west end of the training guard's rail (he sees it walking west, within about
## 4 s), and out of the pole camera's range (13 m), which Rook has switched back
## on by now: the lesson is the guard, not the camera.
const BODY_SPOT := Vector3(-4.0, 0.0, -5.0)
## Field training (#280): the police timer never drops below this during the
## hostage step, so the assault waits for its own step.
const HOSTAGE_TIME_FLOOR := 60.0

## done: "event:a|b" (a heist event by a player), "started", "ended", "check:<name>", "wait:<s>".
const PART1: Array[Dictionary] = [
	{"id": "start", "prompt": "Hold {interact} on the van's open back to start the heist. {move} to move, {sprint} to sprint, {jump} to jump.",
		"hint": "The van is right behind you.", "done": "started"},
	{"id": "case", "prompt": "You're UNMASKED: out here you're just a customer, and nobody minds. Now wander into the STAFF ONLY bay where the guard paces, and watch the HUD.",
		"hint": "The yellow STAFF ONLY floor is right of the roller door as you walk in.", "done": "check:trespass_noticed"},
	{"id": "mask", "prompt": "Noticed! STAFF ONLY on the banner, an arc round your crosshair, a \"?\" filling up. Unmasked, they're slower to notice, but stay and they still call it in. Get out of sight, then hold {mask} to mask up.",
		"hint": "Walk back out through the roller door, then hold {mask}.", "done": "event:masked_up"},
	{"id": "lockpicks", "prompt": "Take the lockpicks from the tool rack (hold {interact}), then pick the office lock.",
		"hint": "Follow the orange arrows to the office door. The lock is a little puzzle: push each stiff pin up until it trembles, then let go.", "done": "event:door_picked|door_broken"},
	{"id": "camera", "prompt": "Drop the lockpicks ({drop}), take the laptop, and turn off the camera at the office panel.",
		"hint": "The panel is on the office's back wall. It wants a 3-symbol password: a tick is in the right place, a dot is in the wrong one.", "done": "event:cameras_disabled"},
	{"id": "sightline", "prompt": "The camera's off. The guard isn't. Let him see you: his \"?\" fills, then he WARNS you and it turns red. Get out of his sight before the warning fills.",
		"hint": "Stand in front of him in the STAFF ONLY bay. When he shouts, duck out the roller door and round the corner.", "done": "check:warning_beaten"},
	{"id": "vault", "prompt": "Swap the laptop for the drill and crack the mock vault.",
		"hint": "Drop with {drop}; the drill is on the rack. The vault is at the back of the warehouse. The drill runs hot: let go before the meter stays in the red.", "done": "event:vault_cracked"},
	{"id": "bag", "prompt": "Carry a bag to the green zone behind the van. See the loot bar top right, filling towards $%s? That's the SCORE LINE: do the job or secure that much, or the getaway doesn't count.",
		"hint": "Bags are in the vault. Loot slows you down; {drop} drops it if a guard is coming.", "done": "event:bag_secured", "args": "score_line"},
	{"id": "take", "prompt": "Ace is holding a bag. Hold {take} on Ace to take it, then secure it.",
		"hint": "Look at Ace and hold {take}.", "done": "event:bag_taken"},
	{"id": "tie", "prompt": "Grab the mannequin (keep holding {interact}). Mouse will tie it up while you hold it.",
		"hint": "Tying takes two people unless they're cowering in an alarm.", "done": "event:hostage_tied", "any": true},
	{"id": "body", "prompt": "Mouse \"tidied up\" by propping the tied mannequin in the middle of the floor, right where the guard looks. Mouse, no. Pick it up ({take}) and carry it out of his sight before his warning fills.",
		"hint": "Out of his sight AND away from where he saw it: real guards walk over and search there. Here, its corner by the whiteboard will do.", "done": "check:body_hidden"},
	{"id": "untie", "prompt": "Ace got tied up while nobody was looking! Hold {interact} on Ace to untie him.",
		"hint": "Untying takes one person, 5 seconds.", "done": "check:ace_free"},
	{"id": "alarm", "prompt": "The camera is back ON, so someone switched it on. The alarm is going: get everyone to the van and leave!",
		"hint": "Hold {interact} on the van's open back once you're in the green zone.", "done": "ended"},
	{"id": "reveal_1", "prompt": "Rook was the saboteur: he turned the camera back on and tied up Ace. Anyone can be the saboteur, and some heists have none at all. Watch who's alone, and who goes near a pay phone.",
		"hint": "", "done": "wait:10"},
]
## Part 2 (#518): the informant's loop, one rule set with a real job's (#511).
const PART2: Array[Dictionary] = [
	{"id": "sab_start", "prompt": "Part 2: this time YOU are the saboteur, the INFORMANT. You win only by getting evidence, calling it in and riding the van into the sting. Start the heist at the van.",
		"hint": "Hold {interact} on the van's open back.", "done": "started"},
	{"id": "sab_mission", "prompt": "Your evidence missions are in the corner ({toggle_secret}). Today there's one: FACE TIME. Stand close to the crew for a few seconds.",
		"hint": "The crew is on the street by the van. Stand among them.", "done": "check:missions_done"},
	{"id": "sab_phone", "prompt": "Evidence in hand: now call it in. But someone cut the pay phone's line! Find the phone and repair it.",
		"hint": "The pay phone hangs on a wall inside the warehouse: its sign says LINE CUT. Hold {interact} on it.", "done": "event:phone_repaired"},
	{"id": "sab_call", "prompt": "Make the call: hold {interact} on the phone. It reads just like anyone else's call, so nobody sees who you rang. The receiver stays warm for a while, though.",
		"hint": "Stand at the phone and hold {interact} until the call goes through.", "done": "event:phone_call"},
	{"id": "sab_van", "prompt": "Your contact is coming. Watch the street: an unmarked florist van parks near the getaway van. The crew can see it too: it's their warning.",
		"hint": "Look out at the street, past the getaway van.", "done": "check:sting_shown"},
	{"id": "sab_ride", "prompt": "The sting is set. (On a real job the florist van parks 25 s after your call and the sting is ready at 75 s.) Get in the van with the crew and leave: they'll be pulled over three blocks away.",
		"hint": "The crew is waiting in the green zone behind the van. Hold {interact} on the van's open back.", "done": "ended"},
	{"id": "reveal_2", "prompt": "The informant wins. On a real job the crew can stop you: keep the phones dead, watch who wanders off, tie up the informant and leave them behind. Now try it with friends!", "hint": "", "done": "wait:10"},
	{"id": "reveal_jobs", "prompt": "Real jobs start in the van on the way there: the host picks tonight's target on the job board: the bank's Head Office or its High Street branch. There the crew votes a way into the vault on the route board, hold {prep_board} for the prep board, and Heisting for Dummies hangs on the rack if you're stuck. Dress up your crew member on the Character screen.", "hint": "", "done": "wait:12"},
]
## Advanced training (#232): its own entry in the main menu, no bots.
const PART3: Array[Dictionary] = [
	{"id": "adv_start", "prompt": "Advanced training: you start UNMASKED, like a customer. Start the heist at the van.",
		"hint": "Hold {interact} on the van's open back.", "done": "started"},
	{"id": "adv_tapes", "prompt": "The camera on the pole recorded your face as you walked in. Mask up out of sight ({mask}), then take the tapes from the recorder by the office panel.",
		"hint": "The office is staff-only: walk in like a customer, then mask up inside, away from the camera. The recorder is next to the panel.", "done": "event:tapes_taken", "any": true},
	{"id": "adv_takedown", "prompt": "The training guard has his back to you. Sneak up behind him and take him down ({takedown}).",
		"hint": "From behind and unseen, a takedown is silent. Crouch to sneak, and mind the camera on the pole: the laptop at the panel turns it off.", "done": "event:takedown", "any": true},
	{"id": "adv_done", "prompt": "That's the advanced course: casing, masks, tapes and takedowns. Good luck out there.",
		"hint": "", "done": "wait:8"},
]

## Field training (#280): its own entry in the main menu, no bots. One short
## step each for what the other parts don't teach. The negotiator and the
## police assault are on for this part (heist.training_extras).
const PART4: Array[Dictionary] = [
	{"id": "f4_start", "prompt": "Field training: the rough stuff, done nicely. Start the heist at the van.",
		"hint": "Hold {interact} on the van's open back.", "done": "started"},
	{"id": "f4_punch", "prompt": "Empty hands and a mask: {fire} punches. Knock out the training mannequin. (Guards and customers drop like this too, limp as a noodle, but everyone hears it.)",
		"hint": "The mannequin stands by the whiteboard, left as you walk in.", "done": "check:mannequin_out"},
	{"id": "f4_frisk", "prompt": "Out cold. Someone on every job carries a phone and will call the police: frisk the mannequin (hold {takedown}).",
		"hint": "Look at the mannequin on the floor and hold {takedown}.", "done": "event:frisked"},
	{"id": "f4_tie", "prompt": "Tie it up before it wakes (hold {interact}). Partway comes the knot: flick the mouse (or press the arrows, or push the stick) over, under and through as the arrows show.",
		"hint": "Out cold, one person can tie them. Miss the knot and they yelp.", "done": "event:hostage_tied"},
	{"id": "f4_weapons", "prompt": "Take the pistol from the rack in the van. Aim with {aim}, then hold up the training guard ({takedown}). Nobody gets hurt: the taser and a warning shot are on the same keys.",
		"hint": "The pistol hangs on the rack inside the van. Aim at the guard within 8 m and hold {takedown}. Put the gun away and {talk_to_npc} just talks: anyone on a job will chat back.", "done": "event:held_up"},
	{"id": "f4_hostage", "prompt": "Alarm! The police negotiator wants a hostage: pick up the tied mannequin ({take}), carry it out through the roller door onto the street and put it down ({drop}). A released hostage buys time.",
		"hint": "Look at the mannequin, hold {take}, walk out past the roller door, then press {drop}.", "done": "event:hostage_released"},
	{"id": "f4_assault", "prompt": "Time's up: the police storm in! Officers don't fall for a punch. Taser one, or get to the van and leave.",
		"hint": "The van is out front. Hold {interact} on its open back.", "done": "ended"},
	{"id": "f4_done", "prompt": "That's field training: punches, phones, the knot, weapons, the negotiator and the police. Good luck out there.",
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
## Host: a guard warned during this step (sightline), and the mannequin was
## picked up by a player during this step (body).
var _warned_seen := false
## Host, sightline step: every guard has been warning-free at some point this
## step (a warning left over from before the step doesn't count).
var _calm_in_step := false
var _body_dragged := false
## Synced: the tutorial is done and Advanced training is offered ({skip} starts it).
var offer_advanced := false
var _skip_was_down := false  # the skip key last frame (the offer wants a fresh press)
var _ui: Label
var _results: ResultsScreen  # the end-of-heist panel, while the tutorial talks over it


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
	NetUtil.add_sync(self, [".:part", ".:step", ".:prompt_text", ".:hint_text", ".:can_skip", ".:finished", ".:offer_advanced"])
	_build_ui()
	if heist == null:
		heist = get_tree().get_first_node_in_group("heist")
	Network.session_ended.connect(queue_free)
	if multiplayer.is_server() and heist != null:
		heist.heist_event.connect(_on_event)
		heist.heist_started.connect(func() -> void: _on_event("started", {}))
		heist.heist_ended.connect(func(outcome: Dictionary) -> void:
			_part2_winner = str(outcome.get("winner", ""))
			_on_event("ended", outcome))
		_setup_part(Network.tutorial_part if Network.tutorial_part in [3, 4] else 1)


## Host: who won part 2's heist ("saboteur" is the lesson's ending), for reveal_2's text.
var _part2_winner := "saboteur"


## The steps of the current part.
func steps() -> Array[Dictionary]:
	match part:
		1: return PART1
		3: return PART3
		4: return PART4
	return PART2


func current() -> Dictionary:
	var s := steps()
	return s[step] if step < s.size() else {}


## The part's first reveal step (part 2 has two: the informant, then real jobs).
func _first_reveal() -> int:
	var s := steps()
	for i in s.size():
		if str(s[i].id).begins_with("reveal"):
			return i
	return s.size() - 1


func _index_of(id: String) -> int:
	var s := steps()
	for i in s.size():
		if s[i].id == id:
			return i
	return step


## Co-op part 1 with `humans` players (#378): two training together get no
## saboteur (a duo would otherwise have one half the time); three or more, the usual deal.
static func _coop_saboteur(humans: int) -> int:
	return -1 if humans <= 2 else Network.NOT_FORCED


func is_solo() -> bool:
	return multiplayer.get_peers().is_empty()


# --- Host: parts and steps -------------------------------------------------------------

func _setup_part(p: int) -> void:
	part = p
	finished = false
	_part2_winner = "saboteur"  # part 1's ending isn't part 2's
	offer_advanced = false
	# The score line (saboteur win plan) is taught in parts 1-2: the practice
	# warehouse shows it like a real target. Part 3 is about masks and tapes.
	heist.practice_score_line = p != 3 and p != 4
	heist.training_extras = p == 4  # Field training (#280): negotiator, assault
	var roles := get_tree().get_first_node_in_group("roles")
	if p == 3 or p == 4:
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
			roles.forced_saboteur = ROOK if is_solo() else _coop_saboteur(1 + multiplayer.get_peers().size())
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
	_warned_seen = false
	_calm_in_step = false
	_body_dragged = false
	prompt_text = step_prompt()
	hint_text = ""
	can_skip = false
	if s.is_empty():
		return
	print("[tutorial] part %d step %d: %s" % [part, step + 1, s.id])
	_on_enter(s.id)


func _advance() -> void:
	print("[tutorial] done: %s" % current().get("id", "?"))
	if step + 1 < steps().size() and not (Demo.is_demo() and steps()[step + 1].id == "reveal_jobs"):
		_enter(step + 1)  # the demo has only the Branch Office: no card about jobs it can't pick (#831 review)
		return
	part_finished.emit(part)
	_part_done.rpc(part)
	if part == 1:
		_setup_part(2)
	elif part == 3:
		finished = true
		prompt_text = I18n.pack("Advanced training complete! Leave from the pause menu, or play again.")
		print("[tutorial] finished")
	elif part == 4:
		finished = true
		prompt_text = I18n.pack("Field training complete! Leave from the pause menu, or play again.")
		print("[tutorial] finished")
	else:
		finished = true
		heist.practice_score_line = false  # Play again from here is free practice
		offer_advanced = true  # the natural next step, right here (not only in the main menu)
		prompt_text = I18n.pack("Tutorial complete! Next up: Advanced training, about 5 minutes of tapes and takedowns. Or leave from the pause menu.")
		print("[tutorial] finished: advanced training offered")


## Host, part 2: Play again was pressed during the closing cards. The part
## counts as done (its reward), but nothing is offered mid-heist.
func _finish_quietly() -> void:
	print("[tutorial] done: %s (play again)" % current().get("id", "?"))
	part_finished.emit(part)
	_part_done.rpc(part)
	finished = true
	heist.practice_score_line = false
	prompt_text = I18n.pack("Tutorial complete! Advanced training is in the main menu.")
	print("[tutorial] finished: playing again")


## Every player: a part is finished. Saved to the profile, rewarded once (#153).
@rpc("authority", "call_local", "reliable")
func _part_done(p: int) -> void:
	if p == 4:
		return  # Field training (#280): no reward of its own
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
	if not multiplayer.is_server():
		return
	if offer_advanced:
		start_advanced()
	elif can_skip:
		skip_step()


## Host: the tutorial's done; go straight on to Advanced training (part 3) in
## this session. The bots clock off: part 3 is about you.
func start_advanced() -> void:
	if not multiplayer.is_server() or not offer_advanced:
		return
	offer_advanced = false
	for id: int in BOTS:
		Network.bot_ids.erase(id)
		Network.bot_names.erase(id)
		var b := _bot(id)
		if b != null:
			b.get_parent().remove_child(b)
			b.queue_free()
	Network.tutorial_part = 3
	print("[tutorial] on to advanced training")
	heist.restart_heist()
	_setup_part(3)


func _on_event(kind: String, data: Dictionary) -> void:
	if kind == "started" and offer_advanced and multiplayer.is_server():
		offer_advanced = false  # played again instead: the offer's over (it's in the main menu)
	if not multiplayer.is_server() or finished:
		return
	if kind == "started" and part == 3:
		_unmask_everyone()  # Advanced training: casing (#232)
		heist.office_door_open = true  # the lesson is masks and tapes, not lockpicks
	if kind == "started" and part == 2 and str(current().get("id", "")).begins_with("reveal"):
		_finish_quietly()  # Play again during the closing cards: the lesson's done, no offer mid-heist (#831 review)
		return
	if kind == "started" and part == 2 and step > _index_of("sab_start"):
		_reenter.call_deferred()  # skipped ahead in staging: the missions, the cut, the call need a heist (#518 review)
	if kind == "started" and part == 1:
		_unmask_everyone()  # a real heist starts with casing, so the first lesson does too
		var rec = heist.get_tape_recorder()
		if rec != null:
			rec.take_quietly()  # tapes are Advanced training's lesson, not this one
	if kind == "masked_up" and part == 1 and not Network.is_bot(int(data.get("by", 0))):
		if _on_masked_up(int(data.get("by", 0))):
			return
	if kind == "alarm_raised":
		_warned_seen = false  # an alarm (called off below) isn't a beaten warning
	# Too early an alarm in part 1 (or any in part 3): say so, then call it off so
	# the lesson can go on.
	var before_alarm_lesson := part == 4 and step < _index_of("f4_hostage")
	if kind == "alarm_raised" and ((part == 1 and current().get("id", "") != "alarm") or part == 3 or before_alarm_lesson):
		_calm_alarm()
		return
	# Part 3 teaches the quiet takedown: a loud one (a punch since #332) doesn't count (#232).
	if kind == "takedown" and part == 3 and not data.get("silent", false):
		_interject(I18n.pack("A punch works too, but everyone hears it. From behind and unseen, a takedown is silent: try again."), 4.0)
		return
	# Part 3: the heist ended early (busted, or escaped before the end): back to
	# the start of the course, no reward (#232).
	if kind == "ended" and part == 3 and current().get("id", "") != "adv_done":
		_restart_advanced.call_deferred()
		return
	# Field training (#280): the same, until the police assault (which any ending finishes).
	if kind == "ended" and part == 4 and step < _index_of("f4_assault"):
		_restart_advanced.call_deferred()
		return
	# Part 2 (#518): an alarm would bring the police before the sting is set: call it off.
	if kind == "alarm_raised" and part == 2 and not str(current().get("id", "")).begins_with("reveal"):
		_calm_alarm()
		if current().get("id", "") == "sab_mission":
			_one_mission.call_deferred()  # the alarm swapped face time away (#519): the lesson's mission again
		return
	# The heist ended before its step (escaped early, or everyone got caught):
	# go to the part's reveal instead of getting stuck.
	if kind == "ended" and current().get("done", "") != "ended" and not current().get("id", "").begins_with("reveal"):
		_enter(_first_reveal())
		return
	var done: String = current().get("done", "")
	if done == kind or (done.begins_with("event:") and kind in done.substr(6).split("|")):
		if done.begins_with("event:") and not current().get("any", false) and Network.is_bot(int(data.get("by", 0))):
			return  # the bots don't do your steps for you
		_advance()


## Host, part 1: player `by` masked up. Masked before the casing lesson: skip it.
## True when handled (the step machine shouldn't look at the event again).
func _on_masked_up(by: int) -> bool:
	match current().get("id", ""):
		"start", "case":
			_enter(_index_of("lockpicks"))
			_interject(I18n.pack("Masked already? Keen. Unmasked, a staff-only room only gets you noticed slowly. Masked, anyone who sees you calls it in fast."), 6.0)
			return true
		"mask":
			var seen := _seen_now(by)
			_advance()
			if seen:
				_interject(I18n.pack("Masked up in plain view? Bold. Next time, somewhere nobody's looking."), 4.0)
			return true
	return false


func _calm_alarm() -> void:
	var msg := I18n.pack("Spotted! In a real heist that starts the police timer. (Training: calling it off.)")
	if heist.alarm_reason == heist.SNOOPING_ALARM_TEXT:  # unmasked in a staff-only spot: still a real alarm
		msg = I18n.pack("Caught snooping! Unmasked or not, in a real heist that's the alarm and the police timer. (Training: calling it off.)")
	prompt_text = msg
	await get_tree().create_timer(3.0).timeout
	if part == 4 and step >= _index_of("f4_hostage"):
		return  # Field training reached its own alarm meanwhile: keep it (#280 review)
	heist.cancel_alarm()
	_warned_seen = false  # the warning that caused it doesn't count as beaten
	if prompt_text == msg:  # not already replaced by the next step
		prompt_text = step_prompt()


## Host: show `text` in place of the step's prompt for a while, then put it back.
func _interject(text: String, seconds: float) -> void:
	prompt_text = text
	await get_tree().create_timer(seconds).timeout
	if prompt_text == text:
		prompt_text = step_prompt()


## The current step's prompt, packed for I18n.show() (the bag step shows the score line).
func step_prompt() -> String:
	var s := current()
	var text: String = s.get("prompt", "")
	if s.get("id", "") == "reveal_2" and _part2_winner != "saboteur":
		# The van left before the sting landed, or without the informant (#518 review).
		return I18n.pack("No win this time: the sting needs the call made, the florist van parked and you on the van. On a real job the crew can stop you: keep the phones dead, watch who wanders off, tie up the informant and leave them behind. Now try it with friends!")
	if s.get("args", "") == "score_line":
		return I18n.pack(text, [heist.money(heist.score_line())])
	return text


# --- Host: the part 1 checks (casing, sightlines, bodies) ------------------------------

## Calm: below this suspicion a guard's warning can fade (Guard.WARN_HOLD).
const CALM_BELOW := 0.5


## Pure: the sightline lesson is learned. A guard warned during the step, and now
## every guard has calmed down (no warning, suspicion under CALM_BELOW) with no
## alarm (an alarm, even one called off, doesn't count). `guards`: [[suspicion, warning]].
static func warning_beaten(warned: bool, guards: Array, alarm: bool) -> bool:
	if not warned or alarm:
		return false
	for g: Array in guards:
		if g[1] > 0.0 or g[0] >= CALM_BELOW:
			return false
	return true


## Pure: the body lesson is learned. A player picked up the body during the step,
## no guard can see it from anywhere on his beat, and every guard has calmed down.
static func body_hidden(dragged: bool, in_view: bool, guards: Array) -> bool:
	return dragged and not in_view and warning_beaten(true, guards, false)


## Every awake guard's [suspicion, warning].
func _guard_meters() -> Array:
	var out := []
	for g in heist.get_guards():
		if is_instance_valid(g) and not g.is_out():
			out.append([float(g.suspicion), float(g.warning)])
	return out


## The fullest meter among the watchers (awake guards, working cameras) that
## can see player `p` right now: a meter filling on something else doesn't count.
func _watcher_level_on(p: Node3D) -> float:
	var top := 0.0
	for g in heist.get_guards():
		if is_instance_valid(g) and not g.is_out() and g.can_spot(p):
			top = maxf(top, g.suspicion)
	if heist.cameras_on:
		for c in get_tree().get_nodes_in_group("security_cameras"):
			if not c.is_jammed() and c.in_view(p):
				top = maxf(top, c.suspicion)
	return top


## Casing: a player (not a bot) is unmasked in a staff-only spot and a guard or
## camera has noticed them.
func _trespass_noticed() -> bool:
	for p in heist.get_players():
		var id: int = p.name.to_int()
		if not Network.is_bot(id) and heist.trespassing(id) and _watcher_level_on(p) >= CASE_NOTICED:
			return true
	return false


## Can a guard or a working camera see player `id` right now?
func _seen_now(id: int) -> bool:
	var p: Node3D = heist.get_player(id)
	if p == null:
		return false
	for g in heist.get_guards():
		if is_instance_valid(g) and not g.is_out() and g.can_spot(p):
			return true
	if heist.cameras_on:
		for c in get_tree().get_nodes_in_group("security_cameras"):
			if not c.is_jammed() and c.in_view(p):
				return true
	return false


## The practice warehouse's mannequin, or null.
func _mannequin() -> Civilian:
	for c in heist.get_civilians():
		if is_instance_valid(c) and c.inert:
			return c
	return null


## Body step: could any awake guard see the mannequin? Right now (his cone), or,
## for the rail guard, from anywhere on his beat with a clear line and in range:
## hidden means hidden, not "behind him for a moment".
func _body_in_view(m: Civilian) -> bool:
	var point := m.global_position + Vector3(0, 0.4, 0)
	for g in heist.get_guards():
		if not is_instance_valid(g) or g.is_out():
			continue
		if g.sees(point):
			return true
		if g.on_rail and _seen_from_rail(g, point):
			return true
	return false


## Is `point` in range of, with a clear line to, some spot (every metre) on rail guard `g`'s beat?
func _seen_from_rail(g: Node, point: Vector3) -> bool:
	var wps: Array[Vector3] = g.waypoints
	if wps.is_empty() or heist.level == null or not heist.level.is_inside_tree():
		return false
	var space: PhysicsDirectSpaceState3D = heist.level.get_world_3d().direct_space_state
	for i in wps.size():
		var a: Vector3 = wps[i]
		var b: Vector3 = wps[(i + 1) % wps.size()]
		var n := maxi(1, ceili(a.distance_to(b)))
		for k in n + 1:
			var eye := a.lerp(b, float(k) / n) + Vector3(0, 1.6, 0)
			if eye.distance_to(point) > g.VIEW_RANGE:
				continue
			if space.intersect_ray(PhysicsRayQueryParameters3D.create(eye, point, DoorSwing.SIGHT_MASK)).is_empty():
				return true
	return false


## Host, every frame: the part 1 checks that need watching.
func _step_checks(done: String) -> bool:
	match done:
		"check:trespass_noticed":
			return _trespass_noticed()
		"check:warning_beaten":
			var meters := _guard_meters()
			if meters.is_empty():
				return true  # nobody awake to warn you (taken down): don't get stuck
			if heist.is_alarm():
				return false  # his warning filled: that's getting caught, not beating it
			var warning := false
			for g: Array in meters:
				warning = warning or g[1] > 0.0
			if not warning:
				_calm_in_step = true
			elif _calm_in_step:
				_warned_seen = true  # a warning that started during this step
			return warning_beaten(_warned_seen, meters, false)
		"check:missions_done":
			var inf: Informant = heist.get_informant()
			return inf == null or inf.done()
		"check:sting_shown":
			var sting: Sting = heist.get_sting()
			return sting == null or sting.shown
		"check:mannequin_out":
			var mo := _mannequin()
			return mo == null or mo.is_out() or mo.is_restrained()  # Field training (#280)
		"check:body_hidden":
			var m := _mannequin()
			if m == null or _guard_meters().is_empty():
				return true  # nothing to hide, or nobody awake to find it: don't get stuck
			var lb = heist.get_limp_bodies()
			var carrier: int = lb.carrier_of("civ:" + m.name) if lb != null else 0
			if carrier != 0 and not Network.is_bot(carrier):
				_body_dragged = true  # picked up (the pick-up spec)
			return body_hidden(_body_dragged, _body_in_view(m), _guard_meters()) and not heist.is_alarm()
	return false


func _process(delta: float) -> void:
	_draw_ui()
	var skip_down := _skip_pressed()
	var skip_new := skip_down and not _skip_was_down
	_skip_was_down = skip_down
	if multiplayer.is_server() and offer_advanced and skip_new:
		start_advanced()  # a fresh press: holding it from before doesn't count
		return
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
	elif done == "check:ace_free" and not _is_tied(ACE) and _t > 0.5:
		_advance()
	elif done.begins_with("check:") and _t > 0.5 and _step_checks(done):
		_advance()
	if part == 4 and s.id == "f4_hostage":
		heist.time_left = maxf(heist.time_left, HOSTAGE_TIME_FLOOR)  # the assault is the next lesson
	_bots_tick()
	if can_skip and _skip_pressed():
		skip_step()


## The host's skip key (F2, or the d-pad down) is held.
func _skip_pressed() -> bool:
	return Input.is_key_pressed(KEY_F2) or Input.is_joy_button_pressed(0, JOY_BUTTON_DPAD_DOWN)


func _is_tied(id: int) -> bool:
	var r := get_tree().get_first_node_in_group("restraints")
	return r != null and r.is_tied(id)


# --- Bots ---------------------------------------------------------------------------------

func _exit_tree() -> void:
	if heist != null:
		heist.training_extras = false  # Field training (#280): a later game is plain practice
	Network.dev_tutorial = false  # a later session is a normal heist again
	Network.tutorial_part = 1
	if is_instance_valid(_results):
		_results.set_note("")
		_results.set_extra("")
	if is_instance_valid(heist):
		heist.practice_score_line = false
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
	if finished or not part in [3, 4]:
		return
	heist.restart_heist()
	_enter(0)


## The prompt's heading: "TRAINING 1/2 — " for the tutorial, "ADVANCED
## TRAINING — " for Part 3 (translated).
func heading() -> String:
	if part == 3:
		return tr("ADVANCED TRAINING — %s") % I18n.show(prompt_text)
	if part == 4:
		return tr("FIELD TRAINING — %s") % I18n.show(prompt_text)
	return tr("TRAINING %d/2 — %s") % [part, I18n.show(prompt_text)]


## Parts 1 and 3: every player starts unmasked, like a customer (bots stay masked).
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


## What happens when a step starts (the bots' parts solo only).
func _on_enter(id: String) -> void:
	match id:
		"f4_frisk", "f4_tie":
			var m := _mannequin()
			if m != null:
				if id == "f4_frisk":
					m.has_phone = true  # something to find
					m.frisked = false
				if not (m.is_out() or m.is_restrained()):
					m.knock_out(Takedowns.OUT_TIME)  # the punch was skipped: as the prompt says
		"f4_hostage":
			var mh := _mannequin()
			if mh != null and mh.cstate != Civilian.CState.TIED:
				mh.set_tied(true)  # the tie was skipped: the negotiator only takes a tied hostage
			for g in heist.get_guards():
				if not g.tied:
					g.knock_out(600.0)
					g.set_tied(true)  # the guard won't catch you mid-lesson
			if not heist.is_alarm():
				heist.raise_alarm(I18n.pack("The training alarm went off!"))
		"f4_assault":
			heist.time_left = minf(heist.time_left, 1.0 if Network.dev_tutorial_run else 3.0)
		"adv_tapes":
			_tape_the_unmasked()
		"lockpicks":
			heist.unmasked_ids = PackedInt32Array()  # skipped the mask step: masked now, or you can't act
		"sightline":
			heist.cameras_on = false  # the lesson is the guard (the camera step may have been skipped)
		"body":
			_prop_up_the_mannequin()
		"untie":
			_let_go_of_the_mannequin()
		"alarm":
			if not heist.haul_ok():
				heist.practice_score_line = false  # the loot steps were skipped: don't fail on them
		"sab_mission":
			heist.cameras_on = false  # the crew killed the camera: the lesson is the informant's
			_one_mission.call_deferred()
		"sab_phone":
			_cut_the_phone()
		"sab_call":
			_evidence_in_hand()
		"sab_van":
			var sting: Sting = heist.get_sting()
			if sting != null:
				if not sting.called():
					_evidence_in_hand()
					var inf: Informant = heist.get_informant()
					if inf != null:
						inf.make_call(Tutorial.informant_of(self))  # the call was skipped
				sting.skip_to(Sting.TELL_AT - (1.0 if Network.dev_tutorial_run else 4.0))  # a short wait, not 25 s
		"sab_ride":
			var st: Sting = heist.get_sting()
			if st != null:
				st.skip_to(Sting.STING_SETUP)
			if Network.bot_ids.is_empty() and heist.cash <= 0:
				_secure_a_bag()  # co-op: the van won't leave empty, and the lesson isn't the vault (#518 review)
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
		"sab_ride":
			_crew_boards_with_a_bag()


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


## Body step: the mannequin, tied (Mouse's knot, or Mouse's now if the tie step
## was skipped), propped up at BODY_SPOT in the training guard's view.
func _prop_up_the_mannequin() -> void:
	var m := _mannequin()
	if m == null:
		return
	_let_go_of_the_mannequin()
	if m.cstate != Civilian.CState.TIED:
		m.set_tied(true)
	m.global_position = BODY_SPOT


## Nobody carries the mannequin into the next step (hands free for untying Ace).
func _let_go_of_the_mannequin() -> void:
	var m := _mannequin()
	var lb = heist.get_limp_bodies()
	if m == null or lb == null or lb.body_for(m) == null:
		return
	var carrier: int = lb.carrier_of("civ:" + m.name)
	if carrier != 0:
		lb.drop(carrier)
	lb.wake(m, false)  # on its feet (still tied) where it was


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


## Part 2 (#518): the informant's one mission for the lesson, once Roles and the
## Informant have dealt (after "started").
func _one_mission() -> void:
	await get_tree().process_frame
	var inf: Informant = heist.get_informant()
	if inf != null:
		inf.set_missions(["face_time"])


## Part 2: the heist started after the steps were skipped ahead: set the current
## step up again once Roles and the Informant have dealt.
func _reenter() -> void:
	await get_tree().process_frame
	if part == 2 and not finished:
		_enter(step)


## Part 2: a skipped mission counts as done, as the next prompt says.
func _evidence_in_hand() -> void:
	var inf: Informant = heist.get_informant()
	if inf != null and not inf.done():
		for id in inf.missions():
			inf._complete(id)


## Part 2: the pay phone's line is cut, as a crew that suspects someone would.
func _cut_the_phone() -> void:
	var phone = heist.get_pay_phone()
	if phone != null and phone.works():
		phone._open()
		phone.how = "cut"


## Part 2's informant (the host solo; in co-op whoever Roles dealt).
static func informant_of(tut: Node) -> int:
	var roles := tut.get_tree().get_first_node_in_group("roles")
	return roles.saboteur_id() if roles != null else tut.multiplayer.get_unique_id()


## Part 2 in co-op: a bag already in the van, as if the crew brought it out.
func _secure_a_bag() -> void:
	for b in heist.level.bags:
		if b.is_pickable() and not b.get("secured"):
			heist._secure(b)
			return


## Part 2: the crew got a bag into the van and waits in the green zone (the van
## won't leave empty), so the informant can ride out with them.
func _crew_boards_with_a_bag() -> void:
	if heist.cash <= 0:
		for b in heist.level.bags:
			if b.is_pickable() and _bot_pick(ACE, b):
				break
	for b: int in BOTS:
		_put(b, Vector3(-1.5 + (b - ROOK) * 1.5, 0.1, 5.2))  # in the green zone: a carried bag is secured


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
	var results := _results_screen()
	if results != null and results.visible:
		# The end-of-heist panel covers the prompt: say it on the panel instead,
		# with the next step as a button (the host's: it starts it for everyone).
		_ui.visible = false
		results.set_note(Glyphs.fill("\n".join(lines)))
		results.set_extra(tr("Advanced training") if offer_advanced and multiplayer.is_server() else "")
		return
	_ui.visible = true
	if results != null:
		results.set_note("")
		results.set_extra("")
	if offer_advanced and multiplayer.is_server():  # the host's key, like the panel button
		lines.append(tr("[{skip}] Start Advanced training now"))
	elif can_skip:
		lines.append(tr("[{skip}] Skip this step"))
	_ui.text = Glyphs.fill("\n".join(lines))  # button names for the device in use


## The results panel (found once, then cached), or null without one (tests).
func _results_screen() -> ResultsScreen:
	if _results == null or not is_instance_valid(_results):
		_results = get_tree().get_first_node_in_group("results_screen") as ResultsScreen
		if _results != null and not _results.extra_pressed.is_connected(_on_results_extra):
			_results.extra_pressed.connect(_on_results_extra)
	return _results


func _on_results_extra() -> void:
	if multiplayer.is_server():
		start_advanced()
