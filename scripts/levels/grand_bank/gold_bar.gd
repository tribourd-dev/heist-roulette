extends "res://scripts/gameplay/loot_bag.gd"
## A gold bar from the Grand Bank's bullion cage (stage 2, #352): $5,000 and
## the heaviest thing in the vault. By hand you crawl (CARRY_SPEED, like a
## drum of Blue Ember); six ride on the bullion cart (BullionCart). Can't be
## thrown, but it can be handed over: pass it hand to hand. A placeholder bar
## until its model (ASSET_MANIFEST: prop_gold_bar).

const CARRY_SPEED := 1.7

var unthrowable := true


func _init() -> void:
	kind = "gold"
	value = 5000


## heist.carry_speed() asks: a crawl, whatever your normal carry speed.
func carry_speed(_normal: float) -> float:
	return CARRY_SPEED


func pickup_prompt() -> String:
	return tr("Heave up a gold bar ($%s)") % heist.money(value)


func _build_visual() -> void:
	var mi := MeshInstance3D.new()
	mi.name = "Bar"
	var bm := BoxMesh.new()
	bm.size = Vector3(0.5, 0.18, 0.22)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(1.0, 0.78, 0.2)
	mat.metallic = 0.8
	mat.roughness = 0.3
	bm.material = mat
	mi.mesh = bm
	mi.position.y = 0.09 - REST_HEIGHT
	add_child(mi)
	var tag := Label3D.new()
	tag.text = "$"
	tag.font_size = 96
	tag.outline_size = 16
	tag.modulate = Color(1, 0.85, 0.2)
	tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	tag.position.y = 0.35
	_tag_top = 0.35
	add_child(tag)
