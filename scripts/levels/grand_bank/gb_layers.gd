class_name GBLayers
extends RefCounted
## The Grand Bank's vault, six layers deep (stage 2, #352; spec section 3,
## "The vault deep within: six layers"), with every answer in the spec's
## table, the bank clock, the crew's keyring, the cash hoist and the dumbwaiter.
## The perimeter (layer 0) is GBWaysIn's.
##
## | # | Layer | Tool | Social | Physical or goofy |
## |---|---|---|---|---|
## | 1 | the staff line (GBDoor x 8) | lockpicks, a cloned card | the head teller (placed); staff swing doors (stage 3) | the janitor's vent; vault the counter; drop from the mezzanine |
## | 2 | the day gate (GBDoor) | the checkpoint terminal's laptop; lockpicks | the checkpoint guard's key (frisk, placed); the branch manager (stage 3) | the laundry vent; Stair A's chain, the hoist, the tunnel |
## | 3 | the time-lock gate (TimeLockGate) | the controller's laptop; the thermal charge; the drill | its schedule (BankClock) | the master clock; the hoist shaft, then the inside release |
## | 4 | the man-trap (ManTrap) | the panel: jammer or laptop | a staff badge (stage 3); the booth's override | the cart hatch's crawl past the laser; the booth's back door, opened from inside |
## | 5 | the vault door (GBVaultDoor) | dial by ear / thermal drill / two keys, by seed | the manager's combination, the president's key (stage 3; a stand-in key in his desk) | the two-person wheel; the spur's drill wall from the tunnel |
## | 6 | the bullion cage (BullionCage) | bolt cutters | the clerk's key (counting room) | bars through the bars (CageSlot) |
##
## Everything is placed unmirrored and mirrored by the level (Level._m).

const B1 := -3.7
const B2 := -7.4
const ONE := 3.7
const TWO := 7.4
const C_DOOR := Color(0.45, 0.36, 0.26)
const C_STEEL := Color(0.35, 0.38, 0.42)
const C_GOLD := Color(0.8, 0.65, 0.2)
const C_PANEL := Color(0.25, 0.3, 0.35)
const C_KEY := Color(0.9, 0.8, 0.3)

## The staff line's doors: [id, centre (floor point), along, width, inside, height].
const STAFF_DOORS := [
	["teller_gate_w", Vector3(-10.8, 0, -20), "x", 1.8, Vector3(0, 0, -1), 1.0],
	["teller_gate_e", Vector3(10.8, 0, -20), "x", 1.8, Vector3(0, 0, -1), 1.0],
	["staff_hall_sec", Vector3(12, 0, -16), "z", 1.8, Vector3(1, 0, 0), 2.4],
	["staff_sdr_sec", Vector3(26, 0, -12), "x", 1.8, Vector3(0, 0, -1), 2.4],
	["staff_mez_trd", Vector3(-12, ONE, -12), "z", 1.8, Vector3(-1, 0, 0), 2.4],
	["staff_mez_mgr", Vector3(-6, ONE, -24), "x", 1.8, Vector3(0, 0, -1), 2.4],
	["staff_mez_brk", Vector3(6, ONE, -24), "x", 1.8, Vector3(0, 0, -1), 2.4],
	["staff_mez_eco", Vector3(12, ONE, -14), "z", 1.8, Vector3(1, 0, 0), 2.4],
]

## Where the layers' pieces stand (unmirrored).
const DAY_GATE := Vector3(4, B1, -40)
const TIMELOCK := Vector3(0, B2, -40)
const MANTRAP_OUT := Vector3(0, B2, -36)
const MANTRAP_IN := Vector3(0, B2, -32)
const VAULT_DOOR := Vector3(0, B2, -24)
const CAGE := Rect2(-6, -12, 12, 4)
const HOIST := Vector3(17, 0, -39)
const DUMBWAITER := Vector3(-19.5, 0, -43.5)
## The wall clocks (placeholder faces): one per district the crew passes.
const CLOCK_FACES: Array[Vector3] = [
	Vector3(0, 3.0, -19.6), Vector3(-4, ONE + 2.89, -23.54), Vector3(4, B1 + 2.6, -36.3), Vector3(-6, B1 + 2.6, -47.7),
	Vector3(4, B2 + 2.6, -47.7), Vector3(-6, B2 + 2.6, -36.3), Vector3(0, B2 + 2.6, -31.7), Vector3(0, ONE + 2.6, -47.7),
	Vector3(20, B1 + 2.6, -23.7), Vector3(-17, 2.6, -47.7),
]


