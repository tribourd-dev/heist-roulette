class_name HSDoors
extends RefCounted
## The High Street Branch's thresholds at the back and upstairs (#847): every
## staff zone gets a locked door where the public, the street or the yard meets
## it, from the obstacles and tools the map already has (GBDoor: lockpicks, the
## staff badge off its hook in the lockers, force). Layer 1's doors on the
## ground floor's staff side are HSLayers'; these are the rest:
##
## | Door | Between (outside, inside) | Its answers from outside |
## |---|---|---|
## | the dock door | the yard, the staff stair's landing | force only (loud): the one loud way in |
## | the alley gate | the alley, the yard | lockpicks; force (loud) |
## | the office door | the mezzanine, the office corridor | the staff badge; lockpicks |
## | the lounge door | the mezzanine, the executive lounge | the staff badge; lockpicks |
## | the security room's door | the office corridor, the security room | the staff badge; lockpicks |
## | the deposit hall's staff door | the deposit hall, the service corridor | the staff badge; lockpicks; a booked viewing (the clerk) |
##
## Each pushes open from inside (PushBarDoor), so nobody is shut in and the
## Customer and the Fire Drill leave through them; once opened a door stays
## open. Guards and staff on their rounds swing them open as they reach them
## and they swing shut behind (GBDoor.open_for_staff, HSPopulation; the Grand
## Bank's staff doors). Placed unmirrored from the room table's doors (the
## alley gate from HSOutdoors' gap) and mirrored by the level.
##
## The Customer runs her errands unmasked (Obstacle.casual): at these doors a
## customer may push the bar and use the badge, nothing else (StaffDoor).

const C_DOOR := Color(0.45, 0.36, 0.26)
const C_STEEL := Color(0.35, 0.38, 0.42)
const C_FENCE := Color(0.36, 0.38, 0.4)
## [id, node name, storey, outside room, inside room, answers ("force", "picks", "badge"), art kind ("" a box)].
## The alley gate has no room table door (the alley and the yard are outdoors): its gap is HSOutdoors.ALLEY_GAP.
const DOORS := [
	["hs_dock_door", "DockDoor", 0, "YRD", "STE", ["force"], "staff_door"],
	["hs_alley_gate", "AlleyGate", 0, "ALY", "YRD", ["picks", "force"], "day_gate"],
	["hs_office_door", "OfficeDoor", 1, "MEZ", "COR1", ["badge", "picks"], "staff_door"],
	["hs_lounge_door", "LoungeDoor", 1, "MEZ", "LNG", ["badge", "picks"], "staff_door"],
	["hs_security_door", "SecurityDoor", 1, "COR1", "SEC", ["badge", "picks"], "staff_door"],
	["hs_deposit_door", "DepositStaffDoor", -1, "DEP", "SVC", ["badge", "picks"], "staff_door"],
]
## A door whose gap ends against something (a wall's end, a railing's post, a fence post) stands in this
## far from each end (m): the security room's door between its east wall and the light-well's railing, the
## alley gate between the yard fence's posts.
const INSET := {"hs_security_door": 0.2, "hs_alley_gate": 0.1}
## The panel over a door's leaves (transoms()): its colour, depth (inside the wall's faces) and the clearance
## over the leaves' top.
const C_TRANSOM := Color(0.8, 0.78, 0.72)
const TRANSOM_T := 0.2
const TRANSOM_GAP := 0.02
## The underside of the beam HSWalls puts over a cased doorway (tools/blender/build_hs_walls.py' head: 2.75..3.5 m).
const HEAD_BOTTOM := 2.75
## The deposit clerk opens this one too for a booked viewing (HSDepositDesk), as she does the day gate.
const CLERK_OPENS := "hs_deposit_door"


## The doors' ids. Pure.
static func ids() -> Array[String]:
	var out: Array[String] = []
	for d: Array in DOORS:
		out.append(String(d[0]))
	return out


## Door `id`'s row, or []. Pure.
static func row(id: String) -> Array:
	for d: Array in DOORS:
		if d[0] == id:
			return d
	return []


## Where door `id` stands: [centre (floor point, unmirrored), along ("x" or "z"), width]. Pure.
static func spot(id: String) -> Array:
	var d := row(id)
	if d.is_empty():
		return []
	if id == "hs_alley_gate":
		var g: Rect2 = HSOutdoors.ALLEY_GAP
		return [Vector3(g.get_center().x, 0.0, g.position.y), "x", g.size.x]
	return HSLayers.door_at(String(d[3]), String(d[4]), int(d[2]))


## The unit vector from door `id`'s centre into its inside room (unmirrored). Pure.
static func inward(id: String) -> Vector3:
	var d := row(id)
	var s := spot(id)
	if id == "hs_alley_gate":
		return Vector3(0, 0, -1)  # the yard is north of the alley's end
	return HSLayers.inward(int(d[2]), s[0], s[1], String(d[4]))


