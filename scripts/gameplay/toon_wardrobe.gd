class_name ToonWardrobe
extends RefCounted
## Tailored clothing for the toon kit (Codex, 2026-12): garment() builds a
## top (jacket, crew neck or zip hoodie, by role) and trousers on the same
## elliptical cross sections as the skinned torso, and baseball_cap() the cap
## that replaces the kit's parcel cap. Meshes are vertex-coloured and cached, so
## a crowd shares meshes and one material. Used by ToonKit.apply().
static var _garments := {}
static var _cap: ArrayMesh
const TROUSER_COLORS := {"charcoal": Color("#333849"), "denim": Color("#345472"), "khaki": Color("#847257")}
static var _cloth: StandardMaterial3D

static func garment(shape: String, role: String, top: String, trousers: String) -> ArrayMesh:
	var key := "%s/%s/%s/%s" % [shape, role, top, trousers]
	if _garments.has(key):
		return _garments[key]
	var cut: Dictionary = ToonKitSpec.DATA.options.torso[shape]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	if _cloth == null:
		_cloth = StandardMaterial3D.new()
		_cloth.vertex_color_use_as_albedo = true
		_cloth.vertex_color_is_srgb = true
		_cloth.roughness = 0.87
	st.set_material(_cloth)
	var suit := role in ["guard", "police", "staff"]
	var ink := Color("#394052")
	var pants: Color = TROUSER_COLORS[trousers]
	for i in 32:
		var a := -PI + TAU*i/32.0
		var b := -PI + TAU*(i+1)/32.0
		for band in 6:
			var low := -0.995 + band * 0.128
			_strip(st, cut, a, b, low, low, low+0.128, low+0.128, pants, 0.009)
		# Back collar rises towards the nape and opens to a V in front.
		var left := clampf(absf(a)/0.78, 0, 1)
		var right := clampf(absf(b)/0.78, 0, 1)
		var linen := Color("#ece0c4") if suit else Color("#bbbab1")
		if top == "crew_neck":
			_strip(st, cut, a, b, 0.65, 0.65, 0.76, 0.76, linen, 0.013)
			continue
		_strip(st, cut, a, b, lerpf(0.09,0.75,left), lerpf(0.09,0.75,right), lerpf(0.41,0.91,left), lerpf(0.41,0.91,right), linen, 0.009)
	if top == "zip_hoodie":
		_strip(st, cut, -0.025, 0.025, -0.17, -0.17, 0.60, 0.60, Color("#9da6ae"), 0.022)
	elif suit and top == "jacket":
		var tie := Color("#97503f") if role == "staff" else Color("#29334a")
		_strip(st, cut,-0.093,0.093,0.39,0.39,0.57,0.57,tie,0.016)
		_strip(st, cut,-0.07,0.07,-0.14,-0.14,0.39,0.39,tie,0.016)
		for side in [-1.0,1.0]:
			var x: float = side*0.71
			_strip(st, cut,x-0.22,x+0.22,0.14,0.14,0.20,0.20,ink,0.009)
			_strip(st, cut,x-0.08,x+0.08,0.75,0.75,0.84,0.84,Color("#bfaa71"),0.016)
	elif role == "civilian" and top == "jacket":
		_strip(st, cut,0.34,0.69,0.02,0.06,0.29,0.29,Color("#575461"),0.012)
	elif top == "jacket":
		for i in 12:
			var a := -1.1 + i*0.17
			_strip(st, cut,a,a+0.17,0.58-i*0.06,0.52-i*0.06,0.75-i*0.06,0.69-i*0.06,ink,0.014)
	var mesh := st.commit()
	_garments[key] = mesh
	return mesh

static func _strip(st: SurfaceTool, cut: Dictionary, a: float, b: float, lo_a: float, lo_b: float, hi_a: float, hi_b: float, color: Color, lift: float) -> void:
	var columns := maxi(1, ceili(absf(b - a) / 0.11))
	var rows := maxi(1, ceili(maxf(hi_a - lo_a, hi_b - lo_b) / 0.085))
	for column in columns:
		var f0 := float(column) / columns
		var f1 := float(column + 1) / columns
		for row in rows:
			var g0 := float(row) / rows
			var g1 := float(row + 1) / rows
			_patch(st, cut, lerpf(a, b, f0), lerpf(a, b, f1),
				lerpf(lerpf(lo_a, hi_a, g0), lerpf(lo_b, hi_b, g0), f0),
				lerpf(lerpf(lo_a, hi_a, g0), lerpf(lo_b, hi_b, g0), f1),
				lerpf(lerpf(lo_a, hi_a, g1), lerpf(lo_b, hi_b, g1), f0),
				lerpf(lerpf(lo_a, hi_a, g1), lerpf(lo_b, hi_b, g1), f1), color, lift)


