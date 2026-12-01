class_name GBClink
extends Node
## The Clink (Grand Bank stage 3, #353; spec section 10, answer 4: "friends can
## break you out"). On the Grand Bank a cuffed player isn't left where they
## were caught: a moment later they're marched off to the Clink, the holding
## room in the security wing on the first floor, and wait there in cuffs. A
## friend breaks them out: through its door from the east corridor (lockpicks,
## or forced: loud), or through its barred window from Staff Court's balcony
## (bolt cutters), then frees them as anywhere else ("Free teammate").
## Getting caught costs you a walk back, not the heist: it's a jailbreak.
##
## A fictional abstraction: no walk to the cell is simulated, the prisoner just
## arrives (CLINK_DELAY after the cuffs close). Host-authoritative: `jailed` is
## synced; each prisoner's own peer moves their body (players own their movement).

const NetUtil := preload("res://scripts/net_util.gd")

## Seconds from the cuffs closing to the cell.
const CLINK_DELAY := 2.5
## Where prisoners stand in the Clink (unmirrored floor points, storey 1).
const CELL_SPOTS: Array[Vector3] = [Vector3(23.5, 3.7, -29.2), Vector3(25.5, 3.7, -29.2), Vector3(23.5, 3.7, -30.4), Vector3(25.5, 3.7, -30.4)]
## What the prisoner and the crew are told (translated where shown).
const JAILED_TEXT := "You're in the Clink! Wait for the crew: the door's off the east corridor, the window's on Staff Court's balcony"
const CREW_TEXT := "A crew member is in the Clink (first floor, security wing): break them out"

var heist: Node
var lvl: Level

# Synced
var jailed := PackedInt32Array()

var _pending := {}  # host: peer -> seconds until they're marched off


func _ready() -> void:
	NetUtil.add_sync(self, [".:jailed"])
	if heist != null and heist.has_signal("heist_event"):
		heist.heist_event.connect(_on_event)


func reset() -> void:
	jailed = PackedInt32Array()
	_pending.clear()


func is_jailed(peer: int) -> bool:
	return peer in jailed


func _on_event(kind: String, data: Dictionary) -> void:
	if kind == "caught" and is_inside_tree() and multiplayer.is_server():
		_pending[int(data.get("id", 0))] = CLINK_DELAY


func _physics_process(delta: float) -> void:
	if heist == null or not multiplayer.is_server():
		return
	step(delta)


## Host: the clocks to the cell, and prisoners freed (tests call it).
func step(delta: float) -> void:
	for id: int in _pending.keys():
		_pending[id] = float(_pending[id]) - delta
		if _pending[id] > 0.0:
			continue
		_pending.erase(id)
		if heist.is_cuffed(id) and heist.is_active():
			send(id)
	for id in jailed:
		if heist.get_player(id) == null:
			jailed.remove_at(jailed.find(id))  # left the game: off the books (QA)
			break
		if not heist.is_cuffed(id):
			var i := jailed.find(id)
			jailed.remove_at(i)  # freed: out of the Clink's books
			heist.heist_event.emit("clink_escape", {"id": id})
			print("[clink] %d broke out" % id)
			break


## Host: march `id` off to the Clink now.
func send(id: int) -> void:
	if id in jailed:
		return
	var spot: Vector3 = free_spot()
	jailed.append(id)
	if heist.get("_move_watch") != null:
		heist._move_watch.grace_all()  # a jump the host made, not a cheat (#255)
	_to_cell.rpc(id, spot)
	heist.heist_event.emit("clinked", {"id": id})
	print("[clink] %d is in the Clink" % id)


## The first cell spot nobody in the Clink stands on (level space).
func free_spot() -> Vector3:
	for s in CELL_SPOTS:
		var at: Vector3 = lvl._m(s)
		var taken := false
		for id in jailed:
			var p: Node3D = heist.get_player(id)
			if p != null and Vector2(p.global_position.x - at.x, p.global_position.z - at.z).length() < 0.8:
				taken = true
				break
		if not taken:
			return at
	return lvl._m(CELL_SPOTS[jailed.size() % CELL_SPOTS.size()])


## Every peer: the prisoner's own peer moves their body (a bot's, the host).
@rpc("authority", "call_local", "reliable")
func _to_cell(id: int, spot: Vector3) -> void:
	var p: Node3D = heist.get_player(id)
	if p == null:
		return
	var mine := p.is_multiplayer_authority()
	var bot := multiplayer.is_server() and id != multiplayer.get_unique_id() and not id in multiplayer.get_peers()
	if not mine and not bot:
		return
	if p.has_method("respawn"):
		p.respawn(spot, 0.0)
	else:
		p.global_position = spot


## The HUD banner's lines for `peer`: in the Clink, or a friend is.
func banner_lines(peer: int) -> PackedStringArray:
	var out := PackedStringArray()
	if jailed.is_empty() or heist == null or not heist.is_active():
		return out
	out.append(tr(JAILED_TEXT) if peer in jailed else tr(CREW_TEXT))
	return out
