class_name HSVaultFloor
extends DrillWall
## The vault's floor seen from the old mine underneath (#830): a patch of the
## vault's underside, marked, over the crate platform in the chamber under the
## vault (HSRooms UVL). The game's own drill job (DrillHeat: the heat meter, the
## red zone, the jump-off, a teammate bracing), but a whole floor: WORK seconds
## of drilling, four times the vault door's thermal lock. Through, it is gone
## for good: a real hole in the vault's floor (the obstacle's collision off, its
## box hidden), the rim and the rubble shown and the rope ladder up through it
## live (HSMineBreach builds them and asks `open`).
##
## Heard upstairs (host-authoritative, tuned by the constants below):
## - every NOISE_EVERY s of drilling the vault floor rings: a noise at the
##   hole's top, ABOVE_HUM_RADIUS while the drill runs cool, ABOVE_RED_RADIUS
##   while it bucks (that reaches the vault lobby's guard), so guards come
##   to look;
## - and the rumble, a 0..1 meter: while a guard on duty is within LISTEN_RADIUS
##   (on the vault level or the floor above) it rises RUMBLE_HUM a second of
##   drilling, RUMBLE_RED a second in the red, and falls RUMBLE_COOL a second
##   otherwise. Full, he has heard enough: the alarm. Careful bursts (or a brace)
##   stay under it; holding the drill through its bucking doesn't.
## Players see the rumble as the drill's prompt (hold_status) once it passes
## RUMBLE_WARN. `rumble` is synced.
##
## Reached only standing on the platform right under it (in_reach, via
## _in_range: DrillHeat and request_interact both ask it); from inside the vault
## it offers nothing. Play again: shut, the rumble at zero (Obstacle.reset).

const ID := "vault_floor"
## Seconds of drilling: DrillHeat.WORK (the thermal lock) is 7.5.
const WORK := 30.0
## The vault floor rings this far (m, through walls) for each second's drilling.
const ABOVE_HUM_RADIUS := 10.0
const ABOVE_RED_RADIUS := 22.0
const NOISE_EVERY := 1.0
## A guard this close on the flat (m), and within LISTEN_DY in height of the
## vault's floor (the vault level, the archive above), feeds the rumble.
const LISTEN_RADIUS := 22.0
const LISTEN_DY := 4.5
## The rumble per second: drilling cool, drilling in the red, and its fall when nobody drills.
const RUMBLE_HUM := 1.0 / 60.0
const RUMBLE_RED := 1.0 / 8.0
const RUMBLE_COOL := 1.0 / 90.0
## From here the driller is warned.
const RUMBLE_WARN := 0.5
const ALARM_TEXT := "A guard heard drilling under the vault floor!"
## Flat reach from the mark's centre to the driller's feet (m), and how far
## under the platform's top the feet may be (a crouch, a step off its edge).
const REACH_FLAT := 1.7
const REACH_BELOW := 0.3
const REACH_ABOVE := 0.6

## Seconds of drilling this job takes (DrillHeat.work_of reads it).
var drill_work := WORK
## World y of the platform's top (where the driller stands) and of the vault's floor.
var platform_y := 0.0
var floor_y := 0.0
## What shows once it's through (the rim, the rubble, the rope ladder: HSMineBreach), and the
## ladder's climb volume, live only then (`ladder_box`: its volume, level space, mirrored).
var shown_open: Array[Node3D] = []
var ladder: Ladder
var ladder_box := AABB()

# Synced
var rumble := 0.0

var _noise_t := 0.0


func _ready() -> void:
	super._ready()
	NetUtil.add_sync(self, [".:rumble"])


func reset() -> void:
	super.reset()
	rumble = 0.0
	_noise_t = 0.0


## Every peer, from the synced `open`: the hole's rim, rubble and ladder (late joiners too).
func _process(delta: float) -> void:
	super._process(delta)
	for n in shown_open:
		if is_instance_valid(n) and n.visible != open:
			n.visible = open
	if ladder != null:
		ladder.box = ladder_box if open else AABB()