static func _patch(st: SurfaceTool, cut: Dictionary, a: float, b: float, lo_a: float, lo_b: float, hi_a: float, hi_b: float, color: Color, lift: float) -> void:
	var corners := [Vector2(a,lo_a),Vector2(b,lo_b),Vector2(b,hi_b),Vector2(a,hi_a)]
	for idx in [0,1,2,0,2,3]:
		var uv: Vector2 = corners[idx]
		var r := ToonKit._torso_r(cut,uv.y)
		var slope: float = (ToonKit._torso_r(cut,uv.y+0.001)-ToonKit._torso_r(cut,uv.y-0.001))/(0.001*(cut.y1-cut.y0))
		var normal := Vector3(sin(uv.x),-slope,-cos(uv.x)/0.92).normalized()
		st.set_normal(normal)
		st.set_color(color)
		st.add_vertex(Vector3(r*sin(uv.x),uv.y*(cut.y1-cut.y0)*0.5,-r*0.92*cos(uv.x))+normal*lift)



## A rounded, fitted crown and a broad curved bill with a rolled edge.
static func baseball_cap() -> ArrayMesh:
	if _cap != null:
		return _cap
	var buf := SurfaceTool.new()
	buf.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 40:
		var a := TAU * i / 40.0
		var b := TAU * (i + 1) / 40.0
		for j in 12:
			var y0 := lerpf(0.09, 0.346, j / 12.0)
			var y1 := lerpf(0.09, 0.346, (j + 1) / 12.0)
			var p := _crown(a, y0)
			var q := _crown(b, y0)
			var r := _crown(b, y1)
			var s := _crown(a, y1)
			var n := Vector3(sin(a), maxf(0.0, (y0 + y1) * 0.5 - 0.12) * 5.0, -cos(a))
			var m := Vector3(sin(b), n.y, -cos(b))
			_cap_triangle(buf, p, q, r, n, m, m)
			_cap_triangle(buf, p, r, s, n, m, n)
	for i in 24:
		var a := -1.0 + i / 12.0
		var b := a + 1.0 / 12.0
		var p := _bill(a, false)
		var q := _bill(b, false)
		var r := _bill(b, true)
		var s := _bill(a, true)
		var thick := Vector3.UP * 0.012
		_cap_quad(buf, p, q, r, s, Vector3.UP)
		_cap_quad(buf, p-thick, q-thick, r-thick, s-thick, Vector3.DOWN)
		_cap_quad(buf, s, r, r-thick, s-thick, Vector3.FORWARD)
		_cap_quad(buf, p, q, q-thick, p-thick, Vector3.BACK)
	_cap = buf.commit()
	return _cap


static func _crown(angle: float, y: float) -> Vector3:
	var curve := (y - 0.03) / 0.316
	var radius := 0.334 * sqrt(maxf(0.0, 1.0 - curve * curve))
	return Vector3(radius * sin(angle), y, -radius * cos(angle))


static func _bill(side: float, outside: bool) -> Vector3:
	var x := side * 0.245
	var join := -sqrt(0.315 * 0.315 - x * x)
	var length := 0.18 * (1.0 - pow(absf(side), 2.5))
	return Vector3(x, 0.131 - 0.021 * side * side, join - length if outside else join + 0.028)


static func _cap_quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, normal: Vector3) -> void:
	_cap_triangle(st, a, b, c, normal, normal, normal)
	_cap_triangle(st, a, c, d, normal, normal, normal)


static func _cap_triangle(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, na: Vector3, nb: Vector3, nc: Vector3) -> void:
	var vertices := [a, b, c]
	var normals := [na, nb, nc]
	var order := [0, 2, 1] if (b - a).cross(c - a).dot(na + nb + nc) > 0 else [0, 1, 2]
	for index in order:
		st.set_normal(normals[index].normalized())
		st.add_vertex(vertices[index])