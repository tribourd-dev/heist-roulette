class_name CasinoArchitecture
extends RefCounted
## The Golden Ace's architecture (#259, the Arch kit's casino pass): glitzy
## Vegas. A curved marquee on round gold columns, ringed with bulbs, over the red
## carpet; a gold-trimmed facade with arched windows and a bulb-lit crown with a
## giant ace on top; palms and lamps along the strip; the hotel's windows,
## cornices and round porte-cochere columns; a pitched cap on its stair tower.
## Inside: a patterned carpet with a gold border, round columns under the
## balcony, an arch into the hotel lobby, a round roulette table and wheel, a
## curved bar hood with a mirrored back bar, a tiered chandelier, a marble
## checker lobby and each room its own colours. On the roof, a glazed barrel
## vault with a lantern over the atrium.
##
## Gameplay stays as it was: every room, way in and job is the casino's own
## (casino_level.gd). What's solid here is placed clear of the ways in, the
## spawn points, the van zone and the tool rack (tests/unit/test_casino_arch.gd
## checks the distances); everything else is visual: thin at walking height, or
## above 2.75 m.

const UP := CasinoLevel.UP
const TOP := CasinoLevel.TOP
const GOLD := Color(0.85, 0.66, 0.28)
const BULB := Color(1.0, 0.9, 0.62)
const CREAM := Color(0.93, 0.86, 0.70)
const DARK := Color(0.12, 0.08, 0.10)

## The marquee: a half-ellipse canopy off the front wall, `MARQUEE_HALF` wide
## each side of the door and reaching `MARQUEE_REACH` out, its underside at
## `MARQUEE_Y` (out of a jumping head's reach), on round columns.
const MARQUEE_HALF := 5.2
const MARQUEE_REACH := 3.0
const MARQUEE_Y := 3.0
const MARQUEE_COLUMNS: Array[Vector3] = [Vector3(-4.7, 0, 0.9), Vector3(-2.7, 0, 1.6), Vector3(2.7, 0, 1.6), Vector3(4.7, 0, 0.9)]
const MARQUEE_R := 0.22
## The hotel's porte-cochere (where the level's square posts stood).
const PORCH_COLUMNS: Array[Vector3] = [Vector3(-29.3, 0, -0.4), Vector3(-18.0, 0, -0.4)]
const PORCH_R := 0.25
## The gaming floor's columns: a row under the balcony's front edge, clear of
## the guards' and gamblers' routes, the tables and the slots.
## They're the one gameplay touch: slim cover on the floor (a camera or guard
## can lose a player behind one), as the owner asked for columns there.
const FLOOR_COLUMNS: Array[Vector3] = [Vector3(-13.2, 0, -3.0), Vector3(-8.5, 0, -3.0), Vector3(-1.5, 0, -3.3)]
const FLOOR_R := 0.24
## The roulette table (where the level's square one stood): round, solid.
const ROULETTE_AT := Vector3(-0.8, 0, -9.5)
const ROULETTE_R := 0.95
## The strip: palms (solid trunks) and lamps along the kerb, planters by the marquee.
const PALMS: Array[Vector3] = [Vector3(-28, 0, 5.2), Vector3(-21, 0, 5.2), Vector3(-14, 0, 5.2), Vector3(-7.5, 0, 5.2),
	Vector3(7.5, 0, 5.2), Vector3(14, 0, 5.2), Vector3(21, 0, 5.2), Vector3(28, 0, 5.2)]
const PALM_R := 0.2
const LAMPS: Array[Vector3] = [Vector3(-31.5, 0, 4.6), Vector3(-17.5, 0, 4.6), Vector3(-11, 0, 4.6), Vector3(11, 0, 4.6),
	Vector3(17.5, 0, 4.6), Vector3(24.5, 0, 4.6)]
const PLANTERS: Array[Vector3] = [Vector3(-6.4, 0, 1.2), Vector3(6.4, 0, 1.2)]
## The kerb: the pavement runs out past the palms and lamps (dropped where the
## van parks and the tool rack stands).
const KERB_Z := 5.9
const CARPET_Z := 4.0
## The glazed vault over the atrium (inset from the dome's hole, whose flat glass
## stays under it): footprint x/z, height; the lantern on its crown.
const VAULT := Rect2(-12.7, -10.2, 17.4, 6.4)
const VAULT_H := 3.0
const LANTERN_R := 0.9
## The stair tower's cap (over the level's flat tower roof).
const TOWER := AABB(Vector3(-20.5, TOP + 3.2, -21.7), Vector3(2.6, 1, 6.6))
const TOWER_RISE := 1.1


static func build(lvl: CasinoLevel) -> void:
	_marquee(lvl)
	_casino_front(lvl)
	_crown(lvl)
	_hotel(lvl)
	_street(lvl)
	_gaming_floor(lvl)
	_bar(lvl)
	_roulette(lvl)
	_chandelier(lvl)
	_rooms(lvl)
	_vault(lvl)
	_tower(lvl)


## A box from `p0` to `p1` (a rib, a rod), `t` thick, into `b`.
static func _beam(b: Arch.Buf, p0: Vector3, p1: Vector3, t: float) -> void:
	var z := p1 - p0
	var length := z.length()
	if length < 0.001:
		return
	z /= length
	var x := z.cross(Vector3.UP)
	if x.length_squared() < 1e-6:
		x = Vector3.RIGHT
	x = x.normalized()
	var y := z.cross(x).normalized()
	b.box((p0 + p1) / 2.0, Vector3(t, t, length), Basis(x, y, z))


