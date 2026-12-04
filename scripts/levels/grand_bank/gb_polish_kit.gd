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
	"key_rack": {"size": Vector3(0.72, 0.60, 0.15), "solid": false},
	"pressure_manifold": {"size": Vector3(0.84, 0.62, 0.17), "solid": false},
	"dispatch_board": {"size": Vector3(1.02, 0.68, 0.075), "solid": false},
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
	# Solid islands in a room's middle and cabinets against its walls (GBPolish, round two).
	"count_table": {"size": Vector3(2.0, 1.0, 1.0), "solid": true},
	"coin_sacks": {"size": Vector3(1.1, 0.75, 0.9), "solid": true},
	"cash_trolley": {"size": Vector3(1.1, 1.15, 0.65), "solid": true},
	"money_pallet": {"size": Vector3(1.2, 1.05, 1.0), "solid": true},
	"supervisor_desk": {"size": Vector3(1.8, 1.1, 1.5), "solid": true},
	"trade_pod": {"size": Vector3(3.2, 1.15, 3.0), "solid": true},
	"trade_row": {"size": Vector3(3.2, 1.15, 1.7), "solid": true},
	"leather_chair": {"size": Vector3(0.85, 1.0, 0.85), "solid": true},
	"globe_stand": {"size": Vector3(0.65, 1.15, 0.65), "solid": true},
	"drinks_cabinet": {"size": Vector3(1.3, 1.7, 0.5), "solid": true},
	"trophy_case": {"size": Vector3(1.4, 1.9, 0.5), "solid": true},
	"serving_counter": {"size": Vector3(3.0, 1.2, 0.85), "solid": true},
	"canteen_set": {"size": Vector3(1.8, 0.95, 1.9), "solid": true},
	"lounge_set": {"size": Vector3(2.0, 0.9, 2.2), "solid": true},
	"meeting_table": {"size": Vector3(1.6, 0.95, 2.2), "solid": true},
	"parcel_cage": {"size": Vector3(1.2, 1.7, 0.9), "solid": true},
	"workbench": {"size": Vector3(2.0, 1.1, 0.8), "solid": true},
	"server_cab": {"size": Vector3(0.7, 2.0, 1.0), "solid": true},
	"display_plinth": {"size": Vector3(0.7, 1.3, 0.7), "solid": true},
	# Visual, flat on the floor or from the ceiling (round two).
	"rug_border": {"size": Vector3(4.0, 0.02, 3.0), "solid": false},
	"quote_board": {"size": Vector3(4.0, 1.3, 0.2), "solid": false},
	"pipe_run": {"size": Vector3(6.0, 0.45, 0.5), "solid": false},
	"menu_board": {"size": Vector3(1.6, 0.9, 0.05), "solid": false},
	"president_dress": {"size": Vector3(1.8, 1.15, 0.9), "solid": false},  # over an existing collider
	"pair_screens": {"size": Vector3(1.6, 1.15, 2.6), "solid": false},  # over a stage 5 desk pair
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
			# A travel print of the bank district at dusk.
			_art_disc(o, 0.21, 1.74, 0.048, 0.087, "ochre")
			for i in 7:
				var height := 0.09 + 0.038 * ((i * 3 + variant) % 5)
				var x := -0.318 + i * 0.106
				_p(o, Vector3(x, 1.48 + height / 2, 0.055), Vector3(0.094, height, 0.004), "dark")
				for row in int(height / 0.05):
					_p(o, Vector3(x, 1.51 + row * 0.047, 0.06), Vector3(0.052, 0.01, 0.004), "ochre", true)
			_p(o, Vector3(0, 1.415, 0.055), Vector3(0.78, 0.13, 0.004), "canvas_c")
			for i in 3:
				_p(o, Vector3(0.21, 1.455 - i * 0.035, 0.06), Vector3(0.13 - i * 0.035, 0.009, 0.004), "ochre", true)
		"picture_tall":
			# The bank's founder, a piggy bank in formal dress.
			_p(o, Vector3(0, 1.75, 0.02), Vector3(0.7, 1.0, 0.04), "wood")
			_p(o, Vector3(0, 1.75, 0.042), Vector3(0.58, 0.88, 0.01), CANVASES[variant % 4])
			_art_disc(o, 0, 1.56, 0.048, 0.20, "dark")
			_art_disc(o, -0.12, 1.94, 0.048, 0.067, "terracotta")
			_art_disc(o, 0.12, 1.94, 0.048, 0.067, "terracotta")
			_art_disc(o, 0, 1.84, 0.055, 0.165, "terracotta")
			_p(o, Vector3(0, 1.966, 0.062), Vector3(0.08, 0.011, 0.004), "dark")
			for side in [-1, 1]:
				_p(o, Vector3(side * 0.052, 1.64, 0.055), Vector3(0.055, 0.096, 0.004), "marble", false, Basis(Vector3.BACK, side * -0.48))
			_art_disc(o, 0, 1.795, 0.062, 0.073, "canvas_d")
			for side in [-1, 1]:
				_art_disc(o, side * 0.027, 1.797, 0.069, 0.012, "dark")
				_art_disc(o, side * 0.065, 1.87, 0.069, 0.017, "dark")
			_art_disc(o, 0.065, 1.87, 0.061, 0.038, "brass")
			_p(o, Vector3(0, 1.635, 0.06), Vector3(0.067, 0.067, 0.005), "ochre", false, Basis(Vector3.BACK, PI / 4))
			_p(o, Vector3(0, 1.348, 0.053), Vector3(0.15, 0.026, 0.005), "brass")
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
		"key_rack":
			_p(o, Vector3(0, 1.55, 0.053), Vector3(0.72, 0.60, 0.106), "wood")
			_p(o, Vector3(0, 1.55, 0.11), Vector3(0.64, 0.50, 0.024), "dark")
			for row in 2:
				for col in 5:
					var x := (col - 2) * 0.113
					var y := 1.65 - row * 0.22
					_p(o, Vector3(x, y + 0.035, 0.131), Vector3(0.056, 0.041, 0.016), "paper")
					_p(o, Vector3(x, y - 0.025, 0.136), Vector3(0.028, 0.074, 0.020), "brass", true)
			_p(o, Vector3(0.30, 1.53, 0.13), Vector3(0.035, 0.105, 0.032), "steel")
		"pressure_manifold":
			_p(o, Vector3(0, 1.56, 0.025), Vector3(0.84, 0.62, 0.05), "iron")
			_p(o, Vector3(0, 1.40, 0.092), Vector3(0.72, 0.055, 0.057), "brass")
			for x: float in [-0.23, 0.0, 0.23]:
				_c(o, Vector3(x, 1.42, 0.093), 0.018, 0.018, 0.14, "brass")
				_c(o, Vector3(x, 1.64, 0.076), 0.092, 0.092, 0.045, "brass", true, Basis(Vector3.RIGHT, PI / 2.0))
				_c(o, Vector3(x, 1.64, 0.123), 0.071, 0.071, 0.008, "enamel", true, Basis(Vector3.RIGHT, PI / 2.0))
				_p(o, Vector3(x, 1.65, 0.136), Vector3(0.014, 0.091, 0.011), "red", true,
					Basis(Vector3.BACK, 0.2 + x))
		"dispatch_board":
			_p(o, Vector3(0, 1.57, 0.027), Vector3(1.02, 0.68, 0.054), "wood")
			_p(o, Vector3(0, 1.57, 0.055), Vector3(0.94, 0.59, 0.018), "cork")
			for col in 3:
				var x := (col - 1) * 0.27
				_p(o, Vector3(x, 1.59, 0.066), Vector3(0.21, 0.31, 0.013), "enamel")
				_p(o, Vector3(x, 1.72, 0.074), Vector3(0.19, 0.045, 0.009), ["green", "blue", "ochre"][col])
				for j in 3:
					_p(o, Vector3(x - 0.018, 1.51 + j * 0.057, 0.075), Vector3(0.12, 0.006, 0.007), "dark", true)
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
		_:
			_islands(o, kind, variant)
	return o


