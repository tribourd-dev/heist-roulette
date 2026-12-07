class_name HighStreetLevel
extends Level
## The Prosperous & Unassailable Bank: High Street (level id "high_street"), the
## mid-size bank between the Branch Office and the Head Office: the Branch
## Office's bones grown up, five storeys from the vault level to the roof, a
## four-layer vault and three routes in. Spec:
## docs/superpowers/specs/2026-12-04-high-street-branch-design.md; epic #586.
##
## On the launch board between the two banks since #624 (Levels.LAUNCH).
## Stage 1.1 (#594): the room table (HSRooms) and a floor for every room on
## every storey. Stage 1.2 (#595): the shell (HSShell). Stage 1.3 (#596): the links (HSLinks). Stage 1.4 (#597): outdoors and the ways in (HSOutdoors, HSWaysIn). Stage 1.5 (#598): the navmesh per zone (HSNav). Stage 2 (#600-#605): the vault's layers and the loot (HSLayers). The shell's walls (#595), the stairs and links (#596), the ways
## in (#597) and the navmesh zones (#598) build on it.

const BRIEF: Array[String] = [
	"HIGH STREET — the branch with the vault two floors down",
]
const FLOOR_COLOR := {
	HSRooms.PUBLIC: Color(0.42, 0.47, 0.42),  # the Branch Office's green, greybox
	HSRooms.STAFF: Color(0.45, 0.43, 0.40),
	HSRooms.VAULT: Color(0.48, 0.40, 0.33),
}


## The level's pacing (#622): between the Branch Office's (the defaults: police
## 140/110/70 s since #874, assault 75/60/45 s, a wave every 20 s, the score line a quarter
## of the loot, a $1,500 job bonus, full pay from 120 s, a $25,000 cap) and the
## Grand Bank's (GrandBankLevel.PACING) on every key; the score line fixed per
## crew size, between the bank's $12,000 and the Grand Bank's $15-25,000, on a
## take of about $69,000 (HSLoot).
const PACING := {
	"police": {"easy": 180.0, "normal": 135.0, "hard": 105.0},
	"assault": {"easy": 110.0, "normal": 90.0, "hard": 70.0},
	"wave_interval": 25.0,
	"max_officers": 6,
	"score_line": {1: 13000, 2: 16000, 3: 19000},
	"job_bonus": 2500,
	"full_pay_time": 240.0,
	"max_payout": 37500,
}


## Where officers come in during the assault (#605): the café's front, the alley,
## the back lane and the yard (behind its gate), each at least 12 m from the
## van's green zone; mirrored.
const POLICE_ENTRIES: Array[Vector3] = [Vector3(-27, 0, 2.5), Vector3(25, 0, -6), Vector3(-20, 0, -36), Vector3(28, 0, -28)]


## The crew's keys and notes (HSLayers: the staff badge, ...).
var keyring: GBKeyring
## The bank-day clock (HSLayers, layer 3): the time lock's windows.
var clock: BankClock
## The dumbwaiter (HSLoot): bags from the vault up to the archive.
var dumbwaiter: LootLift
## The plant room's breaker (HSRouteProps): the cameras dark a minute.
var breaker: HSBreaker
## The mezzanine's fire alarm and the news van it calls (HSRouteProps, #613).
var fire_alarm: HSFireAlarm
var news_van: HSNewsVan

## The navmesh's regions (HSNav.bake), one per zone with floor in it.
var nav_regions: Array[NavigationRegion3D] = []
## The guards (#614), then the staff, customers and cameras (#615, #616).
var population: HSPopulation
## The room dressing's stats (HSDressing.build, #619): per room the targets and
## what was placed, and the placements themselves ("placed").
var dressing: Dictionary = {}
## The deposit hall's stats (HSDepositHall.build, #836): "placed" (the plan), "solids", "art", "signs".
var deposit_hall: Dictionary = {}
## The wall dressing's stats (HSWalls.build, #684): "placed" (the plan), "pieces", "meshes", "triangles".
var walls: Dictionary = {}
## The signs placed (HSSignage.build, #690): "signs", "labels", "lights".
var signage: Dictionary = {}
## The railings and plain flights dressed (#727, #751): HSRailings.build's counts.
var railings: Dictionary = {}
## The ceiling pieces (HSOverheads.build, #619): "placed" (the rows), "rooms" and "kinds" counts.
var overheads: Dictionary = {}
## The café's back (HSCafeBack.build, #823): "hatch", "boards", "crates".
var cafe_back: Dictionary = {}
## The mine under the vault (HSMineBreach, #830): the vault's floor to drill up through, and the old
## coal shaft's hoist up to the bin yard.
var vault_floor: HSVaultFloor
var coal_hoist: LootLift
## The cellar's and the coal workings' art (HSCellarArt.build): its counts.
var cellar_art: Dictionary = {}


