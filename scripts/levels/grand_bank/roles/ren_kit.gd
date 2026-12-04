class_name GBRenKit
extends RefCounted
## The builders' kit (vault routes, #505; spec section 3c, REN): the builders
## left a thermal drill and a thermal charge in tonight's wing under renovation
## (GBVariants' `reno` choice): the first floor's north-west wing, the
## vice-presidents' offices or the deposit hall. They are the van's tool kinds
## (GBSiteTool), so the drill works on the vault's thermal lock and the drill
## walls, and the charge on the time-lock gate, like the van's own.

## Per wing: [the room it lies in, its storey, the drill's floor point, the charge's] (unmirrored).
const KIT := {
	"north_west": ["REN", 1, Vector3(-22.5, 3.7, -42), Vector3(-21.5, 3.7, -42)],
	"vice_presidents": ["VPO", 2, Vector3(17.6, 7.4, -33.5), Vector3(18.6, 7.4, -33.5)],
	"deposit_hall": ["SDH", -1, Vector3(21.5, -3.7, -20.5), Vector3(22.5, -3.7, -20.5)],
}


## Tonight's wing (the same pick GBVariants makes; it builds after the rooms).
static func wing(lvl: Level) -> String:
	return GBVariants.RENO_WINGS[lvl.choice("reno", GBVariants.RENO_WINGS.size())]


static func build(lvl: GrandBankLevel) -> void:
	var k: Array = KIT[wing(lvl)]
	GBSiteTool.place(lvl, "drill", "BuildersDrill", k[2])
	GBSiteTool.place(lvl, "thermal_charge", "BuildersCharge", k[3])
	# A dust sheet under them (drawn).
	var parts := {}
	var sheet := Arch.part(lvl, parts, Arch.mat(Color(0.82, 0.8, 0.74), 0.95))
	var mid: Vector3 = (k[2] + k[3]) / 2.0
	sheet.box(mid + Vector3(0, 0.01, 0), Vector3(2.2, 0.01, 1.3))
	for mi in Arch.emit(lvl, "BuildersDustSheet", parts, false):  # i18n-ignore (node names)
		mi.set_meta("storey", int(k[1]))


## --dev-vault-route-run (the REN step): fetch the builders' drill from tonight's wing.
static func drive(run, _step: Dictionary) -> void:
	await GBSiteTool.take_for_run(run, "BuildersDrill")
	# The step is done by standing in REN (GBVaultRoutes' "zone"), even when
	# tonight's renovation is another wing.
	run.teleport(GBRoomRoles.spot(run._lvl(), "REN"))
	await run._frames(2)
