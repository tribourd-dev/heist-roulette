class_name DepositRoulette
extends GBSetPiece
## Deposit-box roulette (Grand Bank set piece 7; stage 4, #354; spec section
## 5): forty safe-deposit boxes in four banks on the deposit hall's east wall
## (B1). Open one with lockpicks (PICK_TIME) or the drill (DRILL_TIME, heard
## within DRILL_NOISE). Each box is a roll from the layout seed, the same on
## every peer:
## - cash, $500–$4,000 (a light bag drops out onto the floor);
## - junk: false teeth, a sandwich... (the reel tells everyone);
## - a dye pack: guards recognise you from twice as far for DYE_TIME;
## - a bell: it rings (BELL_NOISE).
## The clerk's ledger (a LEDGER_TIME read, on the lectern by the hall's door)
## stars the three best boxes for everyone. Without it, it's a gamble.
##
## Blooper event: `box_opened` {by, box, what, junk, value}.
##
## Host-authoritative: which boxes are open, whether the ledger is read and who
## is dyed are synced; the cash bags are ordinary loot.

const B1 := -3.7
const BOXES := 40
const BANKS := 4
const COLS := 5
const ROWS := 2
## The banks' cabinets against the east wall (unmirrored centres, floor level).
const BANK_X := 27.6
const BANK_Z: Array[float] = [-21.5, -17.5, -13.5, -9.5]
const CABINET := Vector3(0.5, 2.0, 2.5)
const FACE_X := 27.32
const COL_STEP := 0.48
const ROW_Y: Array[float] = [0.95, 1.45]
const LEDGER_AT := Vector3(12.55, B1, -21.0)
const PICK_TIME := 4.0
const DRILL_TIME := 6.0
const DRILL_NOISE := 9.0
const BELL_NOISE := 12.0
const DYE_TIME := 60.0
const LEDGER_TIME := 2.0
const STARS := 3
## How many of each, shuffled over the forty by the seed.
const MIX := {"cash": 8, "junk": 16, "dye": 8, "bell": 8}
## Junk (translated where shown).
const JUNK: Array[Dictionary] = [{"name": "false teeth"}, {"name": "a sandwich"}, {"name": "a rubber duck"},
	{"name": "a love letter"}, {"name": "a jar of buttons"}, {"name": "a photo of nobody"}, {"name": "a single sock"},
	{"name": "a participation trophy"}]

# Synced
var opened := PackedInt32Array()       # box index -> 1 once open
var ledger_read := false
var dyed := {}                          # peer -> true while dyed

## Every peer: the rolls, [{what, value, junk}] per box.
var rolls: Array[Dictionary] = []
## Box index -> its cash bag.
var cash_bags := {}
var _fronts: MultiMeshInstance3D
var _stars: Array[Label3D] = []
var _junk_labels := {}                  # every peer: box index -> what was in it, on show
var _dye_left := {}                     # host: peer -> seconds left


func _ready() -> void:
	super._ready()
	NetUtil.add_sync(self, [".:opened", ".:ledger_read", ".:dyed"])


func reset() -> void:
	opened = PackedInt32Array()
	opened.resize(BOXES)
	ledger_read = false
	dyed = {}
	_dye_left.clear()


func build_look() -> void:
	opened.resize(BOXES)
	@warning_ignore("integer_division")
	rolls = roll_all(lvl.built_seed / 2 if lvl != null else 0)  # an odd seed is its even twin mirrored (stage 6): the same boxes
	for z in BANK_Z:
		var body := StaticBody3D.new()
		body.name = "DepositCabinet"
		body.position = m(Vector3(BANK_X, B1 + CABINET.y / 2.0, z))
		var cs := CollisionShape3D.new()
		var sh := BoxShape3D.new()
		sh.size = CABINET
		cs.shape = sh
		body.add_child(cs)
		add_child(body, true)
	_build_wall()
	_fronts = MultiMeshInstance3D.new()
	_fronts.name = "BoxFronts"
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	var bm := BoxMesh.new()
	bm.size = Vector3(0.04, 0.42, 0.44)
	bm.material = Arch.mat(BRASS, 0.32, 0.75)  # polished: the forty that open
	mm.mesh = bm
	mm.instance_count = BOXES
	_fronts.multimesh = mm
	_fronts.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_fronts.visibility_range_end = 30.0
	add_child(_fronts, true)
	for i in BOXES:
		target_body("dbox_%d" % (i + 1), "DepositBox%d" % (i + 1), face(i), Vector3(0.2, 0.44, 0.46))
	target_body("deposit_ledger", "ClerkLedger", LEDGER_AT + Vector3(0, 0.55, 0), Vector3(0.5, 1.1, 0.5))
	boxes("Lectern", [[LEDGER_AT + Vector3(0, 0.5, 0), Vector3(0.4, 1.0, 0.4)], [LEDGER_AT + Vector3(0, 1.05, 0), Vector3(0.5, 0.06, 0.4)]],  # i18n-ignore (node names)
		Color(0.35, 0.22, 0.12), false, 25.0)
	label("LedgerLabel", I18n.t("CLERK'S LEDGER"), LEDGER_AT + Vector3(0, 1.4, 0), 20)
	for k in STARS:
		var l := label("Star%d" % k, "★", Vector3.ZERO, 48, Color(1, 0.85, 0.2), 20.0)
		l.visible = false
		_stars.append(l)
	_draw_fronts()


