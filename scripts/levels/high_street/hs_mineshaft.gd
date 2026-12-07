class_name HSMineshaft
extends RefCounted
## The forgotten coal mine under the bank as a mineshaft (#863): its timbering,
## its rock, its rails and its lamps, from the cellar's boarded doorway to the
## chamber under the vault. The kit is tools/blender/build_hs_mineshaft.py
## (assets/models/high_street/hs_mineshaft.glb, read by HSArtProps; kinds `ms_*`).
##
## The plan, as a working (HSRooms keeps the rooms, HSMineBreach the inclines):
## - MIN, the pit bottom: a cavern round the foot of the old winding shaft (the
##   coal hoist, daylight down it: the one cold light), the haulage road's rail
##   from its buffer north and round to the east, a junction into a side working
##   that fell in, and the bank's foundation poured down its east side.
## - TUN, the squeeze: the roof came down across the road; a crawl along the
##   rail under low sets, past the fall.
## - HED, the incline's head, and the incline down through INC: a tall sloping
##   road under A-frames, the rail and its haulage rope down the middle.
## - INC's landing, then the stope: the second incline is a timber trestle down
##   an old worked-out stope, open to the stall below on one side.
## - DRF: the trestle's foot, the stall beside and under it (a dead end), the
##   rail's turn south into the bank's footing, the way round it.
## - UVL, under the vault: the old working whose roof the bank's builders
##   replaced with the vault's own floor (HSMineBreachArt's concrete), its props
##   sawn off short.
##
## Two halves. build() is the play space, the same with or without the kit:
## every gallery is lined (linings(): an unseen box in front of each wall, flush
## with the sets' posts, so a gallery is a smooth 2.6 m wide whatever the rock
## does behind), the fall, the cave-in, the tubs and the trestle's guards are
## plain boxes, and the lamps are lights. dress() is the look, drawn only when
## the kit is in the build: rock modules on every lining, roofs, sets, rails
## and the things left behind, gathered into HSCellarArt's meshes.
## Plan space, unmirrored; the level's helpers mirror.
##
## Third pass (#872). The coal seam is its own strip (SEAM) along the foot of
## every rock lining, level in a gallery and dipping with the two inclines, so
## it is one unbroken band from the pit bottom to the chamber. And the timber
## holds the roof: a set's cap is tight under the rock (SET_RISE; roof_over()),
## boards run from cap to cap (LAGGING), packs are wedged at the head, and under
## the vault the sawn-off props carry what is left of the old roof while the
## bank's slab bears on its own footing.

const KIT := "res://assets/models/high_street/hs_mineshaft.glb"
const TEXTURES := "res://assets/textures/high_street/"
const SHEET := "hs_mineshaft_paint"
const PAINT := "shaft"
const COLD := "cold"
## How much of the atlas's painted value the material keeps (as HSArtProps.VALUE).
const VALUE := 0.8
const B1 := -3.7
const B2 := -7.4
const B3 := -11.1
## A wall's face off its room line.
const FACE := Level.WALL_T / 2.0
## How far a lining stands off its wall's face, by family.
## A "bulge" (#870) is rock a deep lining's depth out of a thin wall, between two props, BULGE_H high.
const DEPTH := {"deep": 0.55, "low": 0.55, "thin": 0.15, "concrete": 0.1, "bulge": 0.55}
## The rock modules of each family (2 m long; a wall 2.7 m high, a low one 1.4, a top 1.0, the concrete 3.2,
## a bulge 2.2). A thin wall's rock is coursed blocks; the others' are faceted masses.
const WALLS := {"deep": ["ms_wall_a", "ms_wall_b", "ms_wall_c", "ms_wall_d", "ms_wall_e", "ms_wall_f"],
	"thin": ["ms_wall_thin_a", "ms_wall_thin_b", "ms_wall_thin_c", "ms_wall_thin_d"],
	"low": ["ms_wall_low_a", "ms_wall_low_b", "ms_wall_low_c"], "concrete": ["ms_concrete_wall", "ms_concrete_wall_b"],
	"bulge": ["ms_wall_bulge_a", "ms_wall_bulge_b", "ms_wall_bulge_c"]}
const TOPS := {"deep": ["ms_wall_top_a", "ms_wall_top_b", "ms_wall_top_c"], "thin": ["ms_wall_top_thin", "ms_wall_top_thin_b"]}
const MOD := 2.0
const WALL_H := 2.7
const LOW_H := 1.4
const TOP_H := 1.0
const CONCRETE_H := 3.2
const BULGE_H := 2.2
## A family's module's height as modelled.
const MODEL_H := {"deep": WALL_H, "thin": WALL_H, "low": LOW_H, "concrete": CONCRETE_H, "bulge": BULGE_H}
## A bulge's rock is modelled this high and laid as it is: its top blocks run on up to its lining's top.
const BULGE_MODEL_H := 2.05
## The bank's foundation down the pit bottom's east side, module by module from the south: the old pit's
## brick lining left in as its shutter at both ends, plain shuttered concrete where the hoist's panel hangs.
const CONCRETE_RUN: Array[String] = ["ms_concrete_wall_brick", "ms_concrete_wall", "ms_concrete_wall_b", "ms_concrete_wall_brick"]
## Where the seam was worked back: [the lining's o, its line, a point along it, its foot (plan y), the kind].
const CUTS := [
	["v", -29.0, -31.75, B1, "ms_wall_cut_a"],  # the pit bottom's west side, by the pack
	["h", -38.0, -25.75, B1, "ms_wall_cut_b"],  # the haulage road's south side, on the turn
	["h", -38.0, -9.0, B2, "ms_wall_cut_a"],  # the landing
	["h", -38.0, 0.75, B3, "ms_wall_cut_b"],  # the trestle's foot
	["h", -32.0, -8.35, B3, "ms_wall_bulge_cut"],  # under the vault
]
## The coal seam (#872): its own piece, a strip 2 m long laid along the foot of every lining at one height
## (the kit's SEAM over the piece's origin), standing proud of all the rock: on a deep lining, on a thin one.
## Level in the galleries; down the two inclines it dips with the road (linings()' `seam`), so it is one band
## from the pit bottom to the chamber under the vault.
const SEAM := "ms_seam"
const SEAM_THIN := "ms_seam_thin"
const ROOFS: Array[String] = ["ms_roof_a", "ms_roof_b", "ms_roof_c", "ms_roof_d", "ms_roof_e"]
## The bay that sits on a cap, a pack or a prop's head: one flat bed (#872: the timber holds the roof).
const ROOF_SEATS: Array[String] = ["ms_roof_seat", "ms_roof_seat_b"]
## A set's cap's top over its sill, by kind: where the roof's rock sits.
const SET_RISE := {"ms_frame_a": 2.94, "ms_frame_b": 2.65, "ms_frame_low": 1.3, "ms_frame_low_broken": 1.3}
## The lagging over the caps from one set to the next, and how thick its boards lie between cap and rock.
const ROOF_LAGGING := "ms_roof_lagging"
const BOARD := 0.045
## Which sets it runs between: [the one set's sill (plan), the other's, its width against the model's 2.9 m].
const LAGGING := [
	[Vector3(MAIN_X, B1, -33.0), Vector3(MAIN_X, B1, -29.2), 1.0],
	[Vector3(-21.4, B1, SQUEEZE_Z), Vector3(-20.0, B1, SQUEEZE_Z), 0.6],
	[Vector3(-20.0, B1, SQUEEZE_Z), Vector3(-18.6, B1, SQUEEZE_Z), 0.6],
	[Vector3(-16.5, B1 - 1.5 * FALL, -36.0), Vector3(-14.0, B1 - 4.0 * FALL, -36.0), 1.0],
	[Vector3(-14.0, B1 - 4.0 * FALL, -36.0), Vector3(-11.5, B1 - 6.5 * FALL, -36.0), 1.0],
	[Vector3(-11.5, B1 - 6.5 * FALL, -36.0), Vector3(-9.0, B2, -36.0), 1.0],
]
## A bay that has come down onto its lagging, and the bays that have (plan x, z; only where the roof hangs full).
const ROOF_SAG := "ms_roof_sag"
const SAGS: Array[Vector2] = [Vector2(-23.4, -32.2), Vector2(-25.8, -37.3), Vector2(1.5, -35.7)]
## How far a roof module hangs as modelled (m), and the least a bay hangs over something that stands under it.
## How far a thin lining's rubble lies out from its wall's face (the kit's ms_skirt_thin_*).
const SKIRT_THIN_OUT := 0.32
const ROOF_HANG := 0.85
const ROOF_MIN := 0.15
const ROOF_X := 2.0
const ROOF_Z := 1.3
## The pit bottom's height under its old ceiling (HSCellarArt.CEIL), the chamber's under the vault.
const CAVERN_H := 3.15
const CHAMBER_H := 2.7
## The haulage road: the main line's x up the pit bottom, the road's z east from there.
const MAIN_X := -25.5
const TRACK_Z := -36.4
## The drift's line south from the trestle's foot (x).
const DRIFT_X := 1.4
## The squeeze's middle (z): between the lining and the fall, under the low sets.
const SQUEEZE_Z := -36.575
## An incline's fall per metre, its slope (atan), and its length against its run.
const FALL := 3.7 / 8.0
const TILT := 0.4332
const STRETCH := 1.1018
## A set's posts off its middle, and a post's thickness (the kit's).
const POST_X := 1.43
const POST_T := 0.26
## The trestle (HSMineBreach's lower incline): its open edge.
const TRESTLE_EDGE := -35.5
const C_ROCK := Color(0.27, 0.24, 0.21)
const C_TIMBER := Color(0.45, 0.27, 0.13)
const C_COAL := Color(0.07, 0.07, 0.075)
const LAMP_COLOUR := Color(1.0, 0.7, 0.38)
const LAMP_RANGE := 6.5
const LAMP_ENERGY := 1.0
## The lanterns throw shadows: the rock's masses shade each other and the sets stripe the road (#863).
const LAMP_SHADOWS := true
## Which ones: a steady lantern a length (the pit bottom, the squeeze's mouth, the landing, the drift); the rest only light (2 ms a frame for all eleven, measured).
const SHADOW_LAMPS: Array[String] = ["MineLamp1", "MineLamp3", "MineLamp5", "MineLamp8"]
const COLD_COLOUR := Color(0.55, 0.75, 1.0)
## The dark behind the rock: a skin on every lined wall, so no crack between two modules shows the wall.
const C_BACKING := Color(0.06, 0.05, 0.045)
const BACKING_T := 0.016
## The same on the two faces of the doorway into the chamber under the vault: [centre (plan), size].
const JAMBS := [[Vector3(-1.0, B3 + 1.75, -31.0 + BACKING_T / 2.0), Vector3(0.62, 3.5, BACKING_T)],
	[Vector3(-1.0, B3 + 1.75, -29.0 - BACKING_T / 2.0), Vector3(0.62, 3.5, BACKING_T)]]

