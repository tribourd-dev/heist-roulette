class_name GBExtras
extends RefCounted
## Small things stage 2b left for stage 3 (#353): the bank's name on the frieze
## over the portico, an armoured truck and pallets in the Bullion Yard, and
## Pigeon Court's pigeons (GBPigeons). Placeholders: the lettering, the truck
## and the flock are in docs/ASSET_MANIFEST.md.

## The bank's name (fictional), on the frieze over the portico (translated).
const NAME_TEXT := "THE PROSPEROUS &\nUNASSAILABLE BANK"
## The frieze's front face is at z 3.6 (GBSilhouette), 16.6 x 0.5 m; the columns stand
## 0.3 m proud of it, so the letters go on their front line.
const FRIEZE_AT := Vector3(0, 7.12, 3.93)  # in front of the giant order's shafts
## The yard (unmirrored): the truck along the railing, clear of the carriage
## gateway (z -39..-33) and the roller door; pallets by the gateway.
const TRUCK := {"at": Vector3(25.6, 1.3, -44.2), "size": Vector3(2.3, 2.6, 5.6)}
const PALLETS := [[Vector3(25.0, 0.5, -40.6), Vector3(1.2, 1.0, 1.0)], [Vector3(26.4, 0.35, -40.6), Vector3(1.2, 0.7, 1.0)]]
const C_TRUCK := Color(0.3, 0.36, 0.3)
const C_PALLET := Color(0.55, 0.42, 0.25)


static func build(lvl: GrandBankLevel) -> void:
	_frieze(lvl)
	_yard(lvl)
	var p := GBPigeons.new()
	p.name = "Pigeons"
	p.heist = lvl.heist
	p.mirrored = lvl.mirrored
	lvl.add_child(p, true)
	lvl.pigeons = p


## The name in bronze letters across the frieze, facing the street.
static func _frieze(lvl: Level) -> void:
	if lvl.has_node("FriezeName"):
		return  # the texture pack's gold lettering on jade names it (GBLandmarks; the owner's choice, 2026-12-02)
	var l := Label3D.new()
	l.name = "FriezeName"
	l.text = I18n.t(NAME_TEXT)
	l.font_size = 72
	l.pixel_size = 0.0029  # two lines: fits between the middle columns
	l.line_spacing = -6.0
	l.outline_size = 0
	l.modulate = Color(0.42, 0.3, 0.14)
	l.double_sided = false
	l.position = lvl._m(FRIEZE_AT)
	l.set_meta("storey", 1)
	lvl.add_child(l, true)


## The truck and pallets in the Bullion Yard: solid, cover in the loud way in.
static func _yard(lvl: Level) -> void:
	var body := StaticBody3D.new()
	body.name = "YardClutter"
	lvl._nav.add_child(body, true)
	GBShell._k = 0
	GBShell.add_box(lvl, body, TRUCK.at, TRUCK.size, C_TRUCK)
	GBShell.add_box(lvl, body, TRUCK.at + Vector3(0, 0.25, -3.1), Vector3(2.2, 2.0, 0.6), Color(0.22, 0.25, 0.22))  # the cab's nose
	for pl: Array in PALLETS:
		GBShell.add_box(lvl, body, pl[0], pl[1], C_PALLET)
