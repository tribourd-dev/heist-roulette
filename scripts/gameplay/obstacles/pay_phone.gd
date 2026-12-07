class_name PayPhone
extends Obstacle
## A pay phone (#186), one per target. A civilian running for help heads for
## whichever is nearer, a working phone or an awake guard, and calls the police
## from here (Civilian.CState.CALL, CALL_TIME). A finished call raises the alarm
## with the police already on their way (HEAD_START seconds off the timer).
##
## The crew can cut the line first: quietly with bolt cutters, or by ripping
## the handset out, which guards within NOISE_RADIUS hear. `open` means "dead";
## `how` says which ("cut" or "ripped").
##
## Anyone can repair a dead phone (#512, the Informant spec's "Phone lines"):
## splice a cut line (SPLICE_TIME, quiet) or rewire a ripped-out phone
## (REWIRE_TIME, a REWIRE_NOISE m noise at the end). It works again, for
## civilians too, and its label shows the repair for the rest of the heist:
## a clue, never a name. Lines can be cut and repaired any number of times.
##
## Calls (#513, #515): a player with the call_home objective, and the informant
## once their evidence missions are done, get "Make a call" on a working phone
## (the same words, so the prompt gives nobody away; a held pair of bolt cutters
## still offers the cut). A call dials quietly (6 m) and leaves the receiver
## warm for WARM_TIME s (the label says so): a clue, not proof.
##
## The old tip lever (the saboteur calling the police on the crew) is retired (#516).

const CUT_TIME := 1.0
const RIP_TIME := 2.5
const NOISE_RADIUS := 8.0
const CALL_TIME := 4.0
const HEAD_START := 20.0
const CALLED_ALARM_TEXT := "A civilian called the police!"
const SPLICE_TIME := 5.0
const REWIRE_TIME := 10.0
const REWIRE_NOISE := 3.0
## How long a call leaves the receiver warm (its label says so).
const WARM_TIME := 30.0
## A call home (the call_home Chaos objective, #513): hold E on a working phone.
const CALL_HOME_HOLD := Informant.CALL_HOLD  # the informant's call takes as long: timing gives nobody away (#519 review)

# Synced (with Obstacle's `open` and `how`)
## The last repair: "" (never), "spliced" or "taped". Kept while it's cut again.
var repaired := ""
## How many times it was repaired this heist.
var repairs := 0
## Seconds the receiver stays warm after a player's call (host counts it down).
var warm_left := 0.0

var _rings := {}  # host: "peer|repairs" -> rings made (at most WIRES - 1 a tangle: no ringing on demand)
var _label: Label3D
var _cord: MeshInstance3D
var _tape: MeshInstance3D


func _ready() -> void:
	super()
	_label = Label3D.new()
	_label.position = Vector3(0, 0.65, 0)
	_label.font_size = 28
	_label.outline_size = 6
	_label.double_sided = false
	add_child(_label)
	_cord = MeshInstance3D.new()
	var m := BoxMesh.new()
	m.size = Vector3(0.04, 0.6, 0.04)
	_cord.mesh = m
	_cord.position = Vector3(0, -0.6, 0)  # dangling under it
	add_child(_cord)
	_tape = MeshInstance3D.new()  # placeholder: a bit of tape on a repaired cord
	var tm := BoxMesh.new()
	tm.size = Vector3(0.07, 0.08, 0.07)
	_tape.mesh = tm
	var tape_mat := StandardMaterial3D.new()
	tape_mat.albedo_color = Color(0.85, 0.75, 0.3)
	_tape.material_override = tape_mat
	_tape.position = Vector3(0, -0.45, 0)
	_tape.visible = false
	add_child(_tape)
	NetUtil.add_sync(self, [".:repaired", ".:repairs", ".:warm_left"])
	_place_label()