## Little glowing bulbs (cubes `size` wide) every `step` m along the polyline `pts`.
static func _bulbs(b: Arch.Buf, pts: PackedVector3Array, step: float, size := 0.08) -> void:
	for i in range(1, pts.size()):
		var a := pts[i - 1]
		var c := pts[i]
		var n := maxi(1, roundi(a.distance_to(c) / step))
		for k in n:
			b.box(a.lerp(c, (k + 0.5) / n), Vector3(size, size, size))


## A point on the marquee's edge at parameter `t` (0 = east end, PI = west end).
static func _edge(t: float, y: float, grow := 0.0) -> Vector3:
	return Vector3(cos(t) * (MARQUEE_HALF + grow), y, sin(t) * (MARQUEE_REACH + grow) + Level.WALL_T / 2.0)


# --- The street front ----------------------------------------------------------------

## The grand entrance: a half-ellipse canopy on four round gold columns, a gold
## fascia with the name and three rows of bulbs, the red carpet out to the kerb.
static func _marquee(lvl: CasinoLevel) -> void:
	var parts := {}
	var slab := Arch.part(lvl, parts, Arch.mat(DARK, 0.5))
	var gold := Arch.part(lvl, parts, Arch.mat(GOLD, 0.35, 0.6))
	var bulb := Arch.part(lvl, parts, Arch.mat(BULB, 0.3, 0.0, 3.0))
	var y0 := MARQUEE_Y
	var y1 := MARQUEE_Y + 0.25
	var f0 := MARQUEE_Y - 0.1  # the fascia drops a little under the slab (still above 2.75)
	var f1 := MARQUEE_Y + 0.55
	var n := 28
	var hub := Vector3(0, 0, Level.WALL_T / 2.0)
	for i in n:
		var t0 := PI * i / n
		var t1 := PI * (i + 1) / n
		var e0 := _edge(t0, 0)
		var e1 := _edge(t1, 0)
		slab.tri(hub + Vector3(0, y1, 0), e0 + Vector3(0, y1, 0), e1 + Vector3(0, y1, 0), Vector3.UP)
		slab.tri(hub + Vector3(0, y0, 0), e0 + Vector3(0, y0, 0), e1 + Vector3(0, y0, 0), Vector3.DOWN)
		var o := (e0 + e1 - hub * 2.0).normalized()
		gold.quad(e0 + Vector3(0, f0, 0), e1 + Vector3(0, f0, 0), e1 + Vector3(0, f1, 0), e0 + Vector3(0, f1, 0), o)
		gold.quad(e0 + Vector3(0, f0, 0), e1 + Vector3(0, f0, 0), e1 + Vector3(0, f1, 0), e0 + Vector3(0, f1, 0), -o)
		gold.quad(e0 + Vector3(0, f1, 0), e1 + Vector3(0, f1, 0), e1 + Vector3(0, f1, 0) - o * 0.08, e0 + Vector3(0, f1, 0) - o * 0.08, Vector3.UP)
	var low := PackedVector3Array()
	var high := PackedVector3Array()
	var under := PackedVector3Array()
	for i in n + 1:
		var t := PI * i / n
		low.append(_edge(t, f0 + 0.1, 0.05))
		high.append(_edge(t, f1 - 0.1, 0.05))
		under.append(_edge(t, y0 - 0.03, -0.35))  # under the canopy
	_bulbs(bulb, low, 0.34)
	_bulbs(bulb, high, 0.34)
	_bulbs(bulb, under, 0.34)
	# The door's gold frame and the red carpet out to the kerb.
	for x in [-2.15, 2.15]:
		gold.box(Vector3(x, 1.5, Level.WALL_T / 2.0 + 0.03), Vector3(0.14, 3.0, 0.06))
	gold.box(Vector3(0, 2.95, Level.WALL_T / 2.0 + 0.03), Vector3(4.44, 0.14, 0.06))
	Arch.emit(lvl, "Marquee", parts)  # i18n-ignore (node names)
	Arch.pavement(lvl, Rect2(-1.1, Level.WALL_T / 2.0, 2.2, CARPET_Z - Level.WALL_T / 2.0), 0.03, 0.015, CasinoLevel.C_CARPET)
	for c in MARQUEE_COLUMNS:
		Arch.column(lvl, c, MARQUEE_R, MARQUEE_Y, GOLD, 12, true, "MarqueeColumn")  # i18n-ignore (node names)
	var name_sign := Label3D.new()
	name_sign.name = "MarqueeName"
	name_sign.text = "The Golden Ace"  # i18n-ignore (a translation key: extracted via display_name())
	name_sign.font_size = 72
	name_sign.outline_size = 10
	name_sign.pixel_size = 0.008
	name_sign.modulate = Color(1.0, 0.95, 0.8)
	name_sign.position = lvl._m(_edge(PI / 2.0, (f0 + f1) / 2.0, 0.03))
	lvl.add_child(name_sign)


