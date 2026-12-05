class_name GrandBankLevel
extends Level
## The Prosperous & Unassailable Bank: Head Office (level id "grand_bank"), the 15-minute bank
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
## STAGE 6 (#356): seeded variation (GBVariants), the eight bank nights
## (nights/), the tuning, --dev-grand-run, and the swap: the headline job on the
## launch board (Levels.LAUNCH), the small bank beside it as the Branch Office.
##
## The navmesh is baked per zone (GrandBankRooms.nav_zones(): districts by
## storey, each stairwell a zone of its own), from one parse of the level's
## colliders, and the zones join by edge connections at doors and landings.
## Gates and doors (obstacles) aren't part of it, as on every map: a guard's
## path goes through a door, and the door decides.

const BRIEF: Array[String] = [
	"HEAD OFFICE — five storeys, the vault six layers down",
]
## The brief's line on tonight's vault door (GBLayers.LOCKS) and time lock (BankClock.SCHEDULES).
const LOCK_TEXT := {
	"dial": "THE VAULT DOOR: a combination dial — crack it by ear, or walk the manager down",
	"thermal": "THE VAULT DOOR: a thermal lock — the drill, and mind the heat",
	"keys": "THE VAULT DOOR: two keys turned together — the president's and the cabinet's",
}
## The brief's line on the renovation (GBVariants' `reno`).
const RENO_TEXT := {
	"north_west": "RENOVATION: the first floor's north-west wing — a hole through to the canteen",
	"vice_presidents": "RENOVATION: the vice-presidents' offices — a tarp over the control room's skylight",
	"deposit_hall": "RENOVATION: half the deposit hall — plasterboard through to the counting room",
}
const TIMELOCK_TEXT: Array[String] = [
	"THE TIME LOCK: open 45 s every 4 minutes — watch the wall clocks",
	"THE TIME LOCK: open 30 s every 3 minutes — watch the wall clocks",
	"THE TIME LOCK: open once, for 90 s, at minute 6 — watch the wall clocks",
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
	# Stage 6: a 15-minute job pays up to twice the small maps' cap (docs/DECISIONS.md).
	"max_payout": 50000,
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
## Stage 6's variation (GBVariants.pick): the renovation, the open shortcuts...
var variants := {}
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
	return I18n.pack("The Prosperous & Unassailable Bank: Head Office")  # translated where shown


func brief() -> Array[String]:
	var out: Array[String] = BRIEF.duplicate()
	# Built, from the door, clock and variants; on the ride's van-only level
	# (#555), the same choices from the seed.
	var lock: String = vault_door.lock if vault_door != null else GBLayers.LOCKS[choice("vault_lock", GBLayers.LOCKS.size())]
	if LOCK_TEXT.has(lock):
		out.append(I18n.pack(LOCK_TEXT[lock]))
	var schedule: int = clock.schedule if clock != null else choice("timelock", BankClock.SCHEDULES.size())
	if schedule < TIMELOCK_TEXT.size():
		out.append(I18n.pack(TIMELOCK_TEXT[schedule]))
	var v: Dictionary = variants if not variants.is_empty() else GBVariants.pick(self)
	out.append(GBVariants.brief_line(v))
	return out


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
	GBLandmarks.build(self)
	var before := get_child_count()
	GBLayers.build(self)
	GBLoot.build(self)
	# The layers' doors, panels and machines are drawn only within DRAW_RANGE
	# (and hidden with their district, GBDistricts, in _batch_visuals).
	for i in range(before, get_child_count()):
		var c := get_child(i)
		if not c in bags:
			GBLoot.cull(c, DRAW_RANGE)
	population = GBPopulation.build(self)
	errands = GBErrands.build(self)  # vault routes (#463): levers send guards and staff away
	_build_clink()
	GBExtras.build(self)
	set_pieces = GBSetPieces.build(self)  # stage 4: the set pieces and the smaller gags
	room_roles = GBRoomRoles.build(self)  # vault routes: every major room's contribution (roles/)
	route_tracker = GBRouteTracker.build(self)  # vault routes (#467): the chosen route is the main objective
	GBVariants.build(self)  # stage 6: the renovation, the open shortcuts, the spur, the dial, cameras down
	# Tonight's bank night (stage 6: bank_nights.gd, scripts/levels/grand_bank/nights/).
	var nights = heist.get_nights() if heist != null and heist.has_method("get_nights") else null
	if nights != null:
		nights.build_into(self)
	GBDressing.build(self)  # stage 5: colour bands, furniture, signs and knock-over props
	GBPolish.build(self)  # the polish pass: fittings, lights, wall dressing, corners, the hall, the street
	districts = GBDistricts.new()
	districts.name = "Districts"
	districts.mirrored = mirrored
	districts.heist = heist
	districts.render = Arch.batching_enabled()  # a headless host draws nothing
	add_child(districts, true)
	# NPC sleep and network relevance (GBDistricts): guards and civilians.
	var i := 0
	for n in guards + civilians:
		districts.sleepers.append(n)
		districts.filter_syncs(n)
		n.think_hz = THINK_HZ  # calm NPCs think 10 times a second, staggered
		n._think_acc = float(i % 6) / 60.0
		i += 1
		if not Arch.batching_enabled() and n.get("npc_body") is Node3D:
			n.npc_body.process_mode = Node.PROCESS_MODE_DISABLED  # a headless host animates nobody
			n.drawn = false


## Stage 3's people (GBPopulation).
var population: GBPopulation
## Vault routes (#463): where levers send guards and staff (GBErrands).
var errands: GBErrands
## Vault routes (#461, #464): the room roles' node (the layers the crew is past).
var room_roles: GBRoomRoles
## Vault routes (#467): the chosen route's progress (GBRouteTracker).
var route_tracker: GBRouteTracker
## Stage 4's set pieces (GBSetPieces).
var set_pieces: GBSetPieces
## Stage 3: the Clink (GBClink) and Pigeon Court's pigeons (GBPigeons).
var clink: GBClink
var pigeons: GBPigeons


## The Clink's door off the east corridor (first floor): lockpicks, or forced
## (loud); anyone inside pushes it open. Its window onto Staff Court's balcony is
## GBWaysIn's (bolt cutters). Where the caught are taken: GBClink.
const CLINK_DOOR := Vector3(16, 3.7, -28)


func _build_clink() -> void:
	var d := GBLayers._gb_door(self, "clink_door", "ClinkDoor", CLINK_DOOR, "z", 1.8, Vector3(1, 0, 0))
	d.card_outside = false
	d.lock_name = "the Clink"
	clink = GBClink.new()
	clink.name = "Clink"
	clink.heist = heist
	clink.lvl = self
	add_child(clink, true)
	var sign := Label3D.new()
	sign.name = "ClinkSign"
	sign.text = I18n.t("THE CLINK")
	sign.font_size = 56
	sign.outline_size = 10
	sign.modulate = Color(0.9, 0.3, 0.25)
	sign.double_sided = false
	sign.position = _m(Vector3(15.9, 3.7 + 2.75, -28))
	sign.rotation.y = deg_to_rad(90.0 if mirrored else -90.0)  # faces the corridor
	add_child(sign, true)


## Lines for the HUD banner (heist.banner_extras): the Clink's, and the levers running.
func banner_lines(peer: int) -> PackedStringArray:
	var out: PackedStringArray = clink.banner_lines(peer) if clink != null else PackedStringArray()
	out.append_array(GBLeverRoom.banners(self))  # vault routes (#485): a running lever's public line
	var watch := get_node_or_null("ManualWatch")
	if watch != null:
		out.append_array(watch.banner_lines())  # a guard found Heisting for Dummies (#470)
	# Room scripts with lines of their own (vault routes, #484: the pavilion's lookout).
	for n in get_tree().get_nodes_in_group("gb_banner_lines") if is_inside_tree() else []:
		if is_ancestor_of(n):
			out.append_array(n.banner_lines(peer))
	return out


## Hard's extra guards are in GBPopulation's roster.
func extra_guard_route() -> Array[Vector3]:
	return []


## Where officers come in (spec section 4): the cafe's street door, the
## reception's, the staff entrance, the dock, the mail door; on Hard the
## helipad too. Just inside each.
const POLICE_ENTRIES: Array[Vector3] = [Vector3(-19.5, 0, -3.5), Vector3(20, 0, -2.5), Vector3(25.5, 0, -18),
	Vector3(17, 0, -45.5), Vector3(-25.5, 0, -30)]
const HELIPAD_ENTRY := Vector3(14, 11.1, -38)


## The florist van (the sting, #515): double-parked along the road's middle
## lane beside the getaway van, clear of the parked cars, the lamps and the
## crossing's kerbs (gb_street.gd); mirrored with the street.
func sting_spot() -> Transform3D:
	var yaw := -PI / 2.0 if mirrored else PI / 2.0  # its length along the road, away from the van
	return Transform3D(Basis(Vector3.UP, yaw), _m(Vector3(6.0, 0, 12.9)))


func police_entries() -> Array[Vector3]:
	var out: Array[Vector3] = []
	for p in POLICE_ENTRIES:
		out.append(_m(p))
	if Difficulty.of(heist) == "hard":
		out.append(_m(HELIPAD_ENTRY))
	return out


## Rooms the public may be in while the bank is open: the halls, the cafe, the
## ATM lobby, the loans hall, safe-deposit reception and its hall downstairs,
## the mezzanine, the pavilion room and the private banking lounge. Everything
## else is staff only; at night (BankClock's NIGHT) every room is.
const PUBLIC_ROOMS := ["HAL", "CAF", "ATM", "LOA", "SDR", "SDH", "MEZ", "PAV", "PVT"]


## Casing: is `point` somewhere the public doesn't go? By the room plan (and the clock).
func is_restricted(point: Vector3) -> bool:
	var k := Storey.of(point.y)
	var code := GrandBankRooms.room_at(k, -point.x if mirrored else point.x, point.z)
	if code == "OUT" or code == "":
		return false
	if clock != null and clock.phase() == BankClock.Phase.NIGHT:
		return true
	return not code in PUBLIC_ROOMS


## How fast guards notice (heist.guard_focus): faster for a minute after a
## false alarm was called off at the desk.
func guard_focus() -> float:
	var desk = obstacles.get("false_alarm_desk")
	var f: float = desk.focus() if desk != null else 1.0
	return f * (set_pieces.focus() if set_pieces != null else 1.0)  # the master clock's minute (stage 4)


## Stage 4's hooks (GBSetPieces): a noise the polisher's drone covers (heist.make_noise),
## the wet floor (SlipTrip), how far guards recognise someone (guard.can_spot).
func masks_noise(point: Vector3, radius: float) -> bool:
	if set_pieces != null and set_pieces.masks_noise(point, radius):
		return true
	var n = night()
	return n != null and n.has_method("masks_noise") and n.masks_noise(point, radius)


## Tonight's bank night built into this level (a GBNight), or null.
func night() -> BankNight:
	var nights = heist.get_nights() if heist != null and heist.has_method("get_nights") else null
	return nights.night if nights != null and nights.night != null and nights.night.level == self else null


func extra_hazards() -> Array[Dictionary]:
	return set_pieces.hazards() if set_pieces != null else ([] as Array[Dictionary])


func spot_reach(p: Node3D) -> float:
	return set_pieces.spot_reach(p) if set_pieces != null else 1.0


## Is anyone watching the cameras? (The operator: GBPopulation; not while he
## dozes on the decaf, vault routes #486.)
func cameras_watched() -> bool:
	var decaf := get_node_or_null("CafDecaf") as GBLever
	return (population == null or population.cameras_watched()) and not (decaf != null and decaf.active())


## How far stage 2's obstacles and machines are drawn (m).
const DRAW_RANGE := 60.0  # the polish pass: was 36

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
	return GBVariants.routes_open(GBRoutes.layer_routes(), variants)


var _vault_routes: Array[Dictionary] = []
var _vault_routes_seed := -1


## The van route board's three routes (GBVaultRoutes), once per layout.
func vault_routes() -> Array[Dictionary]:
	if _vault_routes.is_empty() or _vault_routes_seed != built_seed:
		_vault_routes = GBVaultRoutes.routes(self)
		_vault_routes_seed = built_seed
	return _vault_routes


# --- The route framework's level interface (Level, #606) ---------------------------

func room_table() -> Script:
	return GrandBankRooms


## The map item's title (#575).
const MAP_TITLE_TEXT := "THE GRAND BANK"


func map_title() -> String:
	return tr(MAP_TITLE_TEXT)


func floor_name(k: int) -> String:
	return tr(GBLandmarks.LEVELS[k + 2]) if k + 2 >= 0 and k + 2 < GBLandmarks.LEVELS.size() else ""


func map_style(kind: String) -> String:
	match kind:
		GrandBankRooms.OPEN, GrandBankRooms.BALCONY:
			return "open"
		GrandBankRooms.VOID, GrandBankRooms.SHAFT:
			return "void"
		GrandBankRooms.WELL:
			return "well"
	return "room"


func vault_layers() -> Dictionary:
	return GBRoomRoles.LAYER_NAMES


func layer_answers(layer: int) -> Array[String]:
	return GBRoomRoles.answers_for(layer)


func answer_name(id: String) -> String:
	if GBKeyring.NAMES.has(id):
		return GBKeyring.name_of(id)
	if GBKeyring.NOTES.has(id):
		return GBKeyring.note_name(id)
	if GBRoomRoles.LEVER_NAMES.has(id):
		return I18n.t(GBRoomRoles.LEVER_NAMES[id].name)
	if id == BullionCart.JACK_ID:
		return I18n.t(GBPlsJack.NAME_TEXT)
	return ""


func has_route_state() -> bool:
	return keyring != null


func held_answers() -> Dictionary:
	return {"keys": Array(keyring.keys) if keyring != null else [], "notes": Array(keyring.notes) if keyring != null else []}


func layers_passed() -> Array[int]:
	var out: Array[int] = []
	if room_roles != null:
		out.assign(Array(room_roles.passed))
	return out


func role_spot(code: String) -> Vector3:
	return GBRoomRoles.spot(self, code) if GBRoomRoles.ROWS.has(code) else Vector3.INF


func send_errand(who: Node3D, to: Vector3, wait: float, why: String) -> bool:
	return errands != null and errands.send_one(who, to, wait, why)


func jobs() -> Array[Dictionary]:
	return GBRoutes.jobs(self)


func pacing() -> Dictionary:
	return PACING


## The objectives this map can complete. Stage 3 adds the ones that need people,
## cameras, tapes, the pay phone, teller drawers and the Clink; still none for
## office drawers, cases or trucks.
const OBJECTIVES: Array[String] = ["bag_runner", "ghost", "no_one_left", "quiet_entry", "tool_master", "packer", "big_score",
	"safecracker", "card_shark", "alarm_raiser", "heavy_lifter", "loudmouth", "butterfingers", "smoke_show", "hands_full",
	"getaway_driver", "trigger_happy", "panel_pro", "hostage_taker", "negotiator", "silent_pro", "line_cutter",
	"crowd_control", "zapper", "pickpocket", "tape_thief", "drawer_thief", "jailbreak", "freed_hostage", "brawler", "call_home"]


func objective_ids() -> Array[String]:
	var out: Array[String] = []
	for id in OBJECTIVES:
		if Objectives.POOL.has(id):
			out.append(id)
	return out


## Every peer, on Play again (heist.reset_state): the machines that aren't
## obstacles start over.
func reset_target() -> void:
	var manager: Node = population.manager if population != null else null
	for n: Node in [clock, keyring, man_trap, hoist, dumbwaiter, keyholder, manager, clink, pigeons, set_pieces, errands, room_roles, route_tracker]:
		if n != null and n.has_method("reset"):
			n.reset()


## Host (Takedowns): `npc` was frisked by `by`: whatever key he carries goes on
## the crew's keyring (and the president's pocket empties: GBPopulation).
func frisked(npc: Node3D, by: int) -> void:
	var key := str(npc.get_meta("carries", ""))
	if key != "" and keyring != null:
		keyring.give(key, by)
		heist.heist_event.emit("key_frisked", {"by": by, "key": key, "from": str(npc.name)})
	if "key_taken" in npc:
		npc.key_taken = true  # synced: no more "Frisk him" on anyone's screen
	if population != null:
		population.frisked(npc, by)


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
	GBColliderFold.fold(_nav)  # the shell's shapes without a node each: same physics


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
## How often calm guards and civilians think (Guard.think_hz): the host's budget
## for thirty NPCs (docs/PERFORMANCE.md).
const THINK_HZ := 10.0


## Batches never span storeys or mix districts (GBDistricts' tags), so a
## district out of sight hides its batches.
func _batch_visuals() -> void:
	var m := mirrored
	Arch.batch_static(self, VIS_CELL, true, func(box: AABB) -> Array: return GBDistricts.batch_group(box, m))
	apply_surface_finishes()  # the owner's texture pack (GBSurfaces): re-skins the batches in place
	for c in get_children():
		if c is GeometryInstance3D and c.has_meta("vis") and not GBDistricts.outdoor(c.get_meta("vis")):
			(c as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF  # indoors: under the roof's shadow
	GBShadows.build(self)  # the sun's casters, merged into a few shadow-only meshes
	GBBatchMerge.merge(self, VIS_CELL)  # a node per area, not per material (K40)
	_track_visibility()
	Arch.drop_arrays(self)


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
	if set_pieces != null:
		moving.append_array(set_pieces.moving())
	for n in [cart, keyholder, population.manager if population != null else null]:
		if n != null:
			moving.append(n)
	for lift in [hoist, dumbwaiter]:
		if lift != null and lift.get_node_or_null("Car") != null:
			moving.append(lift.get_node("Car"))  # the car goes up and down
	for n in moving:
		if is_instance_valid(n) and n is Node3D:
			var body = n.get("npc_body")
			if body is Node3D:
				districts.track_npc(n, body)  # a cartoon body: hidden whole (see track_npc)
			else:
				districts.track_moving(n)
	districts.track_static(self)


func _mirror_box(box: AABB) -> AABB:
	if mirrored:
		box.position.x = -(box.position.x + box.size.x)
	return box


## The owner's texture pack on the batched shell (GBSurfaces; visual only).
func apply_surface_finishes() -> void:
	GBSurfaces.apply(self)
