class_name GBNightPestControl
extends GBNight
## Grand Bank night: pest control. The east wing's ground floor (the security
## lobby, the bay and the pallet store) is tented: nobody works there tonight
## (the desk guard and the bay guard stay home), its cameras are switched off,
## and a haze hangs in it. A dead zone to cross, but you can't see far in it
## either. KEEP OUT signs on its doors.

const GUARDS: Array[String] = ["GuardDesk", "GuardBay"]
const CAMERAS: Array[String] = ["CamSecurity", "CamBay", "CamDock"]
## The haze (unmirrored boxes, level space): the rooms of D6 on the ground floor.
const HAZE: Array[AABB] = [
	AABB(Vector3(12.2, 0.0, -23.8), Vector3(3.6, 3.3, 11.6)), AABB(Vector3(16.0, 0.0, -17.8), Vector3(11.8, 3.3, 5.6)),
	AABB(Vector3(22.0, 0.0, -23.8), Vector3(5.8, 3.3, 5.6)), AABB(Vector3(16.2, 0.0, -37.8), Vector3(11.6, 3.3, 10.6)),
	AABB(Vector3(16.2, 0.0, -47.8), Vector3(11.6, 3.3, 7.6)),
]
const SIGNS: Array[Vector3] = [Vector3(14, 2.4, -11.8), Vector3(26, 2.4, -17.8)]


func id() -> String:
	return "pest_control"


func brief() -> String:
	return tr("TONIGHT: pest control — the east wing's ground floor is tented: nobody there, its cameras off, and a haze you can't see far in")


func setup() -> void:
	var haze := StandardMaterial3D.new()
	haze.albedo_color = Color(0.62, 0.7, 0.5, 0.55)
	haze.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	haze.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	haze.cull_mode = BaseMaterial3D.CULL_DISABLED
	haze.no_depth_test = false
	var i := 0
	for box: AABB in HAZE:
		# Layered sheets across the room: the further you look, the thicker it gets.
		var sheets := maxi(2, int(maxf(box.size.x, box.size.z) / 2.5))
		for k in sheets:
			var mi := MeshInstance3D.new()
			mi.name = "Haze%d" % i
			var q := QuadMesh.new()
			var along_x := box.size.x >= box.size.z
			q.size = Vector2(box.size.z if along_x else box.size.x, box.size.y)
			q.material = haze
			mi.mesh = q
			var t := (k + 0.5) / sheets
			var c := box.get_center()
			if along_x:
				c.x = box.position.x + box.size.x * t
				mi.rotation.y = PI / 2.0
			else:
				c.z = box.position.z + box.size.z * t
			mi.position = m(c)
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mi.set_meta("no_batch", true)
			level.add_child(mi, true)
			i += 1
	for at: Vector3 in SIGNS:
		# Taped on the nearest wall (#574: it used to float).
		WorldSign.on_wall(level, "PestSign", tr("PEST CONTROL\nKEEP OUT"), m(at), Storey.y(Storey.of(at.y)), 1.2, 32,
			Color(0.1, 0.08, 0.02), Color(0.95, 0.8, 0.2))
	for c in level.cameras:
		if str(c.name) in CAMERAS:
			c.broken = true


func start(_rng: RandomNumberGenerator) -> void:
	print("[night] pest control: the east wing is tented")


## Host: the wing's two guards stay home (every tick: the crew-size roster may
## put them back on duty when the heist starts).
func tick(_delta: float) -> void:
	for n in GUARDS:
		var g := guard_named(n)
		if g != null and not g.off_duty:
			g.retire()
