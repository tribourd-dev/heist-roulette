class_name HSLoot
extends RefCounted
## The High Street Branch's loot (#604; spec section 3, "Inside"):
##
## | Loot | Where | Pieces x value |
## |---|---|---|
## | vault cash | the vault's shelves (B2) | 8 x $5,000 |
## | gold bars (GoldBar) | the bullion cage, in the vault's back corner: bolt cutters, the counting room's key (cage_key) or forced | 4 x $6,000 |
## | deposit boxes (HSDepositBox: cash, junk or a bell, by seed) | the deposit-box room (B2) | 12 boxes; their cash $500-$4,000, light |
##
## And the dumbwaiter (the Grand Bank's LootLift): from the vault (B2) up its
## shaft (HSLinks) to the archive (B1) beside the counting room, one bag at a
## time, never a person. The cage key hangs in the counting room. Placed
## unmirrored; Level._add_loot and _m mirror.

const GoldBarScript := preload("res://scripts/levels/grand_bank/gold_bar.gd")
const B1 := -3.7
const B2 := -7.4
const C_STEEL := Color(0.35, 0.38, 0.42)
const C_PANEL := Color(0.25, 0.3, 0.35)
const C_KEY := Color(0.9, 0.8, 0.3)

const VAULT_CASH: Array[Vector2] = [Vector2(-19, -21), Vector2(-16, -21), Vector2(-13, -21), Vector2(-10, -21),
	Vector2(-19, -23.5), Vector2(-16, -23.5), Vector2(-13, -23.5), Vector2(-10, -23.5)]
const CASH_VALUE := 5000
## The bullion cage in the vault's north-west corner: its two open sides, its gate
## (on the east side) and the bars inside.
const CAGE := Rect2(-22, -34, 6.5, 4.5)
const CAGE_GATE := Vector3(-15.5, B2, -31.75)
const CAGE_GATE_W := 1.8
const GOLD: Array[Vector2] = [Vector2(-20, -32.5), Vector2(-18.5, -32.5), Vector2(-20, -31), Vector2(-18.5, -31)]
const GOLD_VALUE := 6000
## The deposit boxes: two rows of six on the box room's south wall.
const BOX_ROWS: Array[float] = [0.95, 1.45]
const BOX_COLS: Array[float] = [-20.0, -19.5, -19.0, -18.5, -18.0, -17.5]
const BOX_FACE_Z := -10.3
## A deposit box's cash bag against the usual light bag (so it and its tag fit inside the box).
const BOX_BAG_SCALE := 0.72
## The counting room's cage key, on its hook.
const CAGE_KEY := Vector3(-5.7, B1 + 1.4, -28)
## The dumbwaiter: its shaft (HSLinks.SHAFTS), where bags come out and its panels.
const DUMBWAITER := Vector2(-6.5, -22.5)


static func build(lvl: HighStreetLevel) -> void:
	for i in VAULT_CASH.size():
		var p := VAULT_CASH[i]
		lvl._add_loot("VaultCash%d" % (i + 1), Vector3(p.x, B2 + 0.25, p.y), CASH_VALUE, "vault")
	_cage(lvl)
	_boxes(lvl)
	_dumbwaiter(lvl)


static func _cage(lvl: HighStreetLevel) -> void:
	var y := B2 + 1.2
	# The south side, wall to the corner post; the east side either side of the gate.
	lvl._box(lvl._nav, "CageBars", Vector3(CAGE.position.x + CAGE.size.x / 2.0, y, CAGE.end.y), Vector3(CAGE.size.x, 2.4, 0.1), C_STEEL)
	var gz0 := CAGE_GATE.z - CAGE_GATE_W / 2.0
	var gz1 := CAGE_GATE.z + CAGE_GATE_W / 2.0
	lvl._box(lvl._nav, "CageBars", Vector3(CAGE.end.x, y, (CAGE.position.y + gz0) / 2.0), Vector3(0.1, 2.4, gz0 - CAGE.position.y), C_STEEL)
	lvl._box(lvl._nav, "CageBars", Vector3(CAGE.end.x, y, (gz1 + CAGE.end.y) / 2.0), Vector3(0.1, 2.4, CAGE.end.y - gz1), C_STEEL)
	var cage := BullionCage.new()
	cage.keyring = lvl.keyring
	cage.key_id = "cage_key"
	lvl._add_scripted_obstacle(cage, "bullion_cage", "BullionCage", CAGE_GATE + Vector3(0, 1.2, 0), Vector3(0.1, 2.4, CAGE_GATE_W), C_STEEL)
	for i in GOLD.size():
		var bar = GoldBarScript.new()
		bar.name = "GoldBar%d" % (i + 1)
		bar.heist = lvl.heist
		bar.value = GOLD_VALUE
		bar.starts_locked = true
		bar.locked = true
		bar.position = lvl._m(Vector3(GOLD[i].x, B2 + 0.25, GOLD[i].y))
		lvl.add_child(bar, true)
		lvl.bags.append(bar)
		cage.locked_bags.append(bar)
	var k := KeyHook.new()
	k.key_id = "cage_key"
	k.keyring = lvl.keyring
	lvl._add_scripted_obstacle(k, "cage_key_hook", "CageKeyHook", CAGE_KEY, Vector3(0.3, 0.3, 0.3), C_KEY)


