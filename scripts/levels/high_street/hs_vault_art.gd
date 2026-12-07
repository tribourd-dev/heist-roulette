class_name HSVaultArt
## The look of High Street's scripted props that were plain boxes (#749 staff
## door, #750 side door, #773 the two key hooks, #721 the combination's digit
## spots, #746 the safe book, #720 the security console, #767 the time-lock gate,
## #768 the day gate and the lobby door, #769 the bullion cage, #771 the
## safe-deposit boxes): each obstacle's "Mesh" box is swapped for its kind from
## the painted props' kit (HSArtProps.dress, hs_public_props_5.glb), standing on
## the box's bottom, so whatever hides the box when it opens hides this. A look
## only: no obstacle's script, id, place or collider is touched, and without the
## kit's file every box stays as it was. Built by HighStreetLevel after HSLayers
## and HSLoot have placed them.

## Obstacle id -> its kind: a door or a gate (built along x, the same on both faces).
const DOORS := {"staff_door": "staff_door", "side_door": "side_door", "day_gate": "day_gate", "lobby_door": "lobby_door",
	"timelock_gate": "timelock_gate", "bullion_cage": "bullion_cage", "hs_dock_door": "staff_door", "hs_alley_gate": "day_gate",
	"hs_office_door": "staff_door", "hs_lounge_door": "staff_door", "hs_security_door": "staff_door", "hs_deposit_door": "staff_door"}  # HSDoors (#847)
## A door kind's width as built (m): a doorway of another width has it stretched to fit (the layout may move).
const WIDTHS := {"staff_door": 2.0, "side_door": 2.0, "day_gate": 2.62, "lobby_door": 2.0, "timelock_gate": 2.0, "bullion_cage": 1.8}
## Obstacle id -> its kind: a piece whose front (+z) looks south into its room, its back to the north wall.
const FRONTS := {"security_console": "security_console", "safe_book": "safe_book", "digit_1_spot": "digit_spot", "digit_2_spot": "digit_spot",
	"digit_3_spot": "digit_spot"}
## The key hooks, on a west wall (their front looks east; west on a mirrored layout).
const HOOKS := ["badge_hook", "cage_key_hook"]
const HOOK := "key_hook"
const BOX := "deposit_box"
## The bullion cage's fixed sides (HSLoot's "CageBars" slabs) and the kind tiled along them, a module to about a metre.
const BARS_NODE := "CageBars"
const BARS := "cage_bars"
const BARS_MODULE := 1.0
## The cage's room, and how far its walls' faces stand in from the room's edge: the bars stop at a wall's face.
const BARS_ROOM := "VLT"
const WALL_HALF := 0.15
## Half the bars' depth: a side running along z stops short of the corner by it, where the side along x passes.
const BARS_HALF := 0.035


## Dresses every scripted prop of `lvl` that has a kind. Returns {id: MeshInstance3D} of those dressed, the
## cage's sides under "cage_bars_<n>".
static func build(lvl: HighStreetLevel) -> Dictionary:
	var out := {}
	if not HSArtProps.available():
		return out
	for id: String in DOORS:
		var d := lvl.obstacles.get(id) as Node3D
		if d != null:
			_keep(out, id, HSArtProps.dress(d, DOORS[id], _along(d, WIDTHS[DOORS[id]])))
	for id: String in FRONTS:
		var f := lvl.obstacles.get(id) as Node3D
		if f != null:
			_keep(out, id, HSArtProps.dress(f, FRONTS[id], Basis.IDENTITY, lvl.mirrored))
	for id: String in HOOKS:
		var h := lvl.obstacles.get(id) as Node3D
		if h == null:
			continue
		var side := -1.0 if lvl.mirrored else 1.0
		_keep(out, id, HSArtProps.dress(h, HOOK, Basis(Vector3.UP, side * PI / 2.0), lvl.mirrored))  # the box's back is the wall's face
	for id: String in lvl.obstacles:
		if id.begins_with("hs_box_"):
			_keep(out, id, HSArtProps.dress(lvl.obstacles[id], BOX, Basis(Vector3.UP, PI), lvl.mirrored))  # the room is to their north
	if HSArtProps.has(BARS) and lvl._nav != null:
		var n := 0
		for c in lvl._nav.get_children():
			if str(c.name).begins_with(BARS_NODE):
				n += 1
				_keep(out, "%s_%d" % [BARS, n], _tile(c, _bars_room(lvl)))
	return out


