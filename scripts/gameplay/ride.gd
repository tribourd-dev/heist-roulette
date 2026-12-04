class_name Ride
extends Node3D
## The ride (#400): the pregame lobby is the back of the moving Pigeon Parcel
## van. While the heist is in STAGING the crew rides in the van's cargo through
## a dusk street; the host picks the job on the bulkhead's job board and calls
## the driver on the crew radio; the van brakes, the screen dips, and the doors
## open on the chosen target's kerb in CASING. Play again puts everyone back in
## the moving van.
##
## How it's staged: the van never moves. The target stays loaded where it is,
## but while riding this node hides it (Level.visible) and shows a small road set
## around the parked van instead: a static road, a looping strip of buildings,
## lamp posts and lane marks sliding out of the open back, a passing car, a
## visual copy of the van's shell (the level's own one is batched with the level)
## and a tailgate with a cargo net, solid while riding, so nobody walks off into
## the hidden target. A floor under the cargo keeps everyone up whatever the
## level is doing (a job switch rebuilds it).
##
## Motion is a camera effect only (CameraFeel.ride_*): a small sway, a bump now
## and then, the brake's lurch, all scaled by Settings "camera_motion". Bodies
## never move. Loose props (a parcel, a pigeon, the hand straps, the HOLD ON
## sign) hop and swing on their own.
##
## Every peer works the ride out for itself from the synced heist state (state,
## level_id); only the brake is sent (_brake, an RPC), so everyone's van stops
## together. The host then places the crew (_arrive_crew) and starts the heist.
## Not in the tutorial's warehouse (its own flow) or --one-more-thing.

## Where players stand in the cargo while riding (spawn and Play again): the
## aisle between the tool rack (west) and the radio and the parcels (east).
const SPAWNS: Array[Vector3] = [
	Vector3(-0.65, 0.1, 12.3), Vector3(0.65, 0.1, 12.3), Vector3(-0.65, 0.1, 10.7), Vector3(0.65, 0.1, 10.7),
]
## Riding, and arriving, everyone faces out of the open back, down the street:
## at the moving road on the way, at the target's front on arrival.
const LOOK_OUT := Vector3(0, 0, -30)
## The walk-in cargo, rear to bulkhead (heist.gd VAN_CARGO).
const CARGO := AABB(Vector3(-DispatchVan.INNER_X, -1.0, DispatchVan.REAR_Z), Vector3(DispatchVan.INNER_X * 2.0, 5.0, DispatchVan.BULKHEAD_Z))

## The street sliding by: cruising speed (m/s), one segment of street (m), and
## VARIANTS different segments laid in turn (#408: one segment repeated showed the
## same buildings twice at once), so the whole street repeats every LOOP metres.
## COPIES segments end to end cover the van's back to past the fog all lap.
const CRUISE := 11.0
const SEGMENT := 96.0
const VARIANTS := 2
const LOOP := SEGMENT * VARIANTS
const COPIES := 4
## The lowest the strip's top edge ever slides (z), ahead of the van's open
## back; the strip starts a LOOP above it (behind the cab, unseen: copy_z).
const STRIP_TOP := DispatchVan.REAR_Z + 20.0
## The static road's far end (z), past the fog from the tailgate.
const ROAD_FAR := -200.0
## The lane line's dashes: one every LANE_STEP metres (a divisor of SEGMENT).
const LANE_STEP := 8.0
## Lamp posts this far apart: a band of streetlight sweeps the cargo each time.
const LAMP_STEP := 24.0
## The brake: seconds slowing to a stop, then the dip to black, a beat, the fade in.
const BRAKE_TIME := 1.2
const FADE_OUT := 0.3
const FADE_IN := 0.5
## Sway (camera only, at camera_motion 1): degrees of roll and pitch, metres of bounce.
const SWAY_ROLL_DEG := 0.45
const SWAY_PITCH_DEG := 0.18
const SWAY_Y := 0.006
## A bump in the road every BUMP_MIN..BUMP_MAX seconds: a dip and a jolt of roll.
const BUMP_MIN := 3.5
const BUMP_MAX := 8.0
const BUMP_Y := 0.035
const BUMP_ROLL_DEG := 0.9
const BUMP_DECAY := 6.0
## The brake's lurch: the view leans toward the cab, then rocks back.
const LURCH_M := 0.12
const LURCH_PITCH_DEG := 1.6
## The arrival's reveal: the fade comes up on a shot over the van's roof at the
## target's front (the van parks at the same kerb on every target), pushing in
## a little, then cuts to each player's own eyes in the cargo. A cut, not a
## glide: a glide would pass through the van's roof. Camera motion off: no push.
const REVEAL_FROM := Vector3(0, 7.0, 27.0)
const REVEAL_PUSH := Vector3(0, -0.8, -3.5)
const REVEAL_LOOK := Vector3(0, 6.0, -14.0)
const REVEAL_FOV := 62.0
const REVEAL_TIME := 1.1
## The driver's first line, this long into a ride.
const DRIVER_LINE_AT := 5.0

