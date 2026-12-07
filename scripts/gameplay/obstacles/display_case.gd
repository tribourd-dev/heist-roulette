class_name DisplayCase
extends Obstacle
## An alarmed glass display case with one jewelry bag inside. The glass cutter
## opens it quietly; smashing it needs no tool but trips the alarm at once.
## Its "Mesh" is the glass; the wooden base stays when it's open.

const CUT_TIME := 3.0
const SMASH_TIME := 1.0
const ALARM_TEXT := "A display case alarm went off!"


func _offer(peer: int) -> Dictionary:
	if heist.carried_tool(peer) == "glass_cutter":
		return {"prompt": "Cut the glass", "time": CUT_TIME, "tool": "glass_cutter", "puzzle": "circle"}  # trace it (#631)
	return {"prompt": "Smash the case (alarm!)", "time": SMASH_TIME, "hint": "A glass cutter opens it quietly"}


func _use(peer: int) -> void:
	var data := {"by": peer, "case": interact_id}
	if heist.carried_tool(peer) == "glass_cutter":
		how = "case_cut"
		heist.heist_event.emit("case_cut", data)
	else:
		how = "case_smashed"
		heist.heist_event.emit("case_smashed", data)
		heist.raise_alarm(ALARM_TEXT, peer)
		if marked and heist.has_method("get_job") and heist.get_job():
			heist.get_job().mark_lost()  # the Star cracked (#227)
	_open()


## Host: a crack while tracing the circle (#631, PuzzleHost checked it): a
## loud crack (PuzzleCircle.CRACK_NOISE m) at the case. Never a smash, never
## its alarm: the glass holds, the cut so far is lost.
func puzzle_mistake(peer: int, puzzle: String, kind: String) -> void:
	if puzzle == "circle" and kind == "crack":
		heist.make_noise(global_position, PuzzleCircle.CRACK_NOISE)
		heist.heist_event.emit("glass_crack", {"by": peer})


## The job's marked case (#227): the Star is in here. A gold label shows it.
var marked := false
## The label's text (translated): the museum's marked case holds a painting.
var tag_text := STAR_TEXT
const STAR_TEXT := "THE STAR"


func mark_job() -> void:
	marked = true
	var tag := Label3D.new()
	tag.name = "StarTag"
	tag.text = tr(tag_text)
	tag.position.y = 0.75
	tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	tag.font_size = 40
	tag.outline_size = 8
	tag.modulate = Color(1, 0.8, 0.2)
	add_child(tag)


## Every peer: a cut case keeps its glass with a disc cut from the lid; a
## smashed one loses it and leaves shards on the base (ObstacleLooks, #118).
func _process(delta: float) -> void:
	super(delta)
	var mesh := get_node_or_null("Mesh") as Node3D
	if mesh and open and how == "case_cut":
		mesh.visible = true  # walk-through still: the open lid is the way in
	if not open and not has_node("Looks"):  # i18n-ignore (a node name)
		return  # shut and never opened: nothing to draw
	ObstacleLooks.update(self, how, open, ObstacleLooks.box_size(self, Vector3(1.4, 0.7, 0.8)))
