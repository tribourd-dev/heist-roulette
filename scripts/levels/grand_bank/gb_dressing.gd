class_name GBDressing
extends RefCounted
## The Grand Bank's dressing (stage 5, #355; spec section 9): the rooms stop
## looking empty. Per district:
## - **colour bands** on the walls (a dado, a rail and a frieze band in the
##   district's colour, spec section 3), so every district reads apart with no
##   label: paint_bands();
## - **furniture** fit for each room (GBFurniture's kinds, placed by ITEMS):
##   desks, counters, shelving, lockers, sofas, the boardroom's chairs, the
##   plant room's boilers. Visual boxes in a small shared palette that the
##   batcher merges per district (no node per piece; no shadow indoors; hidden
##   with the district). Solid kinds get one box collider each
##   in a body per district and storey ("Dressing..."), under the navmesh region
##   (guards path round them) and folded like the shell (GBColliderFold);
## - **signs**: a plaque over each main door and a "you are here" directory
##   board by the core corridor's stairs on four storeys (translated Label3Ds);
## - **knock-over props** (Level._add_prop: Prop + PropItem): bins, plants,
##   chairs, mugs, parcels, paint cans... each one a throwable once it's down, so
##   every district has something in reach to throw at a guard's grab (spec
##   section 5).
## Nothing here hides or moves except the props (their own nodes): nothing
## opts into GBShadows' merge ("shadow_merge"), and indoor batches cast no sun
## shadow anyway. Solids stay off every way in, patrol, spawn and door
## (test_grand_bank_dressing.gd). Every point is unmirrored and goes through
## Level._m() (or Arch.Buf's mirror).

const B1 := -3.7
const B2 := -7.4
const ONE := 3.7
const TWO := 7.4
## How far room signs and directory boards are drawn (m).
const SIGN_RANGE := 40.0  # the polish pass: was 22
## Node-name prefix of the furniture's collider bodies (GBColliderFold folds them).
const BODY := "Dressing"  # i18n-ignore (node names)

## The colour bands: district -> [band colour, rail colour]. The dado and the
## frieze band take the band colour, the rail the second. Off the finish
## colours (GBSurfaces.finish), so the texture pack leaves them alone.
const BANDS := {
	"D2": [Color(0.86, 0.79, 0.62), Color("#d4a454")],
	"D3": [Color(0.48, 0.32, 0.2), Color(0.3, 0.19, 0.11)],
	"D4": [Color(0.27, 0.45, 0.31), Color(0.88, 0.86, 0.78)],
	"D5": [Color(0.42, 0.44, 0.47), Color(0.24, 0.25, 0.27)],
	"D6": [Color(0.22, 0.33, 0.55), Color(0.86, 0.86, 0.82)],
	"D7": [Color(0.82, 0.47, 0.17), Color(0.2, 0.2, 0.22)],
	"D8": [Color(0.6, 0.17, 0.15), Color(0.16, 0.16, 0.17)],
	"D9": [Color(0.37, 0.16, 0.35), Color("#d4a454")],
	"D11": [Color(0.8, 0.64, 0.2), Color(0.25, 0.22, 0.14)],
	"D12": [Color(0.3, 0.35, 0.4), Color(0.62, 0.64, 0.66)],
	"D13": [Color(0.5, 0.26, 0.15), Color(0.2, 0.18, 0.16)],
}
## Rooms the bands skip: the hall and the teller line have the texture pack's
## own trim; shafts, wells and voids have no walls of their own.
const BAND_SKIP: Array[String] = ["HAL", "TLR", "CHU", "HST", "RIS", "LFT", "PIT", "VLT"]  # the vault: GBVaultDressing
const DADO_H := 1.05
const FRIEZE := Vector2(2.62, 2.86)

