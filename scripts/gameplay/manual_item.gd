class_name ManualItem
extends "res://scripts/gameplay/carryable.gd"
## Heisting for Dummies (vault routes, #469; spec section 6): a chunky yellow
## paperback with the chosen route in it, step by step. One per heist, on the
## tool rack in its own slot after the tools, only on a level with routes into
## the vault (Level.vault_routes(): the Grand Bank).
##
## It costs a hand: it's a carryable, so whoever holds it carries no tool and
## no loot (heist.gd's one-item rule); handing it over, throwing and dropping
## are every item's. Hold the aim button while holding it to read it: both
## hands, so no interact, throw, fire or takedown, READ_SPEED walking and no
## sprint (player.gd); the page shows on the reader's screen only (ManualView).
## Bonked, punched, knocked down, caught or tased, the book shuts and drops.
## 1 kg, no value, never secured, never slows you.
##
## Host-authoritative: `reading` is synced and only the host sets it.

const CHAPTERS: Array[String] = [
	"Heisting for Dummies: The Complete Fictional Guide",
	"Chapter 1: Getting In (Through the Door Is Fine)",
	"Chapter 2: Staff Only, and Other Suggestions",
	"Chapter 3: Gates, and Why They Are Locked",
	"Chapter 4: Time Is a Lock",
	"Chapter 5: Two Doors, One of You",
	"Chapter 6: The Big Round Door",
	"Chapter 7: Gold Is Heavy, Lift With Your Knees",
	"Chapter 8: Leaving (The Important Part)",
	"Over zero copies sold!",
]
const READ_SPEED := 0.6
## The heist node's meta holding its manual (place()).
const META := "manual_item"
const TITLE_TEXT := "HEISTING FOR DUMMIES"
const PICK_TEXT := "Pick up Heisting for Dummies"
const SIZE := Vector3(0.22, 0.05, 0.28)
const YELLOW := Color(0.98, 0.83, 0.12)
const BLACK := Color(0.08, 0.08, 0.08)

var item_kind := "manual"

# Synced
var reading := false

## Local: the last read request this peer sent (no spamming the host).
var _asked := false


func extra_sync() -> Array[String]:
	return [".:reading"]


func describe() -> String:
	return "manual"


func pickup_prompt() -> String:
	return tr(PICK_TEXT)


func body_mass() -> float:
	return 1.0


func body_size() -> Vector3:
	return SIZE


func reset() -> void:
	super()
	reading = false
	_asked = false


## A yellow box with a black band and the title (placeholder: docs/ASSET_MANIFEST.md).
func _build_visual() -> void:
	for part: Array in [[SIZE, YELLOW, Vector3.ZERO], [Vector3(SIZE.x + 0.004, SIZE.y + 0.004, 0.07), BLACK, Vector3(0, 0, 0.06)]]:
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = part[0]
		var mat := StandardMaterial3D.new()
		mat.albedo_color = part[1]
		bm.material = mat
		mi.mesh = bm
		mi.position = part[2]
		add_child(mi)
	var title := Label3D.new()
	title.name = "Title"
	title.text = tr(TITLE_TEXT)
	title.font_size = 18
	title.pixel_size = 0.0008
	title.outline_size = 0
	title.modulate = BLACK
	title.position = Vector3(0, SIZE.y / 2.0 + 0.002, -0.05)
	title.rotation.x = -PI / 2.0
	add_child(title)


# --- Every peer ------------------------------------------------------------------------------

## The heist's manual, or null (a level without routes).
static func of(h: Node) -> ManualItem:
	if h == null:
		return null
	var m = h.get_meta(META) if h.has_meta(META) else null  # cached by place(): spot_factor asks for every guard and player
	return m if m != null and is_instance_valid(m) and not m.is_queued_for_deletion() else null


## The peer reading the manual now, 0 for nobody.
static func reader_of(h: Node) -> int:
	var m := of(h)
	return m.carried_by if m != null and m.reading and m.carried_by != 0 else 0


