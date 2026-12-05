class_name ManualPhotos
extends Node
## The polaroids in Heisting for Dummies (#571): a real snapshot of each
## route step's room, taken in the level from a corner at eye height, once per
## room per level build, and kept. ManualView asks for the route's rooms
## (photo()) while the book is in this player's hand or open; one camera
## (a small SubViewport, made on the first picture and reused: a new one cost a
## ~35 ms frame each) takes a picture every GAP_FRAMES frames, ~6-10 ms each, so
## a book nobody holds costs nothing. Local to each machine: what the camera
## sees is whatever this peer's level shows right now.
##
## A run without a renderer (headless) takes none: the pages show an empty
## frame instead.

## The photo's pixels (a polaroid's square-ish window).
const SIZE := Vector2i(256, 224)
const FOV := 74.0
const EYE := 1.65
## The camera stands this far in from the room's walls.
const INSET := 0.45
const LOOK_HEIGHT := 0.9
const FAR := 40.0
## Frames between two pictures, so a page of them doesn't cost a run of slow frames.
const GAP_FRAMES := 4

## room code -> the photo (an ImageTexture), for the level followed.
var _cache := {}
## Room codes waiting for their picture, oldest first.
var _queue: Array[String] = []
var _level_id := 0
var _busy := false
var _wait := 0
var _sv: SubViewport
var _cam: Camera3D
## Pictures taken since the level changed (tests and the perf check read it).
var taken := 0


## The photo of `code` on `level`, or null while it develops (it's queued) or
## when there's no camera to take it.
func photo(level: Node3D, code: String) -> Texture2D:
	if level == null or not can_take() or level.get("full") == false:
		return null  # no renderer; or the ride's van-only level (#555): nothing to photograph yet
	_follow(level)
	if _cache.has(code):
		return _cache[code]
	if table_of(level) == null:
		return null  # a level without a room plan: nothing to photograph
	if not code in _queue and room_of(code, table_of(level)).size() > 0:
		_queue.append(code)
	return null


## Throw the photos away: a new heist (Play again on the same layout keeps the
## level, but last heist's open vault and sleeping guards aren't tonight's).
func forget() -> void:
	_cache.clear()
	_queue.clear()
	taken = 0


## True while a picture is being taken.
func busy() -> bool:
	return _busy


## True when this machine renders (not headless).
static func can_take() -> bool:
	return DisplayServer.get_name() != "headless"


func _follow(level: Node3D) -> void:
	if level.get_instance_id() == _level_id:
		return
	_level_id = level.get_instance_id()
	_cache.clear()

	_queue.clear()
	taken = 0


func _process(_delta: float) -> void:
	_wait -= 1
	if _busy or _queue.is_empty() or _wait > 0:
		return
	_wait = GAP_FRAMES
	var lvl := instance_from_id(_level_id) as Node3D if _level_id != 0 else null
	if lvl == null or not lvl.is_inside_tree():
		_queue.clear()
		return
	_take(lvl, _queue.pop_front())


## One picture: the camera's SubViewport (one, reused) rendered once from the
## room's corner, read back into an image. No point-light shadows and a short
## far plane: it's a polaroid.
func _take(lvl: Node3D, code: String) -> void:
	if table_of(lvl) == null:
		return
	var p := pose(room_of(code, table_of(lvl)), bool(lvl.get("mirrored")))
	if p.is_empty():
		return
	_busy = true
	var level_id := _level_id
	if _sv == null:
		_sv = SubViewport.new()
		_sv.name = "Camera"
		_sv.size = SIZE
		_sv.world_3d = get_viewport().find_world_3d()
		_sv.positional_shadow_atlas_size = 0
		_cam = Camera3D.new()
		_cam.fov = FOV
		_cam.near = 0.05
		_cam.far = FAR
		_sv.add_child(_cam)
		add_child(_sv)
		_cam.current = true
	_sv.render_target_update_mode = SubViewport.UPDATE_ONCE
	_cam.global_position = lvl.to_global(p[0])
	_cam.look_at(lvl.to_global(p[1]), Vector3.UP)
	# The Grand Bank hides what the player's camera can't see (GBDistricts):
	# show the photo's room too, for the frame it's taken.
	var districts = lvl.get("districts")
	if districts != null and is_instance_valid(districts):
		districts.show_also(p[0])
	await RenderingServer.frame_post_draw
	if districts != null and is_instance_valid(districts):
		districts.show_main()
	if level_id == _level_id and is_instance_valid(lvl):
		var img := _sv.get_texture().get_image()
		if img != null and not img.is_empty():
			_cache[code] = ImageTexture.create_from_image(img)
			taken += 1
	_busy = false


## The room table of `level` (Level.room_table(), #606), or null.
static func table_of(level: Node) -> Script:
	return (level as Level).room_table() if level is Level else null


## The room with this code in `table` (the Grand Bank's by default): {code,
## name, k, rect (its biggest)}, or {} when the code names no room. Pure.
static func room_of(code: String, table: Script = null) -> Dictionary:
	var t: Variant = table if table != null else GrandBankRooms
	for r: Dictionary in t.rooms():
		if r.code != code:
			continue
		var big: Rect2 = r.rects[0]
		for x: Rect2 in r.rects:
			if x.get_area() > big.get_area():
				big = x
		return {"code": code, "name": r.name, "k": int(r.k), "rect": big}
	return {}


## Where the camera stands and what it looks at, level-local: in the room's
## biggest rect's corner nearest the bank's front (the street, +z), INSET from
## the walls at eye height, looking across to the opposite corner. [eye,
## target], or [] for no room. Pure.
static func pose(room: Dictionary, mirrored: bool) -> Array:
	if room.is_empty():
		return []
	var r: Rect2 = room.rect
	var floor_y := Storey.y(int(room.k))
	var inset := minf(INSET, minf(r.size.x, r.size.y) * 0.25)
	var eye := Vector3(r.position.x + inset, floor_y + EYE, r.end.y - inset)
	var far := Vector3(r.end.x - inset, floor_y + LOOK_HEIGHT, r.position.y + inset)
	if mirrored:
		eye.x = -eye.x
		far.x = -far.x
	return [eye, far]
