class_name GBPolishKit
extends RefCounted
## The Grand Bank polish pass's kit (owner, 2026-12-02: "polish what you've
## already built"): the small things that make a room read as lived in, as
## placeholder boxes in GBFurniture's shared palette (plus a few of its own
## keys), so the batcher merges them per district like the stage 5 furniture.
## GBPolish places them. Pure data: no nodes here.
##
## A kind's local space is GBFurniture's: the origin is the middle of its
## footprint on the floor (or, for wall kinds, on the wall's face at the floor's
## height), +z is its front (into the room), -z its back (the wall).
## Ceiling kinds hang from y 0 downwards (GBPolish lifts them to the ceiling).

## Footprints of the floor kinds that are solid (one box collider each), and of
## the visual kinds (wall, ceiling or flat): x along, y height, z depth. Wall
## kinds stand at most WALL_PROUD off the wall, so nothing blocks a door, a way
## in or a patrol (they are never solid).
const KINDS := {
	# Solid, on the floor (in corners and against walls; GBPolish.CLUTTER).
	"plant_tall": {"size": Vector3(0.6, 1.6, 0.6), "solid": true},
	"coat_stand": {"size": Vector3(0.5, 1.85, 0.5), "solid": true},
	"water_cooler": {"size": Vector3(0.4, 1.35, 0.4), "solid": true},
	"umbrella_stand": {"size": Vector3(0.36, 0.95, 0.36), "solid": true},
	"box_stack": {"size": Vector3(0.7, 0.95, 0.5), "solid": true},
	"photocopier": {"size": Vector3(1.0, 1.05, 0.7), "solid": true},
	"bust": {"size": Vector3(0.5, 1.75, 0.5), "solid": true},
	"floor_lamp": {"size": Vector3(0.45, 1.7, 0.45), "solid": true},
	"safe_box": {"size": Vector3(0.7, 0.9, 0.6), "solid": true},
	"tool_chest": {"size": Vector3(1.0, 1.0, 0.5), "solid": true},
	"drum": {"size": Vector3(0.6, 0.9, 0.6), "solid": true},
	# Visual, on a wall (GBPolish's wall dressing).
	"radiator": {"size": Vector3(1.2, 0.62, 0.09), "solid": false},
	"picture": {"size": Vector3(0.9, 0.7, 0.05), "solid": false},
	"picture_tall": {"size": Vector3(0.7, 1.0, 0.05), "solid": false},
	"poster": {"size": Vector3(0.6, 0.8, 0.02), "solid": false},
	"chart": {"size": Vector3(1.2, 0.8, 0.03), "solid": false},
	"sconce": {"size": Vector3(0.3, 0.45, 0.2), "solid": false},
	"extinguisher": {"size": Vector3(0.24, 0.62, 0.17), "solid": false},
	"conduit": {"size": Vector3(4.0, 0.3, 0.14), "solid": false},
	"switch_box": {"size": Vector3(0.5, 0.7, 0.14), "solid": false},
	"hooks": {"size": Vector3(1.2, 1.0, 0.12), "solid": false},
	"exit_sign": {"size": Vector3(0.5, 0.2, 0.06), "solid": false},
	# Visual, from the ceiling (hanging down from y 0).
	"troffer": {"size": Vector3(1.2, 0.06, 0.6), "solid": false},
	"pendant": {"size": Vector3(0.5, 0.9, 0.5), "solid": false},
	"bulkhead": {"size": Vector3(0.36, 0.2, 0.24), "solid": false},
	"strip": {"size": Vector3(1.6, 0.08, 0.16), "solid": false},
	"lantern": {"size": Vector3(0.55, 1.05, 0.55), "solid": false},
}
## How far a wall kind may stand off its wall (m): less than a capsule's skin.
const WALL_PROUD := 0.2

