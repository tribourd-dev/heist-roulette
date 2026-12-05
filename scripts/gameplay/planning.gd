class_name Planning
extends Node
## The planning board (#206): hired help, chosen by the host during staging on
## three signs on the van's east side. Each hire costs a share of the take
## (taken from every cut, nobody's saved cash), and only if the crew escapes.
## Rules: docs/superpowers/specs/2026-11-29-robbery-extras-design.md
##
## Applied when the heist starts (Play again applies them again). A new target
## clears them. Not on the training warehouse.

const NetUtil := preload("res://scripts/net_util.gd")
const HeistScript := preload("res://scripts/gameplay/heist.gd")

## id -> {name, share, text}. Order = the signs, front to back.
const HIRES := {
	"inside_man": {"name": "Inside man", "share": 0.15, "text": "the office or staff door starts unlocked"},
	"phone_tap": {"name": "Phone tap", "share": 0.05, "text": "the pay phone starts cut"},
	"cleaner": {"name": "Cleaner", "share": 0.10, "text": "nothing goes on the security tapes"},
}
const ORDER: Array[String] = ["inside_man", "phone_tap", "cleaner"]
const TOGGLE_TIME := 0.5
## On the dispatch van's right wall, inside, facing the cargo (#395).
const SIGN_X := 1.93
const SIGN_Z := 9.4
const SIGN_TOP := 1.75
const SIGN_STEP := 0.55
## The board behind the signs (#400): a jade panel with a gold trim on the wall,
## like the Dispatch bulkhead. Its middle (y), its size (height, length), and
## the text areas the labels are fitted to (m: along the wall, height).
const BOARD_Y := 1.44
const BOARD_SIZE := Vector2(2.02, 2.34)
const SIGN_TEXT := Vector2(2.12, 0.44)
const HEADER_TEXT := Vector2(2.12, 0.2)

var heist: Node

# Synced: hire ids chosen for this target.
var hires := PackedStringArray()

var _labels := {}  # id -> Label3D
var _header: Label3D
var _board: Node3D
var _hired_level := ""


func _ready() -> void:
	add_to_group("interaction_providers")
	NetUtil.add_sync(self, [".:hires"])
	_build_board()
	_header = _board_label(38, Vector3(SIGN_X - 0.03, SIGN_TOP + 0.42, SIGN_Z))
	_header.modulate = Color(1, 0.85, 0.3)
	for i in ORDER.size():
		_add_sign(ORDER[i], Vector3(SIGN_X, SIGN_TOP - SIGN_STEP * i, SIGN_Z))
	if heist != null and heist.has_signal("heist_started"):
		heist.heist_started.connect(apply)


## Is there a planning board on this target?
func enabled() -> bool:
	return heist != null and (heist.level_id != "training" or heist.get("training_extras") == true)  # Field training (#280)


## Targets with no office door for an inside man. Every target has a pay phone
## and a tape recorder. The ride's van-only level (#555) has none of them built
## yet, so the board asks this; test_target_load.gd checks it against full builds.
const NO_OFFICE_DOOR: Array[String] = ["grand_bank", "high_street", "depot", "chemical"]


## Can `id` be hired here? (The depot has no office door for an inside man.)
func available(id: String) -> bool:
	if not enabled() or not HIRES.has(id) or heist.level == null:
		return false
	if heist.level.get("full") == false:
		return id != "inside_man" or not str(heist.level_id) in NO_OFFICE_DOOR
	match id:
		"inside_man":
			return heist.level.obstacles.has("office_door")
		"phone_tap":
			return heist.get_pay_phone() != null
		"cleaner":
			return heist.get_tape_recorder() != null
	return false


func is_hired(id: String) -> bool:
	_forget_stale()
	return id in hires


## The take's share the hires cost, 0..0.3.
func total_share() -> float:
	_forget_stale()
	var s := 0.0
	for id in hires:
		s += float(HIRES[id].share)
	return s


## Brief lines for the hires (shown on the van and in the staging banner).
func brief_lines() -> Array[String]:
	_forget_stale()
	var out: Array[String] = []
	for id in hires:
		out.append(tr("HIRED: %s — %s") % [tr(HIRES[id].name), tr(HIRES[id].text)])
	return out


## Host, at the heist's start: set the hires up.
func apply() -> void:
	if heist == null or not multiplayer.is_server():
		return
	_forget_stale()
	for id in hires:
		if not available(id):
			continue
		match id:
			"inside_man":
				heist.office_door_open = true
			"phone_tap":
				heist.get_pay_phone()._open()
			"cleaner":
				heist.get_tape_recorder().take_quietly()
		print("[heist] hired help: %s" % id)