## The sets: [kind, foot (plan), yaw]. A set stands across x; yaw 90 turns it across a road that runs east.
const FRAMES := [
	["ms_frame_a", Vector3(MAIN_X, B1, -29.2), 0.0],
	["ms_frame_a", Vector3(MAIN_X, B1, -33.0), 0.0],
	["ms_frame_a", Vector3(-28.6, B1, -30.0), 90.0],  # the side working's mouth
	["ms_frame_a", Vector3(-22.7, B1, -36.0), 90.0],  # the last full set before the fall
	["ms_frame_low", Vector3(-21.4, B1, SQUEEZE_Z), 90.0],
	["ms_frame_low_broken", Vector3(-20.0, B1, SQUEEZE_Z), -90.0],  # its kicked-out prop under the fall
	["ms_frame_low", Vector3(-18.6, B1, SQUEEZE_Z), 90.0],
	["ms_frame_a", Vector3(-16.5, B1 - 1.5 * FALL, -36.0), 90.0],
	["ms_frame_a", Vector3(-14.0, B1 - 4.0 * FALL, -36.0), 90.0],
	["ms_frame_a", Vector3(-11.5, B1 - 6.5 * FALL, -36.0), 90.0],
	["ms_frame_a", Vector3(-9.0, B2, -36.0), 90.0],
	["ms_frame_b", Vector3(1.0, B3, -33.6), 0.0],
	["ms_frame_b", Vector3(1.0, B3, -28.75), 0.0],
]
## The rail: [kind, where (plan), yaw, its length against the model's]. A length runs along z; the curve
## turns right from north to east about a 1.5 m radius.
const TRACK := [
	["ms_track", Vector3(MAIN_X, B1, -28.9), 0.0, 1.0],
	["ms_track", Vector3(MAIN_X, B1, -30.9), 0.0, 1.0],
	["ms_track", Vector3(MAIN_X, B1, -32.9), 0.0, 1.0],
	["ms_track_1m", Vector3(MAIN_X, B1, -34.4), 0.0, 1.0],
	["ms_track_curve", Vector3(MAIN_X, B1, -34.9), 0.0, 1.0],
	["ms_track", Vector3(-23.0, B1, TRACK_Z), 90.0, 1.0],
	["ms_track_buckled", Vector3(-21.0, B1, TRACK_Z), 90.0, 1.0],
	["ms_track", Vector3(-19.0, B1, TRACK_Z), 90.0, 1.0],
	# the junction: a turn off the main line west into the side working
	["ms_track_curve", Vector3(MAIN_X, B1, -31.5), 180.0, 1.0],
	["ms_track", Vector3(-28.0, B1, -30.0), 90.0, 1.0],
	["ms_track", Vector3(-9.0, B2, TRACK_Z), 90.0, 1.0],
	# the trestle's foot: round to the south, into the bank's footing; a length left beyond it
	["ms_track_curve", Vector3(-0.1, B3, TRACK_Z), -90.0, 1.0],
	["ms_track", Vector3(DRIFT_X, B3, -33.9), 0.0, 1.0],
	["ms_track_1m", Vector3(DRIFT_X, B3, -32.7), 0.0, 0.4],
	["ms_track", Vector3(DRIFT_X, B3, -29.6), 0.0, 0.9],
]
## The roofs: [plan rect, the rock's height (plan y), how deep it hangs against the model's ROOF_HANG].
## (#872: no bay hangs lower than the boards on the caps of the sets under it: the rock hangs heavy up into
## the roof, between the beds, not down past the timber that holds it.)
const ROOF := [
	[Rect2(-29, -34, 7, 7.6), B1 + 3.42, 0.51],
	[Rect2(-27, -38, 5, 4), B1 + 3.42, 0.51],
	[Rect2(-32, -31, 3, 2), B1 + 2.96, 0.6],
	[Rect2(-22, -38, 4, 4), B1 + 1.525, 0.21],
	[Rect2(-10, -38, 10, 4), B2 + 3.46, 0.56],
	[Rect2(-9, -38, 1, 4), B3 + 3.46, 0.3],
	[Rect2(0, -38, 3, 4), B3 + 3.14, 0.52],
	[Rect2(-1, -34, 4, 6), B3 + 3.14, 0.52],
]
## What stands up through a roof (plan rects): the bank's footing in the drift.
const ROOF_HOLES: Array[Rect2] = [Rect2(0.6, -32.7, 2.6, 2.4)]
## How high over the upper incline's road its roof runs.
const INCLINE_ROOF := 3.28
## The upper incline's roof in bays down the slope: [from x, to x, over a set]. A metre over each set sits on its
## cap (and its boards); the bays between hang on the lagging.
const INCLINE_BAYS := [[-18.0, -17.0, false], [-17.0, -16.0, true], [-16.0, -14.5, false], [-14.5, -13.5, true], [-13.5, -12.0, false],
	[-12.0, -11.0, true], [-11.0, -10.0, false]]
