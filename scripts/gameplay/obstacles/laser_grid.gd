class_name LaserGrid
extends Node3D
## A laser grid (M9, the Casino's count room). Stepping into `area` while it's
## live trips the alarm. It's dark (and safe) while the security cameras are off
## (the laptop on the panel) or while an EMP covers it.
## Host-simulated; every peer draws the beams from the same rule.

const ALARM_TEXT := "The lasers tripped the alarm!"
const BEAMS := 5

var heist: Node
## The floor box the beams cover (level coordinates, already mirrored).
var area := AABB()

var _beams: Array[MeshInstance3D] = []


func _ready() -> void:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(1, 0.1, 0.1)
	mat.emission_enabled = true
	mat.emission = Color(1, 0.1, 0.1)
	for i in BEAMS:
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(area.size.x, 0.02, 0.02)
		bm.material = mat
		mi.mesh = bm
		var c := area.get_center()
		mi.position = Vector3(c.x, Storey.floor_of(area) + 0.3 + i * 0.4, area.position.z + area.size.z * float(i + 1) / float(BEAMS + 1))
		add_child(mi)
		_beams.append(mi)


## Are the lasers on right now?
func is_live() -> bool:
	return heist != null and heist.is_active() and heist.cameras_on and not heist.emp_covers(Vector3(area.get_center().x, Storey.floor_of(area), area.get_center().z))


func _process(_delta: float) -> void:
	var live := is_live()
	for b in _beams:
		b.visible = live


func _physics_process(_delta: float) -> void:
	if heist == null or not multiplayer.is_server() or not is_live() or heist.is_alarm():
		return
	for p: Node3D in heist.get_visible_players():
		var pos := p.global_position + Vector3(0, 0.5, 0)
		if Storey.in_area(area, pos):
			heist.heist_event.emit("lasers_tripped", {"by": p.name.to_int()})
			heist.raise_alarm(ALARM_TEXT, p.name.to_int())
			return
