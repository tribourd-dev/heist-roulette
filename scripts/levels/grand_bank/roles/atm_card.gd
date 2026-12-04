extends RefCounted
## The ATM lobby (ATM, ground floor; vault routes #475, spec section 3a): thump
## the ATM (GBGags' "Thump the ATM") three times within 20 s and it spits out
## an engineer's maintenance card: key `engineer_card`, which opens both hoist
## gates (GBKeyLocks). After that the ATM is out of order (a notice on it) and
## the card is given once. Each thump is already a noise (GBGags), so a
## saboteur thumping it near the hall guard draws him.
##
## A host node listening to `atm_thumped`; no edit to gb_gags.gd.

const THUMPS := 3
const WINDOW := 20.0


## The listener and the "OUT OF ORDER" notice (synced `out_of_order`).
class Card:
	extends Node3D

	const NetUtil := preload("res://scripts/net_util.gd")

	var lvl: GrandBankLevel
	var heist: Node
	## Host: bank-clock times of the recent thumps.
	var thumps: Array[float] = []
	var notice: Label3D

	# Synced
	var out_of_order := false

	func _ready() -> void:
		NetUtil.add_sync(self, [".:out_of_order"])
		if heist != null:
			heist.heist_event.connect(on_event)
			heist.heist_started.connect(reset)

	## Host: a fresh heist.
	func reset() -> void:
		thumps.clear()
		out_of_order = false

	## Host: count the ATM's thumps; the third within WINDOW gives the card.
	func on_event(kind: String, data: Dictionary) -> void:
		if kind != "atm_thumped" or out_of_order or not multiplayer.is_server():
			return
		var now := now_s()
		thumps.append(now)
		thumps = thumps.filter(func(t: float) -> bool: return now - t <= WINDOW)
		if thumps.size() < THUMPS:
			return
		var by := int(data.get("by", 0))
		out_of_order = true
		thumps.clear()
		print("[keys] the ATM spat out an engineer's card")
		heist.heist_event.emit("atm_card", {"by": by})
		lvl.keyring.give("engineer_card", by)

	func now_s() -> float:
		return lvl.clock.elapsed if lvl != null and lvl.clock != null else Time.get_ticks_msec() / 1000.0

	func _process(_delta: float) -> void:
		if notice != null:
			notice.visible = out_of_order


static func build(lvl: GrandBankLevel) -> void:
	var card := Card.new()
	card.name = "ATMCard"
	card.lvl = lvl
	card.heist = lvl.heist
	lvl.add_child(card, true)
	var l := Label3D.new()
	l.name = "OutOfOrder"
	l.text = I18n.t("OUT OF ORDER")
	l.font_size = 26
	l.outline_size = 8
	l.modulate = Color(1, 0.35, 0.3)
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.position = lvl._m(GBGags.ATM + Vector3(0, 1.45, 0))
	l.visibility_range_end = 14.0
	l.visible = false
	card.add_child(l, true)
	card.notice = l


## The scripted route run (--dev-vault-route-run): thump the ATM three times.
static func drive(run, _step: Dictionary) -> void:
	var lvl: GrandBankLevel = run._lvl()
	var gags: Node = null
	for p in lvl.get_tree().get_nodes_in_group("interaction_providers"):
		if p is GBGags and lvl.is_ancestor_of(p):
			gags = p
	if gags == null:
		return
	run.teleport(lvl._m(GBGags.ATM + Vector3(0.9, 0, 0)))
	for i in THUMPS:
		await run._frames(3)
		gags.request_interact("atm")