## Solid things: [node name, centre (plan), size, yaw]. Boxes, unseen when the kit draws them.
const SOLIDS := [
	["MineRoofFall", Vector3(-20.0, B1 + 0.65, -35.0), Vector3(3.0, 1.3, 1.7), 0.0],
	["MineCaveIn", Vector3(-30.7, B1 + 1.0, -30.0), Vector3(2.3, 2.0, 1.7), 0.0],
	["CoalTub", Vector3(MAIN_X, B1 + 0.6, -28.9), Vector3(0.98, 1.2, 1.5), 0.0],
	["CoalTub", Vector3(DRIFT_X, B3 + 0.6, -29.7), Vector3(0.98, 1.2, 1.5), 0.0],
	["CoalTubTipped", Vector3(-23.85, B1 + 0.42, -31.78), Vector3(0.95, 0.84, 1.5), 15.0],
	["MineCrib", Vector3(-27.75, B1 + 1.55, -32.75), Vector3(0.9, 3.1, 0.9), 0.0],
	["MineCrib", Vector3(-22.8, B1 + 1.55, -33.5), Vector3(0.9, 3.1, 0.9), 0.0],
	["MineCrib", Vector3(-7.8, B3 + 0.57, -34.9), Vector3(0.9, 1.14, 0.9), 0.0],
	["MineCrib", Vector3(-2.0, B3 + 1.1, -31.2), Vector3(0.9, 2.2, 0.9), 0.0],
	# the old set the bank's footing was poured onto, in the nook east of the rail (#870)
	["MineCrush", Vector3(2.265, B3 + 0.6, -32.63), Vector3(0.8, 1.2, 0.25), 0.0],
	["CoalHeapPit", Vector3(-23.3, B1 + 0.2, -27.35), Vector3(1.2, 0.4, 0.9), 0.0],
	["MineBarrier", Vector3(MAIN_X, B1 + 0.8, -27.39), Vector3(1.8, 1.6, 0.44), 0.0],
	["MineBuffer", Vector3(MAIN_X, B1 + 0.3, -27.8), Vector3(1.3, 0.6, 0.4), 0.0],
	["MineBuffer", Vector3(DRIFT_X, B3 + 0.3, -28.55), Vector3(1.3, 0.6, 0.4), 0.0],
	["MinePost", Vector3(MAIN_X - POST_X, B1 + 1.5, -29.2), Vector3(POST_T, 3.0, POST_T), 0.0],
	["MinePost", Vector3(MAIN_X + POST_X, B1 + 1.5, -29.2), Vector3(POST_T, 3.0, POST_T), 0.0],
	["MinePost", Vector3(MAIN_X - POST_X, B1 + 1.5, -33.0), Vector3(POST_T, 3.0, POST_T), 0.0],
	["MinePost", Vector3(MAIN_X + POST_X, B1 + 1.5, -33.0), Vector3(POST_T, 3.0, POST_T), 0.0],
	# the lamp posts by the trestle, up from the stall's floor
	["MinePost", Vector3(-6.3, B3 + 2.55, -35.36), Vector3(POST_T, 5.1, POST_T), 0.0],
	["MinePost", Vector3(-2.6, B3 + 1.55, -35.36), Vector3(POST_T, 3.1, POST_T), 0.0],
	# the stockpile under the trestle's low end, so nobody wedges in under the deck
	["CoalStockpile", Vector3(-4.0, B3 + 0.725, TRACK_Z), Vector3(1.6, 1.45, 1.8), 0.0],
	["CoalStockpile", Vector3(-2.4, B3 + 0.35, TRACK_Z), Vector3(1.6, 0.7, 1.8), 0.0],
	["CoalStockpile", Vector3(-1.1, B3 + 0.125, TRACK_Z), Vector3(1.0, 0.25, 1.8), 0.0],
	# the landing's edge over the stall, beside the trestle's head
	["ShaftGuard", Vector3(-7.94, B2 + 0.55, -34.9), Vector3(0.12, 1.1, 1.2), 0.0],
]
## The trestle's guard down its open side: from, to (the deck's edge, plan), its height.
const GUARD := [Vector3(-8.0, B2, TRESTLE_EDGE - 0.05), Vector3(-2.0, B2 - 6.0 * FALL, TRESTLE_EDGE - 0.05), 1.1]
## What the kit draws besides: [kind, where (plan), yaw, scale].
const PROPS := [
	# the pit bottom
	["ms_shaft_collar", Vector3(-23.0, B1, -29.5), 90.0, Vector3.ONE],
	["ms_buffer", Vector3(MAIN_X, B1 + 0.022, -27.9), 0.0, Vector3.ONE],
	["ms_pole", Vector3(MAIN_X - 0.78, B1, -27.46), 0.0, Vector3(1, 0.62, 1)],  # the barrier the notice is nailed to (plain posts: they hold a board, not the roof)
	["ms_pole", Vector3(MAIN_X + 0.78, B1, -27.46), 90.0, Vector3(1, 0.62, 1)],
	["ms_tub", Vector3(MAIN_X, B1, -28.9), 0.0, Vector3.ONE],
	["ms_tub_tipped", Vector3(-24.3, B1 + 0.09, -31.9), 15.0, Vector3.ONE],
	["ms_crib_tall", Vector3(-27.75, B1, -32.75), 0.0, Vector3(1, 1.35, 1)],
	["ms_crib_tall", Vector3(-22.8, B1, -33.5), 90.0, Vector3(1, 1.35, 1)],
	["ms_coal_pile", Vector3(-23.3, B1, -27.35), 30.0, Vector3(0.85, 0.85, 0.85)],
	["ms_tools", Vector3(-27.75, B1, -32.22), 0.0, Vector3.ONE],
	["ms_tally_board", Vector3(-24.09, B1 + 1.5, -29.06), 0.0, Vector3.ONE],
	["ms_canary_cage", Vector3(MAIN_X, B1 + 2.275, -33.02), 0.0, Vector3.ONE],
	["ms_puddle", Vector3(-27.5, B1, -28.3), 20.0, Vector3.ONE],
	["ms_puddle", Vector3(-24.3, B1, -34.3), 100.0, Vector3.ONE],
	["ms_cavein", Vector3(-30.4, B1, -30.0), 0.0, Vector3.ONE],
	["ms_post", Vector3(-26.33, B1, -33.33), 20.0, Vector3(1, 1.19, 1)],  # the corners the rock turns
	["ms_post", Vector3(-22.32, B1, -34.72), 60.0, Vector3(1, 1.19, 1)],
	# the squeeze
	["ms_roof_fall", Vector3(-20.0, B1, -35.0), 180.0, Vector3.ONE],
	["ms_safety_lamp", Vector3(-19.9, B1, -37.12), 0.0, Vector3.ONE],
	# the landing
	["ms_handrail", Vector3(-7.94, B2, -34.9), 90.0, Vector3(0.6, 1, 1)],
	# the stope: the trestle's bents and lamp posts, the stockpile under its low end, the stall
	["ms_trestle_bent", Vector3(-7.0, B3, TRACK_Z), 0.0, Vector3(1, 0.98, 1)],
	["ms_trestle_bent", Vector3(-5.0, B3, TRACK_Z), 0.0, Vector3(1, 0.67, 1)],
	["ms_trestle_bent_short", Vector3(-3.0, B3, TRACK_Z), 0.0, Vector3(1, 0.745, 1)],
	# the lamp standards beside the trestle: plain poles with an arm, not roof props (#872)
	["ms_pole", Vector3(-6.3, B3, -35.36), 0.0, Vector3(1, 1.96, 1)],
	["ms_lamp_arm", Vector3(-6.3, B3 + 2.6 * 1.96, -35.36), 0.0, Vector3.ONE],
	["ms_pole", Vector3(-2.6, B3, -35.36), 0.0, Vector3(1, 1.19, 1)],
	["ms_lamp_arm", Vector3(-2.6, B3 + 2.6 * 1.19, -35.36), 0.0, Vector3.ONE],
	["ms_coal_pile", Vector3(-4.05, B3, -36.42), 0.0, Vector3(0.9, 2.2, 1.15)],
	["ms_coal_pile", Vector3(-2.2, B3, -36.42), 180.0, Vector3(0.9, 0.95, 1.15)],
	["ms_chock_pile", Vector3(-7.8, B3, -34.9), 0.0, Vector3.ONE],  # a store of chocks, not a pack: it holds nothing up
	["ms_tools", Vector3(-7.27, B3, -34.9), 90.0, Vector3.ONE],
	["ms_safety_lamp", Vector3(-6.6, B3, -34.6), 0.0, Vector3.ONE],
	["ms_coal_pile", Vector3(-5.4, B3, -34.85), 70.0, Vector3(0.55, 0.55, 0.55)],
	["ms_puddle", Vector3(-3.0, B3, -34.9), 0.0, Vector3.ONE],
	# the trestle's foot and the drift
	["ms_coal_pile", Vector3(2.05, B3, -36.75), 200.0, Vector3(0.8, 0.8, 0.8)],
	["ms_tub", Vector3(DRIFT_X, B3, -29.7), 0.0, Vector3.ONE],
	["ms_buffer", Vector3(DRIFT_X, B3 + 0.022, -28.7), 0.0, Vector3.ONE],
	["ms_crushed_set", Vector3(2.265, B3, -32.49), 180.0, Vector3(0.85, 1, 1)],  # a hand deep against the footing: the cutters' spot (HSRouteProps) lies in front
	# under the vault: the props the bank's builders sawed off, the rock bulging between them, the rail's ends, a pack
	# (#872: every one of them holds rock. The stub caps carry what is left of the old roof along the north and
	# west walls (LIP_HANG under the vault's slab); the south wall's props and the pack by the doorway carry the rock
	# bench the vault's footing was cast onto. The bank's slab bears on
	# its own girders, padstones and footing, never on the timber.)
	["ms_stub_cap", Vector3(-7.2, B3, -26.43), 180.0, Vector3(1, 0.88, 1)],
	["ms_stub_cap", Vector3(-11.4, B3, -26.43), 180.0, Vector3(1, 0.88, 1)],
	["ms_stub_cap", Vector3(-14.02, B3, -29.2), 90.0, Vector3(1, 0.88, 1)],
	["ms_roof_lip", Vector3(-7.2, B3 + CHAMBER_H, -26.075), 180.0, Vector3.ONE],
	["ms_roof_lip", Vector3(-11.4, B3 + CHAMBER_H, -26.075), 180.0, Vector3.ONE],
	["ms_roof_lip", Vector3(-14.925, B3 + CHAMBER_H, -29.2), 90.0, Vector3.ONE],
	["ms_post", Vector3(-13.0, B3, -31.57), 0.0, Vector3(1, 0.7, 1)],
	["ms_post", Vector3(-9.9, B3, -31.57), 50.0, Vector3(1, 0.7, 1)],
	["ms_post", Vector3(-6.8, B3, -31.57), 110.0, Vector3(1, 0.7, 1)],
	["ms_post", Vector3(-3.7, B3, -31.57), 20.0, Vector3(1, 0.7, 1)],
	["ms_roof_lip", Vector3(-13.0, B3 + BULGE_H, -31.925), 0.0, Vector3(0.5, 0.84, 0.75)],
	["ms_roof_lip", Vector3(-9.9, B3 + BULGE_H, -31.925), 0.0, Vector3(0.5, 0.84, 0.75)],
	["ms_roof_lip", Vector3(-6.8, B3 + BULGE_H, -31.925), 0.0, Vector3(0.5, 0.84, 0.75)],
	["ms_roof_lip", Vector3(-3.7, B3 + BULGE_H, -31.925), 0.0, Vector3(0.5, 0.84, 0.75)],
	["ms_lagging", Vector3(-9.3, B3, -25.84), 180.0, Vector3(2.0, 0.9, 1)],  # behind the two props, from one to the other
	# the pack by the doorway carries the end of the same rock bench the south wall's props do; the vault's
	# corbels sit on the bench, not on the timber
	["ms_crib_tall", Vector3(-2.0, B3, -31.2), 0.0, Vector3(1, 0.791, 1)],
	["ms_roof_lip", Vector3(-2.0, B3 + BULGE_H, -31.925), 0.0, Vector3(0.5, 0.84, 1.6)],
	# the pit bottom: a slab down on the last full set's tie
	["ms_roof_slab_b", Vector3(-22.72, B1 + 2.475, -36.45), 90.0, Vector3.ONE],
]
## The bank's footing in the drift (HSMineBreach's BankFooting box: 2.05 x 3.4 x 2.0), drawn from this kit.
const FOOTING := "ms_footing"
const FOOTING_AT := Vector3(1.825, B3, -31.5)
## The lamps: [node name, the hook it hangs from (plan), flickers]. A lantern hangs 0.44 m.
const LAMPS := [
	["MineLamp1", Vector3(MAIN_X, B1 + 2.275, -29.22), false],
	["MineLamp2", Vector3(-28.62, B1 + 2.275, -30.0), true],
	["MineLamp3", Vector3(-22.72, B1 + 2.275, -36.0), false],
	["MineLamp4", Vector3(-14.02, B1 - 4.0 * FALL + 2.275, -36.0), true],
	["MineLamp5", Vector3(-9.02, B2 + 2.275, -36.0), false],
	["MineLamp6", Vector3(-6.3, B3 + 2.6 * 1.96 - 0.2, -35.12), false],
	["MineLamp7", Vector3(-2.6, B3 + 2.6 * 1.19 - 0.2, -35.12), true],
	["MineLamp8", Vector3(1.0, B3 + 2.295, -33.6), false],
	["MineLamp9", Vector3(1.0, B3 + 2.295, -28.75), true],
	["MineLamp10", Vector3(-7.2, B3 + 2.02, -26.93), false],
	["MineLamp11", Vector3(-13.52, B3 + 2.02, -29.2), true],
]
## Low lights that throw no shadow (#872): [node name, where (plan), colour, energy, range]. One on the chamber's
## west end, whose north wall no lantern reached; one each on two faces where the seam was worked back, so
## the cut coal shines.
const FILLS := [
	["ChamberFillLight", Vector3(-12.4, B3 + 1.7, -27.9), LAMP_COLOUR, 0.55, 4.0],
	["SeamGlowLight", Vector3(-27.6, B1 + 0.75, -31.75), Color(1.0, 0.82, 0.6), 0.42, 2.6],
	["SeamGlowLight", Vector3(-9.0, B2 + 0.75, -36.7), Color(1.0, 0.82, 0.6), 0.42, 2.6],
]
## The lantern over the incline's road hangs a little short, for the headroom under it.
const SQUAT_LAMP := "MineLamp4"
## The cold lights: [node name, where (plan), energy, range]: the daylight down the old winding shaft, and
## the two safety lamps left burning blue.
const COLD_LIGHTS := [
	["MineShaftLight", Vector3(-23.0, B1 + 2.45, -29.5), 1.1, 4.2],
	["SafetyLampLight", Vector3(-19.9, B1 + 0.3, -37.12), 0.5, 3.0],
	["SafetyLampLight", Vector3(-6.6, B3 + 0.3, -34.6), 0.5, 3.0],
]


