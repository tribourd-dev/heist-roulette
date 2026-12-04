class_name GBPolishRooms
extends RefCounted
## The polish pass, round two (2026-12-02, owner's review of the first round:
## "the back rooms are still too sparse"). The rule: from any eye-height view,
## no floor bigger than about 4 x 4 m with nothing on it, unless it's a
## walkway. So every dressed room gets:
## - **islands** in its middle, on a grid, by room (ROOM_ISLANDS) or mood
##   (MOOD_ISLANDS): the cash floor's counting tables, coin sacks, trolleys and
##   money pallets; the trading floor's desk pods; the president's partners'
##   desk, globe and chairs; the canteen's tables; lounge sets, meeting tables,
##   parcel cages, workbenches, server cabinets;
## - **cabinets against its walls** (ROOM_WALL_SOLIDS): the drinks cabinet and
##   the trophy case, the canteen's serving counter and vending machines;
## - **overheads**: quote boards hung over the trading floor, pipe runs under
##   the ceilings of the service, archive and plant rooms, a menu board, and
##   floor tape round the cash floor's islands.
## An island keeps a metre and more from every other solid (a walkway for a
## player and a guard's navmesh agent), well clear of every interactable
## (REACH), and passes GBPolish.clear(): every way in, layer answer, patrol,
## person, door and stair stays as it was. Narrow rooms (corridors) and the
## hall and the gallery are walkways: no islands there. The islands' and
## cabinets' colliders are box shapes in a body per district and storey under
## the navmesh region ("Dressing..."), like stage 5's furniture: guards path
## round them, and GBColliderFold folds them. Every point is unmirrored.

## Islands by room code (GBFurniture kinds work too); else by the room's mood.
const ROOM_ISLANDS := {
	"ARC": ["count_table", "cash_trolley", "coin_sacks", "money_pallet", "supervisor_desk", "count_table"],
	"CNT": ["count_table", "money_pallet", "cash_trolley"],
	"COI": ["coin_sacks", "money_pallet", "cash_trolley"],
	"TRD": ["trade_pod", "trade_row", "desk_pair", "desk"],
	"TUB": ["desk_pair", "meeting_table"],
	"PRS": ["globe_stand", "leather_chair", "display_plinth"],
	"BRD": ["globe_stand", "display_plinth", "leather_chair"],
	"VPO": ["meeting_table", "leather_chair", "globe_stand"],
	"LNG": ["lounge_set", "leather_chair", "display_plinth"],
	"DIN": ["display_plinth", "leather_chair"],
	"CAN": ["canteen_set"],
	"GBR": ["canteen_set", "meeting_table"],
	"BRK": ["canteen_set", "lounge_set"],
	"CAF": ["cafe_set", "lounge_set"],
	"LOA": ["lounge_set", "display_plinth"],
	"SDR": ["lounge_set", "display_plinth"],
	"SDH": ["lounge_set", "display_plinth"],
	"PVT": ["lounge_set", "leather_chair"],
	"MAI": ["parcel_cage", "sorting_table"],
	"CSH": ["desk_pair", "count_table"],
	"MGR": ["meeting_table", "leather_chair"],
	"SRV": ["server_cab", "server_cab", "workbench"],
	"CTL": ["meeting_table"],
	"ARM": ["workbench"],
	"STR": ["pallet_stack", "parcel_cage", "crates"],
	"PLS": ["pallet_stack", "crates", "cash_trolley"],
	"CEL": ["crates", "sacks"],
	"CLD": ["crates", "pallet_stack"],
	"RDG": ["reading_table"],
	"REN": ["workbench", "drum", "box_stack"],
	"PLT": ["workbench", "drum", "tool_chest"],
	"PMP": ["drum", "workbench"],
}
const MOOD_ISLANDS := {
	"public": ["lounge_set", "display_plinth"], "exec": ["lounge_set", "meeting_table", "globe_stand"],
	"office": ["meeting_table", "desk_pair", "photocopier"], "service": ["parcel_cage", "workbench", "box_stack"],
	"archive": ["count_table", "coin_sacks", "cash_trolley"], "plant": ["workbench", "drum"], "works": ["workbench", "drum"],
}
## The small pieces tried last in any room, by mood, one after another: they
## fill the gaps the big islands leave (a room of palms reads as a nursery).
const FILLER := {"public": ["plant_tall", "umbrella_stand", "display_plinth"], "exec": ["display_plinth", "globe_stand", "plant_tall"],
	"office": ["water_cooler", "box_stack", "plant_tall", "photocopier"], "service": ["box_stack", "drum"],
	"archive": ["box_stack", "cash_trolley"], "plant": ["drum", "tool_chest"], "works": ["drum", "box_stack"]}
