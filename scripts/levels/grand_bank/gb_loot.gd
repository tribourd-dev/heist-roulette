class_name GBLoot
extends RefCounted
## All the Grand Bank's loot (stage 2, #352; spec section 4, "Loot on the
## map (Normal)"): about $156,000 in 60 pieces, each kind with the route the
## spec built for it (section 3, "The long way out").
##
## | Loot | Where | Pieces x value |
## |---|---|---|
## | vault cash | the vault | 10 x $5,000 |
## | gold bars (GoldBar: a crawl by hand; the cart takes six) | the bullion cage | 8 x $5,000 |
## | the day's cash ("cash" choice: the cash office, the counting room, the armoured car, the tellers' drawers) | by seed | 6 x $2,000 |
## | deposit boxes (DepositBank; stage 4's roulette) | the deposit hall | 12 x $1,000, light |
## | counting room | the counting room | 4 x $2,500 |
## | the president's safe (a Safe, by ear) | his office | 2 x $4,000 |
## | the Founder's Statue (FounderStatue) | the hall | $7,500 |
## | bearer bonds | the trading floor | 3 x $1,500, light |
## | the painting | the executive lounge | $4,000 |
## | teller drawers | the teller aisle | 6 x $500 |
## | trophies, coin sacks | the trophy nook, the coin store | 3 x $600 light, 4 x $800 |
##
## Placed unmirrored; the level mirrors (Level._add_loot does). Loot is drawn
## only within DRAW_RANGE: nothing culls it through walls yet (stage 3's
## district visibility), and on a map this size its tags would cost draw calls.

const GoldBarScript := preload("res://scripts/levels/grand_bank/gold_bar.gd")

const B1 := -3.7
const B2 := -7.4
const ONE := 3.7
const TWO := 7.4
const DRAW_RANGE := 28.0
## The day's cash, by the "cash" choice: where its six bags lie.
const DAY_CASH := [
	[Vector3(-5, 0, -29), Vector3(-3, 0, -29), Vector3(-1, 0, -29), Vector3(1, 0, -29), Vector3(3, 0, -29), Vector3(5, 0, -29)],
	[Vector3(19, B1, -35), Vector3(21, B1, -35), Vector3(23, B1, -35), Vector3(19, B1, -33.5), Vector3(21, B1, -33.5), Vector3(23, B1, -33.5)],
	[Vector3(21, 0, -28), Vector3(22, 0, -28), Vector3(23, 0, -28), Vector3(21, 0, -29), Vector3(22, 0, -29), Vector3(23, 0, -29)],
	[Vector3(-7, 0, -23), Vector3(-4.5, 0, -23), Vector3(-2, 0, -23), Vector3(2, 0, -23), Vector3(4.5, 0, -23), Vector3(7, 0, -23)],
]
const DAY_CASH_WHERE: Array[String] = ["cash_office", "counting_room", "armoured_car", "drawers"]


