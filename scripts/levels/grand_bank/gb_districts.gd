class_name GBDistricts
extends Node
## District visibility, NPC sleep and network relevance on the Grand Bank
## (stage 3, #353; spec section 8, "Draw calls", "NPC cost" and "Network").
## It replaces stage 2's storey cull.
##
## An **area** is a district on one storey ("0:D2", the grand hall's ground
## floor), or "OUT" (the street, the lanes, the yard, the sky). Every room of
## GrandBankRooms belongs to one. What an area can see is derived from the plan,
## not written by hand, so it can't drift from the rooms:
## - itself and every area touching it on its storey (through a door or a wall:
##   a wall between two districts belongs to both);
## - the storey above or below through a hole in a floor (a stair, a ladder's
##   hatch, the chute);
## - **columns** open to the sky or the dome (the atrium, the courts): a camera
##   in one, or looking into one, sees the whole column and everything round it;
## - the roof sees the terraces; outside sees what touches the outside on its
##   storey. A camera in a wall keeps the area it had.
##
## Every peer with a camera (render): each mesh, label and light in the level is
## tagged with the areas it touches (tags_for_box); one whose areas are all out
## of sight is hidden by render layers (`layers` = 0), so no gameplay rule
## notices. Static batches get their tags when the batcher makes them
## (Arch.batch_static's tagger: a batch never mixes tags). Things that move
## (loot, NPCs, the cart) are re-tagged by where they stand, 5 times a second.
##
## The host: every physics tick it finds each player's area. An NPC whose area
## isn't in sight of any player's (awake_set) may sleep on its rail (guard.gd,
## civilian.gd), and the NPCs' synchronizers send only to peers whose player is
## within one more hop (relevant_set): the rest get nothing until it matters.

const H := Storey.HEIGHT
const OUT := "OUT"
## Seconds between checks of things that move (render).
const EVERY := 0.2
## How far past a box's edge its tags reach (m): a wall on a grid line touches
## the rooms on both sides.
const MARGIN := 0.6
## Districts whose open cells (the atrium, the courts) make a column.
const COLUMNS := ["D2", "D14"]

# --- Pure: areas --------------------------------------------------------------------------

## The storey a point at height `y` (feet, a floor box's bottom) is on. Pure.
static func storey_of(y: float) -> int:
	return floori((y + 0.3) / H)


## The storey a camera at height `y` (an eye) is on: the nearer floor, so on a
## stair the next storey counts halfway. Pure.
static func camera_storey(y: float) -> int:
	return roundi((y - 1.5) / H)


## The area at storey `k`, (x, z) unmirrored: "k:D", OUT, or "" in solid
## ground (below the street, outside the rooms). Pure.
static func area_at(k: int, x: float, z: float) -> String:
	var g := GrandBankRooms.grid(k)
	var i: int = g.get(Vector2i(floori(x), floori(z)), -1)
	if i >= 0:
		return "%d:%s" % [k, GrandBankRooms.rooms()[i].district]
	return "" if k < 0 else OUT


## The area of a body standing at `p` (level space; `mirrored` flips x back). Pure.
static func area_of(p: Vector3, mirrored: bool) -> String:
	return area_at(storey_of(p.y), -p.x if mirrored else p.x, p.z)


