class_name GBGrandHall
extends RefCounted
## The great hall and the atrium, the Soane way (the polish pass, 2026-12-02):
## the first room every crew walks into should look like the bank means it.
## - **Pilasters** with bases and Ionic capitals on the hall's and the teller
##   line's walls wherever the wall is free, and a **cornice** under the
##   mezzanine's soffit;
## - the soffit itself is **coffered** (a grid of beams with a brass boss in
##   each coffer), and an **entablature** (architrave, frieze, cornice) runs
##   round the atrium's edge on both sides;
## - the atrium's plain steel railings become **stone balustrades** (plinth,
##   turned balusters, coping, a brass handrail): the colliders don't change,
##   only what you see;
## - **lanterns** hang from the soffit with warm lights, **sconces** between
##   the pilasters, and two **light shafts** fall from the dome's glazing to the
##   hall floor (additive, unshaded: one draw call).
## Visual only: nothing here has a collider, and nothing stands more than 0.2 m
## off a wall below 3 m. Every point is unmirrored and goes through Level._m().

const STONE := Color(0.8, 0.77, 0.7)  # GBSilhouette.C_STONE: the pack's travertine
const PLASTER := Color(0.9, 0.87, 0.8)
## The hall and the teller line: their walls get pilasters and the cornice.
const ROOMS: Array[String] = ["HAL", "TLR"]
const PILASTER_W := 0.62
const PILASTER_PROUD := 0.14
const PILASTER_EVERY := 3.0
## The soffit's underside and the atrium (VD1) at G.
const SOFFIT := Level.WALL_H
const ATRIUM := Rect2(-8, -20, 16, 16)
const COFFER := 1.3
## Lanterns (x, z) under the soffit, each with a warm light.
const LANTERNS: Array[Vector2] = [Vector2(-10, -2), Vector2(10, -2), Vector2(-10, -10), Vector2(10, -10), Vector2(-10, -17),
	Vector2(10, -17), Vector2(-4, -2), Vector2(4, -2), Vector2(-4, -22), Vector2(4, -22)]
## Light shafts: [top, bottom, width at the top, at the bottom] (unmirrored),
## along the sun's direction (main.tscn's Sun) from the dome's south glazing.
const SHAFTS := [[Vector3(3.4, 12.6, -4.6), Vector3(-2.0, 0.0, -14.0), 1.4, 2.6], [Vector3(5.6, 12.4, -7.0), Vector3(0.6, 0.6, -15.8), 0.9, 1.8]]
const SHAFT_COLOR := Color(1.0, 0.9, 0.7, 0.16)

static var last_counts := {}


static func build(lvl: GrandBankLevel, taken: GBPolish.Taken) -> void:
	var parts := {}
	var areas := {}
	var pil := _pilasters(lvl, areas, taken)
	_cornice(lvl, areas, taken)
	_coffers(lvl, areas)
	_entablature(lvl, areas)
	var rails := _balustrades(lvl, parts)
	var lights := _lanterns(lvl, areas)
	for area: String in areas:
		for mi in Arch.emit(lvl, "HallTrim", areas[area], false):  # i18n-ignore (node names)
			mi.set_meta("storey", int(area.get_slice(":", 0)))
	for k: int in parts:
		for mi in Arch.emit(lvl, "AtriumBalustrade", parts[k], false):  # i18n-ignore (node names)
			mi.set_meta("storey", k)
	_shafts(lvl)
	last_counts = {"pilasters": pil, "balustrades": rails, "lights": lights}


static func _buf(lvl: Level, areas: Dictionary, k: int, mat: Material) -> Arch.Buf:
	var area := "%d:D2" % k
	if not areas.has(area):
		areas[area] = {}
	return Arch.part(lvl, areas[area], mat)


static func _stone(lvl: Level, areas: Dictionary, k := 0) -> Arch.Buf:
	return _buf(lvl, areas, k, Arch.mat(STONE, 0.5))


static func _brass(lvl: Level, areas: Dictionary, k := 0) -> Arch.Buf:
	return _buf(lvl, areas, k, GBLandmarks.trim_brass())


# --- Pilasters and the cornice -----------------------------------------------------------------