## Builds every door (before HSVaultArt dresses them, before the navmesh). Returns them.
static func build(lvl: HighStreetLevel) -> Array[GBDoor]:
	var out: Array[GBDoor] = []
	for d: Array in DOORS:
		var s := spot(String(d[0]))
		if s.is_empty():
			continue
		var at: Vector3 = s[0]
		var along: String = s[1]
		var width: float = float(s[2]) - 2.0 * float(INSET.get(d[0], 0.0))
		var door := StaffDoor.new()
		var inn := inward(String(d[0]))
		door.inside = Vector3(-inn.x, 0, inn.z) if lvl.mirrored else inn
		door.keyring = lvl.keyring
		door.card_outside = false
		door.casual = true  # StaffDoor: unmasked, the push bar and the badge only
		var answers: Array = d[5]
		door.force = "force" in answers
		door.picks = "picks" in answers
		if "badge" in answers:
			door.key_id = "staff_badge"
		var size := Vector3(width, HSLayers.DOOR_H, 0.15) if along == "x" else Vector3(0.15, HSLayers.DOOR_H, width)
		var color := C_FENCE if d[0] == "hs_alley_gate" else (C_STEEL if d[0] == "hs_dock_door" else C_DOOR)
		lvl._add_scripted_obstacle(door, String(d[0]), String(d[1]), at + Vector3(0, HSLayers.DOOR_H / 2.0, 0), size, color)
		out.append(door)
	var desk := lvl.obstacles.get("deposit_desk") as HSDepositDesk
	if desk != null and lvl.obstacles.has(CLERK_OPENS):
		desk.doors.append(lvl.obstacles[CLERK_OPENS])  # a booked viewing: the clerk lets you through her staff door too
	transoms(lvl)
	return out


## The doorways whose leaves (HSLayers.DOOR_H) stop short of the doorway's head (HSWalls' beam, HEAD_BOTTOM): a
## fixed panel fills the strip between, so nobody sees the ceiling beyond over a shut door. [storey, room a, room b, id].
## The alley gate is a fence's (no wall over it); the tellers' gate and the glass door have their own surrounds.
static func transom_doors() -> Array:
	var out: Array = []
	for d: Array in DOORS:
		if d[0] != "hs_alley_gate":
			out.append([int(d[2]), String(d[3]), String(d[4]), String(d[0])])
	for s: Array in HSLayers.STAFF_SIDE:
		if s[0] in ["staff_door", "side_door"]:
			out.append([0, String(s[2]), String(s[3]), String(s[0])])
	return out


## The transom's art (hs_public_props_6.glb): the jade overpanel with its three lights, the steel doors' louvred
## one; modelled this wide and tall, stretched to each doorway.
const TRANSOM := "door_transom"
const TRANSOM_STEEL := "door_transom_steel"
const STEEL_DOORS: Array[String] = ["hs_dock_door", "side_door"]
const TRANSOM_W := 2.0
const TRANSOM_H := 0.31


## Builds the transoms (visual only: walls stop players above head height anyway). Returns how many.
static func transoms(lvl: HighStreetLevel) -> int:
	var n := 0
	var mat := lvl._mat(C_TRANSOM)
	var h := HEAD_BOTTOM - HSLayers.DOOR_H - 2.0 * TRANSOM_GAP
	for t: Array in transom_doors():
		var s := HSLayers.door_at(t[1], t[2], t[0])
		if s.is_empty():
			continue
		var w: float = float(s[2]) - 2.0 * float(INSET.get(t[3], 0.0))
		var mi := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(w, h, TRANSOM_T) if s[1] == "x" else Vector3(TRANSOM_T, h, w)
		box.material = mat
		mi.mesh = box
		var kind := TRANSOM_STEEL if t[3] in STEEL_DOORS else TRANSOM
		if HSArtProps.has(kind):  # the overpanel in the leaves' own paint (#856), fitted to the stand-in's box
			var fit := Basis.from_scale(Vector3(w / TRANSOM_W, h / TRANSOM_H, 1.0))
			mi.mesh = HSArtProps.mesh_of(kind, Transform3D((Basis.IDENTITY if s[1] == "x" else Basis(Vector3.UP, PI / 2.0)) * fit, Vector3(0, -h / 2.0, 0)))
			mi.set_meta("no_batch", true)
		mi.name = "DoorTransom"
		mi.position = lvl._m((s[0] as Vector3) + Vector3(0, HSLayers.DOOR_H + TRANSOM_GAP + h / 2.0, 0))
		lvl.add_child(mi, true)
		n += 1
	return n


## A GBDoor a customer (unmasked, Obstacle.casual) can push open from inside or
## unlock with the badge; picking or forcing it takes a mask.
class StaffDoor:
	extends GBDoor

	func _offer(peer: int) -> Dictionary:
		if heist.can_act(peer):
			return super._offer(peer)
		var p: Node3D = heist.get_player(peer)
		var pushed := p != null and PushBarDoor.from_inside(global_position, inside, p.global_position)
		if pushed or (key_id != "" and keyring != null and keyring.has_key(key_id)):
			return super._offer(peer)
		return {}
