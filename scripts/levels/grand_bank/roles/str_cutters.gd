class_name GBStrCutters
extends RefCounted
## The stores' bolt cutters (vault routes, #507; spec section 3c, STR): on
## nights when `stores_cutters` is 1 they hang on a pegboard at the room's spot
## (GBRoomRoles.spot(lvl, "STR")) and answer the bullion cage (layer 6); on the
## others there's an empty hook and a tag: somebody borrowed them. The board is
## drawn, not solid.

## The hook's height over the floor.
const HOOK_H := 1.1
## The tags (translation keys: the Label3D translates them).
const BOARD_TEXT := "STORES - SIGN TOOLS OUT"
const BORROWED_TEXT := "BORROWED - DEREK"


## Are the cutters here tonight?
static func here(lvl: Level) -> bool:
	return lvl.choice("stores_cutters", GBRoomRoles.CHOICES.stores_cutters) == 1


static func build(lvl: GrandBankLevel) -> void:
	var at: Vector3 = GBRoomRoles.ROWS.STR.spot
	if here(lvl):
		GBSiteTool.place(lvl, "bolt_cutters", "StoresCutters", at, HOOK_H - 0.25)
	var parts := {}
	var board := Arch.part(lvl, parts, Arch.mat(Color(0.62, 0.52, 0.36), 0.85))
	var steel := Arch.part(lvl, parts, Arch.mat(Color(0.3, 0.31, 0.33), 0.5, 0.6))
	# A pegboard on two legs, behind the hook (north of it).
	var back := at + Vector3(0, 0, -0.3)
	board.box(back + Vector3(0, HOOK_H, 0), Vector3(1.2, 0.9, 0.03))
	for s in [-1.0, 1.0]:
		steel.box(back + Vector3(s * 0.55, (HOOK_H + 0.45) / 2.0, 0.03), Vector3(0.04, HOOK_H + 0.45, 0.04))
	steel.box(back + Vector3(0, HOOK_H + 0.15, 0.08), Vector3(0.03, 0.03, 0.16))  # the hook
	for mi in Arch.emit(lvl, "StoresPegboard", parts, true):  # i18n-ignore (node names)
		mi.set_meta("storey", -1)
	var top := GBLandmarks.add_sign(lvl, BOARD_TEXT, back + Vector3(0, HOOK_H + 0.35, 0.03), 0.0017, Color(0.15, 0.15, 0.15))
	top.name = "StoresBoardSign"
	top.rotation.y = 0.0
	if not here(lvl):
		var tag := GBLandmarks.add_sign(lvl, BORROWED_TEXT, back + Vector3(0, HOOK_H - 0.05, 0.04), 0.0015, Color(0.75, 0.12, 0.1))
		tag.name = "BorrowedTag"
		tag.rotation.y = 0.0


## --dev-vault-route-run (the STR step): take the cutters, or stand by the empty hook.
static func drive(run, _step: Dictionary) -> void:
	if await GBSiteTool.take_for_run(run, "StoresCutters") == null:
		run.teleport(GBRoomRoles.spot(run._lvl(), "STR"))
		await run._frames(2)
