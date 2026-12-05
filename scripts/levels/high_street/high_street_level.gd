class_name HighStreetLevel
extends Level
## The Prosperous & Unassailable Bank: High Street (level id "high_street"), the
## mid-size bank between the Branch Office and the Head Office: the Branch
## Office's bones grown up, five storeys from the vault level to the roof, a
## four-layer vault and three routes in. Spec:
## docs/superpowers/specs/2026-12-04-high-street-branch-design.md; epic #586.
##
## In construction (Levels.IN_CONSTRUCTION: only with --level=high_street).
## Stage 1.1 (#594): the room table (HSRooms) and a floor for every room on
## every storey. Stage 1.2 (#595): the shell (HSShell). The shell's walls (#595), the stairs and links (#596), the ways
## in (#597) and the navmesh zones (#598) build on it.

const BRIEF: Array[String] = [
	"HIGH STREET — the branch with the vault two floors down",
]
const FLOOR_COLOR := {
	HSRooms.PUBLIC: Color(0.42, 0.47, 0.42),  # the Branch Office's green, greybox
	HSRooms.STAFF: Color(0.45, 0.43, 0.40),
	HSRooms.VAULT: Color(0.48, 0.40, 0.33),
}


func level_id() -> String:
	return "high_street"


func display_name() -> String:
	return I18n.pack("The Prosperous & Unassailable Bank: High Street")  # translated where shown


func brief() -> Array[String]:
	return BRIEF


## The street's ground reaches under the café, the yard and the back lane.
func ground() -> AABB:
	return AABB(Vector3(-40, -0.5, -44), Vector3(80, 0.5, 64))


func build_target() -> void:
	_build_floors()
	HSShell.build(self)  # 1.2 (#595): every wall, railing and parapet from the table


## A floor for every room on every storey (the ground floor stands on the
## street's ground; the others get a slab), voids and outdoor rooms left open.
func _build_floors() -> void:
	for r: Dictionary in HSRooms.rooms():
		var kind: String = r.kind
		if kind == HSRooms.VOID:
			continue
		var k := int(r.k)
		var y := Storey.y(k)
		var color: Color = FLOOR_COLOR.get(r.access, C_FLOOR)
		var i := 0
		for rect: Rect2 in r.rects:
			var c := rect.get_center()
			if k != 0 and kind != HSRooms.OUTDOOR:
				_slab("%sFloor%d" % [r.code, i], AABB(Vector3(rect.position.x, y, rect.position.y), Vector3(rect.size.x, 0.0, rect.size.y)))
			elif k == 2:
				_slab("%sFloor%d" % [r.code, i], AABB(Vector3(rect.position.x, y, rect.position.y), Vector3(rect.size.x, 0.0, rect.size.y)))
			if kind != HSRooms.OUTDOOR:
				_floor(Vector3(c.x, y + 0.01, c.y), Vector3(rect.size.x, 0.02, rect.size.y), color, "tile" if r.access == HSRooms.PUBLIC else "concrete")
			i += 1
