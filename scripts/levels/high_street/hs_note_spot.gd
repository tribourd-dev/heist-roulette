class_name HSNoteSpot
extends Obstacle
## Something in a High Street room that gives the crew a note (a fact in the
## notebook, GBKeyring.notes): the cash office's safe book with the time lock's
## override code (#602). Hold E for `use_time`: the crew notes `note_id` and
## it's searched; searched, it stays (furniture) and says so. Play again puts
## it back. Host-authoritative; `searched` is synced.

var keyring: GBKeyring
var note_id := ""
## The hold prompt, already translated (HSLayers calls I18n.t).
var action_text := ""
var after_text := ""
var use_time := 3.0

# Synced
var searched := false


func _ready() -> void:
	super()
	NetUtil.add_sync(self, [".:searched"])


func reset() -> void:
	super()
	searched = false


func _offer(_peer: int) -> Dictionary:
	if searched:
		return {"prompt": after_text, "time": 0.0, "info_only": true}
	return {"prompt": action_text, "time": use_time}


func _use(peer: int) -> void:
	if searched:
		return
	searched = true
	if keyring != null:
		keyring.give_note(note_id, peer)


func _process(_delta: float) -> void:
	collision_layer = 1  # furniture: always solid and drawn
