class_name NightPowerCut
extends BankNight
## Bank night: the power cut. FIRE_MIN..FIRE_MAX s into the heist (seeded) the
## lights flicker for WARN_TIME, then go out for DURATION.
##
## While it's out:
## - it's dark: the sun, the ambient light, the ceiling panels and the level's
##   own lamps drop to DARK_LEVEL (every peer, eased over FADE);
## - every camera is down (jammed for DURATION);
## - guards find their way by torch: they see TORCH_VIEW as far (their
##   flashlight cone, which is what they see, shortens to match);
## - nothing electric works: an offer that runs on a tool in ELECTRIC (the
##   thermal drill, the laptop on the panel) becomes "No power", and a hold in
##   progress is lost (BankNights.powered()).
## So it's a window to cross the hall, and a wait at the vault. It happens in
## the alarm too. Play again puts the lights back (cleanup(), show()).

const FIRE_MIN := 50.0
const FIRE_MAX := 80.0
const WARN_TIME := 4.0
const DURATION := 45.0
## How much light is left (the sun, ambient, fittings and lamps).
const DARK_LEVEL := 0.06
const FADE := 0.4
const TORCH_VIEW := 0.6
## Flicker while warning, in Hz (under 3: accessibility).
const FLICKER_HZ := 1.5
const ELECTRIC: Array[String] = ["drill", "laptop"]

## The level's own lamps (not the guards' torches or the cameras') and their
## energy when the power's on.
var _lamps := {}
var _shown := -1.0


func id() -> String:
	return "power_cut"


func brief() -> String:
	return tr("TONIGHT: a power cut is due — bring a friend who can count steps")


func warn_time() -> float:
	return WARN_TIME


func duration() -> float:
	return DURATION


func setup() -> void:
	_lamps.clear()
	_shown = -1.0


func start(rng: RandomNumberGenerator) -> void:
	fire_at = rng.randf_range(FIRE_MIN, FIRE_MAX)
	print("[night] power cut due %d s in" % int(fire_at))


func tick(delta: float) -> void:
	tick_timeline(delta)


func begin() -> bool:
	for c in level.cameras:
		if is_instance_valid(c):
			c.jam(DURATION)
	print("[night] power cut: lights out for %d s" % int(DURATION))
	heist().heist_event.emit("night_power_cut", {})
	return true


func end() -> void:
	print("[night] power cut: the power is back")
	heist().heist_event.emit("night_power_back", {})


func cleanup() -> void:
	fire_at = -1.0


func banner() -> String:
	if nights.stage == BankNights.Stage.WARN:
		return tr("The lights are flickering…")
	if is_on():
		return tr("POWER CUT — cameras are down, drills and laptops are dead (%d s)") % ceili(nights.left)
	return ""


## Pure: how dark it should be (0..1) for a stage, `left` seconds into it.
static func dark_for(stage: int, left: float) -> float:
	if stage == BankNights.Stage.ON:
		return 1.0
	if stage == BankNights.Stage.WARN:
		return 0.6 if sin(left * TAU * FLICKER_HZ) > 0.0 else 0.0
	return 0.0


func show(delta: float) -> void:
	nights.dark = move_toward(nights.dark, dark_for(nights.stage, nights.left), delta / FADE)
	var view := TORCH_VIEW if is_on() else 1.0
	for g in level.guards:
		if is_instance_valid(g):
			g.view_scale = view
	if is_equal_approx(nights.dark, _shown):
		return
	_shown = nights.dark
	if _lamps.is_empty():
		_find_lamps()
	var keep := 1.0 - nights.dark * (1.0 - DARK_LEVEL)
	for lamp: Light3D in _lamps:
		if is_instance_valid(lamp):
			lamp.light_energy = float(_lamps[lamp]) * keep


## Every Light3D the level built itself: not a guard's or camera's (those run
## on batteries) and not the alarm beacons (Lighting drives them).
func _find_lamps() -> void:
	var own: Array = level.guards + level.cameras + level.civilians
	own.append_array(level.alarm_lights)
	for n: Node in level.find_children("*", "Light3D", true, false):
		var at := n
		var skip := false
		while at != null and at != level and not skip:
			skip = at in own
			at = at.get_parent()
		if not skip:
			_lamps[n] = (n as Light3D).light_energy
