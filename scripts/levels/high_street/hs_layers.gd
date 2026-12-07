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
## jammer on its lock (loud); the forgotten coal mine (#830) runs on under the
## vault itself, round every layer to the vault's floor (HSMineBreach). The staff stair's door into the
## vault lobby is a day gate too (the key or the jammer), so the stair isn't a
## way round.
##
## Layer 3 (#602), the time-lock gate between the vault lobby and the gate hall
## (B2): the Grand Bank's TimeLockGate on a BankClock of the level's own. It
## opens by itself in tonight's windows (every wall clock shows the next: the
## vault lobby's, the checkpoint's, the hall's); the override code (a note in
## the cash office's safe book) keyed in at the security room's console
## (GBTerminal, first floor) opens it for good; so does the drill (loud). From
## inside, the release lever.
##
## Layer 4 (#603), the vault door between the gate hall and the vault (B2): the
## Grand Bank's GBVaultDoor. Unlock it, then turn its wheel (two handles: two
## of you quickly, one alone slowly and loudly). It unlocks to the combination
## dial (VaultDial: by ear, each digit of the combination the crew has noted
## sets a tumbler, all three and it's dialled straight in; the digits are on the
## manager's desk, in tonight's room upstairs (HSRoomRoles' digit_room) and in
## the records), to the branch manager walked down from his office (a Teller
## keyholder), or to the thermal lock beside it, drilled. From inside, a lever.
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
## The desk stands at the hall's reception, by the deposit stair's door (#836: HSDepositHall), its front (+z) to the queue lane.
const DEPOSIT_DESK := Vector3(8, -3.7, -15.4)
const DEPOSIT_CLERK := Vector3(8, -3.7, -16.8)
## Every gate in a doorway of the room table: [storey, room a, room b, id].
const DOOR_GATES := [
	[0, "HAL", "TLR", "teller_gate"], [0, "STE", "ANT", "staff_door"], [0, "LNE", "LOK", "side_door"], [0, "HAL", "ANT", "glass_door"],
	[-2, "SST2", "VLB", "lobby_door"], [-2, "VLB", "GTH", "timelock_gate"],
	[-2, "GTH", "VLT", "vault_door"],
]
## Layer 4: the dial, the thermal lock and the wheel's two handles, on the gate
## hall's side of the vault door (x -6, z -29 to -27); the manager's office chair.
const DIAL := Vector3(-5.75, -7.4 + 1.2, -30.2)
const THERMAL := Vector3(-5.71, -7.4 + 1.2, -25.8)
const WHEELS: Array[Vector3] = [Vector3(-5.6, -7.4 + 1.3, -29.2), Vector3(-5.6, -7.4 + 1.3, -26.8)]
const MANAGER := Vector3(-7, 3.7, -30)
const C_GOLD := Color(0.8, 0.65, 0.2)
## Where each digit of the combination is: [note, room, the spot (a desk, a
## drawer; its centre)]. digit_2's room is tonight's (HSRoomRoles.DIGIT_ROOMS).
const DIGIT_SPOTS := {
	"digit_1": Vector3(-9, 3.7 + 0.5, -31),  # the manager's desk
	"digit_3": Vector3(-17, 3.7 + 0.5, -33.52),  # the records' card index, on the north wall between the filing rows (#855)
}
const DIGIT_2_SPOTS := {
	"MTG": Vector3(1, 3.7 + 0.5, -33.52),  # the meeting room's minutes, in the credenza on the north wall (#855: not under the table)
	"LNG": Vector3(17, 3.7 + 0.5, -10),  # the lounge's guest book
	"CNT1": Vector3(18.2, 3.7 + 0.5, -33.52),  # the canteen's notice board's drawer, on the north wall by the kitchenette (#855)
}
## Layer 3: the security console (first floor, the security room), the cash
## office's safe book (ground floor) and the wall clocks (centre of the face).
const CONSOLE := Vector3(8, 3.7 + 0.6, -32.6)
const SAFE_BOOK := Vector3(-2, 0.5, -33.4)
## (The hall's hangs over the tellers' screens, 2.42 m: its two-line face is 0.58 m tall.)
const CLOCK_FACES: Array[Vector3] = [Vector3(7, -7.4 + 2.6, -37.75), Vector3(4, -3.7 + 2.6, -33.75), Vector3(-10, 2.8, -13.75),
	Vector3(8, -3.7 + 2.6, -17.75)]  # the deposit hall's, over the clerk's desk (#836)