static func build(lvl: GrandBankLevel) -> void:
	lvl.clock = BankClock.new()
	lvl.clock.name = "BankClock"
	lvl.clock.heist = lvl.heist
	lvl.clock.schedule = lvl.choice("timelock", BankClock.SCHEDULES.size())
	lvl.add_child(lvl.clock, true)
	lvl.keyring = GBKeyring.new()
	lvl.keyring.name = "Keyring"
	lvl.keyring.heist = lvl.heist
	lvl.add_child(lvl.keyring, true)
	GBKeyLocks.build(lvl)  # vault routes (#462): "Open with <key>" on the gates a key opens
	_faces(lvl)
	_staff_line(lvl)
	_day_gate(lvl)
	_time_lock(lvl)
	_vault_door(lvl)
	_cage(lvl)
	_cart(lvl)
	_man_trap(lvl)  # after the cart: it counts it
	_lifts(lvl)
	_keys(lvl)


static func _faces(lvl: GrandBankLevel) -> void:
	for at in CLOCK_FACES:
		var l := Label3D.new()
		l.name = "WallClock"
		l.position = lvl._m(at)
		l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		l.font_size = 40
		l.outline_size = 8
		l.modulate = Color(1, 0.95, 0.8)
		l.visibility_range_end = 30.0
		l.text = BankClock.face(0.0)
		lvl.add_child(l, true)
		lvl.clock.faces.append(l)


## A door box filling a gap `width` wide at floor point `at`, `h` high.
static func _door_size(along: String, width: float, h := 2.4) -> Vector3:
	return Vector3(width, h, 0.15) if along == "x" else Vector3(0.15, h, width)


static func _dir(lvl: Level, v: Vector3) -> Vector3:
	return Vector3(-v.x, v.y, v.z) if lvl.mirrored else v


static func _gb_door(lvl: GrandBankLevel, id: String, n: String, at: Vector3, along: String, width: float, inside: Vector3, h := 2.4) -> GBDoor:
	var d := GBDoor.new()
	d.inside = _dir(lvl, inside)
	d.card_outside = true
	d.keyring = lvl.keyring
	lvl._add_scripted_obstacle(d, id, n, at + Vector3(0, h / 2.0, 0), _door_size(along, width, h), C_DOOR)
	return d


# --- Layer 1: the staff line -----------------------------------------------------------

static func _staff_line(lvl: GrandBankLevel) -> void:
	for s: Array in STAFF_DOORS:
		_gb_door(lvl, s[0], "StaffDoor", s[1], s[2], s[3], s[4], s[5])
	# The janitor's vent (a design call, stage 2): a floor-level duct from the
	# loans hall (public) under the west corridor's wall: the janitor's cart
	# hides its grate. GrandBankRooms.DOORS has its gap.
	lvl._add_vent("JanitorVent", Vector3(-13, 0, -23.4), Vector3(-13, 0, -24.6))  # stage 2b: 1 m east, off Pigeon Court
	lvl._add_vent_grate("janitor_vent", "JanitorVentGrate", Vector3(-13, 0, -23.4), true)
	lvl._add_prop("JanitorCart", Vector3(-12.55, 0, -19.6), Vector3(0.6, 1.0, 1.0), Color(0.2, 0.45, 0.6))
	# The head teller (a stand-in keyholder): walk her to the east teller gate
	# and she opens it (teller.gd; grabbing her trips the alarm, as on the bank).
	var t: Teller = load("res://scripts/gameplay/teller.gd").new()
	t.name = "HeadTeller"
	t.heist = lvl.heist
	t.interact_id = "head_teller"
	t.role_name = "head teller"
	t.open_time = 8.0
	t.alarm_text = "The head teller hit the panic button!"
	t.opens = lvl.obstacles["teller_gate_e"]
	t.opens.lock_name = "teller gate"
	t.position = lvl._m(Vector3(6, 0, -22))
	lvl.add_child(t, true)
	lvl.keyholder = t