## Cabinets against walls, by room: [kinds], tried in turn along the walls.
const ROOM_WALL_SOLIDS := {
	"PRS": ["drinks_cabinet", "trophy_case"], "BRD": ["drinks_cabinet"], "LNG": ["drinks_cabinet", "trophy_case"],
	"VPO": ["trophy_case"], "MGR": ["drinks_cabinet"], "CAN": ["serving_counter", "vending", "vending"],
	"GBR": ["vending"], "BRK": ["vending"], "CAF": ["vending"], "PVT": ["drinks_cabinet"], "TRD": ["trophy_case"],
}
## Walkways: no islands here (the hall and teller line, the galleries, corridors).
const WALKWAYS: Array[String] = ["HAL", "TLR", "MEZ", "GAL", "COR", "WCO", "ECO", "BAY", "SEC", "ATM", "PAV", "LAU", "CHK", "GCP", "TSH", "BRG"]
## Rooms whose islands get yellow floor tape round them.
const TAPED: Array[String] = ["ARC", "CNT", "COI", "STR", "PLS"]
## Grid pitch (m), how far an island stays in from its rect's edge, and the gap
## kept to every other solid (a guard's agent is 0.5 m: two of them pass).
const PITCH := 3.2
## Where in its grid cell an island may stand (m off the cell's middle), in turn.
const NUDGES: Array[Vector2] = [Vector2.ZERO, Vector2(0.8, 0), Vector2(-0.8, 0), Vector2(0, 0.8), Vector2(0, -0.8), Vector2(0, 1.6), Vector2(0, -1.6), Vector2(1.6, 0), Vector2(-1.6, 0)]
const INSET := 1.3
const GAP := 1.0
## How far an island stays from anything you interact with (m).
const REACH := 1.0
## Name prefix of the collider bodies (GBColliderFold folds "Dressing...").
const BODY := "DressingPolish"  # i18n-ignore (node names)

## GBLoot's PresidentDesk (its floor point, unmirrored).
const PRESIDENT_DESK := Vector3(16, 7.4, -14.5)

## The last build's rows (tests): [k, code, kind, x, z, yaw (degrees), district].
static var last_rows: Array = []


static func build(lvl: GrandBankLevel, areas: Dictionary, runs: Array[Dictionary], taken: GBPolish.Taken) -> int:
	var reach := _reach(lvl)
	_shell = _shell_boxes(lvl)
	last_rejects = {}
	var rows: Array = []
	rows.append_array(_wall_solids(runs, taken, reach))
	rows.append_array(_islands(taken, reach))
	last_rows = rows
	var bodies := {}
	for i in rows.size():
		var row: Array = rows[i]
		var k := int(row[0])
		GBPolish.place(lvl, areas, k, row[6], row[2], Vector3(float(row[3]), Storey.y(k), float(row[4])), deg_to_rad(float(row[5])), i)
		var bkey := "%d%s" % [k, row[6]]
		if not bodies.has(bkey):
			var body := StaticBody3D.new()
			body.name = BODY + bkey.replace("-", "B")
			body.set_meta("no_paint", true)  # not a wall (Arch.wall_boxes)
			lvl._nav.add_child(body, true)
			bodies[bkey] = body
		var box := box_of(row)
		var cs := CollisionShape3D.new()
		var sh := BoxShape3D.new()
		sh.size = box.size
		cs.shape = sh
		cs.position = lvl._m(box.get_center())
		(bodies[bkey] as StaticBody3D).add_child(cs)
		if row[1] in TAPED:
			_tape(lvl, areas, k, row[6], box)
	_overheads(lvl, areas, taken)
	# The president's own desk (GBLoot's PresidentDesk, 1.8 x 0.9 m, its collider
	# unchanged) dressed as a partners' desk: leather top, green lamps, inkstand.
	GBPolish.place(lvl, areas, 2, "D9", "president_dress", PRESIDENT_DESK, 0.0)
	# The trading floor's stage 5 desk pairs get three screens a trader.
	for item: Array in GBDressing.ITEMS:
		if item[1] == "TRD" and item[2] == "desk_pair":
			GBPolish.place(lvl, areas, 1, "D7", "pair_screens", Vector3(float(item[3]), Storey.y(1), float(item[4])), deg_to_rad(float(item[5])))
	return rows.size()