static func _pilasters(lvl: GrandBankLevel, areas: Dictionary, taken: GBPolish.Taken) -> int:
	var count := 0
	var stone := _stone(lvl, areas)
	var brass := _brass(lvl, areas)
	for r in GBPolish.wall_runs(lvl, ROOMS):
		var inward: Vector3 = r.inward
		var dir: Vector3 = r.dir
		var length: float = float(r.t1) - float(r.t0)
		var n := floori((length - 0.8) / PILASTER_EVERY) + 1
		for i in maxi(0, n):
			var t: float = float(r.t0) + length * (i + 0.5) / maxf(n, 1)
			if t - PILASTER_W < float(r.t0) + 0.3 or t + PILASTER_W > float(r.t1) - 0.3:
				continue
			var at: Vector3 = (r.start as Vector3) + dir * t
			var c := at + inward * (PILASTER_PROUD / 2.0 + 0.04)
			var half := Vector3(0.5, 0, PILASTER_PROUD / 2.0 + 0.04) if absf(inward.z) > 0.5 else Vector3(PILASTER_PROUD / 2.0 + 0.04, 0, 0.5)
			var box := AABB(Vector3(c.x - half.x, at.y + 0.02, c.z - half.z), Vector3(half.x * 2.0, SOFFIT - 0.05, half.z * 2.0))
			if not taken.clear_of(box):
				continue
			taken.add(box)
			var b := Basis(dir, Vector3.UP, inward)
			# Base: a plinth and two rolls; the shaft with three flutes; an Ionic capital.
			stone.box(at + inward * 0.1 + Vector3(0, 0.14, 0), Vector3(PILASTER_W + 0.2, 0.28, 0.2), b)
			stone.box(at + inward * 0.085 + Vector3(0, 0.33, 0), Vector3(PILASTER_W + 0.12, 0.1, 0.17), b)
			stone.box(at + inward * 0.075 + Vector3(0, 0.42, 0), Vector3(PILASTER_W + 0.06, 0.08, 0.15), b)
			var shaft_h := SOFFIT - 0.46 - 0.62
			stone.box(at + inward * (PILASTER_PROUD / 2.0) + Vector3(0, 0.46 + shaft_h / 2.0, 0), Vector3(PILASTER_W, shaft_h, PILASTER_PROUD), b)
			for f in [-0.2, 0.0, 0.2]:
				stone.box(at + dir * f + inward * (PILASTER_PROUD + 0.008) + Vector3(0, 0.46 + shaft_h / 2.0, 0), Vector3(0.05, shaft_h - 0.3, 0.016), b)
			var cap := 0.46 + shaft_h
			stone.box(at + inward * 0.08 + Vector3(0, cap + 0.06, 0), Vector3(PILASTER_W + 0.06, 0.12, 0.16), b)  # the necking
			brass.box(at + inward * 0.17 + Vector3(0, cap + 0.06, 0), Vector3(PILASTER_W + 0.02, 0.03, 0.02), b)
			stone.box(at + inward * 0.1 + Vector3(0, cap + 0.22, 0), Vector3(PILASTER_W + 0.14, 0.2, 0.2), b)  # the echinus
			for side in [-1.0, 1.0]:  # the volutes
				var v: Vector3 = at + dir * float(side) * (PILASTER_W / 2.0 + 0.06) + inward * 0.12 + Vector3(0, cap + 0.22, 0)
				GBPolishKit._cylinder(stone, v, Vector3(0.1, 0.06, 0.1), Basis(dir, inward, dir.cross(inward)))
				brass.box(v + inward * 0.065, Vector3(0.06, 0.06, 0.01), b)
			stone.box(at + inward * 0.12 + Vector3(0, cap + 0.4, 0), Vector3(PILASTER_W + 0.26, 0.12, 0.24), b)  # the abacus
			# A sconce on every other pilaster's face, at 2.25 m.
			if (i + int(r.rect)) % 2 == 0:
				brass.box(at + inward * (PILASTER_PROUD + 0.03) + Vector3(0, 2.15, 0), Vector3(0.12, 0.2, 0.04), b)
				var glow := _buf(lvl, areas, 0, GBPolishKit.material("glow_warm"))
				GBPolishKit._cylinder(glow, at + inward * (PILASTER_PROUD + 0.12) + Vector3(0, 2.25, 0), Vector3(0.06, 0.18, 0.09), Basis.IDENTITY)
			count += 1
	return count


