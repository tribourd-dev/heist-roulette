class_name HSLayers
extends RefCounted
## The High Street Branch's vault, four layers deep (stage 2; spec section 3).
## Layer 1 (#600), the staff side: every way from the public hall and the
## outside into the ground floor's staff rooms is a locked door (GBDoor, the
## Grand Bank's), each with its own answer and nothing else:
##
## | Door | Between | Its answer |
## |---|---|---|
## | the tellers' gate | the hall and the tellers' line | the head teller, walked over (Teller) |
## | the staff door | the loading bay and the antechamber | the staff badge, off its hook in the lockers |
## | the side door | the back lane and the lockers | lockpicks |
## | the glass door | the hall and the antechamber | none: it opens from inside (the vault stair in sight through it) |
##
## Layer 2 (#601), the checkpoint at the vault stair's foot (B1): the day gate
## (HSDayGate) across the top of the checkpoint's flight down to the vault
## lobby opens to the day-gate key (frisked off the checkpoint guard), to a
## booked deposit viewing (HSDepositDesk: the clerk lets you through) or to a
## jammer on its lock (loud); the old coal tunnel runs under the checkpoint to
## the coal store's hatch (HSLinks), round it. The staff stair's door into the
## vault lobby is a day gate too (the key or the jammer), so the stair isn't a
## way round.
##
## Every door pushes open from inside (PushBarDoor): no one is shut in. None can
## be forced. The crew's keys and notes are a GBKeyring on the level; the ids
## are HSRoomRoles' (#607). Placed unmirrored from the room table's doors and
## mirrored by the level.

const C_DOOR := Color(0.45, 0.36, 0.26)
const C_GLASS := Color(0.62, 0.78, 0.82)
const C_KEY := Color(0.9, 0.8, 0.3)
const DOOR_H := 2.4

## Layer 1's doors: [id, node name, room a, room b (the inside), its answer].
const STAFF_SIDE := [
	["teller_gate", "TellersGate", "HAL", "TLR", "keyholder"],
	["staff_door", "StaffDoor", "STE", "ANT", "staff_badge"],
	["side_door", "SideDoor", "LNE", "LOK", "picks"],
	["glass_door", "GlassDoor", "HAL", "ANT", "none"],
]
## Layer 2: the day gate across the top of the checkpoint's flight (B1): its
## centre (floor point) and width along x; it opens down the stair (-z).
const DAY_GATE := Vector3(10.55, -3.7, -23.85)
const DAY_GATE_W := 2.62
## The checkpoint guard's post (B1, beside the flight) and the deposit clerk's desk.
const CHECKPOINT_GUARD: Array[Vector3] = [Vector3(3.5, -3.7, -24.5), Vector3(3.5, -3.7, -30.5)]
const DEPOSIT_DESK := Vector3(-14, -3.7, -15)
const DEPOSIT_CLERK := Vector3(-14, -3.7, -16.5)
## Every gate in a doorway of the room table: [storey, room a, room b, id].
const DOOR_GATES := [
	[0, "HAL", "TLR", "teller_gate"], [0, "STE", "ANT", "staff_door"], [0, "LNE", "LOK", "side_door"], [0, "HAL", "ANT", "glass_door"],
	[-2, "SST2", "VLB", "lobby_door"],
]
## The head teller waits by the tellers' line, on the hall's side.
const HEAD_TELLER := Vector3(1, 0, -10)
## The staff badge's hook, on the lockers' west wall.
const BADGE_HOOK := Vector3(-21.7, 1.4, -28)


static func build(lvl: HighStreetLevel) -> void:
	lvl.keyring = GBKeyring.new()
	lvl.keyring.name = "Keyring"
	lvl.keyring.heist = lvl.heist
	lvl.add_child(lvl.keyring, true)
	_staff_side(lvl)
	_checkpoint(lvl)


## The id of the layer gate in the door between rooms `a` and `b` on storey k,
## or "" (an open doorway). Pure.
static func gate_at(k: int, a: String, b: String) -> String:
	for g: Array in DOOR_GATES:
		if int(g[0]) == k and ((g[1] == a and g[2] == b) or (g[1] == b and g[2] == a)):
			return g[3]
	return ""


## The door between rooms `a` and `b` on the ground floor, filling its gap:
## [centre (floor point), along ("x" or "z"), width]. Pure.
static func door_at(a: String, b: String, k := 0) -> Array:
	for d: Array in HSRooms.DOORS:
		if int(d[0]) == k and ((d[1] == a and d[2] == b) or (d[1] == b and d[2] == a)):
			var c := HSShell.door_centre(d)
			var span := HSShell.door_span(d)
			return [Vector3(c.x, Storey.y(k), c.y), "z" if span[2] else "x", float(span[1])]
	return []


