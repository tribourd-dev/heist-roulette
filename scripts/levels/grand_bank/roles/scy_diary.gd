extends RefCounted
## The secretary's room (SCY, executive floor; vault routes #479, spec section
## 3a): the president's diary, and his vault inspection.
##
## The inspection happens whether or not anyone read about it: at bank second
## AT[`inspection` choice] the booth guard holds the man-trap open for 60 s
## (ManTrap.hold_both, "inspection") and walks to the vault door to stand by
## for the president (an errand, GBErrands), his back to the man-trap. Once a
## heist; an alarm before it cancels it. Event `inspection {at}`.
##
## The diary (read 3 s) tells the crew when: note `inspection_time`, and the
## prep board shows "Inspection at 4:5x" (the level's "inspection_at" meta).

const STOREY_Y := 7.4
const READ_TIME := 3.0
## Bank seconds of the inspection, per `inspection` choice.
const AT: Array[float] = [300.0, 420.0, 540.0]
const LENGTH := 60.0
## Where the booth guard stands by: in front of the vault door, facing it.
const STAND_BY := Vector3(0, -7.4, -26.0)
## The diary on the filing cabinet's top (GBDressing: x 19.5, z -7.5).
const DIARY := Vector3(19.5, STOREY_Y + 1.35, -7.5)
const SIZE := Vector3(0.32, 0.08, 0.26)


## The host's clock-watcher for the inspection.
class Inspection:
	extends Node

	var lvl: GrandBankLevel
	var heist: Node
	## Bank second it's due.
	var at := 0.0
	## Host: done (or cancelled) this heist.
	var done := false

	func _ready() -> void:
		if heist != null:
			heist.heist_started.connect(reset)

	func reset() -> void:
		done = false

	func _physics_process(_delta: float) -> void:
		if heist != null and multiplayer.is_server() and heist.is_active():
			step()

	## Host: start the inspection if it's due (public for tests).
	func step() -> void:
		if done or lvl == null or lvl.clock == null:
			return
		if heist.is_alarm():
			done = true  # nobody inspects a vault during a robbery
			return
		if lvl.clock.bank_time() < at:
			return
		done = true
		print("[heist] the president's vault inspection (%s)" % BankClock.face(at))
		if lvl.man_trap != null:
			lvl.man_trap.hold_both("inspection", 0)
		var guard: Node3D = lvl.population.booth_guard if lvl.population != null else null
		if guard != null and lvl.errands != null:
			lvl.errands.send_one(guard, lvl._m(STAND_BY), LENGTH, "inspection")
		heist.heist_event.emit("inspection", {"at": at})


static func build(lvl: GrandBankLevel) -> void:
	var at := AT[lvl.choice("inspection", GBRoomRoles.CHOICES.inspection)]
	lvl.set_meta("inspection_at", at)  # for the prep board, on every peer
	var node := Inspection.new()
	node.name = "Inspection"
	node.lvl = lvl
	node.heist = lvl.heist
	node.at = at
	lvl.add_child(node, true)
	var s := GBRoomSpot.add(lvl, GBRoomSpot.new(), "scy_diary", "SCYDiary", DIARY, SIZE, Color(0.2, 0.25, 0.45))
	s.action_text = I18n.t("Read the president's diary")
	s.use_time = READ_TIME
	s.note_id = "inspection_time"
	s.after_text = I18n.t("Vault inspection at %s: it's in your notebook") % BankClock.face(at)
	GBRoomSpot.tag(s, I18n.t("DIARY"), 0.3, 18)


## The scripted route run (--dev-vault-route-run): read the president's diary.
static func drive(run, _step: Dictionary) -> void:
	await GBRoomSpot.drive_use(run, "scy_diary", "SCY")
