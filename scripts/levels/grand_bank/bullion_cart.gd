class_name BullionCart
extends HandTruck
## The bullion cart (Grand Bank, in the vault; stage 2, #352): six gold bars
## at a roll instead of one at a crawl. It's a HandTruck (hold E to wheel it,
## SPEED, no stairs, no sprint, G lets go), plus a load bed:
## - carrying a bar (any loot that isn't light), hold E on it to put it on the
##   cart (up to CAPACITY); take one off like any loot on the floor;
## - it goes through the man-trap alone (ManTrap counts it as an occupant:
##   someone must be on the far side) and rides the cash hoist (LootLift);
## - wheeled into the van's green zone, everything on it is secured;
## - loaded, it's heavy (#506): alone you slow from SPEED (an empty bed) to
##   CRAWL (a full one). A second pair of hands (`helper`: hold E on the cart
##   while someone wheels it) brings it back to SPEED; so does the pallet jack
##   (GBPlsJack, in your hand while you wheel it) part of the way, to JACK_SHARE
##   of SPEED alone, with a clatter of CLATTER_RADIUS every CLATTER_EVERY s.
## Host-authoritative; `cargo` (bag names) is synced so every peer draws the
## bars on the bed as the cart rolls.

const CAPACITY := 6
const LOAD_TIME := 0.5
## Where the bars sit on the bed, relative to the cart.
const BED_Y := 0.75
## The loot kinds it carries (BullionCart.takes).
const CARGO_KINDS: Array[String] = ["gold", "vault", "count", "coin", "drawer", "safe"]
## One pusher with a full bed (m/s): a crawl, a little better than a bar by hand.
const CRAWL := 1.3
## The pallet jack alone: this share of the pair's pace (spec 3c, PLS: 50%).
const JACK_SHARE := 0.5
## The jack's clatter while the cart moves: a noise this big, this often.
const CLATTER_RADIUS := 6.0
const CLATTER_EVERY := 2.0
## Moving, for the clatter: faster than this (m/s), averaged over WINDOW s (a
## client pusher's place reaches the host once a frame, not every physics tick).
const MOVING := 0.3
const WINDOW := 0.25
## The tool id of the pallet jack (GBPlsJack).
const JACK_ID := "pallet_jack"
## The second pair of hands: hold E this long within JOIN_RANGE of the cart;
## farther than LET_GO_DIST from it and they've let go.
const JOIN_TIME := 0.5
const JOIN_RANGE := 2.6
const LET_GO_DIST := 3.2

# Synced
var cargo := PackedStringArray()
var helper := 0

## Host: the clatter's countdown, and where the cart was last tick.
var _clatter_left := 0.0
var _was := Vector3.INF
var _moving := false
var _win_t := 0.0
var _win_d := 0.0


func _ready() -> void:
	super._ready()
	NetUtil.add_sync(self, [".:cargo", ".:helper"])


func reset() -> void:
	super.reset()
	cargo = PackedStringArray()
	helper = 0
	_clatter_left = 0.0
	_was = Vector3.INF
	_moving = false
	_win_t = 0.0
	_win_d = 0.0


# --- Heavy (#506) ------------------------------------------------------------------------

## The pusher's pace with `bars` on the bed, a second pair of hands (`helped`)
## or the pallet jack in hand (`jack`). Pure.
static func pace(bars: int, helped: bool, jack: bool) -> float:
	if helped:
		return SPEED
	var alone := lerpf(SPEED, CRAWL, clampf(float(bars) / CAPACITY, 0.0, 1.0))
	return maxf(alone, SPEED * JACK_SHARE) if jack else alone


## How fast `peer` (the pusher) goes: heist.carry_speed asks (every peer).
func pace_for(peer: int) -> float:
	return pace(cargo.size(), helper != 0, has_jack(peer))


## Is E on `target` meant for the cart? Its own id; or, jack in hand, a bar on
## its bed (a loaded bed covers most of the cart, and a full hand can't pick
## the bar up anyway).
func _is_me(target: String, peer: int) -> bool:
	if target == interact_id:
		return true
	return pushed_by == 0 and target.begins_with("item:") and target.trim_prefix("item:") in cargo and has_jack(peer)


