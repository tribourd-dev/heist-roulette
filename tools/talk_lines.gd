extends Node
## The NPC voice-line recording kit (scripts/talk/talk_lines.gd; run through
## tools/talk_lines.sh). Lists which clips of docs/audio/npc-voice-lines.csv are
## recorded under assets/audio/shared/ and which are missing (a warning, never a
## failure); with --write, regenerates the CSV from the line table first.
## Runs as a scene (tools/talk_lines.tscn) so the autoloads the tables use exist.

const CSV := "res://docs/audio/npc-voice-lines.csv"


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	if "--write" in args:
		var f := FileAccess.open(CSV, FileAccess.WRITE)
		f.store_string(TalkLines.csv())
		f.close()
		print("wrote docs/audio/npc-voice-lines.csv (%d clips)" % TalkLines.rows().size())
	var by_voice := {}
	var have := 0
	var missing: Array[String] = []
	for r: Array in TalkLines.rows():
		var v: String = r[0]
		if not by_voice.has(v):
			by_voice[v] = [0, 0]
		by_voice[v][1] += 1
		if FileAccess.file_exists(TalkLines.CLIP_DIR + str(r[3])):
			have += 1
			by_voice[v][0] += 1
		else:
			missing.append(str(r[3]))
	print("NPC voice clips recorded: %d of %d" % [have, have + missing.size()])
	for v: String in TalkLines.VOICES:
		var c: Array = by_voice.get(v, [0, 0])
		print("  %-17s %3d / %3d" % [v, c[0], c[1]])
	if "--list" in args:
		for m in missing:
			print("  missing: " + m)
	if not missing.is_empty():
		print("WARN: %d clips not recorded yet (captions only for those; --list names them)" % missing.size())
	get_tree().quit(0)
