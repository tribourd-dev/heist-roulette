class_name GBFurniture
extends RefCounted
## The Grand Bank's furniture kit (stage 5, #355): each kind of furniture as a
## footprint and a list of placeholder boxes in a small shared palette, so the
## batcher merges a district's furniture into a few meshes per material.
## GBDressing places them (its ITEMS table) and builds their colliders.
##
## A kind's local space: the origin is the middle of its footprint on the floor,
## +z is its front (the side you use it from), -z its back (against a wall).
## pieces(kind) returns [centre, size, material key, small, basis]. Every piece
## batches with its district (no node of its own); `small` only marks the
## clutter (a mug, a phone, a monitor) for whoever reads the table. Pure data:
## no nodes here.

## A kind's footprint (x along it, y its height, z its depth) and whether it is
## solid (a collider of that box). Visual-only kinds are thin, high or flat
## (Arch's rule: nothing a player could walk into without a collider).
const KINDS := {
	"desk": {"size": Vector3(1.6, 0.78, 1.4), "solid": true},
	"cash_workbench": {"size": Vector3(1.6, 0.78, 1.4), "solid": true},
	"desk_pair": {"size": Vector3(1.6, 0.78, 2.6), "solid": true},
	"loan_desk": {"size": Vector3(1.6, 0.78, 1.5), "solid": true},
	"exec_desk": {"size": Vector3(2.0, 0.8, 1.6), "solid": true},
	"console": {"size": Vector3(2.6, 0.9, 1.2), "solid": true},
	"counter": {"size": Vector3(2.0, 1.05, 0.7), "solid": true},
	"kitchen": {"size": Vector3(2.0, 0.92, 0.7), "solid": true},
	"bar": {"size": Vector3(2.4, 1.1, 0.8), "solid": true},
	"sideboard": {"size": Vector3(2.0, 0.9, 0.5), "solid": true},
	"shelf_parcels": {"size": Vector3(2.0, 2.0, 0.55), "solid": true},
	"shelf_stock": {"size": Vector3(2.0, 2.0, 0.55), "solid": true},
	"shelf_ledgers": {"size": Vector3(2.0, 2.0, 0.55), "solid": true},
	"bookcase": {"size": Vector3(2.0, 2.1, 0.45), "solid": true},
	"filing": {"size": Vector3(0.5, 1.3, 0.62), "solid": true},
	"filing_row": {"size": Vector3(2.0, 1.3, 0.62), "solid": true},
	"lockers": {"size": Vector3(2.0, 1.9, 0.5), "solid": true},
	"bench": {"size": Vector3(1.8, 0.45, 0.42), "solid": true},
	"sofa": {"size": Vector3(2.0, 0.85, 0.85), "solid": true},
	"armchair_pair": {"size": Vector3(2.2, 0.85, 2.2), "solid": true},
	"coffee_table": {"size": Vector3(1.1, 0.42, 0.6), "solid": true},
	"cafe_set": {"size": Vector3(1.8, 0.78, 0.9), "solid": true},
	"canteen_table": {"size": Vector3(2.0, 0.76, 1.9), "solid": true},
	"dining_table": {"size": Vector3(1.9, 0.78, 6.0), "solid": true},
	"chair": {"size": Vector3(0.5, 0.95, 0.5), "solid": true},
	"reading_table": {"size": Vector3(2.0, 0.78, 1.1), "solid": true},
	"sorting_table": {"size": Vector3(2.0, 0.9, 1.0), "solid": true},
	"map_drawers": {"size": Vector3(1.6, 0.95, 0.8), "solid": true},
	"vending": {"size": Vector3(0.9, 1.9, 0.8), "solid": true},
	"rack_row": {"size": Vector3(2.4, 2.0, 0.9), "solid": true},
	"switchboard": {"size": Vector3(2.0, 2.0, 0.5), "solid": true},
	"boiler": {"size": Vector3(2.4, 2.8, 2.4), "solid": true},
	"generator": {"size": Vector3(2.2, 1.4, 1.2), "solid": true},
	"pump": {"size": Vector3(1.4, 1.1, 0.9), "solid": true},
	"pallet_stack": {"size": Vector3(1.2, 1.1, 1.0), "solid": true},
	"crates": {"size": Vector3(1.0, 1.0, 1.0), "solid": true},
	"sacks": {"size": Vector3(1.4, 0.7, 0.9), "solid": true},
	"stepladder": {"size": Vector3(0.6, 1.8, 0.7), "solid": true},
	"sawhorses": {"size": Vector3(1.8, 0.8, 0.6), "solid": true},
	"cash_cage": {"size": Vector3(2.4, 2.2, 1.4), "solid": true},
	"booth": {"size": Vector3(1.4, 2.1, 1.3), "solid": true},
	"display_case": {"size": Vector3(0.8, 1.2, 0.8), "solid": true},
	"coat_rail": {"size": Vector3(2.0, 1.8, 0.5), "solid": true},
	"washer": {"size": Vector3(0.65, 0.9, 0.65), "solid": true},
	# The boardroom's chairs round the table that's already there (GBGags): two rows of colliders.
	"grand_table_chairs": {"size": Vector3(2.6, 0.95, 4.4), "solid": true,
		"colliders": [[Vector3(-1.05, 0.48, 0), Vector3(0.5, 0.95, 3.3)], [Vector3(1.05, 0.48, 0), Vector3(0.5, 0.95, 3.3)]]},
	# Visual only: on a wall, overhead or flat on the floor.
	"monitor_wall": {"size": Vector3(4.8, 1.5, 0.12), "solid": false, "y": 1.25},
	"ticker": {"size": Vector3(3.6, 0.55, 0.1), "solid": false, "y": 2.45},
	"portrait": {"size": Vector3(1.0, 1.3, 0.07), "solid": false, "y": 1.35},
	"dartboard": {"size": Vector3(0.6, 0.6, 0.06), "solid": false, "y": 1.45},
	"noticeboard": {"size": Vector3(1.4, 0.9, 0.04), "solid": false, "y": 1.3},
	"key_cabinet": {"size": Vector3(0.9, 1.0, 0.12), "solid": false, "y": 1.2},
	"hose_reel": {"size": Vector3(0.7, 0.7, 0.18), "solid": false, "y": 1.1},
	"plastic_sheet": {"size": Vector3(3.0, 2.6, 0.02), "solid": false, "y": 0.6},
	"pipes": {"size": Vector3(8.0, 0.5, 0.6), "solid": false, "y": 2.85},
	"rug": {"size": Vector3(3.0, 0.02, 2.0), "solid": false},
	"pallet": {"size": Vector3(1.2, 0.14, 1.0), "solid": false},
	"drop_cloth": {"size": Vector3(3.0, 0.02, 2.2), "solid": false},
}