## A sign on the wall above the phone, facing the room. (A billboard swung half
## into the wall when seen at an angle and read "PAY PH".) Walls must be in the
## physics space to find the wall: wait for physics, like ObstacleDress.
func _place_label() -> void:
	for i in 2:
		await get_tree().physics_frame
		if not is_inside_tree():
			return
	var size := Vector3(0.3, 0.8, 0.5)
	for c in get_children():
		if c is CollisionShape3D and (c as CollisionShape3D).shape is BoxShape3D:
			size = ((c as CollisionShape3D).shape as BoxShape3D).size
	var yaw := ObstacleDress.facing_yaw(self, size)
	var out := Vector3(sin(yaw), 0, cos(yaw))  # the front, away from the wall (local)
	var depth := absf(out.x) * size.x + absf(out.z) * size.z
	_label.rotation.y = yaw
	_label.position = Vector3(0, 0.65, 0) + out * (depth / 2.0 + 0.02)


## The label (for tests).
func label() -> Label3D:
	return _label


## Working: nobody has cut it (or it was repaired since).
func works() -> bool:
	return not open


func reset() -> void:
	super()
	repaired = ""
	repairs = 0
	warm_left = 0.0
	_rings.clear()


## A dead phone offers its repair to anyone (Obstacle offers nothing once open).
func get_interaction(target: String, peer: int) -> Dictionary:
	if not open:
		return super(target, peer)
	if target != interact_id or heist == null or not heist.is_active() or not heist.can_act(peer):
		return {}
	return repair_offer(how, repairs)


## What repairing a phone killed `dead_how` takes, after `rev` repairs (each
## repair is fresh wiring: the puzzle starts over, #633). Pure.
static func repair_offer(dead_how: String, rev := 0) -> Dictionary:
	if dead_how == "ripped":  # more wires, then clip the handset (#633)
		return {"prompt": "Rewire the phone", "time": REWIRE_TIME, "puzzle": "rewire", "rev": rev}
	return {"prompt": "Splice the line", "time": SPLICE_TIME, "puzzle": "wires", "rev": rev}  # wire matching (#628)


func _offer(peer: int) -> Dictionary:
	var inf = _informant()
	if inf != null and is_inside_tree() and multiplayer.is_server() and inf.just_called(peer):
		return {"prompt": tr("Hang up"), "time": 0.0, "info_only": true}  # no rip by a second hold (#515 review)
	if inf != null and heist.carried_tool(peer) != "bolt_cutters" and inf.can_call(peer):
		return {"prompt": "Make a call", "time": Informant.CALL_HOLD}  # the informant's call reads like call_home's
	if heist.carried_tool(peer) != "bolt_cutters" and has_call_home(peer):
		return {"prompt": "Make a call", "time": CALL_HOME_HOLD}  # the informant's call (task 4) reads the same
	if heist.carried_tool(peer) == "bolt_cutters":
		return {"prompt": "Cut the phone line", "time": CUT_TIME, "tool": "bolt_cutters", "puzzle": "tangle", "rev": repairs}  # follow the tangle (#633)
	return {"prompt": "Rip out the phone (loud)", "time": RIP_TIME, "hint": "Bolt cutters cut the line quietly"}


func _use(peer: int) -> void:
	if open:
		_repair(peer)  # first: a dead line carries no call, whoever holds it (#512 review)
		return
	var inf = _informant()
	if inf != null and heist.carried_tool(peer) != "bolt_cutters" and inf.can_call(peer):
		inf.make_call(peer)  # the sting's clock starts (sting.gd)
		warm_left = WARM_TIME
		return
	if heist.carried_tool(peer) != "bolt_cutters" and has_call_home(peer):
		heist.heist_event.emit("phone_call", {"by": peer, "kind": "home", "loud": false})
		warm_left = WARM_TIME
		return
	var quiet: bool = heist.carried_tool(peer) == "bolt_cutters"
	print("[heist] phone line %s" % ("cut" if quiet else "ripped out"))
	if not quiet:
		heist.make_noise(global_position, NOISE_RADIUS)
	heist.heist_event.emit("phone_cut", {"by": peer, "loud": not quiet})
	_open()
	how = "cut" if quiet else "ripped"