## Whether the kit and its atlas are in the build.
static func available() -> bool:
	return ResourceLoader.exists(KIT) and ResourceLoader.exists(TEXTURES + SHEET + ".png")


## Whether the mine is drawn from the kit (not in a greybox-only build).
static func on() -> bool:
	return available() and not HSCellarArt.greybox_only


## Whether `kind` is drawn from the kit.
static func has(kind: String) -> bool:
	if not on():
		return false
	register()
	return HSArtProps.has(kind)


## Hands HSArtProps this kit's materials: its swatch atlas and the cold glow (the lamps' flame is the
## cellar kit's). Safe to call again.
static func register() -> void:
	if HSArtProps._materials.has(PAINT) or not available():
		return
	HSCellarArt.register()
	var paint := StandardMaterial3D.new()
	paint.albedo_texture = load(TEXTURES + SHEET + ".png")
	paint.albedo_color = Color(VALUE, VALUE, VALUE)
	var orm_path := TEXTURES + SHEET + "_orm.png"
	if ResourceLoader.exists(orm_path):
		var orm: Texture2D = load(orm_path)
		paint.roughness = 1.0
		paint.roughness_texture = orm
		paint.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN
		paint.metallic = 1.0
		paint.metallic_texture = orm
		paint.metallic_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_BLUE
	else:
		paint.roughness = 0.85
	HSArtProps._materials[PAINT] = paint
	var cold := StandardMaterial3D.new()
	cold.albedo_color = Color(0.7, 0.86, 1.0)
	cold.emission_enabled = true
	cold.emission = COLD_COLOUR
	cold.emission_energy_multiplier = 2.4
	cold.cull_mode = BaseMaterial3D.CULL_DISABLED
	HSArtProps._materials[COLD] = cold