## The areas a box touches (level space, already mirrored): every storey it
## spans, sampled every 2 m over its footprint grown by MARGIN. A thin box at a
## floor (a slab, a floor) is the ceiling of the storey under it too. Solid
## ground is skipped. Sorted, so equal sets compare equal. Pure.
static func tags_for_box(box: AABB, mirrored: bool) -> PackedStringArray:
	if mirrored:
		box.position.x = -(box.position.x + box.size.x)
	var k0 := storey_of(box.position.y)
	var k1 := maxi(k0, floori((box.end.y - 0.4 + 0.3) / H))
	if k0 < 0 and box.end.y > -0.05:
		k1 = maxi(k1, 0)  # the street's ground: the ground floor's
	if box.size.y <= 0.35 and absf(box.position.y + box.size.y * 0.5 - Storey.y(k0)) <= 0.35:
		k0 -= 1  # a slab or a floor: the ceiling below it
	var x0 := box.position.x - MARGIN
	var x1 := box.end.x + MARGIN
	var z0 := box.position.z - MARGIN
	var z1 := box.end.z + MARGIN
	var nx := maxi(1, ceili((x1 - x0) / 2.0))
	var nz := maxi(1, ceili((z1 - z0) / 2.0))
	var seen := {}
	for k in range(k0, k1 + 1):
		for i in nx + 1:
			var x := x0 + (x1 - x0) * i / nx
			for j in nz + 1:
				var a := area_at(k, x, z0 + (z1 - z0) * j / nz)
				if a != "":
					seen[a] = true
	var out := PackedStringArray(seen.keys())
	out.sort()
	return out


## Can the sun reach anything with these tags? Outside, the roof and terraces,
## the courts. Indoors the roof's own shadow already covers everything, so an
## indoor wall's sun shadow is never seen: it isn't drawn. Pure.
static func outdoor(tags: PackedStringArray) -> bool:
	for t in tags:
		if t == OUT or t.ends_with(":D10") or t.ends_with(":D14"):
			return true
	return false


## The tag set as one string. Pure.
static func tag_key(tags: PackedStringArray) -> String:
	return ",".join(tags)


## Arch.batch_static's tagger: [group, tags]. A batch holds one area's meshes
## (the area at the box's middle; outdoor ones apart, so they keep their sun
## shadow) and shows when any of its meshes' areas is in sight: one batch per
## area and material, not one per combination of areas (that tripled the
## batches). Pure.
static func batch_group(box: AABB, mirrored: bool) -> Array:
	var tags := tags_for_box(box, mirrored)
	var c := box.get_center()
	var primary := area_at(storey_of(box.position.y + 0.05), -c.x if mirrored else c.x, c.z)
	if primary == "" or not primary in tags:
		primary = tags[0] if not tags.is_empty() else ""
	return [primary + ("|sun" if outdoor(tags) else ""), tag_key(tags)]


# --- Pure: what sees what -------------------------------------------------------------------

static var _adj := {}
static var _vlinks := {}
static var _columns := {}
static var _visible := {}
static var _relevant := {}


## Areas touching `a` on its storey (OUT included). Pure, cached.
static func neighbours(a: String) -> Dictionary:
	_build_graph()
	return _adj.get(a, {})


## Areas joined to `a` through a hole in a floor, above or below. Pure, cached.
static func vertical(a: String) -> Dictionary:
	_build_graph()
	return _vlinks.get(a, {})


static func _link(table: Dictionary, a: String, b: String) -> void:
	if a == "" or b == "" or a == b:
		return
	if not table.has(a):
		table[a] = {}
	if not table.has(b):
		table[b] = {}
	table[a][b] = true
	table[b][a] = true


static func _build_graph() -> void:
	if not _adj.is_empty():
		return
	var all := GrandBankRooms.rooms()
	for k in range(GrandBankRooms.LOWEST, GrandBankRooms.HIGHEST + 1):
		var g := GrandBankRooms.grid(k)
		for cell: Vector2i in g:
			var a := "%d:%s" % [k, all[g[cell]].district]
			for d: Vector2i in [Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(0, -1)]:
				var b := area_at(k, cell.x + d.x + 0.5, cell.y + d.y + 0.5)
				if b != a:
					_link(_adj, a, b)
		# Down through this storey's floor: stair flights, hatches, the atrium,
		# the courts above the ground floor, shafts.
		if k <= GrandBankRooms.LOWEST:
			continue
		var holes := GrandBankRooms.holes_on(k)
		for cell: Vector2i in g:
			var r: Dictionary = all[g[cell]]
			var c := Vector2(cell.x + 0.5, cell.y + 0.5)
			var open: bool = r.kind in [GrandBankRooms.VOID, GrandBankRooms.SHAFT] or (r.kind == GrandBankRooms.WELL and k != 0)
			if not open:
				for h in holes:
					if h.has_point(c):
						open = true
						break
			if not open:
				continue
			var a := "%d:%s" % [k, r.district]
			var below := area_at(k - 1, c.x, c.y)
			_link(_vlinks, a, below)
			if r.district in COLUMNS and below.ends_with(":" + str(r.district)):
				_link(_columns, a, below)
	# A crawl between storeys (the barrel ramp, #500) joins its two ends like a hole.
	for l: Dictionary in GrandBankRooms.LINKS:
		if l.kind == "crawl":
			_link(_vlinks, area_at(int(l.a[0]), float(l.a[1]), float(l.a[2])), area_at(int(l.b[0]), float(l.b[1]), float(l.b[2])))


