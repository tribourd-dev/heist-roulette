class_name HoldupLines
extends Node
## Hold-up lines (#267): while aiming the pistol, the crew picks what to shout
## and the room answers in character. Spec:
## docs/superpowers/specs/2026-11-29-aim-and-holdup-lines-design.md
##
## - Single lines go to whoever is under the sights (Weapons.aim_target):
##   hands_up, phone, walk / stay, count, open_vault / open_safe (the keyholder).
## - Crowd lines reach everyone in front of the speaker (crowd()): crowd_floor,
##   crowd_freeze, crowd_phones. Then the warning shot (Weapons).
## - lines_for() (pure, every peer) is what the HUD lists and what the host
##   accepts. reaction() (pure) says what a person does: it varies with their
##   temperament, staff role, guard state and whether a shot went off recently.
## - The host applies everything (request_line, validated: #253/#255); every
##   peer shows the speaker's line and up to MAX_REPLIES answers as speech
##   bubbles and captions (NpcTalk). Nobody gets hurt; tone: caper movie clichés.
##
## A child of heist.gd. Synced: nothing but the walkers (for the HUD).

const NetUtil := preload("res://scripts/net_util.gd")

## Crowd lines reach this far, within this half-angle of where you aim.
const CROWD_RANGE := 10.0
const CROWD_HALF_ANGLE := 60.0
## A gunpoint walk ends past this distance.
const WALK_RANGE := 6.0
## Seconds between any two lines from one speaker, and between crowd lines.
const LINE_COOLDOWN := 1.0
const CROWD_COOLDOWN := 6.0
## A warning shot this recent makes bold civilians take "on the floor" seriously.
const SHOT_MEMORY := 15.0
## How far "Everybody on the floor!" and "Nobody move" are heard.
const SHOUT_NOISE := 14.0
const CALM_NOISE := 5.0
## At most this many answers per crowd line (the rest just do it).
const MAX_REPLIES := 3
## Bubble time for the speaker's own line.
const SAY_TIME := 2.4
## Single lines need the target within this angle of the speaker's aim (host check).
const SINGLE_HALF_ANGLE := 25.0
## The phone lines reach this far (a frisk at arm's length, not across the hall).
const PHONE_RANGE := 5.0

## Every line: its text, and whether it's said to the crowd. Order = HUD order.
const LINES := {
	"hands_up": {"text": "Hands up!"},
	"phone": {"text": "Phone. Slide it over."},
	"walk": {"text": "Walk with me."},
	"stay": {"text": "Stay here."},
	"count": {"text": "Count to a hundred."},
	"open_vault": {"text": "You — open the vault."},
	"open_safe": {"text": "You — open the safe."},
	"crowd_floor": {"text": "Everybody on the floor!", "crowd": true},
	"crowd_freeze": {"text": "Nobody move, nobody gets hurt.", "crowd": true},
	"crowd_phones": {"text": "Phones on the floor. Now.", "crowd": true},
	"shot": {"text": "Warning shot"},
}
const SINGLE_ORDER: Array[String] = ["hands_up", "phone", "walk", "stay", "count", "open_vault", "open_safe"]
const CROWD_ORDER: Array[String] = ["crowd_floor", "crowd_freeze", "crowd_phones"]

## Surrender times (seconds) by who: Hands up!, Count to a hundred.
const HANDS_UP_TIME := {"calm": 20.0, "nosy": 20.0, "staff": 20.0, "nervous": 30.0, "bold": 10.0, "guard": 20.0}
const COUNT_TIME := {"calm": 45.0, "nosy": 45.0, "staff": 45.0, "nervous": 35.0, "bold": 20.0, "guard": 30.0}
const FLOOR_TIME := {"calm": 25.0, "nervous": 25.0, "nosy": 20.0, "staff": 25.0, "bold": 15.0, "guard": 20.0}
const FREEZE_TIME := 12.0
const PHONE_SURRENDER := 10.0
const CROWD_PHONE_SURRENDER := 8.0

