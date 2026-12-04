class_name ChargePlug
extends Obstacle
## A concrete plug only the thermal charge shifts (the bank's vault floor;
## tools with personality). The charge is a fictional van tool: no recipe, no
## chemistry. Set it (PLACE_TIME) and its fuse burns down for FUSE_TIME, in
## plain sight: a spark crawling along a cord. On some layouts (will_fizzle,
## from the layout seed; at most once) it fizzles out halfway and anyone has
## to walk back up to it and relight it (RELIGHT_TIME). Then a bang: heard
## within BANG_RADIUS, and whatever anyone within BLAST_RANGE was carrying is
## blown out of their hands. So everyone backs off. The drill is no use here.
## Host-authoritative; `fuse_left` and `fizzled` are synced for the picture.

const PLACE_TIME := 2.0
const FUSE_TIME := 5.0
const RELIGHT_TIME := 1.0
## Chance (per layout) that the fuse fizzles, and how much of it is left then.
const FIZZLE_CHANCE := 40
const FIZZLE_AT := 0.5
const BANG_RADIUS := 18.0
const BLAST_RANGE := 4.0
const BLAST_SPEED := 5.0
const BLAST_LIFT := 4.0
## How far the bang shakes a camera, and the cord's length.
const SHAKE_RANGE := 10.0
const CORD := 0.9

# Synced
var fuse_left := 0.0
var fizzled := false

var _lit_by := 0
var _can_fizzle := false
var _was_open := false
var _t := 0.0
var _sparks: Array[MeshInstance3D] = []
var _cords: Array[MeshInstance3D] = []
var _glow: OmniLight3D


func _ready() -> void:
	super._ready()
	NetUtil.add_sync(self, [".:fuse_left", ".:fizzled"])
	_glow = OmniLight3D.new()
	_glow.name = "Glow"
	_glow.light_color = Color(1.0, 0.6, 0.25)
	_glow.omni_range = 6.0
	_glow.visible = false
	add_child(_glow)
	# The cord and its spark, on both faces of the plug.
	for side: float in [-1.0, 1.0]:
		var cord := MeshInstance3D.new()
		cord.name = "Cord"
		var cm := BoxMesh.new()
		cm.size = Vector3(0.04, 0.04, 0.04)
		var dark := StandardMaterial3D.new()
		dark.albedo_color = Color(0.12, 0.1, 0.08)
		cm.material = dark
		cord.mesh = cm
		cord.visible = false
		cord.set_meta("side", side)
		add_child(cord)
		_cords.append(cord)
		var spark := MeshInstance3D.new()
		spark.name = "Spark"
		var sm := BoxMesh.new()
		sm.size = Vector3(0.12, 0.12, 0.12)
		var hot := StandardMaterial3D.new()
		hot.albedo_color = Color(1.0, 0.8, 0.35)
		hot.emission_enabled = true
		hot.emission = Color(1.0, 0.55, 0.15)
		hot.emission_energy_multiplier = 4.0
		hot.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		sm.material = hot
		spark.mesh = sm
		spark.visible = false
		spark.set_meta("side", side)
		add_child(spark)
		_sparks.append(spark)


func reset() -> void:
	super.reset()
	fuse_left = 0.0
	fizzled = false
	_can_fizzle = false
	_lit_by = 0


## Will the fuse of plug `id` fizzle on this layout? Pure.
static func will_fizzle(layout_seed: int, id: String) -> bool:
	return absi(hash("fizzle:%d:%s" % [layout_seed, id])) % 100 < FIZZLE_CHANCE


## Lit and burning (not fizzled out).
func is_burning() -> bool:
	return fuse_left > 0.0 and not fizzled


func _offer(peer: int) -> Dictionary:
	if fizzled:
		return {"prompt": "Relight the fuse", "time": RELIGHT_TIME, "hint": "It fizzled out"}
	if fuse_left > 0.0:
		return {"prompt": "The fuse is burning: back off!", "time": 0.0, "info_only": true}
	match heist.carried_tool(peer):
		"thermal_charge":
			return {"prompt": "Set the thermal charge on the plug", "time": PLACE_TIME, "hint": "Light it and back off"}
		"drill":
			return {"prompt": "Too thick to drill: it wants a thermal charge", "time": 0.0, "info_only": true}
	return {"prompt": "A concrete plug: a thermal charge would shift it", "time": 0.0, "info_only": true}