func level_id() -> String:
	return "high_street"


## The High Street look (#679/#680), read by Lighting; made once per level.
var _art_profile: ArtProfile


func art_profile() -> ArtProfile:
	if _art_profile == null:
		_art_profile = ArtProfile.high_street()
	return _art_profile


func display_name() -> String:
	return I18n.pack("The Prosperous & Unassailable Bank: High Street")  # translated where shown


func brief() -> Array[String]:
	return BRIEF


## The street's ground reaches under the café, the yard and the back lane.
func ground() -> AABB:
	return AABB(Vector3(-40, -0.5, -44), Vector3(80, 0.5, 64))


func build_target() -> void:
	HSCellarArt.register()  # #823's art: the cellar kit's materials, before anything draws its kinds
	_build_floors()
	HSShell.build(self)  # 1.2 (#595): every wall, railing and parapet from the table
	HSLinks.build(self)  # 1.3 (#596): the stairs, the hatch, the shafts, the fire escape
	HSOutdoors.build(self)  # 1.4 (#597): the neighbours' walls, the yard's fence and gate, the alley
	HSStreet.build(self)  # 5.4 (#620): the fascia, the café's awning, the loading canopy, the street lamps
	HSLayers.build(self)  # 2.1-2.4 (#600-#603): the vault's four layers
	HSLoot.build(self)  # 2.5 (#604): the vault's cash, the cage, the deposit boxes, the dumbwaiter
	HSDoors.build(self)  # #847: the thresholds at the back and upstairs (the dock, the alley, the offices, the lounge, security, the deposit staff door)
	HSVaultArt.build(self)  # #749, #750, #767 to #769, #771, #773, #720, #721, #746: the doors, gates, hooks, console and boxes in their art
	HSHall.build(self)  # 5.2 (#618): the atrium's lantern, the grand stair, the tellers' counter, the glass door
	HSFloorInlay.build(self)  # #815: the compass roundel set in the hall floor, before the front door
	railings = HSRailings.build(self)  # #727, #751: balustrades for the railings' slabs, treads and stringers for the ramps
	HSHallArt.build(self)  # #856: the hall's columns, the stair's base and the balcony's fascia in the hall's green and gold
	HSYardArt.build(self)  # #798, #806, #809: the yard's fence, the fire escape and the flagpole in their art
	walls = HSWalls.build(self)  # #684: every wall face in its room's painted sheet, pilasters, lamps, door casings
	signage = HSSignage.build(self)  # #690: the name board, the blade sign, the Open signs
	HSAtmosphere.build(self)  # 5.5 (#694): the haze, the light shafts through the lantern, the vignette
	# Tonight's bank night (#623: a delivery, a power cut, a party), before the navmesh bakes.
	var nights = heist.get_nights() if heist != null and heist.has_method("get_nights") else null
	if nights != null:
		nights.build_into(self)
	HSRouteProps.build(self)  # 3.4-3.6 (#611-#613): the routes' own things (the staff rota, ...)
	cafe_back = HSCafeBack.build(self)  # #823: the kitchen, the freezer's hatch under its boxes, the wine cellar's boards
	HSCafeBackArt.build(self, cafe_back)  # the kitchen, the freezer and the bin yard in their art (hs_cafe_back.glb)
	HSMine.build(self)  # #823: the forgotten coal workings and the old tunnel, dressed
	var breach := HSMineBreach.build(self)  # #830: down under the vault, the floor to drill, the coal hoist
	vault_floor = breach.floor
	coal_hoist = breach.hoist
	_build_routes()  # 3.3 (#608): the keyring, the layers passed and the route tracker
	deposit_hall = HSDepositHall.build(self)  # #836: the deposit hall zoned, the strongroom's boxes
	cellar_art = HSCellarArt.build(self, cafe_back)  # #823's art: the old cellar and the coal workings drawn from their kit
	dressing = HSDressing.build(self)  # 5.3 (#619): the rooms' furniture to the Grand Bank's counts, a sign on every stair
	population = HSPopulation.build(self)  # 4.1 (#614): the guards and their rounds
	HSSecurityArt.build(self)  # #856: the cameras' housings and brackets, the blind window on the security room's wall


