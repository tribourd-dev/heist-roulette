class_name Barks
extends Node
## NPC voice barks (#120, audio spec "Voice barks"): short English lines for
## guards, staff, civilians and police, always captioned with the speaker
## ("Guard: Hey!"). Lives in main.tscn.
##
## - Guard lines come from each guard's synced suspicion/alert state, so every
##   peer works them out itself. Staff/civilian lines come from the host's
##   heist events (sent to every peer); police megaphone lines from the timer.
## - Heard (and captioned) only within HEAR_RANGE of you, like voice chat.
## - Audio: assets/audio/shared/bark_<speaker>_<situation>_<n>.ogg (n = line
##   index, 1-based) when it exists, from a licensed TTS voice (owner's decision);
##   until then the caption alone shows. Barks never say anything a player
##   couldn't see or hear for themselves, and never mention roles.

const HeistScript := preload("res://scripts/gameplay/heist.gd")
const HEAR_RANGE := 20.0
## Police megaphone in the last stretch of the police timer.
const MEGAPHONE_AT := 20.0
const SOUND_DIR := "res://assets/audio/shared/"

## speaker -> situation -> lines. Translated where shown (I18n.t).
const LINES := {
	"guard": {
		"suspicious": ["Hm?", "Who's there?", "Did you hear that?"],
		"alert": ["Hey! Stop right there!", "Intruders!", "Hey, you!"],
		"cuffing": ["You're coming with me.", "Hands behind your back!", "Got one!", "Click! Twenty-two years and that's my first one!"],
		# Guards grab, then cuff (guard-catch): a hero, in his own words.
		"nabbing": ["GOTCHA! Somebody take a photo for the newsletter!", "Hold still! Where did I put the... I had cuffs this morning!",
			"Ha! Wait till the pension office hears about this!", "Got one! Employee of the month, here I come!"],
		"shaken": ["Ow, my back! My pension!", "They never wriggle in training!", "Slippery little... I just had these trousers pressed!",
			"Whoa-whoa-whoa... which way is the floor?"],
		"bonked": ["OW! Who threw a—", "I see stars. And a pension.", "That's assault on a hero!",
			"Right on the hat! I just got this hat!"],
	},
	"civilian": {
		"witness": ["Oh my god!", "Is that a robbery?!", "What are they doing?"],
		"grabbed": ["Help!", "Please, let me go!", "Don't hurt me!"],
		"report": ["Police? There's a robbery!", "Somebody call the cops!", "Security! Over here!"],
		"tied": ["This isn't happening...", "Mmmph!", "I'll stay quiet, I promise!"],
		"scream": ["AAAAH! Robbers!", "Help! HELP!", "Somebody do something!"],
	},
	"staff": {
		"grabbed": ["Okay, okay!", "Don't shoot! I'll do it!", "Just take what you want!"],
		"opening": ["It's opening, it's opening!", "Give me a second...", "There. It's open."],
	},
	"police": {
		"megaphone": ["This is the police! Come out with your hands up!", "The building is surrounded!", "Nobody needs to get hurt!"],
		"assault": ["Police! Get down!", "Hands where I can see them!", "Go, go, go!"],
	},
}
## Caption speaker names (translated where shown).
const SPEAKERS := {"guard": "Guard", "civilian": "Civilian", "staff": "Staff", "police": "Police",
	"teller": "Teller", "manager": "Manager", "pit boss": "Pit boss", "driver": "Driver"}

var _guard_state := {}  # guard instance id -> "calm" / "suspicious" / "alert"
var _megaphone_done := false
var _heist: Node


func _ready() -> void:
	_attach.call_deferred()


func _attach() -> void:
	_heist = get_tree().get_first_node_in_group("heist")
	if _heist:
		_heist.heist_event.connect(_on_heist_event)
		_heist.heist_started.connect(func() -> void:
			_guard_state.clear()
			_megaphone_done = false)


# --- Pure rules (unit-tested) -------------------------------------------------------

## The guard's bark state from its synced values.
static func guard_state(suspicion: float, alerted: bool) -> String:
	if alerted:
		return "alert"
	return "suspicious" if suspicion > 0.05 else "calm"


## The situation to bark when a guard goes from `before` to `now`, or "".
static func guard_bark(before: String, now: String) -> String:
	if now == before or now == "calm":
		return ""
	return now  # calm -> suspicious, anything -> alert