## The furniture: [storey, room, kind, x, z, yaw (degrees; 0 = its front faces
## +z), options]. Options: "accent" (an upholstery key, else the district's).
## The point is the middle of its footprint on that storey's floor; wall kinds
## (monitor walls, portraits) are given on the wall's face.
const ITEMS := [
	# --- D2: the hall, the mezzanine, the lounge (G, 1) ---
	[0, "HAL", "bench", -11.4, -10.6, 90, {"accent": "red"}], [0, "HAL", "bench", 11.4, -10.6, -90, {"accent": "red"}],
	[1, "MEZ", "bench", -11.55, -17.6, 90], [1, "MEZ", "bench", 11.55, -17.6, -90],
	[1, "PVT", "armchair_pair", 25.0, -5.8, 0], [1, "PVT", "armchair_pair", 15.6, -1.6, 0],
	[1, "PVT", "sideboard", 27.6, -6.0, -90], [1, "PVT", "rug", 25.0, -5.8, 0],
	# --- D3: the cafe, the loans hall (G) ---
	[0, "CAF", "counter", -16.55, -8.6, -90], [0, "CAF", "counter", -16.55, -6.6, -90],
	[0, "CAF", "cafe_set", -20.0, -8.6, 0], [0, "CAF", "cafe_set", -22.5, -4.6, 0],
	[0, "LOA", "loan_desk", -26.9, -14.6, 90], [0, "LOA", "loan_desk", -26.9, -18.2, 90], [0, "LOA", "loan_desk", -26.9, -21.8, 90],
	[0, "LOA", "sofa", -15.6, -12.6, 180], [0, "LOA", "filing_row", -24.0, -23.5, 0], [0, "LOA", "noticeboard", -24.0, -23.85, 0],
	# --- D4: the mail room, the canteen and kitchen (G) ---
	[0, "MAI", "shelf_parcels", -22.4, -35.55, 0], [0, "MAI", "shelf_parcels", -20.3, -35.55, 0],
	[0, "MAI", "sorting_table", -21.0, -27.0, 0], [0, "MAI", "shelf_parcels", -27.55, -26.6, 90],
	[0, "CAN", "kitchen", -16.5, -46.3, -90], [0, "CAN", "kitchen", -21.5, -45.2, 180],
	[0, "CAN", "canteen_table", -25.0, -38.6, 0], [0, "CAN", "canteen_table", -25.0, -41.6, 0],
	[0, "CAN", "vending", -16.6, -37.2, -90], [0, "CAN", "noticeboard", -18.5, -36.15, 180],
	# --- D5: the cash office, the lockers, the manager, the break room, the server room ---
	[0, "CSH", "desk", -4.2, -30.95, 180], [0, "CSH", "desk", -7.6, -30.95, 180], [0, "CSH", "cash_workbench", 4.2, -30.95, 180],
	[0, "CSH", "desk", 7.6, -30.95, 180], [0, "CSH", "filing_row", -5.5, -24.48, 180], [0, "CSH", "filing_row", 5.5, -24.48, 180],
	[0, "LOK", "lockers", -6.6, -47.6, 0], [0, "LOK", "lockers", -4.4, -47.6, 0], [0, "LOK", "lockers", 4.4, -47.6, 0],
	[0, "LOK", "lockers", 6.6, -47.6, 0], [0, "LOK", "lockers", -6.6, -40.4, 180], [0, "LOK", "bench", -4.0, -44.0, 0],
	[0, "LOK", "bench", 5.0, -44.0, 0],
	[1, "MGR", "exec_desk", -9.0, -29.4, 180], [1, "MGR", "bookcase", -11.6, -27.0, 90], [1, "MGR", "bookcase", -11.6, -29.6, 90],
	[1, "MGR", "rug", -8.0, -27.5, 0], [1, "MGR", "portrait", -9.0, -31.85, 0],
	[1, "BRK", "sofa", 0.6, -28.0, 90], [1, "BRK", "coffee_table", 2.0, -28.0, 90], [1, "BRK", "kitchen", 8.0, -31.5, 0],
	[1, "BRK", "kitchen", 10.0, -31.5, 0], [1, "BRK", "canteen_table", 9.0, -27.4, 0], [1, "BRK", "noticeboard", 1.5, -31.85, 0],
	[1, "SRV", "rack_row", -5.6, -42.6, 0], [1, "SRV", "rack_row", -5.6, -45.6, 0], [1, "SRV", "rack_row", 5.2, -42.6, 0],
	# --- D6: reception, the security lobby, the bay, the pallet store (G) ---
	[0, "SDR", "counter", 16.0, -10.8, 0], [0, "SDR", "counter", 18.0, -10.8, 0], [0, "SDR", "sofa", 12.6, -9.6, 90],
	[0, "SDR", "rug", 16.5, -5.0, 0], [0, "SDR", "portrait", 21.0, -11.85, 0],
	[0, "SEC", "console", 18.6, -12.75, 180], [0, "SEC", "bench", 12.4, -20.2, 90], [0, "SEC", "lockers", 23.6, -23.6, 0],
	[0, "SEC", "noticeboard", 14.0, -12.15, 180],
	[0, "BAY", "pallet_stack", 23.4, -25.0, 0], [0, "BAY", "crates", 24.6, -25.0, 0],
	# (the third pallet stack at (21, -28) went: it sealed in a bag of the armoured car's day cash, gb_loot.gd DAY_CASH)
	# --- D7: the trading floor, the Tube Exchange, the wing under renovation (1) ---
	[1, "TRD", "desk_pair", -17.0, -4.0, 90], [1, "TRD", "desk_pair", -15.5, -12.0, 90], [1, "TRD", "desk_pair", -21.0, -5.5, 0],
	[1, "TRD", "ticker", -12.16, -5.0, -90], [1, "TRD", "ticker", -12.16, -16.5, -90], [1, "TRD", "ticker", -25.0, -23.86, 0],
	[1, "TUB", "switchboard", -27.6, -30.0, 90], [1, "TUB", "switchboard", -27.6, -27.6, 90], [1, "TUB", "desk", -20.0, -35.1, 0],
	[1, "TUB", "filing_row", -18.0, -24.5, 180],
	[1, "REN", "stepladder", -24.0, -40.0, 0], [1, "REN", "sawhorses", -21.0, -45.5, 0], [1, "REN", "drop_cloth", -22.0, -42.0, 0],
	[1, "REN", "plastic_sheet", -22.0, -38.5, 0], [1, "REN", "shelf_stock", -16.6, -46.4, -90],
	# --- D8: the control room, the guards' break room, the armoury, the Clink (1) ---
	[1, "CTL", "console", 25.0, -12.75, 180], [1, "CTL", "monitor_wall", 25.0, -12.16, 180],
	[1, "GBR", "kitchen", 18.4, -40.5, 180], [1, "GBR", "dartboard", 17.5, -47.85, 0], [1, "GBR", "noticeboard", 16.16, -46.5, 90],
	[1, "ARM", "lockers", 18.2, -32.6, 180], [1, "ARM", "lockers", 20.4, -32.6, 180], [1, "ARM", "key_cabinet", 16.16, -38.4, 90],
	[1, "CLK", "shelf_stock", 17.3, -31.55, 180], [1, "ARM", "bench", 20.0, -36.0, 0], [1, "CTL", "rack_row", 27.4, -15.5, -90],
	# --- D9: the executive floor (2) ---
	[2, "BRD", "grand_table_chairs", -16.0, -7.8, 0], [2, "BRD", "sideboard", -12.4, -16.0, -90],
	[2, "BRD", "portrait", -19.85, -16.0, 90], [2, "BRD", "portrait", -19.85, -7.0, 90],
	[2, "LNG", "bar", -5.0, -31.4, 0], [2, "LNG", "sofa", -5.0, -24.6, 180], [2, "LNG", "rug", 0.0, -28.0, 0],
	[2, "PRS", "bookcase", 12.4, -16.0, 90], [2, "PRS", "rug", 16.0, -15.0, 0], [2, "PRS", "armchair_pair", 14.4, -21.8, 0],
	[2, "PRS", "portrait", 18.0, -17.85, 0],
	[2, "SCY", "filing", 19.5, -7.5, -90], [2, "SCY", "noticeboard", 16.0, -7.85, 0],
	[2, "DIN", "dining_table", -16.0, -32.5, 0], [2, "DIN", "sideboard", -12.4, -28.0, -90], [2, "DIN", "portrait", -19.85, -40.0, 90],
	[2, "GAL", "portrait", -9.5, -23.85, 0], [2, "GAL", "portrait", -4.5, -23.85, 0], [2, "GAL", "portrait", 4.5, -23.85, 0],
	[2, "GAL", "portrait", 9.5, -23.85, 0],
	[2, "TRO", "display_case", 11.4, -31.2, -90], [2, "PAN", "kitchen", -11.5, -30.0, 90],
	[2, "CLO", "coat_rail", 6.4, -39.6, 180], [2, "CMP", "exec_desk", 4.0, -43.0, 0], [2, "CMP", "filing_row", -5.0, -43.5, 0],
	[2, "VPO", "desk", 15.0, -37.0, 0], [2, "VPO", "desk", 15.0, -30.0, 0], [2, "VPO", "bookcase", 12.4, -30.5, 90],
	# --- D11: the lower ground (B1) ---
	[-1, "ARC", "shelf_ledgers", -11.55, -1.25, 90], [-1, "ARC", "shelf_ledgers", -11.55, -3.35, 90],
	[-1, "ARC", "shelf_ledgers", -4.5, -23.55, 0], [-1, "ARC", "shelf_ledgers", -6.6, -23.55, 0], [-1, "ARC", "shelf_ledgers", -8.7, -23.55, 0],
	[-1, "ARC", "shelf_ledgers", 4.5, -23.55, 0], [-1, "ARC", "shelf_ledgers", 6.6, -23.55, 0], [-1, "ARC", "shelf_ledgers", 8.7, -23.55, 0],
	# Back-to-back stacks off the archivist's walk and the ways through (deposit, cellar).
	[-1, "ARC", "shelf_ledgers", -10.0, -16.0, 0], [-1, "ARC", "shelf_ledgers", -10.0, -16.55, 180],
	[-1, "ARC", "shelf_ledgers", -10.0, -13.0, 0], [-1, "ARC", "shelf_ledgers", -10.0, -13.55, 180],
	[-1, "ARC", "shelf_ledgers", 8.0, -4.0, 0], [-1, "ARC", "shelf_ledgers", 8.0, -4.55, 180],
	[-1, "ARC", "shelf_ledgers", 8.0, -7.5, 0], [-1, "ARC", "shelf_ledgers", 8.0, -8.05, 180],
	[-1, "ARC", "shelf_ledgers", 2.0, -4.0, 0], [-1, "ARC", "shelf_ledgers", 2.0, -4.55, 180],
	[-1, "RDG", "reading_table", -7.0, -28.0, 0], [-1, "RDG", "reading_table", 7.0, -28.0, 0],
	[-1, "RDG", "map_drawers", -8.5, -31.4, 0], [-1, "RDG", "map_drawers", 8.5, -31.4, 0],
	[-1, "SDH", "booth", 12.85, -9.0, 90], [-1, "SDH", "booth", 12.85, -7.4, 90], [-1, "SDH", "bench", 20.0, -17.0, 0],
	[-1, "SDH", "rug", 19.0, -17.0, 0], [-1, "SDH", "desk", 18.5, -23.1, 0], [-1, "SDH", "bench", 19.5, -8.0, 0],
	[-1, "CNT", "sorting_table", 16.7, -32.5, 90], [-1, "CNT", "filing_row", 19.4, -24.5, 180],
	[-1, "CNT", "sorting_table", 27.35, -34.0, -90], [-1, "CNT", "filing_row", 20.5, -39.5, 0], [-1, "CNT", "cash_cage", 16.85, -25.4, 90],
	[-1, "COI", "shelf_stock", 20.0, -47.55, 0], [-1, "COI", "shelf_stock", 22.2, -47.55, 0],
	[-1, "STR", "shelf_stock", -27.55, -27.0, 90], [-1, "STR", "shelf_stock", -27.55, -29.2, 90],
	[-1, "STR", "shelf_parcels", -16.0, -24.55, 180], [-1, "STR", "shelf_stock", -20.2, -24.55, 180],
	[-1, "STR", "shelf_stock", -22.3, -24.55, 180], [-1, "STR", "crates", -27.3, -34.8, 0],
	[-1, "CLD", "shelf_stock", -14.0, -47.55, 0], [-1, "CLD", "crates", -16.4, -47.3, 0], [-1, "CLD", "shelf_stock", -12.55, -41.5, -90],
	[-1, "CEL", "sacks", -14.0, -0.7, 180], [-1, "CEL", "sacks", -16.0, -0.7, 180], [-1, "CEL", "crates", -21.0, -1.2, 0],
	[-1, "LAU", "washer", -7.515, -38.3, 90],
	# --- D12: the vault (B2) ---
	# (stage 6: the bags stand on GBVaultDressing's brass-trimmed plinths, not pallets)
	[-2, "ROT", "hose_reel", -7.84, -27.0, 90],
	[-2, "VLT", "cash_cage", -7.15, -19.75, 90], [-2, "VLT", "cash_cage", 7.15, -19.75, -90],
	# --- D13: the plant room, the pump room (B2) ---
	[-2, "PLT", "boiler", 25.6, -27.6, 0], [-2, "PLT", "boiler", 25.6, -32.2, 0], [-2, "PLT", "generator", 14.0, -26.0, 0],
	[-2, "PLT", "pipes", 20.0, -24.5, 0], [-2, "PLT", "pipes", 20.0, -47.5, 0],
	[-2, "PLT", "switchboard", 12.42, -30.0, 90], [-2, "PLT", "crates", 27.2, -47.2, 0],
	[-2, "PMP", "pump", -18.6, -36.0, 90], [-2, "PMP", "pump", -18.6, -46.4, 90], [-2, "PMP", "pipes", -16.0, -32.5, 0],
]

