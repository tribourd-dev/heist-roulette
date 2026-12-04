extends RefCounted
## The cash office (CSH, ground floor; vault routes #473, spec section 3a): the
## cash officer's desk diary has the time-lock's override code in the back.
## Read it (2 s): note `timelock_code`. With it, the time-lock controller in the
## server room opens the gate with no laptop (hold E 6 s, silent: GBTerminal's
## `note_id`). Layer 3's social answer.

const READ_TIME := 2.0
## The diary lying on the cash officer's desk (GBDressing's west desk).
const DIARY := Vector3(-4.2, 0.83, -30.95)
const SIZE := Vector3(0.35, 0.1, 0.28)


static func build(lvl: GrandBankLevel) -> void:
	var s := GBRoomSpot.add(lvl, GBRoomSpot.new(), "csh_diary", "CSHDiary", DIARY, SIZE, Color(0.55, 0.12, 0.12))
	s.action_text = I18n.t("Read the cash officer's desk diary")
	s.use_time = READ_TIME
	s.note_id = "timelock_code"
	s.after_text = I18n.t("The override code is in your notebook")
	GBRoomSpot.tag(s, I18n.t("DIARY"), 0.35, 20)
	var term := lvl.obstacles.get("timelock_controller") as GBTerminal
	if term != null:
		term.keyring = lvl.keyring
		term.note_id = "timelock_code"
		term.note_text = I18n.t("Key in the override code: open the gate")


## The scripted route run (--dev-vault-route-run): read the diary.
static func drive(run, _step: Dictionary) -> void:
	await GBRoomSpot.drive_use(run, "csh_diary", "CSH")