## The palette: material key -> [colour, roughness, metallic, emission]. Shared
## across the map (Arch.mat caches by value), so each key is one batch per area.
const PALETTE := {
	"wood": [Color("#563827"), 0.52, 0.0, 0.0],  # GBLandmarks.WALNUT: batches with the teller stations
	"oak": [Color(0.62, 0.45, 0.28), 0.6, 0.0, 0.0],
	"steel": [Color(0.52, 0.54, 0.57), 0.45, 0.5, 0.0],
	"dark": [Color(0.13, 0.13, 0.14), 0.6, 0.0, 0.0],
	"brass": [Color("#d4a454"), 0.4, 0.17, 0.0],  # GBLandmarks.trim_brass()
	"screen": [Color(0.38, 0.78, 0.66), 0.3, 0.0, 1.6],
	"amber": [Color(1.0, 0.66, 0.2), 0.3, 0.0, 1.4],
	"card": [Color(0.62, 0.47, 0.3), 0.95, 0.0, 0.0],
	"enamel": [Color(0.88, 0.88, 0.84), 0.4, 0.0, 0.0],
	"red": [Color(0.55, 0.13, 0.11), 0.7, 0.0, 0.0],
	"green": [Color(0.18, 0.36, 0.26), 0.75, 0.0, 0.0],
	"blue": [Color(0.2, 0.28, 0.5), 0.75, 0.0, 0.0],
	"plum": [Color(0.4, 0.13, 0.33), 0.8, 0.0, 0.0],
	"ochre": [Color(0.78, 0.6, 0.2), 0.7, 0.0, 0.0],
	"orange": [Color(0.86, 0.46, 0.14), 0.6, 0.0, 0.0],
	"rust": [Color(0.46, 0.24, 0.14), 0.85, 0.3, 0.0],
}
## Keys the pieces use that share another's material: every material is a batch
## per district in sight, so the palette stays small.
const ALIAS := {"felt": "green", "cork": "oak", "lamp": "amber", "hessian": "card", "sheet": "enamel", "paper": "enamel"}

## The accent (upholstery, locker doors) by district: the colour bands' hue.
const ACCENT := {"D2": "red", "D3": "green", "D4": "green", "D5": "blue", "D6": "blue", "D7": "orange", "D8": "red",
	"D9": "plum", "D11": "ochre", "D12": "blue", "D13": "rust"}


static var _mats := {}


static func material(key: String) -> StandardMaterial3D:
	key = ALIAS.get(key, key)
	if not _mats.has(key):
		var p: Array = PALETTE[key]
		_mats[key] = Arch.mat(p[0], p[1], p[2], p[3])
	return _mats[key]


static var _local := {}


## `kind`'s triangles in its own space, by material key: {key: [verts, normals]}
## (mirrored in x, with its faces still the right way out, for a mirrored
## layout). Built once per kind, accent and mirror; a placement only turns and
## moves the arrays (GBDressing._furnish).
static func local_mesh(kind: String, accent: String, mirrored: bool) -> Dictionary:
	var key := "%s|%s|%s" % [kind, accent, mirrored]
	if not _local.has(key):
		var bufs := {}
		for pc: Array in pieces(kind, accent):
			var mat: String = ALIAS.get(pc[2], pc[2])
			if not bufs.has(mat):
				bufs[mat] = Arch.Buf.new(mirrored)
			(bufs[mat] as Arch.Buf).box(pc[0], pc[1], pc[4])
		var out := {}
		for mat: String in bufs:
			out[mat] = [(bufs[mat] as Arch.Buf).verts, (bufs[mat] as Arch.Buf).norms]
		_local[key] = out
	return _local[key]


## The footprint of `kind` turned by `yaw_deg` (a multiple of 90): x and z swap
## at a quarter turn. Pure.
static func footprint(kind: String, yaw_deg: float) -> Vector3:
	var s: Vector3 = KINDS[kind].size
	return Vector3(s.z, s.y, s.x) if absi(roundi(yaw_deg / 90.0)) % 2 == 1 else s