## What people answer: line -> who (or who_outcome) -> lines. "*" is anyone.
## Keep it a caper: movie clichés, never real-world procedure.
const REPLIES := {
	"hands_up": {
		"calm": ["Okay, okay! Hands up.", "Sure. No problem. Up they go."],
		"nervous": ["Please don't— I mean, yes! Hands! Up!", "I've never done this before! Is this right?"],
		"bold": ["Fine. Ten seconds. I'm counting.", "My arms get tired, you know."],
		"nosy": ["Ooh, is this a real robbery?", "Hands up! Can I watch, though?"],
		"staff": ["This isn't in the training video.", "I'm not paid enough for this."],
		"guard": ["Easy, pal. Easy.", "Not on my shift… fine. Hands up."],
	},
	"phone": {
		"*": ["Here! It's got a cracked screen, sorry.", "Take it. My mum calls every hour anyway."],
		"bold_refuse": ["It's a work phone! No.", "Get your own phone."],
	},
	"walk": {
		"*": ["Walking. Walking.", "Where are we going? Is it far?"],
	},
	"stay": {
		"*": ["Staying. Right here. Like a plant.", "Okay. Should I count?"],
	},
	"count": {
		"calm": ["One… two… three…", "One Mississippi… two Mississippi…"],
		"nervous": ["One, two, f— what comes after two?", "One… seven… no, wait."],
		"bold": ["Onetwothreefourfive—", "A hundred. Done. Kidding. One…"],
		"nosy": ["One… two… what's in the bag?", "One… two… are you famous?"],
		"staff": ["One… two… do I get overtime for this?", "One… two… three…"],
		"guard": ["…ninety-nine, a hundred. Then I'm calling it in.", "One… two… you'll never get away with this."],
		"again": ["Not falling for that twice.", "I already counted. I'm done counting."],
	},
	"open_up": {
		"*": ["Okay! The key's in my pocket. Don't rush me.", "Fine, but you're filling in the incident report."],
	},
	"crowd_floor": {
		"calm": ["Floor. Got it.", "Okay, okay, I'm down."],
		"nervous": ["I'm down! I'm down! Don't look at me!", "Is this floor clean? Doesn't matter!"],
		"bold_run": ["Not a chance!", "I'm getting security!"],
		"bold": ["Fine. You've made your point.", "Okay, okay. Floor."],
		"nosy": ["Can I lie facing that way? I want to see.", "Down. Ooh, nice mask."],
		"staff": ["Do I count as everybody?", "On it. Floor. Love the floor."],
		"guard": ["Easy now…", "This was meant to be a quiet shift."],
	},
	"crowd_freeze": {
		"*": ["Nobody's moving! See? Statue.", "Okay. Calm. Very calm.", "I'm not moving. Is breathing okay?"],
	},
	"crowd_phones": {
		"*": ["Here! Take it!", "There goes my high score.", "Can I keep the case?"],
		"bold_refuse": ["What phone?", "I don't have a phone. This is a calculator."],
	},
}

## The rules (heist.gd).
var heist: Node

# --- Synced (host -> everyone) ---------------------------------------------------
## Speaker peer id -> name of the civilian walking with them at gunpoint.
var walkers := {}

# --- Host only ------------------------------------------------------------------------
var _cd_any := {}  # peer -> seconds until the next line
var _cd_crowd := {}  # peer -> seconds until the next crowd line
var _counted: Array[String] = []  # "civ:<n>" / "guard:<n>" already counted this heist
var _walk_left := {}  # civilian name -> surrender seconds left when the walk began
var _since_shot := INF  # seconds since the last warning shot
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	add_to_group("holdup_lines")
	NetUtil.add_sync(self, [".:walkers", ".:counted"])
	if heist != null and heist.has_signal("heist_event"):
		heist.heist_event.connect(_on_heist_event)


func reset() -> void:
	_cd_any.clear()
	_cd_crowd.clear()
	_counted.clear()
	counted = []
	_walk_left.clear()
	_since_shot = INF
	walkers = {}


