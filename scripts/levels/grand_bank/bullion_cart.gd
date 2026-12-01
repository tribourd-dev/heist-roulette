class_name BullionCart
extends HandTruck
## The bullion cart (Grand Bank, in the vault; stage 2, #352): six gold bars
## at a roll instead of one at a crawl. It's a HandTruck (hold E to wheel it,
## SPEED, no stairs, no sprint, G lets go), plus a load bed:
## - carrying a bar (any loot that isn't light), hold E on it to put it on the
##   cart (up to CAPACITY); take one off like any loot on the floor;
## - it goes through the man-trap alone (ManTrap counts it as an occupant:
##   someone must be on the far side) and rides the cash hoist (LootLift);
## - wheeled into the van's green zone, everything on it is secured.
## Host-authoritative; `cargo` (bag names) is synced so every peer draws the
## bars on the bed as the cart rolls.

const CAPACITY := 6
const LOAD_TIME := 0.5
## Where the bars sit on the bed, relative to the cart.
const BED_Y := 0.75
## The loot kinds it carries (BullionCart.takes).
const CARGO_KINDS: Array[String] = ["gold", "vault", "count", "coin", "drawer", "safe"]

# Synced
var cargo := PackedStringArray()


func _ready() -> void:
	super._ready()
	NetUtil.add_sync(self, [".:cargo"])


func reset() -> void:
	super.reset()
	cargo = PackedStringArray()


## The loaded bags (host and every peer, from `cargo`).
func loaded() -> Array:
	var out: Array = []
	if heist == null or heist.level == null:
		return out
	for n in cargo:
		var b = heist.level.get_node_or_null(NodePath(n))
		if b != null:
			out.append(b)
	return out


func get_interaction(target: String, peer: int) -> Dictionary:
	if target != interact_id or heist == null or not heist.is_active() or not heist.can_act(peer):
		return {}
	var bag = heist.carried_bag(peer)
	if bag != null and pushed_by == 0:
		if bag.light:
			return {"prompt": "Light loot goes in your pocket, not on the cart", "time": 0.0, "info_only": true}
		if not takes(bag):
			return {"prompt": "That won't sit on the cart: carry it", "time": 0.0, "info_only": true}
		if cargo.size() >= CAPACITY:
			return {"prompt": "The cart is full (six bars)", "time": 0.0, "info_only": true}
		return {"prompt": "Put it on the cart", "time": LOAD_TIME}
	var o := super.get_interaction(target, peer)
	if o.is_empty():
		return o
	if o.get("info_only", false):  # a tool in hand
		return {"prompt": "Hands full: put it on the cart, or wheel it empty-handed", "time": 0.0, "info_only": true}
	o.merge({"prompt": "Wheel the bullion cart"}, true)
	return o


@rpc("any_peer", "call_local", "reliable")
func request_interact(target: String) -> void:
	if not multiplayer.is_server():
		return
	var sender := _sender()
	var bag = heist.carried_bag(sender) if heist else null
	if bag == null or pushed_by != 0:
		super.request_interact(target)
		return
	var info := get_interaction(target, sender)
	var p: Node3D = heist.get_player(sender)
	if p == null or info.is_empty() or info.get("info_only", false):
		return
	if not Storey.near(p.global_position, global_position, GRAB_RANGE + 1.0) or not heist.hold_ok(sender, target, LOAD_TIME):
		return
	load_bag(bag, sender)


## What rides on the bed: bars and bags of cash, coin or counted notes; never
## the Founder's Statue (its own encounter), the painting or the job's item. Pure.
static func takes(bag: Node) -> bool:
	return bag != null and bag.get("kind") in CARGO_KINDS and not bag.get("job") and not bag.get("bonus") and not bag.get("light")


## Host: put `bag` on the bed.
func load_bag(bag: Node3D, by := 0) -> bool:
	if cargo.size() >= CAPACITY or str(bag.name) in cargo or not takes(bag):
		return false
	bag.carried_by = 0
	var c := cargo.duplicate()
	c.append(str(bag.name))
	cargo = c
	_place_cargo()
	heist.heist_event.emit("cart_loaded", {"by": by, "bag": str(bag.name), "count": cargo.size()})
	return true


## Where load number `i` sits on the bed (cart space). Pure.
static func bed_offset(i: int) -> Vector3:
	@warning_ignore("integer_division")
	return Vector3(-0.15 + (i % 2) * 0.3, BED_Y + (i / 2) * 0.2, 0.0)


func _place_cargo() -> void:
	var i := 0
	for b in loaded():
		b.global_position = global_transform * bed_offset(i)
		i += 1


func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	if heist == null or not multiplayer.is_server() or cargo.is_empty():
		return
	# Taken off (picked up, blown off): no longer on the bed.
	var keep := PackedStringArray()
	for b in loaded():
		if b.carried_by == 0 and not b.flying and not b.secured:
			keep.append(str(b.name))
	if keep != cargo:
		cargo = keep
	_place_cargo()
	# Wheeled into the green zone: the lot is secured.
	if pushed_by != 0 and heist.is_active() and heist.in_van_zone(global_position):
		for b in loaded():
			b.carried_by = pushed_by
			heist._secure(b)
		cargo = PackedStringArray()


func _process(delta: float) -> void:
	super._process(delta)
	if not multiplayer.is_server() and not cargo.is_empty():
		_place_cargo()


func _build_visual() -> void:
	var steel := StandardMaterial3D.new()
	steel.albedo_color = Color(0.55, 0.57, 0.6)
	var dark := StandardMaterial3D.new()
	dark.albedo_color = Color(0.08, 0.08, 0.08)
	_part(Vector3(0, 0.6, 0), Vector3(0.9, 0.08, 1.0), steel)  # the bed
	for x in [-0.4, 0.4]:
		for z in [-0.4, 0.4]:
			_part(Vector3(x, 0.15, z), Vector3(0.08, 0.3, 0.12), dark)  # the wheels
	_part(Vector3(0, 1.0, 0.48), Vector3(0.9, 0.05, 0.05), steel)  # the handle
	var tag := Label3D.new()
	tag.text = tr("BULLION CART")
	tag.font_size = 32
	tag.outline_size = 8
	tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	tag.position.y = 1.4
	add_child(tag)