## The casino's front: a gold plinth, gold pilasters between the bays, tall
## show windows on the street and arched ones on the balcony storey, a string
## course over the marquee and a cornice under the crown.
static func _casino_front(lvl: CasinoLevel) -> void:
	var s := Vector3.BACK
	var cream := Color(0.86, 0.76, 0.56)
	# The plinth either side of the door (not across the staff door at x -12..-10).
	Arch.band(lvl, Vector3(-17, 0, 0), Vector3(-12.1, 0, 0), s, 0.0, 0.6, 0.1, GOLD)
	Arch.band(lvl, Vector3(-9.9, 0, 0), Vector3(-2.2, 0, 0), s, 0.0, 0.6, 0.1, GOLD)
	Arch.band(lvl, Vector3(2.2, 0, 0), Vector3(17, 0, 0), s, 0.0, 0.6, 0.1, GOLD)
	# (Courses and cornices meet the hotel's flush at x -17: no wrap there.)
	Arch.band(lvl, Vector3(-17, 0, 0), Vector3(17, 0, 0), s, 3.45, 3.75, 0.16, GOLD)
	Arch.cornice(lvl, Vector3(-17, 0, 0), Vector3(17, 0, 0), s, 6.95, cream, Level.WALL_T / 2.0, false)
	# The balcony storey's outside in the casino's cream (its walls are the salon's
	# plum inside): a skin a few millimetres proud, under the windows' glass.
	Arch.band(lvl, Vector3(-17, 0, 0), Vector3(17, 0, 0), s, 3.75, 6.95, 0.006, cream)
	Arch.band(lvl, Vector3(17, 0, -14), Vector3(17, 0, 0), Vector3.RIGHT, 3.75, 6.95, 0.006, cream)
	for x in [-16.75, -13.6, -8.4, -5.6, 5.6, 9.5, 13.6, 16.75]:
		Arch.pilaster(lvl, Vector3(x, 0.6, 0), s, 0.5, 2.85, 0.1, GOLD)
		Arch.pilaster(lvl, Vector3(x, 3.75, 0), s, 0.5, 3.2, 0.1, cream)
	for x in [-15.2, -7.0, 7.0, 11.55, 15.2]:
		Arch.window(lvl, Vector3(x, 0, 0), s, 1.6, 2.0, 0.8, false, GOLD, Color(0.1, 0.08, 0.14), CREAM)
	for x in [-15.2, -11.0, -7.0, -3.0, 3.0, 7.0, 11.55, 15.2]:
		Arch.window(lvl, Vector3(x, UP, 0), s, 1.5, 1.3, 1.0, true, GOLD, Color(0.14, 0.1, 0.2), CREAM)


## The crown over the front: bulbs along both its steps, and a giant ace of
## diamonds tilted on top (the silhouette you remember from down the street).
static func _crown(lvl: CasinoLevel) -> void:
	var parts := {}
	var bulb := Arch.part(lvl, parts, Arch.mat(BULB, 0.3, 0.0, 3.0))
	var z := 0.15 + 0.06
	_bulbs(bulb, PackedVector3Array([Vector3(-17, TOP + 2.05, z), Vector3(17, TOP + 2.05, z)]), 0.4)
	_bulbs(bulb, PackedVector3Array([Vector3(-6, TOP + 2.85, z), Vector3(6, TOP + 2.85, z)]), 0.4)
	_bulbs(bulb, PackedVector3Array([Vector3(-17, TOP + 0.2, z), Vector3(17, TOP + 0.2, z)]), 0.4)
	# The card: 2 m by 2.8 on the upper step, leaning a little.
	var tilt := deg_to_rad(-9.0)
	var c := Vector3(0.3, TOP + 3.0 + 1.42, 0)
	var rot := Basis(Vector3.BACK, tilt)
	var white := Arch.part(lvl, parts, Arch.mat(Color(0.97, 0.96, 0.92), 0.4))
	var red := Arch.part(lvl, parts, Arch.mat(Color(0.8, 0.08, 0.1), 0.4))
	var gold := Arch.part(lvl, parts, Arch.mat(GOLD, 0.35, 0.6))
	white.box(c, Vector3(2.0, 2.8, 0.08), rot)
	for e in [[Vector3(0, 1.4, 0), Vector3(2.08, 0.08, 0.12)], [Vector3(0, -1.4, 0), Vector3(2.08, 0.08, 0.12)],
			[Vector3(1.0, 0, 0), Vector3(0.08, 2.88, 0.12)], [Vector3(-1.0, 0, 0), Vector3(0.08, 2.88, 0.12)]]:
		gold.box(c + rot * (e[0] as Vector3), e[1], rot)
	for side in [1.0, -1.0]:
		var f := Vector3(0, 0, 0.045 * side)
		var pts := [Vector3(0, 0.8, 0), Vector3(0.55, 0, 0), Vector3(0, -0.8, 0), Vector3(-0.55, 0, 0)]
		red.quad(c + rot * (pts[0] + f), c + rot * (pts[1] + f), c + rot * (pts[2] + f), c + rot * (pts[3] + f), Vector3(0, 0, side))
		for k in [Vector3(-0.72, 0.85, 0), Vector3(0.72, -0.85, 0)]:
			var d := 0.16
			red.quad(c + rot * (k + Vector3(0, d * 1.4, 0) + f), c + rot * (k + Vector3(d, 0, 0) + f),
				c + rot * (k + Vector3(0, -d * 1.4, 0) + f), c + rot * (k + Vector3(-d, 0, 0) + f), Vector3(0, 0, side))
	gold.box(Vector3(0.3, TOP + 3.25, -0.25), Vector3(0.9, 0.5, 0.25))  # its stand on the crown
	Arch.emit(lvl, "AceCard", parts)  # i18n-ignore (node names)
	# The card's indices: a card face, not a word (never translated).
	var index := "A"
	for k in [[Vector3(-0.72, 1.12, 0.06), 0.0], [Vector3(0.72, -1.12, 0.06), PI]]:
		var label := Label3D.new()
		label.name = "AceIndex"
		label.text = index
		label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		label.font_size = 96
		label.outline_size = 0
		label.pixel_size = 0.004
		label.modulate = Color(0.8, 0.08, 0.1)
		label.position = lvl._m(c + rot * (k[0] as Vector3))
		label.rotation.z = (-tilt if lvl.mirrored else tilt) + float(k[1])
		lvl.add_child(label, true)