const ASPHALT := Color("#2b2d33")
const PAVEMENT := Color("#6b6660")
const KERB := Color("#8d877d")
const LANE := Color("#e8e2cf")
const POLE := Color("#2a3133")
const LAMP_HEAD := Color("#ffd68a")
const WINDOW_LIT := Color("#ffcf7a")
const WINDOW_DARK := Color("#28303a")
const TRUNK := Color("#4a3426")
const LEAF := Color("#2f5a3c")
const CAR_GLASS := Color("#1f2a33")
const TAIL_LAMP := Color("#ff3b2a")
## Buildings: a pastel caper street at dusk.
const FACADES: Array[Color] = [Color("#b85c4a"), Color("#c99b5b"), Color("#6f8f87"), Color("#8a6f9e"),
	Color("#c7b9a0"), Color("#5f7896"), Color("#a3564f"), Color("#d0a17a")]
const CAR_PAINTS: Array[Color] = [Color("#c33b32"), Color("#2f6db5"), Color("#e2c34a"), Color("#e8e6df"), Color("#3c8a5a")]
## The road set's sides (x): pavements and the building fronts either side.
const RIGHT_FRONT := -9.0
const LEFT_FRONT := 12.5
const ROAD_LEFT := 9.5
const ROAD_RIGHT := -5.0

## The heist (heist.gd). Set before the ride enters the tree.
var heist: Node

var _scenery: Node3D  # the strip (moving)
var _set: Node3D  # everything shown only while riding
var _van: DispatchVan
var _tailgate: StaticBody3D
var _floor: StaticBody3D
var _band: OmniLight3D
var _car: Node3D
var _straps: Node3D
var _sign: Node3D
var _parcel: Node3D
var _pigeon: Node3D
var _fade: ColorRect
var _loading: TargetLoad
## Host: the peers aboard when the driver braked. Only their builds hold the
## arrival; a joiner at the black never got the brake and catches up in CASING.
var _brake_crew := PackedInt32Array()
var _tail_sign: Label3D
var _hold_text: Label3D
var _shown := true
var _painted := ""

var _offset := 0.0  # how far the strip has slid (m, 0..SEGMENT)
var _speed := CRUISE
var _t := 0.0  # seconds riding (sway)
var _bump := 0.0  # 0..1, decays
var _next_bump := 4.0
var _prop_hop := 0.0  # the loose props' hop height (m) and its speed
var _prop_vy := 0.0
var _swing := 0.0  # the HOLD ON sign and the straps (radians), and their speed
var _swing_v := 0.0
var _car_z := 1000.0
var _car_wait := 3.0
var _ride_time := 0.0  # this ride so far (the driver's line)
var _said_hello := false
## Every peer: seconds since the brake (-1: not braking). Past BRAKE_TIME +
## FADE_OUT the van has arrived here (the target shows) until the fade is in.
var _brake_t := -1.0
## This peer's van has arrived: the target shows, though the synced state may
## still say STAGING for a moment.
var _arrived := false
var _host_arrived := false
var _arrived_for := 0.0  # seconds arrived while the state still says STAGING
## Arrived but no CASING from the host this long: the arrival is dropped (a
## session that ended, or Play again, in the middle of it).
const ARRIVAL_LATCH := 3.0
var _reveal: Camera3D
## Tests: run the reveal headless too (it needs a window otherwise).
var reveal_headless := false
var _reveal_t := -1.0  # seconds into the arrival's reveal (-1: none)
var _rng := RandomNumberGenerator.new()


# --- Pure rules (unit-tested) -------------------------------------------------------

## Does a session on `level_id` ride to the job? Not the tutorial's warehouse,
## not the Founder's Statue encounter (it starts in the hall at once).
static func enabled_for(level_id: String, one_more_thing: bool) -> bool:
	return level_id != "training" and not one_more_thing


## Is `pos` (a player's feet) in the cargo?
static func in_cargo(pos: Vector3) -> bool:
	return CARGO.has_point(pos + Vector3(0, 0.5, 0))


## The body's yaw for a ride spot: facing LOOK_OUT (forward is -Z).
static func yaw_from(pos: Vector3) -> float:
	var d := LOOK_OUT - pos
	return atan2(-d.x, -d.z)


static func spawn_point(index: int) -> Vector3:
	return SPAWNS[maxi(index, 0) % SPAWNS.size()]


static func spawn_yaw(index: int) -> float:
	return yaw_from(spawn_point(index))


## Riding, the full brief shows while you face the bulkhead (where it hangs):
## your view's flat direction points that way (+Z). `was`: it showed last frame,
## so a little more turn is needed to hide it (no flicker).
static func faces_bulkhead(forward: Vector3, was := false) -> bool:
	var flat := Vector2(forward.x, forward.z)
	if flat.length() < 0.01:
		return was
	return flat.normalized().y > (0.35 if was else 0.5)


## Where strip copy `k` starts (its top edge, z). Each copy runs SEGMENT down
## the street. As the strip slides out of the back by 0..LOOP it uncovers the
## street at its top, so the strip starts a LOOP ahead of STRIP_TOP (behind the
## cab, unseen) and the street behind the van stays built up all lap (#408).
static func copy_z(k: int) -> float:
	return STRIP_TOP + LOOP - SEGMENT * k


## The strip's slide after `delta` seconds at `speed`: wraps every LOOP.
static func slide(offset: float, speed: float, delta: float) -> float:
	return fposmod(offset + speed * delta, LOOP)


## A row of building widths filling `length` exactly, none under 7 m: the last
## building takes up whatever would be left over (#408: rows used to stop up
## to 4 m short, a gap of sky at every seam).
static func row_widths(rng: RandomNumberGenerator, length: float) -> Array[float]:
	var out: Array[float] = []
	var left := length
	while left > 0.01:
		var w := rng.randf_range(7.0, 15.0)
		if left - w < 7.0:
			w = left
		out.append(w)
		left -= w
	return out


