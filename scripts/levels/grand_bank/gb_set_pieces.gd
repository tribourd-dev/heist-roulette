class_name GBSetPieces
extends Node
## The Grand Bank's set pieces (stage 4, #354; spec section 5): builds each one
## (its own script) and answers the level's hooks for them, so the level,
## heist.gd and guard.gd each carry one line:
## - noise the floor polisher's drone covers (masks_noise),
## - the wet trail for SlipTrip (hazards),
## - how far guards recognise someone (spot_reach: a dye pack doubles it, a
##   hiding place zeroes it),
## - how sharp the guards are (focus: the master clock's minute),
## - Play again (reset).
##
## | # | Set piece | Script |
## |---|---|---|
## | 1 | the revolving door | RevolvingDoor |
## | 2 | the pneumatic tubes | TubeNetwork |
## | 3 | the floor polisher | FloorPolisher |
## | 4 | the mail conveyor | MailConveyor |
## | 5 | the vault wheel (stage 2) and the door's sweep | VaultWheel, GBVaultDoor |
## | 6 | the chandelier | Chandelier |
## | 7 | deposit-box roulette | DepositRoulette |
## | 8 | the master clock (stage 2) and the guards' minute | MasterClock |
## | 9 | the man-trap (stage 2) | ManTrap |
## | 10 | the cash hoist (stage 2) | LootLift |
## | 11 | the walk-in freezer | WalkInFreezer |
## | 12 | the sign | RoofSign |
## | - | the smaller gags | GBGags |
## | - | the trading floor's SELL! bell and ticker (#430) | SellBell |

## The revolving door's centre: the front gap (unmirrored floor point).
const DOOR_AT := Vector3(0, 0, 0)

var lvl: GrandBankLevel
var shove: GBShove
var door: RevolvingDoor
var tubes: TubeNetwork
var polisher: FloorPolisher
var conveyor: MailConveyor
var chandelier: Chandelier
var roulette: DepositRoulette
var freezer: WalkInFreezer
var sign: RoofSign
var gags: GBGags
var bell: SellBell
## Every piece, for reset and the tests.
var pieces: Array[GBSetPiece] = []


static func build(level: GrandBankLevel) -> GBSetPieces:
	var sp := GBSetPieces.new()
	sp.name = "SetPieces"
	sp.lvl = level
	level.add_child(sp, true)
	sp.shove = GBShove.new()
	sp.shove.name = "Shove"
	sp.shove.heist = level.heist
	level.add_child(sp.shove, true)
	sp.door = sp._add(RevolvingDoor.new(), "RevolvingDoor", DOOR_AT)
	sp.door.outward = Vector3(0, 0, 1)
	sp.tubes = sp._add(TubeNetwork.new(), "Tubes")  # i18n-ignore (node names)
	sp.polisher = sp._add(FloorPolisher.new(), "FloorPolisher")
	sp.conveyor = sp._add(MailConveyor.new(), "MailConveyor")
	sp.chandelier = sp._add(Chandelier.new(), "Chandelier")  # i18n-ignore (node names)
	sp.roulette = sp._add(DepositRoulette.new(), "DepositRoulette")
	sp.freezer = sp._add(WalkInFreezer.new(), "Freezer")  # i18n-ignore (node names)
	sp.sign = sp._add(RoofSign.new(), "RoofSign")
	sp.gags = sp._add(GBGags.new(), "Gags")  # i18n-ignore (node names)
	sp.bell = sp._add(SellBell.new(), "SellBell")
	sp.conveyor.build_flap()
	var first := level.bags.size()
	sp.roulette.add_cash()
	sp.chandelier.add_crystals()
	sp.gags.add_atm_cash()
	for k in range(first, level.bags.size()):
		GBLoot.cull(level.bags[k], GBLoot.DRAW_RANGE, false)
	return sp


func _add(piece: GBSetPiece, node_name: String, at := Vector3.ZERO) -> GBSetPiece:
	piece.name = node_name
	piece.heist = lvl.heist
	piece.lvl = lvl
	piece.shove = shove
	piece.mirrored = lvl.mirrored
	piece.position = lvl._m(at)
	piece.build_look()
	lvl.add_child(piece, true)
	pieces.append(piece)
	return piece


## What moves (GBDistricts shows it by where it stands, not where it was built).
func moving() -> Array[Node3D]:
	var out: Array[Node3D] = []
	for n in [polisher.machine if polisher != null else null, chandelier.get_node_or_null("Rig") if chandelier != null else null,
			gags.get_node_or_null("StackRolling") if gags != null else null]:
		if n != null:
			out.append(n)
	return out


## Every peer, on Play again.
func reset() -> void:
	shove.reset()
	for p in pieces:
		p.reset()


## Host (heist.make_noise): is a noise of `radius` at `point` drowned out?
func masks_noise(point: Vector3, radius: float) -> bool:
	return polisher != null and polisher.masks(point, radius)


## Every peer (SlipTrip): wet floors and anything else that trips a sprinter.
func hazards() -> Array[Dictionary]:
	var out: Array[Dictionary] = polisher.hazards().duplicate() if polisher != null else ([] as Array[Dictionary])
	for p in pieces:
		if p is GBLever and (p as GBLever).active():
			out.append_array((p as GBLever).hazards())  # vault routes (#463): a lever's spill (the flood)
	return out


## Every peer (guard.can_spot): how far guards recognise `p`, as a factor of
## their view (2: a dye pack; 0: hidden).
func spot_reach(p: Node3D) -> float:
	var id: int = p.name.to_int()
	if p.has_meta("dev_unseen"):
		return 0.0  # --dev-grand-run's crew: it keeps out of sight by its own rules and counts its close calls (#429)
	if gags != null and gags.hidden(id):
		return 0.0
	return 2.0 if roulette != null and roulette.is_dyed(id) else 1.0


## How sharp the guards are (GrandBankLevel.guard_focus): the master clock's minute.
func focus() -> float:
	var c: MasterClock = lvl.obstacles.get("master_clock") if lvl != null else null
	return c.focus() if c != null else 1.0