## The navmesh per zone (#598): the storeys and the stairs, joined at doors and
## landings (HSNav).
func _bake_navigation() -> void:
	nav_regions = HSNav.bake(self)


## Host (Takedowns): `npc` was frisked by `by`: the key he carries (the
## checkpoint guard's day-gate key, #601) goes on the crew's keyring.
func frisked(npc: Node3D, by: int) -> void:
	var key := str(npc.get_meta("carries", ""))
	if key != "" and keyring != null:
		keyring.give(key, by)
		heist.heist_event.emit("key_frisked", {"by": by, "key": key, "from": str(npc.name)})
	if "key_taken" in npc:
		npc.key_taken = true  # synced: no more "Frisk him" on anyone's screen


## Rendering peers: merge the static meshes, finish them in the Branch Office's
## green and brass (HSSurfaces, #617: it reads the batches' arrays, so before
## they're dropped), then drop the arrays.
func _batch_visuals() -> void:
	Arch.batch_static(self)
	apply_surface_finishes()
	Arch.drop_arrays(self)


## The surface finishes on the batches (HSSurfaces). Visual only.
func apply_surface_finishes() -> void:
	HSSurfaces.apply(self)


## After the base's ceiling fittings (Level._add_ceiling): the real lights, the
## street's lamps and the yard's floodlight (HSLighting, #620).
func _add_ceiling() -> void:
	super._add_ceiling()
	HSLighting.build(self)
	overheads = HSOverheads.build(self)  # 5.3 (#619): the ceiling pieces, clear of every head-height route


func pacing() -> Dictionary:
	return PACING


func police_entries() -> Array[Vector3]:
	var out: Array[Vector3] = []
	for p in POLICE_ENTRIES:
		out.append(_m(p))
	return out


## The seven ways in (#597), street to vault (HSWaysIn).
func approaches() -> Array[Dictionary]:
	return HSWaysIn.approaches()


## The flights down from the ground floor (the staff, vault, deposit and cellar
## stairs) open the street's ground.
func ground_holes() -> Array[Rect2]:
	return HSLinks.holes_on(0)


## A floor for every room on every storey (the ground floor stands on the
## street's ground; the others get a slab), voids and outdoor rooms left open.
func _build_floors() -> void:
	for r: Dictionary in HSRooms.rooms():
		var kind: String = r.kind
		if kind == HSRooms.VOID:
			continue
		var k := int(r.k)
		var y := Storey.y(k)
		var color: Color = HSSurfaces.floor_color(r.code, FLOOR_COLOR.get(r.access, C_FLOOR))
		var holes: Array[Rect2] = HSLinks.holes_on(k)
		if k == HSRooms.HIGHEST:
			holes.append_array(HSHall.roof_holes())  # the atrium's lantern (#618) stands in it
		var cut: Array[AABB] = []
		for h in holes:
			cut.append(AABB(Vector3(h.position.x, y, h.position.y), Vector3(h.size.x, 0.0, h.size.y)))
		var i := 0
		for rect: Rect2 in r.rects:
			if (k != 0 and kind != HSRooms.OUTDOOR) or k == 2:
				var mine: Array[AABB] = []
				for h in cut:
					if rect.intersects(Rect2(h.position.x, h.position.z, h.size.x, h.size.z)):
						mine.append(h)
				_slab("%sFloor%d" % [r.code, i], AABB(Vector3(rect.position.x, y, rect.position.y), Vector3(rect.size.x, 0.0, rect.size.y)), mine)
			if kind != HSRooms.OUTDOOR:
				for part in cut_rects(rect, holes):
					var c := part.get_center()
					_floor(Vector3(c.x, y + 0.01, c.y), Vector3(part.size.x, 0.02, part.size.y), color, "tile" if r.access == HSRooms.PUBLIC else "concrete")
			i += 1