# --- Layer 2: the day gate ---------------------------------------------------------------

static func _day_gate(lvl: GrandBankLevel) -> void:
	var g := _gb_door(lvl, "day_gate", "DayGate", DAY_GATE, "x", 1.8, Vector3(0, 0, -1))
	g.card_outside = false
	g.force = false
	g.key_id = "day_gate_key"
	g.lock_name = "day gate"
	var term := GBTerminal.new()
	term.action_text = I18n.t("Hack the checkpoint terminal: open the day gate")
	term.target = g
	term.method = "open_by"
	lvl._add_scripted_obstacle(term, "checkpoint_terminal", "CheckpointTerminal", Vector3(7.5, B1 + 0.5, -38), Vector3(0.6, 1.0, 1.2), C_PANEL)
	# The checkpoint guard who carries its key is GBPopulation's (stage 3).


# --- Layer 3: the time-lock gate -------------------------------------------------------

static func _time_lock(lvl: GrandBankLevel) -> void:
	var gate := TimeLockGate.new()
	gate.clock = lvl.clock
	gate.inside = _dir(lvl, Vector3(0, 0, 1))
	lvl._add_scripted_obstacle(gate, "timelock_gate", "TimeLockGate", TIMELOCK + Vector3(0, 1.2, 0), _door_size("x", 3.0), C_STEEL)
	var charge := TimeLockCharge.new()
	charge.gate = gate
	lvl._add_scripted_obstacle(charge, "timelock_box", "TimeLockBox", Vector3(2.2, B2 + 1.2, -40.4), Vector3(0.5, 0.6, 0.2), C_STEEL)
	var term := GBTerminal.new()
	term.action_text = I18n.t("Hack the time-lock controller: open the gate")
	term.target = gate
	term.method = "force"
	lvl._add_scripted_obstacle(term, "timelock_controller", "TimeLockController", Vector3(0, ONE + 0.9, -47.4), Vector3(1.6, 1.8, 0.8), C_PANEL)
	var mc := MasterClock.new()
	mc.clock = lvl.clock
	lvl._add_scripted_obstacle(mc, "master_clock", "MasterClock", Vector3(-4, ONE + 1.7, -23.75), Vector3(1.6, 1.6, 0.2), C_GOLD)
	mc.build_face(lvl)


# --- Layer 4: the man-trap ----------------------------------------------------------------

