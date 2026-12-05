class_name HSNav
extends RefCounted
## The High Street Branch's navmesh (#598): baked per zone, as the Grand Bank
## does (GrandBankLevel.zone_navmesh, one parse of the colliders). Each stair
## has a zone of its own spanning its storeys, with flat floor at both ends;
## each storey is one zone round them (the ground's takes the street, the lanes
## and the yard). Neighbouring zones share a face, and a face only ever cuts
## flat floor or a wall, never a flight, so the regions join at the landings.

## The stairs' zones: {rect (x/z, unmirrored), from_k, to_k}.
const STAIR_ZONES := [
	# The staff stair's shaft, flush with the vault stair's zone on z -20.5 (a
	# T of zone faces in the B1 doorway between them logged an edge error).
	{"rect": Rect2(12, -34, 5, 13.5), "from_k": -2, "to_k": 2},
	{"rect": Rect2(4, -34, 8, 13.5), "from_k": -2, "to_k": 0},  # the vault stair: antechamber, checkpoint, lobby
	{"rect": Rect2(16, -14, 5, 12), "from_k": -1, "to_k": 0},  # the deposit stair
	{"rect": Rect2(-25, -25.5, 3, 11), "from_k": -1, "to_k": 0},  # the café's cellar stair
	{"rect": Rect2(-32, -25.5, 3.5, 11), "from_k": 0, "to_k": 1},  # the café's back stair
	{"rect": Rect2(-18, -10.5, 15, 4), "from_k": 0, "to_k": 1},  # the grand stair
	{"rect": Rect2(22, -34, 3, 20), "from_k": 0, "to_k": 2},  # the fire escape and its landing
]
## Each storey's own zone before the stairs are cut out of it.
const GROUND := Rect2(-40, -44, 80, 64)
const UPPER := Rect2(-33, -39, 66, 40)


## Every zone, unmirrored. Pure.
static func zones() -> Array[AABB]:
	var out: Array[AABB] = []
	for z: Dictionary in STAIR_ZONES:
		out.append(band(z.rect, int(z.from_k), int(z.to_k)))
	for k in range(HSRooms.LOWEST, HSRooms.HIGHEST + 1):
		var cut: Array[Rect2] = []
		for z: Dictionary in STAIR_ZONES:
			if k >= int(z.from_k) and k <= int(z.to_k):
				cut.append(z.rect)
		for part in Level.cut_rects(GROUND if k == 0 else UPPER, cut):
			out.append(band(part, k, k))
	return out


## A zone over `rect` from storey k0's floor to k1's (a little under the one, a
## head's height over the other). Pure.
static func band(rect: Rect2, k0: int, k1: int) -> AABB:
	var y0 := Storey.y(k0) - 0.6
	var y1 := Storey.y(k1) + 3.0
	return AABB(Vector3(rect.position.x, y0, rect.position.y), Vector3(rect.size.x, y1 - y0, rect.size.y))


## Bake `lvl`'s zones from one parse; returns the regions added.
static func bake(lvl: Level) -> Array[NavigationRegion3D]:
	var source := NavigationMeshSourceGeometryData3D.new()
	NavigationServer3D.parse_source_geometry_data(lvl._nav.navigation_mesh, source, lvl._nav)
	var regions: Array[NavigationRegion3D] = []
	for zone in zones():
		if lvl.mirrored:
			zone.position.x = -(zone.position.x + zone.size.x)
		var nm := GrandBankLevel.zone_navmesh(lvl._nav.navigation_mesh, zone)
		NavigationServer3D.bake_from_source_geometry_data(nm, source)
		if nm.get_polygon_count() == 0:
			continue
		var region := NavigationRegion3D.new()
		region.name = "NavZone%d" % regions.size()
		region.navigation_mesh = nm
		lvl.add_child(region, true)
		regions.append(region)
	return regions