## The whole east wall as one bank of brass safe-deposit boxes (stage 5, #355):
## a dark casing from the first bank to the last, the forty that open in its
## middle rows (BoxFronts) and a hundred-odd that don't round them, each a brass
## door with a keyhole and a number tab, under a brass cornice. The gaps between
## the four banks are solid too (DepositFiller). Only the look: the forty, their
## rolls and their targets are as stage 4 built them.
const BRASS := Color(0.86, 0.66, 0.32)
const WALL_TOP := 2.45
const ROWS_ALL: Array[float] = [0.45, 0.95, 1.45, 1.95]
const TOP_ROW := 2.29


func _build_wall() -> void:
	var z0: float = BANK_Z[0] - CABINET.z / 2.0
	var z1: float = BANK_Z[BANKS - 1] + CABINET.z / 2.0
	var casing := Arch.Buf.new(mirrored)
	var depth := 27.85 - (FACE_X + 0.02)
	casing.box(Vector3(FACE_X + 0.02 + depth / 2.0, B1 + WALL_TOP / 2.0, (z0 + z1) / 2.0), Vector3(depth, WALL_TOP, z1 - z0 + 0.2))
	var trim := Arch.Buf.new(mirrored)
	trim.box(Vector3(FACE_X - 0.02, B1 + WALL_TOP + 0.03, (z0 + z1) / 2.0), Vector3(0.12, 0.08, z1 - z0 + 0.3))
	trim.box(Vector3(FACE_X - 0.01, B1 + 0.1, (z0 + z1) / 2.0), Vector3(0.08, 0.2, z1 - z0 + 0.25))
	var doors := Arch.Buf.new(mirrored)
	var marks := Arch.Buf.new(mirrored)
	for i in BANKS - 1:  # the gaps between the banks: solid, and boxes too
		var gz := (BANK_Z[i] + BANK_Z[i + 1]) / 2.0
		var gap := BANK_Z[i + 1] - BANK_Z[i] - CABINET.z
		var body := StaticBody3D.new()
		body.name = "DepositFiller"
		body.position = m(Vector3(BANK_X, B1 + CABINET.y / 2.0, gz))
		var cs := CollisionShape3D.new()
		var sh := BoxShape3D.new()
		sh.size = Vector3(CABINET.x, CABINET.y, gap)
		cs.shape = sh
		body.add_child(cs)
		add_child(body, true)
	for z in wall_columns():
		var in_bank := false
		for bz in BANK_Z:
			if absf(z - bz) < CABINET.z / 2.0:
				in_bank = true
		var rows: Array[float] = ROWS_ALL
		if in_bank:
			rows = [ROWS_ALL[0], ROWS_ALL[3]]  # the middle two rows are the forty that open
		for y in rows:
			_door(doors, marks, z, y, 0.42)
		_door(doors, marks, z, TOP_ROW, 0.2)
	mesh_with("DepositCasing", casing, Arch.mat(Color(0.16, 0.12, 0.09), 0.55), 30.0)  # i18n-ignore (node names)
	mesh_with("DepositTrim", trim, GBLandmarks.trim_brass(), 30.0)  # i18n-ignore (node names)
	mesh_with("DepositDoors", doors, Arch.mat(Color(0.66, 0.5, 0.25), 0.5, 0.6), 30.0)  # i18n-ignore (node names)
	mesh_with("DepositMarks", marks, Arch.mat(Color(0.1, 0.09, 0.08), 0.6), 30.0)  # i18n-ignore (node names)


