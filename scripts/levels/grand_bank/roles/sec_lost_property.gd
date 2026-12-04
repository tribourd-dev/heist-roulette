class_name GBSecLostProperty
extends RefCounted
## The security lobby's lost property (vault routes, #504; spec section 3c,
## SEC): a confiscation tray on a stand at the room's spot
## (GBRoomRoles.spot(lvl, "SEC")) holds one tool by the `lost_property` choice:
## lockpicks, bolt cutters or a jammer. Taking it is a 1 s hold. It's also
## where guards hand in a confiscated manual (the framework puts it on
## surface()). The stand is drawn, not solid: it stands on the staff's way in.

## The tray's top, over the room's spot.
const TRAY_H := 0.95
const TAKE_TIME := 1.0
## `lost_property` option -> the tool on the tray.
const TOOLS: Array[String] = ["lockpicks", "bolt_cutters", "jammer"]
## The board over the tray (a translation key: the Label3D translates it).
const SIGN_TEXT := "LOST PROPERTY"


## The tool tonight's tray holds (the layout's `lost_property` choice).
static func tool_for(lvl: Level) -> String:
	return TOOLS[lvl.choice("lost_property", GBRoomRoles.CHOICES.lost_property)]


## The tray's surface point (mirrored): the room's spot, TRAY_H up.
static func surface(lvl: Level) -> Vector3:
	return GBRoomRoles.spot(lvl, "SEC") + Vector3(0, TRAY_H, 0)


static func build(lvl: GrandBankLevel) -> void:
	var at: Vector3 = GBRoomRoles.ROWS.SEC.spot
	GBSiteTool.place(lvl, tool_for(lvl), "LostProperty", at, TRAY_H, TAKE_TIME)
	var parts := {}
	var steel := Arch.part(lvl, parts, Arch.mat(Color(0.32, 0.33, 0.35), 0.5, 0.6))
	var tray := Arch.part(lvl, parts, Arch.mat(Color(0.55, 0.45, 0.25), 0.7))
	steel.cylinder(at, 0.05, 0.05, TRAY_H - 0.03, 8)
	steel.cylinder(at, 0.22, 0.22, 0.03, 12)
	tray.box(at + Vector3(0, TRAY_H - 0.02, 0), Vector3(0.6, 0.04, 0.42))
	for s in [-1.0, 1.0]:
		tray.box(at + Vector3(s * 0.29, TRAY_H + 0.02, 0), Vector3(0.02, 0.06, 0.42))
		tray.box(at + Vector3(0, TRAY_H + 0.02, s * 0.2), Vector3(0.6, 0.06, 0.02))
	for mi in Arch.emit(lvl, "LostPropertyTray", parts, true):  # i18n-ignore (node names)
		mi.set_meta("storey", 0)
	# A card on a stalk from the tray's rim (#574: it used to float over it).
	WorldSign.standing(lvl, "LostPropertySign", SIGN_TEXT, lvl._m(at) + Vector3(0, TRAY_H + 0.3, 0), lvl._m(at).y + TRAY_H + 0.05, 0.0,
		30, Color(0.15, 0.12, 0.08), Color(0.95, 0.9, 0.7), 0.003)


## --dev-vault-route-run (a SEC step): take what's on the tray.
static func drive(run, _step: Dictionary) -> void:
	await GBSiteTool.take_for_run(run, "LostProperty")
