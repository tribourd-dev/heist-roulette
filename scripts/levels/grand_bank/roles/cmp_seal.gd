extends RefCounted
## The company secretary (CMP, executive floor; vault routes #480, spec
## section 3a): the company seal on his desk. With the president's diary note
## (`inspection_time`, scy_diary.gd), stamp an inspection order (hold E 4 s):
## key `inspection_order`, which cycles the man-trap like a badge, any time. A
## second badge-like pass: redundancy, not a new rule.

const STAMP_TIME := 4.0
## On the company secretary's desk (GBDressing's exec desk at x 4, z -43).
const SEAL := Vector3(4.6, 7.4 + 0.87, -43.3)
const SIZE := Vector3(0.22, 0.14, 0.22)


## The seal: nothing to stamp without the diary's note.
class Seal:
	extends GBRoomSpot

	func _offer(peer: int) -> Dictionary:
		if not searched and lvl != null and not lvl.keyring.has_note("inspection_time"):
			return {"prompt": I18n.t("Stamp what? You need the president's diary note"), "time": 0.0, "info_only": true}
		return super._offer(peer)

	func _use(peer: int) -> void:
		if lvl != null and lvl.keyring.has_note("inspection_time"):
			super._use(peer)


static func build(lvl: GrandBankLevel) -> void:
	var s := GBRoomSpot.add(lvl, Seal.new(), "cmp_seal", "CMPSeal", SEAL, SIZE, Color(0.6, 0.1, 0.12))
	s.action_text = I18n.t("Stamp an inspection order with the company seal")
	s.use_time = STAMP_TIME
	s.key_id = "inspection_order"
	s.after_text = I18n.t("Stamped: the inspection order is on your keyring")
	GBRoomSpot.tag(s, I18n.t("SEAL"), 0.3, 18)


## The scripted route run (--dev-vault-route-run): the president's diary first
## if the crew hasn't read it, then the seal.
static func drive(run, _step: Dictionary) -> void:
	var lvl: GrandBankLevel = run._lvl()
	if not lvl.keyring.has_note("inspection_time"):
		await GBRoomSpot.drive_use(run, "scy_diary", "SCY")
	await GBRoomSpot.drive_use(run, "cmp_seal", "CMP")