## Every area in `a`'s column (the atrium, a court), `a` included. Pure.
static func _column(a: String) -> Array[String]:
	var out: Array[String] = [a]
	var i := 0
	while i < out.size():
		for b: String in _columns.get(out[i], {}):
			if not b in out:
				out.append(b)
		i += 1
	return out


## Every area a camera in area `a` may see (see the class comment). Pure, cached.
static func visible_from(a: String) -> Dictionary:
	_build_graph()
	if _visible.has(a):
		return _visible[a]
	var out := {a: true}
	if a == "":
		_visible[a] = out
		return out
	var near: Dictionary = _adj.get(a, {})
	for b: String in near:
		out[b] = true
	for b: String in _vlinks.get(a, {}):
		out[b] = true
	# Columns: in one, or looking into one from beside it.
	var starts: Array[String] = []
	for b: String in out.keys():
		if _columns.has(b):
			starts.append(b)
	for s in starts:
		for c in _column(s):
			out[c] = true
			for b: String in _adj.get(c, {}):
				out[b] = true
	# The roof sees the terraces, and the terraces the roof.
	if a.ends_with(":D10"):
		out["2:D10"] = true
		out["3:D10"] = true
	_visible[a] = out
	return out


## OUT seen from a camera outside on storey `k`: what touches the outside there,
## and the roof and terraces from up high. Pure, cached.
static func visible_outside(k: int) -> Dictionary:
	var key := "OUT@%d" % k
	if _visible.has(key):
		return _visible[key]
	var out := {OUT: true}
	var kk := clampi(k, 0, GrandBankRooms.HIGHEST)
	for b: String in neighbours(OUT):
		if b.begins_with("%d:" % kk):
			out[b] = true
	if kk >= 2:
		out["2:D10"] = true
		out["3:D10"] = true
	_visible[key] = out
	return out


## A camera's visible areas: its area, or outside by its storey. Pure.
static func visible_for(a: String, k: int) -> Dictionary:
	return visible_outside(k) if a == OUT else visible_from(a)


## Where a player at area `a` (storey `k`) gets NPC updates from: what they can
## see, plus one more hop round it. Pure, cached.
static func relevant_from(a: String, k: int) -> Dictionary:
	var key := "%s@%d" % [a, k]
	if _relevant.has(key):
		return _relevant[key]
	var seen := visible_for(a, k)
	var out := seen.duplicate()
	for b: String in seen:
		for c: String in neighbours(b):
			out[c] = true
		for c: String in vertical(b):
			out[c] = true
	_relevant[key] = out
	return out


## Does a set of tags have one in `visible`? An empty set is always shown. Pure.
static func shows(tags: PackedStringArray, visible: Dictionary) -> bool:
	if tags.is_empty():
		return true
	for t in tags:
		if visible.has(t):
			return true
	return false


# --- Every peer with a camera: hiding what can't be seen ----------------------------------