static func build(lvl: GrandBankLevel) -> void:
	var first := lvl.bags.size()
	# The vault: ten bags of cash on two rows of pallets.
	var i := 0
	for z in [-21.0, -18.5]:
		for x in [-6.0, -3.5, 3.5, 6.0, -1.5]:
			i += 1
			_loot(lvl, "VaultCash%d" % i, Vector3(x, B2, z), 5000, "vault")
	# The bullion cage: eight bars, locked in until it opens (or out through the bars).
	i = 0
	for z in [-10.8, -9.2]:
		for x in [-4.5, -2.5, 2.5, 4.5]:
			i += 1
			var bar = GoldBarScript.new()
			bar.name = "GoldBar%d" % i
			bar.heist = lvl.heist
			bar.starts_locked = true
			bar.locked = true
			bar.position = lvl._m(Vector3(x, B2 + 0.25, z))
			lvl.add_child(bar, true)
			lvl.bags.append(bar)
			lvl.cage.locked_bags.append(bar)
	# The day's cash, wherever tonight has it.
	var where := lvl.choice("cash", DAY_CASH.size())
	lvl.day_cash_where = DAY_CASH_WHERE[where]
	i = 0
	for p: Vector3 in DAY_CASH[where]:
		i += 1
		_loot(lvl, "DayCash%d" % i, p, 2000, "drawer")
	# The deposit hall: four banks of boxes on the east wall, three boxes' worth each.
	for b in 4:
		var z := -22.0 + b * 4.0
		var bank := DepositBank.new()
		lvl._add_scripted_obstacle(bank, "deposit_bank_%d" % (b + 1), "DepositBank", Vector3(27.5, B1 + 1.0, z), Vector3(0.6, 2.0, 2.4), Color(0.6, 0.55, 0.4))
		for k in 3:
			var box = _loot(lvl, "DepositBox%d" % (b * 3 + k + 1), Vector3(26.6, B1, z - 0.8 + k * 0.8), 1000, "petty", true, true)
			bank.locked_bags.append(box)
	# The counting room.
	for k in 4:
		_loot(lvl, "CountCash%d" % (k + 1), Vector3(20 + (k % 2) * 3.0, B1, -29 + floorf(k / 2.0) * 2.5), 2500, "count")
	# The president's safe, by ear; and his desk (the vault key's stand-in and the signet stamp lie on it).
	var safe := Safe.new()
	safe.lock_name = "the president's safe"
	# Stage 2b: Staff Court took the office's north-east, so desk and safe sit south of it.
	lvl._add_scripted_obstacle(safe, "president_safe", "PresidentSafe", Vector3(19.4, TWO + 0.6, -16.5), Vector3(0.9, 1.2, 1.0), Color(0.3, 0.3, 0.32))
	for k in 2:
		var b = _loot(lvl, "PresidentSafe%d" % (k + 1), Vector3(18.5, TWO, -16.9 + k * 0.8), 4000, "safe", false, true)
		safe.locked_bags.append(b)
	lvl._box(lvl._nav, "PresidentDesk", Vector3(16, TWO + 0.4, -14.5), Vector3(1.8, 0.8, 0.9), Color(0.35, 0.22, 0.12))
	# The hall: the Founder's Statue on its plinth by the door.
	FounderStatue.add_to(lvl)
	# The trading floor's bearer bonds (light).
	for k in 3:
		_loot(lvl, "Bonds%d" % (k + 1), Vector3(-22 + k * 3.0, ONE, -9), 1500, "petty", true)
	# The executive lounge's painting: big, two hands.
	_loot(lvl, "Painting", Vector3(0, TWO, -31), 4000, "painting")  # i18n-ignore (a node name)
	# The teller drawers.
	for k in 6:
		_loot(lvl, "TellerDrawer%d" % (k + 1), Vector3(-7.5 + k * 3.0, 0, -21.2), 500, "drawer")
	# Trophies (light) and coin sacks (heavy, low value, very throwable).
	for k in 3:
		_loot(lvl, "Trophy%d" % (k + 1), Vector3(10, TWO, -30 + k * 2.0), 600, "petty", true)
	for k in 4:
		_loot(lvl, "CoinSack%d" % (k + 1), Vector3(19 + k * 2.0, B1, -44), 800, "coin")
	for k in range(first, lvl.bags.size()):
		cull(lvl.bags[k], DRAW_RANGE, false)


## Every mesh and label of `node` drawn only within `range_m` of the camera;
## `shadows` false: they cast none either (small loot: a draw call per pass).
static func cull(node: Node, range_m: float, shadows := true) -> void:
	for c in node.find_children("*", "GeometryInstance3D", true, false):
		var g := c as GeometryInstance3D
		g.visibility_range_end = range_m
		if not shadows:
			g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## A loot bag lying on the floor at floor point `at` (unmirrored).
static func _loot(lvl: Level, n: String, at: Vector3, value: int, kind: String, light := false, locked := false) -> Node3D:
	return lvl._add_loot(n, at + Vector3(0, 0.25, 0), value, kind, light, locked)


## The loot's total value on this layout (the statue included). Pure over `bags`.
static func total(bags: Array) -> int:
	var t := 0
	for b in bags:
		if is_instance_valid(b) and not b.get("job"):
			t += int(b.value)
	return t
