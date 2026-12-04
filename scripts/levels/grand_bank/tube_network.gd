class_name TubeNetwork
extends GBSetPiece
## The pneumatic tubes (Grand Bank set piece 2; stage 4, #354; spec section 5).
## Six stations (the teller aisle, the cash office, the mail room, the trading
## floor, the president's office, the counting room) and the Exchange's dial on
## the Tube Exchange's dispatch (the owner's Codex machine, GBLandmarks).
##
## Post light loot into any station (hold E with it in hand): it rides a
## capsule up its pipe, across the atrium in a glass pipe everyone can see,
## through the Exchange and down to wherever the dial points (default: the
## cash office). It lands with a THUNK (ARRIVE_NOISE): a guard within earshot
## comes to look. Anyone can turn the dial, the saboteur too.
##
## Blooper events: `tube_sent`, and `tube_wrong_room` when the capsule lands
## somewhere its sender didn't send it (someone turned the dial while it was in
## the pipes) or right beside a guard.
##
## Host-authoritative: the dial is synced; the loot's own position is synced
## (it rides the capsule), and it's locked while it's in the pipes.

## Station id -> [floor point (unmirrored), the way it faces (into the room)].
const STATIONS := {
	"TLR": [Vector3(-11.7, 0, -22.0), Vector3(1, 0, 0)],
	"CSH": [Vector3(-11.7, 0, -31.0), Vector3(1, 0, 0)],
	"MAI": [Vector3(-22.5, 0, -24.4), Vector3(0, 0, -1)],
	"TRD": [Vector3(-26.0, 3.7, -23.6), Vector3(0, 0, 1)],  # the north wall (the west wall is the 2b outline)
	"PRS": [Vector3(19.6, 7.4, -8.4), Vector3(-1, 0, 0)],  # off the president's stair's railing (z -9): a capsule landed in it (#498)
	"CNT": [Vector3(27.6, -3.7, -25.0), Vector3(-1, 0, 0)],
	"VLB": [Vector3(4.0, -3.7, -47.6), Vector3(0, 0, 1)],  # vault routes (#498): the vault lobby, by the vault stair
}
## The dial's order (index 1, the cash office, is where it points at the start).
const ORDER: Array[String] = ["TLR", "CSH", "MAI", "TRD", "PRS", "CNT", "VLB"]
const DEFAULT_DIAL := 1
const NAMES := {"TLR": {"name": "the teller aisle"}, "CSH": {"name": "the cash office"}, "MAI": {"name": "the mail room"},
	"TRD": {"name": "the trading floor"}, "PRS": {"name": "the president's office"}, "CNT": {"name": "the counting room"},
	"VLB": {"name": "the vault lobby"}}
## The dial, beside the Codex dispatch on the Tube Exchange's north wall.
const DIAL_AT := Vector3(-24.4, 3.7 + 1.25, -35.55)
## The glass pipe across the atrium (first floor, under the bridge's level).
const PIPE_Y := 6.2
const PIPE_Z := -14.5
const PIPE_X := 12.0
const EXCHANGE := Vector3(-25.5, 3.7 + 2.9, -35.4)
const SPEED := 12.0
const POST_TIME := 0.8
const ARRIVE_NOISE := 5.0
const DIAL_TIME := 0.4
const STATION_SIZE := Vector3(0.5, 1.3, 0.5)

# Synced
var dial := DEFAULT_DIAL
## Where it points at the start of every heist (GBVariants' `tubes`).
var start_dial := DEFAULT_DIAL

## Host: in flight: [{item, path (PackedVector3Array, level space), d (m done), from, to, by, dial_at_send}].
var _flights: Array = []
var _dial_label: WorldSign
var _capsules: Array[MeshInstance3D] = []


func _ready() -> void:
	super._ready()
	NetUtil.add_sync(self, [".:dial"])


func reset() -> void:
	dial = start_dial
	_flights.clear()


