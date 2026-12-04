class_name GBHelChopper
extends RefCounted
## HEL, the helipad (vault routes #502; spec section 3c): the news chopper.
## Light the flare by the pad (hold E 3 s) and a news chopper comes ARRIVE s
## later, hovers HOVER s and leaves. While it hovers its winch takes loot: hold
## E 2 s with a bag in hand and up to BAGS bags go up, each secured with a
## +10% style bonus (heist.secure_elsewhere). Bags only: the crew still leaves
## in the van. Once a heist, and not in the alarm's last minute. Play again
## puts it all back.
##
## Host-authoritative: the flare holds the synced state (stage, left, taken);
## the chopper's placeholder is drawn on every peer from it.

const ARRIVE := 60.0
const HOVER := 45.0
const BAGS := 4
const BONUS := 0.1
const FLARE_TIME := 3.0
const WINCH_TIME := 2.0
## No flare when the police are this close in the alarm (s).
const LATE := 60.0
## The flare and the winch's hook by the pad (unmirrored floor points; the roof is 11.1).
const FLARE_AT := Vector3(15.2, 11.1, -38)
const WINCH_AT := Vector3(12.6, 11.1, -38)
const HOOK_H := 1.2
const CHOPPER_H := 6.0

enum Stage { IDLE, COMING, HOVERING, GONE }

const FLARE_TEXT := "Light the flare for the news chopper"
const LATE_TEXT := "Too late for a chopper: the police are almost here"
const COMING_TEXT := "The news chopper is on its way"
const GONE_TEXT := "The news chopper has been and gone"
const WINCH_TEXT := "Hook the bag on the chopper's winch"
const WINCH_IDLE_TEXT := "The chopper's winch: bags only, when it's here"
const FULL_TEXT := "The chopper's winch is full"
const HOVER_TEXT := "The news chopper is over the roof: its winch takes bags"


static func build(lvl: GrandBankLevel) -> void:
	var flare := Flare.new()
	flare.lvl = lvl
	lvl._add_scripted_obstacle(flare, "hel_flare", "HelFlare", FLARE_AT + Vector3(0, 0.2, 0), Vector3(0.3, 0.4, 0.3),
		Color(0.9, 0.15, 0.1))
	var winch := Winch.new()
	winch.flare = flare
	lvl._add_scripted_obstacle(winch, "hel_winch", "HelWinch", WINCH_AT + Vector3(0, HOOK_H, 0), Vector3(0.35, 0.35, 0.35),
		Color(0.25, 0.25, 0.28))
	flare.winch = winch
	flare._chopper.global_position = winch.global_position + Vector3(0, CHOPPER_H - HOOK_H, 0)