func _on_heist_event(kind: String, _data: Dictionary) -> void:
	if kind == "warning_shot":
		_since_shot = 0.0


# --- Pure rules (unit-tested) ----------------------------------------------------

## Who a person is for the lines: a temperament ("calm"…), "staff", "guard" or
## "keyholder". Pure apart from reading the node's fields.
static func who_of(npc: Node) -> String:
	if npc is Civilian:
		return "staff" if npc.staff else str(npc.temperament)
	if npc is Teller:
		return "keyholder"
	return "guard"


## The single lines for a target in state `st` (state_of), in HUD order. `st`
## keys: who, free (can be held up), surrendered, restrained, frisked, counted,
## walking (with this speaker), walker (someone else's), has_walker (the
## speaker already walks someone), keyholder_free, opens_safe. Pure.
static func single_lines(st: Dictionary) -> Array[String]:
	var out: Array[String] = []
	var who: String = st.get("who", "")
	if who == "":
		return out
	if who == "keyholder":
		if st.get("keyholder_free", false):
			out.append("open_safe" if st.get("opens_safe", false) else "open_vault")
		return out
	var surrendered: bool = st.get("surrendered", false)
	if st.get("free", false):
		out.append("hands_up")
	if who != "guard":
		# Tied or held people are searched by hand (E / F), not from across the room.
		var reachable: bool = st.get("free", false) or surrendered
		if reachable and not st.get("frisked", false) and st.get("near", true):
			out.append("phone")
		if st.get("walking", false):
			out.append("stay")
		elif surrendered and not st.get("walker", false) and not st.get("has_walker", false):
			out.append("walk")
	if surrendered and not st.get("counted", false):
		out.append("count")
	return out


## Everything the HUD lists: the target's single lines, then crowd lines when
## anyone is in front, then the warning shot. Pure.
static func lines_for(target_state: Dictionary, crowd_count: int, crowd_unfrisked: int) -> Array[String]:
	var out := single_lines(target_state)
	if crowd_count > 0:
		out.append("crowd_floor")
		out.append("crowd_freeze")
		if crowd_unfrisked > 0:
			out.append("crowd_phones")
	out.append("shot")
	return out


## What `who` (in state `st`) does when told `line`: {do, time, reply}.
## do: "surrender" (hands up), "floor", "phone" (+ surrender `time` if > 0),
## "walk", "stay", "extend", "escort", "run", "refuse" or "" (no effect).
## `reply` is a REPLIES key under the line ("" = none). Pure.
static func reaction(line: String, who: String, st: Dictionary, shot_recent: bool) -> Dictionary:
	if who == "keyholder" and not line.begins_with("open_"):
		return {"do": ""}  # the teller / manager only answers "open the vault"
	var free: bool = st.get("free", false)
	var surrendered: bool = st.get("surrendered", false)
	match line:
		"hands_up":
			if not free:
				return {"do": ""}
			return {"do": "surrender", "time": HANDS_UP_TIME.get(who, 20.0), "reply": who}
		"phone":
			if who == "guard" or who == "keyholder" or st.get("frisked", false) or not (free or surrendered):
				return {"do": ""}
			if who == "bold" and free:
				return {"do": "refuse", "reply": "bold_refuse"}
			return {"do": "phone", "time": PHONE_SURRENDER if free else 0.0, "reply": "*"}
		"walk":
			return {"do": "walk", "reply": "*"} if surrendered and who != "guard" else {"do": ""}
		"stay":
			return {"do": "stay", "reply": "*"}  # the timer goes on where the walk paused it
		"count":
			if st.get("counted", false):
				return {"do": "refuse", "reply": "again"}
			return {"do": "extend", "time": COUNT_TIME.get(who, 30.0), "reply": who}
		"open_vault", "open_safe":
			return {"do": "escort", "reply": "*"} if who == "keyholder" else {"do": ""}
		"crowd_floor":
			# Only people still free: shouting again doesn't keep the room down for
			# ever. Guards need a "Hands up!" of their own.
			if who == "guard" or not free:
				return {"do": ""}
			if who == "bold" and free and not shot_recent:
				return {"do": "run", "reply": "bold_run"}
			return {"do": "floor", "time": FLOOR_TIME.get(who, 20.0), "reply": who}
		"crowd_freeze":
			if who == "guard" or not free:
				return {"do": ""}
			return {"do": "surrender", "time": FREEZE_TIME, "reply": "*"}
		"crowd_phones":
			if who == "guard" or st.get("frisked", false):
				return {"do": ""}
			if free and who == "bold":
				return {"do": "refuse", "reply": "bold_refuse"}
			if not (free or surrendered):
				return {"do": ""}
			return {"do": "phone", "time": CROWD_PHONE_SURRENDER if free else 0.0, "reply": "*"}
	return {"do": ""}


