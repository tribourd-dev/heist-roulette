class_name Sting
extends Node3D
## The sting (#515, docs/superpowers/specs/2026-12-03-informant-design.md "The
## sting"). A child of heist.gd. Once the informant has called their contact
## from a pay phone (Informant.make_call), a host-only clock runs:
##
## - at TELL_AT s an unmarked florist van ("Petal Pushers", a periscope on the
##   roof) parks in sight of the getaway van, at the level's sting_spot(), and
##   stays there: the crew's warning that someone made a call;
## - at STING_SETUP s the sting is in place (in_place()): from then on the van
##   leaving with the informant aboard is the saboteur's win (task 5).
##
## The alarm doesn't cancel it. Nothing on the HUD. Only the van's being there
## (`shown`) is synced, so every peer sees it; the clock stays on the host.
## Reset on Play again.

const STING_SETUP := 75.0
const TELL_AT := 25.0

const NetUtil := preload("res://scripts/net_util.gd")

var heist: Node

# Synced: the florist van is parked (the tell).
var shown := false

var _clock := -1.0  # host: seconds since the call; -1 = no call this heist
var _van: Node3D
var _parked_for := ""  # the level (and mirroring) the van was parked for


func _ready() -> void:
	NetUtil.add_sync(self, [".:shown"])
	Network.session_ended.connect(_forget)  # a client that leaves doesn't keep the van


## Every peer: the session ended: nothing of it stays parked in the world.
func _forget() -> void:
	_clock = -1.0
	shown = false
	_apply()


## Host: the informant got through to their contact. One call is enough: a
## second start keeps the first clock.
func start() -> void:
	if _clock < 0.0:
		_clock = 0.0


## Host: has the call been made this heist?
func called() -> bool:
	return _clock >= 0.0


## Host: is the sting in place (STING_SETUP s after the call)?
func in_place() -> bool:
	return _clock >= STING_SETUP


## Host: seconds since the call (-1: none). For dev runs and tests.
func clock() -> float:
	return _clock


## Host: jump a running clock on to `seconds` since the call (never back): the
## tutorial's short wait (#518). The tell and in_place() follow on the next tick.
func skip_to(seconds: float) -> void:
	if _clock >= 0.0 and seconds > _clock:
		_clock = seconds - 0.001


func reset() -> void:
	_clock = -1.0
	shown = false
	_apply()


## Host: the clock runs while the heist does (casing, alarm, assault alike).
func tick(delta: float) -> void:
	if _clock < 0.0:
		return
	_clock += delta
	if _clock >= TELL_AT and not shown:
		shown = true
		if Network.dev_log_positions:
			print("[sting] the florist van parked")
	if _clock - delta < STING_SETUP and _clock >= STING_SETUP:
		if Network.dev_log_positions:
			print("[sting] in place")
		var inf = heist.get_informant() if heist != null and heist.has_method("get_informant") else null
		if inf != null:
			inf.sting_placed()  # only the informant's corner says so


func _physics_process(delta: float) -> void:
	if is_inside_tree() and multiplayer.is_server() and heist != null and heist.is_active():
		tick(delta)


func _process(_delta: float) -> void:
	if shown != (_van != null and _van.visible) or (shown and _level_key() != _parked_for):
		_apply()  # also when the level arrives or changes after `shown` (a late joiner, Play again)


func _level_key() -> String:
	var lvl = heist.get("level") if heist != null else null
	if lvl == null or not is_instance_valid(lvl):
		return ""
	return "%d:%s" % [lvl.get_instance_id(), lvl.get("mirrored")]


## Every peer: park or clear the florist van to match `shown`.
func _apply() -> void:
	if not shown:
		if _van != null:
			_van.visible = false
		return
	var spot := Transform3D(Basis.IDENTITY, Vector3(Level.STING_X, 0, DispatchVan.REAR_Z))
	if heist != null and heist.get("level") != null and heist.level.has_method("sting_spot"):
		spot = heist.level.sting_spot()
	if _van == null:
		_van = florist_van()
		add_child(_van)
	_van.global_transform = spot
	_van.visible = true
	_parked_for = _level_key()


## The ending line the Informant adds to the reveal (#517), packed, or "".
## Pure. `failed`: the heist ended FAILED (busted, SWAT, everyone down);
## `in_van`: the informant was in the van (escaped), free or held down.
static func result_line(winner: String, failed: bool, saboteur: int, in_place: bool, informant_aboard: bool,
		in_van := false) -> String:
	if saboteur == -1:
		return ""
	if winner == "saboteur":
		return I18n.pack("Pulled over three blocks from the bank: the informant wins.")
	if winner == "crew" and in_place and not informant_aboard:
		if in_van:
			return I18n.pack("The informant was held down in the van: the crew wins.")
		return I18n.pack("The informant was left behind: the crew wins.")
	if failed and winner == "none":
		return I18n.pack("The bank wins.")
	return ""


## The placeholder florist van (docs/ASSET_MANIFEST.md): a recoloured van box,
## a periscope on its roof and a sign. Seen, not solid: it pulls up where a
## player may be standing, so it never boxes anyone in.
static func florist_van() -> Node3D:
	var v := Node3D.new()
	v.name = "FloristVan"
	var body := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(2.3, 2.5, 5.6)
	body.mesh = bm
	body.position = Vector3(0, 1.45, 2.8)
	body.material_override = _mat(Color("#e9e1ec"))
	v.add_child(body)
	var cab := MeshInstance3D.new()
	var cm := BoxMesh.new()
	cm.size = Vector3(2.2, 1.7, 1.7)
	cab.mesh = cm
	cab.position = Vector3(0, 1.05, 6.45)
	cab.material_override = _mat(Color("#c7bccc"))
	v.add_child(cab)
	var scope := MeshInstance3D.new()
	var sm := CylinderMesh.new()
	sm.top_radius = 0.07
	sm.bottom_radius = 0.07
	sm.height = 0.7
	scope.mesh = sm
	scope.position = Vector3(0.4, 3.05, 1.6)
	scope.material_override = _mat(Color("#303f3e"))
	v.add_child(scope)
	var eye := MeshInstance3D.new()
	var em := BoxMesh.new()
	em.size = Vector3(0.16, 0.14, 0.26)
	eye.mesh = em
	eye.position = Vector3(0.4, 3.4, 1.72)
	eye.material_override = _mat(Color("#303f3e"))
	v.add_child(eye)
	for side in [-1.0, 1.0]:
		var sign := Label3D.new()
		sign.text = "PETAL PUSHERS\n" + I18n.t("Fresh flowers, fast")
		sign.font_size = 72
		sign.outline_size = 8
		sign.modulate = Color("#d0457a")
		sign.position = Vector3(side * 1.17, 1.7, 2.8)
		sign.rotation.y = side * PI / 2.0
		sign.double_sided = false
		v.add_child(sign)
	return v


static func _mat(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	return m
