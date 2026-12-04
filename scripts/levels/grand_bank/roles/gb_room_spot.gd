class_name GBRoomSpot
extends Obstacle
## A thing in a Grand Bank room that gives the crew a key or a note (vault
## routes, the KEY and CODE rooms, #471-#484; spec section 3a): a desk drawer,
## a plaque, a locker, a diary. Hold E for `use_time`: the crew gets `key_id`
## (the keyring) or `note_id` (the notebook), the room hears `noise` metres, and
## it's searched. Searched, it stays where it is (furniture, not a door) and
## says what's left (`after_text`). A room script sets the fields, or
## subclasses it (an inner class) and overrides _offer() / _use().
##
## Two players at once: the second finds it searched (and give() refuses a key
## the crew already has). Play again (Obstacle.reset) puts it all back.
## Host-authoritative; `searched` is synced, so every peer's prompt agrees.

var lvl: GrandBankLevel
## The hold prompt, already translated (the room script calls I18n.t).
var action_text := ""
var use_time := 2.0
## Metres heard when it's used (a squeak, a clang, a chime); 0 = silent.
var noise := 0.0
var key_id := ""
var note_id := ""
## What it says once searched (already translated); "" = nothing more to offer.
var after_text := ""
## The note or key isn't any use tonight: searching it gives nothing (wrong night).
var dud := false

# Synced
var searched := false


func _ready() -> void:
	super()
	NetUtil.add_sync(self, [".:searched"])


func reset() -> void:
	super()
	searched = false


func _offer(_peer: int) -> Dictionary:
	if searched:
		return {"prompt": after_text, "time": 0.0, "info_only": true} if after_text != "" else {}
	return {"prompt": action_text, "time": use_time}


func _use(peer: int) -> void:
	if searched:
		return
	searched = true
	if noise > 0.0:
		heist.make_noise(global_position, noise)
	if not dud:
		give(peer)


## Host: put this spot's key or note on the crew's keyring. False if there was
## nothing (or the crew already had it).
func give(peer: int) -> bool:
	if lvl == null or lvl.keyring == null:
		return false
	if key_id != "":
		return lvl.keyring.give(key_id, peer)
	if note_id != "":
		return lvl.keyring.give_note(note_id, peer)
	return false


## Every peer: always solid and drawn (searched, it just says what's left).
func _process(_delta: float) -> void:
	collision_layer = 1


## A spot in `lvl` at `center` (unmirrored, the box's centre), registered as
## obstacle `id`. Returns it for the room script to fill in.
static func add(lvl: GrandBankLevel, spot: GBRoomSpot, id: String, node_name: String, center: Vector3, size: Vector3,
		color: Color) -> GBRoomSpot:
	spot.lvl = lvl
	lvl._add_scripted_obstacle(spot, id, node_name, center, size, color)
	return spot


## The scripted route run (--dev-vault-route-run, dev_vault_route_run.gd): walk
## the host's player up to obstacle `oid` (on its floor, a step towards its
## room's spot) and use it, as the host. A room script's drive() calls this.
static func drive_use(run, oid: String, code := "") -> void:
	var lvl: GrandBankLevel = run._lvl()
	var ob: Node3D = lvl.obstacles.get(oid)
	if ob == null:
		return
	var at := lvl.to_local(ob.global_position)
	at.y = Storey.y(Storey.of(at.y))
	if code != "":
		var spot := GBRoomRoles.spot(lvl, code)
		var d := Vector3(spot.x - at.x, 0, spot.z - at.z)
		at = spot if d.length() <= 3.0 else at + d.normalized() * 0.9
	run.teleport(at)
	await run._frames(2)
	ob.call("request_interact", oid)
	await run._frames(2)


## A floating placeholder label over `spot` (already translated), for the art
## pass to replace (docs/ASSET_MANIFEST.md).
static func tag(spot: Node3D, text: String, height := 0.6, size := 28) -> Label3D:
	var l := Label3D.new()
	l.name = "Tag"
	l.text = text
	l.font_size = size
	l.outline_size = 8
	l.modulate = Color(1, 0.92, 0.6)
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.position = Vector3(0, height, 0)
	l.visibility_range_end = 10.0
	spot.add_child(l, true)
	return l