## The van's speed `t` seconds into the brake: easing out to a stop at BRAKE_TIME.
static func brake_speed(t: float) -> float:
	var u := clampf(t / BRAKE_TIME, 0.0, 1.0)
	return CRUISE * pow(1.0 - u, 1.6)


## The lurch (0..1, then back below 0 as the van rocks back) `t` s into the brake.
static func lurch(t: float) -> float:
	if t < 0.0:
		return 0.0
	if t <= BRAKE_TIME:
		return smoothstep(0.0, BRAKE_TIME, t)  # leaning toward the cab as it slows
	var after := t - BRAKE_TIME
	return cos(after * 14.0) * exp(-after * 5.0)  # the stop: rocks back, settles


## The sway at ride time `t` with a bump of `bump` (0..1): {roll, pitch, y}
## (radians, radians, m), at camera_motion 1. Small and slow (under 1 Hz but
## the bump), so it reads as a road and not as a boat.
static func sway(t: float, bump: float) -> Dictionary:
	var roll := sin(t * 0.83) * 0.75 + sin(t * 2.1 + 1.3) * 0.25
	var pitch := sin(t * 0.61 + 0.4) * 0.7 + sin(t * 1.7) * 0.3
	var y := sin(t * 1.9) * 0.6 + sin(t * 3.3 + 0.7) * 0.4
	return {
		"roll": deg_to_rad(roll * SWAY_ROLL_DEG + sin(t * 23.0) * BUMP_ROLL_DEG * bump),
		"pitch": deg_to_rad(pitch * SWAY_PITCH_DEG),
		"y": y * SWAY_Y - BUMP_Y * bump * absf(sin(t * 17.0)),
	}


## The ride's dusk light (Lighting): a low orange sun, a violet sky, depth fog so
## the street's far end melts into the sky. Applied over Lighting.params().
static func dusk(p: Dictionary) -> Dictionary:
	var out := p.duplicate()
	out.sun_energy = 0.7
	out.sun_color = Color(1.0, 0.66, 0.42)
	out.ambient_energy = 0.6
	out.ambient_color = Color(0.55, 0.5, 0.75)
	out.background = Color(0.36, 0.28, 0.46)
	out.fog = true
	out.fog_color = Color(0.36, 0.28, 0.46)
	return out


# --- Setup ----------------------------------------------------------------------------

func _ready() -> void:
	_rng.seed = 400  # the same street on every peer (cosmetic either way)
	_set = Node3D.new()
	_set.name = "RoadSet"
	add_child(_set)
	_build_road()
	_scenery = Node3D.new()
	_scenery.name = "Street"
	_set.add_child(_scenery)
	var segs: Array = []
	for v in VARIANTS:
		segs.append(_build_segment())  # the rng runs on: each variant differs
	for k in COPIES:
		for m: Mesh in segs[k % VARIANTS]:
			var mi := MeshInstance3D.new()
			mi.mesh = m
			mi.position.z = copy_z(k)
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			_scenery.add_child(mi)
	_van = DispatchVan.new()  # a visual copy: the level's van is batched with the hidden level
	_van.name = "RideVan"
	_van.position = Vector3(0, 0, DispatchVan.REAR_Z)
	_van.collision_layer = 0
	_van.collision_mask = 0
	_set.add_child(_van)
	_build_tailgate()
	_build_props()
	_build_car()
	_band = OmniLight3D.new()  # a streetlight's band sweeping through the cargo
	_band.name = "StreetlightBand"
	_band.light_color = Color(1.0, 0.82, 0.55)
	_band.omni_range = 2.8
	_band.light_energy = 0.0
	_set.add_child(_band)
	_floor = _solid_box("RideFloor", Vector3(0, -0.25, DispatchVan.REAR_Z + 3.0), Vector3(4.6, 0.5, 6.5))
	var layer := CanvasLayer.new()
	layer.name = "RideFade"
	layer.layer = 60
	add_child(layer)
	_fade = ColorRect.new()
	_fade.color = Color(0.02, 0.02, 0.03, 0.0)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fade.visible = false
	layer.add_child(_fade)
	_loading = TargetLoad.new()  # the target is built at the black, under its card (#555)
	_loading.name = "TargetLoad"
	_loading.ride = self
	add_child(_loading)
	_apply_mode(false)
	_retext()


## The signs' words, in the current language (again when it changes).
func _retext() -> void:
	_tail_sign.text = tr("PLEASE HOLD ON") + "\n" + tr("no jumping out of moving vans — Pigeon Parcel management")
	_hold_text.text = tr("HOLD ON")


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED and _tail_sign != null:
		_retext()