## The hotel: windows on its upper front and down the alley side, a string
## course on the porch's beam, a cornice at the roof line, round columns under
## the porte-cochere.
static func _hotel(lvl: CasinoLevel) -> void:
	var p := Arch.palette("bank")
	var trim := Color(0.88, 0.89, 0.9)
	var frame := Color(0.2, 0.22, 0.28)
	var pane := Color(0.16, 0.22, 0.3)
	for c in PORCH_COLUMNS:
		Arch.column(lvl, c, PORCH_R, Level.WALL_H, trim, 12, true, "PorchColumn")  # i18n-ignore (node names)
	Arch.band(lvl, Vector3(-30, 0, 0), Vector3(-17, 0, 0), Vector3.BACK, 3.3, 3.75, 0.14, trim)
	Arch.cornice(lvl, Vector3(-30, 0, 0), Vector3(-17, 0, 0), Vector3.BACK, 6.95, trim, Level.WALL_T / 2.0, false)
	Arch.cornice(lvl, Vector3(-30, 0, -24), Vector3(-30, 0, 0), Vector3.LEFT, 6.95, trim)
	Arch.band(lvl, Vector3(-30, 0, -24), Vector3(-30, 0, 0), Vector3.LEFT, 3.45, 3.75, 0.14, trim, Level.WALL_T / 2.0, true)
	Arch.band(lvl, Vector3(-30, 0, -24), Vector3(-30, 0, -2.5), Vector3.LEFT, 0.0, 0.6, 0.1, p.stone_dark)
	for x in [-28.4, -25.8, -23.2, -20.6, -18.4]:
		Arch.window(lvl, Vector3(x, UP, 0), Vector3.BACK, 1.2, 1.7, 0.9, false, frame, pane, trim)
	for x in [-28.6, -19.3]:
		Arch.window(lvl, Vector3(x, 0, -2.5), Vector3.BACK, 1.4, 1.6, 0.9, false, frame, pane, trim)
	for z in [-3.2, -8.0, -12.8, -17.6, -21.8]:
		Arch.window(lvl, Vector3(-30, UP, z), Vector3.LEFT, 1.2, 1.7, 0.9, false, frame, pane, trim)
	for z in [-6.0, -13.0, -20.0]:
		Arch.window(lvl, Vector3(-30, 0, z), Vector3.LEFT, 1.4, 1.6, 1.0, false, frame, pane, trim)
	# Air conditioners high on the alley side, between the upper windows.
	for z in [-10.4, -15.2]:
		Arch.ac_unit(lvl, Vector3(-30.5, UP + 1.3, z), Vector3.LEFT, false)


## The strip: a pavement with a kerb (dropped where the van parks), palms and
## lamps along it, planters by the marquee, a road's centre line.
static func _street(lvl: CasinoLevel) -> void:
	var st := Arch.palette("street")
	Arch.pavement(lvl, Rect2(-36, Level.WALL_T / 2.0, 68, KERB_Z - Level.WALL_T / 2.0), 0.0, 0.03, Color(0.6, 0.57, 0.52))
	Arch.kerb(lvl, Vector3(-36, 0, KERB_Z), Vector3(-4.2, 0, KERB_Z), Vector3.BACK)
	Arch.kerb(lvl, Vector3(3.0, 0, KERB_Z), Vector3(32, 0, KERB_Z), Vector3.BACK)
	var parts := {}
	var line := Arch.part(lvl, parts, Arch.mat(Color(0.92, 0.78, 0.2), 0.8))
	for x in range(-35, 31, 4):
		line.quad(Vector3(x, 0.012, 13.4), Vector3(x + 2, 0.012, 13.4), Vector3(x + 2, 0.012, 13.6), Vector3(x, 0.012, 13.6), Vector3.UP)
	Arch.emit(lvl, "RoadLine", parts, false)  # i18n-ignore (node names)
	for t in PALMS:
		_palm(lvl, t)
	for l in LAMPS:
		Arch.lamp_post(lvl, l, 4.4, st.iron, BULB)
	for pl in PLANTERS:
		Arch.planter(lvl, pl, Vector3(1.0, 0.6, 1.0), Color(0.78, 0.66, 0.4))


## A palm on floor point `at`: a leaning ringed trunk (solid, PALM_R) and a
## crown of drooping fronds, all above 4 m.
static func _palm(lvl: CasinoLevel, at: Vector3) -> void:
	var rng := Arch._rng(at)
	var parts := {}
	var trunk := Arch.part(lvl, parts, Arch.mat(Color(0.45, 0.36, 0.26), 0.95))
	var leaf := Arch.part(lvl, parts, Arch.mat(Color(0.22, 0.45, 0.18).lerp(Color(0.35, 0.5, 0.15), rng.randf() * 0.5), 0.85))
	var h := rng.randf_range(5.4, 6.4)
	var lean := Vector3(rng.randf_range(-0.5, 0.5), 0, rng.randf_range(-0.2, 0.35))
	var segs := 6
	var top := at
	for i in segs:
		var f0 := float(i) / segs
		var f1 := float(i + 1) / segs
		var b0 := at + Vector3(0, h * f0, 0) + lean * f0 * f0
		var b1 := at + Vector3(0, h * f1, 0) + lean * f1 * f1
		trunk.cylinder(b0, lerpf(0.2, 0.13, f0), lerpf(0.2, 0.13, f1) * 1.1, b0.distance_to(b1), 8, false)
		top = b1
	trunk.cylinder(top - Vector3(0, 0.1, 0), 0.22, 0.12, 0.35, 8)
	var fronds := 8
	for i in fronds:
		var a := TAU * (i + rng.randf() * 0.4) / fronds
		var d := Vector3(cos(a), 0, sin(a))
		var side := d.cross(Vector3.UP) * 0.32
		var length := rng.randf_range(2.0, 2.6)
		var mid := top + d * length * 0.5 + Vector3(0, 0.35, 0)
		var tip := top + d * length + Vector3(0, -0.7, 0)
		leaf.tri(top, mid + side, mid, Vector3.UP)
		leaf.tri(top, mid, mid - side, Vector3.UP)
		leaf.tri(mid + side, tip, mid, Vector3.UP)
		leaf.tri(mid, tip, mid - side, Vector3.UP)
		leaf.tri(top, mid + side, mid, Vector3.DOWN)
		leaf.tri(top, mid, mid - side, Vector3.DOWN)
		leaf.tri(mid + side, tip, mid, Vector3.DOWN)
		leaf.tri(mid, tip, mid - side, Vector3.DOWN)
	var shape := CylinderShape3D.new()
	shape.radius = PALM_R
	shape.height = 3.0
	var body := Arch._solid(lvl, "Palm", Transform3D(Basis(), lvl._m(at + Vector3(0, 1.5, 0))), shape)  # i18n-ignore (node names)
	for mi in Arch.emit(lvl, "Mesh", parts, true, body):  # i18n-ignore (node names)
		mi.transform = body.transform.affine_inverse()