## Knock-over props, each a throwable once it's down: [storey, name, kind, x, z,
## fall yaw (degrees), height it stands at over the floor].
const PROPS := [
	[0, "HallBinW", "bin", -11.3, -1.0, 90, 0.0],
	[0, "HallPlantW", "plant", -11.3, -12.6, 90, 0.0], [0, "HallPlantE", "plant", 11.3, -12.6, -90, 0.0],
	[0, "CafeChair", "chair", -18.5, -4.0, 0, 0.0],
	[0, "LoansCooler", "cooler", -19.0, -12.6, 0, 0.0],
	[0, "MailParcel", "parcel", -24.1, -35.45, 0, 0.0],
	[0, "KitchenPot", "pot", -16.5, -46.8, -90, 0.92],
	[0, "CashStapler", "stapler", -7.9, -31.1, 0, 0.78], [0, "CashBinE", "bin", 11.5, -26.0, -90, 0.0],
	[0, "LockerBin", "bin", 7.5, -44.0, -90, 0.0], [0, "ReceptionPlant", "plant", 27.3, -0.9, -90, 0.0],
	[0, "SecurityBin", "bin", 15.4, -12.7, 0, 0.0],
	[0, "BayCrate", "parcel", 22.4, -24.8, 0, 0.0],
	[1, "TradingChair", "chair", -19.5, -2.0, 0, 0.0],
	[1, "TradingBin", "bin", -20.3, -23.3, 90, 0.0], [1, "TubeChair", "chair", -18.2, -33.8, 0, 0.0],
	[1, "PaintCan", "paint", -25.0, -44.5, 0, 0.0], [1, "PaintCan2", "paint", -19.0, -40.0, 90, 0.0],
	[1, "ManagerPlant", "plant", -0.6, -24.7, -90, 0.0],
	[1, "BreakVending", "vending", 11.4, -25.2, -90, 0.0],
	[1, "ControlChair", "chair", 21.5, -14.6, 0, 0.0], [1, "GuardsMug", "mug", 18.0, -40.5, 180, 0.92],
	[1, "GuardsMug2", "mug", 18.8, -40.5, 180, 0.92], [1, "MezPlantW", "plant", -11.3, -0.7, 90, 0.0], [1, "MezPlantE", "plant", 11.3, -0.7, -90, 0.0],
	[1, "LoungeTrolley", "trolley", 27.2, -11.2, -90, 0.0],
	[2, "BoardPlant", "plant", -19.4, -17.4, 90, 0.0], [2, "LoungeDecanter", "mug", -4.4, -31.3, 0, 1.12],
	[2, "PresidentGlobe", "globe", 19.3, -23.4, -90, 0.0], [2, "DessertTrolley", "trolley", -13.0, -40.0, -90, 0.0],
	[2, "GalleryBin", "bin", -11.4, -4.45, 90, 0.0], [2, "GalleryBinE", "bin", 11.4, -4.45, -90, 0.0],
	[-1, "ArchiveBin", "bin", -11.3, -23.4, 90, 0.0],
	[-1, "CountBin", "bin", 27.3, -36.4, -90, 0.0], [-1, "StoresPaint", "paint", -26.5, -31.0, 90, 0.0],
	[-1, "WetFloorSign", "sign", -14.0, -26.0, 180, 0.0], [-1, "CellarSack", "sack", -18.0, -0.9, 180, 0.0],
	[-1, "DepositBin", "bin", 12.5, -14.6, 90, 0.0], [-1, "DepositBin2", "bin", 26.6, -23.6, -90, 0.0],
	[-1, "CorridorBinB1", "bin", 12.6, -38.6, 90, 0.0], [-1, "CheckpointBin", "bin", 0.5, -39.4, 0, 0.0],
	[-1, "VaultLobbyBin", "bin", 7.4, -47.4, -90, 0.0],
	[-2, "PlantBucket", "bucket", 13.0, -47.3, 0, 0.0], [-2, "PumpBucket", "bucket", -16.5, -32.6, -90, 0.0],
	[-2, "RotundaBin", "bin", 7.3, -31.3, -90, 0.0], [-2, "LowerLobbyBin", "bin", 7.3, -47.4, -90, 0.0],
]
## Prop kinds: [size, colour, model (ItemModels id, or "")].
const PROP_KINDS := {
	"bin": [Vector3(0.45, 0.8, 0.45), Color(0.25, 0.3, 0.28), "prop_bin"],
	"plant": [Vector3(0.5, 1.1, 0.5), Color(0.2, 0.5, 0.25), "prop_plant"],
	"chair": [Vector3(0.5, 0.9, 0.5), Color(0.15, 0.15, 0.18), "prop_office_chair"],
	"cooler": [Vector3(0.45, 1.2, 0.45), Color(0.7, 0.8, 0.9), ""],
	"parcel": [Vector3(0.5, 0.42, 0.42), Color(0.62, 0.47, 0.3), ""],
	"pot": [Vector3(0.32, 0.26, 0.32), Color(0.55, 0.57, 0.6), ""],
	"stapler": [Vector3(0.26, 0.09, 0.08), Color(0.6, 0.12, 0.1), ""],
	"mug": [Vector3(0.11, 0.12, 0.11), Color(0.92, 0.9, 0.84), ""],
	"paint": [Vector3(0.3, 0.36, 0.3), Color(0.86, 0.46, 0.14), ""],
	"vending": [Vector3(0.8, 1.9, 0.8), Color(0.7, 0.15, 0.2), ""],
	"trolley": [Vector3(0.6, 0.9, 1.0), Color(0.78, 0.62, 0.3), ""],
	"globe": [Vector3(0.5, 1.0, 0.5), Color(0.25, 0.45, 0.6), ""],
	"sign": [Vector3(0.45, 0.7, 0.3), Color(0.95, 0.8, 0.1), ""],
	"sack": [Vector3(0.5, 0.5, 0.42), Color(0.6, 0.5, 0.33), ""],
	"bucket": [Vector3(0.4, 0.45, 0.4), Color(0.4, 0.43, 0.46), ""],
}
## How far props' meshes are drawn (m).
const PROP_RANGE := 60.0  # the polish pass: was 30 (draw calls no longer gate, owner 2026-12-02)

