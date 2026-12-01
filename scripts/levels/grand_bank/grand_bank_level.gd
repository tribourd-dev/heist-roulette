class_name GrandBankLevel
extends Level
## First National Bank: Head Office (level id "grand_bank"), the 15-minute bank
## with the vault deep within. Spec: docs/superpowers/specs/2026-12-01-grand-bank-design.md.
##
## STAGE 1, the shell and circulation (#351): every room and door gap (GBShell),
## every stair, ladder, chute, drop and vent between storeys (GBLinks), the
## lanes, scaffolding and fire escape (GBOutdoors), and the 12 ways in with
## placeholder gates and the shortcuts that open from inside (GBWaysIn).
## STAGE 2, the vault layers, the loot and the jobs (#352): the six layers with
## their answers, the bank clock, the keyring, the cash hoist and the
## dumbwaiter (GBLayers), all the loot (GBLoot), the six jobs and the routes
## that prove them (GBRoutes), and the pacing (pacing()). Two stand-in NPCs
## (the head teller, the checkpoint guard); the population is stage 3's.
## Reachable only with --level=grand_bank: it is not on the job board
## (Levels.IN_CONSTRUCTION).
##
## The navmesh is baked per zone (GrandBankRooms.nav_zones(): districts by
## storey, each stairwell a zone of its own), from one parse of the level's
## colliders, and the zones join by edge connections at doors and landings.
## Gates and doors (obstacles) aren't part of it, as on every map: a guard's
## path goes through a door, and the door decides.

const BRIEF: Array[String] = [
	"HEAD OFFICE — five storeys, the vault six layers down",
	"The time lock opens on the bank's clock: watch the wall clocks",
	"UNDER CONSTRUCTION — hardly anyone on duty yet",
]
## Spec section 4: the police take twice as long, the assault lasts twice as
## long, waves come every 30 s with at most 8 officers alive, and the score
## line is fixed by crew size (25 % of $156,000 would be a wall, not a line).
const PACING := {
	"police": {"easy": 240.0, "normal": 180.0, "hard": 140.0},
	"assault": {"easy": 150.0, "normal": 120.0, "hard": 90.0},
	"wave_interval": 30.0,
	"max_officers": 8,
	"score_line": {1: 15000, 2: 20000, 3: 25000},
	"job_bonus": 4000,
	"full_pay_time": 360.0,
}

## The six jobs (spec section 7; GBRoutes.jobs() builds Level.jobs() from it):
## {id, name, where, at (floor point, unmirrored), on (height over that floor), locked_by}.
const JOBS := [
	{"id": "box_404", "name": "Box 404", "where": "the safe-deposit hall, downstairs", "at": Vector3(26.4, -3.7, -7), "on": 0.0, "locked_by": ""},
	{"id": "founders_ledger", "name": "The Founder's ledger", "where": "the archives", "at": Vector3(-8, -3.7, -4), "on": 0.0, "locked_by": ""},
	{"id": "signet_stamp", "name": "The president's signet stamp", "where": "the president's desk, top floor", "at": Vector3(16.6, 7.4, -14.5), "on": 0.8, "locked_by": ""},
	{"id": "timelock_tape", "name": "The time-lock tape", "where": "the server room, first floor", "at": Vector3(5, 3.7, -46), "on": 0.0, "locked_by": ""},
	{"id": "misprint_sheet", "name": "The misprinted banknote sheet", "where": "the counting room, downstairs", "at": Vector3(26, -3.7, -26), "on": 0.0, "locked_by": ""},
	{"id": "bond_plate", "name": "The bond plate", "where": "the bullion cage, in the vault", "at": Vector3(0, -7.4, -9.4), "on": 0.0, "locked_by": "bullion_cage"},
]

## Stage 2's machines (GBLayers), for the rules, the tests and the dev runs.
var clock: BankClock
var keyring: GBKeyring
var man_trap: ManTrap
var vault_door: GBVaultDoor
var cage: BullionCage
var cart: Node3D
var hoist: LootLift
var dumbwaiter: LootLift
## Stage 3: district visibility, NPC sleep and network relevance.
var districts: GBDistricts
## Where tonight's day cash is ("cash" choice, GBLoot.DAY_CASH_WHERE), for stage 6's brief.
var day_cash_where := ""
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
	GBSilhouette.build(self)
	var before := get_child_count()
	GBLayers.build(self)
	GBLoot.build(self)
	# The layers' doors, panels and machines are drawn only within DRAW_RANGE
	# (and hidden with their district, GBDistricts, in _batch_visuals).
	for i in range(before, get_child_count()):
		var c := get_child(i)
		if not c in bags:
			GBLoot.cull(c, DRAW_RANGE)
	districts = GBDistricts.new()
	districts.name = "Districts"
	districts.mirrored = mirrored
	districts.heist = heist
	districts.render = Arch.batching_enabled()  # a headless host draws nothing
	add_child(districts, true)


