class_name GBNightNightShift
extends GBNight
## Grand Bank night: the night shift. Workmen in the wing under renovation
## (wherever tonight's `reno` put it: GBVariants): work lights, and their power
## tools drown out any noise of COVER m or less made inside the wing (the
## polisher's rule, GrandBankLevel.masks_noise). The cost: the trader walks
## over to complain, and stays (a witness in the wing), and on four-player
## crews the lane guard keeps an eye on the workmen.

const COVER := 9.0
## Each wing's box (unmirrored, level space) and a lamp spot in it.
const WINGS := {
	"north_west": [AABB(Vector3(-28, 3.7, -48), Vector3(12, 3.5, 12)), Vector3(-22, 3.7, -42)],
	"vice_presidents": [AABB(Vector3(12, 7.4, -44), Vector3(8, 3.5, 17)), Vector3(16, 7.4, -34)],
	"deposit_hall": [AABB(Vector3(12, -3.7, -24), Vector3(16, 3.5, 12)), Vector3(20, -3.7, -18)],
}
const WITNESS := "Trader"  # i18n-ignore (a node name)
const GUARD := "GuardLane"

var wing := "north_west"


func id() -> String:
	return "night_shift"


func brief() -> String:
	return tr("TONIGHT: the night shift — workmen in the renovation; their power tools cover your noise in there")


func zone() -> AABB:
	return mbox(WINGS[wing][0])


func setup() -> void:
	wing = str(gb().variants.get("reno", "north_west")) if gb() != null else "north_west"
	var spot: Vector3 = WINGS[wing][1]
	for k in 2:
		var at := spot + Vector3(-2.0 + 4.0 * k, 0, 1.0 - 2.0 * k)
		var lamp := OmniLight3D.new()
		lamp.name = "WorkLight"
		lamp.light_color = Color(1.0, 0.92, 0.75)
		lamp.light_energy = 2.2
		lamp.omni_range = 8.0
		lamp.position = m(at + Vector3(0, 1.8, 0))
		level.add_child(lamp, true)
		var stand := mesh(level, _cyl(0.04, 1.8), m(at + Vector3(0, 0.9, 0)), Color(0.9, 0.75, 0.1))
		stand.name = "WorkLightStand"
		mesh(level, _box(Vector3(0.5, 0.35, 0.3)), m(at + Vector3(0, 1.85, 0)), Color(1, 0.95, 0.8), 2.0).name = "WorkLightHead"
	# A board on a stand (#574: it used to float).
	WorldSign.standing(level, "WorkSign", tr("WORK IN\nPROGRESS"), m(spot + Vector3(0, 1.5, 0)), spot.y, 0.0, 32,
		Color(0.1, 0.08, 0.02), Color(1.0, 0.8, 0.2))
	var c := civilian_named(WITNESS)
	if c != null:
		var pts: Array[Vector3] = [m(spot + Vector3(1, 0, 0)), m(spot + Vector3(-1, 0, 1))]
		c.position = pts[0]
		c._home = pts[0]
		c.wander = pts
	var g := guard_named(GUARD)
	if g != null:
		repost(g, [spot + Vector3(3, 0, 2), spot + Vector3(-3, 0, -2)], true)


func masks_noise(point: Vector3, radius: float) -> bool:
	return radius <= COVER and zone().has_point(point + Vector3(0, 0.3, 0))


func banner() -> String:
	return ""


static func _box(size: Vector3) -> BoxMesh:
	var b := BoxMesh.new()
	b.size = size
	return b


static func _cyl(r: float, h: float) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = r
	c.bottom_radius = r
	c.height = h
	return c
