class_name HSLighting
extends RefCounted
## The High Street Branch's lighting rig (#620, spec section 5: "the Grand Bank's
## lighting rig, reused as is"). The level already has its ceiling panels
## (Level._add_light_fittings, visual only); this adds the lights that really
## light the rooms and the street:
## - **the public rooms**: a warm omni light per 8 m cell of every public room
##   (the Grand Bank's density, GBPolish), under the ceiling, skipped where a
##   slab above is open (the atrium, a stair well). No shadows (cost);
## - **the street lamps**: one warm light in each lantern (two a lamp, HSStreet.lantern_points);
## - **the café's awning** spill, and the **yard's floodlight** over the loading canopy.
## Every light is a child of the level, so the power cut (NightPowerCut) dims
## them with the rest, and Lighting's day and lockdown still drive the sun and
## the alarm beacons unchanged. Shadows are off on all of them.

## Warm room light (the Branch Office's brass and green, lit warm).
const ROOM_COLOUR := Color(1.0, 0.9, 0.72)
const ROOM_RANGE := 9.0
const ROOM_ENERGY := 1.1
## Lights hang this far under the ceiling (the fittings sit at the same drop).
const ROOM_DROP := 0.6
## One light per this many metres of a room's side (GBPolish's cell).
const CELL := 8.0

## One light per lantern (two a lamp, #685): half a lamp's light each, a shorter reach, and
## a step off the wall so the pool falls on the pavement and not only on the frontage.
const LAMP_COLOUR := Color(1.0, 0.82, 0.56)
const LAMP_RANGE := 8.0
const LAMP_ENERGY := 1.0
const LAMP_OUT := 0.35

const AWNING_COLOUR := Color(1.0, 0.8, 0.6)
const AWNING_RANGE := 4.0
const AWNING_ENERGY := 0.5

## The yard's floodlight (#691): the spot sits between the fixture's two heads (the kit's
## HEAD_AT, tools/blender/build_hs_yard.py), out from the canopy's origin, and looks out into the
## yard and down, as the heads do. A small warm light under the canopy stands for its bulkhead lamps.
const YARD_COLOUR := Color(1.0, 0.95, 0.85)
const YARD_RANGE := 13.0
const YARD_ENERGY := 2.6
const YARD_ANGLE := 52.0
const YARD_HEAD := Vector3(4.62, 3.86, 0.0)
const YARD_AIM := Vector3(0.79, -0.62, 0.0)
const DOCK_AT := Vector3(3.2, 2.75, 0.0)
const DOCK_RANGE := 4.5
const DOCK_ENERGY := 0.7


## The light centres for one room rect: a grid of CELL metres (at least one per side). Pure.
static func cells(rect: Rect2) -> PackedVector2Array:
	var out := PackedVector2Array()
	var lx := maxi(1, roundi(rect.size.x / CELL))
	var lz := maxi(1, roundi(rect.size.y / CELL))
	for i in lx:
		for j in lz:
			out.append(rect.position + Vector2(rect.size.x * (i + 0.5) / lx, rect.size.y * (j + 0.5) / lz))
	return out


## The number of room lights the rig would place (unmirrored, no holes): the test's budget. Pure.
static func room_light_count(storeys: Array) -> int:
	var n := 0
	for r: Dictionary in HSRooms.rooms():
		if not _is_public_room(r) or not storeys.has(int(r.k)):
			continue
		for rect: Rect2 in r.rects:
			n += cells(rect).size()
	return n


static func _is_public_room(r: Dictionary) -> bool:
	return r.kind == HSRooms.ROOM and r.access == HSRooms.PUBLIC


## Adds the rig to `lvl` (HighStreetLevel._add_ceiling, after the base's fittings).
static func build(lvl: Level) -> void:
	var root := Node3D.new()
	root.name = "Lighting"  # i18n-ignore (node names)
	lvl.add_child(root, true)
	_rooms(lvl, root)
	for at in HSStreet.lantern_points():
		_light(lvl, root, "StreetLamp", at + Vector3(0, 0, LAMP_OUT), LAMP_COLOUR, LAMP_RANGE, LAMP_ENERGY, 0)
	_light(lvl, root, "AwningSpill", HSStreet.AWNING_AT + Vector3(0, 2.2, 0.8), AWNING_COLOUR, AWNING_RANGE, AWNING_ENERGY, 0)
	_yard_floodlight(lvl, root)


static func _rooms(lvl: Level, root: Node3D) -> void:
	for r: Dictionary in HSRooms.rooms():
		if not _is_public_room(r):
			continue
		var k := int(r.k)
		var y := Storey.y(k) + Level.WALL_H - ROOM_DROP
		# Slabs open above this storey (the atrium, a stair's well): no light under them.
		var open := lvl.holes_at(Storey.y(k) + Storey.HEIGHT)
		for rect: Rect2 in r.rects:
			for c in cells(rect):
				if open.any(func(h: Rect2) -> bool: return h.has_point(c)):
					continue
				_light(lvl, root, "RoomLight", Vector3(c.x, y, c.y), ROOM_COLOUR, ROOM_RANGE, ROOM_ENERGY, k)


static func _yard_floodlight(lvl: Level, root: Node3D) -> void:
	var spot := SpotLight3D.new()
	spot.set_meta("light_kind", "YardFloodlight")
	spot.position = lvl._m(HSStreet.CANOPY_AT + YARD_HEAD)
	var aim := YARD_AIM * Vector3(-1.0 if lvl.mirrored else 1.0, 1.0, 1.0)  # out into the yard, whichever side it is
	spot.basis = Basis.looking_at(aim.normalized(), Vector3.UP)
	spot.light_color = YARD_COLOUR
	spot.spot_range = YARD_RANGE
	spot.light_energy = YARD_ENERGY
	spot.spot_angle = YARD_ANGLE
	spot.shadow_enabled = false
	spot.set_meta("storey", 0)
	root.add_child(spot, true)
	_light(lvl, root, "DockLight", HSStreet.CANOPY_AT + DOCK_AT, AWNING_COLOUR, DOCK_RANGE, DOCK_ENERGY, 0)


## One omni light at `at` (unmirrored), on `root`.
static func _light(lvl: Level, root: Node3D, n: String, at: Vector3, colour: Color, range_m: float, energy: float, k: int) -> void:
	var light := OmniLight3D.new()
	light.set_meta("light_kind", n)  # the names repeat (Godot renames duplicates), the kind doesn't
	light.position = lvl._m(at)
	light.light_color = colour
	light.omni_range = range_m
	light.omni_attenuation = 1.4  # falls off before the floor under the slab
	light.light_energy = energy
	light.shadow_enabled = false
	light.set_meta("storey", k)
	root.add_child(light, true)
