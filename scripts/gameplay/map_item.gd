class_name MapItem
extends "res://scripts/gameplay/carryable.gd"
## A map of the building you can carry (#575): a folded floor plan of the
## Grand Bank on the van's tool rack, beside Heisting for Dummies. It takes the
## hand like any item (heist.gd's one-item rule; hand it over, throw it, drop
## it). Hold the aim button while holding it to unfold it: the plan of the
## floor you're on shows on your screen only (MapView), every room outlined and
## named, YOU ARE HERE with your facing, the crew as dots. Both hands, so no
## interact, throw, fire or takedown and a slow walk, as with the manual
## (player.gd). Bonked, punched, caught or tased, it folds and drops.
##
## Unlike the manual it's no secret: tourists carry maps, so guards ignore it.
## Only on a level with a room plan (Level.room_table(), #606). 0.3 kg, no value.
##
## Host-authoritative: `reading` is synced and only the host sets it.

const READ_SPEED := 0.6
## The heist node's meta holding its map (place()).
const META := "map_item"
const PICK_TEXT := "Pick up the map of the bank"
const SIZE := Vector3(0.24, 0.03, 0.17)
const PAPER := Color(0.93, 0.9, 0.8)
const BLUE := Color(0.2, 0.36, 0.62)
## Beside the manual on the rack: the manual has the last slot, the map lies
## in front of it (toward the van's side door), clear of the slot before.
const RACK_OFFSET := Vector3(0, 0, -0.36)

var item_kind := "map"

# Synced
var reading := false

## Local: the last read request this peer sent (no spamming the host).
var _asked := false


func extra_sync() -> Array[String]:
	return [".:reading"]


func describe() -> String:
	return "map"


func pickup_prompt() -> String:
	return tr(PICK_TEXT)


func body_mass() -> float:
	return 0.3


func body_size() -> Vector3:
	return SIZE


func reset() -> void:
	super()
	reading = false
	_asked = false


## A folded paper with a blue cover band and MAP on it (placeholder: docs/ASSET_MANIFEST.md).
func _build_visual() -> void:
	for part: Array in [[SIZE, PAPER, Vector3.ZERO], [Vector3(SIZE.x + 0.004, SIZE.y + 0.004, 0.06), BLUE, Vector3(0, 0, -0.05)]]:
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
	title.text = tr("MAP")
	title.font_size = 32
	title.pixel_size = 0.0012
	title.outline_size = 0
	title.modulate = Color(0.95, 0.95, 0.92)
	title.position = Vector3(0, SIZE.y / 2.0 + 0.004, -0.05)
	title.rotation.x = -PI / 2.0  # printed on the cover band
	add_child(title)


# --- Every peer ------------------------------------------------------------------------------

## The heist's map, or null (a level without a room plan).
static func of(h: Node) -> MapItem:
	if h == null:
		return null
	var m = h.get_meta(META) if h.has_meta(META) else null
	return m if m != null and is_instance_valid(m) and not m.is_queued_for_deletion() else null


## The peer reading the map now, 0 for nobody.
static func reader_of(h: Node) -> int:
	var m := of(h)
	return m.carried_by if m != null and m.reading and m.carried_by != 0 else 0


static func reading_by(h: Node, peer: int) -> bool:
	return peer != 0 and reader_of(h) == peer


## player.gd, on the holder's machine: ask the host to unfold or fold the map
## (holding the aim button). Only when it changes.
static func want_read(h: Node, peer: int, on: bool) -> void:
	var m := of(h)
	if m == null or m.carried_by != peer:
		return
	if on == m.reading:
		m._asked = on
		return
	if on == m._asked:
		return
	m._asked = on
	m.request_read.rpc_id(1, on)


## heist.gd's one line on every level load: the rack's map on a level with a
## room plan, none elsewhere. Every peer builds the same node.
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
	if not lvl is Level or (lvl as Level).room_table() == null:
		return
	var m := MapItem.new()
	m.name = "BankMap"
	m.heist = h
	m.position = h.rack_slot(h.VAN_TOOLS.size()) + RACK_OFFSET
	lvl.add_child(m)  # in the level: its sync waits until a client has built it (heist._level_syncs)
	h._items.append(m)
	for c in m.get_children():
		if c is MultiplayerSynchronizer:
			(c as MultiplayerSynchronizer).public_visibility = false  # until each client has built the level
	h.set_meta(META, m)


# --- Host -----------------------------------------------------------------------------------

@rpc("any_peer", "call_local", "reliable")
func request_read(on: bool) -> void:
	if not multiplayer.is_server():
		return
	var sender := multiplayer.get_remote_sender_id()
	if sender == 0:
		sender = multiplayer.get_unique_id()
	set_reading(sender, on)


## Host: `peer` unfolds (true) or folds the map they hold.
func set_reading(peer: int, on: bool) -> void:
	if not multiplayer.is_server() or peer != carried_by or carried_by == 0:
		return
	if on and not hands_free(peer):
		return
	if reading != on:
		reading = on
		heist.heist_event.emit("map_read" if on else "map_shut", {"by": peer})


func _physics_process(delta: float) -> void:
	super(delta)
	if not multiplayer.is_server() or heist == null:
		return
	if carried_by != 0 and heist.get_player(carried_by) == null:
		carried_by = 0  # the holder left the game: it drops where it was
	if reading and carried_by == 0:
		reading = false
	elif reading and not hands_free(carried_by):
		fold_and_drop()


## Free to read: acting freely, or unmasked (a customer with a map is a
## tourist), but not caught, tied, held, punched or nabbed.
func hands_free(peer: int) -> bool:
	if heist == null:
		return false
	if heist.can_act(peer):
		return true
	var punches = heist.get_punches() if heist.has_method("get_punches") else null
	if punches != null and (punches.is_staggered(peer) or punches.is_knocked_out(peer)):
		return false
	return heist.is_unmasked(peer) and not heist.is_cuffed(peer) and not heist._is_tied(peer) and not heist._is_held(peer) \
		and not heist.is_nabbed(peer)


## Host: a hit (punched, knocked down, caught, tased) folds the map and drops it.
func fold_and_drop() -> void:
	var by := carried_by
	reading = false
	if by != 0:
		heist.drop_item_of(by)
		heist.heist_event.emit("map_shut", {"by": by})