static func reading_by(h: Node, peer: int) -> bool:
	return peer != 0 and reader_of(h) == peer


## player.gd, on the holder's machine: ask the host to open or shut the book
## (holding the aim button). Only when it changes.
static func want_read(h: Node, peer: int, on: bool) -> void:
	var m := of(h)
	if m == null or m.carried_by != peer:
		return
	if on == m.reading:
		m._asked = on  # the host agrees: nothing to ask
		return
	if on == m._asked:
		return  # asked already, waiting for the host
	m._asked = on
	m.request_read.rpc_id(1, on)


## heist.gd's one line on every level load: the rack's manual on a level with
## routes, none elsewhere. Every peer builds the same node.
static func place(h: Node) -> void:
	var old := of(h)
	if old != null:
		h._items.erase(old)
		if old.get_parent() != null:
			old.get_parent().remove_child(old)
		old.queue_free()
	if h.has_meta(META):
		h.remove_meta(META)
	var lvl = h.get("level")
	if lvl == null or not lvl.has_method("vault_routes") or lvl.vault_routes().is_empty():
		return
	var m := ManualItem.new()
	m.name = "Manual"
	m.heist = h
	m.position = h.rack_slot(h.VAN_TOOLS.size())
	lvl.add_child(m)  # in the level: its sync waits until a client has built it (heist._level_syncs)
	h._items.append(m)
	ManualWatch.ensure(h)  # guards and the manual (#470)
	for n: Node in [m, ManualWatch.of(h)]:
		_hide_syncs(n)
	h.set_meta(META, m)


## Made after heist.gd hid the level's synchronizers: hide these too, until each
## client says it has built the level (heist._level_built shows them per peer).
static func _hide_syncs(n: Node) -> void:
	for c in n.get_children():
		if c is MultiplayerSynchronizer:
			(c as MultiplayerSynchronizer).public_visibility = false


# --- Host -----------------------------------------------------------------------------------

@rpc("any_peer", "call_local", "reliable")
func request_read(on: bool) -> void:
	if not multiplayer.is_server():
		return
	var sender := multiplayer.get_remote_sender_id()
	if sender == 0:
		sender = multiplayer.get_unique_id()
	set_reading(sender, on)


## Host: `peer` opens (true) or shuts the book they hold.
func set_reading(peer: int, on: bool) -> void:
	if not multiplayer.is_server() or peer != carried_by or carried_by == 0:
		return
	if on and not hands_free(peer):
		return
	if reading != on:
		reading = on
		heist.heist_event.emit("manual_read" if on else "manual_shut", {"by": peer})


func _physics_process(delta: float) -> void:
	super(delta)
	if not multiplayer.is_server() or heist == null:
		return
	if carried_by != 0 and heist.get_player(carried_by) == null:
		carried_by = 0  # the holder left the game: it drops where it was
	if reading and carried_by == 0:
		reading = false
	elif reading and not hands_free(carried_by):
		shut_and_drop()


## Free to read: acting freely, or unmasked (a customer may read; it's
## trespassing, ManualWatch) but not caught, tied, held, punched or nabbed.
func hands_free(peer: int) -> bool:
	if heist == null:
		return false
	if heist.can_act(peer):
		return true
	var punches = heist.get_punches() if heist.has_method("get_punches") else null
	if punches != null and (punches.is_staggered(peer) or punches.is_knocked_out(peer)):
		return false
	return heist.is_unmasked(peer) and not heist.is_cuffed(peer) and not heist._is_tied(peer) and not heist._is_held(peer) 		and not heist.is_nabbed(peer)


## Host: a hit (punched, knocked down, caught, tased) shuts the book and drops it.
func shut_and_drop() -> void:
	var by := carried_by
	reading = false
	if by != 0:
		heist.drop_item_of(by)
		heist.heist_event.emit("manual_shut", {"by": by})