# --- Inside ----------------------------------------------------------------------------

## The gaming floor: a two-tone checker carpet with a gold border, round gold
## columns under the balcony's front edge, an arch into the hotel lobby.
static func _gaming_floor(lvl: CasinoLevel) -> void:
	var fl := Rect2(-16.85, -13.85, 25.7, 13.7)
	Arch.checker(lvl, fl, 0.0, 1.4, CasinoLevel.C_CARPET, Color(0.3, 0.07, 0.12), 0.95)
	Arch.border(lvl, fl, 0.0, 0.35, GOLD, 0.6)
	for c in FLOOR_COLUMNS:
		Arch.column(lvl, c, FLOOR_R, Level.WALL_H, GOLD, 12, true, "FloorColumn")  # i18n-ignore (node names)
	# The arch from the lobby (the opening runs z -13.85..-11.25 in the wall at x -17).
	Arch.door_arch(lvl, Vector3(-17, 0, -12.55), Vector3.BACK, 2.6, 2.9, 3.35, Level.WALL_H, Level.WALL_T + 0.04, CREAM, GOLD)
	# Gold pilasters at its jambs: both on the lobby's side; on the floor's side
	# only the south one (north of the opening is the security office's corner).
	for at in [[-14.25, Vector3.LEFT], [-10.85, Vector3.LEFT], [-10.85, Vector3.RIGHT]]:
		Arch.pilaster(lvl, Vector3(-17, 0, at[0]), at[1], 0.4, 2.9, 0.06, GOLD)


## The bar's character without moving it (the guards' route and the way to the
## count room's door run behind it): a curved gold hood with bulbs over it, a
## mirrored back bar with bottles on the wall behind, a curved marble inlay in
## front.
static func _bar(lvl: CasinoLevel) -> void:
	var parts := {}
	var gold := Arch.part(lvl, parts, Arch.mat(GOLD, 0.35, 0.6))
	var bulb := Arch.part(lvl, parts, Arch.mat(BULB, 0.3, 0.0, 3.0))
	var mirror := Arch.part(lvl, parts, Arch.glass(Color(0.42, 0.46, 0.5)))
	var marble := Arch.part(lvl, parts, Arch.mat(Color(0.9, 0.87, 0.8), 0.25))
	var c := Vector3(3.5, 0, -13.85)
	var n := 16
	var hood := PackedVector3Array()
	for i in n + 1:
		var t := PI * i / n
		hood.append(c + Vector3(cos(t) * 3.2, 2.95, sin(t) * 2.4 + 0.15))
	for i in n:
		var a := hood[i]
		var b := hood[i + 1]
		var o := Vector3(a.x + b.x - 2.0 * c.x, 0, a.z + b.z - 2.0 * c.z).normalized()
		gold.quad(a, b, b + Vector3(0, 0.4, 0), a + Vector3(0, 0.4, 0), o)
		gold.quad(a, b, b + Vector3(0, 0.4, 0), a + Vector3(0, 0.4, 0), -o)
	var low := PackedVector3Array()
	for p in hood:
		low.append(p + Vector3(0, 0.06, 0) + (Vector3(p.x - c.x, 0, p.z - c.z).normalized() * 0.04))
	_bulbs(bulb, low, 0.3, 0.07)
	# The back bar: a mirror in a gold frame, three shelves of bottles (x 0.6..3.6,
	# clear of the count room's door at x 4..6).
	var f := -14 + Level.WALL_T / 2.0
	mirror.box(Vector3(2.1, 1.95, f + 0.015), Vector3(3.0, 1.5, 0.03))
	gold.box(Vector3(2.1, 2.74, f + 0.03), Vector3(3.12, 0.08, 0.06))
	gold.box(Vector3(2.1, 1.16, f + 0.03), Vector3(3.12, 0.08, 0.06))
	for x in [0.56, 3.64]:
		gold.box(Vector3(x, 1.95, f + 0.03), Vector3(0.08, 1.66, 0.06))
	var rng := Arch._rng(c)
	var hues := [Color(0.5, 0.25, 0.08), Color(0.18, 0.4, 0.2), Color(0.75, 0.62, 0.3), Color(0.55, 0.1, 0.12), Color(0.8, 0.82, 0.85)]
	for y in [1.25, 1.75, 2.25]:
		gold.box(Vector3(2.1, y, f + 0.05), Vector3(2.9, 0.03, 0.1))
		var x := 0.8
		while x < 3.45:
			var hue: Color = hues[rng.randi() % hues.size()]
			Arch.part(lvl, parts, Arch.mat(hue, 0.15, 0.2)).box(Vector3(x, y + 0.17, f + 0.05), Vector3(0.07, 0.3, 0.07))
			x += rng.randf_range(0.13, 0.24)
	# The inlay: a half-ellipse of marble with a gold rim, in front of the bar.
	var ic := Vector3(3.5, 0.035, -11.8)
	for i in n:
		var t0 := PI * i / n
		var t1 := PI * (i + 1) / n
		var e0 := ic + Vector3(cos(t0) * 3.0, 0, sin(t0) * 1.6)
		var e1 := ic + Vector3(cos(t1) * 3.0, 0, sin(t1) * 1.6)
		marble.tri(ic, e0, e1, Vector3.UP)
		var r0 := ic + Vector3(cos(t0) * 3.25, 0, sin(t0) * 1.85)
		var r1 := ic + Vector3(cos(t1) * 3.25, 0, sin(t1) * 1.85)
		gold.quad(e0, e1, r1, r0, Vector3.UP)
	Arch.emit(lvl, "BarDress", parts, false)  # i18n-ignore (node names)


