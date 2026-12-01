class_name GrandBankLevel
extends Level
## First National Bank: Head Office (level id "grand_bank"), the 15-minute bank
## with the vault deep within. Spec: docs/superpowers/specs/2026-12-01-grand-bank-design.md.
##
## STAGE 1, the shell and circulation (#351): every room and door gap (GBShell),
## every stair, ladder, chute, drop and vent between storeys (GBLinks), the
## lanes, scaffolding and fire escape (GBOutdoors), and the 12 ways in with
## placeholder gates and the shortcuts that open from inside (GBWaysIn). No
## NPCs, loot or set pieces yet (stages 2-4). Reachable only with
## --level=grand_bank: it is not on the job board (Levels.IN_CONSTRUCTION).
##
## The navmesh is baked per zone (GrandBankRooms.nav_zones(): districts by
## storey, each stairwell a zone of its own), from one parse of the level's
## colliders, and the zones join by edge connections at doors and landings.
## Gates and doors (obstacles) aren't part of it, as on every map: a guard's
## path goes through a door, and the door decides.

const BRIEF: Array[String] = [
	"HEAD OFFICE — five storeys, the vault on the lowest",
	"UNDER CONSTRUCTION — no guards or loot yet",
]
## Bake each zone's edge flush with its box (no agent-radius shrink there), so
## neighbouring zones meet and join (NavigationMesh.border_size, metres).
const NAV_BORDER := 1.0

## The stage 0 measurements, filled by build(): ms to parse the colliders, ms
## per zone baked, the regions made and their polygons.
var nav_parse_ms := 0.0
var nav_zone_ms: Array[float] = []
var nav_regions: Array[NavigationRegion3D] = []
var nav_polygons := 0


func level_id() -> String:
	return "grand_bank"


func display_name() -> String:
	return I18n.pack("First National Bank: Head Office")  # translated where shown


func brief() -> Array[String]:
	return BRIEF


## The street, the lanes round the block and the back lane (spec section 3).
func ground() -> AABB:
	return AABB(Vector3(-52, -0.5, -66), Vector3(104, 0.5, 86))


## The stairwells' flights open down to the lower ground floor.
func ground_holes() -> Array[Rect2]:
	return GrandBankRooms.holes_on(0)


func build_target() -> void:
	GBShell.build(self)
	GBLinks.build(self)
	GBOutdoors.build(self)
	GBWaysIn.build(self)


## The 12 ways in (GBWaysIn), street to vault.
func approaches() -> Array[Dictionary]:
	return GBWaysIn.approaches()


## One region per zone, all baked from a single parse of the colliders.
func _bake_navigation() -> void:
	var t0 := Time.get_ticks_usec()
	var source := NavigationMeshSourceGeometryData3D.new()
	NavigationServer3D.parse_source_geometry_data(_nav.navigation_mesh, source, _nav)
	nav_parse_ms = (Time.get_ticks_usec() - t0) / 1000.0
	var i := 0
	for zone in GrandBankRooms.nav_zones():
		var nm := zone_navmesh(_nav.navigation_mesh, _mirror_box(zone))
		var t := Time.get_ticks_usec()
		NavigationServer3D.bake_from_source_geometry_data(nm, source)
		nav_zone_ms.append((Time.get_ticks_usec() - t) / 1000.0)
		if nm.get_polygon_count() == 0:
			continue  # solid ground, or all of it in a wall
		var region := NavigationRegion3D.new()
		region.name = "NavZone%d" % i
		region.navigation_mesh = nm
		add_child(region, true)
		nav_regions.append(region)
		nav_polygons += nm.get_polygon_count()
		i += 1


## A zone's navmesh: `base`'s agent and parsing settings, baked only inside
## `box` (level space), its edges flush with the box. Pure.
static func zone_navmesh(base: NavigationMesh, box: AABB) -> NavigationMesh:
	var nm := NavigationMesh.new()
	nm.geometry_parsed_geometry_type = base.geometry_parsed_geometry_type
	nm.geometry_collision_mask = base.geometry_collision_mask
	nm.agent_radius = base.agent_radius
	nm.agent_height = base.agent_height
	nm.border_size = NAV_BORDER
	nm.edge_max_error = 1.0  # Godot's advice for border-size tiles: edges that line up
	# The bake trims border_size off the box's sides (x and z): grow it by that
	# much so the navmesh ends exactly on the zone's edge, where the neighbour's
	# starts. Never in y: that would reach the next storey's floor.
	nm.filter_baking_aabb = AABB(box.position - Vector3(NAV_BORDER, 0, NAV_BORDER), box.size + Vector3(NAV_BORDER * 2.0, 0, NAV_BORDER * 2.0))
	return nm


## For comparison (stage 0): how long the same colliders take as one region (ms).
## Bakes a throwaway navmesh; the level's regions are untouched.
func bake_whole_ms() -> float:
	var t0 := Time.get_ticks_usec()
	var source := NavigationMeshSourceGeometryData3D.new()
	NavigationServer3D.parse_source_geometry_data(_nav.navigation_mesh, source, _nav)
	var nm := NavigationMesh.new()
	nm.geometry_parsed_geometry_type = _nav.navigation_mesh.geometry_parsed_geometry_type
	nm.geometry_collision_mask = _nav.navigation_mesh.geometry_collision_mask
	nm.agent_radius = _nav.navigation_mesh.agent_radius
	nm.agent_height = _nav.navigation_mesh.agent_height
	NavigationServer3D.bake_from_source_geometry_data(nm, source)
	return (Time.get_ticks_usec() - t0) / 1000.0


## Batches never span storeys, so a cutaway or a hidden storey works.
func _batch_visuals() -> void:
	Arch.batch_static(self, Arch.BATCH_CELL, true)


func _mirror_box(box: AABB) -> AABB:
	if mirrored:
		box.position.x = -(box.position.x + box.size.x)
	return box
