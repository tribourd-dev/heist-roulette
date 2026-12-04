class_name RouteBoard
extends Node
## The van's route board (vault routes, #466; spec section 5): on a level with
## routes into the vault (Level.vault_routes(), the Grand Bank), three cards
## hang across the cargo just inside the open rear, one per route: its name,
## its style, its step count and its numbered steps. The steps are readable
## only while the crew is still at the van (STAGING); from casing on the cards
## show their backs ("Memorised it? Good.") and the chosen one its stamp.
##
## Everyone in the crew presses E on a card to vote (one vote each, it moves).
## The host presses E on the card they voted for to lock it in (hold 1 s):
## "THIS ONE". If nobody locked one, the heist starting (the van's arrival)
## locks the most-voted card; a tie goes to the host's vote, then card 1.
## Play again on the same layout keeps the choice; a new layout clears it.
##
## Host-authoritative; `votes` (peer -> card) and `chosen` (-1 until locked)
## are synced, so a late joiner sees the chosen card (spectators never vote).
## An interaction provider; a child of heist.gd beside Planning.

signal route_chosen(index: int)

const NetUtil := preload("res://scripts/net_util.gd")
const HeistScript := preload("res://scripts/gameplay/heist.gd")
const LOCK_TIME := 1.0
const REFRESH_HZ := 4.0
## Where the cards hang (heist space): across the cargo, just inside the open
## rear, facing the rear (read walking in). The cargo's walls are taken: the
## hired-help board, the radio and the tool rack (docs/DECISIONS.md).
const CARD_Z := DispatchVan.REAR_Z + 0.55
const CARD_Y := 2.25
const CARD_SIZE := Vector2(1.22, 0.8)
const CARD_X: Array[float] = [-1.3, 0.0, 1.3]
const TEXT_SIZE := Vector2(1.14, 0.7)
const BACK_TEXT := "Memorised it? Good."
const STAMP_TEXT := "THIS ONE"
const STYLE_NAMES := {"social": {"name": "social"}, "quiet": {"name": "stealth and tools"}, "loud": {"name": "loud and goofy"}}

var heist: Node

# Synced
var votes := {}
var chosen := -1

var _cards: Array[Node3D] = []
var _labels: Array[Label3D] = []
var _build := ""
var _shown := ""
var _acc := 0.0


## heist.gd's one line: a route board beside the planning board.
static func attach(h: Node) -> RouteBoard:
	var b := RouteBoard.new()
	b.name = "RouteBoard"
	b.heist = h
	h.add_child(b)
	return b


func _ready() -> void:
	add_to_group("interaction_providers")
	NetUtil.add_sync(self, [".:votes", ".:chosen"])
	for i in 3:
		_add_card(i)
	if heist != null and heist.has_signal("heist_started"):
		heist.heist_started.connect(on_departure)


## The routes on offer ([] off the Grand Bank: no board).
func routes() -> Array[Dictionary]:
	var lvl = heist.get("level") if heist != null else null
	return lvl.vault_routes() if lvl != null and lvl.has_method("vault_routes") else ([] as Array[Dictionary])


func enabled() -> bool:
	return routes().size() == 3


## The locked route, or {} (none locked yet, or no board here).
func chosen_route() -> Dictionary:
	var rs := routes()
	return rs[chosen] if chosen >= 0 and chosen < rs.size() else {}


## Most votes wins; a tie goes to the host's vote if it's among the tied, then
## the lowest card; no votes at all: card 0. Pure.
static func decide(v: Dictionary, host_vote: int) -> int:
	var counts := [0, 0, 0]
	for p in v:
		var c := int(v[p])
		if c >= 0 and c < 3:
			counts[c] += 1
	var best: int = counts.max()
	if best == 0:
		return 0
	var tied: Array[int] = []
	for i in 3:
		if counts[i] == best:
			tied.append(i)
	if host_vote in tied:
		return host_vote
	return tied[0]


# --- Host --------------------------------------------------------------------------------

## Host: `peer` votes for `card` (moves their vote).
func vote(peer: int, card: int) -> void:
	if not multiplayer.is_server() or not _open() or card < 0 or card > 2:
		return
	_forget_stale()
	var v := votes.duplicate()
	v[peer] = card
	votes = v
	heist.heist_event.emit("route_voted", {"by": peer, "card": card})


## Host: lock `card` in (the host's hold, or the departure).
func lock(card: int, by := 1) -> void:
	if not multiplayer.is_server() or not enabled() or chosen >= 0 or card < 0 or card > 2:
		return
	_forget_stale()
	chosen = card
	_build = _build_key()
	print("[route] the crew goes with %s" % routes()[card].name)
	heist.heist_event.emit("route_chosen", {"by": by, "card": card, "route": routes()[card].id})
	route_chosen.emit(card)


## Host: the van has arrived (the heist starts): nothing locked, the votes decide.
func on_departure() -> void:
	if not multiplayer.is_server() or not enabled():
		return
	_forget_stale()
	if chosen < 0:
		lock(decide(votes, int(votes.get(1, -1))), 0)