## The roulette table: round, its wheel in the middle (red and black pockets,
## a green zero, a gold turret), on a wood rim and pedestal. Solid.
static func _roulette(lvl: CasinoLevel) -> void:
	var at := ROULETTE_AT
	var parts := {}
	var wood := Arch.part(lvl, parts, Arch.mat(Color(0.32, 0.17, 0.09), 0.5))
	var felt := Arch.part(lvl, parts, Arch.mat(CasinoLevel.C_FELT, 0.95))
	var gold := Arch.part(lvl, parts, Arch.mat(GOLD, 0.35, 0.6))
	var red := Arch.part(lvl, parts, Arch.mat(Color(0.7, 0.06, 0.08), 0.5))
	var black := Arch.part(lvl, parts, Arch.mat(Color(0.06, 0.06, 0.07), 0.5))
	var green := Arch.part(lvl, parts, Arch.mat(Color(0.05, 0.45, 0.2), 0.5))
	wood.cylinder(at, 0.55, 0.45, 0.1, 16)
	wood.cylinder(at + Vector3(0, 0.1, 0), 0.3, 0.3, 0.6, 12, false)
	wood.cylinder(at + Vector3(0, 0.7, 0), ROULETTE_R, ROULETTE_R, 0.14, 24, false, true)
	felt.cylinder(at + Vector3(0, 0.84, 0), ROULETTE_R - 0.08, ROULETTE_R - 0.08, 0.02, 24)
	wood.cylinder(at + Vector3(0, 0.84, 0), ROULETTE_R, ROULETTE_R - 0.06, 0.07, 24, false)  # the padded rim
	wood.cylinder(at + Vector3(0, 0.86, 0), 0.5, 0.48, 0.1, 24)  # the wheel's bowl
	var y := at.y + 0.965
	var pockets := 18
	for i in pockets:
		var a0 := TAU * i / pockets
		var a1 := TAU * (i + 1) / pockets
		var p: Arch.Buf = green if i == 0 else (red if i % 2 == 1 else black)
		var o := Vector3(at.x, y, at.z)
		p.quad(o + Vector3(cos(a0), 0, sin(a0)) * 0.24, o + Vector3(cos(a1), 0, sin(a1)) * 0.24,
			o + Vector3(cos(a1), 0, sin(a1)) * 0.44, o + Vector3(cos(a0), 0, sin(a0)) * 0.44, Vector3.UP)
	gold.cylinder(at + Vector3(0, 0.955, 0), 0.24, 0.2, 0.03, 16)
	gold.cylinder(at + Vector3(0, 0.985, 0), 0.06, 0.015, 0.16, 8)  # the turret
	for i in 4:
		var a := TAU * i / 4 + PI / 4
		_beam(gold, at + Vector3(0, 1.1, 0), at + Vector3(cos(a) * 0.16, 1.02, sin(a) * 0.16), 0.025)
	var shape := CylinderShape3D.new()
	shape.radius = ROULETTE_R
	shape.height = 0.9
	var body := Arch._solid(lvl, "Roulette", Transform3D(Basis(), lvl._m(at + Vector3(0, 0.45, 0))), shape)  # i18n-ignore (node names)
	for mi in Arch.emit(lvl, "Mesh", parts, true, body):  # i18n-ignore (node names)
		mi.transform = body.transform.affine_inverse()


## The chandelier in the atrium (the landmark from the floor): three tiers of
## gold rings hung with glowing crystals, on a rod up to the vault.
static func _chandelier(lvl: CasinoLevel) -> void:
	var c := Vector3(-4, 0, -7)
	var parts := {}
	var gold := Arch.part(lvl, parts, Arch.mat(GOLD, 0.35, 0.6))
	var glow := Arch.part(lvl, parts, Arch.mat(Color(1.0, 0.95, 0.85), 0.1, 0.0, 1.6))
	gold.cylinder(c + Vector3(0, 5.2, 0), 0.05, 0.05, TOP - 5.2, 8, false)
	for tier in [[1.4, 5.5, 20], [1.0, 5.95, 14], [0.55, 6.4, 8]]:
		var r: float = tier[0]
		var y: float = tier[1]
		var k: int = tier[2]
		for i in k:
			var a0 := TAU * i / k
			var a1 := TAU * (i + 1) / k
			_beam(gold, c + Vector3(cos(a0) * r, y, sin(a0) * r), c + Vector3(cos(a1) * r, y, sin(a1) * r), 0.07)
			var d := c + Vector3(cos(a0) * r, y, sin(a0) * r)
			glow.box(d - Vector3(0, 0.22, 0), Vector3(0.07, 0.34, 0.07))
			glow.box(d + Vector3(0, 0.08, 0), Vector3(0.06, 0.12, 0.06))  # a candle
		for i in 4:
			var a := TAU * i / 4 + PI / 4 * (tier[0] as float)
			_beam(gold, c + Vector3(0, y + 0.4, 0), c + Vector3(cos(a) * r, y, sin(a) * r), 0.04)
	glow.cylinder(c + Vector3(0, 5.0, 0), 0.05, 0.35, 0.5, 12)  # the crystal bowl
	Arch.emit(lvl, "Chandelier", parts, false)  # i18n-ignore (node names)