## How far stage 2's obstacles and machines are drawn (m).
const DRAW_RANGE := 36.0

## The 12 ways in (GBWaysIn), street to vault, each with the vault's layers
## it passes on the way (`layers`: ApproachCheck opens them too).
func approaches() -> Array[Dictionary]:
	var out := GBWaysIn.approaches()
	for a in out:
		a["layers"] = layers_of(a.id)
	return out


## The layers' gates way in `id` passes between the street and the vault. Pure.
static func layers_of(id: String) -> Array[String]:
	var out: Array[String] = []
	match id:
		"bay":
			pass  # down the hoist shaft: inside the time lock already
		"roof", "subway":
			out.append("timelock_gate")  # round the day gate (Stair A's chain, the tunnel)
		"front":
			out.append_array(["teller_gate_e", "day_gate", "timelock_gate"])
		_:
			out.append_array(["day_gate", "timelock_gate"])
	out.append_array(["mantrap_out", "mantrap_in", "vault_door"])
	return out


func layer_routes() -> Array[Dictionary]:
	return GBRoutes.layer_routes()


func jobs() -> Array[Dictionary]:
	return GBRoutes.jobs(self)


func pacing() -> Dictionary:
	return PACING


## Stage 2: only the objectives this half-populated map can complete (no
## cameras, tapes, phones or crowds until stage 3; no office drawers, cases or
## trucks at all).
const OBJECTIVES: Array[String] = ["bag_runner", "ghost", "no_one_left", "quiet_entry", "tool_master", "packer", "big_score",
	"safecracker", "card_shark", "alarm_raiser", "heavy_lifter", "loudmouth", "butterfingers", "smoke_show", "hands_full",
	"getaway_driver", "trigger_happy"]


func objective_ids() -> Array[String]:
	var out: Array[String] = []
	for id in OBJECTIVES:
		if Objectives.POOL.has(id):
			out.append(id)
	return out


## Every peer, on Play again (heist.reset_state): the machines that aren't
## obstacles start over.
func reset_target() -> void:
	for n: Node in [clock, keyring, man_trap, hoist, dumbwaiter, keyholder]:
		if n != null and n.has_method("reset"):
			n.reset()


## Host (Takedowns): `npc` was frisked by `by`: whatever key he carries goes on
## the crew's keyring.
func frisked(npc: Node3D, by: int) -> void:
	var key := str(npc.get_meta("carries", ""))
	if key != "" and keyring != null:
		keyring.give(key, by)
		heist.heist_event.emit("key_frisked", {"by": by, "key": key, "from": str(npc.name)})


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


## Batch cells (m): one area's meshes are few enough to merge across the block;
## 16 m cells, with the areas, made three times the batches (docs/PERFORMANCE.md).
const VIS_CELL := 64.0


## Batches never span storeys or mix districts (GBDistricts' tags), so a
## district out of sight hides its batches.
func _batch_visuals() -> void:
	var m := mirrored
	Arch.batch_static(self, VIS_CELL, true, func(box: AABB) -> Array: return GBDistricts.batch_group(box, m))
	for c in get_children():
		if c is GeometryInstance3D and c.has_meta("vis") and not GBDistricts.outdoor(c.get_meta("vis")):
			(c as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF  # indoors: under the roof's shadow
	_track_visibility()


## District visibility (stage 3): everything drawn in the level is tracked; what
## moves goes by where it stands. Runs after batching on rendering peers (and
## headless, for the tests, without batching).
func _track_visibility() -> void:
	if districts == null:
		return
	var moving: Array = bags.duplicate()
	moving.append_array(guards)
	moving.append_array(civilians)
	moving.append_array(prop_items)
	moving.append_array(props)
	for n in [cart, keyholder]:
		if n != null:
			moving.append(n)
	for lift in [hoist, dumbwaiter]:
		if lift != null and lift.get_node_or_null("Car") != null:
			moving.append(lift.get_node("Car"))  # the car goes up and down
	for n in moving:
		if is_instance_valid(n) and n is Node3D:
			districts.track_moving(n)
	districts.track_static(self)


func _mirror_box(box: AABB) -> AABB:
	if mirrored:
		box.position.x = -(box.position.x + box.size.x)
	return box