## The middle of the hole, on the vault's floor (world).
func top_point() -> Vector3:
	return Vector3(global_position.x, floor_y, global_position.z)


## Is someone whose feet are at `pos` (world) standing on the platform under the mark? Pure on its fields.
func in_reach(pos: Vector3) -> bool:
	var flat := Vector2(pos.x - global_position.x, pos.z - global_position.z).length()
	return flat <= REACH_FLAT and pos.y >= platform_y - REACH_BELOW and pos.y <= platform_y + REACH_ABOVE


func _in_range(pos: Vector3) -> bool:
	return in_reach(pos)


func _offer(peer: int) -> Dictionary:
	var p: Node3D = heist.get_player(peer)
	if p == null or p.global_position.y > floor_y - 1.0:
		return {}  # from the vault it's just floor
	if not in_reach(p.global_position):
		return {"prompt": "The vault's floor, overhead: climb on the crates to reach it", "time": 0.0, "info_only": true}
	var o := super._offer(peer)
	if str(o.get("hold_action", "")).begins_with("drill:"):
		o.merge({"prompt": "Drill up through the vault's floor", "hint": "A whole floor: slow, hot and heard upstairs"}, true)
	elif o.get("info_only", false) and not str(o.get("prompt", "")).begins_with("Brace"):  # i18n-ignore (a match, not text)
		return {"prompt": "The vault's underside: a thermal drill would get through. Slowly", "time": 0.0, "info_only": true}
	return o


func hold_status(peer: int) -> Dictionary:
	var out := super.hold_status(peer)
	if not out.is_empty() and rumble >= RUMBLE_WARN and not str(out.get("prompt", "")).begins_with("It's bucking"):  # i18n-ignore (a match, not text)
		out.merge({"prompt": "Drilling… they can hear it upstairs!"}, true)
	return out


func drilled_through(by: int) -> void:
	print("[hs-mine] the vault floor is through (rumble %.2f)" % rumble)
	heist.heist_event.emit("wall_drilled", {"by": by, "wall": interact_id})
	heist.make_noise(top_point(), NOISE_RADIUS)
	_open()


## The rumble after `delta` s: `drilling` (in the `red`) with a guard `listening`. Pure.
static func rumble_step(r: float, drilling: bool, red: bool, listening: bool, delta: float) -> float:
	if drilling and listening:
		return minf(1.0, r + (RUMBLE_RED if red else RUMBLE_HUM) * delta)
	if drilling:
		return r
	return maxf(0.0, r - RUMBLE_COOL * delta)


## Is a guard on duty near enough above to hear it? Host.
func listener() -> Node3D:
	var top := top_point()
	for g in heist.get("_guards"):
		if not is_instance_valid(g) or g.is_out():
			continue
		var at: Vector3 = (g as Node3D).global_position
		if absf(at.y - top.y) <= LISTEN_DY and Vector2(at.x - top.x, at.z - top.z).length() <= LISTEN_RADIUS:
			return g
	return null


func _physics_process(delta: float) -> void:
	if heist == null or open or not multiplayer.is_server() or not heist.is_active():
		return
	var heat := _heat()
	if heat == null:
		return
	var job: Dictionary = heat.jobs.get(interact_id, {})
	var by := int(job.get("by", 0))
	var drilling := by != 0
	var red := DrillHeat.in_red(float(job.get("h", 0.0)))
	var r := rumble_step(rumble, drilling, red, drilling and listener() != null, delta)
	if not is_equal_approx(r, rumble):
		rumble = r
	if drilling:
		_noise_t -= delta
		if _noise_t <= 0.0:
			_noise_t = NOISE_EVERY
			heist.make_noise(top_point(), ABOVE_RED_RADIUS if red else ABOVE_HUM_RADIUS)
	if rumble >= 1.0 and not heist.is_alarm():
		print("[hs-mine] the rumble's full: a guard heard the drill")
		heist.raise_alarm(ALARM_TEXT, by)