## The wall's columns of boxes (z, unmirrored): five per bank, three per gap. Pure.
static func wall_columns() -> Array[float]:
	var out: Array[float] = []
	for i in BANKS:
		for col in COLS:
			out.append(BANK_Z[i] + (col - (COLS - 1) / 2.0) * COL_STEP)
		if i < BANKS - 1:
			var gz := (BANK_Z[i] + BANK_Z[i + 1]) / 2.0
			for k in [-1, 0, 1]:
				out.append(gz + k * COL_STEP)
	return out


## One box that doesn't open: a brass door, its keyhole and its number tab.
func _door(doors: Arch.Buf, marks: Arch.Buf, z: float, y: float, h: float) -> void:
	doors.box(Vector3(FACE_X, B1 + y, z), Vector3(0.03, h, 0.44))
	marks.box(Vector3(FACE_X - 0.02, B1 + y - h * 0.1, z + 0.12), Vector3(0.01, 0.05, 0.03))
	marks.box(Vector3(FACE_X - 0.02, B1 + y + h * 0.3, z - 0.08), Vector3(0.01, minf(0.05, h * 0.2), 0.14))


## The cash bags, locked inside their boxes until opened (built with the loot).
func add_cash() -> void:
	for i in BOXES:
		if rolls[i].what == "cash":
			var at := face(i) + Vector3(0.45, 0, 0)  # inside the cabinet: not in the way of the box you aim at
			var b = lvl._add_loot("DepositCash%d" % (i + 1), Vector3(at.x, at.y - 0.25, at.z), int(rolls[i].value), "petty", true, true)
			cash_bags[i] = b


# --- Pure (tested) -----------------------------------------------------------------------

## Box `i`'s front (unmirrored, level space). Pure.
static func face(i: int) -> Vector3:
	@warning_ignore("integer_division")
	var bank := i / (COLS * ROWS)
	var k := i % (COLS * ROWS)
	@warning_ignore("integer_division")
	var row := k / COLS
	var col := k % COLS
	return Vector3(FACE_X, B1 + ROW_Y[row], BANK_Z[bank] + (col - (COLS - 1) / 2.0) * COL_STEP)


