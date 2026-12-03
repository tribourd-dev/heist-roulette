class_name GBNightFoundersDay
extends GBNight
## Grand Bank night: Founder's Day. A reception in the hall: a champagne tower
## by the Founder's Statue (a knock-over prop: a loud crash), and the people
## upstairs come down to it. The secretary and the trader join the customers
## round the statue, and the executive floor's guard stands by it: the
## executive floor is empty, the statue has an audience.

const TOWER_AT := Vector3(-5.6, 0.0, -1.9)
const TOWER_SIZE := Vector3(0.7, 1.2, 0.7)
const GUESTS: Array[String] = ["Secretary", "Trader"]  # i18n-ignore (node names)
## Where the guests mingle (unmirrored), round the statue.
const MINGLE: Array[Vector3] = [Vector3(-2.2, 0, -2.4), Vector3(-4.6, 0, -2.2), Vector3(-1.0, 0, -3.2), Vector3(-5.2, 0, -3.4)]
const GUARD := "GuardExec"
const WATCH: Array[Vector3] = [Vector3(-6.0, 0, -3.0), Vector3(0.5, 0, -3.0)]

var tower: Node3D


func id() -> String:
	return "founders_day"


func brief() -> String:
	return tr("TONIGHT: Founder's Day — a reception round the statue; the top floor's empty, the statue has an audience")


func setup() -> void:
	tower = level._add_prop("ChampagneTower", TOWER_AT, TOWER_SIZE, Color(0.95, 0.88, 0.55), 0.0)
	var mesh_node := tower.get_node_or_null("Mesh") as MeshInstance3D
	if mesh_node != null:
		mesh_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	label(tower, tr("CHAMPAGNE"), Vector3(0, 0.9, 0), Color(1, 0.95, 0.7), 32)
	var g := guard_named(GUARD)
	if g != null:
		repost(g, WATCH, true)
	var i := 0
	for n in GUESTS:
		var c := civilian_named(n)
		if c == null:
			continue
		var spot: Array[Vector3] = [m(MINGLE[i % MINGLE.size()]), m(MINGLE[(i + 2) % MINGLE.size()])]
		c.position = spot[0]
		c._home = spot[0]
		c.wander = spot
		i += 1
