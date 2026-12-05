extends SceneTree
## Dev tool (#619): writes the Grand Bank polish kit's pieces (GBPolishKit.pieces)
## to tools/blender/hs_kit_pieces.json, so the Blender builder
## (tools/blender/build_hs_dressing_kit.py) models the same footprints and
## palette keys the code boxes use. Run once after a kit change:
##   "$(godot_bin)" --headless --path . -s tools/blender/dump_kit_pieces.gd


## Upholstery accent for the Grand Bank furniture kinds the kit adds (the Branch Office's green).
const ACCENT := "green"


func _init() -> void:
	var kinds := {}
	var keys := {}
	# The polish kit's own kinds, then the stage 5 furniture kinds the Grand Bank's
	# island lists also use (GBPolish.place falls back to GBFurniture the same way).
	for kind: String in GBPolishKit.KINDS:
		kinds[kind] = _entry(GBPolishKit.pieces(kind, 0), GBPolishKit.KINDS[kind].size, keys)
	for kind: String in GBFurniture.KINDS:
		if not kinds.has(kind):
			kinds[kind] = _entry(GBFurniture.pieces(kind, ACCENT), GBFurniture.KINDS[kind].size, keys)
	var palette := {}
	for key: String in keys:
		var m := GBPolishKit.material(key)
		palette[key] = {"rgb": [m.albedo_color.r, m.albedo_color.g, m.albedo_color.b], "roughness": m.roughness, "metallic": m.metallic}
	var f := FileAccess.open("res://tools/blender/hs_kit_pieces.json", FileAccess.WRITE)
	f.store_string(JSON.stringify({"kinds": kinds, "palette": palette}, "\t"))
	f.close()
	print("[dump] %d kinds, %d materials -> tools/blender/hs_kit_pieces.json" % [kinds.size(), palette.size()])
	quit(0)


func _entry(pieces_in: Array, size: Vector3, keys: Dictionary) -> Dictionary:
	var pieces: Array = []
	for pc: Array in pieces_in:
		var mat: String = GBFurniture.ALIAS.get(pc[2], pc[2])
		keys[mat] = true
		var b: Basis = pc[4]
		pieces.append({
			"c": _v(pc[0]), "s": _v(pc[1]), "m": mat, "small": bool(pc[3]),
			"cyl": pc.size() > 5 and pc[5] == "cyl",
			"x": _v(b.x), "y": _v(b.y), "z": _v(b.z),
		})
	return {"size": _v(size), "pieces": pieces}


func _v(v: Vector3) -> Array:
	return [v.x, v.y, v.z]