# --- The routes (stage 3: #606 the framework, #607 the tables, #608 here) ------------------

## Which vault layers the crew has got past.
var layer_watch: HSLayerWatch
## The chosen route's progress: the crew's main objective.
var route_tracker: GBRouteTracker

var _vault_routes: Array[Dictionary] = []
var _vault_routes_seed := -1


## After HSLayers (which puts the crew's keyring on the level).
func _build_routes() -> void:
	if keyring == null:
		keyring = GBKeyring.new()
		keyring.name = "Keyring"
		keyring.heist = heist
		add_child(keyring, true)
	layer_watch = HSLayerWatch.build(self)
	route_tracker = GBRouteTracker.build(self)


## Every peer, on Play again (heist.reset_state).
func reset_target() -> void:
	# The clock, the dumbwaiter and the branch manager too (the head teller is
	# the level's keyholder, heist.gd's): Play again is a fresh bank (#613 review).
	var manager := get_node_or_null("BranchManager")
	for n: Node in [keyring, layer_watch, route_tracker, breaker, fire_alarm, news_van, clock, dumbwaiter, coal_hoist, manager]:
		if n != null and n.has_method("reset"):
			n.reset()


## The van route board's three routes (HSVaultRoutes), once per layout.
func vault_routes() -> Array[Dictionary]:
	if _vault_routes.is_empty() or _vault_routes_seed != built_seed:
		_vault_routes = HSVaultRoutes.routes_for_seed(built_seed)
		_vault_routes_seed = built_seed
	return _vault_routes


func vault_layers() -> Dictionary:
	return HSRoomRoles.LAYER_NAMES


func layer_answers(layer: int) -> Array[String]:
	return HSRoomRoles.answers_for(layer)


func answer_name(id: String) -> String:
	return HSRoomRoles.name_of(id)


func has_route_state() -> bool:
	return keyring != null


func held_answers() -> Dictionary:
	return {"keys": Array(keyring.keys) if keyring != null else [], "notes": Array(keyring.notes) if keyring != null else []}


func layers_passed() -> Array[int]:
	var out: Array[int] = []
	if layer_watch != null:
		out.assign(Array(layer_watch.passed))
	return out


func room_code_at(at: Vector3) -> String:
	return HSRooms.room_at(Storey.of(at.y), -at.x if mirrored else at.x, at.z)


# --- The map item and the manual (#609) ----------------------------------------------------

## The map's title and its storeys' names, -3 (B3, the old mine, #830) to 2 (the roof).
const MAP_TITLE_TEXT := "HIGH STREET"
const FLOOR_NAMES: Array[String] = ["B3  THE OLD MINE", "B2  THE VAULT", "B1  CASH SERVICES", "G  THE HALL", "01  OFFICES", "R  ROOF"]


func room_table() -> Script:
	return HSRooms


func map_title() -> String:
	return tr(MAP_TITLE_TEXT)


func floor_name(k: int) -> String:
	var i := k - HSRooms.LOWEST
	return tr(FLOOR_NAMES[i]) if i >= 0 and i < FLOOR_NAMES.size() else ""


func map_style(kind: String) -> String:
	match kind:
		HSRooms.OPEN, HSRooms.OUTDOOR:
			return "open"
		HSRooms.VOID, HSRooms.SEALED:  # the café's shut upper storey: hatched, no way in (#823)
			return "void"
	return "room"


## The lost-property tray: the security room, where the tapes are.
func role_spot(code: String) -> Vector3:
	var c := HSRoomRoles.centre(code)
	return c if c == Vector3.INF else _m(c)


## Every peer (guard.can_spot): how far guards recognise `p`, as a factor of
## their view. The timed crew run's bots (--dev-grand-run, "dev_unseen") keep
## out of sight by their own rules and count their close calls (#621), as on
## the Grand Bank (gb_set_pieces.gd).
func spot_reach(p: Node3D) -> float:
	return 0.0 if p.has_meta("dev_unseen") else 1.0


## Is anyone watching the cameras? (The operator in the security room: HSPopulation, #616.)
func cameras_watched() -> bool:
	return population == null or population.cameras_watched()