## Every peer: the stations, the dial and the pipes (placeholders: ASSET_MANIFEST).
func build_look() -> void:
	var pipe: Array = []
	var frames: Array = []
	for id: String in STATIONS:
		var at: Vector3 = STATIONS[id][0]
		var top := at.y + Storey.HEIGHT
		target_body("tube:" + id, "TubeStation" + id, at + Vector3(0, STATION_SIZE.y / 2.0, 0), STATION_SIZE, true)
		frames.append([at + Vector3(0, STATION_SIZE.y / 2.0, 0), STATION_SIZE])
		pipe.append([Vector3(at.x, (at.y + STATION_SIZE.y + top) / 2.0, at.z), Vector3(0.2, top - at.y - STATION_SIZE.y, 0.2)])
		flat_sign("TubeSign" + id, I18n.t("TUBE STATION"), at + Vector3(0, 1.6, 0.1), 0.0, 20)
		flat_sign("TubeSignBack" + id, I18n.t("TUBE STATION"), at + Vector3(0, 1.6, -0.1), PI, 20)
	pipe.append([Vector3(0, PIPE_Y, PIPE_Z), Vector3(PIPE_X * 2.0, 0.22, 0.22)])  # across the atrium
	boxes("TubeFrames", frames, Color(0.55, 0.42, 0.2), false, 30.0)
	boxes("TubePipes", pipe, Color(0.7, 0.9, 1.0, 0.28), true, 60.0)
	target_body("tube_dial", "TubeDial", DIAL_AT, Vector3(0.5, 0.5, 0.3), false)
	boxes("TubeDialFace", [[DIAL_AT, Vector3(0.45, 0.45, 0.08)]], Color(0.85, 0.75, 0.4), false, 20.0)
	_dial_label = standing_sign("TubeDialLabel", "", DIAL_AT + Vector3(0, 0.4, 0), DIAL_AT.y + 0.25, 0.0, 24)


# --- Pure (tested) -------------------------------------------------------------------

## The dial after a turn. Pure.
static func turned(d: int) -> int:
	return (d + 1) % ORDER.size()


## The capsule's way (unmirrored, level space) from station `from` to `to`:
## up its pipe, across the atrium, through the Exchange, and down. Pure.
static func route(from: String, to: String) -> PackedVector3Array:
	var a: Vector3 = STATIONS[from][0]
	var b: Vector3 = STATIONS[to][0]
	var near_end := Vector3(-PIPE_X if a.x < 0.0 else PIPE_X, PIPE_Y, PIPE_Z)
	var far_end := Vector3(-near_end.x, PIPE_Y, PIPE_Z)
	return PackedVector3Array([
		a + Vector3(0, STATION_SIZE.y, 0), Vector3(a.x, a.y + Storey.HEIGHT - 0.3, a.z),
		near_end, far_end, EXCHANGE,
		Vector3(b.x, b.y + Storey.HEIGHT - 0.3, b.z), b + Vector3(0, STATION_SIZE.y, 0)])


## The point `d` metres along `path`, and whether it's the end. Pure.
static func along(path: PackedVector3Array, d: float) -> Array:
	var left := d
	for i in range(1, path.size()):
		var seg := path[i].distance_to(path[i - 1])
		if left <= seg:
			return [path[i - 1].lerp(path[i], left / maxf(seg, 0.001)), false]
		left -= seg
	return [path[path.size() - 1], true]


## Is it a "wrong room" landing? The dial moved since it was sent, or a guard
## stands within ARRIVE_NOISE of where it lands. Pure.
static func wrong_room(dial_at_send: int, dial_now: int, guard_near: bool) -> bool:
	return dial_at_send != dial_now or guard_near


## The tools small enough for a capsule (vault routes, #498); the drill and
## the like are not.
const SMALL_TOOLS: Array[String] = ["lockpicks", "laptop", "jammer", "keycard_cloner"]


## Can `item` ride a capsule? Light loot, the small tools, and anything that
## says so (`tube_ok`, e.g. the maker's manual). Pure.
static func postable(item) -> bool:
	if item == null:
		return false
	if item.get("tube_ok") == true or (item is Node and (item as Node).get_meta("tube_ok", false)):
		return true
	if item.get("tool_id") != null:
		return str(item.tool_id) in SMALL_TOOLS
	return item.get("light") == true and item.get("value") != null


# --- Interaction -----------------------------------------------------------------------

func _offer(target: String, peer: int) -> Dictionary:
	if target == "tube_dial":
		return {"prompt": "Turn the tube dial", "time": DIAL_TIME,
			"hint": I18n.t("Capsules go to: %s") % I18n.t(NAMES[ORDER[dial]].name)}
	var item = heist.carried_item(peer)
	if not postable(item):
		return {"prompt": "A tube station: light loot and small tools only", "time": 0.0, "info_only": true,
			"hint": I18n.t("Capsules go to: %s") % I18n.t(NAMES[ORDER[dial]].name)}
	return {"prompt": "Post it down the tube", "time": POST_TIME,
		"hint": I18n.t("Capsules go to: %s") % I18n.t(NAMES[ORDER[dial]].name)}