static func _man_trap(lvl: GrandBankLevel) -> void:
	var trap := ManTrap.new()
	trap.name = "ManTrap"
	trap.heist = lvl.heist
	trap.keyring = lvl.keyring
	trap.cart = lvl.cart
	var a := AABB(Vector3(-1.85, B2, -35.85), Vector3(3.7, 2.5, 3.7))
	if lvl.mirrored:
		a.position.x = -(a.position.x + a.size.x)
	trap.area = a
	lvl.add_child(trap, true)
	lvl.man_trap = trap
	for d: Array in [["mantrap_out", "ManTrapOut", MANTRAP_OUT], ["mantrap_in", "ManTrapIn", MANTRAP_IN]]:
		var door := ManTrapDoor.new()
		door.trap = trap
		lvl._add_scripted_obstacle(door, d[0], d[1], d[2] + Vector3(0, 1.2, 0), _door_size("x", 1.8), C_STEEL)
	trap.door_out = lvl.obstacles["mantrap_out"]
	trap.door_in = lvl.obstacles["mantrap_in"]
	var panel := GBTerminal.new()
	panel.tools = ["laptop", "jammer"] as Array[String]
	panel.action_text = I18n.t("Override the man-trap's panel: both doors open for a minute")
	panel.needs_text = I18n.t("The man-trap's panel: a laptop or a jammer")
	panel.target = trap
	panel.method = "hold_both"
	panel.once = false
	lvl._add_scripted_obstacle(panel, "mantrap_panel", "ManTrapPanel", Vector3(-4.5, B2 + 1.1, -36.3), Vector3(0.8, 0.6, 0.2), C_PANEL)
	# The booth's door into the rotunda: guards' navmesh doesn't cross it (nor
	# the shortest-path walk): the booth's back door is a shortcut only once
	# someone inside opens it.
	lvl._nav_block(Vector3(-5, B2, -32), Vector2(1.8, 0.4))
	var ov := ManTrapOverride.new()
	ov.trap = trap
	lvl._add_scripted_obstacle(ov, "mantrap_override", "ManTrapOverride", Vector3(-2.45, B2 + 0.5, -34), Vector3(0.6, 1.0, 0.8), Color(0.7, 0.2, 0.2))
	# The cart hatch's blinking laser, across the crawl.
	var laser := BlinkingLaser.new()
	laser.name = "CartHatchLaser"
	laser.heist = lvl.heist
	laser.clock = lvl.clock
	var la := AABB(Vector3(4.4, B2, -35.0), Vector3(1.2, 1.0, 2.0))
	if lvl.mirrored:
		la.position.x = -(la.position.x + la.size.x)
	laser.area = la
	lvl.add_child(laser, true)


# --- Layer 5: the vault door -----------------------------------------------------------------

## Tonight's vault lock ("vault_lock" choice): seed 0 is the combination.
const LOCKS: Array[String] = ["dial", "thermal", "keys"]


static func _vault_door(lvl: GrandBankLevel) -> void:
	var door := GBVaultDoor.new()
	door.lock = LOCKS[lvl.choice("vault_lock", LOCKS.size())]
	door.inside = _dir(lvl, Vector3(0, 0, 1))
	lvl._add_scripted_obstacle(door, "vault_door", "VaultDoor", VAULT_DOOR + Vector3(0, 1.3, 0), Vector3(3.0, 2.6, 0.4), Color(0.5, 0.52, 0.55))
	lvl.vault_door = door
	for h: Array in [["vault_wheel_w", Vector3(-1.2, B2 + 1.3, -24.5)], ["vault_wheel_e", Vector3(1.2, B2 + 1.3, -24.5)]]:
		var w := VaultWheel.new()
		w.door = door
		lvl._add_scripted_obstacle(w, h[0], "VaultWheel", h[1], Vector3(0.3, 0.3, 0.3), C_STEEL)
		door.handles.append(w)
	match door.lock:
		"dial":
			var dial := VaultDial.new()
			dial.door = door
			dial.lock_name = "vault door"
			lvl._add_scripted_obstacle(dial, "vault_dial", "VaultDial", Vector3(2.2, B2 + 1.2, -24.35), Vector3(0.4, 0.4, 0.2), C_GOLD)
		"thermal":
			var tl := VaultThermalLock.new()
			tl.door = door
			lvl._add_scripted_obstacle(tl, "vault_thermal", "VaultThermalLock", Vector3(2.2, B2 + 1.2, -24.4), Vector3(0.5, 0.6, 0.25), Color(0.6, 0.3, 0.2))
		"keys":
			var holes: Array[VaultKeyhole] = []
			for k: Array in [["vault_key_w", "president_key", Vector3(-2.4, B2 + 1.2, -24.3)], ["vault_key_e", "cabinet_key", Vector3(2.4, B2 + 1.2, -24.3)]]:
				var kh := VaultKeyhole.new()
				kh.key_id = k[1]
				kh.keyring = lvl.keyring
				kh.door = door
				lvl._add_scripted_obstacle(kh, k[0], "VaultKeyhole", k[2], Vector3(0.25, 0.3, 0.15), C_KEY)
				holes.append(kh)
			holes[0].other = holes[1]
			holes[1].other = holes[0]
	# The spur's thick wall, drilled from the old tunnel (the gap is in DOORS).
	lvl._add_drill_wall("spur_wall", "SpurWall", Vector3(-8, B2, -14), false, 2.0)