## A reply line for `line`/`key` from a roll in 0..1, or "" when there is none. Pure.
static func reply_text(line: String, key: String, roll: float) -> String:
	var table: Dictionary = REPLIES.get("open_up" if line.begins_with("open_") else line, {})
	var list: Array = table.get(key, table.get("*", []))
	if list.is_empty():
		return ""
	return list[clampi(int(roll * list.size()), 0, list.size() - 1)]


## Whether a point is in the crowd cone: within range and half-angle of the aim. Pure.
static func in_cone(eye: Vector3, forward: Vector3, point: Vector3) -> bool:
	var to := point - eye
	if to.length() > CROWD_RANGE + 0.5 or to.length() < 0.01:
		return false
	var flat_to := Vector3(to.x, 0.0, to.z)
	var flat_fw := Vector3(forward.x, 0.0, forward.z)
	if flat_to.length() < 0.01 or flat_fw.length() < 0.01:
		return true
	return rad_to_deg(flat_fw.angle_to(flat_to)) <= CROWD_HALF_ANGLE


# --- Every peer: what the HUD lists ----------------------------------------------

## The state lines_for() needs about `npc`, for speaker `peer`. {} for nobody.
func state_of(npc: Node3D, peer: int) -> Dictionary:
	if npc == null:
		return {}
	var who := who_of(npc)
	var st := {"who": who}
	var weapons = heist.get_weapons() if heist != null else null
	var me: Node3D = heist.get_player(peer) if heist != null else null
	if who == "keyholder":
		# Close enough that she can come along (Teller.BREAK_RANGE lets her go).
		st.keyholder_free = npc.escorted_by == 0 and npc.grabbing_by == 0 and me != null \
				and _flat(me.global_position, npc.global_position) <= Teller.BREAK_RANGE - 0.5
		st.opens_safe = npc.get("opens") != null
		return st
	st.free = weapons != null and weapons.can_hold_up(npc)
	st.surrendered = (npc.get("surrendered") == true) and npc.is_out() and not (npc.get("tied") == true)
	st.counted = _key(npc) in counted
	if npc is Civilian:
		var c: Civilian = npc
		st.restrained = c.is_restrained()
		st.tied = c.cstate == Civilian.CState.TIED
		st.frisked = c.frisked
		st.near = me != null and me.global_position.distance_to(c.global_position) <= PHONE_RANGE
		st.walking = walkers.get(peer, "") == str(c.name)
		st.walker = not st.walking and str(c.name) in walkers.values()
		st.has_walker = walkers.has(peer) and not st.walking
	return st


## Synced copy of _counted for the HUD (only the host fills it; clients see
## "count" until the host refuses it with a reply).
var counted: Array[String] = []


## The lines `peer` can say aiming from `eye` along `forward`, at `target`
## ("civ:<n>", "guard:<n>", "teller", "shot:" or ""). Safe on every peer.
func available(peer: int, target: String, eye: Vector3, forward: Vector3) -> Array[String]:
	var st := state_of(_npc(target), peer)
	var people := crowd(peer, eye, forward)
	var unfrisked := 0
	var p: Node3D = heist.get_player(peer) if heist != null else null
	for n in people:
		if n is Civilian and not n.frisked and p != null and p.global_position.distance_to(n.global_position) <= PHONE_RANGE:
			unfrisked += 1
	return lines_for(st, people.size(), unfrisked)


