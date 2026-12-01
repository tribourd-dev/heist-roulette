class_name BankNight
extends RefCounted
## One bank night (BankNights): something on the map that changes where the
## crew walks tonight. Subclasses override the hooks; the framework
## (bank_nights.gd) owns the synced state (`stage`, `left`, `marks`) and calls:
##
## - setup(): every peer, while the bank builds (before the navmesh bakes), so
##   what it adds is the same everywhere and guards path round it.
## - start(rng): host, when the heist starts (`rng` is seeded from the layout).
## - tick(delta): host, every physics tick of a running heist.
## - show(delta): every peer, every frame (visuals from the synced state).
## - cleanup(): host, on Play again (and before a new layout).
##
## A timed night (the power cut, the fire drill) sets `fire_at` in start() and
## calls tick_timeline(): WAIT -> WARN (warn_time) -> ON (duration) -> OVER,
## with begin() / end() on the host as the ON stage starts and stops.

var nights: BankNights
var level: Level
## Host: seconds into the heist when a timed night goes off (< 0 = not timed).
var fire_at := -1.0


func id() -> String:
	return ""


## The brief panel's line at staging ("TONIGHT: ..."): what to plan around.
func brief() -> String:
	return ""


func setup() -> void:
	pass


func start(_rng: RandomNumberGenerator) -> void:
	pass


func tick(_delta: float) -> void:
	pass


func show(_delta: float) -> void:
	pass


func cleanup() -> void:
	pass


## A HUD line while it's going on ("" = none). Every peer.
func banner() -> String:
	return ""


## Interaction provider hooks: {} = nothing to offer for `target`.
func offer(_target: String, _peer: int) -> Dictionary:
	return {}


## Host: `peer` finished the hold on `target` (already checked).
func use(_target: String, _peer: int) -> void:
	pass


## Where `target` is, for the host's range check, or null.
func target_position(_target: String):
	return null


# --- Timed nights ---------------------------------------------------------------------

func warn_time() -> float:
	return 0.0


func duration() -> float:
	return 0.0


## Host: the ON stage starts. False = not tonight after all (it's over).
func begin() -> bool:
	return true


## Host: the ON stage ended (ran out, or cut short).
func end() -> void:
	pass


func heist() -> Node:
	return nights.heist


func is_on() -> bool:
	return nights.stage == BankNights.Stage.ON


## Host: one tick of the timeline.
func tick_timeline(delta: float) -> void:
	match nights.stage:
		BankNights.Stage.WAIT:
			if fire_at >= 0.0 and heist().heist_seconds >= fire_at - warn_time():
				nights.stage = BankNights.Stage.WARN
				nights.left = warn_time()
		BankNights.Stage.WARN:
			nights.left = maxf(0.0, nights.left - delta)
			if nights.left <= 0.0:
				if begin():
					nights.stage = BankNights.Stage.ON
					nights.left = duration()
				else:
					nights.stage = BankNights.Stage.OVER
		BankNights.Stage.ON:
			nights.left = maxf(0.0, nights.left - delta)
			if nights.left <= 0.0:
				stop()


## Host: end the ON stage now.
func stop() -> void:
	if nights.stage == BankNights.Stage.ON:
		end()
	nights.stage = BankNights.Stage.OVER
	nights.left = 0.0


# --- Building helpers (placeholder visuals from primitives) -----------------------------

## A point in the level's layout (x flips when mirrored).
func m(v: Vector3) -> Vector3:
	return Vector3(-v.x, v.y, v.z) if level.mirrored else v


## An unshaded label that faces the camera.
func label(parent: Node, text: String, at: Vector3, color: Color, size := 48) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.position = at
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.font_size = size
	l.outline_size = 10
	l.modulate = color
	parent.add_child(l)
	return l


## A mesh with its own material (not merged into the level's static batches).
func mesh(parent: Node, shape: PrimitiveMesh, at: Vector3, color: Color, glow := 0.0) -> MeshInstance3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	if glow > 0.0:
		mat.emission_enabled = true
		mat.emission = color
		mat.emission_energy_multiplier = glow
	shape.material = mat
	var mi := MeshInstance3D.new()
	mi.mesh = shape
	mi.position = at
	mi.set_meta("no_batch", true)
	parent.add_child(mi)
	return mi