## The kit's own palette keys on top of GBFurniture's (same [colour, roughness,
## metallic, emission] form). Shared materials: each key is a batch per district.
const PALETTE := {
	"terracotta": [Color(0.66, 0.36, 0.24), 0.85, 0.0, 0.0],
	"leaf": [Color(0.22, 0.45, 0.2), 0.8, 0.0, 0.0],
	"leaf_dark": [Color(0.13, 0.32, 0.16), 0.85, 0.0, 0.0],
	"marble": [Color(0.8, 0.77, 0.7), 0.4, 0.0, 0.0],  # GBSilhouette.C_STONE: the pack's travertine
	"glow_warm": [Color(1.0, 0.86, 0.6), 0.3, 0.0, 2.2],
	"glow_cool": [Color(0.86, 0.94, 1.0), 0.3, 0.0, 2.0],
	"glow_green": [Color(0.3, 0.95, 0.45), 0.3, 0.0, 1.6],
	"water": [Color(0.45, 0.68, 0.9), 0.15, 0.0, 0.0],
	"canvas_a": [Color(0.36, 0.5, 0.62), 0.8, 0.0, 0.0],
	"canvas_b": [Color(0.62, 0.52, 0.3), 0.8, 0.0, 0.0],
	"canvas_c": [Color(0.42, 0.55, 0.36), 0.8, 0.0, 0.0],
	"canvas_d": [Color(0.6, 0.34, 0.3), 0.8, 0.0, 0.0],
	"iron": [Color(0.16, 0.17, 0.18), 0.55, 0.4, 0.0],
}
## Canvas keys by picture variant (GBPolish picks one per placement).
const CANVASES: Array[String] = ["canvas_a", "canvas_b", "canvas_c", "canvas_d"]


static var _mats := {}


## The material for `key`: the kit's own, else GBFurniture's palette.
static func material(key: String) -> StandardMaterial3D:
	if not PALETTE.has(key):
		return GBFurniture.material(key)
	if not _mats.has(key):
		var p: Array = PALETTE[key]
		_mats[key] = Arch.mat(p[0], p[1], p[2], p[3])
	return _mats[key]


static var _local := {}


## `kind`'s triangles in its own space by material key ({key: [verts, normals]}),
## built once per kind, variant and mirror (see GBFurniture.local_mesh).
static func local_mesh(kind: String, variant: int, mirrored: bool) -> Dictionary:
	var key := "%s|%d|%s" % [kind, variant, mirrored]
	if not _local.has(key):
		var bufs := {}
		for pc: Array in pieces(kind, variant):
			var mat: String = GBFurniture.ALIAS.get(pc[2], pc[2])
			if not bufs.has(mat):
				bufs[mat] = Arch.Buf.new(mirrored)
			var b: Arch.Buf = bufs[mat]
			if pc.size() > 5 and pc[5] == "cyl":
				_cylinder(b, pc[0], pc[1], pc[4])
			else:
				b.box(pc[0], pc[1], pc[4])
		var out := {}
		for mat: String in bufs:
			out[mat] = [(bufs[mat] as Arch.Buf).verts, (bufs[mat] as Arch.Buf).norms]
		_local[key] = out
	return _local[key]


## A cylinder ([r0, height, r1] in `dims`) on `base`, turned by `basis` about
## its base (Arch.Buf's cylinders only stand upright).
static func _cylinder(b: Arch.Buf, base: Vector3, dims: Vector3, basis: Basis) -> void:
	if basis.is_equal_approx(Basis.IDENTITY):
		b.cylinder(base, dims.x, dims.z, dims.y, 10, true, false)
		return
	var tmp := Arch.Buf.new(false)
	tmp.cylinder(Vector3.ZERO, dims.x, dims.z, dims.y, 10, true, true)
	for i in range(0, tmp.verts.size(), 3):
		var n := basis * (tmp.norms[i] + tmp.norms[i + 1] + tmp.norms[i + 2])
		b.tri(base + basis * tmp.verts[i], base + basis * tmp.verts[i + 1], base + basis * tmp.verts[i + 2], n,
			basis * tmp.norms[i], basis * tmp.norms[i + 1], basis * tmp.norms[i + 2])


