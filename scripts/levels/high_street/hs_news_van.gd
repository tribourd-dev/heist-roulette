class_name HSNewsVan
extends Obstacle
## The news van out front (The Fire Drill, #613): the fire alarm calls it
## (HSFireAlarm) and ARRIVE s later it pulls up on the street to cover the
## drill. Parked, its crew takes one bag for the footage: hold E HAND_TIME s
## with a bag in hand and it's secured as at the crew's van, plus a +10% style
## bonus (heist.secure_elsewhere), and the news van drives off with it (event
## "news_bag"). Only seen, and only solid, while it's parked. Play again sends
## it home.
##
## Host-authoritative: `stage` and `left` are synced; every peer draws it from them.

const ARRIVE := 20.0
const BONUS := 0.1
const HAND_TIME := 2.0
## The van's box (a placeholder: ASSET_MANIFEST), parked along the kerb.
const SIZE := Vector3(5.0, 2.6, 2.2)

enum Stage { IDLE, COMING, PARKED, GONE }

const HAND_TEXT := "Hand the news crew a bag (live television!)"
const IDLE_TEXT := "The news van: they'd love footage of a bag"

# Synced
var stage := Stage.IDLE
var left := 0.0


func _ready() -> void:
	super()
	NetUtil.add_sync(self, [".:stage", ".:left"])
	_show(false)


func reset() -> void:
	super()
	stage = Stage.IDLE
	left = 0.0


func _offer(peer: int) -> Dictionary:
	if stage != Stage.PARKED:
		return {}
	if heist.carried_bag(peer) == null:
		return {"prompt": IDLE_TEXT, "time": 0.0, "info_only": true}
	return {"prompt": HAND_TEXT, "time": HAND_TIME}


func _use(peer: int) -> void:
	take_bag(heist.carried_bag(peer), peer)


## Host: the fire alarm rang (by `by`): the van's on its way. False if it already came.
func call_van(by: int) -> bool:
	if stage != Stage.IDLE:
		return false
	stage = Stage.COMING
	left = ARRIVE
	print("[news] the fire alarm: a news van is on its way (%d s)" % int(ARRIVE))
	heist.heist_event.emit("news_van_called", {"by": by})
	return true


## Host: the news crew takes `bag` from `by` and drives off. False if it can't.
func take_bag(bag: Node, by: int) -> bool:
	if stage != Stage.PARKED or bag == null or bag.get("value") == null:
		return false
	heist.secure_elsewhere(bag, by, BONUS)
	stage = Stage.GONE
	print("[news] the news van drives off with %s" % bag.name)
	heist.heist_event.emit("news_bag", {"by": by, "bag": str(bag.name)})
	return true


func _physics_process(delta: float) -> void:
	if not multiplayer.is_server() or heist == null or not heist.is_active():
		return
	if stage == Stage.COMING:
		left -= delta
		if left <= 0.0:
			left = 0.0
			stage = Stage.PARKED
			print("[news] the news van pulls up out front")
			heist.heist_event.emit("news_van_arrived", {})


## Every peer: seen and solid only while parked.
func _process(_delta: float) -> void:
	var parked := stage == Stage.PARKED
	if visible != parked:
		_show(parked)


func _show(on: bool) -> void:
	visible = on
	for c in get_children():
		if c is CollisionShape3D:
			c.set_deferred("disabled", not on)