## A hidden visual's visibility range starts this far away: never drawn (#584).
const HIDDEN_FROM := 1.0e6
var mirrored := false
## Static things: [GeometryInstance3D or Light3D, its tags, its own layers, shown].
var _static: Array = []
## Things that move: [VisualInstance3D, the node whose position counts, its own layers, shown].
var _moving: Array = []
var _cam_area := ""
var _cam_k := 0
var _visible_now := {}
var _t := 0.0
## Render culling is on (off in a headless host: nothing draws).
var render := true


## Every visual under `node` is hidden when the areas it touches are out of
## sight. Things already tracked aren't tracked twice.
func track_static(node: Node) -> void:
	for c in node.find_children("*", "VisualInstance3D", true, false):
		_add_static(c as VisualInstance3D)
	if node is VisualInstance3D:
		_add_static(node as VisualInstance3D)


func _add_static(v: VisualInstance3D) -> void:
	if v.has_meta("gb_vis") or v is DirectionalLight3D:
		return
	var up := v.get_parent()
	while up != null and up != get_parent():
		if up.has_meta("gb_moving"):
			return  # part of something that moves (an NPC's torch)
		up = up.get_parent()
	var tags: PackedStringArray
	if v.has_meta("vis"):
		tags = v.get_meta("vis")
	else:
		tags = tags_for_box(_level_box(v), mirrored)
	v.set_meta("gb_vis", true)
	_static.append([v, tags, _mask_of(v), true])


## Every visual under `node` is shown by where `node` stands (loot, an NPC).
func track_moving(node: Node3D) -> void:
	node.set_meta("gb_moving", true)
	for c in node.find_children("*", "VisualInstance3D", true, false):
		if not c.has_meta("gb_vis") and not c is Light3D:  # a guard's torch is gameplay's
			c.set_meta("gb_vis", true)
			_moving.append([c, node, (c as VisualInstance3D).layers, true])


## An NPC's cartoon body is hidden whole by where `npc` stands (its `visible`,
## nobody else's: toggling the render layers of a rigged body that a torch
## lights crashed the renderer at exit, Godot 4.7.2). Its label and capsule
## stay as they are; its torch is gameplay's.
func track_npc(npc: Node3D, body: Node3D) -> void:
	npc.set_meta("gb_moving", true)
	_moving.append([body, npc, -1, true])
	# Each body is ~19 small meshes. Indoors the roof's shadow already covers
	# them, so they cast none from the sun, and past NPC_DRAW_RANGE they aren't drawn.
	for c in body.find_children("*", "GeometryInstance3D", true, false):
		var g := c as GeometryInstance3D
		g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		g.visibility_range_end = NPC_DRAW_RANGE


## How far an NPC's body is drawn (m): the hall's length and a bit.
const NPC_DRAW_RANGE := 50.0  # the polish pass: was 30


## What's switched off to hide it: a mesh's render layers; a fixed light is
## switched off (render layers don't hide a light).
static func _mask_of(v: VisualInstance3D) -> int:
	return 1 if v is Light3D else v.layers


## A visual's box in level space (lights: a small box at the light).
func _level_box(v: VisualInstance3D) -> AABB:
	var lvl := get_parent() as Node3D
	var to_level := lvl.global_transform.affine_inverse() * v.global_transform if lvl != null and v.is_inside_tree() else v.transform
	if v is Light3D:
		return AABB(to_level.origin - Vector3(0.1, 0.1, 0.1), Vector3(0.2, 0.2, 0.2))
	return to_level * v.get_aabb()


## How many visuals are hidden right now (tests, the perf notes).
## Is `v` hidden by district culling now (its visibility range, or a light's
## or other visual's layers)? Pure but for the node.
static func is_hidden(v: VisualInstance3D) -> bool:
	if v is GeometryInstance3D and (v as GeometryInstance3D).visibility_range_begin >= HIDDEN_FROM:
		return true
	return v.layers == 0


func hidden_count() -> int:
	var n := 0
	for e in _static:
		if not e[3]:
			n += 1
	for e in _moving:
		if not e[3]:
			n += 1
	return n


func tracked_count() -> int:
	return _static.size() + _moving.size()