func _solid_box(n: String, at: Vector3, size: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = n
	body.position = at
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	col.shape = shape
	body.add_child(col)
	add_child(body)
	return body


## The static road: asphalt, pavements and kerbs either side (one mesh).
func _build_road() -> void:
	var cols := {}
	var z0 := ROAD_FAR
	var z1 := STRIP_TOP + 10.0  # just past the van's cab: nothing ahead of it is ever seen
	var length := z1 - z0
	var mid := (z0 + z1) / 2.0
	_put(cols, ASPHALT, Vector3((ROAD_LEFT + ROAD_RIGHT) / 2.0, -0.02, mid), Vector3(ROAD_LEFT - ROAD_RIGHT, 0.04, length))
	_put(cols, PAVEMENT, Vector3((RIGHT_FRONT + ROAD_RIGHT) / 2.0, 0.07, mid), Vector3(ROAD_RIGHT - RIGHT_FRONT, 0.14, length))
	_put(cols, PAVEMENT, Vector3((LEFT_FRONT + ROAD_LEFT) / 2.0, 0.07, mid), Vector3(LEFT_FRONT - ROAD_LEFT, 0.14, length))
	_put(cols, KERB, Vector3(ROAD_RIGHT - 0.1, 0.08, mid), Vector3(0.2, 0.16, length))
	_put(cols, KERB, Vector3(ROAD_LEFT + 0.1, 0.08, mid), Vector3(0.2, 0.16, length))
	var mi := MeshInstance3D.new()
	mi.name = "Road"
	mi.mesh = _coloured_mesh(cols, false)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_set.add_child(mi)


func _put(table: Dictionary, color: Color, at: Vector3, size: Vector3) -> void:
	if not table.has(color):
		table[color] = Arch.Buf.new(false)
	(table[color] as Arch.Buf).box(at, size)


## One SEGMENT of street (local z 0 down to -SEGMENT): lane marks, buildings both
## sides with lit windows, lamp posts, trees, parked cars. [trim mesh, glow mesh].
func _build_segment() -> Array[Mesh]:
	var trim := {}
	var glow := {}
	# The lane line between us and the oncoming lane: 3 m dashes every LANE_STEP.
	var z := 0.0
	while z > -SEGMENT + 0.01:
		_put(trim, LANE, Vector3(2.45, 0.005, z - 1.5), Vector3(0.14, 0.02, 3.0))
		z -= LANE_STEP
	# Buildings, shoulder to shoulder, both sides.
	for side: float in [-1.0, 1.0]:
		var front: float = RIGHT_FRONT if side < 0.0 else LEFT_FRONT
		z = 0.0
		for w: float in row_widths(_rng, SEGMENT):
			var h := _rng.randf_range(6.0, 17.0)
			var colour: Color = FACADES[_rng.randi() % FACADES.size()]
			var depth := 8.0
			var cx := front + side * depth / 2.0
			var cz := z - w / 2.0
			_put(trim, colour, Vector3(cx, h / 2.0, cz), Vector3(depth, h, w - 0.3))
			_put(trim, colour.darkened(0.35), Vector3(front + side * 0.05, h + 0.15, cz), Vector3(0.5, 0.3, w - 0.3))  # cornice
			# The shop front: a dark band, an awning, a lit window.
			_put(trim, colour.darkened(0.55), Vector3(front - side * 0.08, 1.5, cz), Vector3(0.2, 3.0, w - 1.2))
			var awning: Color = FACADES[_rng.randi() % FACADES.size()].lightened(0.15)
			_put(trim, awning, Vector3(front - side * 0.7, 3.2, cz), Vector3(1.4, 0.12, w - 1.6))
			_put(glow, WINDOW_LIT.darkened(_rng.randf_range(0.0, 0.3)), Vector3(front - side * 0.2, 1.4, cz), Vector3(0.04, 1.6, maxf(1.0, w - 4.0)))
			# Upper windows, some lit.
			var floor_y := 4.6
			while floor_y + 1.4 < h:
				var wx := z - 1.6
				while wx > z - w + 1.2:
					var lit := _rng.randf() < 0.45
					_put(glow if lit else trim, WINDOW_LIT if lit else WINDOW_DARK,
						Vector3(front - side * 0.03, floor_y, wx), Vector3(0.04, 1.3, 1.0))
					wx -= 2.2
				floor_y += 3.0
			z -= w
	# Lamp posts, staggered both sides; a band of their light sweeps the cargo.
	var lz := -4.0
	var k := 0
	while lz > -SEGMENT:
		for side: float in [-1.0, 1.0]:
			var px: float = (ROAD_RIGHT - 0.9) if side < 0.0 else (ROAD_LEFT + 0.9)
			var at_z := lz - (LAMP_STEP / 2.0 if side > 0.0 else 0.0)
			if at_z <= -SEGMENT:
				continue
			_put(trim, POLE, Vector3(px, 2.9, at_z), Vector3(0.16, 5.8, 0.16))
			_put(trim, POLE, Vector3(px - side * 0.7, 5.75, at_z), Vector3(1.4, 0.1, 0.12))
			_put(glow, LAMP_HEAD, Vector3(px - side * 1.3, 5.62, at_z), Vector3(0.5, 0.14, 0.3))
		# A tree between the lamps on the near pavement, a parked car now and then.
		var tz := lz - LAMP_STEP / 2.0
		if tz > -SEGMENT + 2.0:
			_put(trim, TRUNK, Vector3(ROAD_RIGHT - 2.2, 1.2, tz), Vector3(0.25, 2.4, 0.25))
			_put(trim, LEAF, Vector3(ROAD_RIGHT - 2.2, 3.2, tz), Vector3(2.2, 2.0, 2.2))
		if k % 2 == 0 and lz - 8.0 > -SEGMENT + 3.0:
			_car_into(trim, glow, Vector3(ROAD_RIGHT + 1.2, 0, lz - 8.0), CAR_PAINTS[_rng.randi() % CAR_PAINTS.size()], false)
		if k % 3 == 1 and lz - 15.0 > -SEGMENT + 3.0:
			_car_into(trim, glow, Vector3(ROAD_LEFT - 1.2, 0, lz - 15.0), CAR_PAINTS[_rng.randi() % CAR_PAINTS.size()], false)
		lz -= LAMP_STEP
		k += 1
	return [_coloured_mesh(trim, false), _coloured_mesh(glow, true)]


## A boxy car at `at` (on the road), facing -Z; `lit`: its tail lamps glow (it's driving).
func _car_into(trim: Dictionary, glow: Dictionary, at: Vector3, paint: Color, lit: bool) -> void:
	_put(trim, paint, at + Vector3(0, 0.55, 0), Vector3(1.8, 0.7, 4.2))
	_put(trim, paint.darkened(0.15), at + Vector3(0, 1.15, 0.2), Vector3(1.6, 0.55, 2.2))
	_put(trim, CAR_GLASS, at + Vector3(0, 1.17, 0.2), Vector3(1.64, 0.4, 2.0))
	for x in [-0.7, 0.7]:
		for zz in [-1.3, 1.3]:
			_put(trim, POLE, at + Vector3(x * 1.15, 0.32, zz), Vector3(0.25, 0.64, 0.64))
		_put(glow if lit else trim, TAIL_LAMP if lit else TAIL_LAMP.darkened(0.5), at + Vector3(x, 0.75, 2.11), Vector3(0.35, 0.15, 0.04))


## The tailgate and its cargo net across the open back: solid while riding. Its
## sign faces into the cargo.
func _build_tailgate() -> void:
	var cols := {}
	var z := DispatchVan.REAR_Z - 0.06
	_put(cols, DispatchVan.JADE, Vector3(0, 0.55, z), Vector3(3.96, 0.9, 0.08))
	_put(cols, DispatchVan.GOLD, Vector3(0, 1.02, z), Vector3(3.96, 0.06, 0.1))
	for x in [-1.32, 0.0, 1.32]:  # the cargo net's straps, up from the tailgate
		_put(cols, DispatchVan.DARK, Vector3(x, 1.85, z), Vector3(0.035, 1.66, 0.03))
	for y in [1.62, 2.22]:  # and across
		_put(cols, DispatchVan.DARK, Vector3(0, y, z), Vector3(3.9, 0.035, 0.03))
	_put(cols, DispatchVan.DARK, Vector3(0, 2.72, z), Vector3(3.96, 0.08, 0.06))
	var mi := MeshInstance3D.new()
	mi.name = "TailgateMesh"
	mi.mesh = _coloured_mesh(cols, false)
	_set.add_child(mi)
	var sign := Label3D.new()
	sign.name = "TailgateSign"
	_tail_sign = sign
	sign.font_size = 32
	sign.outline_size = 8
	sign.pixel_size = 0.0026
	sign.width = 1400
	sign.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sign.modulate = Color(1.0, 0.88, 0.45)
	sign.position = Vector3(0, 0.6, z + 0.05)  # readable from inside (it faces +Z)
	sign.double_sided = false
	_set.add_child(sign)
	_tailgate = _solid_box("Tailgate", Vector3(0, 1.5, DispatchVan.REAR_Z - 0.12), Vector3(4.2, 3.0, 0.24))


## The loose things in the cargo: a parcel and a pigeon on the parcel stack (they
## hop on bumps), the roof's hand straps and the HOLD ON sign (they swing).
func _build_props() -> void:
	var cols := {}
	_put(cols, DispatchVan.CARDBOARD.lightened(0.1), Vector3(0, 0.13, 0), Vector3(0.34, 0.26, 0.3))
	_put(cols, DispatchVan.IVORY, Vector3(0, 0.262, 0), Vector3(0.34, 0.01, 0.06))
	_parcel = _prop_mesh("LooseParcel", cols, Vector3(1.7, 0.77, 11.2))
	cols = {}
	_put(cols, DispatchVan.PIGEON, Vector3(0, 0.1, 0), Vector3(0.16, 0.14, 0.26))
	_put(cols, DispatchVan.PIGEON, Vector3(0, 0.11, 0.16), Vector3(0.1, 0.06, 0.1))
	_put(cols, DispatchVan.PIGEON_NECK, Vector3(0, 0.21, -0.1), Vector3(0.1, 0.1, 0.1))
	_put(cols, DispatchVan.BEAK, Vector3(0, 0.2, -0.18), Vector3(0.03, 0.03, 0.06))
	for x in [-0.05, 0.05]:
		_put(cols, DispatchVan.DARK, Vector3(x, 0.235, -0.13), Vector3(0.01, 0.03, 0.03))
	_pigeon = _prop_mesh("RidePigeon", cols, Vector3(1.66, 1.03, 11.2))
	_pigeon.rotation.y = -0.9  # watching the crew, not the road
	cols = {}
	for z in [-1.3, 0.0, 1.3]:  # hand straps hanging from a rail down the roof
		for x in [-0.55, 0.55]:
			_put(cols, DispatchVan.DARK, Vector3(x, -0.22, z), Vector3(0.04, 0.44, 0.04))
			_put(cols, DispatchVan.GOLD, Vector3(x, -0.46, z), Vector3(0.05, 0.05, 0.16))
	_straps = _prop_mesh("HandStraps", cols, Vector3(0, 2.8, 9.9))
	cols = {}
	_put(cols, DispatchVan.DARK, Vector3(-0.5, -0.1, 0), Vector3(0.02, 0.2, 0.02))
	_put(cols, DispatchVan.DARK, Vector3(0.5, -0.1, 0), Vector3(0.02, 0.2, 0.02))
	_put(cols, DispatchVan.GOLD, Vector3(0, -0.36, 0), Vector3(1.24, 0.34, 0.04))
	_sign = _prop_mesh("HoldOnSign", cols, Vector3(0, 2.86, 8.2))
	var text := Label3D.new()
	_hold_text = text
	text.font_size = 48
	text.outline_size = 8
	text.pixel_size = 0.004
	text.modulate = DispatchVan.DARK
	text.outline_modulate = DispatchVan.GOLD
	text.position = Vector3(0, -0.36, 0.03)  # faces +Z: the crew riding further in reads it
	text.double_sided = false
	_sign.add_child(text)


func _prop_mesh(n: String, cols: Dictionary, at: Vector3) -> Node3D:
	var root := Node3D.new()
	root.name = n
	root.position = at
	var mi := MeshInstance3D.new()
	mi.mesh = _coloured_mesh(cols, false)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)
	_set.add_child(root)
	return root