## Everyone a crowd line reaches from `eye` along `forward`: civilians (not
## inert, released or out cold) and guards (not out cold), in the cone and in
## line of sight.
func crowd(_peer: int, eye: Vector3, forward: Vector3) -> Array:
	var out: Array = []
	if heist == null or heist.get("level") == null:
		return out
	for c in heist.get_civilians():
		if not is_instance_valid(c) or c.inert or c.is_released():
			continue
		if c.is_out() and not c.surrendered:
			continue  # out cold: can't hear you
		if in_cone(eye, forward, c.global_position + Vector3.UP) and _clear(eye, c.global_position + Vector3.UP):
			out.append(c)
	for g in heist.get_guards():
		if not is_instance_valid(g) or g.is_out():
			continue
		if in_cone(eye, forward, g.global_position + Vector3.UP) and _clear(eye, g.global_position + Vector3.UP):
			out.append(g)
	return out


# --- Requests (host-validated) ---------------------------------------------------

## A crew member says `line` to `target` (single lines) or to the room.
@rpc("any_peer", "call_local", "reliable")
func request_line(line: String, target: String) -> void:
	if not multiplayer.is_server():
		return
	say_line(_sender(), line, target)


## Host: validate and apply. Returns whether it was said.
func say_line(peer: int, line: String, target: String) -> bool:
	if heist == null or not heist.is_active() or not heist.can_act(peer) or not LINES.has(line):
		return false
	if not heist.move_ok(peer):  # #255
		return false
	if heist.carried_tool(peer) != "pistol":
		return false
	var p: Node3D = heist.get_player(peer)
	if p == null or p.get("aiming") != true:
		return false  # the lines are said aiming down sights
	if _cd_any.get(peer, 0.0) > 0.0:
		return false
	var crowd_line: bool = LINES[line].get("crowd", false)
	if crowd_line and _cd_crowd.get(peer, 0.0) > 0.0:
		return false
	var weapons = heist.get_weapons()
	var eye := eye_of(p)
	var forward := aim_forward(p)
	var npc: Node3D = null
	if not crowd_line and line != "shot":
		npc = _npc(target)
		if npc == null or not weapons.reachable(peer, p, npc):
			return false
		var to: Vector3 = npc.global_position + Vector3(0, 1.0, 0) - eye
		if rad_to_deg(forward.angle_to(to)) > SINGLE_HALF_ANGLE:
			return false  # not where they're aiming (#253: a client can name anyone)
	if not line in available(peer, target if npc != null else "", eye, forward):
		return false
	if line == "shot":
		if not weapons.warning_shot(peer):
			return false
		_cd_any[peer] = LINE_COOLDOWN
		return true
	_cd_any[peer] = LINE_COOLDOWN
	if crowd_line:
		_cd_crowd[peer] = CROWD_COOLDOWN
	_speak(peer, LINES[line].text)
	if crowd_line:
		_apply_crowd(peer, line, crowd(peer, eye, forward), p.global_position)
	else:
		_apply_single(peer, line, npc)
	print("[holdup] %d: %s%s" % [peer, line, (" → " + str(npc.name)) if npc != null else ""])
	heist.heist_event.emit("holdup_line", {"by": peer, "line": line, "target": target})
	return true


## Host: Weapons' hip-fire hold-up (F held) is "Hands up!" too, with its answer.
func hands_up(peer: int, npc: Node3D) -> void:
	_apply_single(peer, "hands_up", npc, false)


func _apply_single(peer: int, line: String, npc: Node3D, emit_held := true) -> void:
	var who := who_of(npc)
	var st := state_of(npc, peer)
	var r := reaction(line, who, st, _since_shot <= SHOT_MEMORY)
	_do(peer, line, npc, r, emit_held)
	_reply(npc, line, r)