const C_STEEL := Color(0.35, 0.38, 0.42)
const C_PANEL := Color(0.25, 0.3, 0.35)
## The head teller waits by the tellers' line, on the hall's side.
const HEAD_TELLER := Vector3(1, 0, -12)
## The staff badge's hook, on the lockers' west wall.
const BADGE_HOOK := Vector3(-21.7, 1.4, -28)


static func build(lvl: HighStreetLevel) -> void:
	lvl.keyring = GBKeyring.new()
	lvl.keyring.name = "Keyring"
	lvl.keyring.heist = lvl.heist
	lvl.add_child(lvl.keyring, true)
	_staff_side(lvl)
	_checkpoint(lvl)
	_time_lock(lvl)
	_vault_door(lvl)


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
		if s[0] == "teller_gate":
			# #726: the kit's walnut gate on the box's own node. Its hinge is the box's (-x, or -z turned), and
			# it is the same on both faces, so it is never mirrored.
			HSArtProps.dress(d, "teller_gate", Basis.IDENTITY if along == "x" else Basis(Vector3.UP, -PI / 2.0))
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
	HSArtProps.dress(desk, "deposit_desk", Basis.IDENTITY, lvl.mirrored)  # #718: its front (+z) faces the customers


static func _day_gate(lvl: HighStreetLevel, id: String, n: String, at: Vector3, along: String, width: float, inn: Vector3) -> HSDayGate:
	var d := HSDayGate.new()
	d.inside = Vector3(-inn.x, 0, inn.z) if lvl.mirrored else inn
	d.keyring = lvl.keyring
	var size := Vector3(width, DOOR_H, 0.15) if along == "x" else Vector3(0.15, DOOR_H, width)
	lvl._add_scripted_obstacle(d, id, n, at + Vector3(0, DOOR_H / 2.0, 0), size, Color(0.35, 0.38, 0.42))
	return d


# --- Layer 3: the time lock ---------------------------------------------------------------

## High Street's time-lock schedules: the Grand Bank's (BankClock.SCHEDULES),
## but the one-window night opens at 5:30 for 2.5 minutes, not at minute 6 for
## 90 s (#621). The Night Shift slips the gate after the digits and the breaker
## (#829's walking order), at about 6:20-7:15 by the bot runs; one window round
## then keeps a crew on pace with neither a long wait nor a shut gate.
const TIME_LOCKS := [
	{"first": 240.0, "every": 240.0, "length": 45.0},
	{"first": 180.0, "every": 180.0, "length": 30.0},
	{"first": 330.0, "every": 0.0, "length": 150.0},
]


static func _time_lock(lvl: HighStreetLevel) -> void:
	lvl.clock = BankClock.new()
	lvl.clock.name = "BankClock"
	lvl.clock.heist = lvl.heist
	lvl.clock.schedules = TIME_LOCKS
	lvl.clock.schedule = lvl.choice("timelock", TIME_LOCKS.size())
	lvl.add_child(lvl.clock, true)
	for at in CLOCK_FACES:
		var c := WorldSign.on_wall(lvl, "WallClock", BankClock.face(0.0), lvl._m(at), Storey.y(Storey.of(at.y)), 1.2, 40,
			Color(0.1, 0.1, 0.12), Color(0.96, 0.94, 0.86))
		lvl.clock.faces.append(c)
	var spot := door_at("VLB", "GTH", -2)
	var at: Vector3 = spot[0]
	var gate := TimeLockGate.new()
	gate.clock = lvl.clock
	var inn := inward(-2, at, spot[1], "GTH")
	gate.inside = Vector3(-inn.x, 0, inn.z) if lvl.mirrored else inn
	var size := Vector3(spot[2], DOOR_H, 0.2) if spot[1] == "x" else Vector3(0.2, DOOR_H, spot[2])
	lvl._add_scripted_obstacle(gate, "timelock_gate", "TimeLockGate", at + Vector3(0, DOOR_H / 2.0, 0), size, C_STEEL)
	# The security room's console: key the override code in and the gate opens for good.
	var term := GBTerminal.new()
	term.tools = []
	term.target = gate
	term.method = "force"
	term.keyring = lvl.keyring
	term.note_id = "override_code"
	term.note_text = I18n.t("Key in the override code: open the time lock")
	term.needs_text = I18n.t("The time lock's override: it wants a code")
	lvl._add_scripted_obstacle(term, "security_console", "SecurityConsole", CONSOLE, Vector3(1.6, 1.2, 0.7), C_PANEL)
	# The cash office's safe book, with the override code in it.
	var book := HSNoteSpot.new()
	book.keyring = lvl.keyring
	book.note_id = "override_code"
	book.action_text = I18n.t("Read the cash office's safe book")
	book.after_text = I18n.t("The safe book: the override code's noted")
	lvl._add_scripted_obstacle(book, "safe_book", "SafeBook", SAFE_BOOK, Vector3(0.8, 1.0, 0.5), Color(0.5, 0.2, 0.2))