## A car overtaking in the oncoming lane now and then: it shoots off behind us.
func _build_car() -> void:
	var trim := {}
	var glow := {}
	_car_into(trim, glow, Vector3.ZERO, CAR_PAINTS[1], true)
	_car = Node3D.new()
	_car.name = "PassingCar"
	for pair in [[trim, false], [glow, true]]:
		var mi := MeshInstance3D.new()
		mi.mesh = _coloured_mesh(pair[0], pair[1])
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_car.add_child(mi)
	_car.position = Vector3(4.3, 0, 1000.0)
	_set.add_child(_car)


func _coloured_mesh(table: Dictionary, glow: bool) -> ArrayMesh:
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var cols := PackedColorArray()
	for c: Color in table:
		var b: Arch.Buf = table[c]
		verts.append_array(b.verts)
		norms.append_array(b.norms)
		for i in b.verts.size():
			cols.append(c)
	var m := ArrayMesh.new()
	if verts.is_empty():
		return m
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_COLOR] = cols
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mat.roughness = 0.85
	if glow:
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.surface_set_material(0, mat)
	return m


# --- Queries ----------------------------------------------------------------------------

## Does this session ride to the job (the target loaded now)?
func enabled() -> bool:
	return heist != null and enabled_for(str(heist.level_id), Network.dev_one_more_thing)