## The cornice under the soffit, in half-metre pieces wherever the wall's top is free.
static func _cornice(lvl: GrandBankLevel, areas: Dictionary, taken: GBPolish.Taken) -> void:
	var stone := _stone(lvl, areas)
	var plaster := _buf(lvl, areas, 0, Arch.mat(PLASTER, 0.7))
	var brass := _brass(lvl, areas)
	for r in GBPolish.wall_runs(lvl, ROOMS, true):
		var inward: Vector3 = r.inward
		var dir: Vector3 = r.dir
		var b := Basis(dir, Vector3.UP, inward)
		var t := float(r.t0)
		while t < float(r.t1) - 0.05:
			var e := minf(float(r.t1), t + 0.5)
			var at: Vector3 = (r.start as Vector3) + dir * ((t + e) / 2.0)
			var w := e - t
			var c := at + inward * 0.11
			var probe := AABB(Vector3(c.x - (w / 2.0 if absf(dir.x) > 0.5 else 0.11), at.y + SOFFIT - 0.42, c.z - (0.11 if absf(dir.x) > 0.5 else w / 2.0)),
				Vector3(w if absf(dir.x) > 0.5 else 0.22, 0.4, 0.22 if absf(dir.x) > 0.5 else w))
			if taken.clear_of(probe):
				plaster.box(at + inward * 0.03 + Vector3(0, SOFFIT - 0.3, 0), Vector3(w, 0.2, 0.06), b)
				stone.box(at + inward * 0.08 + Vector3(0, SOFFIT - 0.16, 0), Vector3(w, 0.1, 0.16), b)
				stone.box(at + inward * 0.12 + Vector3(0, SOFFIT - 0.05, 0), Vector3(w, 0.1, 0.24), b)
				brass.box(at + inward * 0.065 + Vector3(0, SOFFIT - 0.21, 0), Vector3(w, 0.025, 0.02), b)
				# Dentils under the cornice.
				for d in floori(w / 0.18):
					stone.box(at + dir * (-w / 2.0 + 0.09 + d * 0.18) + inward * 0.11 + Vector3(0, SOFFIT - 0.24, 0), Vector3(0.09, 0.06, 0.06), b)
			t = e


# --- The soffit and the atrium's edge ----------------------------------------------------------

## The coffered soffit: the hall's and the teller line's ceiling outside the atrium.
static func _coffers(lvl: GrandBankLevel, areas: Dictionary) -> void:
	var plaster := _buf(lvl, areas, 0, Arch.mat(PLASTER, 0.7))
	var brass := _brass(lvl, areas)
	var holes := GrandBankRooms.holes_on(1)
	for code in ROOMS:
		for room in GrandBankRooms.rooms_on(0):
			if room.code != code:
				continue
			for rect: Rect2 in room.rects:
				var nx := maxi(1, roundi(rect.size.x / COFFER))
				var nz := maxi(1, roundi(rect.size.y / COFFER))
				var dx := rect.size.x / nx
				var dz := rect.size.y / nz
				for i in nx:
					for j in nz:
						var p := Vector2(rect.position.x + dx * (i + 0.5), rect.position.y + dz * (j + 0.5))
						var cell := Rect2(p - Vector2(dx, dz) / 2.0, Vector2(dx, dz))
						if ATRIUM.grow(-0.05).intersects(cell) or holes.any(func(h: Rect2) -> bool: return h.intersects(cell)):
							continue
						# Beams on the cell's west and north edges (the far ones close the grid).
						plaster.box(Vector3(cell.position.x + 0.07, SOFFIT - 0.07, p.y), Vector3(0.14, 0.14, dz))
						plaster.box(Vector3(p.x, SOFFIT - 0.07, cell.position.y + 0.07), Vector3(dx, 0.14, 0.14))
						if i == nx - 1:
							plaster.box(Vector3(cell.end.x - 0.07, SOFFIT - 0.07, p.y), Vector3(0.14, 0.14, dz))
						if j == nz - 1:
							plaster.box(Vector3(p.x, SOFFIT - 0.07, cell.end.y - 0.07), Vector3(dx, 0.14, 0.14))
						plaster.box(Vector3(p.x, SOFFIT - 0.035, p.y), Vector3(dx - 0.5, 0.07, dz - 0.5))  # the coffer's step
						brass.cylinder(Vector3(p.x, SOFFIT - 0.11, p.y), 0.07, 0.04, 0.04, 8, false, true)  # the boss