# --- Layer 4: the vault door --------------------------------------------------------------

static func _vault_door(lvl: HighStreetLevel) -> void:
	var spot := door_at("GTH", "VLT", -2)
	var at: Vector3 = spot[0]
	var door := GBVaultDoor.new()
	door.lock = "dial"  # the manager knows it (GBVaultDoor.open_by_keyholder); the thermal lock stands beside it
	var inn := inward(-2, at, spot[1], "VLT")
	door.inside = Vector3(-inn.x, 0, inn.z) if lvl.mirrored else inn
	var size := Vector3(spot[2], 2.6, 0.4) if spot[1] == "x" else Vector3(0.4, 2.6, spot[2])
	lvl._add_scripted_obstacle(door, "vault_door", "VaultDoor", at + Vector3(0, 1.3, 0), size, Color(0.5, 0.52, 0.55))
	var handles: Array = []
	for i in WHEELS.size():
		var w := VaultWheel.new()
		w.door = door
		lvl._add_scripted_obstacle(w, ["vault_wheel_w", "vault_wheel_e"][i], "VaultWheel", WHEELS[i], Vector3(0.3, 0.3, 0.3), C_STEEL)
		door.handles.append(w)
		handles.append(w)
	var dial := VaultDial.new()
	dial.door = door
	dial.lock_name = "vault door"
	lvl._add_scripted_obstacle(dial, "vault_dial", "VaultDial", DIAL, Vector3(0.2, 0.4, 0.4), C_GOLD)
	var tl := VaultThermalLock.new()
	tl.door = door
	lvl._add_scripted_obstacle(tl, "vault_thermal", "VaultThermalLock", THERMAL, Vector3(0.25, 0.6, 0.5), Color(0.6, 0.3, 0.2))
	# The look (#763-#766): High Street's own door, handles, dial and thermal lock over these boxes. Without
	# that file, the shared vault door's model fills the doorway as before (#810; ObstacleDress maps the
	# interact id "vault", and the Grand Bank draws its own under "vault_door", so it is dressed by hand).
	if HSVaultDoorArt.build(lvl, door, at, -inn, handles, dial, tl) == null:
		ObstacleDress.attach_model(door, "vault_door", true, lvl.mirrored)
	# The branch manager, in his office upstairs: walk him down and he opens it.
	var t: Teller = load("res://scripts/gameplay/teller.gd").new()
	t.name = "BranchManager"
	t.heist = lvl.heist
	t.interact_id = "branch_manager"
	t.role_name = "branch manager"
	t.open_time = 6.0
	t.alarm_text = "The branch manager pressed the panic button under his desk!"
	t.color = Color(0.25, 0.25, 0.3)
	t.opens = door
	t.opens.lock_name = "vault door"
	t.position = lvl._m(MANAGER)
	lvl.add_child(t, true)
	# The combination's digits: the manager's desk, the records and tonight's room.
	var spots := DIGIT_SPOTS.duplicate()
	var tonight: String = HSRoomRoles.DIGIT_ROOMS[HSRoomRoles.choices_for_seed(lvl.built_seed).digit_room]
	spots["digit_2"] = DIGIT_2_SPOTS[tonight]
	for note: String in spots:
		var n := HSNoteSpot.new()
		n.keyring = lvl.keyring
		n.note_id = note
		n.action_text = I18n.t("Search it: a digit of the combination?")
		n.after_text = I18n.t("Searched: the digit's noted")
		lvl._add_scripted_obstacle(n, note + "_spot", "DigitSpot", spots[note], Vector3(1.2, 1.0, 0.6), Color(0.4, 0.3, 0.22))
