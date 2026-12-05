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
## Every door pushes open from inside (PushBarDoor): no one is shut in. None can
## be forced. The crew's keys and notes are a GBKeyring on the level. Placed
## unmirrored from the room table's doors and mirrored by the level.

const C_DOOR := Color(0.45, 0.36, 0.26)
const C_GLASS := Color(0.62, 0.78, 0.82)
const C_KEY := Color(0.9, 0.8, 0.3)
const DOOR_H := 2.4

## Layer 1's doors: [id, node name, room a, room b (the inside), its answer].
const STAFF_SIDE := [
	["teller_gate", "TellersGate", "HAL", "TLR", "keyholder"],
	["staff_door", "StaffDoor", "STE", "ANT", "badge"],
	["side_door", "SideDoor", "LNE", "LOK", "picks"],
	["glass_door", "GlassDoor", "HAL", "ANT", "none"],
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


## The id of the layer gate in the door between rooms `a` and `b` on storey k,
## or "" (an open doorway). Pure.
static func gate_at(k: int, a: String, b: String) -> String:
	if k != 0:
		return ""
	for s: Array in STAFF_SIDE:
		if (s[2] == a and s[3] == b) or (s[2] == b and s[3] == a):
			return s[0]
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
		if s[4] == "badge":
			d.key_id = "badge"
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
	k.key_id = "badge"
	k.keyring = lvl.keyring
	lvl._add_scripted_obstacle(k, "badge_hook", "BadgeHook", BADGE_HOOK, Vector3(0.3, 0.3, 0.3), C_KEY)