## The upper incline's road at plan x (its head at -18, its foot at -10). Pure.
static func road_y(x: float) -> float:
	return B1 - clampf(x + 18.0, 0.0, 8.0) * FALL


## The trestle's deck at plan x (its head at -8, its foot at 0). Pure.
static func deck_y(x: float) -> float:
	return B2 - clampf(x + 8.0, 0.0, 8.0) * FALL


## Every lining: {o ("h": the wall runs along x at z = line; "v": along z at x = line), line, a, b (its run),
## sgn (the gallery's side of the line), fam (DEPTH's), y0, y1 (plan heights), off (the wall's face off the
## line), skirt (rubble at its foot), seam ("level": the seam's strip runs along its foot; "upper", "lower": it
## dips with that incline's road; "": none)}. Pure.
static func linings() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var pit := B1 + CAVERN_H
	var crawl := B1 + HSShell.CRAWL_H
	# The pit bottom (MIN): rock, the bank's foundation down its east side, the side working.
	_r(out, "v", -29, -34, -31, 1, "deep", B1, pit)
	_r(out, "v", -29, -29, -26.4, 1, "thin", B1, pit, FACE, false)  # thin by the boarded doorway: its way stays clear
	_r(out, "h", -26, -26.75, -22, -1, "deep", B1, pit)
	_r(out, "v", -22, -34, -26, -1, "concrete", B1, pit)
	_r(out, "h", -34, -29, -26.3, 1, "deep", B1, pit)
	_r(out, "v", -27, -38, -33.3, 1, "deep", B1, pit)
	_r(out, "h", -38, -27, -22, 1, "deep", B1, pit)
	_r(out, "h", -31, -32, -28.3, 1, "thin", B1, B1 + 2.78)
	_r(out, "h", -29, -32, -28.7, -1, "thin", B1, B1 + 2.78)
	_r(out, "v", -32, -31, -29, 1, "concrete", B1, B1 + 2.78)
	# The squeeze (TUN), and the rock over its two mouths.
	_r(out, "h", -38, -22, -18, 1, "low", B1, crawl)
	_r(out, "h", -34, -22.25, -18, -1, "low", B1, crawl)
	_r(out, "v", -22, -38, -34, -1, "deep", crawl, pit, 0.0, false, "")
	_r(out, "v", -18, -38, -34, 1, "deep", crawl, B1 + Level.WALL_H, 0.0, false, "")
	# The incline (HED over INC): its sides from the landing's floor to the head's roof.
	_r(out, "h", -38, -18, -10, 1, "deep", B2, B1 + Level.WALL_H, FACE, false, "upper")
	_r(out, "h", -34, -18, -10, -1, "deep", B2, B1 + Level.WALL_H, FACE, false, "upper")
	# The landing, then the stope the trestle goes down (INC over DRF), and the rock over the trestle's foot.
	_r(out, "h", -38, -10, -8, 1, "deep", B2, B2 + Level.WALL_H)
	_r(out, "h", -34, -10, -8, -1, "deep", B2, B2 + Level.WALL_H)
	_r(out, "h", -38, -8, 0, 1, "deep", B3, B2 + Level.WALL_H, FACE, false, "lower")
	_r(out, "h", -34, -8, -0.7, -1, "thin", B3, B2 + Level.WALL_H, FACE, true, "lower")
	_r(out, "v", 0, -38, -34, -1, "deep", B2 - 0.2, B2 + Level.WALL_H, FACE, false, "")
	_r(out, "h", -38, -9, -8, 1, "deep", B3, B3 + Level.WALL_H, FACE, true, "")  # under the landing: the seam has dipped past overhead
	_r(out, "h", -34, -9, -8, -1, "thin", B3, B3 + Level.WALL_H, FACE, true, "")
	_r(out, "v", -9, -38, -34, 1, "deep", B3, B3 + Level.WALL_H, FACE, true, "")
	# The drift (DRF): the trestle's foot, the turn south, the way round the bank's footing.
	_r(out, "h", -38, 0, 3, 1, "deep", B3, B3 + Level.WALL_H)
	_r(out, "v", 3, -38, -32.5, -1, "thin", B3, B3 + Level.WALL_H)
	_r(out, "v", 3, -30.5, -28, -1, "thin", B3, B3 + Level.WALL_H)
	_r(out, "v", -1, -34.3, -31, 1, "thin", B3, B3 + Level.WALL_H)
	_r(out, "v", -1, -29, -28, 1, "thin", B3, B3 + Level.WALL_H)
	_r(out, "h", -28, -1, 3, -1, "thin", B3, B3 + Level.WALL_H)
	# Under the vault (UVL): thin, round what stands there already.
	_r(out, "v", -15, -32, -26, 1, "thin", B3, B3 + CHAMBER_H)
	_r(out, "h", -32, -15, -1, 1, "thin", B3, B3 + CHAMBER_H)
	_r(out, "h", -26, -15, -1, -1, "thin", B3, B3 + CHAMBER_H)
	_r(out, "v", -1, -32, -31, -1, "thin", B3, B3 + CHAMBER_H)
	_r(out, "v", -1, -29, -26, -1, "thin", B3, B3 + CHAMBER_H)
	# The chamber's rock bulging between its props (#870): along the south wall under the vault's footing, clear
	# of the coal heap, the pack by the doorway and the walk to the crates; and the west end between the heap
	# and the rail. In front of the thin linings above, which stay.
	for run: Array in [[-12.7, -10.2], [-9.6, -7.1], [-6.5, -4.0]]:
		_r(out, "h", -32, run[0], run[1], 1, "bulge", B3, B3 + BULGE_H)
	_r(out, "v", -15, -30.1, -28.15, 1, "bulge", B3, B3 + BULGE_H)
	return out