func _informant():
	return heist.get_informant() if heist != null and heist.has_method("get_informant") else null


## Is the receiver still warm from a player's call? (Its label says so.)
func phone_warm() -> bool:
	return warm_left > 0.0


## Does `peer` have the call_home objective? The host asks the deal; a client
## knows only its own (Roles.my_objective).
func has_call_home(peer: int) -> bool:
	var roles := get_tree().get_first_node_in_group("roles") if is_inside_tree() else null
	if roles == null:
		return false
	if multiplayer.is_server():
		return roles.has_method("objective_of") and roles.objective_of(peer) == "call_home"
	return peer == multiplayer.get_unique_id() and roles.get("my_objective") == "call_home"


## Host: `peer` held the repair long enough (request_interact checked it).
func _repair(peer: int) -> void:
	var rewired := how == "ripped"
	if rewired:
		heist.make_noise(global_position, REWIRE_NOISE)
	open = false
	repaired = "taped" if rewired else "spliced"
	repairs += 1
	how = ""
	print("[heist] phone %s" % ("rewired" if rewired else "spliced"))
	heist.heist_event.emit("phone_repaired", {"by": peer, "how": repaired})


## Host: a fumble in one of the phone's puzzles (PuzzleHost checked it). Never
## the alarm by itself:
## - a wrong wire while splicing or rewiring sparks, a small noise (#628);
## - the handset dropped short of its cradle clatters, as small (#633);
## - a wrong wire snipped in the tangle makes the phone ring once, as loud as
##   ripping it out (NOISE_RADIUS, #633).
func puzzle_mistake(peer: int, puzzle: String, kind: String) -> void:
	if puzzle in ["wires", "rewire"] and kind == "spark":
		heist.make_noise(global_position, PuzzleWires.SPARK_NOISE)
		heist.heist_event.emit("wire_spark", {"by": peer})
	elif puzzle == "rewire" and kind == "clatter":
		heist.make_noise(global_position, PuzzleRewire.CLATTER_NOISE)
		heist.heist_event.emit("handset_clatter", {"by": peer})
	elif puzzle == "tangle" and kind == "ring":
		var k := "%d|%d" % [peer, repairs]
		if int(_rings.get(k, 0)) >= PuzzleTangle.WIRES - 1:
			return  # every wrong wire is snipped already: a ring now is made up
		_rings[k] = int(_rings.get(k, 0)) + 1
		heist.make_noise(global_position, NOISE_RADIUS)
		heist.heist_event.emit("phone_ring", {"by": peer})


## Host: `civ` finished a call.
func complete_call(civ: Node3D) -> void:
	if open or heist == null:
		return
	heist.police_called(str(civ.name), int(civ.get("reporting_on")), HEAD_START, CALLED_ALARM_TEXT)


## Cut or not, the phone stays on the wall.
func _process(delta: float) -> void:
	collision_layer = 1
	if warm_left > 0.0 and is_inside_tree() and multiplayer.is_server():
		warm_left = maxf(0.0, warm_left - delta)
	if _cord:
		_cord.visible = open
	if _tape:
		_tape.visible = repaired != "" and not open
	if _label:
		var warm: bool = not open and phone_warm()
		_label.text = tr("LINE CUT") if open else label_text(repaired)
		if warm:
			_label.text += "\n" + tr("(the receiver's still warm)")
		_label.modulate = Color(0.7, 0.7, 0.7) if open else (Color(1, 0.6, 0.3) if warm else Color(0.9, 0.9, 1.0))


## The working phone's sign: shows the last repair. Pure (translated).
static func label_text(repair: String) -> String:
	match repair:
		"spliced":
			return I18n.t("PAY PHONE (spliced)")
		"taped":
			return I18n.t("PAY PHONE (taped together)")
	return I18n.t("PAY PHONE")