func _apply_crowd(peer: int, line: String, people: Array, at: Vector3) -> void:
	var shot_recent := _since_shot <= SHOT_MEMORY
	var replies := 0
	var held := 0
	var me: Node3D = heist.get_player(peer)
	for npc: Node3D in people:
		if line == "crowd_phones" and me != null and me.global_position.distance_to(npc.global_position) > PHONE_RANGE:
			continue
		var was: bool = npc.get("surrendered") == true
		var r := reaction(line, who_of(npc), state_of(npc, peer), shot_recent)
		if r.do == "":
			continue
		_do(peer, line, npc, r, false)
		if not was and npc.get("surrendered") == true:
			held += 1
		if replies < MAX_REPLIES and _reply(npc, line, r):
			replies += 1
	if held > 0:  # one hold-up for the objectives, however many people it caught
		heist.heist_event.emit("held_up", {"by": peer, "target": "crowd", "count": held})
	if line == "crowd_floor":
		heist.make_noise(at, SHOUT_NOISE)
	elif line == "crowd_freeze":
		heist.make_noise(at, CALM_NOISE)


func _do(peer: int, _line: String, npc: Node3D, r: Dictionary, emit_held: bool) -> void:
	var t: float = r.get("time", 0.0)
	match r.do:
		"surrender", "floor":
			var was_surrendered: bool = (npc.get("surrendered") == true) and npc.is_out()
			if was_surrendered:
				_set_down_left(npc, maxf(_down_left(npc), t))
			else:
				npc.surrender(t)
			if npc is Civilian:
				npc.floored = r.do == "floor"
				npc.captor = peer  # their hostage now (the guards' alarm says so)
			if emit_held and not was_surrendered:
				heist.heist_event.emit("held_up", {"by": peer, "target": _key(npc)})
		"phone":
			var c: Civilian = npc
			if t > 0.0:
				c.surrender(t)
			var found: bool = c.frisk()
			heist.heist_event.emit("frisked", {"by": peer, "civilian": str(c.name), "found": found})
		"walk":
			_stop_walk(peer)
			walkers[peer] = str(npc.name)
			walkers = walkers.duplicate()
			_walk_left[str(npc.name)] = _down_left(npc)
			if npc is Civilian:
				npc.floored = false  # up on their feet to walk
		"stay":
			var left: float = _walk_left.get(str(npc.name), _down_left(npc))
			_stop_walk(peer)
			_set_down_left(npc, left)  # no top-up: the walk only paused the timer
		"extend":
			_counted.append(_key(npc))
			counted = _counted.duplicate()
			_set_down_left(npc, maxf(_down_left(npc), t))
		"escort":
			npc.escort_at_gunpoint(peer)
		"run":
			var c: Civilian = npc
			c.reporting_on = peer
			c.cstate = Civilian.CState.PANIC if heist.is_alarm() else Civilian.CState.RUN


## Show `npc`'s answer. Returns whether there was one.
func _reply(npc: Node3D, line: String, r: Dictionary) -> bool:
	var key: String = r.get("reply", "")
	if key == "":
		return false
	var text := reply_text(line, key, _rng.randf())
	var talk := _talk()
	if text == "" or talk == null:
		return false
	talk.say(npc, I18n.pack(text), NpcLines.line_time(text))
	return true


# --- Host: walks and timers ----------------------------------------------------------

func _physics_process(delta: float) -> void:
	if multiplayer.is_server():
		host_step(delta)


func host_step(delta: float) -> void:
	_since_shot += delta
	for peer in _cd_any.keys():
		_cd_any[peer] = maxf(0.0, _cd_any[peer] - delta)
	for peer in _cd_crowd.keys():
		_cd_crowd[peer] = maxf(0.0, _cd_crowd[peer] - delta)
	if heist == null or not heist.is_active():
		if not walkers.is_empty():
			walkers = {}
			_walk_left.clear()
		return
	for peer in walkers.keys():
		var civ := _civ(walkers[peer])
		var p: Node3D = heist.get_player(peer)
		if civ == null or p == null or not walk_ok(civ, p, heist.carried_tool(peer) == "pistol", heist.is_cuffed(peer)):
			_stop_walk(peer)
			continue
		civ.down_left = _walk_left.get(str(civ.name), civ.down_left)  # the timer waits
		civ.follow(p.global_position, delta)


