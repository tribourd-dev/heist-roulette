extends RefCounted
## The loans hall (LOA, ground floor; vault routes #476, spec section 3a):
## unmasked, sit down with the loan officer and talk your way into an approved
## application (hold E 8 s at his desk while he's there): key
## `appointment_slip`. With it, the safe-deposit clerk's appointment at the
## grille takes 3 s instead of 12 (AppointmentGrille.appointment_time). Once.
##
## Unmasked only (a masked player gets no offer), the officer at work (calm,
## not knocked out, tied or reporting) and within 4 m of his desk, no alarm.

const CHAT_TIME := 8.0
const OFFICER := "LoanOfficer"  # i18n-ignore (a node name: GBPopulation's roster)
const NEAR := 4.0
## The application forms on the loan officer's desk (GBDressing's first loan desk).
const FORMS := Vector3(-26.9, 0.84, -14.6)
const SIZE := Vector3(0.4, 0.12, 0.32)


## The officer's desk: a customer's offer, not a crook's.
class LoanDesk:
	extends GBRoomSpot

	## A customer can't act on obstacles (heist.can_act: masks off is casing);
	## a loan chat is the one thing a customer does here.
	func get_interaction(target: String, peer: int) -> Dictionary:
		if target != interact_id or heist == null or not heist.is_active() or not heist.is_unmasked(peer):
			return {}
		if searched:
			return _offer(peer)
		return _offer(peer) if chat_ok(peer) else {}

	## Can unmasked `peer` talk loans now?
	func chat_ok(peer: int) -> bool:
		if heist.is_alarm() or heist.is_cuffed(peer) or heist.is_nabbed(peer) or heist._is_tied(peer) or heist._is_held(peer):
			return false
		return officer_at_desk()

	## Is the loan officer at work, within NEAR of his desk?
	func officer_at_desk() -> bool:
		if lvl == null:
			return false
		for c in lvl.civilians:
			if is_instance_valid(c) and str(c.name) == OFFICER:
				if not c.cstate in [c.CState.IDLE, c.CState.WITNESS] or c.is_out() or c.is_restrained():
					return false
				var d: Vector3 = c.global_position - global_position
				return Storey.same(c.global_position, global_position) and Vector2(d.x, d.z).length() <= NEAR
		return false


static func build(lvl: GrandBankLevel) -> void:
	var s := GBRoomSpot.add(lvl, LoanDesk.new(), "loa_loan", "LOALoanDesk", FORMS, SIZE, Color(0.92, 0.9, 0.82))
	s.action_text = I18n.t("Talk the loan officer into approving a loan (keep your mask off)")
	s.use_time = CHAT_TIME
	s.key_id = "appointment_slip"
	s.after_text = I18n.t("Approved! Show the slip at the deposit grille")
	WorldSign.lying(s, "Heading", I18n.t("LOAN APPLICATIONS"), Vector3(0, SIZE.y / 2.0, 0), 0.0, 14)  # printed on the forms (i18n-ignore: node name)


## The scripted route run (--dev-vault-route-run): mask off, the loan officer
## at his desk, the chat, mask back on.
static func drive(run, _step: Dictionary) -> void:
	var lvl: GrandBankLevel = run._lvl()
	var heist: Node = lvl.heist
	var desk: Node3D = lvl.obstacles.get("loa_loan")
	for c in lvl.civilians:
		if is_instance_valid(c) and str(c.name) == OFFICER and desk != null:
			c.global_position = Vector3(desk.global_position.x, c.global_position.y, desk.global_position.z) + lvl._m(Vector3(2.0, 0, 0))
	heist.unmasked_ids = PackedInt32Array([1])
	await GBRoomSpot.drive_use(run, "loa_loan", "LOA")
	heist.unmasked_ids = PackedInt32Array()