## The deposit boxes' rolls on this layout: the Grand Bank's, the first BOXES
## of them (an odd seed is its even twin mirrored: the same boxes). Pure.
static func rolls(built_seed: int) -> Array[Dictionary]:
	@warning_ignore("integer_division")
	return DepositRoulette.roll_all(built_seed / 2).slice(0, BOX_ROWS.size() * BOX_COLS.size())


static func _boxes(lvl: HighStreetLevel) -> void:
	var r := rolls(lvl.built_seed)
	var n := 0
	for row in BOX_ROWS:
		for x in BOX_COLS:
			var roll: Dictionary = r[n]
			n += 1
			var box := HSDepositBox.new()
			box.roll = roll
			box.number = n
			var face := Vector3(x, B2 + row, BOX_FACE_Z)
			box.drop_at = lvl.to_global(lvl._m(Vector3(x, B2 + 0.25, BOX_FACE_Z - 0.7)))
			if roll.what == "cash":
				# Inside its box, behind the door: the light bag and its "$" tag are 0.63 m tall together and a box is
				# 0.5, so a box's bag is a small one (it stays that size once out).
				box.bag = lvl._add_loot("DepositCash%d" % n, face + Vector3(0, -0.06, 0.03), int(roll.value), "petty", true, true)
				box.bag.scale = Vector3.ONE * BOX_BAG_SCALE
			lvl._add_scripted_obstacle(box, "hs_box_%d" % n, "DepositBox", face, Vector3(0.44, 0.44, 0.25), Color(0.55, 0.5, 0.35))


static func _dumbwaiter(lvl: HighStreetLevel) -> void:
	var dw := LootLift.new()
	dw.name = "Dumbwaiter"
	dw.heist = lvl.heist
	dw.stops = [B2, B1] as Array[float]
	dw.stop_names = [I18n.t("the vault"), I18n.t("the archive")] as Array[String]
	dw.per_storey = 8.0
	dw.capacity = 1
	dw.physical = false
	dw.home_stop = 0
	dw.center = lvl._m(Vector3(DUMBWAITER.x, 0, DUMBWAITER.y))
	dw.size = Vector2(0.7, 0.7)
	dw.lift_name = "dumbwaiter"
	dw.label = I18n.t("dumbwaiter")
	for y in dw.stops:
		dw.out_spots.append(lvl._m(Vector3(DUMBWAITER.x - 1.0, y + 0.25, DUMBWAITER.y)))
	lvl.add_child(dw, true)
	lvl.dumbwaiter = dw
	for i in dw.stops.size():
		var panel := LiftPanel.new()
		panel.lift = dw
		panel.stop = i
		if i == 0:  # the vault has no wall north of the shaft (the corridor's is a storey up): on its east wall, under the shaft
			lvl._add_scripted_obstacle(panel, "dumbwaiter_%d" % i, "DumbwaiterPanel", Vector3(DUMBWAITER.x + 0.29, dw.stops[i] + 1.1, DUMBWAITER.y),
				Vector3(0.1, 0.5, 0.6), C_PANEL)
			continue
		lvl._add_scripted_obstacle(panel, "dumbwaiter_%d" % i, "DumbwaiterPanel", Vector3(DUMBWAITER.x, dw.stops[i] + 1.1, DUMBWAITER.y + 0.71),
			Vector3(0.6, 0.5, 0.1), C_PANEL)
