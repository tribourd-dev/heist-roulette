extends RefCounted
## CLD, the cold store (vault routes #491; spec section 3b): cold storage.
## Lure the rover into the walk-in freezer: throw anything so it lands inside
## while GuardRover is within 10 m on that storey, and he goes in to look at it
## (Guard.investigate). Shut and latch the door (the existing set piece,
## walk_in_freezer.gd) while he's in there: he's out of the run for 120 s,
## thumping on the door, then he bangs it open and, cross, searches the cold
## store (WalkInFreezer.GUARD_TIME, bang_out). The lure works any time the
## heist is quiet; the shut-in counts as the room's lever (once a heist, its
## banner while he's on ice). Noise: the existing slam and thumps.

## The cold store (unmirrored floor point): the lever's spot, inside the freezer.
const AT := Vector3(-20.3, -3.7, -42.3)
## How near the rover must be for a landing to draw him (m, on its storey).
const LURE_R := 10.0
const ROVER := "GuardRover"


class CldCold:
	extends GBLever
	const BANNER_TEXT := "The rover is on ice"
	var banner_text := BANNER_TEXT
	## Host: items in the air last look.
	var _flying := {}

	func _init() -> void:
		lever_id = "cld_cold"
		use_time = 0.0
		window = WalkInFreezer.GUARD_TIME
		cooldown = 0.0
		uses = 1
		noise = 0.0  # the slam and the thumps are the freezer's
		checker = ROVER

	func _ready() -> void:
		super._ready()
		if heist != null:
			heist.heist_event.connect(_on_event)

	func _on_event(kind: String, data: Dictionary) -> void:
		if kind == "freezer_guard" and str(data.get("guard", "")) == ROVER and is_inside_tree() and multiplayer.is_server():
			pull(int(data.get("by", 0)))

	## Host, every tick: the lure (a few times a second).
	func tick() -> void:
		if _on and active():
			var rover := GBLeverRoom.person(lvl, ROVER)
			if rover == null or not rover.is_out():
				active_until = now()  # let out early (unlatched): he's not on ice any more
		super.tick()
		if Engine.get_physics_frames() % 6 == 0:
			step_lure()

	## Host: anything that just landed inside the freezer with the rover near
	## draws him in. Returns the item he went to, or null.
	func step_lure() -> Node3D:
		if heist == null or not heist.is_active() or heist.is_alarm():
			_flying.clear()
			return null
		var lured: Node3D = null
		for it in heist.get_items():
			if not is_instance_valid(it):
				continue
			if it.flying:
				_flying[it] = true
				continue
			if not _flying.has(it):
				continue
			_flying.erase(it)
			if lured == null and lands_inside(it.global_position) and lure(it.global_position):
				lured = it
		return lured

	## Is level point `p` inside the freezer (either layout)?
	func lands_inside(p: Vector3) -> bool:
		var l := lvl.to_local(p)
		return WalkInFreezer.inside(Vector3(-l.x, l.y, l.z) if mirrored else l)

	## Host: the rover, if he's near `at` and free to look, goes to look at it.
	func lure(at: Vector3) -> bool:
		var rover := GBLeverRoom.person(lvl, ROVER)
		if rover == null or rover.is_out() or rover.get("alerted") == true:
			return false
		if not GBSetPiece.near(rover.global_position, at, LURE_R):
			return false
		rover._investigate_point = null  # a fresh look, even if he was on his way to something near
		rover.investigate(at)
		print("[lever] cld_cold: %s goes into the freezer to look" % ROVER)
		heist.heist_event.emit("freezer_lure", {"guard": ROVER})
		return true

	func reset() -> void:
		super.reset()
		_flying.clear()


static func build(lvl: GrandBankLevel) -> void:
	GBLever.add(lvl, CldCold.new(), "CldCold", AT)