## Shows and hides for a camera at `cam_pos` (level space). Tests call it.
func update_for(cam_pos: Vector3) -> void:
	_update_static(cam_pos)
	_update_moving(cam_pos)


func _update_static(cam_pos: Vector3) -> void:
	var k := camera_storey(cam_pos.y)
	var a := area_at(k, -cam_pos.x if mirrored else cam_pos.x, cam_pos.z)
	if a == "":
		a = _cam_area  # in a wall or the ground: as before
	if a != _cam_area or k != _cam_k or _visible_now.is_empty():
		_cam_area = a
		_cam_k = k
		_visible_now = visible_for(a, k)
		for e in _static:
			_apply(e, shows(e[1], _visible_now))


func _update_moving(cam_pos: Vector3) -> void:
	for e in _moving:
		if is_instance_valid(e[1]) and is_instance_valid(e[0]):
			_apply(e, _moving_shown(e, _visible_now))
	_torch_shadows(cam_pos)


func _moving_shown(e: Array, visible: Dictionary) -> bool:
	var n: Node3D = e[1]
	var at := area_of(n.position if n.get_parent() == get_parent() else _to_level(n.global_position), mirrored)
	return at == "" or visible.has(at)


## A second camera at `pos` (level-local) this frame, the manual's polaroids
## (#571, ManualPhotos): also show what it would see, on top of what the main
## camera sees (showing more never hides anything from the main view). Call
## show_main() once it has drawn.
func show_also(pos: Vector3) -> void:
	var k := camera_storey(pos.y)
	var a := area_at(k, -pos.x if mirrored else pos.x, pos.z)
	if a == "":
		return
	var extra := visible_for(a, k)
	for e in _static:
		if not e[3] and shows(e[1], extra):
			_apply(e, true)
	for e in _moving:
		if not e[3] and is_instance_valid(e[1]) and is_instance_valid(e[0]) and _moving_shown(e, extra):
			_apply(e, true)


## Back to what the main camera sees, after show_also().
func show_main() -> void:
	for e in _static:
		_apply(e, shows(e[1], _visible_now))
	for e in _moving:
		if is_instance_valid(e[1]) and is_instance_valid(e[0]):
			_apply(e, _moving_shown(e, _visible_now))


## Only the TORCH_SHADOWS guards nearest the camera (within TORCH_SHADOW_RANGE)
## light with shadows: each shadowed torch redraws everything round it.
const TORCH_SHADOWS := 2
const TORCH_SHADOW_RANGE := 16.0


func _torch_shadows(cam_pos: Vector3) -> void:
	var gs: Array = heist.get_guards() if heist != null and heist.has_method("get_guards") else []
	var near: Array = []
	for g in gs:
		if is_instance_valid(g) and g.has_method("set_torch_shadow"):
			var d: float = _to_level(g.global_position).distance_to(cam_pos)
			if d <= TORCH_SHADOW_RANGE:
				near.append([d, g])
			else:
				g.set_torch_shadow(false)
	near.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	for i in near.size():
		near[i][1].set_torch_shadow(i < TORCH_SHADOWS)


func _apply(e: Array, show: bool) -> void:
	if show == e[3] or not is_instance_valid(e[0]):
		return
	e[3] = show
	if int(e[2]) == -1:
		(e[0] as Node3D).visible = show  # an NPC's body (track_npc)
		(e[0] as Node3D).process_mode = Node.PROCESS_MODE_INHERIT if show else Node.PROCESS_MODE_DISABLED  # nobody sees it animate
		if is_instance_valid(e[1]) and "drawn" in e[1]:
			e[1].drawn = show
	elif e[0] is Light3D:
		(e[0] as Light3D).visible = show
	elif e[0] is GeometryInstance3D:
		# Hidden by its visibility range, not its render layers (#584): the renderer
		# filters light pairs by layer mask, so geometry that changed while its layers
		# were 0 stayed paired; every light then errored when freed ("indexing did not
		# unpair geometries from light", ~1,000 a Play again) and the next swap crashed.
		var gi := e[0] as GeometryInstance3D
		if not gi.has_meta("gb_begin"):
			gi.set_meta("gb_begin", gi.visibility_range_begin)
		gi.visibility_range_begin = float(gi.get_meta("gb_begin")) if show else HIDDEN_FROM
	else:
		(e[0] as VisualInstance3D).layers = e[2] if show else 0


