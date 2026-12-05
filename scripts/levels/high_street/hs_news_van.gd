class_name HSNewsVan
extends Obstacle
## The news van out front (The Fire Drill, #613): the fire alarm calls it
## (HSFireAlarm), and so does the bank's alarm (the news covers a robbery as
## happily as a drill); ARRIVE s later (the bank clock) it pulls up on the
## street, once the kerb is clear of anyone standing there. Parked, its crew takes one bag for the footage: hold E HAND_TIME s
## with a bag in hand and it's secured as at the crew's van, plus a +10% style
## bonus (heist.secure_elsewhere), and the news van drives off with it (event
## "news_bag"). Only seen, and only solid, while it's parked. Play again sends
## it home.
##
## Host-authoritative: `stage` is synced; every peer draws it from it.

const ARRIVE := 20.0
const BONUS := 0.1
const HAND_TIME := 2.0
## The van's box (a placeholder: ASSET_MANIFEST), parked along the kerb.
const SIZE := Vector3(5.0, 2.6, 2.2)

enum Stage { IDLE, COMING, PARKED, GONE }

const HAND_TEXT := "Hand the news crew a bag (live television!)"
const IDLE_TEXT := "The news van: they'd love footage of a bag"

## The bank clock (HighStreetLevel.clock): when it's due.
var clock: BankClock

# Synced
var stage := Stage.IDLE
## Host: when it pulls up (bank-clock seconds).
var due := 0.0


func _ready() -> void:
	super()
	NetUtil.add_sync(self, [".:stage"])
	_show(false)


func reset() -> void:
	super()
	stage = Stage.IDLE
	due = 0.0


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
	due = _now() + ARRIVE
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


func _now() -> float:
	return clock.elapsed if clock != null else _t


var _t := 0.0


func _physics_process(delta: float) -> void:
	if not multiplayer.is_server() or heist == null or not heist.is_active():
		return
	_t += delta
	if stage == Stage.IDLE and heist.is_alarm():
		call_van(0)  # the alarm: a robbery's even better television
	if stage == Stage.COMING and _now() >= due and not _kerb_taken():
		stage = Stage.PARKED
		print("[news] the news van pulls up out front")
		heist.heist_event.emit("news_van_arrived", {})


## Is anyone (a player, a civilian, a guard, an officer) standing where it parks?
func _kerb_taken() -> bool:
	var half := HSNewsVan.SIZE / 2.0 + Vector3(0.4, 0, 0.4)
	var lvl := get_parent()
	var who: Array = heist.get_players() + (lvl.get("civilians") as Array) + (lvl.get("guards") as Array)
	for n in who:
		if is_instance_valid(n) and n is Node3D:
			var d: Vector3 = (n as Node3D).global_position - global_position
			if absf(d.x) < half.x and absf(d.z) < half.z:
				return true
	return false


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