## Room plaques over the main doors: {text, k, x, z, out} (the door's centre and
## the side the plaque faces, unmirrored). Translated (Label3D keys).
const SIGNS := [
	{"text": "MAIL ROOM", "k": 0, "x": -16.0, "z": -30.0, "out": Vector3(1, 0, 0)},
	{"text": "CANTEEN", "k": 0, "x": -16.0, "z": -42.0, "out": Vector3(1, 0, 0)},
	{"text": "CASH OFFICE", "k": 0, "x": 0.0, "z": -32.0, "out": Vector3(0, 0, -1)},
	{"text": "STAFF LOCKERS", "k": 0, "x": 2.0, "z": -40.0, "out": Vector3(0, 0, 1)},
	{"text": "ARMOURED-CAR BAY", "k": 0, "x": 16.0, "z": -29.5, "out": Vector3(-1, 0, 0)},
	{"text": "TRADING FLOOR", "k": 1, "x": -12.0, "z": -12.0, "out": Vector3(1, 0, 0)},
	{"text": "TUBE EXCHANGE", "k": 1, "x": -22.0, "z": -24.0, "out": Vector3(0, 0, 1)},
	{"text": "BRANCH MANAGER", "k": 1, "x": -6.0, "z": -24.0, "out": Vector3(0, 0, 1)},
	{"text": "STAFF ROOM", "k": 1, "x": 6.0, "z": -24.0, "out": Vector3(0, 0, 1)},
	{"text": "PRIVATE BANKING", "k": 1, "x": 12.0, "z": -6.0, "out": Vector3(-1, 0, 0)},
	{"text": "SECURITY", "k": 1, "x": 12.0, "z": -14.0, "out": Vector3(-1, 0, 0)},
	{"text": "CONTROL ROOM", "k": 1, "x": 16.0, "z": -16.0, "out": Vector3(-1, 0, 0)},
	{"text": "ARMOURY", "k": 1, "x": 16.0, "z": -36.0, "out": Vector3(-1, 0, 0)},
	{"text": "GUARDS' MESS", "k": 1, "x": 16.0, "z": -44.0, "out": Vector3(-1, 0, 0)},
	{"text": "SERVER ROOM", "k": 1, "x": 2.0, "z": -40.0, "out": Vector3(0, 0, 1)},
	{"text": "BOARDROOM", "k": 2, "x": -12.0, "z": -12.0, "out": Vector3(1, 0, 0)},
	{"text": "EXECUTIVE LOUNGE", "k": 2, "x": 0.0, "z": -24.0, "out": Vector3(0, 0, 1)},
	{"text": "THE PRESIDENT", "k": 2, "x": 12.0, "z": -6.0, "out": Vector3(-1, 0, 0)},
	{"text": "ARCHIVES", "k": -1, "x": 0.0, "z": -24.0, "out": Vector3(0, 0, -1)},
	{"text": "COUNTING ROOM", "k": -1, "x": 16.0, "z": -28.0, "out": Vector3(-1, 0, 0)},
	{"text": "CHECKPOINT", "k": -1, "x": 4.0, "z": -36.0, "out": Vector3(0, 0, 1)},
	{"text": "STORES", "k": -1, "x": -12.0, "z": -34.0, "out": Vector3(1, 0, 0)},
	{"text": "PLANT ROOM", "k": -2, "x": 12.0, "z": -44.0, "out": Vector3(-1, 0, 0)},
	{"text": "PUMP ROOM", "k": -2, "x": -12.0, "z": -46.0, "out": Vector3(1, 0, 0)},
]
## The directory boards ("you are here") on the core corridor's south wall:
## {k, x} and the lines on that storey's board.
const BOARDS := [
	{"k": 0, "x": -4.5}, {"k": 0, "x": 4.5}, {"k": 1, "x": 0.0}, {"k": 2, "x": -4.5}, {"k": -1, "x": 0.0},
]
const DIRECTORY := {
	-1: [{"text": "B1  CASH SERVICES"}, {"text": "Archives"}, {"text": "Safe deposits"}, {"text": "Counting room"}, {"text": "Stores"}],
	0: [{"text": "G  GRAND HALL"}, {"text": "Cash office"}, {"text": "Mail room"}, {"text": "Canteen"}, {"text": "Staff lockers"}],
	1: [{"text": "01  TRADING"}, {"text": "Trading floor"}, {"text": "Tube Exchange"}, {"text": "Branch manager"}, {"text": "Security wing"}],
	2: [{"text": "02  EXECUTIVE"}, {"text": "Boardroom"}, {"text": "Executive lounge"}, {"text": "The president"}, {"text": "Company secretary"}],
}
const YOU_ARE_HERE_TEXT := "YOU ARE HERE"