func _use(target: String, peer: int) -> void:
	if target == "tube_dial":
		dial = turned(dial)
		print("[setpiece] %d turned the tube dial to %s" % [peer, ORDER[dial]])
		return
	var from := target.trim_prefix("tube:")
	var item = heist.carried_item(peer)
	if not postable(item):
		return
	var to := ORDER[dial]
	post(item, from, to, peer)


## Host: send `item` from station `from` to `to` (posted by `by`).
func post(item: Node3D, from: String, to: String, by: int) -> void:
	heist.drop_item_of(by)
	item.set("locked", true)
	var path := route(from, to)
	if mirrored:
		for i in path.size():
			path[i].x = -path[i].x
	var lp := lvl.global_transform
	for i in path.size():
		path[i] = lp * path[i]
	item.global_position = path[0]
	_flights.append({"item": item, "path": path, "d": 0.0, "from": from, "to": to, "by": by, "dial": dial})
	print("[setpiece] %d posted %s from %s to %s" % [by, item.name, from, to])
	heist.heist_event.emit("tube_sent", {"by": by, "from": from, "to": to})


# --- Host: the capsules travel ----------------------------------------------------------

func _physics_process(delta: float) -> void:
	if not multiplayer.is_server() or _flights.is_empty():
		return
	for f: Dictionary in _flights.duplicate():
		var item := f.item as Node3D
		if not is_instance_valid(item):
			_flights.erase(f)
			continue
		f.d = float(f.d) + SPEED * delta
		var at: Array = along(f.path, f.d)
		item.global_position = at[0]
		if at[1]:
			_arrive(f)
			_flights.erase(f)


func _arrive(f: Dictionary) -> void:
	var item := f.item as Node3D
	var to: String = ORDER[dial] if int(f.dial) != dial else str(f.to)  # turned in flight: it goes where it points now
	var at := lvl.to_global(lvl._m(STATIONS[to][0]))
	var face: Vector3 = STATIONS[to][1]
	if mirrored:
		face.x = -face.x
	item.global_position = at + face * 0.6 + Vector3(0, 0.25, 0)
	item.set("locked", false)
	heist.make_noise(at, ARRIVE_NOISE)
	var guard_near := false
	for g in heist.get_guards():
		if is_instance_valid(g) and not g.is_out() and near(g.global_position, at, ARRIVE_NOISE):
			guard_near = true
	print("[setpiece] capsule from %s landed in %s (dial %s)" % [f.from, to, ORDER[dial]])
	if wrong_room(int(f.dial), dial, guard_near):
		heist.heist_event.emit("tube_wrong_room", {"by": int(f.by), "to": to, "guard": guard_near})


# --- Every peer: the dial's label, a capsule round anything in the pipes --------------

func _process(_delta: float) -> void:
	if _dial_label != null:
		_dial_label.text = "→ " + I18n.t(NAMES[ORDER[dial]].name)
	if DisplayServer.get_name() == "headless" or lvl == null:
		return
	var riding: Array = []
	for b in lvl.bags:
		if is_instance_valid(b) and b.locked and not b.starts_locked and int(b.carried_by) == 0 and not b.secured and _in_pipe(b.global_position):
			riding.append(b)
	while _capsules.size() < riding.size():
		var mi := MeshInstance3D.new()
		var cap := CapsuleMesh.new()
		cap.radius = 0.32
		cap.height = 1.0
		mi.mesh = cap
		mi.material_override = material(Color(0.85, 0.7, 0.35, 0.7), true)  # a brass capsule behind the glass
		mi.rotation.z = PI / 2.0  # lying in the pipe (most of its way runs along x)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
		_capsules.append(mi)
	for i in _capsules.size():
		_capsules[i].visible = i < riding.size()
		if i < riding.size():
			_capsules[i].global_position = (riding[i] as Node3D).global_position


## Is a locked bag above head height (in the pipes, not lying on a floor)? Rough.
func _in_pipe(p: Vector3) -> bool:
	var lp := lvl.to_local(p)
	var floor_y := Storey.y(floori((lp.y + 0.3) / Storey.HEIGHT))  # the floor below (Storey.of rounds to the nearer)
	return lp.y - floor_y > 1.4