## Colour zones: each room its own walls, and the lobby's marble checker.
static func _rooms(lvl: CasinoLevel) -> void:
	var dado := Color(0.30, 0.10, 0.10)
	Arch.paint_room(lvl, Rect2(-17, -14, 26, 14), 0.0, Color(0.86, 0.74, 0.52), dado, 1.0)  # the gaming floor
	# The hotel lobby: marble checker and a gold border, grey-blue over white panelling.
	var lobby := Rect2(-29.85, -23.85, 12.7, 21.2)
	Arch.checker(lvl, lobby, 0.0, 1.0, Color(0.9, 0.88, 0.84), Color(0.26, 0.29, 0.34))
	Arch.border(lvl, lobby, 0.0, 0.4, GOLD, 0.4)
	Arch.rug(lvl, Rect2(-24.5, -11.5, 4.0, 4.0), 0.0, Color(0.42, 0.1, 0.24), GOLD, 0.2)
	Arch.paint_room(lvl, Rect2(-30, -24, 13, 21.5), 0.0, Color(0.68, 0.73, 0.8), Color(0.9, 0.9, 0.88), 1.1)
	# The kitchen: black and white tiles (round the stairs down), white tile walls.
	for r in Level.cut_rects(Rect2(-29.85, -33.85, 23.7, 9.7), [lvl.ground_holes()[0].grow(0.1)] as Array[Rect2]):
		Arch.checker(lvl, r, 0.0, 0.6, Color(0.92, 0.92, 0.9), Color(0.12, 0.12, 0.13), 0.4)
	Arch.paint_room(lvl, Rect2(-30, -34, 24, 10), 0.0, Color(0.9, 0.9, 0.86), Color(0.3, 0.45, 0.55), 1.3)
	# Upstairs: the balcony cream over red, the salon plum over gold, the hotel's corridor.
	Arch.paint_room(lvl, Rect2(-17, -14, 26, 14), UP, Color(0.86, 0.74, 0.52), dado, 1.0)
	Arch.paint_room(lvl, Rect2(9, -14, 8, 14), UP, Color(0.5, 0.24, 0.4), Color(0.62, 0.48, 0.22), 1.0)
	Arch.rug(lvl, Rect2(10.6, -9.2, 4.8, 4.4), UP, Color(0.25, 0.08, 0.2), GOLD, 0.2)
	# The hotel corridor round the suite (two rects, so no wall face is painted twice).
	var walnut := Color(0.32, 0.22, 0.18)
	Arch.paint_room(lvl, Rect2(-30, -14, 13, 14), UP, Color(0.62, 0.68, 0.76), walnut, 1.0)
	Arch.paint_room(lvl, Rect2(-23, -24, 6, 10), UP, Color(0.62, 0.68, 0.76), walnut, 1.0)
	Arch.paint_room(lvl, Rect2(-30, -24, 7, 10), UP, Color(0.74, 0.66, 0.56), walnut, 1.0)  # the suite