static func _r(out: Array[Dictionary], o: String, line: float, a: float, b: float, sgn: int, fam: String, y0: float, y1: float,
		off := FACE, skirt := true, seam := "level") -> void:
	out.append({"o": o, "line": line, "a": a, "b": b, "sgn": sgn, "fam": fam, "y0": y0, "y1": y1, "off": off,
		"skirt": skirt and fam in ["deep", "thin", "bulge"], "seam": seam if fam != "concrete" else ""})


## A lining's box (plan): from its wall's face out by its family's depth. Pure.
static func lining_box(r: Dictionary) -> AABB:
	var depth: float = DEPTH[r.fam]
	var near: float = float(r.line) + int(r.sgn) * float(r.off)
	var far: float = near + int(r.sgn) * depth
	var lo := minf(near, far)
	if r.o == "h":
		return AABB(Vector3(r.a, r.y0, lo), Vector3(float(r.b) - float(r.a), float(r.y1) - float(r.y0), depth))
	return AABB(Vector3(lo, r.y0, r.a), Vector3(depth, float(r.y1) - float(r.y0), float(r.b) - float(r.a)))


## The play space: the linings, the solid things, the trestle's guard, the lamps' lights. The same bodies
## with or without the kit (seen as plain boxes without it).
static func build(lvl: Level) -> void:
	var seen := not on()
	for r in linings():
		var box := lining_box(r)
		_solid(lvl, "MineLining", box.get_center(), box.size, 0.0, seen, C_ROCK)
	for s: Array in SOLIDS:
		var n: String = s[0]
		var colour := C_TIMBER
		if n.begins_with("Coal"):  # i18n-ignore (a node name)
			colour = C_COAL
		elif n == "MineRoofFall" or n == "MineCaveIn":
			colour = C_ROCK
		_solid(lvl, n, s[1], s[2], s[3], seen and n != "CoalStockpile" and n != "ShaftGuard", colour)
	_guard(lvl, seen)
	for l: Array in LAMPS:
		_light(lvl, l[0], (l[1] as Vector3) + Vector3(0, -0.3, 0), LAMP_COLOUR, LAMP_ENERGY, LAMP_RANGE, l[2])
	for c: Array in COLD_LIGHTS:
		_light(lvl, c[0], c[1], COLD_COLOUR, c[2], c[3], false)
	for f: Array in FILLS:
		_light(lvl, f[0], f[1], f[2], f[3], f[4], false)


## A box body under the navmesh's parse: unseen, or (`seen`) a plain box.
static func _solid(lvl: Level, n: String, centre: Vector3, size: Vector3, yaw: float, seen: bool, colour: Color) -> StaticBody3D:
	var body: StaticBody3D
	if seen:
		body = lvl._box(lvl._nav, n, centre, size, colour)
	else:
		body = StaticBody3D.new()
		body.name = n
		body.position = lvl._m(centre)
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = size
		shape.shape = box
		body.add_child(shape)
		lvl._nav.add_child(body, true)
	if yaw != 0.0:
		body.rotation.y = deg_to_rad(-yaw if lvl.mirrored else yaw)
	return body


## The guard down the trestle's open side: a box laid along the slope.
static func _guard(lvl: Level, seen: bool) -> void:
	var a := lvl._m(GUARD[0])
	var b := lvl._m(GUARD[1])
	var h: float = GUARD[2]
	var basis := Basis.looking_at((b - a).normalized(), Vector3.UP)
	var body := StaticBody3D.new()
	body.name = "ShaftGuard"
	body.transform = Transform3D(basis, (a + b) / 2.0 + basis.y * (h / 2.0))
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.12, h, a.distance_to(b))
	shape.shape = box
	body.add_child(shape)
	if seen:
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = box.size
		bm.material = lvl._mat(C_TIMBER)
		mi.mesh = bm
		body.add_child(mi)
	lvl._nav.add_child(body, true)


static func _light(lvl: Level, n: String, at: Vector3, colour: Color, energy: float, reach: float, flickers: bool) -> void:
	var light := HSMine.MineLamp.new()
	light.name = n
	light.flickers = flickers
	light.position = lvl._m(at)
	light.light_color = colour
	light.omni_range = reach
	light.omni_attenuation = 1.4
	light.light_energy = energy
	light.base_energy = energy
	light.shadow_enabled = LAMP_SHADOWS and n in SHADOW_LAMPS
	light.shadow_bias = 0.06
	light.set_meta("storey", HSCellarArt.storey_of(at.y))
	light.set_meta("light_kind", "MineLamp")
	lvl.add_child(light, true)


## The look: every lining's rock, the roofs, the sets, the rail, the inclines' roads and what was left
## behind, gathered for HSCellarArt's meshes. `counts` is HSCellarArt's.
static func dress(lvl: Level, counts: Dictionary) -> void:
	if not on():
		return
	register()
	for r in linings():
		_rock(lvl, r, counts)
		_backing(lvl, r)
	for j: Array in JAMBS:
		var jamb := lvl._visual_box(lvl, j[0], j[1], C_BACKING)
		jamb.name = "MineBacking"
	for r: Array in ROOF:
		_roof(lvl, r[0], r[1], r[2], counts)
	_incline(lvl, counts)
	_trestle(lvl, counts)
	for f: Array in FRAMES:
		_put(lvl, f[0], f[1], f[2], Vector3.ONE, counts)
	for g: Array in LAGGING:
		_span(lvl, ROOF_LAGGING, (g[0] as Vector3) + Vector3(0, float(SET_RISE[_set_at(g[0])]), 0), (g[1] as Vector3) + Vector3(0, float(SET_RISE[_set_at(g[1])]), 0), g[2], counts)
	for t: Array in TRACK:
		_put(lvl, t[0], t[1], t[2], Vector3(1, 1, t[3]), counts)
	for p: Array in PROPS:
		_put(lvl, p[0], p[1], p[2], p[3], counts)
	for l: Array in LAMPS:
		_put(lvl, "ms_lantern", l[1], 0.0, Vector3(1, 0.7, 1) if l[0] == SQUAT_LAMP else Vector3.ONE, counts)
	_put(lvl, FOOTING, FOOTING_AT, 0.0, Vector3.ONE, counts)


## The kind of the set whose sill is at `at` (FRAMES'). Pure.
static func _set_at(at: Vector3) -> String:
	for f: Array in FRAMES:
		if (f[1] as Vector3).is_equal_approx(at):
			return f[0]
	return "ms_frame_a"


## Gathers `kind` (2 m long along its x) spanning plan point a to b: sheared, so its ends stand plumb over both
## and what lies across it stays level; `wide` scales it across.
static func _span(lvl: Level, kind: String, a: Vector3, b: Vector3, wide: float, counts: Dictionary) -> void:
	var run := b - a
	var flat := Vector3(run.x, 0, run.z).normalized()
	_lay(lvl, kind, Basis(run / MOD, Vector3.UP, flat.cross(Vector3.UP) * wide), (a + b) / 2.0, counts)


## The seam's strip along lining `r` between `a0` and `a1` along it, its foot at plan height y0 at a0 and y1 at
## a1 (level, or dipping with an incline's road).
static func _seam(lvl: Level, r: Dictionary, a0: float, a1: float, y0: float, y1: float, counts: Dictionary) -> void:
	var across: float = float(r.line) + int(r.sgn) * float(r.off)
	var kind := SEAM_THIN if r.fam == "thin" else SEAM
	var from := Vector3(a0, y0, across) if r.o == "h" else Vector3(across, y0, a0)
	var to := Vector3(a1, y1, across) if r.o == "h" else Vector3(across, y1, a1)
	# the strip's rock stands out towards its +z: the gallery's side
	var out: Vector3 = Vector3(0, 0, float(r.sgn)) if r.o == "h" else Vector3(float(r.sgn), 0, 0)
	var run := to - from
	var flat := Vector3(run.x, 0, run.z).normalized()
	if flat.cross(Vector3.UP).dot(out) < 0.0:
		run = -run
	_lay(lvl, kind, Basis(run / MOD, Vector3.UP, out), (from + to) / 2.0, counts)


