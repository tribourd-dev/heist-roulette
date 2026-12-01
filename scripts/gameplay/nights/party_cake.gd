extends "res://scripts/gameplay/loot_bag.gd"
## The birthday cake (bank night "party"): a tiny, pointless, carryable bonus.
## Loot like any other (it's secured in the van and counts for the take), but
## light, worth next to nothing, and not part of the score line. It's there
## for the story. Placeholder: three cylinders and a candle.


func pickup_prompt() -> String:
	return tr("Steal the cake ($%s)") % heist.money(value)


func describe() -> String:
	return tr("the cake ($%s)") % heist.money(value)


func model_id() -> String:
	return ""


func _build_visual() -> void:
	var tiers := [[0.32, 0.16, Color(0.95, 0.9, 0.85)], [0.24, 0.14, Color(0.95, 0.6, 0.7)], [0.15, 0.12, Color(0.95, 0.9, 0.85)]]
	var y := -REST_HEIGHT
	for t: Array in tiers:
		var cyl := CylinderMesh.new()
		cyl.top_radius = t[0]
		cyl.bottom_radius = t[0]
		cyl.height = t[1]
		var mat := StandardMaterial3D.new()
		mat.albedo_color = t[2]
		cyl.material = mat
		var mi := MeshInstance3D.new()
		mi.mesh = cyl
		mi.position.y = y + float(t[1]) / 2.0
		add_child(mi)
		y += float(t[1])
	var candle := MeshInstance3D.new()
	var wick := CylinderMesh.new()
	wick.top_radius = 0.015
	wick.bottom_radius = 0.015
	wick.height = 0.14
	var flame := StandardMaterial3D.new()
	flame.albedo_color = Color(1.0, 0.8, 0.3)
	flame.emission_enabled = true
	flame.emission = Color(1.0, 0.7, 0.2)
	wick.material = flame
	candle.mesh = wick
	candle.position.y = y + 0.07
	add_child(candle)
	var tag := Label3D.new()
	tag.text = "$%s" % heist.money(value) if heist != null else ""  # i18n-ignore (a number)
	tag.position.y = y + 0.35
	tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	tag.font_size = 32
	tag.outline_size = 8
	tag.modulate = Color(1, 0.85, 0.5)
	add_child(tag)