## The pieces of `kind` in its local space: [centre, size, material, small].
## `accent` is the upholstery's material key. Pure.
static func pieces(kind: String, accent := "blue") -> Array:
	var o: Array = []
	match kind:
		"desk":
			_desk(o, Vector3(0, 0, -0.3), accent)
		"cash_workbench":
			_p(o, Vector3(0, 0.735, -0.3), Vector3(1.6, 0.05, 0.8), "oak")
			for side: float in [-1.0, 1.0]:
				_p(o, Vector3(side * 0.65, 0.365, -0.3), Vector3(0.17, 0.73, 0.72), "oak")
				_p(o, Vector3(side * 0.52, 0.798, -0.3), Vector3(0.29, 0.076, 0.21), "green", true)
				_p(o, Vector3(side * 0.52, 0.799, -0.3), Vector3(0.056, 0.079, 0.214), "paper", true)
		"desk_pair":
			_desk(o, Vector3(0, 0, -0.5), accent, true)
			_desk(o, Vector3(0, 0, 0.5), accent, true, true)
			_p(o, Vector3(0, 1.0, 0), Vector3(1.5, 0.45, 0.04), "steel")  # the screen between
		"loan_desk":
			_desk(o, Vector3(0, 0, -0.35), accent)
			_chair(o, Vector3(-0.35, 0, -1.0 + 1.5 / 2.0 + 0.32), accent, true)  # a customer's chair, facing the clerk
		"exec_desk":
			_p(o, Vector3(0, 0.76, -0.25), Vector3(2.0, 0.06, 1.0), "wood")
			for x in [-0.75, 0.75]:
				_p(o, Vector3(x, 0.37, -0.25), Vector3(0.45, 0.74, 0.92), "wood")
			_p(o, Vector3(0, 0.6, -0.72), Vector3(1.1, 0.3, 0.04), "wood")
			_p(o, Vector3(0, 0.795, -0.2), Vector3(0.9, 0.01, 0.55), "felt")
			_p(o, Vector3(-0.6, 0.86, -0.45), Vector3(0.14, 0.14, 0.14), "brass", true)
			_p(o, Vector3(0.5, 0.82, -0.1), Vector3(0.3, 0.04, 0.22), "paper", true)
			# The banker's lamp, the inkstand and the telephone.
			_p(o, Vector3(0.75, 0.81, -0.55), Vector3(0.14, 0.03, 0.14), "brass", true)
			_p(o, Vector3(0.75, 0.95, -0.55), Vector3(0.03, 0.26, 0.03), "brass", true)
			_p(o, Vector3(0.75, 1.08, -0.48), Vector3(0.34, 0.1, 0.16), "green", true)
			_p(o, Vector3(0.75, 1.03, -0.48), Vector3(0.28, 0.02, 0.1), "lamp", true)
			_p(o, Vector3(-0.15, 0.81, -0.55), Vector3(0.3, 0.04, 0.14), "brass", true)
			_p(o, Vector3(-0.2, 0.86, -0.55), Vector3(0.05, 0.06, 0.05), "dark", true)
			_p(o, Vector3(-0.8, 0.83, -0.05), Vector3(0.2, 0.08, 0.16), "dark", true)
			_armchair(o, Vector3(0, 0, -1.25 + 1.6), accent, 0.62, true)
		"console":
			_p(o, Vector3(0, 0.74, -0.15), Vector3(2.6, 0.08, 0.9), "dark")
			_p(o, Vector3(0, 0.36, -0.45), Vector3(2.5, 0.72, 0.3), "steel")
			for x in [-0.85, 0.0, 0.85]:
				_p(o, Vector3(x, 1.0, -0.4), Vector3(0.62, 0.42, 0.06), "dark", true)
				_p(o, Vector3(x, 1.0, -0.365), Vector3(0.54, 0.34, 0.01), "screen", true)
			_p(o, Vector3(0, 0.79, 0.05), Vector3(1.6, 0.03, 0.3), "dark", true)
			_chair(o, Vector3(0, 0, 0.35), accent)
			for x in [-1.1, 0.55]:
				_p(o, Vector3(x, 0.83, -0.05), Vector3(0.08, 0.1, 0.08), "enamel", true)  # mugs
			_p(o, Vector3(0.95, 0.79, -0.25), Vector3(0.3, 0.02, 0.22), "paper", true)  # the log book
		"counter":
			_p(o, Vector3(0, 0.5, 0), Vector3(2.0, 1.0, 0.66), "wood")
			_p(o, Vector3(0, 1.025, 0), Vector3(2.06, 0.05, 0.72), "enamel")
			_p(o, Vector3(0, 0.95, 0.34), Vector3(2.0, 0.04, 0.02), "brass")
			_p(o, Vector3(-0.6, 1.15, 0.0), Vector3(0.3, 0.2, 0.3), "steel", true)  # a till
			_p(o, Vector3(0.5, 1.1, -0.1), Vector3(0.1, 0.1, 0.1), "enamel", true)
			_p(o, Vector3(0.1, 1.06, -0.15), Vector3(0.36, 0.02, 0.36), "brass", true)  # a cake stand
			_p(o, Vector3(0.1, 1.12, -0.15), Vector3(0.26, 0.1, 0.26), "ochre", true)
			_p(o, Vector3(0.8, 1.08, 0.1), Vector3(0.08, 0.06, 0.08), "enamel", true)
		"kitchen":
			_p(o, Vector3(0, 0.44, 0), Vector3(2.0, 0.88, 0.66), "enamel")
			_p(o, Vector3(0, 0.9, 0), Vector3(2.04, 0.04, 0.7), "steel")
			_p(o, Vector3(-0.5, 0.925, 0), Vector3(0.6, 0.01, 0.5), "dark")  # the hob
			_p(o, Vector3(0.55, 0.9, 0), Vector3(0.5, 0.02, 0.4), "dark")  # the sink
			_p(o, Vector3(0.55, 1.1, -0.28), Vector3(0.04, 0.36, 0.04), "steel", true)
			_p(o, Vector3(-0.5, 1.0, 0.05), Vector3(0.28, 0.16, 0.28), "steel", true)  # a pan
			_p(o, Vector3(0.05, 1.02, -0.15), Vector3(0.16, 0.2, 0.14), "red", true)  # the kettle
			_p(o, Vector3(-0.85, 1.0, -0.2), Vector3(0.26, 0.16, 0.16), "enamel", true)  # the toaster
			for i in 3:
				_p(o, Vector3(0.3 + i * 0.1, 0.96, -0.25), Vector3(0.07, 0.09, 0.07), ["blue", "enamel", "ochre"][i], true)
		"bar":
			_p(o, Vector3(0, 0.52, 0.1), Vector3(2.4, 1.04, 0.5), "wood")
			_p(o, Vector3(0, 1.07, 0.15), Vector3(2.5, 0.06, 0.6), "enamel")
			_p(o, Vector3(0, 0.12, 0.38), Vector3(2.4, 0.04, 0.04), "brass")
			_p(o, Vector3(0, 1.3, -0.3), Vector3(2.2, 0.03, 0.2), "wood")  # the bottle shelf
			for i in 6:
				_p(o, Vector3(-0.9 + i * 0.36, 1.43, -0.3), Vector3(0.08, 0.24, 0.08), "green" if i % 2 == 0 else "amber", true)
		"sideboard":
			_p(o, Vector3(0, 0.43, 0), Vector3(2.0, 0.86, 0.5), "wood")
			_p(o, Vector3(0, 0.88, 0), Vector3(2.04, 0.04, 0.52), "brass")
			_p(o, Vector3(-0.5, 1.0, 0), Vector3(0.16, 0.2, 0.16), "brass", true)
			_p(o, Vector3(0.45, 0.98, 0), Vector3(0.5, 0.16, 0.3), "enamel", true)
		"shelf_parcels", "shelf_stock", "shelf_ledgers":
			_shelf(o, kind)
		"bookcase":
			_p(o, Vector3(0, 1.05, -0.02), Vector3(2.0, 2.1, 0.41), "wood")
			for row in 4:
				var y := 0.32 + row * 0.47
				for i in 9:
					var h := 0.26 + 0.03 * float((i * 7 + row * 3) % 3)
					_p(o, Vector3(-0.85 + i * 0.21, y + h / 2.0 + 0.02, 0.19), Vector3(0.18, h, 0.03), ["red", "green", "blue", "ochre"][(i + row) % 4])
		"filing":
			_filing(o, Vector3.ZERO)
		"filing_row":
			for x in [-0.75, -0.25, 0.25, 0.75]:
				_filing(o, Vector3(x, 0, 0))
		"lockers":
			_p(o, Vector3(0, 0.95, -0.02), Vector3(2.0, 1.9, 0.46), "steel")
			for i in 5:
				_p(o, Vector3(-0.8 + i * 0.4, 1.0, 0.215), Vector3(0.36, 1.7, 0.02), accent)
				for k in 3:
					_p(o, Vector3(-0.8 + i * 0.4, 1.55 + k * 0.05, 0.227), Vector3(0.24, 0.02, 0.01), "dark")
				_p(o, Vector3(-0.66 + i * 0.4, 1.0, 0.235), Vector3(0.03, 0.12, 0.02), "dark", true)
			_p(o, Vector3(-0.5, 2.0, 0), Vector3(0.5, 0.2, 0.3), "hessian", true)  # a holdall on top
			_p(o, Vector3(0.45, 1.98, -0.05), Vector3(0.3, 0.16, 0.26), "card", true)
		"bench":
			_p(o, Vector3(0, 0.42, 0), Vector3(1.8, 0.06, 0.42), "oak")
			for x in [-0.75, 0.75]:
				_p(o, Vector3(x, 0.2, 0), Vector3(0.08, 0.4, 0.36), "steel")
		"sofa":
			_p(o, Vector3(0, 0.22, 0.04), Vector3(2.0, 0.44, 0.77), accent)
			_p(o, Vector3(0, 0.62, -0.32), Vector3(2.0, 0.46, 0.2), accent)
			for x in [-0.92, 0.92]:
				_p(o, Vector3(x, 0.5, 0.02), Vector3(0.16, 0.28, 0.8), accent)
			_p(o, Vector3(0, 0.45, 0.06), Vector3(1.66, 0.04, 0.62), "dark")
		"armchair_pair":
			_armchair(o, Vector3(-0.68, 0, -0.65), accent, 0.0)
			_armchair(o, Vector3(0.68, 0, 0.65), accent, 180.0)
			_p(o, Vector3(0.0, 0.25, 0.0), Vector3(0.6, 0.5, 0.6), "wood")  # a side table between
			_p(o, Vector3(0.0, 0.62, 0.0), Vector3(0.12, 0.24, 0.12), "brass", true)
		"coffee_table":
			_p(o, Vector3(0, 0.38, 0), Vector3(1.1, 0.06, 0.6), "wood")
			for x in [-0.48, 0.48]:
				for z in [-0.24, 0.24]:
					_p(o, Vector3(x, 0.17, z), Vector3(0.06, 0.34, 0.06), "wood")
			_p(o, Vector3(0.2, 0.43, 0), Vector3(0.3, 0.04, 0.22), "paper", true)
			_p(o, Vector3(-0.3, 0.45, 0.1), Vector3(0.08, 0.08, 0.08), "enamel", true)  # a cup
			_p(o, Vector3(-0.25, 0.42, -0.12), Vector3(0.26, 0.02, 0.2), "red", true)  # a magazine
		"cafe_set":
			_round_table(o, Vector3.ZERO, 0.42)
			_chair(o, Vector3(-0.68, 0, 0), accent, false, 90.0)
			_chair(o, Vector3(0.68, 0, 0), accent, false, -90.0)
			_p(o, Vector3(0.1, 0.8, 0.05), Vector3(0.09, 0.1, 0.09), "enamel", true)
		"canteen_table":
			_p(o, Vector3(0, 0.73, 0), Vector3(2.0, 0.05, 0.85), "enamel")
			for x in [-0.85, 0.85]:
				_p(o, Vector3(x, 0.36, 0), Vector3(0.06, 0.72, 0.7), "steel")
			for z in [-0.78, 0.78]:
				_p(o, Vector3(0, 0.44, z), Vector3(1.9, 0.05, 0.32), accent)
				_p(o, Vector3(0, 0.21, z), Vector3(0.06, 0.42, 0.22), "steel")
			for x in [-0.6, 0.1, 0.7]:
				_p(o, Vector3(x, 0.8, 0.15 if x > 0 else -0.15), Vector3(0.3, 0.03, 0.22), "steel", true)  # trays
				_p(o, Vector3(x + 0.08, 0.86, 0.15 if x > 0 else -0.15), Vector3(0.08, 0.09, 0.08), "enamel", true)
			_p(o, Vector3(-0.2, 0.84, 0.0), Vector3(0.1, 0.18, 0.1), "red", true)  # the sauce
		"dining_table":
			_p(o, Vector3(0, 0.74, 0), Vector3(1.2, 0.06, 5.8), "wood")
			_p(o, Vector3(0, 0.775, 0), Vector3(1.0, 0.01, 5.6), "enamel")  # the cloth
			for z in [-2.6, 2.6]:
				_p(o, Vector3(0, 0.36, z), Vector3(1.0, 0.72, 0.1), "wood")
			for i in 5:
				var z := -2.2 + i * 1.1
				_chair(o, Vector3(-0.78, 0, z), accent, false, 90.0)
				_chair(o, Vector3(0.78, 0, z), accent, false, -90.0)
				for side in [-0.32, 0.32]:
					_p(o, Vector3(side, 0.79, z), Vector3(0.24, 0.02, 0.24), "enamel", true)  # plates
			for z in [-1.1, 1.1]:
				_p(o, Vector3(0, 0.92, z), Vector3(0.08, 0.28, 0.08), "brass", true)  # candlesticks
		"chair":
			_chair(o, Vector3.ZERO, accent)
		"grand_table_chairs":
			# Chairs on both sides of a table that is already there (the boardroom's gag table).
			for z in [-1.4, 0.0, 1.4]:
				_chair(o, Vector3(-1.05, 0, z), accent, false, 90.0)
				_chair(o, Vector3(1.05, 0, z), accent, false, -90.0)
		"reading_table":
			_p(o, Vector3(0, 0.74, 0), Vector3(2.0, 0.06, 1.0), "wood")
			_p(o, Vector3(0, 0.775, 0), Vector3(1.8, 0.01, 0.8), "felt")
			for x in [-0.9, 0.9]:
				_p(o, Vector3(x, 0.36, 0), Vector3(0.08, 0.72, 0.9), "wood")
			for x in [-0.5, 0.5]:
				_p(o, Vector3(x, 0.8, -0.3), Vector3(0.14, 0.04, 0.14), "brass", true)
				_p(o, Vector3(x, 0.98, -0.3), Vector3(0.03, 0.34, 0.03), "brass", true)
				_p(o, Vector3(x, 1.15, -0.22), Vector3(0.3, 0.1, 0.16), "green", true)  # the banker's lamp
				_p(o, Vector3(x, 1.09, -0.22), Vector3(0.24, 0.02, 0.1), "lamp", true)
			_p(o, Vector3(0.1, 0.8, 0.15), Vector3(0.5, 0.05, 0.35), "paper", true)
			for i in 3:
				_p(o, Vector3(-0.7 + i * 0.12, 0.83 + i * 0.06, 0.25), Vector3(0.26, 0.06, 0.34), ["red", "green", "blue"][i], true)  # a pile of ledgers
		"sorting_table":
			_p(o, Vector3(0, 0.87, 0), Vector3(2.0, 0.06, 1.0), "oak")
			for x in [-0.9, 0.9]:
				for z in [-0.42, 0.42]:
					_p(o, Vector3(x, 0.42, z), Vector3(0.06, 0.84, 0.06), "steel")
			_p(o, Vector3(0, 0.25, 0), Vector3(1.8, 0.03, 0.9), "oak")
			for i in 4:
				_p(o, Vector3(-0.7 + i * 0.45, 1.0 + 0.05 * (i % 2), 0.1 * (i % 3) - 0.1), Vector3(0.36, 0.2 + 0.1 * (i % 2), 0.3), "card", true)
			_p(o, Vector3(0.2, 0.34, 0.1), Vector3(0.6, 0.15, 0.5), "hessian")
		"map_drawers":
			_p(o, Vector3(0, 0.46, 0), Vector3(1.6, 0.92, 0.8), "steel")
			for k in 5:
				_p(o, Vector3(0, 0.12 + k * 0.17, 0.405), Vector3(1.5, 0.13, 0.01), "ochre")
				_p(o, Vector3(0, 0.12 + k * 0.17, 0.415), Vector3(0.3, 0.03, 0.02), "brass", true)
			_p(o, Vector3(0, 0.935, 0.0), Vector3(1.2, 0.01, 0.7), "paper")  # a plan, spread out
		"vending":
			_p(o, Vector3(0, 0.95, 0), Vector3(0.9, 1.9, 0.8), accent)
			_p(o, Vector3(-0.1, 1.15, 0.405), Vector3(0.58, 1.2, 0.01), "dark")
			for row in 4:
				_p(o, Vector3(-0.1, 0.7 + row * 0.28, 0.41), Vector3(0.52, 0.04, 0.02), "amber", true)
			_p(o, Vector3(0.32, 1.25, 0.41), Vector3(0.14, 0.4, 0.02), "screen")
			_p(o, Vector3(-0.1, 0.3, 0.41), Vector3(0.5, 0.16, 0.02), "dark")
		"rack_row":
			for i in 4:
				var x := -0.9 + i * 0.6
				_p(o, Vector3(x, 1.0, 0), Vector3(0.58, 2.0, 0.9), "dark")
				for k in 6:
					_p(o, Vector3(x - 0.15, 0.4 + k * 0.26, 0.455), Vector3(0.04, 0.03, 0.01), "screen" if (i + k) % 3 else "amber", true)
					_p(o, Vector3(x, 0.4 + k * 0.26, 0.452), Vector3(0.5, 0.2, 0.01), "steel")
		"switchboard":
			_p(o, Vector3(0, 1.0, -0.05), Vector3(2.0, 2.0, 0.4), "wood")
			_p(o, Vector3(0, 1.45, 0.16), Vector3(1.8, 0.8, 0.02), "dark")
			for row in 4:
				for col in 10:
					_p(o, Vector3(-0.8 + col * 0.18, 1.15 + row * 0.2, 0.175), Vector3(0.04, 0.04, 0.02), "brass", true)
			_p(o, Vector3(0, 0.8, 0.12), Vector3(2.0, 0.06, 0.32), "wood")  # the shelf for the plugs
			for i in 5:
				_p(o, Vector3(-0.6 + i * 0.3, 1.25 - 0.06 * i, 0.19), Vector3(0.02, 0.6, 0.02), "red", true)  # cords
		"boiler":
			_p(o, Vector3(0, 1.3, 0), Vector3(2.0, 2.6, 2.0), "rust")
			_p(o, Vector3(0, 2.66, 0), Vector3(1.6, 0.12, 1.6), "steel")
			_p(o, Vector3(0, 0.08, 0), Vector3(2.3, 0.16, 2.3), "dark")
			_p(o, Vector3(0, 1.6, 1.02), Vector3(0.5, 0.5, 0.05), "dark")  # the firebox door
			_p(o, Vector3(0, 1.6, 1.05), Vector3(0.36, 0.06, 0.02), "amber", true)
			_p(o, Vector3(0.6, 2.3, 1.02), Vector3(0.24, 0.24, 0.04), "enamel", true)  # a gauge
			_p(o, Vector3(0, 3.1, 0), Vector3(0.3, 0.9, 0.3), "steel")  # the flue
		"generator":
			_p(o, Vector3(0, 0.7, 0), Vector3(2.2, 1.2, 1.1), "green")
			_p(o, Vector3(0, 0.06, 0), Vector3(2.3, 0.12, 1.2), "dark")
			_p(o, Vector3(-0.7, 1.35, 0), Vector3(0.4, 0.15, 0.4), "steel")
			_p(o, Vector3(0.6, 0.9, 0.56), Vector3(0.5, 0.3, 0.02), "dark")
			_p(o, Vector3(0.6, 0.95, 0.575), Vector3(0.3, 0.06, 0.01), "screen", true)
		"pump":
			_p(o, Vector3(0, 0.45, 0), Vector3(1.2, 0.7, 0.8), "blue")
			_p(o, Vector3(0, 0.05, 0), Vector3(1.4, 0.1, 0.9), "dark")
			_p(o, Vector3(0.75, 0.6, 0), Vector3(0.3, 0.3, 0.3), "steel")
			_p(o, Vector3(-0.3, 0.95, 0), Vector3(0.2, 0.3, 0.2), "rust")
		"pallet_stack":
			_p(o, Vector3(0, 0.07, 0), Vector3(1.2, 0.14, 1.0), "oak")
			_p(o, Vector3(-0.28, 0.42, -0.2), Vector3(0.56, 0.56, 0.56), "card")
			_p(o, Vector3(0.3, 0.38, 0.0), Vector3(0.5, 0.48, 0.9), "card")
			_p(o, Vector3(-0.25, 0.88, -0.15), Vector3(0.5, 0.36, 0.5), "card")
		"crates":
			_p(o, Vector3(0, 0.3, 0), Vector3(1.0, 0.6, 1.0), "oak")
			_p(o, Vector3(0.1, 0.8, 0.05), Vector3(0.7, 0.4, 0.7), "oak")
			_p(o, Vector3(0, 0.3, 0.505), Vector3(0.9, 0.06, 0.01), "dark")
		"sacks":
			for i in 3:
				_p(o, Vector3(-0.45 + i * 0.45, 0.2, 0.05 * (i % 2)), Vector3(0.42, 0.4, 0.75), "hessian")
			_p(o, Vector3(-0.2, 0.55, 0), Vector3(0.42, 0.3, 0.7), "hessian")
		"stepladder":
			_p(o, Vector3(0, 0.88, -0.2), Vector3(0.5, 1.76, 0.05), "steel", false, Basis(Vector3.RIGHT, -0.18))
			_p(o, Vector3(0, 0.88, 0.2), Vector3(0.5, 1.76, 0.05), "steel", false, Basis(Vector3.RIGHT, 0.18))
			_p(o, Vector3(0, 1.77, 0), Vector3(0.5, 0.05, 0.2), "orange")
		"sawhorses":
			for x in [-0.65, 0.65]:
				_p(o, Vector3(x, 0.38, 0), Vector3(0.08, 0.76, 0.5), "oak")
			_p(o, Vector3(0, 0.78, 0), Vector3(1.8, 0.04, 0.3), "oak")
			_p(o, Vector3(-0.3, 0.86, 0), Vector3(0.3, 0.12, 0.2), "orange", true)
		"cash_cage":
			_p(o, Vector3(0, 0.03, 0), Vector3(2.4, 0.06, 1.4), "steel")
			_p(o, Vector3(0, 2.17, 0), Vector3(2.4, 0.06, 1.4), "steel")
			for i in 13:
				_p(o, Vector3(-1.18 + i * 0.196, 1.1, 0.68), Vector3(0.03, 2.1, 0.03), "steel")
			for z in [-0.68, 0.68]:
				for k in 7:
					_p(o, Vector3(1.18 * (1 if k % 2 else -1), 1.1, z * (k - 3) / 3.0), Vector3(0.03, 2.1, 0.03), "steel")
			_p(o, Vector3(0, 0.75, -0.3), Vector3(2.2, 0.04, 0.6), "steel")
			for x in [-0.7, -0.1, 0.5]:
				_p(o, Vector3(x, 0.95, -0.3), Vector3(0.4, 0.36, 0.4), "green")
		"booth":
			for x in [-0.68, 0.68]:
				_p(o, Vector3(x, 1.05, 0), Vector3(0.05, 2.1, 1.3), "wood")
			_p(o, Vector3(0, 0.74, -0.38), Vector3(1.3, 0.05, 0.5), "wood")
			_p(o, Vector3(0, 2.08, 0), Vector3(1.4, 0.05, 1.3), "wood")
			_p(o, Vector3(0, 0.45, 0.2), Vector3(0.45, 0.06, 0.4), accent)
			_p(o, Vector3(0, 1.9, 0.64), Vector3(1.0, 0.06, 0.02), "brass")
		"display_case":
			_p(o, Vector3(0, 0.45, 0), Vector3(0.8, 0.9, 0.8), "wood")
			_p(o, Vector3(0, 0.92, 0), Vector3(0.84, 0.04, 0.84), "brass")
			_p(o, Vector3(0, 1.06, 0), Vector3(0.3, 0.24, 0.3), "brass", true)
		"coat_rail":
			for x in [-0.95, 0.95]:
				_p(o, Vector3(x, 0.9, 0), Vector3(0.05, 1.8, 0.05), "brass")
			_p(o, Vector3(0, 1.7, 0), Vector3(1.95, 0.04, 0.04), "brass")
			for i in 6:
				_p(o, Vector3(-0.75 + i * 0.3, 1.15, 0), Vector3(0.12, 1.05, 0.42), ["dark", "blue", "hessian", "dark", "plum", "green"][i])
		"monitor_wall":
			_p(o, Vector3(0, 0.75, -0.02), Vector3(4.8, 1.5, 0.08), "dark")
			for row in 3:
				for col in 6:
					_p(o, Vector3(-2.0 + col * 0.8, 0.27 + row * 0.47, 0.025), Vector3(0.72, 0.4, 0.01), "screen")
		"ticker":
			_p(o, Vector3(0, 0.27, 0), Vector3(3.6, 0.55, 0.08), "dark")
			_p(o, Vector3(0, 0.27, 0.045), Vector3(3.4, 0.38, 0.01), "amber")
		"portrait":
			_p(o, Vector3(0, 0.65, 0), Vector3(1.0, 1.3, 0.05), "brass")
			_p(o, Vector3(0, 0.65, 0.03), Vector3(0.82, 1.1, 0.01), accent)
			_p(o, Vector3(0, 0.78, 0.04), Vector3(0.32, 0.4, 0.01), "enamel")  # a face, more or less
		"dartboard":
			_p(o, Vector3(0, 0.3, 0), Vector3(0.6, 0.6, 0.05), "dark")
			_p(o, Vector3(0, 0.3, 0.03), Vector3(0.4, 0.4, 0.01), "red")
			_p(o, Vector3(0, 0.3, 0.04), Vector3(0.12, 0.12, 0.01), "green")
		"noticeboard":
			_p(o, Vector3(0, 0.45, 0), Vector3(1.4, 0.9, 0.03), "cork")
			for i in 5:
				_p(o, Vector3(-0.5 + i * 0.25, 0.3 + 0.18 * (i % 3), 0.02), Vector3(0.2, 0.26, 0.01), "paper", true)
		"key_cabinet":
			_p(o, Vector3(0, 0.5, 0), Vector3(0.9, 1.0, 0.1), "steel")
			for row in 4:
				for col in 5:
					_p(o, Vector3(-0.32 + col * 0.16, 0.2 + row * 0.2, 0.06), Vector3(0.03, 0.08, 0.02), "brass", true)
		"hose_reel":
			_p(o, Vector3(0, 0.35, 0), Vector3(0.7, 0.7, 0.08), "red")
			_p(o, Vector3(0, 0.35, 0.08), Vector3(0.5, 0.5, 0.1), "red")
			_p(o, Vector3(0, 0.35, 0.14), Vector3(0.2, 0.2, 0.04), "brass")
		"plastic_sheet":
			_p(o, Vector3(0, 1.3, 0), Vector3(3.0, 2.6, 0.02), "sheet")
			_p(o, Vector3(0, 2.62, 0), Vector3(3.1, 0.04, 0.04), "steel")
		"pipes":
			for k in 3:
				_p(o, Vector3(0, 0.25 - k * 0.16, -0.2 + k * 0.2), Vector3(8.0, 0.14, 0.14), ["rust", "steel", "red"][k])
			for x in [-3.0, 0.0, 3.0]:
				_p(o, Vector3(x, 0.25, 0), Vector3(0.06, 0.4, 0.6), "dark")
		"rug":
			_p(o, Vector3(0, 0.005, 0), Vector3(3.0, 0.01, 2.0), accent)
			_p(o, Vector3(0, 0.011, 0), Vector3(2.6, 0.01, 1.6), "ochre" if accent != "ochre" else "red")
			_p(o, Vector3(0, 0.017, 0), Vector3(2.4, 0.01, 1.4), accent)
		"pallet":
			_p(o, Vector3(0, 0.12, 0), Vector3(1.2, 0.04, 1.0), "oak")
			for x in [-0.5, 0.0, 0.5]:
				_p(o, Vector3(x, 0.05, 0), Vector3(0.12, 0.1, 1.0), "oak")
		"drop_cloth":
			_p(o, Vector3(0, 0.005, 0), Vector3(3.0, 0.01, 2.2), "sheet")
			_p(o, Vector3(0.6, 0.012, 0.3), Vector3(0.5, 0.01, 0.4), "orange")
	return o


