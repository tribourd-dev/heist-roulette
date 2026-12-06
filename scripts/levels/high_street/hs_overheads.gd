class_name HSOverheads
extends RefCounted
## High Street's overheads (#619): the ceiling pieces the Grand Bank's rooms
## hang from their ceilings (light fittings, vents, sprinkler heads, cable trays,
## pipe runs, a hanging board), in the Blender kit
## (assets/models/high_street/hs_overheads.glb, built by
## tools/blender/build_hs_overheads.py). Visual only: no collider, no light.
## Each piece hangs from the ceiling's underside (Level.WALL_H, 3.5 m above its
## floor) and its lowest point stays at 3.0 m or higher, so no head at 1.8 m
## meets it (the head-height rule). Placed per room on a grid of the room's
## mood (the Grand Bank's fitting spacing), clear of every door, stair, reach,
## light-well and the base's own light panels. Pure planning (plan) and the
## scene build (build); both in unmirrored plan coordinates, placed with _m.
## A kind the painted props have (HSArtProps' ovh_<kind>, #779 to #784) is drawn
## from there, in the same place and box; this kit's piece is its stand-in.

## The lowest a piece may hang above its floor (m): a head is 1.8 m and walks under it.
const FLOOR_CLEAR := 3.0
## Pieces keep this far off every wall (m).
const MARGIN := 0.6
## Pieces keep this gap between them (m).
const GAP := 0.3
## The base's light panels (Level.LIGHT_SIZE): the overheads keep this gap from them.
const PANEL_GAP := 0.15
## A kind's name among the painted props (HSArtProps): ART + kind.
const ART := "ovh_"
## The street's ground is a 0.5 m slab (Level.ground), 0.3 m thicker than a storey's floor: under it (storey
## -1) the ceiling's underside is that much lower. Hung from WALL_H there, every piece was buried in the slab.
const UNDER_GROUND := 0.3
## The kit: one mesh per kind and palette key, named ovh__<kind>__<key>.
const KIT := "res://assets/models/high_street/hs_overheads.glb"

## Each kind's footprint (x along, height hung from the ceiling, z deep), unturned.
## The hang is the lowest point below the ceiling (m); the kit's meshes fit inside.
const KINDS := {
	"pendant": {"size": Vector3(0.44, 0.41, 0.44)},
	"lantern": {"size": Vector3(0.30, 0.45, 0.30)},
	"vent": {"size": Vector3(0.60, 0.08, 0.60)},
	"bulkhead": {"size": Vector3(0.84, 0.18, 0.46)},
	"sprinkler": {"size": Vector3(0.10, 0.12, 0.10)},
	"cable_tray": {"size": Vector3(1.80, 0.21, 0.32)},
	"pipe_run": {"size": Vector3(2.60, 0.19, 0.13)},
	"hanging_board": {"size": Vector3(0.90, 0.47, 0.06)},
}
## Kinds that run along a room's longer side (a tray, a pipe run).
const ALONG := ["cable_tray", "pipe_run"]

## Per room mood (HSDressing.ROOMS): [kind, grid pitch (m)], placed in this order.
## The Grand Bank's fitting for each mood leads (GBPolish's MOODS), then the sprinkler heads.
const MOOD_KINDS := {
	"public": [["pendant", 4.0], ["hanging_board", 9.0], ["sprinkler", 4.0]],
	"exec": [["lantern", 4.5], ["sprinkler", 4.0]],
	"office": [["vent", 3.2], ["sprinkler", 4.0]],
	"service": [["cable_tray", 3.6], ["vent", 4.0], ["sprinkler", 4.0]],
	"archive": [["bulkhead", 4.0], ["sprinkler", 4.0]],
	"plant": [["pipe_run", 4.0], ["sprinkler", 4.0]],
	"works": [["bulkhead", 4.0], ["sprinkler", 4.0]],
}

## The palette (the Blender colours of build_hs_overheads.py): key -> [colour, roughness, metallic].
const PALETTE := {
	"steel": [Color(0.55, 0.57, 0.58), 0.4, 0.7], "brass": [Color(0.62, 0.45, 0.16), 0.35, 0.8],
	"shade": [Color(0.94, 0.90, 0.78), 0.6, 0.0], "lamp": [Color(1.0, 0.97, 0.88), 0.5, 0.0],
	"vent": [Color(0.70, 0.71, 0.68), 0.6, 0.3], "red": [Color(0.80, 0.12, 0.10), 0.5, 0.0],
	"green": [Color(0.12, 0.42, 0.22), 0.6, 0.0], "pipe": [Color(0.45, 0.42, 0.38), 0.5, 0.5],
	"tray": [Color(0.24, 0.25, 0.27), 0.6, 0.4],
}