## Votes and locks only at the van, before the route is locked.
func _open() -> bool:
	return heist != null and heist.is_staging() and enabled() and chosen < 0


func _build_key() -> String:
	return "%s/%d" % [heist.level_id, int(heist.layout_seed)] if heist != null else ""


## A new layout (or target) clears the choice and the votes; Play again on the
## same layout keeps them.
func _forget_stale() -> void:
	if not multiplayer.is_server() or heist == null:
		return
	var key := _build_key()
	if _build != key:
		if _build != "" and (chosen >= 0 or not votes.is_empty()):
			chosen = -1
			votes = {}
		_build = key


# --- Interaction provider ----------------------------------------------------------------

func get_interaction(target: String, peer: int) -> Dictionary:
	if not target.begins_with("route_card_") or not _open():
		return {}
	if heist.get_player(peer) == null:
		return {}  # a spectator: no vote
	var card := target.substr(11).to_int()
	var name_text: String = I18n.t(routes()[card].name)
	if peer == 1 and int(votes.get(1, -1)) == card:
		return {"prompt": I18n.t("Lock in %s") % name_text, "time": LOCK_TIME}
	if int(votes.get(peer, -1)) == card:
		return {"prompt": I18n.t("You voted for %s") % name_text, "time": 0.0, "info_only": true}
	return {"prompt": I18n.t("Vote for %s") % name_text, "time": 0.0}


@rpc("any_peer", "call_local", "reliable")
func request_interact(target: String) -> void:
	if not multiplayer.is_server():
		return
	var sender := multiplayer.get_remote_sender_id()
	if sender == 0:
		sender = multiplayer.get_unique_id()
	var info := get_interaction(target, sender)
	if info.is_empty() or info.get("info_only", false):
		return
	if not heist.hold_ok(sender, target, float(info.get("time", 0.0))):
		return
	var card := target.substr(11).to_int()
	if sender == 1 and int(votes.get(1, -1)) == card:
		lock(card, sender)
	else:
		vote(sender, card)


# --- The cards ---------------------------------------------------------------------------

func _add_card(i: int) -> void:
	var card := Node3D.new()
	card.name = "RouteCard%d" % i
	card.position = Vector3(CARD_X[i], CARD_Y, CARD_Z)
	add_child(card)
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(CARD_SIZE.x, CARD_SIZE.y, 0.02)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = DispatchVan.IVORY
	bm.material = mat
	mi.mesh = bm
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	card.add_child(mi)
	var area := Area3D.new()
	area.name = "Hit"
	area.collision_layer = 4
	area.collision_mask = 0
	area.set_meta("interact_id", "route_card_%d" % i)
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(CARD_SIZE.x, CARD_SIZE.y, 0.1)
	shape.shape = box
	area.add_child(shape)
	card.add_child(area)
	var label := Label3D.new()
	label.name = "Text"
	label.font_size = 22
	label.outline_size = 0
	label.modulate = DispatchVan.DARK
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	label.position = Vector3(0, 0, -0.015)
	label.rotation.y = PI  # faces the rear: read walking in
	label.double_sided = false
	card.add_child(label)
	_cards.append(card)
	_labels.append(label)


## What card `i` says now (its front while at the van, its back after). Every peer.
func card_text(i: int) -> String:
	var rs := routes()
	if i >= rs.size():
		return ""
	var r: Dictionary = rs[i]
	var stamp := ("  [%s]" % I18n.t(STAMP_TEXT)) if chosen == i else ""
	var pips := ""
	for p in votes:
		if int(votes[p]) == i:
			pips += "●"  # i18n-ignore (a vote pip)
	var head := "%d. %s (%s)%s %s" % [i + 1, I18n.t(r.name), I18n.t(STYLE_NAMES.get(r.style, {"name": r.style}).name), stamp, pips]
	if not lists_steps():
		return "%s\n\n%s" % [head, I18n.t(BACK_TEXT)]
	var lines: Array[String] = [head, I18n.t("%d steps") % r.steps.size()]
	var n := 1
	for s: Dictionary in r.steps:
		lines.append("%d. %s" % [n, I18n.t(s.short)])
		n += 1
	return "\n".join(lines)


## Are the step lists showing? Only at the van, before the heist.
func lists_steps() -> bool:
	return heist != null and heist.is_staging()


func _process(delta: float) -> void:
	_acc += delta
	if _acc < 1.0 / REFRESH_HZ:
		return  # the cards change rarely: a vote, a lock, the arrival
	_acc = 0.0
	if heist != null and multiplayer.has_multiplayer_peer() and multiplayer.is_server():
		_forget_stale()  # a new layout: the old stamp goes
	var on := enabled()
	for c in _cards:
		c.visible = on
	if not on:
		return
	var key := "%s|%s|%s|%s" % [lists_steps(), chosen, votes, _build_key()]
	if key == _shown:
		return
	_shown = key
	for i in 3:
		_labels[i].text = card_text(i)
		HeistScript.fit_brief_board(_labels[i], TEXT_SIZE)