## The unit vector from the door's centre into room `inside` (level space, unmirrored). Pure.
static func inward(k: int, at: Vector3, along: String, inside: String) -> Vector3:
	var n := Vector3(1, 0, 0) if along == "z" else Vector3(0, 0, 1)
	var probe := at + n * 0.5
	return n if HSRooms.room_at(k, probe.x, probe.z) == inside else -n


static func _staff_side(lvl: HighStreetLevel) -> void:
	for s: Array in STAFF_SIDE:
		var spot := door_at(s[2], s[3])
		var at: Vector3 = spot[0]
		var along: String = spot[1]
		var width: float = spot[2]
		var d := GBDoor.new()
		var inn := inward(0, at, along, s[3])
		d.inside = Vector3(-inn.x, 0, inn.z) if lvl.mirrored else inn
		d.keyring = lvl.keyring
		d.card_outside = false
		d.force = false
		d.picks = s[4] == "picks"
		if s[4] == "staff_badge":
			d.key_id = "staff_badge"
		var size := Vector3(width, DOOR_H, 0.15) if along == "x" else Vector3(0.15, DOOR_H, width)
		lvl._add_scripted_obstacle(d, s[0], s[1], at + Vector3(0, DOOR_H / 2.0, 0), size, C_GLASS if s[4] == "none" else C_DOOR)
	# The head teller: walk her to her gate and she opens it (teller.gd; grabbing
	# her trips the alarm, as on the bank).
	var t: Teller = load("res://scripts/gameplay/teller.gd").new()
	t.name = "HeadTeller"
	t.heist = lvl.heist
	t.interact_id = "head_teller"
	t.role_name = "head teller"
	t.open_time = 8.0
	t.alarm_text = "The head teller hit the panic button!"
	t.opens = lvl.obstacles["teller_gate"]
	t.opens.lock_name = "teller gate"
	t.position = lvl._m(HEAD_TELLER)
	lvl.add_child(t, true)
	lvl.keyholder = t
	# The staff badge, on its hook in the lockers.
	var k := KeyHook.new()
	k.key_id = "staff_badge"
	k.keyring = lvl.keyring
	lvl._add_scripted_obstacle(k, "badge_hook", "BadgeHook", BADGE_HOOK, Vector3(0.3, 0.3, 0.3), C_KEY)


# --- Layer 2: the checkpoint ---------------------------------------------------------------

static func _checkpoint(lvl: HighStreetLevel) -> void:
	var gate := _day_gate(lvl, "day_gate", "DayGate", DAY_GATE, "x", DAY_GATE_W, Vector3(0, 0, -1))
	var spot := door_at("SST2", "VLB", -2)
	var lobby: Vector3 = spot[0]
	_day_gate(lvl, "lobby_door", "LobbyDoor", lobby, spot[1], spot[2], inward(-2, lobby, spot[1], "VLB"))
	# The checkpoint guard, standing his post with the day-gate key on him
	# (frisk him: HighStreetLevel.frisked puts it on the keyring).
	lvl._add_guard("CheckpointGuard", CHECKPOINT_GUARD)
	lvl.guards[-1].set_meta("carries", "day_gate_key")
	# The deposit clerk at her desk: book a viewing and she lets you through.
	lvl._add_civilian("DepositClerk", DEPOSIT_CLERK, [DEPOSIT_CLERK + Vector3(2, 0, 0)], Color(0.55, 0.62, 0.5), true)
	var desk := HSDepositDesk.new()
	desk.gate = gate
	lvl._add_scripted_obstacle(desk, "deposit_desk", "DepositDesk", DEPOSIT_DESK + Vector3(0, 0.5, 0), Vector3(2.4, 1.0, 0.8), C_DOOR)


static func _day_gate(lvl: HighStreetLevel, id: String, n: String, at: Vector3, along: String, width: float, inn: Vector3) -> HSDayGate:
	var d := HSDayGate.new()
	d.inside = Vector3(-inn.x, 0, inn.z) if lvl.mirrored else inn
	d.keyring = lvl.keyring
	var size := Vector3(width, DOOR_H, 0.15) if along == "x" else Vector3(0.15, DOOR_H, width)
	lvl._add_scripted_obstacle(d, id, n, at + Vector3(0, DOOR_H / 2.0, 0), size, Color(0.35, 0.38, 0.42))
	return d