# --- Piece helpers ------------------------------------------------------------------------------

static func _p(o: Array, c: Vector3, s: Vector3, mat: String, small := false, basis := Basis.IDENTITY) -> void:
	o.append([c, s, mat, small, basis])


## A desk whose user sits at its +z side (or -z, `flip`), at `at`.
static func _desk(o: Array, at: Vector3, accent: String, no_chair := false, flip := false) -> void:
	var f := -1.0 if flip else 1.0
	_p(o, at + Vector3(0, 0.735, 0), Vector3(1.6, 0.05, 0.8), "oak")
	_p(o, at + Vector3(-0.55, 0.355, 0), Vector3(0.44, 0.71, 0.74), "oak")
	_p(o, at + Vector3(0.72, 0.355, 0), Vector3(0.05, 0.71, 0.74), "oak")
	_p(o, at + Vector3(0.1, 0.45, -0.37 * f), Vector3(1.2, 0.5, 0.03), "oak")
	_p(o, at + Vector3(-0.55, 0.5, 0.375 * f), Vector3(0.3, 0.02, 0.01), "brass", true)
	_p(o, at + Vector3(0.25, 0.96, -0.22 * f), Vector3(0.5, 0.34, 0.04), "dark", true)  # the monitor
	_p(o, at + Vector3(0.25, 0.96, -0.2 * f), Vector3(0.44, 0.28, 0.01), "screen", true)
	_p(o, at + Vector3(0.25, 0.8, -0.24 * f), Vector3(0.06, 0.12, 0.06), "dark", true)
	_p(o, at + Vector3(-0.45, 0.77, 0.05 * f), Vector3(0.24, 0.02, 0.32), "paper", true)
	_p(o, at + Vector3(-0.15, 0.79, 0.12 * f), Vector3(0.36, 0.03, 0.12), "dark", true)  # a keyboard
	_p(o, at + Vector3(0.62, 0.8, 0.1 * f), Vector3(0.18, 0.06, 0.12), "dark", true)  # a phone
	# The polish pass: whose desk it is. A mug, a pen pot, a framed photo, a
	# stack of folders and, where someone sits, a little plant.
	_p(o, at + Vector3(-0.68, 0.805, 0.2 * f), Vector3(0.08, 0.1, 0.08), ["red", "enamel", "blue", "ochre"][int(absf(at.z * 10.0)) % 4], true)
	_p(o, at + Vector3(-0.7, 0.81, -0.25 * f), Vector3(0.07, 0.11, 0.07), "dark", true)
	_p(o, at + Vector3(0.55, 0.84, -0.28 * f), Vector3(0.14, 0.17, 0.02), "brass", true, Basis(Vector3.RIGHT, 0.2 * f))
	_p(o, at + Vector3(-0.35, 0.8, -0.28 * f), Vector3(0.3, 0.06, 0.22), "ochre", true)
	_p(o, at + Vector3(-0.35, 0.84, -0.28 * f), Vector3(0.28, 0.03, 0.21), "blue", true)
	if not no_chair:
		_p(o, at + Vector3(0.7, 0.82, -0.3 * f), Vector3(0.1, 0.09, 0.1), "orange", true)  # a pot
		_p(o, at + Vector3(0.7, 0.93, -0.3 * f), Vector3(0.18, 0.14, 0.16), "green", true)
	if not no_chair:
		_chair(o, at + Vector3(0.1, 0, 0.62 * f), accent, false, 0.0 if not flip else 180.0)


