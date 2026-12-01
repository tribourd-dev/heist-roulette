class_name KoStars
extends Node3D
## Stars circling a knocked-out NPC's head (#332), until they're up again.
## Built from primitives; local to each peer (Vfx spawns it from a punch). The
## cartoon crew draw their own (ToonBody).

const COUNT := 5
const RADIUS := 0.28
const HEIGHT := 0.55  # out cold means lying down: over the head on the floor
const SPIN := 3.5  # radians per second
## Seconds before checking they're still down: the stars can beat the sync.
const GRACE := 0.5

var npc: Node3D
var _t := 0.0


func _ready() -> void:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(1.0, 0.86, 0.15)
	mat.emission_enabled = true
	mat.emission = mat.albedo_color
	mat.emission_energy_multiplier = 0.6
	for i in COUNT:
		var s := SphereMesh.new()
		s.radius = 0.045
		s.height = 0.09
		var mi := MeshInstance3D.new()
		mi.mesh = s
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)


func _process(delta: float) -> void:
	_t += delta
	if npc == null or not is_instance_valid(npc):
		queue_free()
		return
	var down: bool = npc.is_down() if npc.has_method("is_down") else npc.is_out()  # tied but awake: no stars
	if _t > GRACE and not down:
		queue_free()
		return
	var head := HEIGHT
	for i in get_child_count():
		var a := _t * SPIN + TAU * i / COUNT
		(get_child(i) as Node3D).position = Vector3(cos(a) * RADIUS, head + sin(a * 2.0) * 0.04, sin(a) * RADIUS)