func _to_level(p: Vector3) -> Vector3:
	var lvl := get_parent() as Node3D
	return lvl.to_local(p) if lvl != null and lvl.is_inside_tree() else p


## The area the camera is in now (the debug overlay, tests).
func camera_area() -> String:
	return _cam_area


func _process(delta: float) -> void:
	if not render:
		return
	var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
	if cam == null:
		return
	var camera_pos := _to_level(cam.global_position)
	# Refresh the architecture before drawing from a new district or floor.
	# Moving props and torch shadows can still use the slower update interval.
	_update_static(camera_pos)
	_t -= delta
	if _t > 0.0:
		return
	_t = EVERY
	_update_moving(camera_pos)


# --- The host: players' areas, NPC sleep and relevance ------------------------------------

var heist: Node
## Host: peer id -> [area, storey] of their body, refreshed every physics tick.
var player_areas := {}
## Host: every area some player can see (NPCs here stay awake).
var awake_set := {}
## Host: peer id -> the areas that peer gets NPC updates from.
var relevant := {}
## Host: NPCs that may sleep (guards and civilians with a sleep switch).
var sleepers: Array[Node3D] = []
## Host, for the perf notes and tests: how many NPCs are awake / asleep now.
var awake_count := 0
var asleep_count := 0


## The stuck soak (docs/TESTING.md) keeps every NPC awake, so every patrol walks
## its real path: the environment variable HR_GB_AWAKE=1.
static var all_awake := OS.get_environment("HR_GB_AWAKE") == "1"


## Host: one tick of the bookkeeping. Tests call it with their own players.
## The full pass runs when a player changes area (so a sleeper wakes the tick
## a player comes into sight) and at least this often otherwise (NPCs move).
const FULL_PASS_EVERY := 0.25
var _players_key := ""
var _pass_left := 0.0
var _since_pass := 0.0
var _last_area := {}  # host: peer -> their last area that was on the plan
## Host: areas a body keeps awake (whoever's near), and the players' positions.
var body_set := {}
var _player_points: Array[Vector3] = []
## An NPC in sight of a player's area sleeps anyway past this far from every
## player (m): further than anyone perceives (18 m) and than NPC bodies are drawn
## (NPC_DRAW_RANGE), so nobody can tell; the street sees half the ground floor.
const WAKE_RANGE := 32.0


func _near_a_player(p: Vector3) -> bool:
	for q in _player_points:
		if q.distance_squared_to(p) <= WAKE_RANGE * WAKE_RANGE:
			return true
	return false
## Host: each sleeper's area at the last full pass (relevance reads it).
var npc_area := {}