## How long the last build took (ms) and what it made (tests, the perf notes).
static var last_ms := 0.0
static var last_counts := {}


static func build(lvl: GrandBankLevel) -> void:
	var t0 := Time.get_ticks_usec()
	var panels := paint_bands(lvl)
	var t1 := Time.get_ticks_usec()
	var made := _furnish(lvl)
	var t2 := Time.get_ticks_usec()
	var signs := _signs(lvl)
	var t3 := Time.get_ticks_usec()
	var props := _props(lvl)
	GBVaultDressing.build(lvl)  # stage 6: the vault in brass, steel and jade
	last_counts = {"panels": panels, "items": made, "signs": signs, "props": props,
		"ms": [(t1 - t0) / 1000.0, (t2 - t1) / 1000.0, (t3 - t2) / 1000.0, (Time.get_ticks_usec() - t3) / 1000.0]}
	last_ms = (Time.get_ticks_usec() - t0) / 1000.0


# --- The colour bands ------------------------------------------------------------------------

## Paints every band district's rooms (see BANDS): a dado, a rail and a frieze
## band on the room's side of each wall. Only where a wall really is (doorways
## stay as they are). Returns the panels made.
static func paint_bands(lvl: Level) -> int:
	var count := 0
	var all := Arch.wall_boxes(lvl, 0.0, true)  # every storey's, in one pass
	for k in range(GrandBankRooms.LOWEST, GrandBankRooms.HIGHEST + 1):
		var base := Storey.y(k)
		# The storey's thin walls by the grid line they stand on: [along x, along z].
		var lines := [{}, {}]
		for box in all:
			if box.end.y < base + 0.5 or box.position.y > base + Level.WALL_H - 0.5:
				continue
			for i in 2:
				var across := box.size.z if i == 0 else box.size.x
				if across <= 0.7:
					var key := floori(box.get_center().z if i == 0 else box.get_center().x)
					if not lines[i].has(key):
						lines[i][key] = []
					lines[i][key].append(box)
		var areas := {}
		var covered := {}
		for room in GrandBankRooms.rooms_on(k):
			if room.kind != GrandBankRooms.ROOM or room.code in BAND_SKIP or not BANDS.has(room.district):
				continue
			var key := "%d:%s" % [k, room.district]
			if not areas.has(key):
				areas[key] = {}
			var parts: Dictionary = areas[key]
			var band: Array = BANDS[room.district]
			for rect: Rect2 in room.rects:
				count += _band_rect(lvl, parts, lines, rect, base, band[0], band[1], covered)
		for key: String in areas:
			for mi in Arch.emit(lvl, "Band", areas[key], false):  # i18n-ignore (node names)
				mi.set_meta("storey", k)
	return count