## Riding right now on this peer: STAGING, a target that rides, not yet arrived.
func riding() -> bool:
	return enabled() and heist.is_staging() and not _arrived


## The van is braking (the host has called the driver): no more picking.
func braking() -> bool:
	return _brake_t >= 0.0


## The target should be built on this peer (TargetLoad.wants_full): the brake
## has reached the black and the loading card has been drawn, or we've arrived.
func target_due() -> bool:
	return _arrived or (_brake_t >= BRAKE_TIME + FADE_OUT and _loading != null and _loading.drawn())


## The loading card is up (at the black, waiting for the build and the crew).
func loading() -> bool:
	return _loading != null and _loading.showing()


## The arrival's reveal shot is up (game.gd holds the HUD and the role card).
func revealing() -> bool:
	return _reveal_t >= 0.0


## The street's speed (m/s), for the dev run and tests.
func speed() -> float:
	return _speed if riding() else 0.0


## The strip's slide (m), for the dev run.
func slid() -> float:
	return _offset


# --- Host: the brake and the arrival -----------------------------------------------------

## Host: the radio was held. The van brakes on every peer; the heist starts on arrival.
func depart() -> void:
	if not multiplayer.is_server() or braking() or not riding():
		return
	print("[ride] the driver brakes: next stop %s" % heist.level_id)
	_brake_crew = PackedInt32Array(multiplayer.get_peers())  # the arrival waits for these builds (#555)
	heist.heist_event.emit("van_braking", {})
	if _online():
		_brake.rpc()
	else:
		_brake()


@rpc("authority", "call_local", "reliable")
func _brake() -> void:
	_brake_t = 0.0
	_host_arrived = false
	get_tree().call_group("captions", "add_line", I18n.t("Driver: Hold on to something!"))


## Every peer: put our own player in the cargo, facing out of the open back (the
## host calls it on arrival). Anyone already aboard keeps their spot.
@rpc("authority", "call_local", "reliable")
func _arrive_crew() -> void:
	_host_arrived = true  # a client waits at the black for this (#555)
	var my_id := multiplayer.get_unique_id()
	var me = heist.get_player(my_id)
	if me == null:
		return
	var ids: Array[int] = []
	for p in heist.get_players():
		ids.append(p.name.to_int())
	ids.sort()
	var pos: Vector3 = me.global_position
	if not in_cargo(pos):
		pos = spawn_point(ids.find(my_id))
	me.respawn(pos, yaw_from(pos))


func _arrive_now() -> void:
	_host_arrived = true
	if _online():
		_arrive_crew.rpc()
	else:
		_arrive_crew()
	heist.arrive_at_target()


func _online() -> bool:
	var peer := multiplayer.multiplayer_peer
	return peer != null and not (peer is OfflineMultiplayerPeer) \
		and peer.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED


# --- Every peer: running --------------------------------------------------------------

