class_name FurnitureItem
extends "res://scripts/gameplay/carryable.gd"
## Light furniture (#414, Part 2 of the physics spec): a cafe chair, a cone, a
## parcel. A Carryable with a rigid body like any loose thing: walk into it and
## it slides or tips over (Shoves, even where the level put it), pick it up
## (hold E) and throw it (Q, Bonk). Nobody needs it, so it may end up anywhere
## (no reach rule), and nobody collides with it (players and NPCs pass through
## physical bodies), so it can't block a door or a route.
##
## Placeholder boxes and a cone until the models land (docs/ASSET_MANIFEST.md).
## Built by Level._add_furniture; the level keeps them in `prop_items` (the
## throwables heist.gd adds to its items).

## kind -> {mass (kg), size (m), colour}.
const KINDS := {
	"chair": {"mass": 6.0, "size": Vector3(0.45, 0.85, 0.45), "color": Color(0.45, 0.3, 0.2)},
	"office_chair": {"mass": 6.0, "size": Vector3(0.55, 0.95, 0.55), "color": Color(0.15, 0.15, 0.18)},
	"cone": {"mass": 1.5, "size": Vector3(0.36, 0.6, 0.36), "color": Color(0.95, 0.45, 0.1)},
	"parcel": {"mass": 3.0, "size": Vector3(0.5, 0.35, 0.4), "color": Color(0.62, 0.48, 0.3)},
}

var furniture := "chair"


func _def() -> Dictionary:
	return KINDS.get(furniture, KINDS["chair"])


## What it's called, translated.
func display_name() -> String:
	match furniture:
		"office_chair":
			return tr("office chair")
		"cone":
			return tr("cone")
		"parcel":
			return tr("parcel")
	return tr("chair")


func pickup_prompt() -> String:
	return tr("Pick up the %s") % display_name()


func describe() -> String:
	return display_name()


## A chair clatters, a cone thuds light, a parcel thumps like a bag (#444).
func impact_kind() -> String:
	match furniture:
		"cone":
			return "soft"
		"parcel":
			return "bag"
	return "wood"


func body_mass() -> float:
	return float(_def().mass)


func body_size() -> Vector3:
	return _def().size


func needs_reach() -> bool:
	return false


func shove_at_home() -> bool:
	return true


func _build_visual() -> void:
	var d := _def()
	var size: Vector3 = d.size
	var mat := StandardMaterial3D.new()
	mat.albedo_color = d.color
	if furniture == "cone" or furniture == "parcel":
		var mi := MeshInstance3D.new()  # only these are one mesh (a chair is parts: no "Mesh" left over, #553)
		mi.name = "Mesh"
		_one_mesh(mi, size, mat)
		return
	# A chair: a seat, a back and four legs, inside its box (centred on the item).
	_chair(size, mat)


func _one_mesh(mi: MeshInstance3D, size: Vector3, mat: StandardMaterial3D) -> void:
	if furniture == "cone":
		var cone := CylinderMesh.new()
		cone.top_radius = 0.03
		cone.bottom_radius = size.x / 2.0
		cone.height = size.y
		cone.material = mat
		mi.mesh = cone
		add_child(mi)
		return
	if furniture == "parcel":
		var box := BoxMesh.new()
		box.size = size
		box.material = mat
		mi.mesh = box
		add_child(mi)


func _chair(size: Vector3, mat: StandardMaterial3D) -> void:
	var seat_y := -size.y / 2.0 + size.y * 0.5
	_part(Vector3(0, seat_y, 0), Vector3(size.x, 0.06, size.z), mat)
	_part(Vector3(0, seat_y + size.y * 0.25, size.z / 2.0 - 0.03), Vector3(size.x, size.y * 0.5, 0.05), mat)
	for x in [-1.0, 1.0]:
		for z in [-1.0, 1.0]:
			_part(Vector3(x * (size.x / 2.0 - 0.03), -size.y / 4.0, z * (size.z / 2.0 - 0.03)), Vector3(0.05, size.y / 2.0, 0.05), mat)


func _part(at: Vector3, size: Vector3, mat: Material) -> void:
	var m := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = size
	b.material = mat
	m.mesh = b
	m.position = at
	add_child(m)