static func _band_rect(lvl: Level, parts: Dictionary, lines: Array, rect: Rect2, base: float, band: Color, rail: Color, covered: Dictionary) -> int:
	var count := 0
	var top := base + Level.WALL_H
	var spans := [[base, base + DADO_H, band, 0.006], [base + DADO_H - 0.03, base + DADO_H + 0.05, rail, 0.02],
		[base + FRIEZE.x, base + FRIEZE.y, band, 0.01]]
	var sides := [
		[Vector3(rect.position.x, base, rect.position.y), Vector3.RIGHT, rect.size.x, Vector3.BACK],
		[Vector3(rect.position.x, base, rect.end.y), Vector3.RIGHT, rect.size.x, Vector3.FORWARD],
		[Vector3(rect.position.x, base, rect.position.y), Vector3.BACK, rect.size.y, Vector3.RIGHT],
		[Vector3(rect.end.x, base, rect.position.y), Vector3.BACK, rect.size.y, Vector3.LEFT],
	]
	for s: Array in sides:
		var start: Vector3 = s[0]
		var along_x := absf((s[1] as Vector3).x) > 0.5
		var length: float = s[2]
		var inward: Vector3 = s[3]
		var line := start.z if along_x else start.x
		var near: Array = []
		for key in [floori(line) - 1, floori(line), floori(line) + 1]:
			near.append_array(lines[0 if along_x else 1].get(key, []))
		for b: AABB in near:
			# A wall on this side's line: thin across it, containing the line.
			var across := b.size.z if along_x else b.size.x
			var lo := b.position.z if along_x else b.position.x
			if across > 0.7 or line < lo - 0.001 or line > lo + across + 0.001:
				continue
			var t0 := maxf(0.0, (b.position.x - start.x) if along_x else (b.position.z - start.z))
			var t1 := minf(length, (b.end.x - start.x) if along_x else (b.end.z - start.z))
			if t1 - t0 < 0.05:
				continue
			var face := lo + across if inward.x + inward.z > 0.0 else lo
			for span: Array in spans:
				var y0 := maxf(maxf(b.position.y, base), float(span[0]))
				var y1 := minf(minf(b.end.y, top), float(span[1]))
				if y1 - y0 <= 0.02:
					continue
				# Adjacent wall boxes can share a casing return or lintel face.
				# Paint the union once so those strips don't fight for depth.
				var key := Vector3i(roundi((face + float(span[3]) * (inward.x + inward.z)) * 10000.0),
					0 if along_x else 1, roundi(inward.x + inward.z))
				var origin := start.x if along_x else start.z
				var panel := Rect2(origin + t0, y0, t1 - t0, y1 - y0)
				var previous: Array[Rect2] = covered.get(key, [] as Array[Rect2])
				var material := Arch.part(lvl, parts, Arch.mat(span[2], 0.7))
				for piece in Level.cut_rects(panel, previous):
					_strip(material, s, [piece.position.x - origin, piece.end.x - origin],
						face, piece.position.y, piece.end.y, span[3])
					previous.append(piece)
					count += 1
				covered[key] = previous
	return count