## The kind a lining's module is: `pick` into `kinds`, moved on until it is neither the module before it
## along the run (`beside`) nor the one under it (`below`). Pure.
static func varied(kinds: Array, pick: int, beside: String, below: String) -> String:
	for step in kinds.size():
		var kind: String = kinds[posmod(pick + step, kinds.size())]
		if kind != beside and kind != below:
			return kind
	return kinds[posmod(pick, kinds.size())]


## The worked-back module at `along` on lining `r`'s foot ("" if the seam is whole there). Pure.
static func cut_at(r: Dictionary, along: float, w: float) -> String:
	for c: Array in CUTS:
		if r.o == c[0] and is_equal_approx(float(r.line), c[1]) and is_equal_approx(float(r.y0), c[3]) and absf(along - float(c[2])) < w / 2.0 and r.fam in ["deep", "bulge"]:
			return c[4]
	return ""


## A lining's rock: modules along its run, stacked from its foot to its top (no two neighbours the same kind),
## the seam worked back at CUTS, a rubble skirt at its foot.
static func _rock(lvl: Level, r: Dictionary, counts: Dictionary) -> void:
	var fam: String = r.fam
	var along_x: bool = r.o == "h"
	var length: float = float(r.b) - float(r.a)
	var n := maxi(1, roundi(length / MOD))
	var w := length / n
	var across: float = float(r.line) + int(r.sgn) * float(r.off)
	var yaw := (0.0 if int(r.sgn) > 0 else 180.0) if along_x else (90.0 if int(r.sgn) > 0 else -90.0)
	var beside := {}  # tier -> the kind of the module before this one along the run
	for i in n:
		var along: float = float(r.a) + (i + 0.5) * w
		var x := along if along_x else across
		var z := across if along_x else along
		var y: float = r.y0
		var tier := 0
		var below := ""
		while float(r.y1) - y > 0.2:
			var rem: float = float(r.y1) - y
			var pick := posmod(roundi(along * 3.0) + roundi(across * 5.0) + tier * 3 + i, 12)
			var kinds: Array = WALLS[fam]
			var h := rem
			var model: float = MODEL_H[fam]
			if fam in ["concrete", "low", "bulge"]:
				pass
			elif rem > WALL_H + 0.2:
				h = WALL_H
			elif rem <= 1.7:
				kinds = TOPS[fam]
				model = TOP_H
			var kind := varied(kinds, pick, beside.get(tier, ""), below)
			if fam == "concrete":
				kind = CONCRETE_RUN[i % CONCRETE_RUN.size()] if n > 1 else "ms_concrete_wall_b"
			elif tier == 0 and cut_at(r, along, w) != "":
				kind = cut_at(r, along, w)
			elif tier == 0 and r.seam == "level":
				_seam(lvl, r, along - w / 2.0, along + w / 2.0, y, y, counts)
			if not (along_x and _buried(x - w / 2.0, x + w / 2.0, y, y + h)):
				_put(lvl, kind, Vector3(x, y, z), yaw, Vector3(w / MOD, 1.0 if fam == "bulge" else h / model, 1.0), counts)
			beside[tier] = kind
			below = kind
			y += h
			tier += 1
		if r.seam == "upper":
			_seam(lvl, r, along - w / 2.0, along + w / 2.0, road_y(along - w / 2.0), road_y(along + w / 2.0), counts)
		elif r.seam == "lower":
			_seam(lvl, r, along - w / 2.0, along + w / 2.0, deck_y(along - w / 2.0), deck_y(along + w / 2.0), counts)
		if r.skirt and (fam != "thin" or skirt_clear(r, along - w / 2.0, along + w / 2.0)):
			var skirt := "ms_skirt_thin_" if fam == "thin" else "ms_skirt_"
			_put(lvl, skirt + ("a" if posmod(i + roundi(across), 2) == 0 else "b"), Vector3(x, r.y0, z), yaw, Vector3(w / MOD, 1, 1), counts)


## Whether a thin lining's rubble may lie at its foot between `a0` and `a1` along it (#870): not where a heap, a
## rail, a pier or anything else solid already stands against that wall. Pure.
static func skirt_clear(r: Dictionary, a0: float, a1: float) -> bool:
	var near: float = float(r.line) + int(r.sgn) * float(r.off)
	var far: float = near + int(r.sgn) * SKIRT_THIN_OUT
	var lo := minf(near, far)
	var foot := Rect2(a0, lo, a1 - a0, SKIRT_THIN_OUT) if r.o == "h" else Rect2(lo, a0, SKIRT_THIN_OUT, a1 - a0)
	var y: float = r.y0
	var stands: Array = HSMineBreach.pieces()
	stands.append_array(SOLIDS)
	for p: Array in stands:
		var c: Vector3 = p[1]
		var s: Vector3 = p[2]
		if absf(c.y - s.y / 2.0 - y) < 0.3 and foot.intersects(Rect2(c.x - s.x / 2.0, c.z - s.z / 2.0, s.x, s.z)):
			return false
	for p: Array in PROPS:
		if p[0] != "ms_coal_pile":
			continue
		var at: Vector3 = p[1]
		var half: float = 0.9 * maxf((p[3] as Vector3).x, (p[3] as Vector3).z)
		if absf(at.y - y) < 0.3 and foot.intersects(Rect2(at.x - half, at.z - half, half * 2.0, half * 2.0)):
			return false
	return true


## The dark skin on a lining's wall, behind its rock.
static func _backing(lvl: Level, r: Dictionary) -> void:
	var across: float = float(r.line) + int(r.sgn) * (float(r.off) + BACKING_T / 2.0)
	var mid: float = (float(r.a) + float(r.b)) / 2.0
	var length: float = float(r.b) - float(r.a)
	var h: float = float(r.y1) - float(r.y0)
	var y: float = float(r.y0) + h / 2.0
	var mi: MeshInstance3D
	if r.o == "h":
		mi = lvl._visual_box(lvl, Vector3(mid, y, across), Vector3(length, h, BACKING_T), C_BACKING)
	else:
		mi = lvl._visual_box(lvl, Vector3(across, y, mid), Vector3(BACKING_T, h, length), C_BACKING)
	mi.name = "MineBacking"
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## Whether a module between plan x0 and x1, from y0 to y1, on the upper incline's sides is wholly under
## its road or over its roof (never seen). Pure.
static func _buried(x0: float, x1: float, y0: float, y1: float) -> bool:
	if x0 < -18.01 or x1 > -9.99:
		return false
	return y1 < road_y(x1) - 0.1 or y0 > road_y(x0) + INCLINE_ROOF + 0.4


## What stands highest under roof bay `bay` (plan y; -INF if nothing does): a set's ridge or cap, a pack, a prop,
## the old shaft's collar. The rock over it hangs no lower. Pure.
static func stands_under(bay: Rect2) -> float:
	var top := -INF
	for f: Array in FRAMES:
		var rise: float = float(SET_RISE[f[0]]) + BOARD
		var at: Vector3 = f[1]
		var across_x: bool = is_zero_approx(f[2])
		var foot := Rect2(at.x - 1.7, at.z - 0.25, 3.4, 0.5) if across_x else Rect2(at.x - 0.25, at.z - 1.7, 0.5, 3.4)
		if bay.intersects(foot):
			top = maxf(top, at.y + rise)
	for p: Array in PROPS:
		var rise := 0.0
		var half := 0.3
		match p[0]:
			"ms_crib_tall":
				rise = 2.3 * (p[3] as Vector3).y
				half = 0.5
			"ms_post":
				rise = 2.6 * (p[3] as Vector3).y
			"ms_shaft_collar":
				rise = 3.16
				half = 0.75
		var at: Vector3 = p[1]
		if rise > 0.0 and bay.intersects(Rect2(at.x - half, at.z - half, half * 2.0, half * 2.0)):
			top = maxf(top, at.y + rise)
	return top