## The kind's footprint (the kit's, or stage 5's furniture). Pure.
static func footprint(kind: String, yaw_deg: float) -> Vector3:
	if GBPolishKit.KINDS.has(kind):
		return GBPolishKit.footprint(kind, yaw_deg)
	return GBFurniture.footprint(kind, yaw_deg)


## A row's collider box (unmirrored, level space). Pure.
static func box_of(row: Array) -> AABB:
	var fp := footprint(row[2], float(row[5]))
	return AABB(Vector3(float(row[3]) - fp.x / 2.0, Storey.y(int(row[0])), float(row[4]) - fp.z / 2.0), fp)


## Boxes (unmirrored) round everything you interact with, grown by REACH:
## doors, panels, set pieces' handles, loot.
static func _reach(lvl: GrandBankLevel) -> GBPolish.Taken:
	var out := GBPolish.Taken.new()
	var inv := lvl.global_transform.affine_inverse()
	for n in lvl.find_children("*", "Node3D", true, false):
		if not n.has_meta("interact_id") and not n in lvl.bags:
			continue
		# A knock-over prop's item reports where the prop falls (#414: the item
		# itself now stands at the prop's centre), so the islands stay put.
		var at = n.call("reach_point") if n.has_method("reach_point") else (n as Node3D).global_position
		var p: Vector3 = inv * (at as Vector3)
		if lvl.mirrored:
			p.x = -p.x
		out.add(AABB(p - Vector3(0.6, 1.0, 0.6), Vector3(1.2, 2.0, 1.2)).grow(REACH))
	for j: Dictionary in GrandBankLevel.JOBS:
		out.add(AABB(j.at - Vector3(0.5, 0.5, 0.5), Vector3(1, 2, 1)).grow(REACH))
	return out


static var _shell: GBPolish.Taken


## The shell's and the outdoors' own collider boxes (unmirrored; a turned
## shape by its bounding box), and every big collider GBPolish's scan skips
## (the rolling archive stacks): what an island must not stand in.
static func _shell_boxes(lvl: GrandBankLevel) -> GBPolish.Taken:
	var out := GBPolish.Taken.new()
	var inv := lvl.global_transform.affine_inverse()
	for cs in lvl.find_children("*", "CollisionShape3D", true, false):
		var shape := (cs as CollisionShape3D).shape
		var size := Vector3.ZERO
		if shape is BoxShape3D:
			size = (shape as BoxShape3D).size
		elif shape is CylinderShape3D:
			size = Vector3((shape as CylinderShape3D).radius * 2.0, (shape as CylinderShape3D).height, (shape as CylinderShape3D).radius * 2.0)
		var parent := String(cs.get_parent().name)
		if size == Vector3.ZERO or parent.begins_with("Ground") or parent.begins_with(BODY):  # i18n-ignore (node names)
			continue
		if maxf(size.x, size.z) > 14.0:
			continue  # a slab
		var box: AABB = inv * (cs as Node3D).global_transform * AABB(-size / 2.0, size)
		if lvl.mirrored:
			box.position.x = -box.end.x
		if box.size.y < 0.25:
			continue  # a slab or a floor: islands stand on those
		out.add(box)
	return out


