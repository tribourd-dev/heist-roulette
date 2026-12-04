class_name GBGalRope
extends RefCounted
## GAL, the executive gallery (vault routes #501; spec section 3c): the bridge
## rope. Tie it off on the bridge's rail (hold E 3 s, once a heist); then
## anyone can slide down it to the grand hall's floor: SLIDE s, one way (no
## climbing back up), a thump of LAND_NOISE m on landing. A bag in hand comes
## along; the gold cart doesn't.
##
## The host decides (the rope is tied, the slide may start) and tells every
## peer; the sliding player's own peer moves its body (player.gd: each player
## owns its movement), so a client slides on its own screen without a jump.

const TIE_TIME := 3.0
const SLIDE := 2.0
const LAND_NOISE := 4.0
## The knot on the bridge's south rail, the top of the slide just over the
## rail, and where it lands on the hall floor (unmirrored).
const KNOT := Vector3(0, 7.4, -10.15)
const TOP := Vector3(0, 8.3, -9.5)
const LANDING := Vector3(0, 0, -7.5)

const TIE_TEXT := "Tie the rope off on the rail"
const SLIDE_TEXT := "Slide down the rope to the hall"
const CART_TEXT := "Not with the cart: let go of it first"


static func build(lvl: GrandBankLevel) -> void:
	var rope := Rope.new()
	rope.lvl = lvl
	lvl._add_scripted_obstacle(rope, "gal_rope", "BridgeRope", KNOT + Vector3(0, 1.0, 0), Vector3(0.3, 0.3, 0.3),
		Color(0.72, 0.6, 0.38))


## Where a slide is at `t` (0..1) from floor point `from`: over the rail, then
## down to the landing (unmirrored points). Pure.
static func slide_point(from: Vector3, t: float) -> Vector3:
	var k := clampf(t, 0.0, 1.0)
	if k < 0.15:
		return from.lerp(TOP, k / 0.15)
	return TOP.lerp(LANDING, (k - 0.15) / 0.85)


## The rope: the knot on the rail. Never opens; `tied` is synced.
class Rope extends Obstacle:
	var lvl: GrandBankLevel
	var tied := false
	## Every peer: my own slide (-1: not sliding), and where it started (unmirrored).
	var _t := -1.0
	var _from := Vector3.ZERO
	## Host: landings to make a noise at, in seconds left.
	var _lands: Array = []
	var _line: MeshInstance3D

	func _ready() -> void:
		super._ready()
		NetUtil.add_sync(self, [".:tied"])
		_line = MeshInstance3D.new()
		var bm := BoxMesh.new()
		var a := lvl._m(TOP)
		var b := lvl._m(LANDING)
		bm.size = Vector3(0.04, a.distance_to(b), 0.04)
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(0.72, 0.6, 0.38)
		bm.material = mat
		_line.mesh = bm
		_line.name = "RopeLine"
		add_child(_line)
		_line.global_transform = Transform3D(Basis(Quaternion(Vector3.UP, (a - b).normalized())), lvl.to_global((a + b) / 2.0))
		_line.visible = false

	func reset() -> void:
		super.reset()
		tied = false
		_t = -1.0
		_lands.clear()

	func _offer(peer: int) -> Dictionary:
		if not tied:
			return {"prompt": TIE_TEXT, "time": TIE_TIME}
		if lvl.cart != null and lvl.cart.get("pushed_by") == peer:
			return {"prompt": CART_TEXT, "time": 0.0, "info_only": true}
		return {"prompt": SLIDE_TEXT, "time": 0.2}

	func _use(peer: int) -> void:
		if not tied:
			tied = true
			print("[gal] %d tied the rope off on the bridge" % peer)
			heist.heist_event.emit("rope_tied", {"by": peer})
			return
		start_slide(peer)

	## Host: `peer` goes down the rope.
	func start_slide(peer: int) -> bool:
		if not tied or (lvl.cart != null and lvl.cart.get("pushed_by") == peer):
			return false
		var p: Node3D = heist.get_player(peer)
		if p == null:
			return false
		_lands.append([SLIDE, peer])
		heist.heist_event.emit("rope_slid", {"by": peer})
		if multiplayer.multiplayer_peer != null and peer != multiplayer.get_unique_id() and peer in multiplayer.get_peers():
			_slide.rpc_id(peer, lvl._m(lvl.to_local(p.global_position)))
		else:
			_slide(lvl._m(lvl.to_local(p.global_position)))
		return true

	## The sliding player's own peer: move my body down the rope.
	@rpc("authority", "call_remote", "reliable")
	func _slide(from: Vector3) -> void:
		_from = from
		_t = 0.0

	## Am I sliding now? (This peer's own player.)
	func sliding() -> bool:
		return _t >= 0.0

	func _process(_delta: float) -> void:
		if _line != null:
			_line.visible = tied

	func _physics_process(delta: float) -> void:
		if _t >= 0.0 and heist != null:
			_t = minf(1.0, _t + delta / SLIDE)
			var me: Node3D = heist.get_player(multiplayer.get_unique_id())
			if me != null:
				me.global_position = lvl.to_global(lvl._m(GBGalRope.slide_point(_from, _t)))
				if me is CharacterBody3D:
					(me as CharacterBody3D).velocity = Vector3.ZERO
			if _t >= 1.0:
				_t = -1.0
		if not multiplayer.is_server() or _lands.is_empty():
			return
		for l: Array in _lands.duplicate():
			l[0] = float(l[0]) - delta
			if float(l[0]) <= 0.0:
				_lands.erase(l)
				heist.make_noise(lvl.to_global(lvl._m(LANDING)), LAND_NOISE)
				print("[gal] %d landed in the hall" % int(l[1]))


## --dev-vault-route-run (a GAL step): tie the rope and slide down it.
static func drive(run, _step: Dictionary) -> void:
	var lvl: Level = run._lvl()
	var rope = lvl.obstacles.get("gal_rope")
	if rope == null:
		return
	run.teleport(lvl._m(KNOT + Vector3(0, 0, -0.9)))
	await run._frames(2)
	var id: int = run._p.name.to_int()
	rope._use(id)
	rope._use(id)
	await run._frames(int(SLIDE * 60.0) + 10)