static func _keep(out: Dictionary, id: String, mi: MeshInstance3D) -> void:
	if mi != null:
		out[id] = mi


## The turn that lays a kind built `width` wide along x along `body`'s box: none, or a quarter turn for a box
## along z (its -x to the box's -z, as the tellers' gate's), stretched to the box's own width.
static func _along(body: Node3D, width: float) -> Basis:
	var mi := ObstacleDress.box_mesh_of(body)
	if mi == null:
		return Basis.IDENTITY
	var size: Vector3 = (mi.mesh as BoxMesh).size
	var turn := Basis.IDENTITY if size.x >= size.z else Basis(Vector3.UP, -PI / 2.0)
	return turn * Basis.from_scale(Vector3(maxf(size.x, size.z) / width, 1.0, 1.0))


## The cage's room inside its walls' faces, in the level's own (mirrored) space.
static func _bars_room(lvl: HighStreetLevel) -> Rect2:
	var r: Rect2 = (HSRooms.room(BARS_ROOM).rects[0] as Rect2).grow(-WALL_HALF)
	return Rect2(-r.end.x, r.position.y, r.size.x, r.size.y) if lvl.mirrored else r


## Swaps a slab's box for the bars' module, tiled along it (stretched a little to end on the slab's ends),
## stopping at the faces of `room`'s walls and short of the corner where another side passes.
static func _tile(body: Node3D, room: Rect2) -> MeshInstance3D:
	var mi := ObstacleDress.box_mesh_of(body)
	if mi == null:
		return null
	var size: Vector3 = (mi.mesh as BoxMesh).size
	var along_x := size.x >= size.z
	var centre := body.position.x if along_x else body.position.z
	var lo := maxf(centre - (size.x if along_x else size.z) / 2.0, room.position.x if along_x else room.position.y) - centre
	var hi := minf(centre + (size.x if along_x else size.z) / 2.0, room.end.x if along_x else room.end.y) - centre
	if not along_x:
		lo += BARS_HALF
		hi -= BARS_HALF
	var length := hi - lo
	if length <= 0.1:
		return null
	var count := maxi(roundi(length / BARS_MODULE), 1)
	var step := length / count
	var turn := Basis.IDENTITY if along_x else Basis(Vector3.UP, -PI / 2.0)
	var stretch := turn * Basis.from_scale(Vector3(step / BARS_MODULE, 1.0, 1.0))
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var uv := PackedVector2Array()
	for i in count:
		var off := lo + step * (i + 0.5)
		var at := Vector3(off, -size.y / 2.0, 0.0) if along_x else Vector3(0.0, -size.y / 2.0, off)
		var piece := HSArtProps.mesh_of(BARS, Transform3D(stretch, at))
		for s in piece.get_surface_count():
			var arrays := piece.surface_get_arrays(s)
			v.append_array(arrays[Mesh.ARRAY_VERTEX])
			for q: Vector3 in arrays[Mesh.ARRAY_NORMAL]:
				n.append(q.normalized())  # the stretch leaves them a little long
			uv.append_array(arrays[Mesh.ARRAY_TEX_UV])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = v
	arrays[Mesh.ARRAY_NORMAL] = n
	arrays[Mesh.ARRAY_TEX_UV] = uv
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.surface_set_material(0, HSArtProps.material(HSArtProps.PAINT))
	mi.mesh = mesh
	mi.set_meta("no_batch", true)
	return mi