## Whether a gunpoint walk goes on: still surrendered (not tied or grabbed), the
## speaker still holds the pistol, isn't caught, and is within WALK_RANGE.
static func walk_ok(civ: Node3D, leader: Node3D, has_pistol: bool, cuffed: bool) -> bool:
	if not has_pistol or cuffed or not (civ.get("surrendered") == true) or not civ.is_out():
		return false
	var a: Vector3 = civ.global_position
	var b: Vector3 = leader.global_position
	return Storey.near(a, b, WALK_RANGE)  # same floor (storeys)


func _stop_walk(peer: int) -> void:
	if not walkers.has(peer):
		return
	_walk_left.erase(walkers[peer])
	walkers.erase(peer)
	walkers = walkers.duplicate()


# --- Every peer: the speaker's line ------------------------------------------------

func _speak(peer: int, text: String) -> void:
	_show_line.rpc(peer, I18n.pack(text))


@rpc("authority", "call_local", "reliable")
func _show_line(peer: int, packed: String) -> void:
	if heist == null:
		return
	var p: Node3D = heist.get_player(peer)
	var talk := _talk()
	if p == null or talk == null:
		return
	var text := I18n.show(packed)
	talk.bubble(p, text, SAY_TIME)
	var me: Node3D = heist.get_player(multiplayer.get_unique_id())
	if me != null and me.global_position.distance_to(p.global_position) <= NpcTalk.HEAR_RANGE:
		var who: String = p.display_name() if p.has_method("display_name") else str(peer)
		get_tree().call_group("captions", "add_line", I18n.t("%s: %s") % [who, text])


# --- Helpers -----------------------------------------------------------------------

## The speaker's eye and aim (their head and its pitch), on every peer.
static func eye_of(p: Node3D) -> Vector3:
	var head := p.get_node_or_null("Head") as Node3D
	return head.global_position if head != null else p.global_position + Vector3(0, 1.5, 0)


static func aim_forward(p: Node3D) -> Vector3:
	var head := p.get_node_or_null("Head") as Node3D
	return -(head.global_basis.z if head != null else p.global_basis.z)


func _key(npc: Node3D) -> String:
	return ("civ:" if npc is Civilian else "guard:") + str(npc.name)


func _down_left(npc: Node3D) -> float:
	return float(npc.get("down_left"))


func _set_down_left(npc: Node3D, t: float) -> void:
	npc.down_left = t


## Flat distance, or INF across floors (storeys).
static func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x, a.z).distance_to(Vector2(b.x, b.z)) if Storey.same(a, b) else INF


func _talk() -> NpcTalk:
	return get_tree().get_first_node_in_group("npc_talk") as NpcTalk if is_inside_tree() else null


func _civ(n: String) -> Civilian:
	for c in heist.get_civilians():
		if is_instance_valid(c) and str(c.name) == n:
			return c
	return null


func _npc(target: String) -> Node3D:
	if heist == null or target == "":
		return null
	var teller: Node3D = heist.get_teller() if heist.has_method("get_teller") else null
	if teller != null and is_instance_valid(teller) and target == str(teller.get("interact_id")):
		return teller
	var weapons = heist.get_weapons()
	return weapons.npc(target) if weapons != null else null


func _clear(a: Vector3, b: Vector3) -> bool:
	if not is_inside_tree():
		return true
	var q := PhysicsRayQueryParameters3D.create(a, b, 1)
	return get_viewport().world_3d.direct_space_state.intersect_ray(q).is_empty()


func _sender() -> int:
	if Network.bot_sender != 0:
		return Network.bot_sender
	var id := multiplayer.get_remote_sender_id()
	return id if id != 0 else multiplayer.get_unique_id()