## The atrium's roof: a glazed barrel vault with half-domed ends and gold ribs
## over the dome's hole (its flat glass stays underneath), a lantern on its
## crown. Solid: walk round it.
static func _vault(lvl: CasinoLevel) -> void:
	var w := VAULT.size.y / 2.0
	var cz := VAULT.get_center().y
	var east := VAULT.end.x - w
	var west := VAULT.position.x + w
	var rings := 7
	var half := 8  # segments per half-dome end
	var grid := []  # rings of points, from the eaves up
	var norms := []
	for j in rings + 1:
		var p := PI / 2.0 * j / rings
		var row := []
		var nrow := []
		for i in half * 2 + 2:
			var east_side := i <= half
			var a := -PI / 2.0 + PI * float(i if east_side else i - half - 1) / half + (0.0 if east_side else PI)
			var cx := east if east_side else west
			row.append(Vector3(cx + cos(a) * cos(p) * w, TOP + sin(p) * VAULT_H, cz + sin(a) * cos(p) * w))
			nrow.append(Vector3(cos(a) * cos(p) / w, sin(p) / VAULT_H, sin(a) * cos(p) / w).normalized())
		grid.append(row)
		norms.append(nrow)
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color(0.72, 0.88, 0.96, 0.28)
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.cull_mode = BaseMaterial3D.CULL_DISABLED
	glass.roughness = 0.05
	glass.metallic = 0.3
	var parts := {}
	var g := Arch.part(lvl, parts, glass)
	var cols: int = grid[0].size()
	for j in rings:
		for i in cols:
			var k := (i + 1) % cols
			var a: Vector3 = grid[j][i]
			var b: Vector3 = grid[j][k]
			var c: Vector3 = grid[j + 1][k]
			var d: Vector3 = grid[j + 1][i]
			var n: Vector3 = (norms[j][i] + norms[j + 1][k]).normalized()
			g.tri(a, b, c, n, norms[j][i], norms[j][k], norms[j + 1][k])
			g.tri(a, c, d, n, norms[j][i], norms[j + 1][k], norms[j + 1][i])  # (degenerate at a point: skipped)
	Arch.emit(lvl, "VaultGlass", parts, false)  # i18n-ignore (node names)
	# The ribs: across the barrel every 2.2 m, the half-domes' meridians, the
	# ridge and the curb round the eaves.
	var rparts := {}
	var gold := Arch.part(lvl, rparts, Arch.mat(GOLD, 0.35, 0.6))
	var lift := 0.03
	var x := west
	while x <= east + 0.01:
		for j in rings:
			for s in [-1.0, 1.0]:
				var p0 := PI / 2.0 * j / rings
				var p1 := PI / 2.0 * (j + 1) / rings
				_beam(gold, Vector3(x, TOP + sin(p0) * VAULT_H + lift, cz + s * cos(p0) * w),
					Vector3(x, TOP + sin(p1) * VAULT_H + lift, cz + s * cos(p1) * w), 0.09)
		x += (east - west) / 5.0
	for i in [2, 4, 6, half + 3, half + 5, half + 7]:
		for j in rings:
			var a: Vector3 = grid[j][i]
			var b: Vector3 = grid[j + 1][i]
			_beam(gold, a + (norms[j][i] as Vector3) * lift, b + (norms[j + 1][i] as Vector3) * lift, 0.09)
	_beam(gold, Vector3(west, TOP + VAULT_H + lift, cz), Vector3(east, TOP + VAULT_H + lift, cz), 0.1)
	for i in cols:
		var a: Vector3 = grid[0][i]
		var b: Vector3 = grid[0][(i + 1) % cols]
		_beam(gold, a + Vector3(0, 0.06, 0), b + Vector3(0, 0.06, 0), 0.14)
	# The lantern on the crown: a glazed drum in a gold frame, a gold cupola, a finial.
	var top := Vector3(-4, TOP + VAULT_H - 0.12, cz)
	var dg := Arch.part(lvl, rparts, Arch.mat(Color(0.95, 0.85, 0.55), 0.2, 0.0, 1.2))
	gold.cylinder(top, LANTERN_R + 0.12, LANTERN_R + 0.12, 0.15, 12)
	dg.cylinder(top + Vector3(0, 0.15, 0), LANTERN_R, LANTERN_R, 0.75, 12)
	for i in 8:
		var a := TAU * i / 8
		gold.box(top + Vector3(cos(a) * LANTERN_R, 0.55, sin(a) * LANTERN_R), Vector3(0.08, 0.8, 0.08), Basis(Vector3.UP, -a))
	gold.cylinder(top + Vector3(0, 0.9, 0), LANTERN_R + 0.15, LANTERN_R + 0.15, 0.1, 12)
	gold.dome(top + Vector3(0, 1.0, 0), LANTERN_R + 0.05, 0.85, 12, 4)
	gold.cylinder(top + Vector3(0, 1.82, 0), 0.12, 0.02, 0.6, 8)
	Arch.emit(lvl, "VaultRibs", rparts)  # i18n-ignore (node names)
	var pts := PackedVector3Array()
	for row: Array in grid:
		for p: Vector3 in row:
			pts.append(p)
	var vshape := ConvexPolygonShape3D.new()
	vshape.points = _local(lvl, pts, Vector3.ZERO)
	Arch._solid(lvl, "Vault", Transform3D(), vshape)  # i18n-ignore (node names)
	var lpts := PackedVector3Array()
	for i in 12:
		var a := TAU * i / 12
		for y in [0.0, 1.0]:
			lpts.append(Vector3(cos(a) * (LANTERN_R + 0.15), y, sin(a) * (LANTERN_R + 0.15)))
		lpts.append(Vector3(cos(a) * 0.5, 1.7, sin(a) * 0.5))
	lpts.append(Vector3(0, 1.9, 0))
	var lshape := ConvexPolygonShape3D.new()
	lshape.points = lpts
	Arch._solid(lvl, "Lantern", Transform3D(Basis(), lvl._m(top)), lshape)  # i18n-ignore (node names)


## Unmirrored level points as a collider's own points (mirrored with the level).
static func _local(lvl: CasinoLevel, pts: PackedVector3Array, origin: Vector3) -> PackedVector3Array:
	var out := PackedVector3Array()
	for p in pts:
		out.append(lvl._m(p) - lvl._m(origin))
	return out


## The hotel's stair tower: a pitched slate cap over its flat roof, a band
## round its top and the aircraft beacon on the ridge's end.
static func _tower(lvl: CasinoLevel) -> void:
	Arch.gable_roof(lvl, TOWER, TOWER_RISE, false, 0.25, Color(0.26, 0.28, 0.34), CasinoLevel.W_HOTEL)
	var y := TOWER.position.y
	for seg in [[Vector3(-20.25, TOP, -21.5), Vector3(-20.25, TOP, -15.25), Vector3.LEFT],
			[Vector3(-18.15, TOP, -21.5), Vector3(-18.15, TOP, -15.25), Vector3.RIGHT],
			[Vector3(-20.35, TOP, -15.35), Vector3(-18.05, TOP, -15.35), Vector3.BACK]]:
		Arch.band(lvl, seg[0], seg[1], seg[2], y - 0.45, y - 0.2, 0.1, Color(0.88, 0.89, 0.9), 0.1, true)
	var parts := {}
	Arch.part(lvl, parts, Arch.mat(Color(1.0, 0.15, 0.1), 0.4, 0.0, 2.5)).box(
		Vector3(TOWER.get_center().x, y + TOWER_RISE + 0.15, TOWER.end.z + 0.05), Vector3(0.28, 0.3, 0.28))
	Arch.emit(lvl, "Beacon", parts, false)  # i18n-ignore (node names)