## A band's strip on a wall's face: its front, and its top if it stands proud
## enough to catch the light (`proud` m off the face). Quads, not boxes: the
## sides of a strip a centimetre deep are never seen.
static func _strip(b: Arch.Buf, side: Array, run: Array, face: float, y0: float, y1: float, proud: float) -> void:
	var dir: Vector3 = side[1]
	var inward: Vector3 = side[3]
	var p0: Vector3 = side[0] + dir * float(run[0])
	var p1: Vector3 = side[0] + dir * float(run[1])
	var off := 0.001 + proud
	if absf(inward.z) > 0.5:
		p0.z = face + inward.z * off
		p1.z = p0.z
	else:
		p0.x = face + inward.x * off
		p1.x = p0.x
	var lo := Vector3(0, y0, 0)
	var hi := Vector3(0, y1, 0)
	var a := Vector3(p0.x, 0, p0.z)
	var c := Vector3(p1.x, 0, p1.z)
	b.quad(a + lo, c + lo, c + hi, a + hi, inward)
	if proud >= 0.015:
		var back := -inward * proud
		b.quad(a + hi, c + hi, c + hi + back, a + hi + back, Vector3.UP)


# --- Furniture ---------------------------------------------------------------------------------

## The world box (unmirrored, level space) of ITEMS row `row`'s footprint. Pure.
static func item_box(row: Array) -> AABB:
	var kind: String = row[2]
	var fp := GBFurniture.footprint(kind, float(row[5]))
	var y := Storey.y(int(row[0])) + float(GBFurniture.KINDS[kind].get("y", 0.0))
	return AABB(Vector3(float(row[3]) - fp.x / 2.0, y, float(row[4]) - fp.z / 2.0), fp)


## Its colliders' boxes (unmirrored, level space): the footprint, or the kind's
## own "colliders" (local [centre, size] boxes, turned with it). Pure.
static func item_boxes(row: Array) -> Array[AABB]:
	var def: Dictionary = GBFurniture.KINDS[row[2]]
	if not def.has("colliders"):
		return [item_box(row)]
	var out: Array[AABB] = []
	var b := Basis(Vector3.UP, deg_to_rad(float(row[5])))
	var origin := Vector3(float(row[3]), Storey.y(int(row[0])), float(row[4]))
	for c: Array in def.colliders:
		var size: Vector3 = (b * (c[1] as Vector3)).abs()
		out.append(AABB(origin + b * (c[0] as Vector3) - size / 2.0, size))
	return out


## Is ITEMS row `row` a solid? Pure.
static func solid(row: Array) -> bool:
	return bool(GBFurniture.KINDS[row[2]].solid)


static func _district(k: int, code: String) -> String:
	for r in GrandBankRooms.rooms_on(k):
		if r.code == code:
			return r.district
	return ""