# --- Layer 6: the bullion cage ---------------------------------------------------------------

static func _cage(lvl: GrandBankLevel) -> void:
	var body := StaticBody3D.new()
	body.name = "CageBars"
	lvl._nav.add_child(body, true)
	GBShell._k = -2  # the batcher's storey tag
	var y := B2 + 1.2
	var n := CAGE.position.y
	# The north side, with its gate in the middle; the west and east sides. Solid
	# boxes, drawn as bars (GBVaultDressing, stage 6).
	_solid(lvl, body, Vector3((CAGE.position.x - 0.9) / 2.0, y, n), Vector3(-0.9 - CAGE.position.x, 2.4, 0.1))
	_solid(lvl, body, Vector3((CAGE.end.x + 0.9) / 2.0, y, n), Vector3(CAGE.end.x - 0.9, 2.4, 0.1))
	for x in [CAGE.position.x, CAGE.end.x]:
		_solid(lvl, body, Vector3(x, y, (n + CAGE.end.y) / 2.0), Vector3(0.1, 2.4, CAGE.size.y))
	var cage := BullionCage.new()
	cage.keyring = lvl.keyring
	lvl._add_scripted_obstacle(cage, "bullion_cage", "BullionCage", Vector3(0, y, n), _door_size("x", 1.8), C_STEEL)
	lvl.cage = cage
	var slot := CageSlot.new()
	slot.cage = cage
	slot.out_at = lvl._m(Vector3(3.5, B2 + 0.25, n - 0.7))
	lvl._add_scripted_obstacle(slot, "cage_slot", "CageSlot", Vector3(3.5, B2 + 1.0, n - 0.12), Vector3(0.8, 0.6, 0.1), C_GOLD)


## A collider with no mesh of its own (unmirrored centre).
static func _solid(lvl: Level, body: StaticBody3D, center: Vector3, size: Vector3) -> void:
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	shape.position = lvl._m(center)
	body.add_child(shape)


static func _cart(lvl: GrandBankLevel) -> void:
	var cart := BullionCart.new()
	cart.name = "BullionCart"
	cart.heist = lvl.heist
	cart.position = lvl._m(Vector3(-5, B2, -15))
	lvl.add_child(cart, true)
	lvl.obstacles["hand_truck"] = cart  # HandTruck.of_peer finds it by this id
	lvl.cart = cart


# --- The lifts ---------------------------------------------------------------------------------

static func _lifts(lvl: GrandBankLevel) -> void:
	var hoist := LootLift.new()
	hoist.name = "CashHoist"
	hoist.heist = lvl.heist
	hoist.stops = [B2, B1, 0.0] as Array[float]
	hoist.stop_names = [I18n.t("the vault level"), I18n.t("the counting room"), I18n.t("the car bay")] as Array[String]
	hoist.per_storey = 12.0
	hoist.capacity = 6
	hoist.physical = true
	hoist.center = lvl._m(Vector3(HOIST.x, 0, HOIST.z))
	hoist.size = Vector2(1.6, 1.6)
	hoist.cart = lvl.cart
	hoist.lift_name = "hoist"
	hoist.label = I18n.t("hoist")
	lvl.add_child(hoist, true)
	lvl.hoist = hoist
	_hoist_grilles(lvl)
	var hoist_panels := [[0, "hoist_panel_b2", Vector3(15.75, B2 + 1.1, -37.0), Vector3(0.2, 0.5, 0.4)],
		[1, "hoist_panel_b1", Vector3(17.0, B1 + 1.1, -37.75), Vector3(0.4, 0.5, 0.2)],
		[2, "hoist_panel_g", Vector3(17.0, 1.1, -37.75), Vector3(0.4, 0.5, 0.2)]]
	for p: Array in hoist_panels:
		var panel := LiftPanel.new()
		panel.lift = hoist
		panel.stop = p[0]
		lvl._add_scripted_obstacle(panel, p[1], "HoistPanel", p[2], p[3], C_PANEL)
		hoist.add_landing_indicator(panel, _dir(lvl, Vector3.LEFT) if panel.stop == 0 else Vector3.BACK)
	var dw := LootLift.new()
	dw.name = "Dumbwaiter"
	dw.heist = lvl.heist
	dw.stops = [B1, 0.0, ONE, TWO] as Array[float]
	dw.stop_names = [I18n.t("the cold store"), I18n.t("the kitchen"), I18n.t("the first floor"), I18n.t("executive dining")] as Array[String]
	dw.per_storey = 8.0
	dw.capacity = 1
	dw.physical = false
	dw.home_stop = 1
	dw.center = lvl._m(Vector3(DUMBWAITER.x, 0, DUMBWAITER.z))
	dw.size = Vector2(0.8, 0.8)
	dw.lift_name = "dumbwaiter"
	dw.label = I18n.t("dumbwaiter")
	for y in dw.stops:
		dw.out_spots.append(lvl._m(Vector3(-18.2, y + 0.25, -43.5)))
	lvl.add_child(dw, true)
	lvl.dumbwaiter = dw
	for i in dw.stops.size():
		var panel := LiftPanel.new()
		panel.lift = dw
		panel.stop = i
		lvl._add_scripted_obstacle(panel, "dumbwaiter_%d" % i, "DumbwaiterPanel", Vector3(-18.9, dw.stops[i] + 1.1, -43.5), Vector3(0.1, 0.5, 0.6), C_PANEL)