## The kit's local meshes by "kind|mirrored" -> {palette key: [verts, normals]}, read once.
static var _local_cache: Dictionary = {}
## The kit's triangles by kind -> {palette key: PackedVector3Array}, read once.
static var _kit: Dictionary = {}
static var _kit_read := false


## Whether the Blender kit is in the build (else no overheads: the rooms stay as they were).
static func uses_kit() -> bool:
	return ResourceLoader.exists(KIT)


## The footprint of `kind` at `at` (plan x, z) turned by `yaw` degrees (quarter turns swap x and z).
static func footprint(kind: String, at: Vector2, yaw: float) -> Rect2:
	var s: Vector3 = KINDS[kind].size
	var quarter := absi(roundi(yaw / 90.0)) % 2 == 1
	var w := s.z if quarter else s.x
	var d := s.x if quarter else s.z
	return Rect2(at - Vector2(w, d) / 2.0, Vector2(w, d))


## Plans every overhead. `rooms`: [{code, k, rects, mood}]; `keep`: storey -> Array[Rect2]
## nothing may hang over (doors, stairs, reaches, the atrium's curb); `holes`: storey ->
## Array[Rect2] open in the slab above (no ceiling there); `panels`: storey -> Array[Rect2]
## the base's light panels. Returns the placements in order: {k, room, kind, at (plan x, z),
## yaw (deg), fp (plan rect), y (the ceiling's underside), drop (the kind's hang)}.
## Pure: no nodes, no randomness.
static func plan(rooms: Array, keep: Dictionary, holes: Dictionary, panels: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var taken := {}  # storey -> Array[Rect2] of placed footprints
	for room: Dictionary in rooms:
		var k := int(room.k)
		if not taken.has(k):
			taken[k] = []
		var y := ceiling(k)
		for spec: Array in MOOD_KINDS.get(room.mood, []):
			var kind: String = spec[0]
			var pitch: float = spec[1]
			for r: Rect2 in room.rects:
				var inner := r.grow(-MARGIN)
				var yaw := 90.0 if (ALONG.has(kind) and r.size.y > r.size.x) else 0.0
				for at: Vector2 in _grid(inner, pitch):
					var fp := footprint(kind, at, yaw)
					if not inner.encloses(fp) or _blocked(fp, k, keep, holes, panels, taken):
						continue
					taken[k].append(fp)
					out.append({"k": k, "room": room.code, "kind": kind, "at": at, "yaw": yaw, "fp": fp, "y": y,
						"drop": KINDS[kind].size.y})
	return out


## The ceiling's underside over storey `k` (m): WALL_H over its floor, UNDER_GROUND less under the street. Pure.
static func ceiling(k: int) -> float:
	return Storey.y(k) + Level.WALL_H - (UNDER_GROUND if k == -1 else 0.0)


## The grid of pitch-spaced points over `area`, half a pitch in from its edges.
static func _grid(area: Rect2, pitch: float) -> Array[Vector2]:
	var out: Array[Vector2] = []
	var x := area.position.x + pitch / 2.0
	while x < area.end.x:
		var z := area.position.y + pitch / 2.0
		while z < area.end.y:
			out.append(Vector2(x, z))
			z += pitch
		x += pitch
	return out


## Whether `fp` (on storey k) touches a keep-clear, an open slab, a base panel or another overhead.
static func _blocked(fp: Rect2, k: int, keep: Dictionary, holes: Dictionary, panels: Dictionary, taken: Dictionary) -> bool:
	for r: Rect2 in keep.get(k, []):
		if fp.intersects(r):
			return true
	for r: Rect2 in holes.get(k, []):
		if fp.intersects(r):
			return true
	for r: Rect2 in panels.get(k, []):
		if fp.intersects(r.grow(PANEL_GAP)):
			return true
	for r: Rect2 in taken.get(k, []):
		if fp.intersects(r.grow(GAP)):
			return true
	return false


## Plans the overheads for the level and adds their meshes (HighStreetLevel._add_ceiling,
## after the base's light fittings and HSLighting). Returns the stats: "placed" (the rows),
## "rooms" (code -> count) and "kinds" (kind -> count). Empty when the kit is missing.
static func build(lvl: HighStreetLevel) -> Dictionary:
	var stats := {"placed": [] as Array[Dictionary], "rooms": {}, "kinds": {}}
	if not uses_kit():
		return stats
	var rooms: Array = []
	var holes := {}
	for code: String in HSDressing.ROOMS:
		var room: Dictionary = HSRooms.room(code)
		if room.is_empty():
			continue
		rooms.append({"code": code, "k": room.k, "rects": room.rects, "mood": HSDressing.ROOMS[code][1]})
		holes[int(room.k)] = lvl.holes_at(Storey.y(int(room.k)) + Storey.HEIGHT)
	var panels := {}
	var half := Vector2(Level.LIGHT_SIZE.x, Level.LIGHT_SIZE.z) / 2.0
	for v: Vector3 in lvl.light_fittings():
		var u := Vector3(-v.x if lvl.mirrored else v.x, v.y, v.z)
		var k := Storey.of(u.y - Level.WALL_H + 0.1)  # the panel hangs a hair under its storey's ceiling
		if not panels.has(k):
			panels[k] = []
		panels[k].append(Rect2(Vector2(u.x, u.z) - half, half * 2.0))
	var keep := HSDressing._keep(lvl)
	var placed := plan(rooms, keep, holes, panels)
	var parts := {}
	var per_room: Dictionary = stats.rooms
	var per_kind: Dictionary = stats.kinds
	for row: Dictionary in placed:
		_place(lvl, parts, row)
		per_room[row.room] = int(per_room.get(row.room, 0)) + 1
		per_kind[row.kind] = int(per_kind.get(row.kind, 0)) + 1
	for area: String in parts:
		var k := int(area.get_slice(":", 0))
		for mi in Arch.emit(lvl, "Overheads", parts[area], false):  # i18n-ignore (node names)
			mi.set_meta("storey", k)
	HSArtProps.emit(lvl, "OverheadsArt")  # i18n-ignore (node names)
	stats.placed = placed
	return stats


## Adds one placement's pieces to the parts of its room.
static func _place(lvl: HighStreetLevel, parts: Dictionary, row: Dictionary) -> void:
	var area := "%d:%s" % [row.k, row.room]
	if not parts.has(area):
		parts[area] = {}
	var yaw := deg_to_rad(row.yaw)
	var origin := Vector3(row.at.x, row.y, row.at.y)
	var xf := Transform3D(Basis(Vector3.UP, -yaw if lvl.mirrored else yaw), lvl._m(origin))
	if HSArtProps.has(ART + row.kind):  # the painted piece: same place, same box
		HSArtProps.place(area, ART + row.kind, xf, lvl.mirrored)
		return
	var turn := Transform3D(xf.basis, Vector3.ZERO)
	var local := _local(row.kind, lvl.mirrored)
	var noted := PackedVector3Array()  # for the clip audit (tools/hs_clip_audit.gd)
	for key: String in local:
		var b := Arch.part(lvl, parts[area], _material(key))
		b.verts.append_array(xf * (local[key][0] as PackedVector3Array))
		b.norms.append_array(turn * (local[key][1] as PackedVector3Array))
		if HSArtProps.audit != null:
			noted.append_array(xf * (local[key][0] as PackedVector3Array))
	if HSArtProps.audit != null:
		(HSArtProps.audit as Array).append({"kind": row.kind, "area": area, "tris": noted})


## The material of palette key `key`.
static func _material(key: String) -> Material:
	var p: Array = PALETTE[key]
	return Arch.mat(p[0], p[1], p[2])


## The kit's local meshes for `kind` by palette key ({key: [verts, normals]}), mirrored with the layout.
static func _local(kind: String, mirrored: bool) -> Dictionary:
	var key := "%s|%s" % [kind, mirrored]
	if _local_cache.has(key):
		return _local_cache[key]
	_read_kit()
	var out := {}
	if _kit.has(kind):
		for mat: String in _kit[kind]:
			var b := Arch.Buf.new(mirrored)
			var tri: PackedVector3Array = _kit[kind][mat]
			for i in range(0, tri.size(), 3):
				var a := tri[i]
				var c := tri[i + 1]
				var d := tri[i + 2]
				b.tri(a, c, d, (c - a).cross(d - a))
			out[mat] = [b.verts, b.norms]
	_local_cache[key] = out
	return out


## Reads the kit's triangles once (ovh__<kind>__<key> meshes, as imported).
static func _read_kit() -> void:
	if _kit_read:
		return
	_kit_read = true
	if not uses_kit():
		return
	var root: Node = (load(KIT) as PackedScene).instantiate()
	for mi: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		var bits := mi.name.split("__")
		if bits.size() != 3 or bits[0] != "ovh" or mi.mesh == null:
			continue
		var tris := PackedVector3Array()
		for s in mi.mesh.get_surface_count():
			var arrays: Array = mi.mesh.surface_get_arrays(s)
			var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var index = arrays[Mesh.ARRAY_INDEX]
			if index == null:
				tris.append_array(verts)
			else:
				for i in index.size():
					tris.append(verts[index[i]])
		if not _kit.has(bits[1]):
			_kit[bits[1]] = {}
		_kit[bits[1]][bits[2]] = tris
	root.free()
