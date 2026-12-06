class_name HSFloorInlay
extends RefCounted
## The hall floor's inlay on High Street (#815): a 4.4 m brass, jade and cream
## compass roundel set in the terrazzo between the front door and the grand
## stair's foot. The disc and its painted picture are Blender's
## (tools/blender/build_hs_floors.py -> hs_floor_medallion.glb / .png); this
## places it and gives it its material. Visual only: no collider (it stands
## 6 mm proud of the floor), nothing on the navmesh, no shadow. Without the
## model (a checkout without LFS) the floor is simply plain.

const MODEL := "res://assets/models/high_street/hs_floor_medallion.glb"
const TEXTURE := "res://assets/textures/high_street/hs_floor_medallion.png"
## Its centre on the hall floor (unmirrored; the front door is at x -5, z 0, the stair's foot at z -7).
const CENTRE := Vector3(-5.0, 0.0, -3.9)
## The floors' top face over a storey's level (Level._floor: a 2 cm tile).
const FLOOR_TOP := 0.02
## How much of the picture's painted value the material keeps (as HSSurfaces.FLOORS).
const VALUE := 0.8
const ROUGHNESS := 0.5


## True when the model and its picture are in the build.
static func available() -> bool:
	return ResourceLoader.exists(MODEL) and ResourceLoader.exists(TEXTURE)


## Where the roundel lies in the level (mirrored with the layout). Pure.
static func centre(mirrored: bool) -> Vector3:
	return Vector3(-CENTRE.x if mirrored else CENTRE.x, Storey.y(0) + FLOOR_TOP, CENTRE.z)


## Lays the roundel in the hall. Returns it, or null without the model.
static func build(lvl: Level) -> Node3D:
	if not available():
		return null
	var packed := load(MODEL) as PackedScene
	if packed == null:
		return null
	var inlay := packed.instantiate() as Node3D
	inlay.name = "HallFloorInlay"
	lvl.add_child(inlay, true)
	inlay.position = centre(lvl.mirrored)
	var mat := material()
	for mi: MeshInstance3D in inlay.find_children("*", "MeshInstance3D", true, false):
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.set_meta("no_batch", true)  # its own picture: not one of the level's flat batches
	return inlay


static func material() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = load(TEXTURE)
	m.albedo_color = Color(VALUE, VALUE, VALUE)
	m.roughness = ROUGHNESS
	return m