## The forty rolls for layout seed `seed_value`: MIX's counts, shuffled. Pure.
static func roll_all(seed_value: int) -> Array[Dictionary]:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("%d:deposit_roulette" % seed_value)
	var kinds: Array[String] = []
	for k: String in MIX:
		for n in int(MIX[k]):
			kinds.append(k)
	for i in range(kinds.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var t := kinds[i]
		kinds[i] = kinds[j]
		kinds[j] = t
	var out: Array[Dictionary] = []
	for k in kinds:
		var r := {"what": k, "value": 0, "junk": ""}
		if k == "cash":
			r.value = rng.randi_range(5, 40) * 100
		elif k == "junk":
			r.junk = JUNK[rng.randi_range(0, JUNK.size() - 1)].name
		out.append(r)
	return out


## The ledger's stars: the STARS richest boxes (ties: the lower number). Pure.
static func best(r: Array[Dictionary]) -> Array[int]:
	var idx: Array[int] = []
	for i in r.size():
		if r[i].what == "cash":
			idx.append(i)
	idx.sort_custom(func(a: int, b: int) -> bool: return int(r[a].value) > int(r[b].value) or (r[a].value == r[b].value and a < b))
	return idx.slice(0, STARS)


## Every peer (guards' sight, GBSetPieces.spot_reach): is `peer` dyed?
func is_dyed(peer: int) -> bool:
	return dyed.has(peer)


# --- Interaction ---------------------------------------------------------------------------

func _offer(target: String, peer: int) -> Dictionary:
	if target == "deposit_ledger":
		if ledger_read:
			return {"prompt": "The ledger: the three best boxes are starred", "time": 0.0, "info_only": true}
		return {"prompt": "Read the clerk's ledger", "time": LEDGER_TIME, "hint": "It knows which boxes are worth it"}
	var i := int(target.trim_prefix("dbox_")) - 1
	if i < 0 or i >= BOXES or opened[i] != 0:
		return {}
	var n := I18n.t("Box %d") % (i + 1)
	match heist.carried_tool(peer):
		"lockpicks":
			return {"prompt": I18n.t("Pick deposit box %d") % (i + 1), "time": PICK_TIME, "tool": "lockpicks", "hint": "Cash, junk, a dye pack or a bell"}
		"drill":
			return {"prompt": I18n.t("Drill deposit box %d (loud)") % (i + 1), "time": DRILL_TIME, "tool": "drill"}
	return {"prompt": n + ": " + I18n.t("lockpicks or a drill"), "time": 0.0, "info_only": true}


func _use(target: String, peer: int) -> void:
	if target == "deposit_ledger":
		if not ledger_read:
			ledger_read = true
			print("[setpiece] %d read the clerk's ledger: boxes %s" % [peer, best(rolls)])
			heist.heist_event.emit("ledger_read", {"by": peer})
		return
	var i := int(target.trim_prefix("dbox_")) - 1
	var t: String = heist.carried_tool(peer)
	if t != "lockpicks" and t != "drill":
		return
	open_box(i, peer, t)


## Host: box `i` opens for `peer` (with tool `t`).
func open_box(i: int, peer: int, t := "lockpicks") -> void:
	if i < 0 or i >= BOXES or opened[i] != 0:
		return
	var o := opened.duplicate()
	o[i] = 1
	opened = o
	var at := lvl.to_global(lvl._m(face(i)))
	if t == "drill":
		heist.make_noise(at, DRILL_NOISE)
	var r: Dictionary = rolls[i]
	match r.what:
		"cash":
			var b = cash_bags.get(i)
			if b != null:
				b.locked = false
				b.global_position = lvl.to_global(lvl._m(Vector3(FACE_X - 0.7, B1 + 0.25, face(i).z)))
		"dye":
			_dye_left[peer] = DYE_TIME
			var d := dyed.duplicate()
			d[peer] = true
			dyed = d
		"bell":
			heist.make_noise(at, BELL_NOISE)
	print("[setpiece] %d opened deposit box %d: %s %s" % [peer, i + 1, r.what, r.junk if r.what == "junk" else ""])
	heist.heist_event.emit("box_opened", {"by": peer, "box": i + 1, "what": r.what, "junk": r.junk, "value": int(r.value), "tool": t})


# --- Host: the dye wears off --------------------------------------------------------------------

func _physics_process(delta: float) -> void:
	if not multiplayer.is_server() or _dye_left.is_empty():
		return
	for k in _dye_left.keys():
		_dye_left[k] = float(_dye_left[k]) - delta
		if float(_dye_left[k]) <= 0.0:
			_dye_left.erase(k)
	if _dye_left.size() != dyed.size():
		var d := {}
		for k in _dye_left:
			d[k] = true
		dyed = d


# --- Every peer: open box doors, the stars ---------------------------------------------------------

func _process(_delta: float) -> void:
	_draw_fronts()
	for i in opened.size():
		if opened[i] != 0 and rolls[i].what in ["junk", "dye", "bell"] and not _junk_labels.has(i):
			var text: String = I18n.t(rolls[i].junk) if rolls[i].what == "junk" else (I18n.t("DYE PACK!") if rolls[i].what == "dye" else I18n.t("RING RING"))
			var l := label("Found%d" % i, text, face(i) + Vector3(-0.3, 0.25, 0), 20, Color(1, 1, 1), 12.0)
			_junk_labels[i] = l
	if _junk_labels.size() > 0 and opened.count(1) == 0:
		for l in _junk_labels.values():
			l.queue_free()
		_junk_labels.clear()
	var stars: Array[int] = best(rolls) if ledger_read else ([] as Array[int])
	for k in _stars.size():
		_stars[k].visible = k < stars.size() and opened[stars[k]] == 0
		if _stars[k].visible:
			_stars[k].position = m(face(stars[k]) + Vector3(-0.15, 0.0, 0))


func _draw_fronts() -> void:
	if _fronts == null or opened.size() < BOXES:
		return
	var mm := _fronts.multimesh
	for i in BOXES:
		var p := m(face(i))
		var xf := Transform3D(Basis.IDENTITY, p)
		if opened[i] != 0:
			var hinge := m(face(i) + Vector3(0, 0, -0.22))
			var b := Basis(Vector3.UP, 1.4 * (-1.0 if mirrored else 1.0))
			xf = Transform3D(b, hinge + b * (p - hinge) + Vector3(-0.02, 0, 0))
		mm.set_instance_transform(i, xf)
