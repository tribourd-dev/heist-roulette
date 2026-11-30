extends "res://scripts/gameplay/carryable.gd"
## A bag of loot: the first kind of carryable. Adds its value, its kind
## ("vault" or "drawer") and whether it has been secured in the van. Carrying
## loot slows you down (player.gd) unless it's light (jewelry); only loot can be
## secured (heist.gd). Loot behind an obstacle (a display case, a safe) starts
## locked and is unlocked by that obstacle.

var value := 2500
## "vault", "drawer" (office cash drawer), "jewelry" or "safe", for objectives.
var kind := "vault"
## Light loot (jewelry) doesn't slow you or block sprint and jump.
var light := false
## Starts behind an obstacle; Play again locks it again.
var starts_locked := false
## The job's item (#227): securing it does the job. Set before it's added.
var job := false

# Synced
var secured := false
var locked := false


func _ready() -> void:
	super._ready()
	if job:
		_add_job_tag()


## Make this bag the job's item (#227): the marked case's jewels, the marked crate.
func mark_job() -> void:
	job = true
	if is_inside_tree() and not has_node("JobTag"):
		_add_job_tag()


func _add_job_tag() -> void:
	if true:  # a gold JOB tag over the job's item (#227)
		var tag := Label3D.new()
		tag.name = "JobTag"
		tag.text = tr("JOB")
		tag.position.y = _tag_top + 0.25  # above the "$" tag
		tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		tag.font_size = 36
		tag.outline_size = 8
		tag.modulate = Color(1, 0.8, 0.2)
		add_child(tag)


func reset() -> void:
	super.reset()
	secured = false
	locked = starts_locked


func is_pickable() -> bool:
	return super.is_pickable() and not secured and not locked


func pickup_prompt() -> String:
	if job and value <= 0:  # the job's item (#227): name it, it's worth nothing on its own
		var j = heist.get_job() if heist.has_method("get_job") else null
		return tr("Grab the job: %s") % tr(str(j.current.get("name", ""))) if j else tr("Grab the job")
	if kind == "drum":  # Blue Ember (#259): the heaviest loot; the hand truck helps
		return tr("Heave up a drum of Blue Ember ($%s)") % heist.money(value)
	return (tr("Grab jewelry ($%s)") if kind == "jewelry" else tr("Grab loot ($%s)")) % heist.money(value)


func describe() -> String:
	return tr("loot ($%s)") % heist.money(value)


func extra_sync() -> Array[String]:
	return [".:secured", ".:locked"]


## Kinds drawn as a cash bag (#262).
const BAG_KINDS: Array[String] = ["vault", "drawer", "safe", "cage", "petty"]
## Kinds with a model of their own (#265): depot crates, the casino count room's cash.
const KIND_MODELS := {"crate": "crate", "count": "cash_box"}

## Height of the "$" tag; the JOB tag goes above it.
var _tag_top := 0.45


## Which model: light loot (jewelry) gets the small purple bag (#262); "" for none.
func model_id() -> String:
	if light:
		return "bag_light"
	if kind in BAG_KINDS:
		return "bag"
	return KIND_MODELS.get(kind, "")


func _build_visual() -> void:
	var top := 0.45
	var model := ItemModels.make(model_id()) if model_id() != "" else null
	if model != null:
		model.name = "Model"
		var height := ItemModels.seat(model, ItemModels.LOOT_SEAT)  # resting on the floor
		add_child(model)
		top = height - ItemModels.LOOT_SEAT + 0.2
	elif kind == "drum":
		# A drum of Blue Ember (#259): a placeholder steel drum until its model (ASSET_MANIFEST).
		var drum := MeshInstance3D.new()
		drum.name = "Drum"
		var cyl := CylinderMesh.new()
		cyl.top_radius = 0.3
		cyl.bottom_radius = 0.3
		cyl.height = 0.85
		var dmat := StandardMaterial3D.new()
		dmat.albedo_color = Color(0.12, 0.35, 0.85)
		dmat.emission_enabled = true
		dmat.emission = Color(0.1, 0.3, 0.9)
		dmat.emission_energy_multiplier = 0.4
		cyl.material = dmat
		drum.mesh = cyl
		drum.position.y = 0.425 - REST_HEIGHT  # standing on the floor
		add_child(drum)
		top = 0.95
	else:
		var mesh := MeshInstance3D.new()
		var bag_mesh := BoxMesh.new()
		bag_mesh.size = Vector3(0.35, 0.25, 0.3) if light else Vector3(0.6, 0.45, 0.4)
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(0.55, 0.2, 0.6) if light else Color(0.2, 0.32, 0.18)
		bag_mesh.material = mat
		mesh.mesh = bag_mesh
		add_child(mesh)

	var tag := Label3D.new()
	tag.text = "$"
	tag.font_size = 96
	tag.outline_size = 16
	tag.modulate = Color(1, 0.85, 0.2)
	tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	tag.position.y = top
	_tag_top = top
	add_child(tag)
