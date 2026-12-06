class_name HSCafeCrate
extends FurnitureItem
## Something in the café's back that is in the way (#823): the boxes of frozen
## peas stacked on the freezer's floor hatch, the wine rack standing in front
## of the cellar's boarded-up doorway, the cellar's loose barrels. Light
## furniture (FurnitureItem): walk into it and it shoves, hold E to pick it up,
## G to put it down, Q to throw it. Nobody collides with it (players and NPCs
## pass through physical bodies), so it can never block a way for good: the
## hatch (HSFreezerHatch) and the boards (HSCellarBoards) only refuse to open
## while one rests on them, and it can always be picked up again. Play again
## puts it back (the level's prop_items reset).
##
## Stacked: a box on another is parked (frozen) like any item at its level
## spot; settle() wakes the ones above when one under them goes, so nothing
## floats in the air.
##
## Greybox placeholders until the art pass (docs/ASSET_MANIFEST.md, "Café
## kitchen, freezer and the forgotten mine: art needed").

## kind -> {mass (kg), size (m), colour}. Under Shoves.HEAVY (30 kg): a walk
## nudges even the rack; ItemBody clamps a side to 1.6 m.
const CRATES := {
	"freezer_box": {"mass": 8.0, "size": Vector3(0.6, 0.4, 0.5), "color": Color(0.74, 0.8, 0.86)},
	"wine_rack": {"mass": 24.0, "size": Vector3(1.5, 1.6, 0.45), "color": Color(0.36, 0.24, 0.16)},
	"barrel": {"mass": 18.0, "size": Vector3(0.6, 0.9, 0.6), "color": Color(0.42, 0.28, 0.17)},
}
## A body whose bottom is this far over its floor stands on something (m).
const STACKED := 0.08


func _def() -> Dictionary:
	return CRATES.get(furniture, CRATES["freezer_box"])


func display_name() -> String:
	match furniture:
		"wine_rack":
			return tr("wine rack")
		"barrel":
			return tr("barrel")
	return tr("box of frozen peas")


func pickup_prompt() -> String:
	return tr("Shift the %s") % display_name()


func impact_kind() -> String:
	return "bag" if furniture == "freezer_box" else "wood"


func _build_visual() -> void:
	var d := _def()
	var size: Vector3 = d.size
	var mat := StandardMaterial3D.new()
	mat.albedo_color = d.color
	var mi := MeshInstance3D.new()
	mi.name = "Mesh"
	var art := HSCafeBackArt.crate_mesh(furniture, size)  # the art pass: a kit kind named as the furniture
	if art != null:
		mi.mesh = art
		add_child(mi)
		return
	match furniture:
		"barrel":
			var c := CylinderMesh.new()
			c.top_radius = size.x / 2.0 - 0.04
			c.bottom_radius = size.x / 2.0 - 0.04
			c.height = size.y
			c.material = mat
			mi.mesh = c
		_:
			var b := BoxMesh.new()
			b.size = size
			b.material = mat
			mi.mesh = b
	add_child(mi)
	if furniture == "wine_rack":  # dusty bottle ends in its cells, on the face away from the wall
		var glass := StandardMaterial3D.new()
		glass.albedo_color = Color(0.12, 0.2, 0.12)
		for row in 4:
			var bm := BoxMesh.new()
			bm.size = Vector3(size.x - 0.12, 0.16, 0.04)
			bm.material = glass
			var bottles := MeshInstance3D.new()
			bottles.name = "Bottles%d" % row
			bottles.mesh = bm
			bottles.position = Vector3(0, -size.y / 2.0 + 0.25 + row * 0.38, size.z / 2.0 + 0.01)
			add_child(bottles)


## Host: wake every parked box of `items` that stands on something, when any of
## them was picked up or moved since `last` (item -> [carried_by, position]),
## so a box on one taken away falls instead of floating. Returns the new `last`.
static func settle(items: Array, last: Dictionary) -> Dictionary:
	var now := {}
	var moved := false
	for it: Node in items:
		if not is_instance_valid(it):
			continue
		var state := [int(it.carried_by), (it as Node3D).global_position]
		now[it] = state
		var was: Array = last.get(it, state)
		if int(was[0]) != int(state[0]) or (was[1] as Vector3).distance_to(state[1]) > 0.03:
			moved = true
	if not moved or last.is_empty():
		return now
	for it: Node in items:
		if not is_instance_valid(it) or int(it.carried_by) != 0:
			continue
		var b: ItemBody = it.get("body")
		if b == null or not is_instance_valid(b) or not b.freeze:
			continue
		if stacked((it as Node3D).global_position.y, (it.body_size() as Vector3).y):
			b.wake()
	return now


## Does a box centred at height `y` (world, size `h` tall) stand over its
## storey's floor, on something? Pure.
static func stacked(y: float, h: float) -> bool:
	var bottom := y - h / 2.0
	var floor_y := Storey.y(Storey.of(bottom + 0.05))
	return bottom - floor_y > STACKED


## How many of `points` (plan space: x unmirrored, y up, z) are over `rect`
## (grown by `margin`) and between `y0` and `y1`. Pure.
static func resting_in(points: Array, rect: Rect2, y0: float, y1: float, margin := 0.0) -> int:
	var r := rect.grow(margin)
	var n := 0
	for p: Vector3 in points:
		if r.has_point(Vector2(p.x, p.z)) and p.y >= y0 and p.y <= y1:
			n += 1
	return n


## The loose (not carried) things of `heist` as plan points on `lvl`. Host.
static func loose_points(heist: Node, lvl: Level) -> Array:
	var out: Array = []
	if heist == null or lvl == null or not heist.has_method("get_items"):
		return out
	for it in heist.get_items():
		if not is_instance_valid(it) or int(it.get("carried_by")) != 0:
			continue
		var p := lvl.to_local((it as Node3D).global_position)
		if lvl.mirrored:
			p.x = -p.x
		out.append(p)
	return out
