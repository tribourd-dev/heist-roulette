class_name RollUpDoor
extends Obstacle
## A padlocked roll-up loading door (Desert Chemical Supply, #259). From outside:
## - the thermal charge (a fictional van tool: no recipe, no chemistry) is set on
##   the lock in PLACE_TIME, then burns for BURN_TIME. Quiet, but bright: any
##   guard or camera with a line of sight to the glow (GLOW_POINT on the door's
##   outer face) gets suspicious, and one that keeps it in view for NOTICE_TIME
##   raises the alarm. A guard who sees it also walks over to look. Then the
##   lock is slag and the door rolls up.
## - the thermal drill grinds the lock out: slow and heard far off.
## From inside (the warehouse side, `inside` direction) anyone unlatches and
## raises it by hand: so a crew in by the roof or the culvert can wheel a drum out.
## Host-authoritative; `burn_left` is synced so every peer draws the glow.

const PLACE_TIME := 2.0
const BURN_TIME := 8.0
const DRILL_TIME := 14.0
const RAISE_TIME := 3.0
const DRILL_NOISE := 16.0
const RAISE_NOISE := 7.0
## Seconds a watcher must keep the glow in view before it's an alarm.
const NOTICE_TIME := 1.5
## Where the glow is, from the door's centre: on the lock, low on the outside face.
const GLOW_HEIGHT := -0.9
const GUARD_ALARM_TEXT := "A guard spotted the burning lock!"
const CAMERA_ALARM_TEXT := "A security camera caught the burning lock!"

## Unit vector from the door towards the warehouse (unmirrored levels set it; z only).
var inside := Vector3(0, 0, -1)

# Synced
var burn_left := 0.0

## Host: watcher node -> seconds it has had the glow in view.
var _seen := {}
## Host: who set the charge (the burn-through is theirs, for objectives and the sound).
var _lit_by := 0
var _glow: OmniLight3D
var _spark: MeshInstance3D
var _t := 0.0


func _ready() -> void:
	super._ready()
	NetUtil.add_sync(self, [".:burn_left"])
	_glow = OmniLight3D.new()
	_glow.name = "Glow"
	_glow.light_color = Color(1.0, 0.55, 0.2)
	_glow.omni_range = 9.0
	_glow.light_energy = 0.0
	_glow.visible = false
	add_child(_glow)
	_spark = MeshInstance3D.new()
	_spark.name = "Spark"
	var sm := BoxMesh.new()
	sm.size = Vector3(0.35, 0.35, 0.35)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(1.0, 0.75, 0.3)
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.5, 0.15)
	mat.emission_energy_multiplier = 4.0
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sm.material = mat
	_spark.mesh = sm
	_spark.visible = false
	add_child(_spark)


func reset() -> void:
	super.reset()
	burn_left = 0.0
	_seen.clear()


## The glow's world position: on the lock, just outside the door's face.
func glow_point() -> Vector3:
	return global_position + Vector3(0, GLOW_HEIGHT, 0) - inside * 0.35


## Is floor point `pos` on the warehouse side of the door? Pure.
static func is_inside(door: Vector3, inside_dir: Vector3, pos: Vector3) -> bool:
	return (pos - door).dot(inside_dir) > 0.0


func is_burning() -> bool:
	return burn_left > 0.0


func _offer(peer: int) -> Dictionary:
	if is_burning():
		return {"prompt": "The charge is burning through the lock…", "time": 0.0, "info_only": true}
	var p: Node3D = heist.get_player(peer)
	if p != null and is_inside(global_position, inside, p.global_position):
		return {"prompt": "Unlatch and raise the door", "time": RAISE_TIME}
	match heist.carried_tool(peer):
		"thermal_charge":
			return {"prompt": "Set the thermal charge on the lock", "time": PLACE_TIME, "hint": "It burns bright: keep it out of sight"}
		"drill":
			return {"prompt": "Drill out the padlock (loud)", "time": DRILL_TIME, "tool": "drill", "hint": "A thermal charge is quicker and quiet"}
	return {"prompt": "A heavy padlock: it needs burning or drilling out", "time": 0.0, "info_only": true}


func _use(peer: int) -> void:
	var p: Node3D = heist.get_player(peer)
	if p != null and is_inside(global_position, inside, p.global_position):
		heist.heist_event.emit("rollup_raised", {"by": peer, "door": interact_id})
		heist.make_noise(global_position, RAISE_NOISE)
		_open()
		return
	match heist.carried_tool(peer):
		"thermal_charge":
			print("[heist] thermal charge set on %s" % interact_id)
			burn_left = BURN_TIME
			_lit_by = peer
			_seen.clear()
			heist.heist_event.emit("thermal_charge_lit", {"by": peer, "door": interact_id})
		"drill":
			heist.heist_event.emit("rollup_drilled", {"by": peer, "door": interact_id})
			heist.make_noise(global_position, DRILL_NOISE)
			_open()


## Host: the burn ticks down, and anyone who can see it notices.
func _physics_process(delta: float) -> void:
	if not is_burning() or heist == null or not multiplayer.is_server():
		return
	if not heist.is_active():
		return
	burn_left = maxf(0.0, burn_left - delta)
	_watch(delta)
	if burn_left <= 0.0:
		print("[heist] %s: the lock burned through" % interact_id)
		heist.heist_event.emit("rollup_burned", {"by": _lit_by, "door": interact_id, "spot": str(name)})
		_open()


## Host: guards and cameras with the glow in view build up to the alarm.
func _watch(delta: float) -> void:
	if heist.is_alarm():
		return
	var point := glow_point()
	for g in heist.get_guards():
		if not is_instance_valid(g) or g.is_out() or not g.sees(point):
			_seen.erase(g)
			continue
		if not _seen.has(g):
			g.search(point)  # "what's that light?": he walks over
		_bump(g, delta)
	for c in (heist.level.cameras if heist.level != null else []):
		if not is_instance_valid(c) or not heist.cameras_on or c.is_jammed() or not c.sees_point(point):
			_seen.erase(c)
			continue
		_bump(c, delta)


func _bump(watcher: Node, delta: float) -> void:
	var t: float = _seen.get(watcher, 0.0) + delta * float(Difficulty.value(Difficulty.of(heist), "detect"))
	_seen[watcher] = t
	watcher.suspicion = maxf(watcher.suspicion, minf(1.0, t / NOTICE_TIME))  # the "?" shows it
	if t >= NOTICE_TIME:
		heist.raise_alarm(GUARD_ALARM_TEXT if watcher in heist.get_guards() else CAMERA_ALARM_TEXT, _lit_by)


## Every peer: the glow flickers while it burns; open, the door rolls up.
func _process(delta: float) -> void:
	collision_layer = 0 if open else 1
	_t += delta
	var burning := is_burning()
	_glow.visible = burning
	_spark.visible = burning
	if burning:
		_glow.global_position = glow_point()
		_spark.global_position = glow_point()
		_glow.light_energy = 3.0 + 1.2 * sin(_t * 13.0) + 0.6 * sin(_t * 31.0)
	var mesh := get_node_or_null("Mesh") as Node3D
	if mesh:
		var target := Level.WALL_H * 0.85 if open else 0.0
		mesh.position.y = move_toward(mesh.position.y, target, delta * 2.5)
		mesh.visible = not (open and is_equal_approx(mesh.position.y, target))