## [speaker, situation] for a host heist event, or [] for none.
static func event_bark(kind: String) -> Array:
	match kind:
		"witnessed": return ["civilian", "witness"]
		"civilian_screamed": return ["civilian", "scream"]
		"civilian_grabbed": return ["civilian", "grabbed"]
		"civilian_reported": return ["civilian", "report"]
		"hostage_tied": return ["civilian", "tied"]
		"teller_grabbed": return ["staff", "grabbed"]
		"vault_opened_by_teller", "safe_opened_by_keyholder", "keyholder_opened": return ["staff", "opening"]
		"caught": return ["guard", "cuffing"]
		"nabbed": return ["guard", "nabbing"]
		"wriggled_free": return ["guard", "shaken"]
		"guard_bonked", "guard_staggered": return ["guard", "bonked"]
		"officers_arrived": return ["police", "assault"]
	return []


## Caption text, e.g. "Guard: Hey!" (translated).
static func caption(speaker: String, line: String) -> String:
	return I18n.t("%s: %s") % [I18n.t(SPEAKERS.get(speaker, speaker.capitalize())), I18n.t(line)]


static func audio_path(speaker: String, situation: String, index: int) -> String:
	return SOUND_DIR + "bark_%s_%s_%d.ogg" % [speaker.replace(" ", "_"), situation, index + 1]


# --- Host: events -> every peer ------------------------------------------------------

func _on_heist_event(kind: String, data: Dictionary) -> void:
	if not multiplayer.is_server():
		return
	var b := event_bark(kind)
	if b.is_empty():
		return
	var speaker: String = b[0]
	var pos := Vector3.INF
	var who = data.get("civilian", data.get("id", data.get("by", data.get("officer", null))))
	var node: Node3D = null
	if typeof(who) == TYPE_INT:
		node = _heist.get_player(who)
	elif who != null:
		node = _heist.find_child(str(who), true, false) as Node3D
	if b[0] == "staff":
		var lvl = _heist.get("level")
		var keyholder: Node3D = lvl.keyholder if lvl else null
		if keyholder:
			node = keyholder
			speaker = str(keyholder.get("role_name")) if keyholder.get("role_name") else "staff"
	if node:
		pos = node.global_position + Vector3(0, 1.6, 0)
	if data.get("police", false):
		speaker = "police"  # an officer's grab: same lines, his badge on the caption
	var lines: Array = LINES[b[0]][b[1]]
	bark.rpc(speaker, b[0], b[1], randi() % lines.size(), pos)


# --- Every peer ---------------------------------------------------------------------------

@rpc("authority", "call_local", "reliable")
func bark(speaker: String, group: String, situation: String, index: int, pos: Vector3) -> void:
	var lines: Array = LINES.get(group, {}).get(situation, [])
	if lines.is_empty():
		return
	index = clampi(index, 0, lines.size() - 1)
	if pos != Vector3.INF and not _in_range(pos):
		return
	var f := audio_path(group, situation, index)
	if ResourceLoader.exists(f):
		var p := AudioStreamPlayer3D.new()
		p.bus = "World"
		p.max_distance = HEAR_RANGE
		p.stream = load(f)
		add_child(p)
		if pos != Vector3.INF:
			p.global_position = pos
		p.finished.connect(p.queue_free)
		p.play()
	var captions := get_tree().get_first_node_in_group("captions")
	if captions and Settings.get_value("captions"):
		captions.add_line(caption(speaker, lines[index]))


func _in_range(pos: Vector3) -> bool:
	if _heist == null or not multiplayer.has_multiplayer_peer():
		return true
	var me: Node3D = _heist.get_player(multiplayer.get_unique_id())
	return me == null or me.global_position.distance_to(pos) <= HEAR_RANGE


func _process(_delta: float) -> void:
	if _heist == null or not is_instance_valid(_heist):
		return
	for g in _heist.get_guards():
		if not is_instance_valid(g):
			continue
		var now := guard_state(g.suspicion, g.alerted)
		var before: String = _guard_state.get(g.get_instance_id(), "calm")
		_guard_state[g.get_instance_id()] = now
		var situation := guard_bark(before, now)
		if situation != "":
			var lines: Array = LINES.guard[situation]
			bark("guard", "guard", situation, (g.get_instance_id() + Time.get_ticks_msec() / 1000) % lines.size(),
				g.global_position + Vector3(0, 1.6, 0))
	if not _megaphone_done and _heist.state == HeistScript.State.ALARM and _heist.time_left < MEGAPHONE_AT:
		_megaphone_done = true
		bark("police", "police", "megaphone", 0, Vector3.INF)