## Islands on a grid over every dressed room's wide rects.
static func _islands(taken: GBPolish.Taken, reach: GBPolish.Taken) -> Array:
	var out: Array = []
	for room in GrandBankRooms.rooms():
		var mood := GBPolish.mood_of(room)
		if mood == "" or room.code in WALKWAYS:
			continue
		var kinds: Array = ROOM_ISLANDS.get(room.code, MOOD_ISLANDS.get(mood, [])).duplicate()
		if kinds.is_empty():
			continue
		var fillers: Array = FILLER.get(mood, [])
		var turn := 0
		for rect: Rect2 in room.rects:
			if minf(rect.size.x, rect.size.y) < 5.0:
				continue  # a corridor's width: a walkway
			var inner := rect.grow(-INSET)
			var nx := maxi(1, floori(inner.size.x / PITCH) + 1)
			var nz := maxi(1, floori(inner.size.y / PITCH) + 1)
			for j in nz:
				for i in nx:
					var c := Vector2(inner.position.x + inner.size.x * (i + 0.5) / nx, inner.position.y + inner.size.y * (j + 0.5) / nz)
					var placed := false
					# The cell's middle first, then nudged a little each way.
					for off: Vector2 in NUDGES:
						if placed:
							break
						var p := c + off
						for t in kinds.size():
							var kind: String = kinds[(turn + t) % kinds.size()]
							var yaw := 0.0 if rect.size.x >= rect.size.y else 90.0
							if (i + j) % 2 == 1 and not kind in ["trade_pod", "trade_row", "count_table"]:
								yaw += 180.0
							var row := [int(room.k), room.code, kind, snappedf(p.x, 0.01), snappedf(p.y, 0.01), yaw, room.district]
							if _fits(row, rect.grow(-0.9), taken, reach):
								out.append(row)
								taken.add(box_of(row).grow(0.15))
								turn += t + 1
								placed = true
								break
						# Nothing big fits: a small piece, the mood's next filler.
						if not placed and not fillers.is_empty():
							var small: String = fillers[(i + j * nx + turn) % fillers.size()]
							for nudge: Vector2 in NUDGES.slice(0, 3):
								var frow := [int(room.k), room.code, small, snappedf(c.x + nudge.x, 0.01), snappedf(c.y + nudge.y, 0.01), 0.0 if (i + j) % 2 == 0 else 180.0, room.district]
								if _fits(frow, rect.grow(-0.9), taken, reach):
									out.append(frow)
									taken.add(box_of(frow).grow(0.15))
									break
	return out


## Cabinets with their backs to the walls, along each run of a listed room.
static func _wall_solids(runs: Array[Dictionary], taken: GBPolish.Taken, reach: GBPolish.Taken) -> Array:
	var out: Array = []
	var turn := {}
	for r in runs:
		var kinds: Array = ROOM_WALL_SOLIDS.get(r.code, [])
		if kinds.is_empty():
			continue
		var length := float(r.t1) - float(r.t0)
		var n := floori((length - 1.6) / 3.0) + 1
		for i in maxi(0, n):
			var at: Vector3 = (r.start as Vector3) + (r.dir as Vector3) * (float(r.t0) + length * (i + 0.5) / maxf(n, 1))
			var idx: int = turn.get(r.code, 0)
			if idx >= kinds.size():
				break
			var kind: String = kinds[idx]
			var fp := footprint(kind, 0.0)
			var yaw := rad_to_deg(atan2((r.inward as Vector3).x, (r.inward as Vector3).z))
			var c := at + (r.inward as Vector3) * (fp.z / 2.0 + 0.04)
			var row := [int(r.k), r.code, kind, snappedf(c.x, 0.01), snappedf(c.z, 0.01), roundf(yaw), r.district]
			if _fits(row, Rect2(-1e4, -1e4, 2e4, 2e4), taken, reach, 0.5):
				out.append(row)
				taken.add(box_of(row).grow(0.15))
				turn[r.code] = idx + 1
	return out


## Does `row` fit: inside `within`, a GAP from every other solid, out of
## reach of every interactable, and clear of every route and person?
static func _fits(row: Array, within: Rect2, taken: GBPolish.Taken, reach: GBPolish.Taken, gap := GAP) -> bool:
	var why := _why(row, within, taken, reach, gap)
	if why != "":
		var r: Dictionary = last_rejects.get_or_add(row[1], {})
		r[why] = int(r.get(why, 0)) + 1
	return why == ""


