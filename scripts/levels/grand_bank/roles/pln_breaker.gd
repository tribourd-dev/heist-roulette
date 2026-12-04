extends RefCounted
## PLN, the plant deck on the roof (vault routes #495; spec section 3b): the
## breaker. Hold E 3 s and the bank's power trips for 60 s: every camera dark
## (GBLever.blind_cameras) and the cart hatch's laser off (lasers_off), with
## the building on emergency lighting (the ambient light at 40% on every peer,
## from the synced `active_until`). Once a heist. The thunk is heard 10 m off,
## and GuardWing climbs up to reset it when the power's back (the checker).

## The breaker box (unmirrored floor point).
const AT := Vector3(-16.0, 11.1, -34.0)
## Emergency lighting: the ambient light's share while the power's off.
const DIM := 0.4


class PlnBreaker:
	extends GBLever
	const BANNER_TEXT := "Blackout: the bank is on emergency lighting"
	const TRIP_TEXT := "Trip the breaker"
	var banner_text := BANNER_TEXT
	## Every peer: the world's environment, and the ambient energy last written (-1: none).
	var _env: Environment
	var _wrote := -1.0

	func _init() -> void:
		lever_id = "pln_breaker"
		use_time = 3.0
		window = 60.0
		cooldown = 0.0
		uses = 1
		noise = 10.0
		checker = "GuardWing"
		prompt = TRIP_TEXT
		process_priority = 100  # after Lighting has set this frame's ambient light

	func build_look() -> void:
		# A grey breaker cabinet with a big red handle (placeholder boxes).
		boxes("BreakerBox", [[Vector3(0, 0.9, 0), Vector3(0.9, 1.8, 0.4)]], Color(0.45, 0.47, 0.45), false, 30.0)  # i18n-ignore (node names)
		boxes("BreakerHandle", [[Vector3(0.25, 1.2, 0.26), Vector3(0.08, 0.35, 0.08)]], Color(0.85, 0.15, 0.1), false, 30.0)  # i18n-ignore (node names)
		target_body("pln_breaker", "Breaker", Vector3(0, 1.1, 0.25), Vector3(0.9, 0.8, 0.3))  # i18n-ignore (node names)

	func _apply(_by: int) -> void:
		GBLever.blind_cameras(lvl, window)
		GBLever.lasers_off(lvl, window)

	## Every peer: emergency lighting while the window runs. Lighting writes the
	## ambient light every frame; this runs after it and scales that by DIM,
	## and puts it back afterwards if Lighting doesn't.
	func _process(_delta: float) -> void:
		var env := environment()
		if env == null:
			return
		if active():
			if not is_equal_approx(env.ambient_light_energy, _wrote):
				env.ambient_light_energy *= DIM
				_wrote = env.ambient_light_energy
		elif _wrote >= 0.0:
			_restore()

	func _restore() -> void:
		if _env != null and is_equal_approx(_env.ambient_light_energy, _wrote):
			_env.ambient_light_energy = _wrote / DIM
		_wrote = -1.0

	## The world's environment (main.tscn's WorldEnvironment), or null.
	func environment() -> Environment:
		if _env == null and is_inside_tree():
			var scene := get_tree().current_scene
			var we: WorldEnvironment = scene.get_node_or_null("WorldEnvironment") as WorldEnvironment if scene != null else null
			if we == null:
				var found := get_tree().root.find_children("*", "WorldEnvironment", true, false)
				we = found[0] as WorldEnvironment if not found.is_empty() else null
			_env = we.environment if we != null else null
		return _env

	func reset() -> void:
		super.reset()
		if _wrote >= 0.0:
			_restore()


static func build(lvl: GrandBankLevel) -> void:
	GBLever.add(lvl, PlnBreaker.new(), "PlnBreaker", AT)
