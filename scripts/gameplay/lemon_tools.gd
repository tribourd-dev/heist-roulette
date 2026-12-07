class_name LemonTools
extends Node
## A lemon tool each run (#336; spec docs/superpowers/specs/2026-12-01-lemon-tool-design.md).
## A child of heist.gd.
##
## At heist start the host picks one tool on the van's rack as the lemon,
## seeded by the layout seed (none on seed 0; `--lemon=ID|none` forces it), and
## every peer puts a small yellow sticker on it:
## - lockpicks snap on the third missed pin (a spare set, not a lemon, is back
##   on the rack SPARE_TIME later);
## - the laptop blue-screens the first time the panel's hack starts, until the
##   holder smacks it (LMB);
## - the bolt cutters squeak: every cut started is heard SQUEAK_RADIUS away;
## - the drill sticks at full heat: once there it can't cool for STICK_TIME.
## None of it can soft-lock a heist: every barrier keeps its answer.
##
## Host-authoritative (`lemon` and `bluescreen` are synced); a missed pin is
## judged on the picker's machine, as the pins are, and reported here.

const NetUtil := preload("res://scripts/net_util.gd")

const LEMONS: Array[String] = ["lockpicks", "laptop", "bolt_cutters", "drill"]
const SNAP_MISSES := 3
const SPARE_TIME := 30.0
const STICK_TIME := 5.0
## The drill sticks once its heat reaches this (a braced drill tops out just under 1).
const STICK_AT := 0.9
const SQUEAK_RADIUS := 9.0
const SMACK_NOISE := 4.0
const STICKER := "LemonSticker"

var heist: Node

# Synced
var lemon := ""
var bluescreen := false
## The tool showing the sticker (and "(lemon)"): tonight's lemon, until the
## saboteur swaps the lemon to another tool (#341) and the sticker lies.
var sticker := ""

# Host
var _misses := 0
var _blued_once := false
var _spare_left := 0.0
var _stuck := {}  # drill target -> seconds it stays stuck hot
var _sticker_on := ""  # every peer: the tool id carrying the sticker


func _ready() -> void:
	add_to_group("lemon_tools")
	NetUtil.add_sync(self, [".:lemon", ".:bluescreen", ".:sticker"])


func reset() -> void:
	if _spare_left > 0.0:
		_bring_spare()
	lemon = ""
	sticker = ""
	bluescreen = false
	_misses = 0
	_blued_once = false
	_stuck.clear()


# --- Pure rules (unit-tested) ---------------------------------------------------

## The lemon for layout `seed` among the tools the van carries (`have`): "" on seed 0.
## Lockpicks only count where there's a lock to pick, the laptop only where
## there's a panel (useful_here()).
static func pick(layout_seed: int, have: Array) -> String:
	if layout_seed == 0:
		return ""
	var options := LEMONS.filter(func(t: String) -> bool: return t in have)
	if options.is_empty():
		return ""
	return options[absi(hash([layout_seed, "lemon"])) % options.size()]


## Do lemon picks snap after `misses` missed pins?
static func snaps(misses: int) -> bool:
	return misses >= SNAP_MISSES


# --- Host ---------------------------------------------------------------------------

## Host, at heist start: pick tonight's lemon.
func choose() -> void:
	reset()
	var have: Array = []
	for t in heist.get_tools():
		if useful_here(t.tool_id):
			have.append(t.tool_id)
	var forced: String = Network.dev_lemon
	if forced == "none":
		lemon = ""
	elif forced != "":
		lemon = forced if forced in have else ""
	else:
		lemon = pick(int(heist.layout_seed), have)
	sticker = lemon
	if lemon != "":
		print("[lemon] tonight's lemon: %s" % lemon)


## Host (#341, the saboteur): tool `id` is the lemon now. The sticker stays
## where it was. A fresh lemon: its misses and its blue screen start over.
func swap_to(id: String) -> void:
	lemon = id
	_misses = 0
	_blued_once = false


## Is the lemon misbehaving right now (blue-screened, a drill stuck hot)? The
## saboteur's swap waits it out: ending it would be a tell (#341).
func acting_up() -> bool:
	return bluescreen or not _stuck.is_empty()


## Would lemon `id` do anything on this target? Lockpicks need the office door
## (the only "pick" lock), the laptop the security panel; the cutters and the
## drill misbehave wherever they're used.
func useful_here(id: String) -> bool:
	match id:
		"lockpicks":
			return _has_target("office_door")
		"laptop":
			return _has_target("panel")
	return id in LEMONS


func _has_target(id: String) -> bool:
	var level = heist.get("level")
	return level != null and level.obstacles.has(id)


func _tool(id: String) -> Node3D:
	for t in heist.get_tools():
		if t.tool_id == id:
			return t
	return null


## Host: `peer` pushed a lock pin too far (PuzzleHost, #629: it checked there is
## an open pins puzzle and rate-limited the reports).
func miss(peer: int) -> void:
	if lemon != "lockpicks" or heist.carried_tool(peer) != "lockpicks" or not heist.can_act(peer):
		return
	_misses += 1
	if snaps(_misses):
		_snap(peer)


