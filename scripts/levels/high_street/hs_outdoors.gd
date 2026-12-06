class_name HSOutdoors
extends RefCounted
## The High Street Branch's outdoors (#597; spec section 2): the neighbours'
## blank walls that close the map (west past the café's side passage, east, the
## back lane's far side, the shopfronts across the street), the van's kerb, the
## yard's fence with its gate onto the back lane (yard_gate, a padlocked
## RollUpDoor: the Fire Drill's thermal charge or the drill from the lane,
## unlatched by hand from the yard; #613) and the gap from the alley, and the
## alley's fence.
## The ways in themselves are HighStreetLevel.approaches() (HSWaysIn). Pure
## placement plus tables.

const C_NEIGHBOUR := Color(0.55, 0.5, 0.46)
const C_FENCE := Color(0.3, 0.32, 0.34)
const C_KERB := Color(0.62, 0.62, 0.6)
## The neighbours' walls: two storeys, out of any reach.
const NEIGHBOUR_H := 7.4
## A fence is out of a running jump's reach (1.0 m) and a climb's.
const FENCE_H := 2.4
const FENCE_T := 0.12

## The neighbours' walls: [from, to] (x/z, unmirrored), closing the map.
const NEIGHBOURS := [
	[Vector2(-36, -38), Vector2(-36, 19.5)],  # west: the café's side passage runs inside it
	[Vector2(32, -38), Vector2(32, 19.5)],  # east: past the yard and the alley
	[Vector2(-36, -38), Vector2(32, -38)],  # the back lane's far side
	[Vector2(-36, 19.5), Vector2(32, 19.5)],  # the shopfronts across the street
]
## Fences: [from, to]. The yard's north side has its gate (YARD_GATE) cut out;
## the alley's end at the yard has a 2 m gap (ALLEY_GAP).
const FENCES := [
	[Vector2(22, -34), Vector2(26, -34)], [Vector2(30, -34), Vector2(32, -34)],  # the yard on the back lane
	[Vector2(22, -14), Vector2(24, -14)], [Vector2(26, -14), Vector2(32, -14)],  # the yard on the alley and the bins' corner
	[Vector2(28, -14), Vector2(28, 0)],  # the alley's east side
]
## The yard's vehicle gate onto the back lane (x 26-30 on z -34).
const YARD_GATE := Rect2(26, -34, 4, 0)
## The alley's way into the yard (x 24-26 on z -14).
const ALLEY_GAP := Rect2(24, -14, 2, 0)
## The kerb along the street front, between the van's bay and the building.
const KERB := Rect2(-36, 0.5, 68, 0.4)


static func build(lvl: Level) -> void:
	for w: Array in NEIGHBOURS:
		_wall(lvl, "Neighbour", w[0], w[1], NEIGHBOUR_H, 0.4, C_NEIGHBOUR)  # i18n-ignore (a node name)
	for f: Array in FENCES:
		_wall(lvl, "Fence", f[0], f[1], FENCE_H, FENCE_T, C_FENCE)  # i18n-ignore (a node name)
	var g := YARD_GATE
	var gate := RollUpDoor.new()
	gate.inside = Vector3(0, 0, 1)  # the yard is south of the lane (z only: a mirror keeps it)
	lvl._add_scripted_obstacle(gate, "yard_gate", "YardGate", Vector3(g.get_center().x, FENCE_H / 2.0, g.position.y),
		Vector3(g.size.x, FENCE_H, 0.15), C_FENCE.lightened(0.15))
	if HSYardArt.has(HSYardArt.GATE):
		HSArtProps.dress(gate, HSYardArt.GATE, Basis.IDENTITY, lvl.mirrored)  # #805: the shutter; -z is the lane
	# The kerb: a visual strip (a 0.12 m step would trip the van's ramp checks).
	var k := KERB
	lvl._visual_box(lvl, Vector3(k.get_center().x, 0.03, k.get_center().y), Vector3(k.size.x, 0.06, k.size.y), C_KERB)


static func _wall(lvl: Level, n: String, a: Vector2, b: Vector2, h: float, t: float, color: Color) -> void:
	var c := (a + b) / 2.0
	var along_x := absf(b.x - a.x) > absf(b.y - a.y)
	var size := Vector3(absf(b.x - a.x) + t, h, t) if along_x else Vector3(t, h, absf(b.y - a.y) + t)
	lvl._box(lvl._nav, n, Vector3(c.x, h / 2.0, c.y), size, color)