## Host: hire or cancel `id`.
func toggle(id: String) -> void:
	if not multiplayer.is_server() or not available(id) or not heist.is_staging() or _settled():
		return
	_forget_stale()
	var next := PackedStringArray(hires)
	if id in next:
		next.remove_at(next.find(id))
	else:
		next.append(id)
	hires = next
	_hired_level = heist.level_id
	heist.heist_event.emit("hire_changed", {"by": 1, "id": id, "hired": id in next})  # the host hires (#280: the tutorial listens)


## The van is braking for the job (#400): the hires are settled, like the job and tier.
func _settled() -> bool:
	return heist.has_method("ride_phase") and heist.ride_phase() == "braking"


# --- Interaction provider (E on a sign) ---------------------------------------------------

func get_interaction(target: String, peer: int) -> Dictionary:
	if not target.begins_with("plan:") or heist == null or not heist.is_staging() or _settled():
		return {}
	var id := target.substr(5)
	if not available(id):
		return {}
	if peer != 1:
		return {"prompt": tr("The host hires help here"), "time": 0.0, "info_only": true}
	var pct := int(round(float(HIRES[id].share) * 100.0))
	if is_hired(id):
		return {"prompt": tr("Cancel the %s") % tr(HIRES[id].name).to_lower(), "time": TOGGLE_TIME}
	return {"prompt": tr("Hire the %s (%d%% of the take)") % [tr(HIRES[id].name).to_lower(), pct], "time": TOGGLE_TIME}


@rpc("any_peer", "call_local", "reliable")
func request_interact(target: String) -> void:
	if not multiplayer.is_server():
		return
	var sender := multiplayer.get_remote_sender_id()
	if sender == 0:
		sender = multiplayer.get_unique_id()
	if get_interaction(target, sender).is_empty() or sender != 1:
		return
	toggle(target.substr(5))


# --- Signs ------------------------------------------------------------------------------

func _add_sign(id: String, pos: Vector3) -> void:
	var area := Area3D.new()
	area.name = "Plan_" + id
	area.position = pos
	area.collision_layer = 4
	area.collision_mask = 0
	area.set_meta("interact_id", "plan:" + id)
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.1, 0.45, 2.4)
	shape.shape = box
	area.add_child(shape)
	add_child(area)
	_labels[id] = _board_label(42, pos + Vector3(-0.03, 0, 0))


## A label on the board: wraps, top-aligned, readable from inside the van.
func _board_label(font_size: int, pos: Vector3) -> Label3D:
	var label := Label3D.new()
	label.font_size = font_size
	label.outline_size = 8
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.position = pos
	label.rotation.y = deg_to_rad(-90)  # facing into the cargo
	label.double_sided = false  # backed by the board: never mirrored
	add_child(label)
	return label


## The board: a gold plate behind a jade panel, flat on the van's east wall.
func _build_board() -> void:
	_board = Node3D.new()
	_board.name = "PlanBoard"
	add_child(_board)
	for part in [[DispatchVan.GOLD, 1.968, 0.06], [DispatchVan.JADE, 1.952, 0.0]]:
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.02, BOARD_SIZE.x + part[2], BOARD_SIZE.y + part[2])
		var mat := StandardMaterial3D.new()
		mat.albedo_color = part[0]
		mat.roughness = 0.7
		bm.material = mat
		mi.mesh = bm
		mi.position = Vector3(part[1], BOARD_Y, SIGN_Z)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_board.add_child(mi)


## Fits `label` to `size` (the bulkhead's rule) when its text changed.
func _fit(label: Label3D, text: String, size: Vector2) -> void:
	if label.text == text and label.has_meta("fitted"):
		return
	label.text = text
	HeistScript.fit_brief_board(label, size)
	label.set_meta("fitted", true)


func _process(_delta: float) -> void:
	if _header:
		_header.visible = heist != null and heist.is_staging() and enabled()
		_board.visible = _header.visible
		_fit(_header, tr("HIRED HELP (host: hold E) — paid from the take"), HEADER_TEXT)
	for id in _labels:
		var label: Label3D = _labels[id]
		var show: bool = heist != null and heist.is_staging() and available(id)
		label.visible = show
		if not show:
			continue
		var pct := int(round(float(HIRES[id].share) * 100.0))
		var mark := "[x]" if is_hired(id) else "[ ]"  # i18n-ignore
		_fit(label, "%s %s (%d%%)\n%s" % [mark, tr(HIRES[id].name), pct, tr(HIRES[id].text)], SIGN_TEXT)  # i18n-ignore (its parts are translated)
		label.modulate = Color(0.5, 1.0, 0.6) if is_hired(id) else Color(0.9, 0.9, 0.9)


## Hires belong to one target: a new target clears them.
func _forget_stale() -> void:
	if heist != null and _hired_level != "" and _hired_level != heist.level_id and not hires.is_empty():
		if multiplayer.is_server():
			hires = PackedStringArray()
		_hired_level = ""
