class_name HSSecurityArt
extends RefCounted
## High Street's security fittings in their art (#856, #753;
## tools/blender/build_hs_public_props_6.py -> hs_public_props_6.glb):
## - every security camera (the shared SecurityCamera draws a white box on a
##   white stub, floating under the ceiling): a cream and jade housing with a
##   brass-ringed lens on the camera's own turning head, and a bracket of its
##   own on the level, a stem up to a rose on the ceiling over it (outdoors,
##   where there is no ceiling, an arm to the nearest wall or fence). The
##   camera's lamp, light, sight and sweep are the shared script's, untouched;
## - a blind window on the light-well side of the security room's wall (#847
##   walled the room off: HSWalls now gives that face the staff walls' dado
##   and trim).
## Visual only. Call after HSPopulation.build (the cameras).

const MOUNT := "cam_mount"
const HEAD := "cam_head"
const WINDOW := "blind_window"
## The bracket as modelled: its rose's top this far over the camera's pivot, its stem's foot this far over it
## (clear of the housing): it is stretched between the two to reach the ceiling.
const MOUNT_H := 0.5
const MOUNT_FOOT := 0.125
## Outdoors a camera stands half a metre off its yard's edge: its arm reaches this far, to the face of the wall there.
const OUTDOOR_REACH := 0.3
## A basement's ceiling over its floor (the ground's slab is 0.5 m thick).
const BASEMENT_CEILING := 3.2
## The blind window: the middle of the security room's wall on the light-well, on that wall's face (plan), facing +z.
const WINDOW_AT := Vector3(8.0, Storey.HEIGHT, -22.0 + Level.WALL_T / 2.0)

static var last_counts := {}


static func build(lvl: HighStreetLevel) -> Dictionary:
	var counts := {"cameras": 0, "windows": 0}
	last_counts = counts
	if HSRailings.greybox_only:
		return counts
	if HSArtProps.has(MOUNT) and HSArtProps.has(HEAD):
		for cam: Node3D in lvl.cameras:
			_bracket(lvl, cam)
			if cam.is_node_ready():
				_housing(cam)
			else:
				cam.ready.connect(_housing.bind(cam), CONNECT_ONE_SHOT)
			counts.cameras += 1
	if HSArtProps.has(WINDOW):
		var at := HSHallArt.placed(lvl, Transform3D(Basis.IDENTITY, WINDOW_AT))
		HSArtProps.place("1:security", WINDOW, at[0], at[1])
		counts.windows += 1
		HSArtProps.emit(lvl, "SecurityArt")
	return counts


## The storey a camera at height `y` hangs in (the one whose floor is under it).
static func storey_of(y: float) -> int:
	return floori(y / Storey.HEIGHT + 0.001)


## The ceiling over level point `p`'s storey.
static func ceiling_over(p: Vector3) -> float:
	var k := storey_of(p.y)
	return Storey.y(k) + (BASEMENT_CEILING if k < 0 else Level.WALL_H)


## Where a camera at plan point `p` hangs from: Vector3.UP under a room's ceiling; outdoors the plan direction
## to the nearest wall or fence (the next cell is another room), or UP if there is none. Pure.
static func hangs_from(p: Vector3) -> Vector3:
	var k := storey_of(p.y)
	var here := HSRooms.room_at(k, p.x, p.z)
	if here != "" and String(HSRooms.room(here).kind) != HSRooms.OUTDOOR:
		return Vector3.UP
	for d: Vector3 in [Vector3.RIGHT, Vector3.LEFT, Vector3.BACK, Vector3.FORWARD]:
		if HSRooms.room_at(k, p.x + d.x * 0.6, p.z + d.z * 0.6) != here:
			return d
	return Vector3.UP


## The camera's bracket, on the level (it does not sweep with the camera).
static func _bracket(lvl: HighStreetLevel, cam: Node3D) -> void:
	var plan := lvl._m(cam.position)
	var to := hangs_from(plan)
	var reach := ceiling_over(plan) - plan.y if to == Vector3.UP else OUTDOOR_REACH
	var s := maxf(0.2, (reach - MOUNT_FOOT) / (MOUNT_H - MOUNT_FOOT))
	var fit := Transform3D(Basis.from_scale(Vector3(1, s, 1)), Vector3(0, reach - MOUNT_H * s, 0))
	var turn := Basis.IDENTITY
	if to != Vector3.UP:
		var d := Vector3(-to.x, 0, to.z) if lvl.mirrored else to
		turn = Basis(Vector3.UP.cross(d).normalized(), PI / 2.0)  # the stem's up laid over towards the wall
	var mi := MeshInstance3D.new()
	mi.name = "CamBracket"
	mi.mesh = HSArtProps.mesh_of(MOUNT, Transform3D(turn, Vector3.ZERO) * fit)
	mi.position = cam.position
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.set_meta("no_batch", true)
	lvl.add_child(mi, true)


## The housing on the camera's head, the shared script's two boxes hidden (its lamp and light stay).
static func _housing(cam: Node3D) -> void:
	var head := cam.get_node_or_null("Head") as Node3D
	if head == null or head.has_node("Housing"):  # i18n-ignore (a node name)
		return
	for n in cam.get_children() + head.get_children():
		var box := n as MeshInstance3D
		if box != null and box.mesh is BoxMesh:
			box.visible = false
	var mi := MeshInstance3D.new()
	mi.name = "Housing"
	mi.mesh = HSArtProps.mesh_of(HEAD)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	head.add_child(mi)