## The flare: the chopper's state lives here (synced). Never opens.
class Flare extends Obstacle:
	var lvl: GrandBankLevel
	var winch: Node3D
	var stage := Stage.IDLE
	var left := 0.0
	var taken := 0
	var _chopper: MeshInstance3D

	func _ready() -> void:
		super._ready()
		NetUtil.add_sync(self, [".:stage", ".:left", ".:taken"])
		_chopper = MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(3.0, 1.6, 7.0)  # a placeholder: ASSET_MANIFEST
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(0.85, 0.85, 0.9)
		bm.material = mat
		_chopper.mesh = bm
		_chopper.name = "NewsChopper"
		_chopper.visible = false
		add_child(_chopper)

	func reset() -> void:
		super.reset()
		stage = Stage.IDLE
		left = 0.0
		taken = 0

	## Is it too late in the alarm to call it?
	func late() -> bool:
		return heist != null and heist.is_alarm() and heist.time_left < LATE

	func _offer(_peer: int) -> Dictionary:
		match stage:
			Stage.COMING:
				return {"prompt": COMING_TEXT, "time": 0.0, "info_only": true}
			Stage.HOVERING, Stage.GONE:
				return {"prompt": GONE_TEXT if stage == Stage.GONE else HOVER_TEXT, "time": 0.0, "info_only": true}
		if late():
			return {"prompt": LATE_TEXT, "time": 0.0, "info_only": true}
		return {"prompt": FLARE_TEXT, "time": FLARE_TIME}

	func _use(peer: int) -> void:
		call_chopper(peer)

	## Host: light the flare (by `by`). False if it can't come.
	func call_chopper(by: int) -> bool:
		if stage != Stage.IDLE or late():
			return false
		stage = Stage.COMING
		left = ARRIVE
		print("[hel] flare lit by %d: the news chopper comes in %d s" % [by, int(ARRIVE)])
		heist.heist_event.emit("flare_lit", {"by": by})
		return true

	func _physics_process(delta: float) -> void:
		if not multiplayer.is_server() or heist == null or not heist.is_active():
			return
		if stage == Stage.COMING or stage == Stage.HOVERING:
			left -= delta
			if left <= 0.0:
				if stage == Stage.COMING:
					stage = Stage.HOVERING
					left = HOVER
					print("[hel] the news chopper hovers over the roof")
					heist.heist_event.emit("chopper_arrived", {})
				else:
					stage = Stage.GONE
					left = 0.0
					print("[hel] the news chopper leaves with %d bags" % taken)
					heist.heist_event.emit("chopper_left", {"bags": taken})

	func _process(_delta: float) -> void:
		if _chopper != null:
			_chopper.visible = stage == Stage.HOVERING

	## Host: the winch takes `bag` from `by`. False if it can't.
	func winch_bag(bag: Node, by: int) -> bool:
		if stage != Stage.HOVERING or taken >= BAGS or bag == null or bag.get("value") == null:
			return false
		taken += 1
		heist.secure_elsewhere(bag, by, BONUS)
		print("[hel] the winch takes %s (%d of %d)" % [bag.name, taken, BAGS])
		return true


## The winch's hook: hold E with a bag while the chopper hovers. Never opens.
class Winch extends Obstacle:
	var flare: Flare

	func _offer(peer: int) -> Dictionary:
		if flare == null or flare.stage != Stage.HOVERING:
			return {"prompt": WINCH_IDLE_TEXT, "time": 0.0, "info_only": true}
		if flare.taken >= BAGS:
			return {"prompt": FULL_TEXT, "time": 0.0, "info_only": true}
		if heist.carried_bag(peer) == null:
			return {"prompt": WINCH_IDLE_TEXT, "time": 0.0, "info_only": true}
		return {"prompt": WINCH_TEXT, "time": WINCH_TIME}

	func _use(peer: int) -> void:
		if flare != null:
			flare.winch_bag(heist.carried_bag(peer), peer)


## --dev-vault-route-run (the HEL steps): light the flare; for the loot step,
## the chopper is waved in early (assisted) and its winch takes the bags.
static func drive(run, step: Dictionary) -> void:
	var lvl: Level = run._lvl()
	var f = lvl.obstacles.get("hel_flare")
	var id: int = run._p.name.to_int()
	run.teleport(lvl._m(FLARE_AT + Vector3(-0.8, 0, 0)))
	await run._frames(2)
	if f == null:
		return
	f.call_chopper(id)
	if str(step.get("done", {}).get("kind", "")) != "loot":
		return
	if f.stage == Stage.COMING:
		f.left = 0.0  # assisted: no 60 s wait in a scripted run
		await run._frames(2)
	var want := int(step.done.get("count", 1))
	for b in lvl.bags:
		if int(lvl.heist.get("_secured_count")) >= want or f.taken >= BAGS:
			break
		if is_instance_valid(b) and not b.secured and not b.locked and int(b.value) > 0 and b.carried_by == 0 and not b.has_meta("bonus"):
			lvl.heist.drop_item_of(id)
			b.carried_by = id
			if not f.winch_bag(b, id):
				b.carried_by = 0
	print("[hel] the winch took %d bags" % f.taken)