## Is `peer` holding the pallet jack?
func has_jack(peer: int) -> bool:
	var item = heist.carried_item(peer) if heist != null and peer != 0 else null
	return item != null and item.get("tool_id") == JACK_ID


## The bullion cart `peer` has the other side of in `level`, or null (heist.gd: speed, G, hands).
static func helping(level: Node, peer: int) -> BullionCart:
	if level == null or peer == 0 or level.get("obstacles") == null:
		return null
	var c = level.get("obstacles").get("hand_truck")
	return c if c is BullionCart and c.helper == peer and c.pushed_by != 0 else null


func _can_join(peer: int) -> bool:
	if pushed_by == 0 or helper != 0 or peer == pushed_by or heist == null or not heist.is_active():
		return false
	if not heist.can_act(peer) or heist.hands_full(peer):
		return false
	var p: Node3D = heist.get_player(peer)
	return p != null and Storey.near(p.global_position, global_position, JOIN_RANGE)


## Host: `peer` takes the other side. True if they did.
func join(peer: int) -> bool:
	if not multiplayer.is_server() or not _can_join(peer):
		return false
	helper = peer
	heist.heist_event.emit("cart_joined", {"by": peer, "carrier": pushed_by})
	return true


## Host: the helper lets go (G, caught, too far, the cart parked).
func release_helper(peer: int, why := "let go") -> void:  # i18n-ignore (event reason)
	if helper == 0 or peer != helper:
		return
	helper = 0
	heist.heist_event.emit("cart_let_go", {"by": peer, "why": why})


func _helper_step() -> void:
	if helper == 0:
		return
	var h: Node3D = heist.get_player(helper)
	if pushed_by == 0:
		release_helper(helper, "parked")  # i18n-ignore (event reason)
	elif h == null or not heist.can_act(helper) or heist.carried_item(helper) != null:
		release_helper(helper, "cant_hold")  # i18n-ignore (event reason)
	elif not Storey.near(h.global_position, global_position, LET_GO_DIST):
		release_helper(helper, "too_far")  # i18n-ignore (event reason)


## Host: the pallet jack clatters while the cart rolls (one noise as it starts, then every CLATTER_EVERY).
func _clatter_step(delta: float) -> void:
	var at := global_position
	if _was != Vector3.INF:
		_win_d += Vector2(at.x - _was.x, at.z - _was.z).length()
	_was = at
	_win_t += delta
	if _win_t >= WINDOW:
		_moving = _win_d / _win_t > MOVING
		_win_t = 0.0
		_win_d = 0.0
	if pushed_by == 0 or not has_jack(pushed_by) or not _moving:
		_clatter_left = 0.0  # it clatters again as soon as it rolls
		return
	_clatter_left -= delta
	if _clatter_left <= 0.0:
		_clatter_left = CLATTER_EVERY
		heist.make_noise(at, CLATTER_RADIUS)
		heist.heist_event.emit("jack_clatter", {"by": pushed_by})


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
	if heist == null or not _is_me(target, peer) or not heist.is_active() or not heist.can_act(peer):
		return {}
	if pushed_by != 0:
		if not _can_join(peer):
			return {}
		return {"prompt": "Grab the other side", "time": JOIN_TIME, "hint": "Two of you push it at full pace"}
	if has_jack(peer):
		return {"prompt": "Wheel the bullion cart with the pallet jack", "time": GRAB_TIME,
			"hint": "Slower and louder than two of you, faster than one. G drops the jack, G again lets go"}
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
	if not cargo.is_empty():
		o.merge({"hint": "Loaded, it's heavy: a second pair of hands or the pallet jack"}, true)
	return o


@rpc("any_peer", "call_local", "reliable")
func request_interact(target: String) -> void:
	if not multiplayer.is_server():
		return
	var sender := _sender()
	if pushed_by != 0 and sender != pushed_by:
		if heist.hold_ok(sender, target, JOIN_TIME):
			join(sender)
		return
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
	if heist == null or not multiplayer.is_server():
		return
	_helper_step()
	_clatter_step(delta)
	if cargo.is_empty():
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