## The atrium's edge at G: an architrave, a frieze and a cornice on the slab's
## edge, facing into the atrium and out over the hall.
static func _entablature(lvl: GrandBankLevel, areas: Dictionary) -> void:
	var stone := _stone(lvl, areas)
	var plaster := _buf(lvl, areas, 0, Arch.mat(PLASTER, 0.7))
	var brass := _brass(lvl, areas)
	var jade := _buf(lvl, areas, 0, Arch.mat(GBLandmarks.JADE, 0.48))
	var r := ATRIUM
	var sides := [[Vector3(r.position.x, 0, r.position.y), Vector3(r.end.x, 0, r.position.y)],
		[Vector3(r.position.x, 0, r.end.y), Vector3(r.end.x, 0, r.end.y)],
		[Vector3(r.position.x, 0, r.position.y), Vector3(r.position.x, 0, r.end.y)],
		[Vector3(r.end.x, 0, r.position.y), Vector3(r.end.x, 0, r.end.y)]]
	for s: Array in sides:
		var a: Vector3 = s[0]
		var e: Vector3 = s[1]
		var length := a.distance_to(e) + 0.5
		var d := (e - a).normalized()
		var b := Basis(d, Vector3.UP, d.cross(Vector3.UP))
		var mid := (a + e) / 2.0
		# Slim (owner's note on the midway shots): it hangs only 0.42 m under the
		# soffit, so the dome and the balconies still show from the hall floor.
		plaster.box(mid + Vector3(0, SOFFIT - 0.21, 0), Vector3(length, 0.42, 0.34), b)  # the fascia
		jade.box(mid + Vector3(0, SOFFIT - 0.2, 0), Vector3(length - 0.2, 0.06, 0.35), b)  # an inlay
		brass.box(mid + Vector3(0, SOFFIT - 0.41, 0), Vector3(length, 0.02, 0.36), b)
		stone.box(mid + Vector3(0, SOFFIT - 0.05, 0), Vector3(length + 0.1, 0.1, 0.5), b)  # the cornice's lip


## The atrium's straight railings (storeys 1 and 2): the steel box's mesh goes,
## a stone balustrade takes its place round the same collider. Returns how many.
static func _balustrades(lvl: GrandBankLevel, parts: Dictionary) -> int:
	var count := 0
	for k in [1, 2]:
		var kinds := {}
		for room in GrandBankRooms.rooms_on(k):
			kinds[room.code] = room.kind
		var body := lvl._nav.get_node_or_null("Shell%d" % k)
		if body == null:
			continue
		var base := Storey.y(k)
		for c in body.get_children():
			var mi := c as MeshInstance3D
			if mi == null or not mi.mesh is BoxMesh:
				continue
			var size: Vector3 = (mi.mesh as BoxMesh).size
			if absf(size.y - Level.EDGE_H) > 0.02 or minf(size.x, size.z) > GBShell.RAIL_T + 0.01:
				continue
			var p := mi.position
			if lvl.mirrored:
				p.x = -p.x
			var along_x := size.x > size.z
			var off := Vector3(0, 0, 0.4) if along_x else Vector3(0.4, 0, 0)
			var sa := GrandBankRooms.room_at(k, p.x + off.x, p.z + off.z)
			var sb := GrandBankRooms.room_at(k, p.x - off.x, p.z - off.z)
			if kinds.get(sa, "") != GrandBankRooms.VOID and kinds.get(sb, "") != GrandBankRooms.VOID:
				continue
			var half := Vector3(size.x / 2.0, 0, 0) if along_x else Vector3(0, 0, size.z / 2.0)
			if not parts.has(k):
				parts[k] = {}
			_balustrade(lvl, parts[k], Vector3(p.x, base, p.z) - half, Vector3(p.x, base, p.z) + half)
			body.remove_child(mi)
			mi.free()
			count += 1
	return count


