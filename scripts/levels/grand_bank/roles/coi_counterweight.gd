class_name GBCoiCounterweight
extends RefCounted
## The coin store's counterweights (vault routes, #503; spec section 3c, COI):
## a cage on the cash hoist's counterweight in the coin store's south-west
## corner, by the hoist's shaft. Carrying a coin sack, hold E 2 s to load it;
## with SACKS loaded the hoist runs at FAST s a storey instead of 12 for the
## rest of the heist. The sacks stay in the cage (their value is spent on
## speed); Play again empties it and the hoist slows down again.

const SACKS := 3
const LOAD_TIME := 2.0
## Seconds a storey, loaded (LootLift.per_storey is 12 by default).
const FAST := 6.0
const SLOW := 12.0
## The cage's floor point (unmirrored) and size.
const AT := Vector3(17.0, -3.7, -41.0)
const SIZE := Vector3(1.2, 1.8, 0.9)


static func build(lvl: GrandBankLevel) -> void:
	var cage := Cage.new()
	lvl._add_scripted_obstacle(cage, "counterweight", "CounterweightCage", AT + Vector3(0, SIZE.y / 2.0, 0), SIZE,
		Color(0.36, 0.38, 0.4))
	cage.lvl = lvl


## --dev-vault-route-run (the COI step): load three coin sacks.
static func drive(run, _step: Dictionary) -> void:
	var lvl: GrandBankLevel = run._lvl()
	var cage = lvl.obstacles.get("counterweight")
	if cage == null:
		return
	var id: int = run._p.name.to_int()
	for b in lvl.bags:
		if cage.loaded >= SACKS:
			break
		if is_instance_valid(b) and b.kind == "coin" and b.is_pickable():
			run.teleport(lvl._m(AT + Vector3(0.9, 0, -1.2)))
			await run._frames(2)
			lvl.heist.drop_item_of(id)  # one hand
			b.carried_by = id
			cage.load_sack(b, id)
			await run._frames(2)
	print("[coi] counterweight: %d sacks, the hoist at %.0f s a storey" % [cage.loaded, lvl.hoist.per_storey])


## The cage: an obstacle that never opens; `loaded` is synced.
class Cage extends Obstacle:
	var lvl: GrandBankLevel
	var loaded := 0
	var _sacks: Array = []

	func _ready() -> void:
		super._ready()
		NetUtil.add_sync(self, [".:loaded"])

	func reset() -> void:
		super.reset()
		loaded = 0
		_sacks.clear()  # the bags go back home and unlock themselves (LootBag.reset)
		if lvl != null and lvl.hoist != null:
			lvl.hoist.per_storey = SLOW

	func _offer(peer: int) -> Dictionary:
		if loaded >= SACKS:
			return {"prompt": "The hoist's counterweight: loaded, it runs twice as fast", "time": 0.0, "info_only": true}
		var bag = heist.carried_bag(peer)
		if bag == null or bag.kind != "coin":
			return {"prompt": I18n.t("The hoist's counterweight: %d of %d coin sacks") % [loaded, SACKS], "time": 0.0,
				"info_only": true}
		return {"prompt": "Load the coin sack onto the counterweight", "time": LOAD_TIME}

	func _use(peer: int) -> void:
		var bag = heist.carried_bag(peer)
		if bag != null and bag.kind == "coin":
			load_sack(bag, peer)

	## Host: sack `bag`, carried by `by`, goes into the cage.
	func load_sack(bag: Node3D, by: int) -> void:
		if loaded >= SACKS or bag in _sacks:
			return
		bag.carried_by = 0
		bag.locked = true
		var i := _sacks.size()
		bag.global_position = global_position + Vector3(-0.35 + 0.35 * i, SIZE.y / 2.0 + 0.2, 0)  # on the cage's top
		_sacks.append(bag)
		loaded += 1
		heist.heist_event.emit("counterweight_loaded", {"by": by, "count": loaded})
		if loaded >= SACKS and lvl != null and lvl.hoist != null:
			lvl.hoist.per_storey = FAST
			heist.heist_event.emit("hoist_fast", {"by": by})