## A chair at `at` whose sitter faces -z (towards a desk behind it in -z), or
## turned by `yaw` degrees; `toward` faces it +z instead.
static func _chair(o: Array, at: Vector3, accent: String, toward := false, yaw := 0.0) -> void:
	var b := Basis(Vector3.UP, deg_to_rad(yaw + (180.0 if toward else 0.0)))
	_p(o, at + b * Vector3(0, 0.46, 0), Vector3(0.46, 0.07, 0.44), accent, false, b)
	_p(o, at + b * Vector3(0, 0.74, 0.2), Vector3(0.44, 0.5, 0.06), accent, false, b)
	_p(o, at + b * Vector3(0, 0.22, 0), Vector3(0.06, 0.44, 0.06), "dark", false, b)
	_p(o, at + b * Vector3(0, 0.03, 0), Vector3(0.5, 0.04, 0.08), "dark", false, b)


## An armchair at `at` facing +z turned by `yaw` degrees.
static func _armchair(o: Array, at: Vector3, accent: String, yaw: float, toward := false) -> void:
	var b := Basis(Vector3.UP, deg_to_rad(yaw + (180.0 if toward else 0.0)))
	_p(o, at + b * Vector3(0, 0.22, 0.03), Vector3(0.84, 0.44, 0.78), accent, false, b)
	_p(o, at + b * Vector3(0, 0.62, -0.32), Vector3(0.84, 0.5, 0.18), accent, false, b)
	for x in [-0.37, 0.37]:
		_p(o, at + b * Vector3(x, 0.54, 0.02), Vector3(0.12, 0.22, 0.76), accent, false, b)
	_p(o, at + b * Vector3(0, 0.46, 0.08), Vector3(0.62, 0.05, 0.6), "dark", false, b)