## A stone balustrade from `a` to `b` (unmirrored, on the floor), Level.EDGE_H tall.
static func _balustrade(lvl: Level, parts: Dictionary, a: Vector3, e: Vector3) -> void:
	var stone := Arch.part(lvl, parts, Arch.mat(STONE, 0.5))
	var brass := Arch.part(lvl, parts, GBLandmarks.trim_brass())
	var length := a.distance_to(e)
	if length < 0.05:
		return
	var d := (e - a) / length
	var b := Basis(d, Vector3.UP, d.cross(Vector3.UP))
	var mid := (a + e) / 2.0
	var h := Level.EDGE_H
	stone.box(mid + Vector3(0, 0.09, 0), Vector3(length, 0.18, 0.24), b)
	stone.box(mid + Vector3(0, h - 0.13, 0), Vector3(length + 0.02, 0.1, 0.24), b)
	stone.box(mid + Vector3(0, h - 0.06, 0), Vector3(length + 0.04, 0.05, 0.2), b)
	brass.box(mid + Vector3(0, h - 0.02, 0), Vector3(length + 0.04, 0.04, 0.07), b)
	var n := maxi(1, floori(length / 0.3))
	for i in n:
		var p := a + d * (length * (i + 0.5) / n)
		stone.cylinder(p + Vector3(0, 0.18, 0), 0.05, 0.05, 0.06, 8, false)
		stone.cylinder(p + Vector3(0, 0.24, 0), 0.05, 0.085, 0.28, 8, false)
		stone.cylinder(p + Vector3(0, 0.52, 0), 0.085, 0.04, 0.24, 8, false)
		stone.cylinder(p + Vector3(0, 0.76, 0), 0.04, 0.065, 0.2, 8, false)
		stone.cylinder(p + Vector3(0, 0.96, 0), 0.065, 0.065, 0.06, 8, false)
	# Pedestals at the ends and every 3 m.
	var posts := maxi(1, roundi(length / 3.0))
	for i in posts + 1:
		var p := a + d * (length * i / posts)
		stone.box(p + Vector3(0, h / 2.0 - 0.02, 0), Vector3(0.28, h - 0.04, 0.28), b)
		brass.box(p + Vector3(0, h - 0.0, 0), Vector3(0.2, 0.04, 0.2), b)


# --- Light ------------------------------------------------------------------------------------

static func _lanterns(lvl: GrandBankLevel, areas: Dictionary) -> int:
	var count := 0
	for p in LANTERNS:
		var at := Vector3(p.x, SOFFIT, p.y)
		GBPolish.place(lvl, areas, 0, "D2", "lantern", at, 0.0, count)
		var light := OmniLight3D.new()
		light.name = "HallLantern"
		light.position = lvl._m(at - Vector3(0, 1.1, 0))
		light.light_color = Color(1.0, 0.8, 0.55)
		light.light_energy = 0.9
		light.light_specular = 0.4
		light.omni_range = 5.5
		light.omni_attenuation = 1.3
		light.set_meta("storey", 0)
		lvl.add_child(light, true)
		count += 1
	# The atrium's upper storeys: two warm lights over the gallery.
	for y in [6.2, 9.8]:
		var light := OmniLight3D.new()
		light.name = "AtriumLight"
		light.position = lvl._m(Vector3(0, y, -12))
		light.light_color = Color(1.0, 0.86, 0.66)
		light.light_energy = 0.8
		light.omni_range = 9.0
		light.omni_attenuation = 1.2
		lvl.add_child(light, true)
		count += 1
	return count


## The light shafts from the dome: three crossed quads each, additive and
## unshaded, fading at both ends and at their sides (a vertex colour and a
## generated gradient: no texture asset). One mesh, one draw call.
static func _shafts(lvl: GrandBankLevel) -> void:
	var v := PackedVector3Array()
	var uv := PackedVector2Array()
	var col := PackedColorArray()
	for s: Array in SHAFTS:
		var top := lvl._m(s[0])
		var bottom := lvl._m(s[1])
		var axis := (bottom - top).normalized()
		var side := axis.cross(Vector3.UP).normalized()
		for i in 3:
			var w := side.rotated(axis, PI * i / 3.0)
			var t0 := top - w * float(s[2]) / 2.0
			var t1 := top + w * float(s[2]) / 2.0
			var b0 := bottom - w * float(s[3]) / 2.0
			var b1 := bottom + w * float(s[3]) / 2.0
			var corners := [t0, t1, b1, b0]
			var uvs := [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]
			for idx in [0, 1, 2, 0, 2, 3]:
				v.append(corners[idx])
				uv.append(uvs[idx])
				col.append(Color(1, 1, 1, 1.0 if idx < 2 else 0.3))  # brightest at the glazing
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = v
	arrays[Mesh.ARRAY_TEX_UV] = uv
	arrays[Mesh.ARRAY_COLOR] = col
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	mat.vertex_color_use_as_albedo = true
	mat.albedo_color = SHAFT_COLOR
	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.5, 1.0])
	grad.colors = PackedColorArray([Color(1, 1, 1, 0), Color(1, 1, 1, 1), Color(1, 1, 1, 0)])
	var tex := GradientTexture2D.new()
	tex.gradient = grad
	tex.width = 64
	tex.height = 4
	mat.albedo_texture = tex
	mat.disable_receive_shadows = true
	mesh.surface_set_material(0, mat)
	var mi := MeshInstance3D.new()
	mi.name = "LightShafts"
	mi.mesh = mesh
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.set_meta("no_batch", true)
	lvl.add_child(mi, true)