## The footprint of `kind` turned by `yaw_deg` (a multiple of 90). Pure.
static func footprint(kind: String, yaw_deg: float) -> Vector3:
	var s: Vector3 = KINDS[kind].size
	return Vector3(s.z, s.y, s.x) if absi(roundi(yaw_deg / 90.0)) % 2 == 1 else s


## The pieces of `kind`: [centre, size, material, small, basis] boxes, or
## [base, Vector3(r0, height, r1), material, small, basis, "cyl"] cylinders.
## `variant` picks a colour where a kind has several. Pure.
static func pieces(kind: String, variant := 0) -> Array:
	var o: Array = []
	match kind:
		"plant_tall":
			_c(o, Vector3.ZERO, 0.2, 0.26, 0.42, "terracotta")
			_c(o, Vector3(0, 0.42, 0), 0.27, 0.27, 0.05, "terracotta")
			_c(o, Vector3(0, 0.4, 0), 0.03, 0.03, 0.55, "oak")
			for i in 5:
				var a := TAU * i / 5.0 + 0.3 * variant
				var b := Basis(Vector3.UP, a) * Basis(Vector3.RIGHT, 0.5)
				_p(o, Vector3(cos(a) * 0.12, 1.05 + 0.08 * (i % 2), sin(a) * 0.12), Vector3(0.1, 0.62, 0.05), "leaf" if i % 2 else "leaf_dark", false, b)
			_c(o, Vector3(0, 0.85, 0), 0.22, 0.05, 0.62, "leaf")
		"coat_stand":
			_c(o, Vector3.ZERO, 0.22, 0.2, 0.04, "wood")
			_c(o, Vector3(0, 0.04, 0), 0.025, 0.025, 1.72, "wood")
			for i in 4:
				var a := TAU * i / 4.0
				_p(o, Vector3(cos(a) * 0.1, 1.68, sin(a) * 0.1), Vector3(0.18, 0.03, 0.03), "brass", true, Basis(Vector3.UP, -a))
			_p(o, Vector3(0.1, 1.2, 0), Vector3(0.36, 0.86, 0.2), ["dark", "blue", "hessian", "plum"][variant % 4])  # a coat
			_c(o, Vector3(-0.12, 1.66, 0), 0.13, 0.11, 0.12, "dark")  # a bowler hat
			_c(o, Vector3(-0.12, 1.66, 0), 0.19, 0.19, 0.015, "dark")
		"water_cooler":
			_p(o, Vector3(0, 0.45, 0), Vector3(0.36, 0.9, 0.36), "enamel")
			_p(o, Vector3(0, 0.62, 0.185), Vector3(0.16, 0.1, 0.02), "blue", true)
			_c(o, Vector3(0, 0.9, 0), 0.15, 0.13, 0.44, "water")
			_c(o, Vector3(0.14, 0.75, 0.12), 0.035, 0.035, 0.08, "enamel")  # paper cups
		"umbrella_stand":
			_c(o, Vector3.ZERO, 0.15, 0.16, 0.55, "brass")
			for i in 3:
				var a := TAU * i / 3.0
				var b := Basis(Vector3(cos(a), 0, sin(a)).cross(Vector3.UP), 0.12)
				_p(o, Vector3(cos(a) * 0.05, 0.62, sin(a) * 0.05), Vector3(0.05, 0.7, 0.05), ["dark", "red", "green"][(i + variant) % 3], true, b)
		"box_stack":
			for i in 3:
				var y := 0.15 + i * 0.31
				_p(o, Vector3(0.02 * (i % 2), y, 0.0), Vector3(0.66 - 0.04 * i, 0.3, 0.46), "card")
				_p(o, Vector3(0.02 * (i % 2), y, 0.235), Vector3(0.16, 0.08, 0.01), "enamel", true)  # the label
		"photocopier":
			_p(o, Vector3(0, 0.45, 0), Vector3(1.0, 0.9, 0.7), "enamel")
			_p(o, Vector3(0, 0.93, -0.05), Vector3(0.9, 0.06, 0.55), "dark")
			_p(o, Vector3(0.35, 0.96, 0.25), Vector3(0.22, 0.04, 0.14), "screen", true)
			_p(o, Vector3(-0.58, 0.6, 0), Vector3(0.16, 0.04, 0.4), "enamel", true)  # the out tray
			_p(o, Vector3(-0.58, 0.63, 0), Vector3(0.14, 0.03, 0.3), "paper", true)
			for k in 3:
				_p(o, Vector3(0, 0.2 + k * 0.2, 0.352), Vector3(0.8, 0.012, 0.01), "steel", true)
		"bust":
			_p(o, Vector3(0, 0.6, 0), Vector3(0.42, 1.2, 0.42), "marble")
			_p(o, Vector3(0, 1.22, 0), Vector3(0.5, 0.06, 0.5), "marble")
			_p(o, Vector3(0, 0.04, 0), Vector3(0.5, 0.08, 0.5), "marble")
			_p(o, Vector3(0, 1.33, 0), Vector3(0.34, 0.16, 0.2), "brass")  # shoulders
			_c(o, Vector3(0, 1.41, 0), 0.06, 0.06, 0.08, "brass")
			_p(o, Vector3(0, 1.58, 0), Vector3(0.18, 0.24, 0.2), "brass")  # the founder's head
			_p(o, Vector3(0, 0.9, 0.215), Vector3(0.26, 0.08, 0.01), "brass", true)  # the plate
		"floor_lamp":
			_c(o, Vector3.ZERO, 0.18, 0.16, 0.04, "brass")
			_c(o, Vector3(0, 0.04, 0), 0.02, 0.02, 1.4, "brass")
			_c(o, Vector3(0, 1.38, 0), 0.22, 0.12, 0.28, "glow_warm")
		"safe_box":
			_p(o, Vector3(0, 0.45, 0), Vector3(0.7, 0.9, 0.6), "dark")
			_p(o, Vector3(0, 0.47, 0.305), Vector3(0.56, 0.74, 0.01), "iron")
			_c(o, Vector3(-0.1, 0.55, 0.31), 0.07, 0.07, 0.03, "brass", true, Basis(Vector3.RIGHT, PI / 2))
			_p(o, Vector3(0.18, 0.47, 0.32), Vector3(0.03, 0.18, 0.03), "brass", true)
		"tool_chest":
			_p(o, Vector3(0, 0.5, 0), Vector3(1.0, 1.0, 0.5), "red")
			for k in 5:
				_p(o, Vector3(0, 0.15 + k * 0.17, 0.255), Vector3(0.9, 0.012, 0.01), "dark")
				_p(o, Vector3(0, 0.2 + k * 0.17, 0.265), Vector3(0.3, 0.02, 0.02), "steel", true)
			_p(o, Vector3(0.2, 1.04, 0), Vector3(0.36, 0.08, 0.1), "orange", true)  # a spanner roll
		"drum":
			_c(o, Vector3.ZERO, 0.29, 0.29, 0.88, ["blue", "red", "green"][variant % 3])
			for y in [0.25, 0.6]:
				_c(o, Vector3(0, y, 0), 0.3, 0.3, 0.03, "dark")
		# --- On walls ----------------------------------------------------------------------
		"radiator":
			for i in 10:
				_p(o, Vector3(-0.54 + i * 0.12, 0.47, 0.045), Vector3(0.08, 0.58, 0.07), "enamel")
			_p(o, Vector3(0, 0.2, 0.03), Vector3(1.2, 0.04, 0.06), "enamel")
			_p(o, Vector3(0, 0.74, 0.03), Vector3(1.2, 0.04, 0.06), "enamel")
			_p(o, Vector3(0.62, 0.22, 0.05), Vector3(0.06, 0.08, 0.06), "brass", true)  # the valve
			_p(o, Vector3(0, 0.07, 0.03), Vector3(0.04, 0.14, 0.04), "steel", true)
		"picture":
			_p(o, Vector3(0, 1.6, 0.02), Vector3(0.9, 0.7, 0.04), "brass")
			_p(o, Vector3(0, 1.6, 0.042), Vector3(0.78, 0.58, 0.01), CANVASES[variant % 4])
			_p(o, Vector3(0, 1.52, 0.048), Vector3(0.78, 0.18, 0.004), CANVASES[(variant + 2) % 4])  # a horizon
		"picture_tall":
			_p(o, Vector3(0, 1.75, 0.02), Vector3(0.7, 1.0, 0.04), "wood")
			_p(o, Vector3(0, 1.75, 0.042), Vector3(0.58, 0.88, 0.01), CANVASES[variant % 4])
			_p(o, Vector3(0, 1.86, 0.048), Vector3(0.22, 0.3, 0.004), "enamel")  # a sitter, more or less
		"poster":
			_p(o, Vector3(0, 1.5, 0.008), Vector3(0.6, 0.8, 0.01), "paper")
			_p(o, Vector3(0, 1.78, 0.014), Vector3(0.52, 0.12, 0.004), ["red", "blue", "green", "orange"][variant % 4])
			for k in 4:
				_p(o, Vector3(-0.05 * (k % 2), 1.6 - k * 0.1, 0.014), Vector3(0.42 - 0.08 * (k % 2), 0.03, 0.004), "dark", true)
		"chart":
			_p(o, Vector3(0, 1.55, 0.012), Vector3(1.2, 0.8, 0.02), "paper")
			for i in 6:
				var h := 0.12 + 0.07 * float((i * 5 + variant) % 6)
				_p(o, Vector3(-0.45 + i * 0.18, 1.2 + h / 2.0, 0.024), Vector3(0.1, h, 0.006), ["green", "red", "blue"][i % 3])
			_p(o, Vector3(0, 1.88, 0.024), Vector3(0.9, 0.06, 0.004), "dark", true)
		"sconce":
			_p(o, Vector3(0, 2.15, 0.03), Vector3(0.14, 0.22, 0.04), "brass")
			_p(o, Vector3(0, 2.22, 0.07), Vector3(0.04, 0.04, 0.1), "brass")
			_c(o, Vector3(0, 2.2, 0.11), 0.06, 0.085, 0.2, "glow_warm")
		"extinguisher":
			_p(o, Vector3(0, 0.95, 0.01), Vector3(0.14, 0.06, 0.02), "dark")
			_c(o, Vector3(0, 0.45, 0.09), 0.08, 0.08, 0.48, "red")
			_p(o, Vector3(0, 0.97, 0.09), Vector3(0.06, 0.06, 0.08), "dark", true)
			_p(o, Vector3(0, 1.3, 0.005), Vector3(0.2, 0.2, 0.01), "red", true)  # the sign over it
		"conduit":
			for k in 3:
				_c(o, Vector3(-2.0, 3.12 + k * 0.1, 0.055 + 0.03 * (k % 2)), 0.03 + 0.01 * k, 0.03 + 0.01 * k, 4.0, ["steel", "rust", "red"][k], false,
					Basis(Vector3.BACK, -PI / 2))
			for x in [-1.5, 0.0, 1.5]:
				_p(o, Vector3(x, 3.22, 0.04), Vector3(0.05, 0.3, 0.08), "dark", true)
		"switch_box":
			_p(o, Vector3(0, 1.45, 0.06), Vector3(0.5, 0.7, 0.12), "steel")
			_p(o, Vector3(0, 1.62, 0.122), Vector3(0.3, 0.12, 0.01), "enamel", true)
			_p(o, Vector3(0.18, 1.4, 0.13), Vector3(0.04, 0.12, 0.03), "red", true)
			_c(o, Vector3(0, 1.8, 0.06), 0.025, 0.025, 1.4, "steel")  # its conduit up
		"hooks":
			_p(o, Vector3(0, 1.62, 0.015), Vector3(1.2, 0.08, 0.03), "wood")
			for i in 4:
				_p(o, Vector3(-0.42 + i * 0.28, 1.6, 0.05), Vector3(0.03, 0.03, 0.06), "brass", true)
			for i in 2:
				_p(o, Vector3(-0.42 + i * 0.56 + 0.14 * (variant % 2), 1.2, 0.07), Vector3(0.3, 0.78, 0.1), ["dark", "blue", "hessian", "plum"][(i + variant) % 4])
		"exit_sign":
			_p(o, Vector3(0, 2.6, 0.03), Vector3(0.5, 0.2, 0.06), "dark")
			_p(o, Vector3(0, 2.6, 0.062), Vector3(0.44, 0.15, 0.004), "glow_green")
		# --- From the ceiling (y 0 is the ceiling; down is -y) ------------------------------
		"troffer":
			_p(o, Vector3(0, -0.025, 0), Vector3(1.2, 0.05, 0.6), "steel")
			_p(o, Vector3(0, -0.052, 0), Vector3(1.1, 0.01, 0.5), "glow_cool")
		"pendant":
			_c(o, Vector3(0, -0.04, 0), 0.08, 0.08, 0.04, "brass")
			_c(o, Vector3(0, -0.62, 0), 0.012, 0.012, 0.6, "brass")
			_c(o, Vector3(0, -0.88, 0), 0.06, 0.24, 0.26, "brass")
			_c(o, Vector3(0, -0.9, 0), 0.2, 0.2, 0.03, "glow_warm")
		"bulkhead":
			_p(o, Vector3(0, -0.05, 0), Vector3(0.36, 0.1, 0.24), "iron")
			_p(o, Vector3(0, -0.14, 0), Vector3(0.28, 0.08, 0.17), "glow_warm")
			for x in [-0.09, 0.0, 0.09]:
				_p(o, Vector3(x, -0.15, 0), Vector3(0.012, 0.1, 0.2), "iron", true)
		"strip":
			_p(o, Vector3(0, -0.03, 0), Vector3(1.6, 0.06, 0.16), "enamel")
			_p(o, Vector3(0, -0.07, 0), Vector3(1.5, 0.03, 0.08), "glow_cool")
		"lantern":
			_c(o, Vector3(0, -0.05, 0), 0.1, 0.1, 0.05, "brass")
			_c(o, Vector3(0, -0.45, 0), 0.015, 0.015, 0.4, "brass")
			_c(o, Vector3(0, -0.95, 0), 0.2, 0.23, 0.46, "glow_warm")
			for i in 6:
				var a := TAU * i / 6.0
				_p(o, Vector3(cos(a) * 0.23, -0.72, sin(a) * 0.23), Vector3(0.022, 0.5, 0.022), "brass", true)
			_c(o, Vector3(0, -0.47, 0), 0.27, 0.05, 0.08, "brass")
			_c(o, Vector3(0, -1.02, 0), 0.06, 0.25, 0.08, "brass")
	return o


static func _p(o: Array, c: Vector3, s: Vector3, mat: String, small := false, basis := Basis.IDENTITY) -> void:
	o.append([c, s, mat, small, basis])


## A cylinder standing on `base`: radius r0 at the bottom, r1 at the top.
static func _c(o: Array, base: Vector3, r0: float, r1: float, height: float, mat: String, small := false, basis := Basis.IDENTITY) -> void:
	o.append([base, Vector3(r0, height, r1), mat, small, basis, "cyl"])