func _snap(peer: int) -> void:
	var picks := _tool("lockpicks")
	heist.drop_item_of(peer)
	if picks != null:
		picks.visible = false
		picks.position = picks.home + Vector3(0, -100, 0)  # out of play until the spare
	lemon = ""  # the spare is a plain set
	if sticker == "lockpicks":
		sticker = ""
	_spare_left = SPARE_TIME
	print("[lemon] the lockpicks snapped (%d)" % peer)
	heist.heist_event.emit("lemon_snapped", {"by": peer, "tool": "lockpicks"})


func _bring_spare() -> void:
	_spare_left = 0.0
	var picks := _tool("lockpicks")
	if picks != null:
		picks.reset()
		print("[lemon] a spare set of lockpicks is on the van rack")


## Host: someone started holding E on `target` (Heist._record_start).
func on_hold_start(peer: int, target: String) -> void:
	var held: String = heist.carried_tool(peer)
	if lemon == "laptop" and held == "laptop" and target == "panel" and not _blued_once:
		bluescreen = true
		_blued_once = true
		print("[lemon] the laptop blue-screened (%d)" % peer)
		heist.heist_event.emit("laptop_bluescreen", {"by": peer})
	elif lemon == "lockpicks" and held == "lockpicks" and _offer_tool(target, peer) == "lockpicks" 			and heist.get("_puzzles") != null and heist._puzzles.hold_instead(peer):
		miss(peer)  # "Hold instead" has no pins to overshoot: each try slips one, the third snaps them (#638 review)
	elif lemon == "bolt_cutters" and held == "bolt_cutters" and _offer_tool(target, peer) == "bolt_cutters":
		var p: Node3D = heist.get_player(peer)
		if p != null:
			heist.make_noise(p.global_position, SQUEAK_RADIUS, false)
		heist.heist_event.emit("lemon_squeak", {"by": peer})


## The tool the offer on `target` for `peer` runs ("" for none): a cut says
## "bolt_cutters" (chained gate, hatch, pay phone), so freeing a teammate with
## the cutters in hand doesn't squeak.
func _offer_tool(target: String, peer: int) -> String:
	for p in get_tree().get_nodes_in_group("interaction_providers"):
		if p.has_method("get_interaction"):
			var o: Dictionary = p.get_interaction(target, peer)
			if not o.is_empty():
				return str(o.get("tool", ""))
	return ""


## Any peer -> host: I smacked my laptop.
@rpc("any_peer", "call_local", "reliable")
func request_smack() -> void:
	if multiplayer.is_server():
		smack(_sender())


## Host: `peer` smacks the blue-screened laptop they hold. True if it fixed it.
func smack(peer: int) -> bool:
	if not bluescreen or heist.carried_tool(peer) != "laptop" or not heist.can_act(peer):
		return false
	bluescreen = false
	var p: Node3D = heist.get_player(peer)
	if p != null:
		heist.make_noise(p.global_position, SMACK_NOISE, false)
	print("[lemon] the laptop is back (%d smacked it)" % peer)
	heist.heist_event.emit("laptop_smacked", {"by": peer})
	return true


## The panel's offer while the laptop is blue (Heist.get_interaction).
func panel_offer() -> Dictionary:
	return {"prompt": Glyphs.fill(tr("Blue screen! Smack it ({fire})")), "time": 0.0, "info_only": true}


## Host (DrillHeat): is the drill on `target` stuck hot? `heat` is its heat
## now, `drilling` whether someone's on it. It sticks once its heat reaches
## the top (DrillHeat.RED and up, so a braced drill, which stays under full,
## sticks too) and then can't cool for STICK_TIME counted from when the
## drilling stops. Per target; cooled off, it can stick again.
func drill_stuck(target: String, heat: float, delta: float, drilling := false) -> bool:
	if lemon != "drill":
		return false
	if not _stuck.has(target):
		if heat >= STICK_AT:
			_stuck[target] = STICK_TIME
			print("[lemon] the drill stuck at full heat")
			heist.heist_event.emit("lemon_drill_stuck", {"target": target})
		return false
	var left := float(_stuck[target])
	if drilling:
		return false  # it's heating anyway; the stick starts when you let go
	if left > 0.0:
		_stuck[target] = left - delta
		return true
	if heat <= 0.0:
		_stuck.erase(target)  # cooled right off: it can stick again
	return false


## Host: count the spare down (public for tests).
func tick(delta: float) -> void:
	if _spare_left > 0.0:
		_spare_left -= delta
		if _spare_left <= 0.0:
			_bring_spare()


func _physics_process(delta: float) -> void:
	if heist != null and multiplayer.is_server():
		tick(delta)


# --- Every peer ----------------------------------------------------------------------

func _process(_delta: float) -> void:
	if heist == null or sticker == _sticker_on:
		return
	var old := _tool(_sticker_on) if _sticker_on != "" else null
	if old != null and old.get_node_or_null(STICKER) != null:
		old.get_node(STICKER).queue_free()
	_sticker_on = sticker
	var t := _tool(sticker) if sticker != "" else null
	if t != null:
		var s := MeshInstance3D.new()
		s.name = STICKER
		var box := BoxMesh.new()
		box.size = Vector3(0.09, 0.012, 0.09)
		s.mesh = box
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(1.0, 0.9, 0.1)
		mat.emission_enabled = true
		mat.emission = Color(0.5, 0.45, 0.0)
		s.material_override = mat
		s.position = Vector3(0, 0.12, 0)
		t.add_child(s)


func _sender() -> int:
	var s := multiplayer.get_remote_sender_id()
	return s if s != 0 else multiplayer.get_unique_id()