func _process(delta: float) -> void:
	if not Network.is_online():
		# The main menu: no ride behind it (the heist node stays, in STAGING).
		if _brake_t >= 0.0 or _arrived or _shown:
			reset()
		return
	tick(delta)


## Back to a plain ride, nothing pending (heist.reset_state, a session's end,
## the menu): no brake, no arrival, no reveal, no fade, the target showing
## until the next tick decides.
func reset() -> void:
	_brake_t = -1.0
	_arrived = false
	_arrived_for = 0.0
	_host_arrived = false
	if _loading != null:
		_loading.hide_card()
	if _reveal_t >= 0.0:
		_reveal_t = -1.0
		var eyes := _my_camera() if heist != null else null
		if _reveal != null and _reveal.current:
			if eyes != null:
				eyes.make_current()
			else:
				_reveal.current = false
	_update_fade()
	if heist != null:
		_apply_mode(false)
		_set_feel(Vector3.ZERO, 0.0, 0.0)


## One frame of the ride (tests call it directly).
func tick(delta: float) -> void:
	if heist == null:
		return
	if not heist.is_staging() and _brake_t < 0.0:  # past STAGING: a later Play again rides again
		_arrived = false
	# Arrived, but STAGING again or still (the session ended, or Play again came
	# within the fade): give up the arrival after a while, so the radio works.
	_arrived_for = _arrived_for + delta if _arrived and heist.is_staging() else 0.0
	if _arrived_for > ARRIVAL_LATCH and _brake_t < 0.0:
		_arrived = false
	if _brake_t >= 0.0:
		var black := BRAKE_TIME + FADE_OUT
		# Held at the black until the target is built and the host arrives (#555).
		_brake_t = _brake_t + delta if _arrived or _brake_t < black else black
		if _brake_t >= black and not _arrived:
			_loading.show_for(heist.level.display_name() if heist.level != null else "")
			_loading.step(delta)
			if _ready_to_arrive():
				_arrived = true
				_loading.hide_card()
				_start_reveal()  # first: the host deals the roles on arrival, and the card waits for it
				if multiplayer.is_server() and not _host_arrived:
					_arrive_now()
				get_tree().call_group("captions", "add_line", I18n.t("Driver: We're here. Act natural."))
		if _brake_t >= BRAKE_TIME + FADE_OUT + FADE_IN:
			_brake_t = -1.0
	_step_reveal(delta)
	_update_fade()
	var on := riding()
	_apply_mode(on)
	if not on:
		_ride_time = 0.0
		_said_hello = false
		_set_feel(Vector3.ZERO, 0.0, 0.0)
		return
	_paint()
	_ride_time += delta
	if not _said_hello and _ride_time >= DRIVER_LINE_AT and not braking():
		_said_hello = true
		get_tree().call_group("captions", "add_line", I18n.t("Driver: Pick a job back there, I'm just driving in circles."))
	_speed = brake_speed(_brake_t) if braking() else CRUISE
	_offset = slide(_offset, _speed, delta)
	_scenery.position.z = -_offset
	_t += delta * (_speed / CRUISE)
	_step_bumps(delta)
	_step_band()
	_step_car(delta)
	_step_props(delta)
	var s := sway(_t, _bump)
	var lean := lurch(_brake_t) if braking() else 0.0
	var me = heist.get_player(multiplayer.get_unique_id())
	var offset := Vector3(0, s.y, 0)
	if me != null and lean != 0.0:
		var head := me.get_node_or_null("Head") as Node3D
		if head != null:  # toward the cab (+Z) in the head's own space
			offset += head.global_basis.inverse() * Vector3(0, 0, LURCH_M * lean)
	_set_feel(offset, s.pitch + deg_to_rad(LURCH_PITCH_DEG) * lean, s.roll)


## At the black (#555): our target built (heist._process builds it once the card
## is drawn); the host also waits for the crew's builds (TargetLoad.LOAD_WAIT),
## and a client for the host's arrival.
func _ready_to_arrive() -> bool:
	var lvl = heist.level
	var built: bool = lvl != null and is_instance_valid(lvl) and lvl.full
	if multiplayer.is_server():
		var loading: int = heist.crew_loading(_brake_crew) if not _brake_crew.is_empty() else 0
		if TargetLoad.may_arrive(built, loading, _loading.waited()):
			if built and loading > 0:
				print("[ride] arriving without %d still building (%.0f s)" % [loading, _loading.waited()])
			return true
		return false
	return built and (_host_arrived or not heist.is_staging())


## The player's own camera, or null (a spectator, a test's stand-in).
func _my_camera() -> Camera3D:
	var me = heist.get_player(multiplayer.get_unique_id())
	return me.get_node_or_null("Head/Camera3D") as Camera3D if me != null else null


## Every peer, at the black: the fade comes up on the target from over the van.
func _start_reveal() -> void:
	var eyes := _my_camera()
	if eyes == null or not eyes.current or (DisplayServer.get_name() == "headless" and not reveal_headless):
		return
	if _reveal == null:
		_reveal = Camera3D.new()
		_reveal.name = "RevealCamera"
		add_child(_reveal)
	_reveal.global_transform = reveal_shot(0.0, 0.0)
	_reveal.fov = REVEAL_FOV
	_reveal.make_current()
	_reveal_t = 0.0