## Keep the existing swinging gates and give the shaft a view through them.
static func _hoist_grilles(lvl: GrandBankLevel) -> void:
	var grille := Arch.buf(lvl)
	for y: float in [-1.15, -0.34, 0.42, 1.15]:
		grille.box(Vector3(0, y, 0), Vector3(0.11, 0.069, 1.77))
	for i in 9:
		grille.box(Vector3(0, 0, (i - 4) * 0.214), Vector3(0.067, 2.36, 0.045))
	var frame := grille.to_mesh(Arch.mat(Color("#404a47"), 0.53, 0.36))
	for id: String in ["hoist_gate", "hoist_gate_b1"]:
		var gate := lvl.obstacles[id] as Node3D
		(gate.get_node("Mesh") as MeshInstance3D).mesh = frame


# --- The keys --------------------------------------------------------------------------------

static func _keys(lvl: GrandBankLevel) -> void:
	# The vault clerk's cage key hangs in the counting room.
	_key(lvl, "key_clerk", "clerk_key", Vector3(27.7, B1 + 1.4, -30))
	if lvl.vault_door.lock == "keys":
		# The president carries his when he's in (GBPopulation); otherwise a spare in his desk.
		if not GBPopulation.president_in(lvl, Difficulty.of(lvl.heist)):
			_key(lvl, "key_president", "president_key", Vector3(15.2, TWO + 0.95, -14.5))
		# The cabinet's: the armoury's key cabinet, the company secretary's office,
		# or the boardroom's ceremonial box (vault routes, #461: the boardroom's
		# script, roles/brd_box.gd, places that one; until it exists, a plain hook there).
		# (Stage 2b moved the armoury into the notch's corner: its key cabinet is on the notch's wall.)
		var where := lvl.choice("second_key", GBRoomRoles.CHOICES.second_key)
		if where == 2 and ResourceLoader.exists(GBRoomRoles.ROWS.BRD.scripts[0]):
			return
		var cabinet: Vector3 = [Vector3(21.6, ONE + 1.4, -37), Vector3(-7.7, TWO + 1.4, -42), Vector3(-16, TWO + 1.0, -12)][where]
		_key(lvl, "key_cabinet", "cabinet_key", cabinet)


static func _key(lvl: GrandBankLevel, id: String, key_id: String, at: Vector3) -> void:
	var k := KeyHook.new()
	k.key_id = key_id
	k.keyring = lvl.keyring
	lvl._add_scripted_obstacle(k, id, "KeyHook", at, Vector3(0.3, 0.3, 0.3), C_KEY)