static func _furnish(lvl: GrandBankLevel) -> int:
	var areas := {}  # area -> parts
	var bodies := {}
	for row: Array in ITEMS:
		var k := int(row[0])
		var kind: String = row[2]
		var opts: Dictionary = row[6] if row.size() > 6 else {}
		var district := _district(k, row[1])
		var accent: String = opts.get("accent", GBFurniture.ACCENT.get(district, "blue"))
		var yaw := deg_to_rad(float(row[5]))
		var origin := Vector3(float(row[3]), Storey.y(k) + float(GBFurniture.KINDS[kind].get("y", 0.0)), float(row[4]))
		var area := "%d:%s" % [k, district]
		if not areas.has(area):
			areas[area] = {}
		# Mirrored: m(origin + R(yaw) p) = m(origin) + R(-yaw) m(p), and the kind's
		# mirrored triangles already face the right way.
		var xf := Transform3D(Basis(Vector3.UP, -yaw if lvl.mirrored else yaw), lvl._m(origin))
		var turn := Transform3D(xf.basis, Vector3.ZERO)
		var local := GBFurniture.local_mesh(kind, accent, lvl.mirrored)
		for mat: String in local:
			var b := Arch.part(lvl, areas[area], GBFurniture.material(mat))
			b.verts.append_array(xf * (local[mat][0] as PackedVector3Array))
			b.norms.append_array(turn * (local[mat][1] as PackedVector3Array))
		if not solid(row):
			continue
		var bkey := "%d%s" % [k, district]
		if not bodies.has(bkey):
			var body := StaticBody3D.new()
			body.name = BODY + bkey.replace("-", "B")
			body.set_meta("no_paint", true)  # tall shelving isn't a wall (Arch.wall_boxes)
			lvl._nav.add_child(body, true)
			bodies[bkey] = body
		for box in item_boxes(row):
			var cs := CollisionShape3D.new()
			var sh := BoxShape3D.new()
			sh.size = box.size
			cs.shape = sh
			cs.position = lvl._m(box.get_center())
			(bodies[bkey] as StaticBody3D).add_child(cs)
	for area: String in areas:
		for mi in Arch.emit(lvl, "Furnish", areas[area], false):  # i18n-ignore (node names)
			mi.set_meta("storey", int(area.get_slice(":", 0)))
	return ITEMS.size()


# --- Signs ---------------------------------------------------------------------------------------

static func _signs(lvl: GrandBankLevel) -> int:
	var by_k := {}  # storey -> parts: a batch never spans storeys
	var count := 0
	for s: Dictionary in SIGNS:
		var out: Vector3 = s.out
		var base := Storey.y(int(s.k))
		var at := Vector3(float(s.x), base + 2.86, float(s.z)) + out * 0.17
		var district := _district(int(s.k), GrandBankRooms.room_at(int(s.k), at.x + out.x * 0.6, at.z + out.z * 0.6))
		var band: Array = BANDS.get(district, BANDS.D5)
		var b := Basis(Vector3.UP, atan2(out.x, out.z))
		var parts: Dictionary = by_k.get_or_add(int(s.k), {})
		Arch.part(lvl, parts, Arch.mat(band[0], 0.6)).box(at, Vector3(1.9, 0.32, 0.03), b)
		Arch.part(lvl, parts, GBFurniture.material("brass")).box(at - out * 0.006, Vector3(1.98, 0.38, 0.02), b)
		var label := GBLandmarks.add_sign(lvl, s.text, at + out * 0.025, 0.0042, Color(0.97, 0.95, 0.88))
		label.name = "RoomSign"
		label.rotation.y = -atan2(out.x, out.z) if lvl.mirrored else atan2(out.x, out.z)
		label.double_sided = false
		label.outline_size = 4
		label.visibility_range_end = SIGN_RANGE
		label.set_meta("storey", int(s.k))
		count += 1
	for bd: Dictionary in BOARDS:
		var k := int(bd.k)
		var base := Storey.y(k)
		var at := Vector3(float(bd.x), base + 1.75, -32.0 - 0.17)
		var b := Basis(Vector3.UP, PI)  # faces the corridor (-z)
		var parts: Dictionary = by_k.get_or_add(k, {})
		Arch.part(lvl, parts, GBFurniture.material("dark")).box(at, Vector3(1.7, 1.1, 0.04), b)
		Arch.part(lvl, parts, GBFurniture.material("brass")).box(at + Vector3(0, 0, 0.006), Vector3(1.78, 1.18, 0.02), b)
		var lines: Array[String] = [I18n.t(YOU_ARE_HERE_TEXT)]
		for line: Dictionary in DIRECTORY[k]:
			lines.append(I18n.t(line.text))
		var label := GBLandmarks.add_sign(lvl, "\n".join(lines), at + Vector3(0, 0, -0.03), 0.0032, Color(0.97, 0.9, 0.7))
		label.name = "DirectoryBoard"
		label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED  # translated line by line above
		label.rotation.y = PI
		label.double_sided = false
		label.outline_size = 0
		label.line_spacing = 2.0
		label.visibility_range_end = SIGN_RANGE
		label.set_meta("storey", k)
		count += 1
	for k: int in by_k:
		for mi in Arch.emit(lvl, "SignBoard", by_k[k], false):  # i18n-ignore (node names)
			mi.set_meta("storey", k)
	return count


# --- Knock-over props -------------------------------------------------------------------------------

## The floor point (unmirrored) a PROPS row stands on. Pure.
static func prop_at(row: Array) -> Vector3:
	return Vector3(float(row[3]), Storey.y(int(row[0])) + float(row[6]), float(row[4]))


static func _props(lvl: GrandBankLevel) -> int:
	for row: Array in PROPS:
		var pk: Array = PROP_KINDS[row[2]]
		var p := lvl._add_prop(row[1], prop_at(row), pk[0], pk[1], deg_to_rad(float(row[5])))
		var mesh := p.get_node_or_null("Mesh") as MeshInstance3D
		if mesh != null:
			mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mesh.visibility_range_end = PROP_RANGE
		if str(pk[2]) != "":
			lvl._furnish(p, pk[2])
			var dress := p.get_node_or_null("Dress") as ObstacleDress
			if dress != null:
				dress.flatten = true  # the model baked into "Mesh" (K40)
	return PROPS.size()