static func _round_table(o: Array, at: Vector3, r: float) -> void:
	_p(o, at + Vector3(0, 0.74, 0), Vector3(r * 2.0, 0.04, r * 2.0), "enamel")
	_p(o, at + Vector3(0, 0.37, 0), Vector3(0.08, 0.72, 0.08), "brass")
	_p(o, at + Vector3(0, 0.02, 0), Vector3(0.5, 0.04, 0.5), "dark")


static func _filing(o: Array, at: Vector3) -> void:
	_p(o, at + Vector3(0, 0.65, 0), Vector3(0.48, 1.3, 0.6), "steel")
	for k in 4:
		_p(o, at + Vector3(0, 0.2 + k * 0.31, 0.302), Vector3(0.42, 0.27, 0.01), "steel")
		_p(o, at + Vector3(0, 0.27 + k * 0.31, 0.312), Vector3(0.14, 0.03, 0.02), "brass", true)


## Steel shelving with four shelves and what the kind keeps on them.
static func _shelf(o: Array, kind: String) -> void:
	for x in [-0.97, 0.97]:
		for z in [-0.24, 0.24]:
			_p(o, Vector3(x, 1.0, z), Vector3(0.05, 2.0, 0.05), "steel")
	for k in 4:
		var y := 0.1 + k * 0.6
		_p(o, Vector3(0, y, 0), Vector3(2.0, 0.03, 0.52), "steel")
		if y > 1.9:
			continue
		for i in 4:
			var x := -0.72 + i * 0.48
			var h := 0.22 + 0.1 * float((i + k) % 3)
			match kind:
				"shelf_parcels":
					_p(o, Vector3(x, y + h / 2.0 + 0.015, 0.02 * (i % 2)), Vector3(0.4, h, 0.4), "card")
				"shelf_stock":
					for j in 2:
						_p(o, Vector3(x - 0.1 + j * 0.2, y + 0.135, 0), Vector3(0.16, 0.24, 0.16), ["orange", "enamel", "blue", "ochre"][(i + k + j) % 4])
				"shelf_ledgers":
					_p(o, Vector3(x, y + 0.17, 0), Vector3(0.42, 0.31, 0.34), ["red", "green", "blue", "ochre"][(i + k) % 4])