## The reveal's shot `t` s in (0..REVEAL_TIME), pushing in by `motion` (0..1).
static func reveal_shot(t: float, motion: float) -> Transform3D:
	var u := clampf(t / REVEAL_TIME, 0.0, 1.0)
	var at := REVEAL_FROM + REVEAL_PUSH * motion * (1.0 - pow(1.0 - u, 2.0))
	return Transform3D(Basis.IDENTITY, at).looking_at(REVEAL_LOOK, Vector3.UP)


func _step_reveal(delta: float) -> void:
	if _reveal_t < 0.0:
		return
	_reveal_t += delta
	var eyes := _my_camera()
	if eyes == null or not _reveal.current:
		_reveal_t = -1.0
		_reveal.current = false  # no body to cut to: let the viewport pick (spectator, overview)
		return
	var motion: float = clampf(float(Settings.get_value("camera_motion")), 0.0, 1.0)
	_reveal.global_transform = reveal_shot(_reveal_t, motion)
	if _reveal_t >= REVEAL_TIME:
		eyes.make_current()  # the cut: in the cargo, looking out at it
		_reveal_t = -1.0


func _update_fade() -> void:
	var a := 0.0
	if _brake_t >= BRAKE_TIME:
		var t := _brake_t - BRAKE_TIME
		a = clampf(t / FADE_OUT, 0.0, 1.0) if t < FADE_OUT else clampf(1.0 - (t - FADE_OUT) / FADE_IN, 0.0, 1.0)
	_fade.color.a = a
	_fade.visible = a > 0.0


## The road set on or off; the target hidden while it's on.
func _apply_mode(on: bool) -> void:
	if _shown != on:
		_shown = on
		_set.visible = on
		_tailgate.collision_layer = 1 if on else 0
		_floor.collision_layer = 1 if on else 0
		if not on:
			_band.light_energy = 0.0
	var level = heist.get("level") if heist != null else null
	if level != null and is_instance_valid(level) and level.visible == on:
		level.visible = not on  # the job board may have built a new one


func _paint() -> void:
	var key := str(heist.get("van_paint"))
	if key == _painted:
		return
	_painted = key
	_van.paint(Unlocks.get_def(key).get("look", {}).get("color", Color(0.85, 0.85, 0.88)))


func _set_feel(offset: Vector3, pitch: float, roll: float) -> void:
	var me = heist.get_player(multiplayer.get_unique_id()) if heist != null else null
	var feel := me.get_node_or_null("CameraFeel") as CameraFeel if me != null else null
	if feel == null:
		return
	feel.ride_offset = offset
	feel.ride_pitch = pitch
	feel.ride_roll = roll


func _step_bumps(delta: float) -> void:
	_bump = _bump * exp(-BUMP_DECAY * delta) if _bump > 0.002 else 0.0
	if braking():
		return
	_next_bump -= delta
	if _next_bump <= 0.0:
		_next_bump = _rng.randf_range(BUMP_MIN, BUMP_MAX)
		_bump = 1.0
		_prop_vy = maxf(_prop_vy, 1.1)  # the parcel and the pigeon hop
		_swing_v += _rng.randf_range(-1.5, 1.5)
		var sfx := get_tree().root.find_child("Sfx", true, false)  # i18n-ignore
		if sfx != null and sfx.has_method("play") and DisplayServer.get_name() != "headless":
			sfx.play("prop_knock", Vector3(1.6, 1.0, 11.2), true, true)  # a soft rattle


## A band of streetlight passing down the cargo, front to back, once a lamp.
func _step_band() -> void:
	var period := LAMP_STEP / 2.0  # lamps on both sides, staggered
	var u := fposmod(_offset, period) / period
	_band.position = Vector3(-0.4, 2.3, lerpf(DispatchVan.REAR_Z + 6.5, DispatchVan.REAR_Z - 0.5, u))
	_band.light_energy = sin(u * PI) * 1.6 * clampf(_speed / CRUISE, 0.0, 1.0)


func _step_car(delta: float) -> void:
	if _car_z > 900.0:
		_car_wait -= delta
		if _car_wait <= 0.0 and not braking():
			_car_z = DispatchVan.REAR_Z - 1.0  # just past our back doors
			_car.position.x = 4.3
	else:
		_car_z -= (_speed + 9.0) * delta  # faster than us: it pulls away
		if _car_z < -170.0:
			_car_z = 1000.0
			_car_wait = _rng.randf_range(5.0, 11.0)
	_car.position.z = _car_z
	_car.visible = _car_z < 900.0


func _step_props(delta: float) -> void:
	_prop_vy -= 9.8 * delta
	_prop_hop = maxf(0.0, _prop_hop + _prop_vy * delta)
	if _prop_hop <= 0.0 and _prop_vy < 0.0:
		_prop_vy = 0.0  # landed
	_parcel.position.y = 0.77 + _prop_hop * 0.6
	_pigeon.position.y = 1.03 + _prop_hop
	_pigeon.rotation.z = _prop_hop * 0.8
	# The straps and the sign swing with the sway, and lurch on the brake.
	var target: float = sway(_t, 0.0).roll * 6.0 - (lurch(_brake_t) * 0.5 if braking() else 0.0)
	_swing_v += (target - _swing) * 18.0 * delta
	_swing_v *= exp(-2.5 * delta)
	_swing += _swing_v * delta
	_straps.rotation.z = _swing * 0.5  # sideways, about the rail
	_sign.rotation.x = -_swing