## Why `row` doesn't fit ("" if it does): see _fits.
static func _why(row: Array, within: Rect2, taken: GBPolish.Taken, reach: GBPolish.Taken, gap: float) -> String:
	var box := box_of(row)
	var flat := Rect2(box.position.x, box.position.z, box.size.x, box.size.z)
	if not within.encloses(flat):
		return "outside"
	var k := int(row[0])
	for c in [box.get_center(), box.position, Vector3(box.end.x, 0, box.position.z), Vector3(box.position.x, 0, box.end.z), box.end]:
		if GrandBankRooms.room_at(k, c.x, c.z) != row[1]:
			return "room"  # every corner in its own room (an L-shaped room's notch)
	# Grown sideways only: what's on the storey below or above isn't in the way.
	var floor_y := Storey.y(k)
	var body := AABB(Vector3(box.position.x, floor_y + 0.15, box.position.z), Vector3(box.size.x, box.size.y - 0.15, box.size.z))
	var wide := body.grow(gap - 0.1)
	wide.position.y = body.position.y
	wide.size.y = body.size.y
	if not taken.clear_of(wide):
		return "taken"
	if not reach.clear_of(body):
		return "reach"
	if _shell != null and not _shell.clear_of(body.grow(-0.08)):
		return "shell"  # in a wall, a thick outline wall, or a set piece's stack
	return "" if GBPolish.clear(row, box) else "routes"


## Why islands were turned down, by room (tests, tuning): {code: {reason: count}}.
static var last_rejects := {}


## Yellow floor tape round an island (flat: nothing to trip on).
static func _tape(lvl: GrandBankLevel, areas: Dictionary, k: int, district: String, box: AABB) -> void:
	var parts: Dictionary = areas.get_or_add("%d:%s" % [k, district], {})
	var tape := Arch.part(lvl, parts, Arch.mat(Color(0.95, 0.78, 0.12), 0.7))
	var r := Rect2(box.position.x, box.position.z, box.size.x, box.size.z).grow(0.35)
	var y := Storey.y(k) + GBShell.FLOOR_FINISH_H + 0.003
	GBPolish.floor_strip(tape, r, r.grow(-0.045), y)


## Quote boards over the trading floor, pipe runs under service ceilings, the
## canteen's menu board. All overhead or on a wall: visual only.
static func _overheads(lvl: GrandBankLevel, areas: Dictionary, taken: GBPolish.Taken) -> void:
	for room in GrandBankRooms.rooms():
		var mood := GBPolish.mood_of(room)
		if mood == "":
			continue
		var k: int = room.k
		var top := Storey.y(k) + Level.WALL_H
		var holes := GrandBankRooms.holes_on(k + 1)
		for rect: Rect2 in room.rects:
			var along_x := rect.size.x >= rect.size.y
			var c := rect.get_center()
			if minf(rect.size.x, rect.size.y) < 3.0 or holes.any(func(h: Rect2) -> bool: return h.grow(0.5).intersects(rect.grow(-1.0))):
				continue
			if room.code == "TRD" and rect.get_area() > 60.0:
				_hang_overhead(lvl, areas, taken, room, holes, "quote_board", Vector3(c.x, top, c.y), along_x)
			if mood in ["service", "archive", "plant", "works"] and maxf(rect.size.x, rect.size.y) >= 7.0 and minf(rect.size.x, rect.size.y) >= 3.0:
				var off := (minf(rect.size.x, rect.size.y) / 2.0 - 0.8)
				var p := Vector3(c.x, top, c.y - off) if along_x else Vector3(c.x - off, top, c.y)
				_hang_overhead(lvl, areas, taken, room, holes, "pipe_run", p, along_x)
			if room.code == "CAN" and rect == room.rects[0]:
				GBPolish.place(lvl, areas, k, room.district, "menu_board", Vector3(rect.end.x - 0.17, Storey.y(k), c.y + 3.0), -PI / 2.0)


static func _hang_overhead(lvl: Level, areas: Dictionary, taken: GBPolish.Taken, room: Dictionary,
		holes: Array[Rect2], kind: String, at: Vector3, along_x: bool) -> void:
	var size: Vector3 = GBPolishKit.KINDS[kind].size
	var extent := Vector2(size.x, size.z) if along_x else Vector2(size.z, size.x)
	var footprint := Rect2(Vector2(at.x, at.z) - extent / 2.0, extent)
	if GBPolish.room_covers(footprint, room, GrandBankRooms.grid(room.k), holes) \
			and GBPolish.reserve_overhead(taken, footprint, at.y, size.y):
		GBPolish.place(lvl, areas, room.k, room.district, kind, at, 0.0 if along_x else PI / 2.0)