## How far a bay of a roof at plan height y hangs: `sag` of a module's full depth, but no lower than the head of
## what stands under it. Pure.
static func bay_hang(y: float, sag: float, bay: Rect2) -> float:
	return minf(sag * ROOF_HANG, maxf(ROOF_MIN, y - stands_under(bay)))


## The lowest the rock roof hangs over plan point `at` (plan y; INF where the mine has no rock roof of its own:
## the chamber under the vault, the bank's footing). Over a set, a pack or a prop that is the rock sitting on
## its head. Pure.
static func roof_over(at: Vector3) -> float:
	if at.x > -18.0 and at.x < -10.0 and at.z > -38.0 and at.z < -34.0:
		return road_y(at.x) + float(SET_RISE.ms_frame_a) + BOARD
	var best := INF
	for r: Array in ROOF:
		var y: float = r[1]
		if y < at.y or y > at.y + 2.0 * 3.7:
			continue
		for part in Level.cut_rects(r[0], ROOF_HOLES):
			if not part.has_point(Vector2(at.x, at.z)):
				continue
			var nx := maxi(1, roundi(part.size.x / ROOF_X))
			var nz := maxi(1, roundi(part.size.y / ROOF_Z))
			var w := part.size.x / nx
			var d := part.size.y / nz
			var i := clampi(floori((at.x - part.position.x) / w), 0, nx - 1)
			var j := clampi(floori((at.z - part.position.y) / d), 0, nz - 1)
			var bay := Rect2(part.position.x + i * w, part.position.y + j * d, w, d)
			best = minf(best, y - bay_hang(y, r[2], bay))
	return best


## A flat roof over `rect` at plan height y, hanging `sag` of a module's full depth: modules tiled both ways,
## turned about, no two neighbours the same; a bay over a set, a pack or a prop hangs no lower than its head
## (so the rock hangs heavy between the caps and sits on them), and a bay at SAGS has come down onto its lagging.
static func _roof(lvl: Level, rect: Rect2, y: float, sag: float, counts: Dictionary) -> void:
	for part in Level.cut_rects(rect, ROOF_HOLES):
		var nx := maxi(1, roundi(part.size.x / ROOF_X))
		var nz := maxi(1, roundi(part.size.y / ROOF_Z))
		var w := part.size.x / nx
		var d := part.size.y / nz
		var laid := {}
		for i in nx:
			for j in nz:
				var at := Vector3(part.position.x + (i + 0.5) * w, y, part.position.y + (j + 0.5) * d)
				var bay := Rect2(at.x - w / 2.0, at.z - d / 2.0, w, d)
				var pick := posmod(i * 2 + j * 3 + roundi(part.position.x), 10)
				var kind := varied(ROOFS, pick, laid.get(Vector2i(i - 1, j), ""), laid.get(Vector2i(i, j - 1), ""))
				var head := stands_under(bay)
				var hang := bay_hang(y, sag, bay)
				if y - head <= sag * ROOF_HANG + 0.02:
					kind = ROOF_SEATS[(i + j) % ROOF_SEATS.size()]  # it sits on what stands under it
				else:
					for s in SAGS:
						if bay.has_point(s):
							kind = ROOF_SAG
				laid[Vector2i(i, j)] = kind
				_put(lvl, kind, at, 180.0 if pick >= 5 else 0.0, Vector3(w / ROOF_X, hang / ROOF_HANG, d / ROOF_Z), counts)


## The upper incline: its road, its rail and rope, and its roof, laid along the slope.
static func _incline(lvl: Level, counts: Dictionary) -> void:
	var tilt := Basis(Vector3(0, 0, 1), -TILT)
	var along := tilt * Basis.from_scale(Vector3(STRETCH, 1, 1))
	var rail := tilt * Basis(Vector3.UP, PI / 2.0) * Basis.from_scale(Vector3(1, 1, STRETCH))
	for i in 4:
		var x := -17.0 + i * 2.0
		_lay(lvl, "ms_incline_floor", along, Vector3(x, road_y(x), -36.0), counts)
		_lay(lvl, "ms_track", rail, Vector3(x, road_y(x), TRACK_Z), counts)
		if i == 1 or i == 2:
			_lay(lvl, "ms_rope", along, Vector3(x, road_y(x), TRACK_Z), counts)
	# the roof: a bay over each set sits on its cap's boards; the bays between hang no lower than the lagging
	var n := 0
	for bay: Array in INCLINE_BAYS:
		var x: float = (float(bay[0]) + float(bay[1])) / 2.0
		var hang: float = INCLINE_ROOF - float(SET_RISE.ms_frame_a) - BOARD
		for j in 2:
			var pick := posmod(n * 3 + j * 2, 10)
			var kind: String = ROOF_SEATS[(n + j) % ROOF_SEATS.size()] if bay[2] else ROOFS[pick % ROOFS.size()]
			var turn := Basis(Vector3.UP, PI / 2.0 + (PI if pick >= 5 else 0.0))
			_lay(lvl, kind, tilt * turn * Basis.from_scale(Vector3(2.0 / ROOF_X, hang / ROOF_HANG, (float(bay[1]) - float(bay[0])) * STRETCH / ROOF_Z)),
				Vector3(x, road_y(x) + INCLINE_ROOF, -38.0 + (j + 0.5) * 2.0), counts)
		n += 1


## The trestle: its deck and rail along the slope, the guard down its open side.
static func _trestle(lvl: Level, counts: Dictionary) -> void:
	var tilt := Basis(Vector3(0, 0, 1), -TILT)
	var along := tilt * Basis.from_scale(Vector3(STRETCH, 1, 1))
	var rail := tilt * Basis(Vector3.UP, PI / 2.0) * Basis.from_scale(Vector3(1, 1, STRETCH))
	for i in 4:
		var x := -7.0 + i * 2.0
		var at := Vector3(x, deck_y(x), TRACK_Z)
		_lay(lvl, "ms_trestle_deck", along, at, counts)
		_lay(lvl, "ms_track", rail, at, counts)
		if i < 3:
			_put(lvl, "ms_handrail_slope", Vector3(x, deck_y(x), TRESTLE_EDGE - 0.02), 0.0, Vector3.ONE, counts)


## Gathers `kind` at plan point `at`, turned `yaw` degrees (mirrored with the layout).
static func _put(lvl: Level, kind: String, at: Vector3, yaw: float, scale: Vector3, counts: Dictionary) -> void:
	_lay(lvl, kind, Basis(Vector3.UP, deg_to_rad(yaw)) * Basis.from_scale(scale), at, counts)


## Gathers `kind` at plan point `at` with plan basis `basis` (mirrored with the layout).
static func _lay(lvl: Level, kind: String, basis: Basis, at: Vector3, counts: Dictionary) -> void:
	if not has(kind):
		return
	var b := basis
	if lvl.mirrored:
		var flip := Basis.from_scale(Vector3(-1, 1, 1))
		b = flip * basis * flip
	HSArtProps.place(area(at), kind, Transform3D(b, lvl._m(at)), lvl.mirrored)
	counts.placed += 1


## The mesh a plan point's piece is merged into: its storey's, in three lengths along the mine (so a
## length out of sight is culled). Pure.
static func area(at: Vector3) -> String:
	return "%d:shaft%d" % [mini(-1, HSCellarArt.storey_of(at.y)), clampi(floori((at.x + 32.0) / 12.0), 0, 2)]