## Round two's island and cabinet kinds (see KINDS). Pure.
static func _islands(o: Array, kind: String, variant: int) -> void:
	match kind:
		"count_table":
			_p(o, Vector3(0, 0.8, 0), Vector3(2.0, 0.06, 1.0), "steel")
			for x in [-0.92, 0.92]:
				for z in [-0.44, 0.44]:
					_p(o, Vector3(x, 0.39, z), Vector3(0.06, 0.78, 0.06), "steel")
			_p(o, Vector3(0, 0.2, 0), Vector3(1.9, 0.03, 0.9), "steel")
			for x in [-0.55, 0.55]:  # two note-counting machines
				_p(o, Vector3(x, 0.95, -0.15), Vector3(0.36, 0.24, 0.32), "enamel")
				_p(o, Vector3(x, 1.09, -0.2), Vector3(0.24, 0.04, 0.2), "dark")
				_p(o, Vector3(x, 0.96, 0.015), Vector3(0.26, 0.08, 0.01), "screen", true)
			for i in 6:  # banded stacks of notes
				_p(o, Vector3(-0.8 + i * 0.32, 0.86 + 0.03 * (i % 2), 0.3), Vector3(0.16, 0.06 + 0.03 * (i % 3), 0.08), "green", true)
				_p(o, Vector3(-0.8 + i * 0.32, 0.87, 0.3), Vector3(0.04, 0.07, 0.085), "enamel", true)
			for x in [-0.6, 0.2, 0.7]:
				_c(o, Vector3(x, 0.23, -0.1), 0.17, 0.12, 0.3, "hessian", true)  # coin bags underneath
		"coin_sacks":
			for i in 5:
				var at := Vector3(-0.3 + 0.3 * (i % 3), 0.32 * floori(i / 3.0), -0.15 + 0.3 * (i % 2))
				_c(o, at, 0.2, 0.12, 0.38, "hessian")
				_p(o, at + Vector3(0, 0.38, 0), Vector3(0.1, 0.04, 0.1), "brass", true)
		"cash_trolley":
			for y in [0.25, 0.8]:
				_p(o, Vector3(0, y, 0), Vector3(1.0, 0.04, 0.6), "steel")
			for x in [-0.48, 0.48]:
				for z in [-0.28, 0.28]:
					_p(o, Vector3(x, 0.5, z), Vector3(0.03, 0.9, 0.03), "steel")
					_p(o, Vector3(x, 0.05, z), Vector3(0.08, 0.1, 0.08), "dark")
			_p(o, Vector3(-0.52, 1.05, 0), Vector3(0.03, 0.03, 0.6), "steel")  # the handle
			for i in 6:
				_p(o, Vector3(-0.35 + 0.14 * i, 0.89, 0.12 * (i % 2) - 0.05), Vector3(0.12, 0.14, 0.2), "green", true)
			for i in 3:
				_c(o, Vector3(-0.3 + 0.3 * i, 0.27, 0), 0.13, 0.1, 0.3, "hessian", true)
		"money_pallet":
			_p(o, Vector3(0, 0.07, 0), Vector3(1.2, 0.14, 1.0), "oak")
			_p(o, Vector3(0, 0.55, 0), Vector3(1.1, 0.82, 0.9), "green")
			for k in 4:
				_p(o, Vector3(0, 0.25 + k * 0.2, 0), Vector3(1.12, 0.03, 0.92), "enamel")  # the bands
			_p(o, Vector3(0.3, 0.6, 0.462), Vector3(0.3, 0.2, 0.01), "red", true)  # the tag
		"supervisor_desk":
			_p(o, Vector3(0, 0.25, -0.2), Vector3(1.8, 0.5, 0.9), "oak")
			_p(o, Vector3(0, 0.52, -0.2), Vector3(1.6, 0.04, 0.8), "oak")
			_p(o, Vector3(0, 0.75, -0.55), Vector3(1.8, 0.5, 0.2), "wood")  # a raised front
			_p(o, Vector3(0.4, 0.8, -0.2), Vector3(0.5, 0.34, 0.04), "dark", true)
			_p(o, Vector3(0.4, 0.8, -0.18), Vector3(0.44, 0.28, 0.01), "screen", true)
			_p(o, Vector3(-0.4, 0.56, -0.1), Vector3(0.4, 0.04, 0.3), "paper", true)
			_p(o, Vector3(-0.7, 1.04, -0.55), Vector3(0.12, 0.08, 0.12), "brass", true)  # a bell
			_p(o, Vector3(0, 0.45, 0.45), Vector3(0.46, 0.07, 0.44), "dark")  # a high stool
			_p(o, Vector3(0, 0.22, 0.45), Vector3(0.05, 0.44, 0.05), "steel")
		"trade_pod":
			for zi in [-1, 1]:
				for xi in [-1, 1]:
					var c := Vector3(xi * 0.8, 0, zi * 0.38)
					var tilt := float(zi)
					_p(o, c + Vector3(0, 0.74, 0), Vector3(1.56, 0.05, 0.74), "oak")
					_p(o, c + Vector3(xi * 0.74, 0.36, 0), Vector3(0.05, 0.72, 0.7), "steel")
					for m in 3:  # three screens each
						var b := Basis(Vector3.UP, (m - 1) * -0.25 * tilt)
						var mx := c.x + (m - 1) * 0.42
						_p(o, Vector3(mx, 0.98, c.z * 0.3), Vector3(0.38, 0.26, 0.03), "dark", true, b)
						_p(o, Vector3(mx, 0.98, c.z * 0.3 + tilt * 0.017), Vector3(0.34, 0.22, 0.005), "screen" if (m + xi + 3) % 3 else "amber", true, b)
					_p(o, c + Vector3(-0.2, 0.78, tilt * 0.12), Vector3(0.44, 0.02, 0.14), "dark", true)  # keyboard
					_p(o, c + Vector3(0.45, 0.79, tilt * 0.15), Vector3(0.18, 0.05, 0.14), "dark", true)  # phone
					_p(o, c + Vector3(-0.6, 0.79, tilt * 0.2), Vector3(0.22, 0.05 + 0.03 * ((xi + zi + 2) % 3), 0.3), "paper", true)
					_p(o, c + Vector3(0.65, 0.81, tilt * 0.25), Vector3(0.08, 0.1, 0.08), ["red", "enamel", "blue", "ochre"][(xi + 1) + (zi + 1) / 2], true)
					var cz := tilt * 1.15
					_p(o, Vector3(c.x, 0.46, cz), Vector3(0.46, 0.07, 0.44), "dark")
					_p(o, Vector3(c.x, 0.74, cz + tilt * 0.2), Vector3(0.44, 0.5, 0.06), "dark")
					_p(o, Vector3(c.x, 0.22, cz), Vector3(0.06, 0.44, 0.06), "steel")
			_p(o, Vector3(0, 0.95, 0), Vector3(3.2, 0.4, 0.04), "steel")  # the spine between
			_p(o, Vector3(0, 1.12, 0), Vector3(3.0, 0.06, 0.08), "amber", true)  # a ticker strip on it
		"trade_row":  # two traders side by side, three screens each, chairs at +z
			for xi in [-1, 1]:
				var c := Vector3(xi * 0.8, 0, -0.45)
				_p(o, c + Vector3(0, 0.74, 0), Vector3(1.56, 0.05, 0.76), "oak")
				_p(o, c + Vector3(xi * 0.74, 0.36, 0), Vector3(0.05, 0.72, 0.72), "steel")
				for m in 3:
					var b := Basis(Vector3.UP, (m - 1) * 0.25)
					_p(o, Vector3(c.x + (m - 1) * 0.42, 0.98, -0.65), Vector3(0.38, 0.26, 0.03), "dark", true, b)
					_p(o, Vector3(c.x + (m - 1) * 0.42, 0.98, -0.633), Vector3(0.34, 0.22, 0.005), "screen" if (m + xi + 3) % 3 else "amber", true, b)
				_p(o, c + Vector3(-0.2, 0.78, 0.12), Vector3(0.44, 0.02, 0.14), "dark", true)
				_p(o, c + Vector3(0.45, 0.79, 0.15), Vector3(0.18, 0.05, 0.14), "dark", true)
				_p(o, c + Vector3(-0.6, 0.79, 0.2), Vector3(0.22, 0.06, 0.3), "paper", true)
				_p(o, c + Vector3(0.65, 0.81, 0.25), Vector3(0.08, 0.1, 0.08), "red" if xi < 0 else "enamel", true)
				_p(o, Vector3(c.x, 0.46, 0.5), Vector3(0.46, 0.07, 0.44), "dark")
				_p(o, Vector3(c.x, 0.74, 0.7), Vector3(0.44, 0.5, 0.06), "dark")
				_p(o, Vector3(c.x, 0.22, 0.5), Vector3(0.06, 0.44, 0.06), "steel")
			_p(o, Vector3(0, 1.0, -0.84), Vector3(3.2, 0.5, 0.03), "steel")  # the screen at the back
			_p(o, Vector3(0, 1.2, -0.83), Vector3(3.0, 0.06, 0.02), "amber", true)  # its ticker
		"leather_chair":
			_p(o, Vector3(0, 0.24, 0.03), Vector3(0.84, 0.46, 0.76), "red")
			_p(o, Vector3(0, 0.66, -0.3), Vector3(0.84, 0.6, 0.2), "red")
			for x in [-0.36, 0.36]:
				_p(o, Vector3(x, 0.56, 0.02), Vector3(0.14, 0.24, 0.76), "red")
			_p(o, Vector3(0, 0.48, 0.08), Vector3(0.58, 0.05, 0.56), "dark")
		"globe_stand":
			_c(o, Vector3.ZERO, 0.28, 0.06, 0.08, "wood")
			_c(o, Vector3(0, 0.08, 0), 0.04, 0.04, 0.55, "wood")
			_c(o, Vector3(0, 0.6, 0), 0.32, 0.32, 0.04, "brass")
			_c(o, Vector3(0, 0.62, 0), 0.24, 0.3, 0.18, "blue")
			_c(o, Vector3(0, 0.8, 0), 0.3, 0.2, 0.16, "blue")
			_p(o, Vector3(0.05, 0.76, 0.2), Vector3(0.2, 0.14, 0.12), "green", true)
			_c(o, Vector3(0, 0.96, 0), 0.03, 0.03, 0.1, "brass")
		"drinks_cabinet":
			_p(o, Vector3(0, 0.45, 0), Vector3(1.3, 0.9, 0.5), "wood")
			_p(o, Vector3(0, 0.92, 0), Vector3(1.34, 0.04, 0.5), "brass")
			_p(o, Vector3(0, 1.3, -0.15), Vector3(1.3, 0.76, 0.2), "wood")
			for i in 5:
				_p(o, Vector3(-0.5 + i * 0.25, 1.06, 0.05), Vector3(0.08, 0.24, 0.08), ["green", "amber", "red", "amber", "green"][i], true)
			for i in 3:
				_p(o, Vector3(-0.3 + i * 0.3, 0.99, 0.17), Vector3(0.07, 0.1, 0.07), "enamel", true)  # glasses
		"trophy_case":
			_p(o, Vector3(0, 0.45, 0), Vector3(1.4, 0.9, 0.5), "wood")
			_p(o, Vector3(0, 1.4, -0.22), Vector3(1.4, 1.0, 0.04), "wood")
			for y in [1.2, 1.6]:
				_p(o, Vector3(0, y, 0), Vector3(1.3, 0.03, 0.44), "wood")
			for i in 4:
				_p(o, Vector3(-0.45 + 0.3 * i, 0.98 + 0.4 * (i % 2), 0), Vector3(0.12, 0.16, 0.12), "brass", true)
				_p(o, Vector3(-0.45 + 0.3 * i, 1.1 + 0.4 * (i % 2), 0), Vector3(0.18, 0.08, 0.06), "brass", true)
			_p(o, Vector3(0, 1.88, 0), Vector3(1.4, 0.04, 0.5), "brass")
		"serving_counter":
			_p(o, Vector3(0, 0.45, 0), Vector3(3.0, 0.9, 0.85), "steel")
			_p(o, Vector3(0, 0.92, 0), Vector3(3.0, 0.04, 0.85), "steel")
			for i in 4:  # the food wells
				_p(o, Vector3(-1.1 + i * 0.73, 0.945, -0.1), Vector3(0.6, 0.02, 0.45), ["orange", "green", "ochre", "red"][i])
			_p(o, Vector3(0, 1.18, -0.1), Vector3(3.0, 0.03, 0.55), "sheet")  # the sneeze guard
			for x in [-1.45, 1.45]:
				_p(o, Vector3(x, 1.05, -0.1), Vector3(0.03, 0.26, 0.03), "steel")
			for i in 3:
				_p(o, Vector3(-1.2 + i * 0.12, 0.95 + i * 0.02, 0.28), Vector3(0.36, 0.02, 0.26), "red", true)  # trays
		"canteen_set":
			_p(o, Vector3(0, 0.73, 0), Vector3(1.6, 0.05, 0.85), "enamel")
			_p(o, Vector3(0, 0.36, 0), Vector3(0.08, 0.72, 0.08), "steel")
			_p(o, Vector3(0, 0.02, 0), Vector3(0.7, 0.04, 0.5), "steel")
			for x in [-0.45, 0.45]:
				for z in [-0.7, 0.7]:
					_p(o, Vector3(x, 0.44, z), Vector3(0.42, 0.06, 0.4), "orange")
					_p(o, Vector3(x, 0.7, z + signf(z) * 0.18), Vector3(0.42, 0.44, 0.05), "orange")
					_p(o, Vector3(x, 0.21, z), Vector3(0.05, 0.42, 0.05), "steel")
			_p(o, Vector3(-0.3, 0.77, 0.15), Vector3(0.36, 0.02, 0.26), "red", true)  # a tray
			_p(o, Vector3(0.35, 0.8, -0.1), Vector3(0.08, 0.09, 0.08), "enamel", true)
			_p(o, Vector3(0.1, 0.82, 0.0), Vector3(0.06, 0.14, 0.06), "red", true)  # the ketchup
		"lounge_set":
			for z in [-0.8, 0.8]:
				var col := "plum" if z < 0.0 else "red"
				_p(o, Vector3(0, 0.22, z), Vector3(1.8, 0.44, 0.6), col)
				_p(o, Vector3(0, 0.62, z + signf(z) * 0.24), Vector3(1.8, 0.4, 0.12), col)
			_p(o, Vector3(0, 0.38, 0), Vector3(1.0, 0.05, 0.6), "wood")
			_p(o, Vector3(0, 0.18, 0), Vector3(0.9, 0.35, 0.5), "wood")
			_p(o, Vector3(0.2, 0.43, 0), Vector3(0.3, 0.04, 0.22), "paper", true)
			_p(o, Vector3(-0.25, 0.47, 0.05), Vector3(0.1, 0.12, 0.1), "green", true)
		"meeting_table":
			_p(o, Vector3(0, 0.74, 0), Vector3(1.6, 0.05, 1.0), "oak")
			_p(o, Vector3(0, 0.37, 0), Vector3(0.6, 0.72, 0.3), "steel")
			for x in [-0.45, 0.45]:
				for z in [-0.8, 0.8]:
					_p(o, Vector3(x, 0.46, z), Vector3(0.46, 0.07, 0.44), "blue")
					_p(o, Vector3(x, 0.74, z + signf(z) * 0.2), Vector3(0.44, 0.5, 0.06), "blue")
					_p(o, Vector3(x, 0.22, z), Vector3(0.06, 0.44, 0.06), "dark")
			_p(o, Vector3(-0.3, 0.78, 0.1), Vector3(0.4, 0.03, 0.3), "paper", true)
			_p(o, Vector3(0.4, 0.81, -0.2), Vector3(0.08, 0.1, 0.08), "enamel", true)
		"parcel_cage":
			_p(o, Vector3(0, 0.05, 0), Vector3(1.2, 0.1, 0.9), "steel")
			for x in [-0.58, 0.58]:
				for z in [-0.43, 0.43]:
					_p(o, Vector3(x, 0.85, z), Vector3(0.04, 1.7, 0.04), "steel")
			for y in [0.6, 1.2, 1.68]:
				for z in [-0.43, 0.43]:
					_p(o, Vector3(0, y, z), Vector3(1.2, 0.03, 0.03), "steel")
			for i in 5:
				_p(o, Vector3(-0.3 + 0.3 * (i % 3), 0.3 + 0.4 * floori(i / 3.0), 0.0), Vector3(0.36, 0.36, 0.5), "card")
		"workbench":
			_p(o, Vector3(0, 0.88, 0), Vector3(2.0, 0.06, 0.8), "oak")
			for x in [-0.92, 0.92]:
				_p(o, Vector3(x, 0.44, 0), Vector3(0.08, 0.86, 0.72), "steel")
			_p(o, Vector3(0, 0.3, 0), Vector3(1.8, 0.03, 0.7), "steel")
			_p(o, Vector3(-0.6, 0.98, 0.1), Vector3(0.3, 0.14, 0.2), "red", true)  # a toolbox
			_p(o, Vector3(0.3, 0.93, -0.1), Vector3(0.5, 0.04, 0.06), "steel", true)
			_p(o, Vector3(0.7, 1.0, 0), Vector3(0.18, 0.18, 0.18), "orange", true)  # a vice
			_c(o, Vector3(0.0, 0.32, 0.1), 0.15, 0.15, 0.3, "blue", true)  # a paint tin
		"server_cab":
			_p(o, Vector3(0, 1.0, 0), Vector3(0.7, 2.0, 1.0), "dark")
			for k in 7:
				_p(o, Vector3(-0.1, 0.4 + k * 0.22, 0.505), Vector3(0.5, 0.16, 0.01), "steel")
				_p(o, Vector3(0.2, 0.4 + k * 0.22, 0.512), Vector3(0.04, 0.03, 0.01), "screen" if k % 3 else "amber", true)
		"display_plinth":
			_p(o, Vector3(0, 0.5, 0), Vector3(0.6, 1.0, 0.6), "marble")
			_p(o, Vector3(0, 1.02, 0), Vector3(0.7, 0.04, 0.7), "brass")
			_p(o, Vector3(0, 1.12, 0), Vector3(0.3, 0.16, 0.3), ["brass", "plum", "green"][variant % 3], true)  # an urn, a coin, a bowl
		"rug_border":
			_p(o, Vector3(0, 0.004, 0), Vector3(4.0, 0.008, 3.0), "red")
			_p(o, Vector3(0, 0.01, 0), Vector3(3.7, 0.006, 2.7), "ochre")
			_p(o, Vector3(0, 0.014, 0), Vector3(3.5, 0.006, 2.5), "blue")
			_p(o, Vector3(0, 0.018, 0), Vector3(3.0, 0.006, 2.0), "red")
			_p(o, Vector3(0, 0.022, 0), Vector3(1.0, 0.004, 0.7), "ochre")
		"quote_board":  # hangs from the ceiling (y 0 down): a board of prices, lit both sides
			for x in [-1.6, 1.6]:
				_p(o, Vector3(x, -0.17, 0), Vector3(0.03, 0.34, 0.03), "steel")
			_p(o, Vector3(0, -0.8, 0), Vector3(4.0, 0.92, 0.12), "dark")
			for row in 4:
				for col in 6:
					var key: String = "amber" if (row + col) % 3 else ("green" if col % 2 else "red")
					_p(o, Vector3(-1.6 + col * 0.64, -0.5 - row * 0.2, 0.065), Vector3(0.5, 0.12, 0.01), key, true)
					_p(o, Vector3(-1.6 + col * 0.64, -0.5 - row * 0.2, -0.065), Vector3(0.5, 0.12, 0.01), key, true)
		"pipe_run":  # under the ceiling (y 0 down), along x
			for k in 3:
				_c(o, Vector3(-3.0, -0.18 - k * 0.12, -0.15 + k * 0.15), 0.05 + 0.02 * k, 0.05 + 0.02 * k, 6.0, ["rust", "steel", "red"][k], false,
					Basis(Vector3.BACK, -PI / 2))
			for x in [-2.5, 0.0, 2.5]:
				_p(o, Vector3(x, -0.2, 0), Vector3(0.05, 0.4, 0.05), "dark", true)
				_p(o, Vector3(x, -0.42, 0), Vector3(0.05, 0.04, 0.5), "dark", true)
		"pair_screens":  # three screens a trader on GBFurniture's desk_pair, and the clutter
			for side in [-1.0, 1.0]:
				for m in 3:
					var b := Basis(Vector3.UP, (PI if side > 0.0 else 0.0) + (m - 1) * 0.25)
					_p(o, Vector3((m - 1) * 0.42, 1.0, side * 0.8), Vector3(0.38, 0.26, 0.03), "dark", true, b)
					_p(o, Vector3((m - 1) * 0.42, 1.0, side * 0.8 - side * 0.017), Vector3(0.34, 0.22, 0.005), "screen" if m != 1 else "amber", true, b)
				_p(o, Vector3(-0.55, 0.8, side * 0.3), Vector3(0.24, 0.06, 0.3), "paper", true)
				_p(o, Vector3(0.6, 0.81, side * 0.3), Vector3(0.08, 0.1, 0.08), "red" if side > 0.0 else "blue", true)
		"president_dress":  # over the PresidentDesk box (1.8 x 0.8 x 0.9), within its footprint
			_p(o, Vector3(0, 0.805, 0), Vector3(1.8, 0.012, 0.9), "wood")
			_p(o, Vector3(0, 0.813, 0), Vector3(1.5, 0.006, 0.66), "green")  # the leather top
			for x in [-0.86, 0.86]:
				_p(o, Vector3(x, 0.4, 0), Vector3(0.08, 0.8, 0.91), "brass")  # the pilasters
			_p(o, Vector3(0, 0.4, 0.452), Vector3(1.0, 0.5, 0.01), "wood")  # a panel on the front
			_p(o, Vector3(-0.65, 0.83, -0.25), Vector3(0.14, 0.03, 0.14), "brass", true)
			_p(o, Vector3(-0.65, 0.96, -0.25), Vector3(0.03, 0.26, 0.03), "brass", true)
			_p(o, Vector3(-0.65, 1.1, -0.18), Vector3(0.36, 0.1, 0.16), "green", true)  # the green lamp
			_p(o, Vector3(-0.65, 1.05, -0.18), Vector3(0.3, 0.02, 0.1), "lamp", true)
			_p(o, Vector3(-0.15, 0.83, -0.25), Vector3(0.36, 0.05, 0.18), "brass", true)  # the inkstand
			_p(o, Vector3(-0.2, 0.86, -0.25), Vector3(0.05, 0.08, 0.05), "dark", true)
			_p(o, Vector3(-0.3, 0.825, 0.12), Vector3(0.5, 0.01, 0.36), "plum", true)  # the blotter
			_p(o, Vector3(0.0, 0.84, 0.3), Vector3(0.34, 0.05, 0.03), "brass", true)  # the nameplate
		"menu_board":  # on a wall, high up
			_p(o, Vector3(0, 2.0, 0.02), Vector3(1.6, 0.9, 0.04), "dark")
			_p(o, Vector3(0, 2.36, 0.045), Vector3(1.2, 0.1, 0.005), "ochre")
			for k in 5:
				_p(o, Vector3(-0.3, 2.2 - k * 0.12, 0.045), Vector3(0.8, 0.04, 0.005), "enamel", true)
				_p(o, Vector3(0.55, 2.2 - k * 0.12, 0.045), Vector3(0.2, 0.04, 0.005), "ochre", true)


static func _art_disc(o: Array, x: float, y: float, z: float, radius: float, mat: String) -> void:
	_c(o, Vector3(x, y, z), radius, radius, 0.004, mat, false, Basis(Vector3.RIGHT, PI / 2))


static func _p(o: Array, c: Vector3, s: Vector3, mat: String, small := false, basis := Basis.IDENTITY) -> void:
	o.append([c, s, mat, small, basis])


## A cylinder standing on `base`: radius r0 at the bottom, r1 at the top.
static func _c(o: Array, base: Vector3, r0: float, r1: float, height: float, mat: String, small := false, basis := Basis.IDENTITY) -> void:
	o.append([base, Vector3(r0, height, r1), mat, small, basis, "cyl"])
