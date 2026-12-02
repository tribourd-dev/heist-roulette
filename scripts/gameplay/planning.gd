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

var heist: Node

# Synced: hire ids chosen for this target.
var hires := PackedStringArray()

var _labels := {}  # id -> Label3D
var _header: Label3D
var _hired_level := ""


func _ready() -> void:
	add_to_group("interaction_providers")
	NetUtil.add_sync(self, [".:hires"])
	_header = Label3D.new()
	_header.font_size = 30
	_header.outline_size = 8
	_header.modulate = Color(1, 0.85, 0.3)
	_header.position = Vector3(SIGN_X - 0.04, SIGN_TOP + 0.45, SIGN_Z)
	_header.rotation.y = deg_to_rad(-90)
	add_child(_header)
	for i in ORDER.size():
		_add_sign(ORDER[i], Vector3(SIGN_X, SIGN_TOP - SIGN_STEP * i, SIGN_Z))
	if heist != null and heist.has_signal("heist_started"):
		heist.heist_started.connect(apply)


## Is there a planning board on this target?
func enabled() -> bool:
	return heist != null and (heist.level_id != "training" or heist.get("training_extras") == true)  # Field training (#280)


## Can `id` be hired here? (The depot has no office door for an inside man.)
func available(id: String) -> bool:
	if not enabled() or not HIRES.has(id) or heist.level == null:
		return false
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
	if not multiplayer.is_server() or not available(id) or not heist.is_staging():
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


# --- Interaction provider (E on a sign) ---------------------------------------------------

func get_interaction(target: String, peer: int) -> Dictionary:
	if not target.begins_with("plan:") or heist == null or not heist.is_staging():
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
	var label := Label3D.new()
	label.font_size = 24
	label.outline_size = 8
	label.position = pos + Vector3(-0.04, 0, 0)
	label.rotation.y = deg_to_rad(-90)  # readable from inside the van
	add_child(label)
	_labels[id] = label


func _process(_delta: float) -> void:
	if _header:
		_header.visible = heist != null and heist.is_staging() and enabled()
		_header.text = tr("HIRED HELP (host: hold E) — paid from the take")
	for id in _labels:
		var label: Label3D = _labels[id]
		var show: bool = heist != null and heist.is_staging() and available(id)
		label.visible = show
		if not show:
			continue
		var pct := int(round(float(HIRES[id].share) * 100.0))
		var mark := "[x]" if is_hired(id) else "[ ]"  # i18n-ignore
		label.text = "%s %s (%d%%)\n%s" % [mark, tr(HIRES[id].name), pct, tr(HIRES[id].text)]
		label.modulate = Color(0.5, 1.0, 0.6) if is_hired(id) else Color(0.9, 0.9, 0.9)


## Hires belong to one target: a new target clears them.
func _forget_stale() -> void:
	if heist != null and _hired_level != "" and _hired_level != heist.level_id and not hires.is_empty():
		if multiplayer.is_server():
			hires = PackedStringArray()
		_hired_level = ""