func step_host(players: Array, delta := FULL_PASS_EVERY) -> void:
	var key := ""
	var areas := {}
	for p: Node3D in players:
		if not is_instance_valid(p):
			continue
		var pos := _to_level(p.global_position)
		var k := storey_of(pos.y)
		var a := area_of(pos, mirrored)
		var pid := str(p.name).to_int()
		if a == "":
			a = _last_area.get(pid, OUT)  # in a wall's doorway or off the plan: as before (QA)
		_last_area[pid] = a
		areas[pid] = [a, k]
		key += "%s|%s@%d;" % [p.name, a, k]
	_pass_left -= delta
	_since_pass += delta
	if key == _players_key and _pass_left > 0.0:
		return
	_players_key = key
	_pass_left = FULL_PASS_EVERY
	var since := _since_pass
	_since_pass = 0.0
	player_areas = areas
	awake_set = {}
	relevant.clear()
	for id: int in areas:
		var a: String = areas[id][0]
		var k: int = areas[id][1]
		for b: String in visible_for(a, k):
			awake_set[b] = true
		relevant[id] = relevant_from(a, k)
	body_set = {}
	_player_points.clear()
	for p: Node3D in players:
		if is_instance_valid(p):
			_player_points.append(p.global_position)
	# A body (out cold, tied, hands up) keeps its own district awake, so the
	# guards there find it on their rounds, whether a player is near or not (QA).
	if heist != null and heist.has_method("get_bodies") and not players.is_empty():
		for b: Node3D in heist.get_bodies():
			if is_instance_valid(b) and b.get("off_duty") != true:
				var ba := area_of(_to_level(b.global_position), mirrored)
				for c: String in visible_from(ba):
					body_set[c] = true
	awake_count = 0
	asleep_count = 0
	for n in sleepers:
		if not is_instance_valid(n):
			continue
		var a := area_of(_to_level(n.global_position), mirrored)
		npc_area[n] = a
		var seen := awake_set.has(a) and _near_a_player(n.global_position)
		var sleep := a != "" and not seen and not body_set.has(a) and not players.is_empty() and not all_awake
		n.set_sleeping(sleep)
		if n.has_method("sleep_tick"):
			n.sleep_tick(since)  # asleep, a guard walks his rail from here
		if n.get("sleeping") == true:
			asleep_count += 1
		else:
			awake_count += 1
	# A camera nobody can be seen by only sweeps (SecurityCamera.dormant).
	var lvl = get_parent()
	if lvl != null and lvl.get("cameras") != null:
		for c in lvl.cameras:
			if is_instance_valid(c) and "dormant" in c:
				c.dormant = not players.is_empty() and not all_awake and not awake_set.has(area_of(_to_level(c.global_position - Vector3(0, 2.5, 0)), mirrored))
	_update_sync_visibility()


## Host: may peer `peer` hear about the NPC at `npc`? Peers whose player isn't
## known yet (no body: staging, a spectator) hear about everything.
func relevant_to(peer: int, npc: Node3D) -> bool:
	if not relevant.has(peer) or not is_instance_valid(npc):
		return true
	var a: String = npc_area[npc] if npc_area.has(npc) else area_of(_to_level(npc.global_position), mirrored)
	return a == "" or relevant[peer].has(a)  # off the plan (a doorway): to be safe, everyone


## Host: NPC `npc`'s synchronizers only reach peers it's relevant to.
## They send 10 times a second, not every frame (clients render NPCs 100 ms in
## the past, NetInterp; a calm NPC moves 10 times a second), and their visibility is
## re-checked at each full pass, not every frame: thirty NPCs to three peers
## were most of the host's process time.
func filter_syncs(npc: Node) -> void:
	for c in npc.get_children():
		if c is MultiplayerSynchronizer:
			var s := c as MultiplayerSynchronizer
			s.add_visibility_filter(func(peer: int) -> bool: return relevant_to(peer, npc))
			npc.set("relevance_managed", true)  # only these hide when unheard of (is_stale)
			s.replication_interval = NPC_SEND_EVERY
			s.visibility_update_mode = MultiplayerSynchronizer.VISIBILITY_PROCESS_NONE
			_syncs.append(s)


const NPC_SEND_EVERY := 0.1  # as often as a calm NPC moves (Guard.think_hz 10)
var _syncs: Array[MultiplayerSynchronizer] = []


func _update_sync_visibility() -> void:
	for s in _syncs:
		if is_instance_valid(s) and s.is_inside_tree():
			s.update_visibility()


func _physics_process(delta: float) -> void:
	if heist == null or not multiplayer.is_server():
		return
	if not heist.is_active():
		if not relevant.is_empty():
			relevant.clear()  # between heists everyone hears about everyone (QA)
			_players_key = ""
			_update_sync_visibility()
		return
	step_host(heist.get_players(), delta)
