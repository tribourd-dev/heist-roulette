extends RefCounted
## The vice-presidents' offices (VPO, executive floor; vault routes #471, spec
## section 3a): three desk drawers, and in two of them (the `digits` seed
## choice says which desk is the empty one) a sticky note with a digit of the
## vault's combination: notes `digit_1` and `digit_2`. 2 s each, a drawer
## squeak of 3 m. The third digit is on the Founder's plaque (pvu_plaque.gd).
##
## Only the "dial" lock has a combination: on a thermal or keys night the
## notes say "Wrong vault, wrong night" and give nothing. Each known digit
## pre-sets one of the dial's tumblers (VaultDial.tumblers_needed).

const STOREY_Y := 7.4
const USE_TIME := 2.0
const SQUEAK := 3.0
## The drawers (unmirrored box centres): beside the two VP desks (GBDressing)
## and a filing pedestal by the far wall.
const DRAWERS: Array[Vector3] = [Vector3(16.05, STOREY_Y + 0.3, -37.0), Vector3(16.05, STOREY_Y + 0.3, -30.0),
	Vector3(15.0, STOREY_Y + 0.3, -43.4)]
const SIZE := Vector3(0.45, 0.6, 0.5)


static func build(lvl: GrandBankLevel) -> void:
	var empty := lvl.choice("digits", GBRoomRoles.CHOICES.digits)
	var dial := GBRoomRoles.available(lvl, "VPO")
	var digit := 1
	for i in DRAWERS.size():
		var s := GBRoomSpot.add(lvl, GBRoomSpot.new(), "vpo_drawer_%d" % (i + 1), "VPODrawer%d" % (i + 1), DRAWERS[i], SIZE,
			Color(0.42, 0.28, 0.18))
		s.action_text = I18n.t("Search the desk drawer")
		s.use_time = USE_TIME
		s.noise = SQUEAK
		if i == empty:
			s.after_text = I18n.t("Paperclips. Hundreds of paperclips.")
			continue
		s.note_id = "digit_%d" % digit
		digit += 1
		if dial:
			s.after_text = I18n.t("Empty: the sticky note is in your notebook")
		else:
			s.dud = true
			s.after_text = I18n.t("Wrong vault, wrong night")


## The scripted route run (--dev-vault-route-run): search the drawers until the step's digit is noted.
static func drive(run, step: Dictionary) -> void:
	var lvl: GrandBankLevel = run._lvl()
	for i in DRAWERS.size():
		if lvl.keyring.has_note(str(step.done.get("id", "digit_1"))):
			return
		await GBRoomSpot.drive_use(run, "vpo_drawer_%d" % (i + 1), "VPO")