func _use(peer: int) -> void:
	if fizzled:
		fizzled = false
		print("[heist] fuse relit on %s" % interact_id)
		heist.heist_event.emit("charge_relit", {"by": peer, "door": interact_id})
		return
	if fuse_left > 0.0 or heist.carried_tool(peer) != "thermal_charge":
		return
	print("[heist] thermal charge set on %s" % interact_id)
	fuse_left = FUSE_TIME
	_lit_by = peer
	_can_fizzle = will_fizzle(int(heist.get("layout_seed")), interact_id)
	heist.heist_event.emit("thermal_charge_lit", {"by": peer, "door": interact_id})


func _physics_process(delta: float) -> void:
	if heist == null or not multiplayer.is_server() or not is_burning() or not heist.is_active():
		return
	fuse_left = maxf(0.0, fuse_left - delta)
	if _can_fizzle and fuse_left <= FUSE_TIME * FIZZLE_AT:
		_can_fizzle = false  # at most once
		fizzled = true
		print("[heist] the fuse fizzled out on %s" % interact_id)
		heist.heist_event.emit("charge_fizzled", {"by": _lit_by, "door": interact_id, "spot": str(name)})
	elif fuse_left <= 0.0:
		_bang()


## Host: it goes off.
func _bang() -> void:
	print("[heist] %s: the charge went off" % interact_id)
	how = "plug_blown"
	for p: Node3D in heist.get_players():
		var id := p.name.to_int()
		var item = heist.carried_item(id)
		if item == null or not Storey.near(p.global_position, global_position, BLAST_RANGE):
			continue
		var away := p.global_position - global_position
		away.y = 0.0
		away = away.normalized() if away.length() > 0.05 else Vector3.BACK
		item.launch(p.global_position + Vector3(0, 1.2, 0), away * BLAST_SPEED + Vector3.UP * BLAST_LIFT)
	var limp = heist.get_limp_bodies() if heist.has_method("get_limp_bodies") else null
	if limp != null:
		limp.blast(global_position, BLAST_RANGE, BLAST_SPEED, BLAST_LIFT)  # bodies lying near go flying (#409)
	var kd = heist.get_knock_downs() if heist.has_method("get_knock_downs") else null
	if kd != null:
		kd.blast(global_position, BLAST_RANGE, BLAST_SPEED, BLAST_LIFT, _lit_by)  # and knocks everyone near flat (#416)
	heist.heist_event.emit("plug_blown", {"by": _lit_by, "wall": interact_id, "spot": str(name)})
	heist.make_noise(global_position, BANG_RADIUS)
	_open()


## Every peer: the cord shortens as the spark crawls up it; a bang shakes
## the cameras of everyone close.
func _process(delta: float) -> void:
	super(delta)
	_t += delta
	var lit := fuse_left > 0.0 and not open
	var left := clampf(fuse_left / FUSE_TIME, 0.0, 1.0) * CORD
	var depth := _depth() / 2.0 + 0.06
	var along := _along()
	var out := Vector3(-along.z, 0, along.x)
	for i in _cords.size():
		var side: float = _cords[i].get_meta("side")
		var base := out * depth * side + Vector3(0, -0.4, 0)
		_cords[i].visible = lit
		_sparks[i].visible = lit and not fizzled
		if lit:
			(_cords[i].mesh as BoxMesh).size = Vector3(0.04, maxf(left, 0.02), 0.04)
			_cords[i].position = base + Vector3(0, -left / 2.0, 0)
			_sparks[i].position = base + Vector3(0, -left, 0)
			_sparks[i].scale = Vector3.ONE * (0.8 + 0.4 * sin(_t * 37.0 + i))
	_glow.visible = lit and not fizzled
	if _glow.visible:
		_glow.position = Vector3(0, -0.4 - left, 0)
		_glow.light_energy = 2.0 + 1.0 * sin(_t * 13.0) + 0.5 * sin(_t * 31.0)
	if open and not _was_open and how == "plug_blown":
		_shake_nearby()
	_was_open = open


func _shake_nearby() -> void:
	var p: Node3D = heist.get_player(multiplayer.get_unique_id()) if heist != null else null
	var feel := p.get_node_or_null("CameraFeel") as CameraFeel if p != null else null
	if feel != null and p.global_position.distance_to(global_position) <= SHAKE_RANGE:
		feel.drill_shake = 2.0  # half a second of it


## The box's thin side (the wall's thickness) and the direction it runs.
func _depth() -> float:
	var s := ObstacleLooks.box_size(self, Vector3(1.4, 3.0, 0.3))
	return minf(s.x, s.z)


func _along() -> Vector3:
	var s := ObstacleLooks.box_size(self, Vector3(1.4, 3.0, 0.3))
	return Vector3.RIGHT if s.x >= s.z else Vector3.BACK
