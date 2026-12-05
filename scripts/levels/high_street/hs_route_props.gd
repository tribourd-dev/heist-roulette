class_name HSRouteProps
extends RefCounted
## The things on High Street's vault routes (#610-#613) that no layer of the
## vault puts there (HSLayers, HSLoot), and what makes The Customer a customer's
## route (#611): the staff rota on a table in the café next door; the errands a
## customer runs unmasked (Obstacle.casual: the badge hook, the safe book, the
## security console); the head teller who lets the new starter on the rota
## through her gate, and the branch manager who walks a badge-wearer from head
## office down to the vault (Teller.trusts). Every position is unmirrored;
## Level._add_scripted_obstacle mirrors it.

## The staff rota, left on a café table by the bank's staff on their break (CAF,
## the east wall, clear of the walk to the kitchen): who's new this week.
const STAFF_ROTA := Vector3(-23, 0.4, -2.5)
## What a customer may do unmasked on the way (Obstacle.casual).
const CASUAL: Array[String] = ["staff_rota", "badge_hook", "safe_book", "security_console"]
## The keyholders who trust a customer, and what they trust (Teller.trusts).
const TRUSTING := {
	"HeadTeller": {"trusts": "staff_rota", "prompt": "Tell the head teller you're the new starter on the rota"},
	"BranchManager": {"trusts": "staff_badge", "prompt": "Show the branch manager your badge: head office sent you"},
}
const C_PAPER := Color(0.92, 0.9, 0.8)


static func build(lvl: HighStreetLevel) -> void:
	var rota := HSNoteSpot.new()
	rota.keyring = lvl.keyring
	rota.note_id = "staff_rota"
	rota.use_time = 2.0
	rota.action_text = I18n.t("Read the bank's staff rota")
	rota.after_text = I18n.t("The staff rota: there's a new starter at the tellers' this week")
	lvl._add_scripted_obstacle(rota, "staff_rota", "StaffRota", STAFF_ROTA, Vector3(0.8, 0.8, 0.8), C_PAPER)
	for id: String in CASUAL:
		var o = lvl.obstacles.get(id)
		if is_instance_valid(o):
			o.casual = true
	for c in lvl.get_children():
		if TRUSTING.has(str(c.name)) and c is Teller:
			c.trusts = TRUSTING[str(c.name)].trusts
			c.trust_text = TRUSTING[str(c.name)].prompt
			c.keyring = lvl.keyring
