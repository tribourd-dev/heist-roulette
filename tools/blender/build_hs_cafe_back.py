"""High Street's café back at the art bar: the working kitchen, the walk-in
freezer and the bin yard (HSCafeBack's greybox, #823). Built in Blender, headless:

	blender -b --python tools/blender/build_hs_cafe_back.py [-- --preview=DIR]

One file, read by HSArtProps and laid by HSCafeBackArt. Every mesh is
kit__<kind>__<key>:

	cafe   the café back's own swatch sheet, hs_cafe_back_paint.png (hs_cafe_kit paints it)
	lamp   a lit lamp (the game's lamp glow; no picture)
	clear  the strip curtain's PVC (see-through in the game)

Each kind is modelled with its front to +z, then turned to stand as HSCafeBack's
plan has it (KINDS' yaw: +90 looks east, -90 west, 180 north), so the game lays
it unturned: its origin is on the room's floor under the middle of the box it
replaces (hanging and wall kinds too: their heights are the room's). A solid
kind stays inside its box's footprint (FOOT: the collider). The hatch's leaf and
the pea carton are bodies' own meshes: about their box's foot, unturned.
--preview=DIR renders each kind alone to DIR/r7_prop_<kind>.png.

Writes:
  assets/models/high_street/hs_cafe_back.glb
  assets/textures/high_street/hs_cafe_back_paint.png, hs_cafe_back_paint_orm.png
  art/high_street/hs_cafe_back.blend
"""
import math
import os
import random
import sys
from pathlib import Path

import bpy
import numpy as np
from mathutils import Vector

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
sys.path.insert(0, str(HERE))
import hs_cafe_kit as ck  # noqa: E402
import hs_paint  # noqa: E402
from hs_cafe_kit import (Piece, ball, bottle, box_carton, crate, disc, facing, hung_pan, icicles, label, legs, pan, picture, plate, pot,  # noqa: E402
	prism, rim, rime, sack, shelving, tin, well)
from hs_props_kit import rot  # noqa: E402

GLB = ROOT / "assets/models/high_street/hs_cafe_back.glb"
BLEND = ROOT / "art/high_street/hs_cafe_back.blend"
TEX_DIR = ROOT / "assets/textures/high_street"
CEILING = 3.5


# --- The kitchen -------------------------------------------------------------------------------------

def kitchen_range() -> Piece:
	"""A six-burner range, 1.2 m of the cooking line: an oven with a dark glass door and a rail, a pan store, seven
	knobs, a cast-iron hob with brass burner caps, an upstand; a stockpot simmering and a copper pan."""
	p = Piece("kitchen_range")
	k = p.paint
	k.rbox((0, 0.05, 0.02), (1.12, 0.1, 0.7), 0.0, "iron", grad=(0.2, 0.7))
	k.rbox((0, 0.49, 0.0), (1.18, 0.78, 0.78), 0.015, "steel", 1, False, grad=(0.12, 0.95))
	k.rbox((-0.14, 0.42, 0.392), (0.82, 0.52, 0.014), 0.006, "steel", 1, False, grad=(0.3, 1.0))
	k.rbox((-0.14, 0.45, 0.4), (0.52, 0.22, 0.004), 0.0, "iron", grad=(0.25, 0.8))
	k.tube([(-0.5, 0.63, 0.378), (-0.5, 0.63, 0.385), (0.22, 0.63, 0.385), (0.22, 0.63, 0.378)], 0.013, "steel", 6, grad=(0.5, 1.0))
	k.rbox((0.44, 0.42, 0.392), (0.24, 0.52, 0.014), 0.006, "steel", 1, False, grad=(0.3, 1.0))
	k.rbox((0.44, 0.63, 0.392), (0.14, 0.022, 0.014), 0.004, "steel_dark", 1, False, grad=(0.4, 0.9))
	k.rbox((0, 0.79, 0.38), (1.16, 0.11, 0.03), 0.004, "steel_dark", 1, False, grad=(0.4, 1.0))
	for i in range(7):
		x = -0.48 + i * 0.16
		disc(k, (x, 0.79, 0.37), 0.03, 0.028, "iron", 8)
		k.rbox((x, 0.803, 0.3985), (0.008, 0.02, 0.002), 0.0, "enamel_red", grad=(0.6, 1.0))
	# the hob
	k.rbox((0, 0.9, 0.03), (1.14, 0.04, 0.7), 0.006, "iron", 1, False, grad=(0.35, 0.8))
	for x in (-0.38, 0.0, 0.38):
		for z in (-0.12, 0.2):
			k.lathe([(0.09, 0.0), (0.09, 0.012), (0.055, 0.016)], "iron", 8, c=(x, 0.92, z), grad=(0.5, 0.95), cap_bottom=False, cap_top=False)
			k.lathe([(0.04, 0.0), (0.04, 0.016), (0.0, 0.02)], "brass", 6, c=(x, 0.92, z), grad=(0.4, 0.95), cap_bottom=False)
			for turn in (0.0, 90.0):
				k.rbox((x, 0.944, z), (0.25, 0.012, 0.02), 0.0, "iron", xf=rot("y", turn), grad=(0.75, 1.0))
	k.rbox((0, 1.03, -0.27), (1.18, 0.22, 0.03), 0.006, "steel", 1, False, grad=(0.4, 1.0))
	pot(k, (-0.38, 0.95, -0.12), 0.13, 0.2, "steel")
	pan(k, (0.38, 0.95, 0.2), 0.12, "copper", toward=(-1.0, 0.25))
	return p


def kitchen_fryer() -> Piece:
	"""A twin-basket deep fryer: a steel cabinet, a thermostat and two pilot lamps, a tank of hot oil, one basket of
	chips in it and one hung up to drain on the splash back's rail."""
	p = Piece("kitchen_fryer")
	k = p.paint
	k.rbox((0, 0.05, 0.02), (0.54, 0.1, 0.7), 0.0, "iron", grad=(0.2, 0.7))
	k.rbox((0, 0.45, 0.0), (0.58, 0.7, 0.78), 0.015, "steel", 1, False, grad=(0.12, 0.95))
	k.rbox((0, 0.36, 0.392), (0.5, 0.48, 0.014), 0.006, "steel", 1, False, grad=(0.3, 1.0))
	k.tube([(-0.2, 0.55, 0.378), (-0.2, 0.55, 0.386), (0.2, 0.55, 0.386), (0.2, 0.55, 0.378)], 0.012, "steel", 6, grad=(0.5, 1.0))
	k.rbox((0, 0.76, 0.375), (0.58, 0.2, 0.03), 0.004, "steel_dark", 1, False, grad=(0.4, 1.0))
	disc(k, (-0.14, 0.76, 0.37), 0.036, 0.028, "iron", 8)
	k.rbox((-0.14, 0.776, 0.3985), (0.008, 0.024, 0.002), 0.0, "enamel_red", grad=(0.6, 1.0))
	disc(k, (0.08, 0.76, 0.385), 0.016, 0.012, "orange", 6, grad=(0.7, 1.0))
	disc(k, (0.16, 0.76, 0.385), 0.016, 0.012, "leaf", 6, grad=(0.7, 1.0))
	# the tank
	rim(k, 0.0, 0.9, 0.04, 0.46, 0.5, 0.06, 0.1, "steel")
	well(k, 0.0, 0.9, 0.04, 0.46, 0.5, 0.09, "steel_dark")
	facing(k, [(-0.23, 0.835, -0.21), (0.23, 0.835, -0.21), (0.23, 0.835, 0.29), (-0.23, 0.835, 0.29)], (0, 1, 0), "copper", (0.55, 0.75))
	# a basket in the oil, full of chips
	k.rbox((-0.115, 0.875, 0.04), (0.19, 0.09, 0.36), 0.0, "steel_dark", grad=(0.4, 0.9))
	for i in range(5):
		k.rbox((-0.115 + (i % 2) * 0.03 - 0.015, 0.925 + (i % 3) * 0.006, -0.08 + i * 0.06), (0.15, 0.022, 0.03), 0.006, "yellow", 1, True, xf=rot("y", 20.0 * i - 35), grad=(0.5, 1.0))
	k.tube([(-0.115, 0.93, 0.22), (-0.115, 0.99, 0.3), (-0.115, 1.0, 0.37)], 0.011, "iron", 5, grad=(0.4, 0.95))
	# its twin draining on the rail
	k.rbox((0, 1.1, -0.27), (0.58, 0.44, 0.03), 0.006, "steel", 1, False, grad=(0.4, 1.0))
	k.tube([(-0.26, 1.24, -0.22), (0.26, 1.24, -0.22)], 0.012, "steel", 5, grad=(0.5, 1.0))
	k.rbox((0.12, 1.08, -0.09), (0.19, 0.09, 0.3), 0.0, "steel_dark", xf=rot("x", 24), grad=(0.3, 0.95))
	k.tube([(0.12, 1.14, -0.2), (0.12, 1.24, -0.22)], 0.011, "iron", 5, grad=(0.4, 0.95))
	return p


def kitchen_line_counter() -> Piece:
	"""The cooking line's steel counter: a chopping board with a cleaver, tomatoes and a lettuce, a mixing bowl, oil
	and a pot of utensils; a stockpot and a stack of trays on its undershelf."""
	p = Piece("kitchen_line_counter")
	k = p.paint
	legs(k, 1.3, 0.66, 0.86, cz=0.05)
	k.rbox((0, 0.875, 0.05), (1.28, 0.05, 0.68), 0.012, "steel", 1, False, grad=(0.5, 1.0))
	k.rbox((0, 0.97, -0.27), (1.28, 0.14, 0.03), 0.006, "steel", 1, False, grad=(0.4, 1.0))
	k.rbox((0, 0.25, 0.05), (1.2, 0.025, 0.58), 0.0, "steel_dark", grad=(0.35, 0.85))
	pot(k, (-0.36, 0.2625, 0.05), 0.15, 0.24, "steel")
	for i in range(3):
		k.rbox((0.25, 0.277 + i * 0.03, 0.05), (0.52, 0.024, 0.38), 0.006, "steel", 1, False, xf=rot("y", 3.0 * (i - 1)), grad=(0.4, 1.0))
	# the board
	k.rbox((-0.2, 0.912, 0.12), (0.5, 0.024, 0.32), 0.006, "wood_board", 1, False, xf=rot("y", 6), grad=(0.5, 1.0))
	k.rbox((-0.08, 0.929, 0.16), (0.17, 0.006, 0.075), 0.0, "steel", xf=rot("y", -24), grad=(0.6, 1.0))
	k.tube([(-0.005, 0.932, 0.185), (0.085, 0.932, 0.225)], 0.012, "iron", 5, grad=(0.4, 0.9))
	for x, z in ((-0.36, 0.07), (-0.31, 0.16), (-0.4, 0.17)):
		ball(k, (x, 0.924, z), 0.033, "enamel_red", 6, 0.85)
		k.lathe([(0.012, 0.0), (0.0, 0.006)], "leaf", 5, c=(x, 0.924 + 0.054, z), grad=(0.6, 1.0), cap_bottom=False)
	ball(k, (-0.02, 0.9, -0.08), 0.085, "leaf", 7, 0.8)
	# a mixing bowl, oil, pepper, the utensil pot
	k.lathe([(0.05, 0.0), (0.13, 0.085), (0.123, 0.085), (0.05, 0.012), (0.0, 0.012)], "steel", 10, c=(0.38, 0.9, 0.12), grad=(0.3, 1.0))
	ball(k, (0.38, 0.915, 0.12), 0.085, "enamel_cream", 7, 0.36)
	bottle(k, (0.42, 0.9, -0.17), 0.03, 0.22, "yellow")
	bottle(k, (0.52, 0.9, -0.14), 0.032, 0.25, "bin_green", "brass")
	k.lathe([(0.026, 0.0), (0.03, 0.05), (0.018, 0.09), (0.026, 0.12), (0.0, 0.135)], "crate_wood", 7, c=(0.28, 0.9, -0.16), grad=(0.2, 1.0))
	tin(k, (-0.5, 0.9, -0.14), 0.055, 0.13, "enamel_cream")
	for i, (sw, dx, dz, top) in enumerate((("wood_board", -0.02, 0.0, 1.14), ("iron", 0.02, 0.015, 1.1), ("steel", 0.0, -0.02, 1.12))):
		k.tube([(-0.5 + dx, 1.0, -0.14 + dz), (-0.5 + dx * 2.4, top, -0.14 + dz * 2.4)], 0.009, sw, 4, grad=(0.3, 1.0))
		k.rbox((-0.5 + dx * 2.6, top + 0.03, -0.14 + dz * 2.6), (0.05, 0.07, 0.01), 0.004, sw, 1, False, xf=rot("y", 40.0 * i), grad=(0.4, 1.0))
	return p


def extractor_hood() -> Piece:
	"""The canopy over the cooking line: 3.5 m of folded steel with the café's red band along its lip, baffle
	filters and two lamps under it, a duct up through the ceiling."""
	p = Piece("extractor_hood")
	k = p.paint
	prism(k, [(-0.35, 2.1), (0.45, 2.1), (0.45, 2.24), (0.1, 2.6), (-0.35, 2.6)], -1.75, 1.75, "steel", grad=(0.25, 1.0))
	k.rbox((0, 2.17, 0.452), (3.5, 0.045, 0.008), 0.0, "enamel_red", grad=(0.5, 1.0))
	k.rbox((0, 2.212, 0.452), (3.5, 0.014, 0.008), 0.0, "enamel_cream", grad=(0.6, 1.0))
	k.rbox((0, 2.094, 0.05), (3.4, 0.01, 0.72), 0.0, "iron", grad=(0.4, 0.6))
	for i in range(6):
		x = -1.4 + i * 0.56
		k.rbox((x, 2.086, -0.02), (0.5, 0.012, 0.44), 0.0, "steel_dark", grad=(0.6, 0.9))
		for j in range(4):
			k.rbox((x - 0.18 + j * 0.12, 2.079, -0.02), (0.03, 0.006, 0.4), 0.0, "steel", grad=(0.8, 1.0))
	for x in (-0.9, 0.9):
		p.lamp.rbox((x, 2.084, 0.32), (0.36, 0.014, 0.1), 0.004, "enamel_cream", 1, False, grad=(0.8, 1.0))
	# the duct
	k.rbox((0.6, 3.05, -0.1), (0.5, 0.9, 0.45), 0.012, "steel", 1, False, grad=(0.3, 1.0))
	for y in (2.63, 3.15):
		k.rbox((0.6, y, -0.1), (0.56, 0.05, 0.51), 0.008, "steel_dark", 1, False, grad=(0.4, 0.95))
	for x in (-1.5, -0.6, 1.5):
		k.tube([(x, 2.6, 0.0), (x, CEILING, 0.0)], 0.012, "steel_dark", 4, grad=(0.3, 0.9))
	return p


def prep_island() -> Piece:
	"""The prep table in the middle of the kitchen: dough and a rolling pin on a board, three plated dishes going
	out, a knife block, a bowl of salad and a tea towel; stockpots, bowls and a crate of vegetables on its undershelf."""
	p = Piece("prep_island")
	k = p.paint
	legs(k, 2.0, 1.0, 0.86, inset=0.07, r=0.025)
	k.rbox((0, 0.875, 0), (1.98, 0.05, 0.98), 0.014, "steel", 1, False, grad=(0.5, 1.0))
	for x in (-0.5, 0.5):
		k.rbox((x, 0.8, 0.465), (0.62, 0.09, 0.03), 0.006, "steel_dark", 1, False, grad=(0.3, 0.95))
		k.rbox((x, 0.8, 0.484), (0.2, 0.02, 0.012), 0.004, "steel", 1, False, grad=(0.5, 1.0))
	k.rbox((0, 0.26, 0), (1.86, 0.025, 0.86), 0.0, "steel_dark", grad=(0.35, 0.85))
	pot(k, (-0.66, 0.2725, -0.1), 0.17, 0.27, "steel")
	pot(k, (-0.24, 0.2725, 0.14), 0.13, 0.2, "copper")
	for i in range(3):
		r = 0.17 - i * 0.012
		k.lathe([(r * 0.4, 0.0), (r, 0.09), (r * 0.96, 0.094)], "steel", 10, c=(0.2, 0.2725 + i * 0.03, -0.1), grad=(0.3, 1.0), cap_top=False)
	crate(k, (0.66, 0.2725 + 0.12, 0.05), (0.44, 0.24, 0.34), "crate_wood", turn=-6)
	for x, z, sw, r in ((0.56, 0.0, "leaf", 0.085), (0.74, 0.1, "leaf", 0.075), (0.72, -0.04, "orange", 0.05), (0.6, 0.14, "enamel_red", 0.05)):
		ball(k, (x, 0.36, z), r, sw, 6, 0.85)
	# the top
	k.rbox((-0.45, 0.914, 0.05), (0.62, 0.028, 0.42), 0.006, "wood_board", 1, False, xf=rot("y", -4), grad=(0.5, 1.0))
	ball(k, (-0.56, 0.928, 0.06), 0.1, "enamel_cream", 8, 0.5)
	k.tube([(-0.36, 0.956, -0.1), (-0.32, 0.956, -0.072), (-0.315, 0.956, -0.068), (-0.105, 0.956, 0.078), (-0.1, 0.956, 0.082), (-0.06, 0.956, 0.11)],
		[0.012, 0.012, 0.028, 0.028, 0.012, 0.012], "wood_board", 7, grad=(0.3, 1.0))
	plate(k, (0.3, 0.9, 0.27), 0.12, "orange")
	plate(k, (0.6, 0.9, 0.27), 0.12, "copper")
	k.rbox((0.84, 0.985, -0.32), (0.12, 0.18, 0.16), 0.01, "crate_wood", 1, False, xf=rot("x", -14), grad=(0.2, 1.0))
	for i in range(4):
		k.tube([(0.8 + (i % 2) * 0.07, 1.07, -0.345 + (i // 2) * 0.055), (0.8 + (i % 2) * 0.07, 1.14, -0.37 + (i // 2) * 0.055)], 0.011, "iron", 4, grad=(0.4, 0.95))
	k.lathe([(0.06, 0.0), (0.15, 0.09), (0.143, 0.09), (0.06, 0.012), (0.0, 0.012)], "enamel_white", 10, c=(0.02, 0.9, -0.26), grad=(0.3, 1.0))
	ball(k, (0.02, 0.92, -0.26), 0.1, "leaf", 7, 0.42)
	ball(k, (0.06, 0.975, -0.24), 0.028, "enamel_red", 5, 0.9)
	k.rbox((0.0, 0.904, 0.4), (0.32, 0.008, 0.14), 0.003, "enamel_cream", 1, False, xf=rot("y", 5), grad=(0.6, 1.0))
	for dz in (-0.04, 0.04):
		k.rbox((0.0, 0.909, 0.4 + dz), (0.322, 0.002, 0.022), 0.0, "enamel_red", xf=rot("y", 5), grad=(0.6, 1.0))
	bottle(k, (-0.86, 0.9, -0.34), 0.03, 0.24, "bin_green", "brass")
	bottle(k, (-0.78, 0.9, -0.36), 0.028, 0.2, "yellow")
	return p


def pans_rack() -> Piece:
	"""The ceiling rack over the island: an iron frame on four chains, copper and iron pans, a ladle and a whisk."""
	p = Piece("pans_rack")
	k = p.paint
	y = 2.3
	for sz in (-0.25, 0.0, 0.25):
		k.tube([(-0.9, y, sz), (0.9, y, sz)], 0.014, "iron", 5, grad=(0.5, 1.0))
	for sx in (-0.9, 0.9):
		k.tube([(sx, y, -0.25), (sx, y, 0.25)], 0.014, "iron", 5, grad=(0.5, 1.0))
	for sx in (-0.8, 0.8):
		for sz in (-0.25, 0.25):
			k.tube([(sx, y, sz), (sx, CEILING, sz)], 0.007, "steel_dark", 4, grad=(0.3, 0.95))
	hung_pan(k, -0.6, y - 0.02, 0.0, 0.13, "copper", 0.18)
	hung_pan(k, 0.0, y - 0.02, 0.0, 0.12, "iron", 0.2)
	hung_pan(k, 0.6, y - 0.02, 0.0, 0.1, "copper", 0.18)
	hung_pan(k, -0.3, y - 0.02, -0.25, 0.11, "steel", 0.19)
	hung_pan(k, 0.35, y - 0.02, -0.25, 0.13, "copper", 0.18)
	hung_pan(k, -0.32, y - 0.02, 0.25, 0.09, "steel", 0.16)
	# a ladle and a whisk on the front rail
	k.tube([(0.3, y - 0.02, 0.25), (0.3, y - 0.3, 0.25)], 0.008, "steel", 4, grad=(0.3, 0.95))
	k.lathe([(0.0, 0.0), (0.04, 0.012), (0.05, 0.045), (0.044, 0.045), (0.0, 0.016)], "steel", 7, c=(0.3, y - 0.34, 0.25), grad=(0.3, 1.0))
	k.tube([(0.75, y - 0.02, 0.25), (0.75, y - 0.18, 0.25)], 0.011, "wood_board", 5, grad=(0.3, 0.95))
	k.lathe([(0.008, 0.0), (0.04, 0.05), (0.03, 0.13), (0.0, 0.17)], "steel", 6, c=(0.75, y - 0.35, 0.25), grad=(0.95, 0.3))
	return p


def sink_run() -> Piece:
	"""The double-bowl sink run: two deep basins, a pillar tap, a sprung pre-rinse spray arm, a rack of plates
	draining, a pan left to soak, cupboards under and a steel splash back."""
	p = Piece("sink_run")
	k = p.paint
	k.rbox((0, 0.05, 0.02), (2.3, 0.1, 0.56), 0.0, "iron", grad=(0.2, 0.7))
	k.rbox((0, 0.38, 0.02), (2.38, 0.56, 0.62), 0.012, "steel", 1, False, grad=(0.12, 0.9))
	for i in range(4):
		x = -0.885 + i * 0.59
		k.rbox((x, 0.38, 0.334), (0.56, 0.5, 0.012), 0.006, "steel", 1, False, grad=(0.3, 1.0))
		k.rbox((x + (0.2 if i % 2 == 0 else -0.2), 0.5, 0.342), (0.022, 0.16, 0.012), 0.004, "steel_dark", 1, False, grad=(0.4, 0.9))
	k.rbox((0, 0.75, 0.325), (2.38, 0.18, 0.03), 0.006, "steel", 1, False, grad=(0.3, 1.0))
	for sx in (-1, 1):
		k.rbox((sx * 1.175, 0.75, 0.02), (0.03, 0.18, 0.6), 0.0, "steel", grad=(0.3, 1.0))
	# the top, round its two basins
	k.rbox((0, 0.87, -0.23), (2.38, 0.06, 0.12), 0.0, "steel", grad=(0.6, 1.0))
	k.rbox((0, 0.87, 0.295), (2.38, 0.06, 0.09), 0.0, "steel", grad=(0.6, 1.0))
	for x, w in ((-0.97, 0.44), (0.0, 0.5), (0.97, 0.44)):
		k.rbox((x, 0.87, 0.04), (w, 0.06, 0.42), 0.0, "steel", grad=(0.6, 1.0))
	for x in (-0.5, 0.5):
		well(k, x, 0.9, 0.04, 0.5, 0.42, 0.22)
		k.lathe([(0.03, 0.0), (0.0, 0.004)], "iron", 6, c=(x, 0.681, 0.04), grad=(0.3, 0.6), cap_bottom=False)
	k.rbox((0, 1.1, -0.285), (2.38, 0.4, 0.02), 0.004, "steel", 1, False, grad=(0.4, 1.0))
	# the tap between them, the spray arm over the left one
	k.tube([(0, 0.9, -0.2), (0, 1.14, -0.2), (0, 1.2, -0.13), (0, 1.15, -0.03)], 0.016, "steel", 6, grad=(0.3, 1.0))
	for sx, sw in ((-1, "enamel_red"), (1, "blue_plastic")):
		k.lathe([(0.022, 0.0), (0.022, 0.03), (0.03, 0.04), (0.0, 0.05)], sw, 6, c=(sx * 0.09, 0.9, -0.2), grad=(0.4, 1.0), cap_bottom=False)
	k.tube([(-0.5, 0.9, -0.22), (-0.5, 1.48, -0.22), (-0.5, 1.58, -0.15), (-0.5, 1.52, -0.03), (-0.5, 1.34, 0.02)], 0.012, "steel", 6, grad=(0.2, 1.0))
	k.tube([(-0.5, 0.98, -0.22), (-0.5, 1.42, -0.22)], 0.024, "steel_dark", 7, grad=(0.3, 0.95))
	k.lathe([(0.04, 0.0), (0.03, 0.05), (0.014, 0.09)], "steel", 7, c=(-0.5, 1.25, 0.02), grad=(0.4, 1.0), cap_top=False)
	k.rbox((-0.5, 1.33, 0.05), (0.014, 0.012, 0.08), 0.0, "iron", xf=rot("x", -25), grad=(0.4, 0.9))
	k.rbox((-0.5, 1.3, -0.25), (0.03, 0.03, 0.07), 0.0, "steel_dark", grad=(0.4, 0.9))
	# the drainer and its plates
	for i in range(5):
		k.rbox((0.8 + i * 0.085, 0.903, 0.04), (0.02, 0.006, 0.38), 0.0, "steel_dark", grad=(0.6, 0.9))
	for sz in (-0.06, 0.14):
		k.tube([(0.8, 0.93, sz), (1.14, 0.93, sz)], 0.006, "steel", 4, grad=(0.5, 1.0))
	for i in range(5):
		disc(k, (0.84 + i * 0.065, 1.01, 0.04), 0.1, 0.012, "enamel_cream", 10, grad=(0.3, 1.0), face="+x")
	pan(k, (-1.0, 0.9, 0.03), 0.12, "iron", toward=(1.0, -0.5), length=0.16)
	pot(k, (-1.0, 0.91, 0.03), 0.09, 0.12, "copper", lid=False)
	bottle(k, (0.22, 0.9, -0.2), 0.03, 0.17, "yellow")
	k.rbox((0.11, 0.915, -0.2), (0.09, 0.03, 0.06), 0.006, "yellow", 1, True, grad=(0.4, 0.9))
	k.rbox((0.11, 0.934, -0.2), (0.09, 0.01, 0.06), 0.003, "leaf", 1, False, grad=(0.6, 1.0))
	return p


def kitchen_wall_shelf() -> Piece:
	"""The wall shelf over the sinks: three copper pans in a row, plates and bowls, tins; a rail of utensils and a
	tea towel under it. Hangs over the sink run only (no head goes there)."""
	p = Piece("kitchen_wall_shelf")
	k = p.paint
	wall = -0.3
	k.rbox((0, 1.72, wall + 0.15), (2.0, 0.03, 0.3), 0.006, "steel", 1, False, grad=(0.5, 1.0))
	for x in (-0.9, 0.0, 0.9):
		prism(k, [(wall, 1.705), (wall + 0.27, 1.705), (wall, 1.5)], x - 0.012, x + 0.012, "steel_dark", grad=(0.2, 0.9))
	y = 1.735
	z = wall + 0.15
	pot(k, (-0.76, y, z), 0.12, 0.15, "copper")
	pot(k, (-0.47, y, z), 0.1, 0.12, "copper")
	pot(k, (-0.23, y, z), 0.08, 0.1, "copper")
	k.lathe([(0.07, 0.0), (0.115, 0.012), (0.115, 0.09), (0.0, 0.094)], "enamel_cream", 10, c=(0.08, y, z), grad=(0.3, 1.0))
	for i in range(3):
		k.lathe([(0.118, 0.0), (0.118, 0.004)], "enamel_red", 10, c=(0.08, y + 0.022 + i * 0.024, z), grad=(0.5, 0.9), cap_bottom=False, cap_top=False)
	for i in range(3):
		k.lathe([(0.04, 0.0), (0.1, 0.06), (0.096, 0.064)], "enamel_white", 9, c=(0.36, y + i * 0.022, z), grad=(0.3, 1.0), cap_top=False)
	tin(k, (0.62, y, z), 0.07, 0.17, "enamel_red")
	tin(k, (0.78, y, z + 0.02), 0.07, 0.17, "enamel_red")
	tin(k, (0.7, y + 0.17, z + 0.01), 0.07, 0.17, "leaf")
	# the rail
	k.tube([(0.05, 1.6, wall + 0.06), (0.95, 1.6, wall + 0.06)], 0.009, "steel", 5, grad=(0.5, 1.0))
	for x in (0.05, 0.95):
		k.rbox((x, 1.6, wall + 0.03), (0.02, 0.02, 0.06), 0.0, "steel_dark", grad=(0.4, 0.9))
	rz = wall + 0.065
	k.tube([(0.18, 1.59, rz), (0.18, 1.36, rz)], 0.008, "steel", 4, grad=(0.3, 0.95))
	k.lathe([(0.0, 0.0), (0.035, 0.01), (0.045, 0.04), (0.04, 0.04), (0.0, 0.014)], "steel", 7, c=(0.18, 1.32, rz), grad=(0.3, 1.0))
	k.tube([(0.36, 1.59, rz), (0.36, 1.4, rz)], 0.01, "wood_board", 5, grad=(0.3, 0.95))
	k.rbox((0.36, 1.34, rz), (0.08, 0.12, 0.008), 0.004, "steel", 1, False, grad=(0.3, 1.0))
	k.tube([(0.52, 1.59, rz), (0.52, 1.44, rz)], 0.01, "wood_board", 5, grad=(0.3, 0.95))
	k.lathe([(0.008, 0.0), (0.036, 0.05), (0.028, 0.12), (0.0, 0.15)], "steel", 6, c=(0.52, 1.29, rz), grad=(0.95, 0.3))
	k.rbox((0.78, 1.44, rz), (0.2, 0.32, 0.012), 0.004, "enamel_cream", 1, True, grad=(0.3, 1.0))
	for dy in (-0.1, 0.0, 0.1):
		k.rbox((0.78, 1.44 + dy, rz + 0.007), (0.2, 0.03, 0.002), 0.0, "enamel_red", grad=(0.5, 1.0))
	return p


def kitchen_fridge() -> Piece:
	"""An upright two-door steel fridge: long handles, a vent grille and a cold blue readout at its head, the
	café's red line under it, the week's rota held on by a magnet."""
	p = Piece("kitchen_fridge")
	k = p.paint
	k.rbox((0, 0.05, 0.0), (0.8, 0.1, 0.6), 0.0, "iron", grad=(0.2, 0.7))
	k.rbox((0, 1.03, -0.02), (0.88, 1.9, 0.72), 0.02, "steel", 1, False, grad=(0.1, 1.0))
	for sx in (-1, 1):
		k.rbox((sx * 0.215, 0.9, 0.35), (0.415, 1.58, 0.03), 0.012, "steel", 1, False, grad=(0.15, 1.0))
		k.tube([(sx * 0.05, 0.6, 0.366), (sx * 0.05, 0.6, 0.382), (sx * 0.05, 1.3, 0.382), (sx * 0.05, 1.3, 0.366)], 0.011, "steel_dark", 5, grad=(0.3, 1.0))
	k.rbox((0, 1.735, 0.343), (0.84, 0.022, 0.006), 0.0, "enamel_red", grad=(0.5, 1.0))
	k.rbox((0.12, 1.86, 0.343), (0.58, 0.16, 0.006), 0.0, "steel_dark", grad=(0.3, 0.9))
	for i in range(5):
		k.rbox((0.12, 1.8 + i * 0.03, 0.347), (0.54, 0.008, 0.004), 0.0, "iron", grad=(0.4, 0.8))
	k.rbox((-0.29, 1.86, 0.344), (0.18, 0.09, 0.008), 0.004, "iron", 1, False, grad=(0.4, 0.9))
	k.rbox((-0.29, 1.86, 0.349), (0.11, 0.035, 0.002), 0.0, "ice_blue", grad=(0.7, 1.0))
	k.rbox((0.22, 1.22, 0.367), (0.17, 0.23, 0.003), 0.0, "enamel_cream", xf=rot("z", 4), grad=(0.6, 1.0))
	for i in range(4):
		k.rbox((0.22 + i * 0.004, 1.29 - i * 0.045, 0.3695), (0.12 - (i % 2) * 0.03, 0.012, 0.001), 0.0, "iron", xf=rot("z", 4), grad=(0.5, 0.9))
	disc(k, (0.215, 1.325, 0.368), 0.018, 0.01, "enamel_red", 6, grad=(0.5, 1.0))
	return p


def serving_pass() -> Piece:
	"""The pass to the café: a cream counter with the café's red band and a steel top, a heat-lamp gantry glowing
	over two plates going out, a rail of order tickets, a brass bell, sauces and a ticket spike."""
	p = Piece("serving_pass")
	k = p.paint
	k.rbox((0, 0.05, 0.0), (1.5, 0.1, 0.5), 0.0, "iron", grad=(0.2, 0.7))
	k.rbox((0, 0.52, 0.0), (1.58, 0.86, 0.56), 0.015, "enamel_cream", 1, False, grad=(0.1, 1.0))
	k.rbox((0, 0.84, 0.283), (1.58, 0.1, 0.006), 0.0, "enamel_red", grad=(0.5, 1.0))
	for x in (-0.52, 0.0, 0.52):
		k.rbox((x, 0.44, 0.284), (0.48, 0.6, 0.01), 0.006, "enamel_cream", 1, False, grad=(0.3, 1.0))
		k.rbox((x, 0.7, 0.293), (0.16, 0.02, 0.012), 0.004, "steel", 1, False, grad=(0.5, 1.0))
	k.rbox((0, 0.975, 0.0), (1.6, 0.05, 0.6), 0.012, "steel", 1, False, grad=(0.5, 1.0))
	# the gantry
	for sx in (-1, 1):
		k.tube([(sx * 0.72, 1.0, -0.12), (sx * 0.72, 1.72, -0.12)], 0.018, "steel", 6, grad=(0.2, 1.0))
	k.rbox((0, 1.75, -0.1), (1.5, 0.08, 0.3), 0.012, "steel", 1, False, grad=(0.3, 1.0))
	for x in (-0.45, 0.0, 0.45):
		k.lathe([(0.11, 0.0), (0.085, 0.03)], "copper", 8, c=(x, 1.68, -0.1), grad=(0.4, 1.0), cap_bottom=False, cap_top=False)
		disc(p.lamp, (x, 1.705, -0.1), 0.08, 0.02, "orange", 8, grad=(0.8, 1.0), face="-y")
	k.rbox((0, 1.7, 0.06), (1.4, 0.03, 0.02), 0.0, "steel_dark", grad=(0.4, 0.9))
	for i in range(5):
		x = -0.5 + i * 0.24
		k.rbox((x, 1.615, 0.072), (0.075, 0.15, 0.002), 0.0, "enamel_cream", xf=rot("z", 5.0 * ((i * 7) % 3 - 1)), grad=(0.6, 1.0))
		k.rbox((x, 1.64, 0.074), (0.05, 0.012, 0.001), 0.0, "iron", xf=rot("z", 5.0 * ((i * 7) % 3 - 1)), grad=(0.5, 0.9))
	# on the counter
	plate(k, (-0.45, 1.0, 0.04), 0.125, "orange")
	plate(k, (-0.1, 1.0, -0.02), 0.125, "copper")
	k.lathe([(0.06, 0.0), (0.06, 0.008), (0.045, 0.04), (0.0, 0.052)], "brass", 9, c=(0.3, 1.0, 0.14), grad=(0.3, 1.0))
	k.lathe([(0.008, 0.05), (0.008, 0.066), (0.0, 0.068)], "iron", 5, c=(0.3, 1.0, 0.14), grad=(0.5, 0.9), cap_bottom=False)
	bottle(k, (0.5, 1.0, -0.12), 0.028, 0.17, "enamel_red", "enamel_white")
	bottle(k, (0.57, 1.0, -0.1), 0.028, 0.17, "yellow", "enamel_red")
	k.lathe([(0.04, 0.0), (0.04, 0.012)], "crate_wood", 7, c=(0.62, 1.0, 0.12), grad=(0.4, 0.9))
	k.tube([(0.62, 1.01, 0.12), (0.62, 1.15, 0.12)], [0.004, 0.001], "steel", 4, grad=(0.3, 1.0))
	for i in range(3):
		k.rbox((0.62, 1.03 + i * 0.012, 0.12), (0.07, 0.002, 0.09), 0.0, "enamel_cream", xf=rot("y", 25.0 * i), grad=(0.7, 1.0))
	return p


def kitchen_swing_door() -> Piece:
	"""The café's swing door, pinned open: red, a porthole in a steel ring, cream bands, steel kick and push plates
	on both faces."""
	p = Piece("kitchen_swing_door")
	k = p.paint
	k.rbox((0, 1.05, 0.0), (0.98, 2.08, 0.044), 0.01, "enamel_red", 1, False, grad=(0.1, 1.0))
	for sz in (-1, 1):
		z = sz * 0.0235
		k.rbox((0, 0.2, z), (0.9, 0.34, 0.006), 0.0, "steel", grad=(0.3, 1.0))
		k.rbox((0, 0.42, z), (0.98, 0.04, 0.004), 0.0, "enamel_cream", grad=(0.5, 1.0))
		k.rbox((0, 1.92, z), (0.98, 0.04, 0.004), 0.0, "enamel_cream", grad=(0.5, 1.0))
		k.rbox((0.3, 1.1, z), (0.12, 0.3, 0.006), 0.0, "steel", grad=(0.3, 1.0))
		xf = rot("x", 90.0 * sz)
		k.lathe([(0.13, 0.0), (0.175, 0.0), (0.175, 0.016), (0.13, 0.016)], "steel", 12, c=(0, 1.52, z), xf=xf, grad=(0.3, 1.0), cap_bottom=False, cap_top=False)
		k.lathe([(0.132, 0.008), (0.0, 0.008)], "glass_pale", 12, c=(0, 1.52, z), xf=xf, grad=(0.25, 0.95), cap_bottom=False)
	for y in (0.12, 1.98):
		k.rbox((-0.485, y, 0.0), (0.03, 0.1, 0.064), 0.0, "steel_dark", grad=(0.3, 0.9))
	return p


def dry_store_shelving() -> Piece:
	"""The dry store: wire shelving with sacks of flour, tins of tomatoes, jars, bottles of oil, boxes, a crate of
	greens and the big stockpot."""
	p = Piece("dry_store_shelving")
	k = p.paint
	cz = 0.05
	shelving(k, 1.54, 0.38, 1.8, (0.16, 0.62, 1.08, 1.54), cz=cz)
	sack(k, (-0.48, 0.16, cz), 0.5, 0.2, 0.32)
	sack(k, (0.06, 0.16, cz), 0.5, 0.2, 0.32)
	sack(k, (-0.2, 0.36, cz), 0.5, 0.2, 0.32, turn=4)
	for x, y in ((-0.48, 0.26), (0.06, 0.26), (-0.2, 0.46)):
		label(k, "wheat", x, y, 0.13, 0.13, cz + 0.164)
	tin(k, (0.58, 0.16, cz), 0.12, 0.34, "yellow", 10)
	k.rbox((0.58, 0.34, cz + 0.122), (0.12, 0.1, 0.002), 0.0, "enamel_red", grad=(0.5, 1.0))
	for i in range(4):
		x = -0.64 + i * 0.17
		tin(k, (x, 0.62, cz + 0.06), 0.075, 0.2, "enamel_red", 6)
		label(k, "tomato", x, 0.72, 0.085, 0.11, cz + 0.06 + 0.077)
	for i, sw in enumerate(("orange", "yellow", "leaf")):
		x = 0.08 + i * 0.14
		tin(k, (x, 0.62, cz + 0.08), 0.058, 0.17, sw, 6)
		label(k, "jar", x, 0.7, 0.06, 0.07, cz + 0.08 + 0.06)
	box_carton(k, (0.58, 0.62 + 0.115, cz), (0.34, 0.23, 0.3))
	box_carton(k, (-0.52, 1.08 + 0.125, cz), (0.42, 0.25, 0.3))
	for i in range(3):
		bottle(k, (-0.18 + i * 0.1, 1.08, cz + 0.06), 0.04, 0.27, "yellow")
	bottle(k, (0.2, 1.08, cz + 0.05), 0.04, 0.3, "bin_green", "brass")
	bottle(k, (0.31, 1.08, cz + 0.08), 0.04, 0.3, "bin_green", "brass")
	for i in range(3):
		k.lathe([(0.05, 0.0), (0.11, 0.06)], "enamel_cream", 8, c=(0.58, 1.08 + i * 0.03, cz), grad=(0.3, 1.0), cap_top=False)
	crate(k, (-0.46, 1.54 + 0.1, cz), (0.46, 0.2, 0.3))
	for x, z, r in ((-0.56, cz, 0.08), (-0.4, cz + 0.03, 0.07), (-0.3, cz - 0.04, 0.06)):
		ball(k, (x, 1.6, z), r, "leaf", 6, 0.85)
	pot(k, (0.16, 1.54, cz), 0.15, 0.2, "steel")
	box_carton(k, (0.58, 1.54 + 0.1, cz), (0.3, 0.2, 0.28))
	return p


def empty_crates() -> Piece:
	"""Three empty vegetable crates, stacked askew, a cabbage leaf left in the top one."""
	p = Piece("empty_crates")
	k = p.paint
	crate(k, (0.0, 0.1, 0.0), (0.58, 0.2, 0.46))
	crate(k, (0.0, 0.3, 0.0), (0.54, 0.2, 0.43), turn=5)
	crate(k, (-0.01, 0.5, 0.0), (0.53, 0.2, 0.42), turn=-6)
	ball(k, (0.08, 0.42, 0.04), 0.07, "leaf", 6, 0.3)
	return p


def kitchen_back_door() -> Piece:
	"""The kitchen's back door, held open flat against the yard's wall: red, a wired window, a push bar, a steel
	kick plate, three hinges."""
	p = Piece("kitchen_back_door")
	k = p.paint
	k.rbox((0, 1.05, 0.0), (1.48, 2.08, 0.05), 0.01, "enamel_red", 1, False, grad=(0.1, 1.0))
	k.rbox((0, 0.18, 0.027), (1.4, 0.3, 0.006), 0.0, "steel", grad=(0.3, 1.0))
	k.rbox((-0.1, 1.6, 0.027), (0.56, 0.5, 0.01), 0.004, "iron", 1, False, grad=(0.3, 0.9))
	k.rbox((-0.1, 1.6, 0.033), (0.47, 0.41, 0.003), 0.0, "glass_pale", grad=(0.2, 0.9))
	for i in (-1, 0, 1):
		k.rbox((-0.1 + i * 0.118, 1.6, 0.0355), (0.006, 0.41, 0.001), 0.0, "iron", grad=(0.5, 0.9))
		k.rbox((-0.1, 1.6 + i * 0.103, 0.0355), (0.47, 0.006, 0.001), 0.0, "iron", grad=(0.5, 0.9))
	k.tube([(-0.62, 1.05, 0.03), (-0.62, 1.05, 0.075), (0.5, 1.05, 0.075), (0.5, 1.05, 0.03)], 0.02, "steel", 6, grad=(0.3, 1.0))
	k.rbox((-0.62, 1.05, 0.035), (0.09, 0.14, 0.02), 0.004, "iron", 1, False, grad=(0.3, 0.9))
	k.rbox((0, 0.36, 0.0265), (1.48, 0.04, 0.004), 0.0, "enamel_cream", grad=(0.5, 1.0))
	for y in (0.3, 1.05, 1.8):
		k.rbox((0.735, y, -0.01), (0.05, 0.13, 0.08), 0.0, "steel_dark", grad=(0.3, 0.9))
	return p


def kitchen_wall_board() -> Piece:
	"""The specials board, its back on the wall's face (z = 0): a slate in a wooden frame chalked with a pie, a
	tally and three lines, a ledge with chalk and a duster."""
	p = Piece("kitchen_wall_board")
	k = p.paint
	k.rbox((0, 1.7, 0.032), (1.3, 0.86, 0.032), 0.008, "crate_wood", 1, False, grad=(0.2, 1.0))
	k.rbox((0, 1.7, 0.049), (1.18, 0.74, 0.004), 0.0, "iron", grad=(0.3, 0.75))
	z = 0.052
	for i in range(4):
		k.rbox((-0.46 + i * 0.045, 1.92, z), (0.012, 0.13, 0.001), 0.0, "enamel_white", xf=rot("z", 4.0 * (i % 2) - 2), grad=(0.6, 1.0))
	k.rbox((-0.39, 1.92, z), (0.012, 0.24, 0.001), 0.0, "enamel_white", xf=rot("z", 62), grad=(0.6, 1.0))
	for i, w in enumerate((0.42, 0.3, 0.36)):
		k.rbox((-0.5 + w / 2, 1.7 - i * 0.11, z), (w, 0.016, 0.001), 0.0, "enamel_white" if i != 1 else "yellow", xf=rot("z", 1.5 - i), grad=(0.6, 1.0))
	ring = [(0.28 + 0.16 * math.cos(i * math.tau / 12), 1.74 + 0.16 * math.sin(i * math.tau / 12), z) for i in range(13)]
	k.tube(ring, 0.007, "enamel_white", 3, grad=(0.6, 1.0), caps=False)
	for i in (-1, 0, 1):
		k.rbox((0.28 + i * 0.08, 1.74, z), (0.01, 0.3 - abs(i) * 0.05, 0.001), 0.0, "enamel_white", xf=rot("z", 35), grad=(0.6, 1.0))
		k.rbox((0.28 + i * 0.08, 1.74, z), (0.01, 0.3 - abs(i) * 0.05, 0.001), 0.0, "enamel_white", xf=rot("z", -35), grad=(0.6, 1.0))
	for i in range(3):
		k.tube([(0.02 + i * 0.03, 1.5 + i * 0.03, z), (0.05 + i * 0.03, 1.56 + i * 0.03, z)], 0.004, "orange", 3, grad=(0.6, 1.0))
	k.rbox((0, 1.255, 0.06), (1.3, 0.03, 0.09), 0.006, "crate_wood", 1, False, grad=(0.4, 1.0))
	k.rbox((-0.3, 1.28, 0.07), (0.08, 0.016, 0.016), 0.0, "enamel_white", xf=rot("y", 20), grad=(0.6, 1.0))
	k.rbox((-0.18, 1.28, 0.065), (0.07, 0.016, 0.016), 0.0, "yellow", xf=rot("y", -30), grad=(0.6, 1.0))
	k.rbox((0.32, 1.292, 0.062), (0.15, 0.04, 0.06), 0.008, "sack", 1, True, grad=(0.3, 1.0))
	k.rbox((0.32, 1.317, 0.062), (0.15, 0.012, 0.06), 0.004, "crate_wood", 1, False, grad=(0.5, 1.0))
	return p


def kitchen_wall_clock() -> Piece:
	"""On the wall by the fridge (z = 0 its face): the kitchen's red-rimmed clock, a first-aid box and a steel
	paper-towel dispenser with a sheet hanging out."""
	p = Piece("kitchen_wall_clock")
	k = p.paint
	disc(k, (-0.25, 2.0, 0.016), 0.2, 0.05, "enamel_red", 14)
	disc(k, (-0.25, 2.0, 0.02), 0.17, 0.05, "enamel_cream", 14, grad=(0.6, 1.0))
	for i in range(12):
		a = i * math.tau / 12
		k.rbox((-0.25 + 0.135 * math.sin(a), 2.0 + 0.135 * math.cos(a), 0.0705), (0.012, 0.03, 0.001), 0.0, "iron", xf=rot("z", -math.degrees(a)), grad=(0.5, 0.9))
	k.rbox((-0.25 + 0.035, 2.0 + 0.03, 0.072), (0.016, 0.1, 0.002), 0.0, "iron", xf=rot("z", -50), grad=(0.5, 0.9))
	k.rbox((-0.25 - 0.02, 2.0 + 0.06, 0.073), (0.012, 0.14, 0.002), 0.0, "iron", xf=rot("z", 18), grad=(0.5, 0.9))
	disc(k, (-0.25, 2.0, 0.07), 0.014, 0.008, "enamel_red", 6)
	k.rbox((0.28, 1.62, 0.07), (0.34, 0.38, 0.1), 0.012, "enamel_white", 1, False, grad=(0.2, 1.0))
	k.rbox((0.28, 1.62, 0.1215), (0.18, 0.055, 0.003), 0.0, "bin_green", grad=(0.5, 1.0))
	k.rbox((0.28, 1.62, 0.1215), (0.055, 0.18, 0.003), 0.0, "bin_green", grad=(0.5, 1.0))
	k.rbox((0.28, 1.83, 0.07), (0.1, 0.03, 0.03), 0.006, "steel", 1, False, grad=(0.4, 1.0))
	k.rbox((-0.25, 1.4, 0.075), (0.3, 0.36, 0.12), 0.014, "steel", 1, False, grad=(0.2, 1.0))
	k.rbox((-0.25, 1.46, 0.137), (0.2, 0.012, 0.004), 0.0, "iron", grad=(0.4, 0.8))
	k.rbox((-0.25, 1.19, 0.08), (0.2, 0.08, 0.004), 0.0, "enamel_cream", xf=rot("x", 8), grad=(0.6, 1.0))
	return p


def kitchen_aprons() -> Piece:
	"""A peg rail on the wall (z = 0 its face): two cream aprons with the café's red band, a chef's hat, a
	checked tea towel."""
	p = Piece("kitchen_aprons")
	k = p.paint
	k.rbox((0, 1.78, 0.03), (1.3, 0.08, 0.028), 0.006, "crate_wood", 1, False, grad=(0.3, 1.0))
	for i, x in enumerate((-0.48, -0.16, 0.16, 0.48)):
		k.tube([(x, 1.78, 0.044), (x, 1.78, 0.1), (x, 1.82, 0.115)], 0.012, "brass", 5, grad=(0.3, 1.0))
		if i < 2:
			k.rbox((x, 1.2, 0.07), (0.38, 0.8, 0.022), 0.008, "enamel_cream", 1, True, xf=rot("z", 2.0 - 4.0 * i), grad=(0.15, 1.0))
			k.rbox((x, 1.62, 0.072), (0.24, 0.3, 0.02), 0.008, "enamel_cream", 1, True, grad=(0.5, 1.0))
			k.rbox((x, 1.42, 0.0825), (0.385, 0.05, 0.003), 0.0, "enamel_red", xf=rot("z", 2.0 - 4.0 * i), grad=(0.5, 1.0))
			k.rbox((x + 0.02, 1.08, 0.0825), (0.18, 0.16, 0.003), 0.0, "sack", grad=(0.5, 0.95))
	k.lathe([(0.11, 0.0), (0.11, 0.1), (0.15, 0.14), (0.16, 0.22), (0.1, 0.27), (0.0, 0.28)], "enamel_white", 9, c=(0.16, 1.5, 0.11), scale=(1.0, 0.55), grad=(0.3, 1.0))
	k.rbox((0.48, 1.5, 0.065), (0.24, 0.5, 0.014), 0.006, "enamel_cream", 1, True, grad=(0.2, 1.0))
	for i in range(4):
		k.rbox((0.48, 1.32 + i * 0.12, 0.0725), (0.24, 0.035, 0.002), 0.0, "enamel_red", grad=(0.5, 1.0))
	for dx in (-0.06, 0.06):
		k.rbox((0.48 + dx, 1.5, 0.0728), (0.03, 0.5, 0.002), 0.0, "enamel_red", grad=(0.3, 1.0))
	return p


# --- The walk-in freezer -----------------------------------------------------------------------------

def freezer_door() -> Piece:
	"""The cold room's heavy door, swung open: a thick white leaf in a steel edge, a chequered kick plate, three
	strap hinges, a dial thermometer, the big red-gripped lever latch; its gasket and the release knob inside."""
	p = Piece("freezer_door")
	k = p.paint
	k.rbox((0, 1.06, 0.0), (1.56, 2.06, 0.08), 0.016, "enamel_white", 1, False, grad=(0.1, 1.0))
	for z, sw in ((0.043, "steel"), (-0.043, "rubber")):
		for y in (0.07, 2.05):
			k.rbox((0, y, z), (1.56, 0.06, 0.008), 0.0, sw, grad=(0.4, 1.0))
		for sx in (-1, 1):
			k.rbox((sx * 0.75, 1.06, z), (0.06, 1.92, 0.008), 0.0, sw, grad=(0.2, 1.0))
	k.rbox((0, 1.2, 0.042), (1.2, 1.36, 0.008), 0.004, "enamel_white", 1, False, grad=(0.35, 1.0))
	k.rbox((0, 0.3, 0.043), (1.36, 0.34, 0.006), 0.0, "steel_dark", grad=(0.3, 0.95))
	for i in range(6):
		k.rbox((-0.55 + i * 0.22, 0.3, 0.0465), (0.1, 0.02, 0.002), 0.0, "steel", xf=rot("z", 45.0 if i % 2 else -45.0), grad=(0.7, 1.0))
	for y in (0.4, 1.06, 1.72):
		k.rbox((0.56, y, 0.045), (0.38, 0.07, 0.01), 0.004, "steel", 1, False, grad=(0.3, 1.0))
		k.tube([(0.776, y - 0.07, 0.03), (0.776, y + 0.07, 0.03)], 0.022, "steel_dark", 6, grad=(0.3, 0.95))
	disc(k, (0.2, 1.74, 0.046), 0.07, 0.012, "steel", 10)
	disc(k, (0.2, 1.74, 0.056), 0.058, 0.003, "enamel_cream", 10, grad=(0.6, 1.0))
	k.rbox((0.215, 1.755, 0.06), (0.05, 0.007, 0.001), 0.0, "enamel_red", xf=rot("z", 40), grad=(0.6, 1.0))
	# the latch
	k.rbox((-0.6, 1.1, 0.047), (0.15, 0.36, 0.014), 0.006, "steel", 1, False, grad=(0.3, 1.0))
	disc(k, (-0.6, 1.14, 0.05), 0.05, 0.016, "steel_dark", 8)
	k.tube([(-0.6, 1.14, 0.054), (-0.44, 1.06, 0.054)], 0.015, "steel", 6, grad=(0.4, 1.0))
	k.tube([(-0.44, 1.06, 0.054), (-0.3, 0.99, 0.054)], 0.018, "enamel_red", 6, grad=(0.4, 1.0))
	# inside: the release knob
	disc(k, (-0.6, 1.1, -0.047), 0.055, 0.02, "yellow", 8, grad=(0.5, 1.0), face="-z")
	k.rbox((-0.6, 1.1, -0.044), (0.17, 0.17, 0.004), 0.0, "bin_green", grad=(0.5, 0.9))
	# inside (the face the kitchen sees while it stands open): a pressed panel, the cold room's snowflake, a kick
	# plate, rime creeping up from the sill
	k.rbox((0, 1.2, -0.042), (1.2, 1.36, 0.008), 0.004, "enamel_white", 1, False, grad=(0.35, 1.0))
	k.rbox((0, 0.3, -0.043), (1.36, 0.34, 0.006), 0.0, "steel_dark", grad=(0.3, 0.95))
	picture(k, "snow", (0.2, 1.4, -0.0475), (-0.2, 1.4, -0.0475), (-0.2, 1.8, -0.0475), (0.2, 1.8, -0.0475))
	rng = random.Random(17)
	tops = [rng.uniform(0.22, 0.62) for _ in range(9)]
	for i in range(8):
		x0, x1 = -0.68 + i * 0.17, -0.68 + (i + 1) * 0.17
		facing(k, [(x0, 0.1, -0.048), (x1, 0.1, -0.048), (x1, tops[i + 1], -0.048), (x0, tops[i], -0.048)], (0, 0, -1), "frost", (0.9, 0.4), (0.1, 0.62))
	return p


def freezer_strip_curtain() -> Piece:
	"""The cold room's doorway: steel jambs, an insulated header up to the ceiling and a curtain of overlapping
	PVC strips to walk through."""
	p = Piece("freezer_strip_curtain")
	k = p.paint
	for sx in (-1, 1):
		k.rbox((sx * 0.575, 1.05, 0.0), (0.05, 2.1, 0.14), 0.006, "steel", 1, False, grad=(0.15, 1.0))
	k.rbox((0, 2.8, 0.0), (1.2, 1.4, 0.12), 0.01, "enamel_white", 1, False, grad=(0.3, 1.0))
	k.rbox((0, 2.13, 0.0), (1.2, 0.06, 0.15), 0.006, "steel", 1, False, grad=(0.4, 1.0))
	k.rbox((0, 2.07, 0.0), (1.1, 0.05, 0.04), 0.0, "steel_dark", grad=(0.3, 0.9))
	for i in range(5):
		x = -0.44 + i * 0.22
		z = 0.009 if i % 2 else -0.009
		p.clear.rbox((x, 1.05, z), (0.27, 2.0, 0.004), 0.0, "ice_blue", xf=rot("y", 3.0 if i % 2 else -3.0), grad=(0.3, 1.0))
		k.rbox((x, 2.035, z), (0.25, 0.03, 0.012), 0.0, "steel", grad=(0.4, 0.9))
	return p


def freezer_shelving(name: str, w: float, seed: int) -> Piece:
	"""Cold-room wire shelving: frosted cartons with a snowflake label, bags of ice, tubs; icicles under a shelf."""
	p = Piece(name)
	k = p.paint
	rng = random.Random(seed)
	d = 0.43
	tiers = (0.14, 0.58, 1.02, 1.46)
	shelving(k, w - 0.03, d, 1.8, tiers)
	for ti, y in enumerate(tiers):
		x = -w / 2 + 0.06
		while x < w / 2 - 0.2:
			kind = rng.choice(("box", "box", "bag", "tub"))
			if kind == "box":
				bw = min(rng.uniform(0.32, 0.42), w / 2 - 0.04 - x)
				bh = rng.uniform(0.2, 0.3)
				box_carton(k, (x + bw / 2, y + bh / 2, 0.0), (bw, bh, 0.32), frost=True, mark="snow")
				x += bw + 0.03
			elif kind == "bag":
				ball(k, (x + 0.15, y, 0.0), 0.15, "ice_blue", 7, 0.62, scale=(1.0, 0.9))
				ball(k, (x + 0.15, y + 0.17, 0.0), 0.03, "ice_blue", 5, 1.2)
				x += 0.33
			else:
				tin(k, (x + 0.11, y, 0.0), 0.11, 0.2, "enamel_white", 9)
				k.lathe([(0.115, 0.2), (0.115, 0.215), (0.0, 0.22)], "blue_plastic", 9, c=(x + 0.11, y, 0.0), grad=(0.5, 1.0), cap_bottom=False)
				x += 0.26
		if ti in (1, 3):
			icicles(k, -w / 2 + 0.1, w / 2 - 0.1, y - 0.01, d / 2 - 0.018, 4, seed + ti, 0.11)
	k.rbox((0, 1.805, 0.0), (w * 0.9, 0.014, d * 0.8), 0.006, "frost", 1, True, grad=(0.6, 1.0))
	return p


def freezer_frost_north() -> Piece:
	"""Rime where the back wall meets the ceiling: a ledge of snow, a ragged white band under it, icicles."""
	p = Piece("freezer_frost_north")
	k = p.paint
	rng = random.Random(12)
	z = 0.075
	k.rbox((0, CEILING - 0.07, z + 0.04), (2.7, 0.14, 0.1), 0.04, "frost", 2, True, grad=(0.4, 1.0))
	n = 14
	bottoms = [CEILING - 0.14 - rng.uniform(0.12, 0.42) for _ in range(n + 1)]
	for i in range(n):
		x0, x1 = -1.35 + i * 2.7 / n, -1.35 + (i + 1) * 2.7 / n
		facing(k, [(x0, bottoms[i], z), (x1, bottoms[i + 1], z), (x1, CEILING - 0.1, z), (x0, CEILING - 0.1, z)], (0, 0, 1), "frost", (0.3, 0.95),
			(CEILING - 0.56, CEILING - 0.1))
	icicles(k, -1.25, 1.25, CEILING - 0.13, z + 0.06, 9, 5, 0.34)
	return p


def freezer_frost_floor() -> Piece:
	"""Rime on the freezer's floor by its west wall: two ragged patches and a little drift."""
	p = Piece("freezer_frost_floor")
	k = p.paint
	a = [(0.28 * math.cos(t), -0.2 + 0.52 * math.sin(t)) for t in [i * math.tau / 9 for i in range(9)]]
	rime(k, a, 0.0, lift=0.018, seed=3)
	b = [(-0.08 + 0.18 * math.cos(t), 0.55 + 0.2 * math.sin(t)) for t in [i * math.tau / 7 for i in range(7)]]
	rime(k, b, 0.0, lift=0.014, seed=4)
	ball(k, (-0.2, 0.0, -0.5), 0.1, "frost", 6, 0.36)
	return p


def freezer_lamp() -> Piece:
	"""The cold room's caged bulkhead lamp."""
	p = Piece("freezer_lamp")
	k = p.paint
	k.lathe([(0.11, CEILING - 0.07), (0.15, CEILING - 0.06), (0.15, CEILING)], "steel", 10, grad=(0.3, 1.0), cap_top=False)
	p.lamp.lathe([(0.0, CEILING - 0.19), (0.07, CEILING - 0.17), (0.1, CEILING - 0.12), (0.1, CEILING - 0.07)], "ice_blue", 10, grad=(0.6, 1.0), cap_top=False)
	for i in range(4):
		c, s = math.cos(i * math.pi / 2 + 0.4), math.sin(i * math.pi / 2 + 0.4)
		k.tube([(c * 0.118, CEILING - 0.07, s * 0.118), (c * 0.118, CEILING - 0.13, s * 0.118), (c * 0.08, CEILING - 0.19, s * 0.08), (0, CEILING - 0.215, 0)], 0.006, "iron", 4,
			grad=(0.3, 0.9))
	ring = [(0.118 * math.cos(i * math.tau / 8), CEILING - 0.13, 0.118 * math.sin(i * math.tau / 8)) for i in range(9)]
	k.tube(ring, 0.006, "iron", 4, grad=(0.5, 0.9), caps=False)
	return p


def freezer_hatch() -> Piece:
	"""The floor hatch's leaf, about its box's foot (1.4 x 0.12 x 1.4; its hinge is the -z edge): chequer plate with
	worn chevrons, a ring pull in its pocket, hinge knuckles; ribs and an insulated panel under it."""
	p = Piece("freezer_hatch")
	k = p.paint
	k.rbox((0, 0.075, 0.0), (1.4, 0.09, 1.4), 0.006, "steel_dark", 1, False, grad=(0.2, 0.9))
	picture(k, "hatch", (-0.694, 0.1203, 0.694), (0.694, 0.1203, 0.694), (0.694, 0.1203, -0.694), (-0.694, 0.1203, -0.694))
	rim(k, 0.0, 0.03, 0.0, 1.26, 1.26, 0.06, 0.03, "steel", grad=(0.3, 0.8))
	k.rbox((0, 0.02, 0.0), (1.24, 0.02, 1.24), 0.0, "enamel_white", grad=(0.3, 0.8))
	for x in (-0.3, 0.3):
		k.rbox((x, 0.012, 0.0), (0.05, 0.024, 1.24), 0.0, "steel", grad=(0.3, 0.8))
	ring = [(0.05 * math.cos(i * math.tau / 8), 0.1245, 0.44 + 0.04 * math.sin(i * math.tau / 8)) for i in range(9)]
	k.tube(ring, 0.007, "steel", 4, grad=(0.6, 1.0), caps=False)
	k.rbox((0, 0.123, 0.49), (0.05, 0.008, 0.024), 0.0, "steel_dark", grad=(0.5, 0.9))
	for x0 in (-0.5, 0.26):
		k.tube([(x0, 0.098, -0.7), (x0 + 0.24, 0.098, -0.7)], 0.022, "steel", 6, grad=(0.3, 1.0))
	return p


def freezer_hatch_rim() -> Piece:
	"""The steel angle round the hatch's hole, bolted to the floor."""
	p = Piece("freezer_hatch_rim")
	k = p.paint
	rim(k, 0.0, 0.007, 0.0, 1.41, 1.41, 0.07, 0.007, "steel", grad=(0.5, 0.95))
	for i in range(3):
		for sx in (-1, 1):
			k.lathe([(0.012, 0.0), (0.012, 0.005), (0.0, 0.007)], "steel_dark", 5, c=(sx * 0.74, 0.007, -0.5 + i * 0.5), grad=(0.5, 0.9), cap_bottom=False)
			k.lathe([(0.012, 0.0), (0.012, 0.005), (0.0, 0.007)], "steel_dark", 5, c=(-0.5 + i * 0.5, 0.007, sx * 0.74), grad=(0.5, 0.9), cap_bottom=False)
	return p


def freezer_box() -> Piece:
	"""A carton of frozen peas, about its box's foot (0.6 x 0.4 x 0.5): the printed sides (a pod of smiling peas, no
	lettering), taped kraft flaps, rime on its lid and a few small icicles."""
	p = Piece("freezer_box")
	k = p.paint
	w, h, d = 0.3, 0.4, 0.25
	picture(k, "pea_side", (-w, 0, d), (w, 0, d), (w, h, d), (-w, h, d))
	picture(k, "pea_side", (w, 0, -d), (-w, 0, -d), (-w, h, -d), (w, h, -d))
	picture(k, "pea_end", (w, 0, d), (w, 0, -d), (w, h, -d), (w, h, d))
	picture(k, "pea_end", (-w, 0, -d), (-w, 0, d), (-w, h, d), (-w, h, -d))
	picture(k, "pea_top", (-w, h, d), (w, h, d), (w, h, -d), (-w, h, -d))
	facing(k, [(-w, 0, -d), (w, 0, -d), (w, 0, d), (-w, 0, d)], (0, -1, 0), "cardboard", (0.2, 0.4))
	for sz in (-1, 1):
		k.rbox((0, h + 0.002, sz * 0.045), (0.6, 0.004, 0.006), 0.0, "sack", grad=(0.5, 0.9))
	rime(k, [(-0.26, -0.21), (-0.05, -0.21), (0.02, -0.12), (-0.12, -0.04), (-0.26, -0.08)], h, lift=0.014, seed=7)
	rime(k, [(0.26, 0.21), (0.26, 0.02), (0.16, 0.08), (0.08, 0.21)], h, lift=0.012, seed=8)
	return p


def freezer_panel() -> Piece:
	"""One metre of the cold room's wall lining, its back on the wall's face (z = 0): a white insulated panel with
	two pressed flutes, a steel joint cap, a steel cove at the floor and rime creeping up from it. Stretched along x."""
	p = Piece("freezer_panel")
	k = p.paint
	t = PANEL_T
	rng = random.Random(21)
	k.rbox((0, PANEL_H / 2, t / 2), (1.0, PANEL_H, t), 0.0, "enamel_white", grad=(0.12, 1.0))
	for x in (-0.17, 0.17):
		k.rbox((x, PANEL_H / 2 + 0.05, t + 0.0005), (0.02, PANEL_H - 0.3, 0.001), 0.0, "enamel_white", grad=(0.05, 0.4))
	k.rbox((0.48, PANEL_H / 2, t + 0.005), (0.04, PANEL_H, 0.012), 0.0, "steel", grad=(0.15, 1.0))
	prism(k, [(t, 0.0), (t + 0.06, 0.0), (t + 0.06, 0.02), (t + 0.02, 0.1), (t, 0.1)], -0.5, 0.5, "steel", grad=(0.3, 1.0))
	n = 6
	tops = [rng.uniform(0.18, 0.5) for _ in range(n + 1)]
	tops[0] = tops[n] = 0.3
	for i in range(n):
		x0, x1 = -0.5 + i / n, -0.5 + (i + 1) / n
		facing(k, [(x0, 0.1, t + 0.002), (x1, 0.1, t + 0.002), (x1, tops[i + 1], t + 0.002), (x0, tops[i], t + 0.002)], (0, 0, 1), "frost", (0.9, 0.35), (0.1, 0.5))
	return p


# --- The bin yard ------------------------------------------------------------------------------------

def wheelie_bin(name: str, sw: str, lid: str) -> Piece:
	"""A wheelie bin, its front to +z: a tapered body with ribs, a collar, two wheels on an axle, a handle bar;
	its lid shut, ajar over black bags, or thrown back with cardboard sticking out."""
	p = Piece(name)
	k = p.paint
	c = (0.0, 0.0, 0.02)
	q = math.sqrt(2.0)
	k.lathe([(0.25 * q, 0.12), (0.31 * q, 0.98)], sw, 4, c=c, scale=(1.0, 0.968), grad=(0.12, 0.95), soft=False, turn=0.5)
	k.lathe([(0.33 * q, 0.97), (0.33 * q, 1.03)], sw, 4, c=c, scale=(1.0, 0.968), grad=(0.5, 1.0), soft=False, turn=0.5, cap_top=lid == "shut")
	if lid != "shut":
		k.lathe([(0.3 * q, 1.03), (0.3 * q, 0.9), (0.0, 0.9)], "rubber", 4, c=c, scale=(1.0, 0.968), grad=(0.2, 0.5), soft=False, turn=0.5, cap_bottom=False, cap_top=False)
	for x in (-0.16, 0.0, 0.16):
		k.rbox((x, 0.55, 0.296), (0.035, 0.66, 0.02), 0.006, sw, 1, False, xf=rot("x", 3.6), grad=(0.2, 1.0))
	k.rbox((0, 0.06, 0.2), (0.4, 0.12, 0.08), 0.01, sw, 1, False, grad=(0.1, 0.5))
	k.rbox((0.08, 0.78, 0.313), (0.1, 0.1, 0.003), 0.0, "enamel_cream", xf=rot("x", 3.6), grad=(0.5, 1.0))
	for sx, face in ((-1, "-x"), (1, "+x")):
		disc(k, (sx * 0.3, 0.12, -0.22), 0.12, 0.055, "rubber", 10, grad=(0.3, 0.9), face=face)
		disc(k, (sx * 0.352, 0.12, -0.22), 0.05, 0.008, "steel_dark", 6, grad=(0.4, 0.9), face=face)
	k.tube([(-0.3, 0.12, -0.22), (0.3, 0.12, -0.22)], 0.016, "steel_dark", 5, grad=(0.4, 0.8))
	k.tube([(-0.26, 1.0, -0.3), (0.26, 1.0, -0.3)], 0.018, sw, 6, grad=(0.4, 1.0))
	for sx in (-1, 1):
		k.rbox((sx * 0.26, 1.0, -0.28), (0.04, 0.05, 0.07), 0.0, sw, grad=(0.3, 0.9))
	# the lid, about its hinge at the back
	angle = {"shut": 0.0, "ajar": 24.0, "open": 88.0}[lid]
	a = math.radians(angle)
	hy, hz = 1.03, -0.3

	def on_lid(y: float, z: float) -> tuple:
		return (hy + y * math.cos(a) + z * math.sin(a), hz - y * math.sin(a) + z * math.cos(a))

	y, z = on_lid(0.025, 0.325)
	k.rbox((0, y, z), (0.7, 0.05, 0.65), 0.018, sw, 1, True, xf=rot("x", -angle), grad=(0.3, 1.0))
	y, z = on_lid(0.012, 0.632)
	k.rbox((0, y, z), (0.3, 0.03, 0.024), 0.006, sw, 1, False, xf=rot("x", -angle), grad=(0.3, 0.9))
	if lid == "ajar":
		ball(k, (-0.08, 0.86, 0.0), 0.21, "rubber", 7, 0.6, grad=(0.3, 1.0))
		ball(k, (0.13, 0.9, 0.12), 0.16, "rubber", 7, 0.62, grad=(0.3, 1.0))
		k.lathe([(0.03, 0.0), (0.012, 0.03), (0.035, 0.07)], "rubber", 5, c=(-0.08, 1.1, 0.0), grad=(0.5, 1.0))
	elif lid == "open":
		k.rbox((-0.06, 1.02, 0.02), (0.42, 0.5, 0.02), 0.0, "cardboard", xf=rot("z", 9) @ rot("x", 8), grad=(0.3, 1.0))
		k.rbox((0.1, 0.98, 0.1), (0.34, 0.4, 0.02), 0.0, "cardboard", xf=rot("z", -12) @ rot("x", -6), grad=(0.3, 1.0))
		ball(k, (0.05, 0.88, -0.1), 0.15, "rubber", 6, 0.6, grad=(0.3, 1.0))
	return p


def grease_drum() -> Piece:
	"""The fryer's waste-oil drum: red oxide, two rolled hoops, a yellow band, a bung and a steel funnel left in it."""
	p = Piece("grease_drum")
	k = p.paint
	r = 0.28
	prof = [(r * 0.95, 0.0), (r, 0.02), (r, 0.27), (r + 0.012, 0.28), (r + 0.012, 0.31), (r, 0.32), (r, 0.57), (r + 0.012, 0.58), (r + 0.012, 0.61), (r, 0.62),
		(r, 0.87), (r - 0.01, 0.885)]
	k.lathe(prof, "rust", 12, grad=(0.1, 1.0))
	k.lathe([(r + 0.003, 0.39), (r + 0.003, 0.5)], "yellow", 12, grad=(0.3, 1.0), cap_bottom=False, cap_top=False)
	k.lathe([(r - 0.01, 0.885), (r - 0.03, 0.87), (0.0, 0.87)], "rust", 12, grad=(0.5, 0.8), cap_bottom=False)
	k.lathe([(0.03, 0.87), (0.03, 0.895), (0.0, 0.9)], "steel_dark", 6, c=(0.15, 0.0, 0.05), grad=(0.4, 0.9), cap_bottom=False)
	k.lathe([(0.022, 0.86), (0.022, 0.92), (0.11, 1.02), (0.1, 1.02), (0.014, 0.925)], "steel", 9, c=(-0.08, 0.0, -0.04), grad=(0.3, 1.0), cap_bottom=False, cap_top=False)
	k.rbox((0.0, 0.5, r + 0.004), (0.05, 0.6, 0.003), 0.0, "iron", grad=(0.3, 0.6))
	return p


def bin_yard_crates() -> Piece:
	"""The yard's stack: two blue bread trays, a red bottle crate of empties and a wooden crate of cabbage leaves
	on them, flattened cardboard leaning on the side."""
	p = Piece("bin_yard_crates")
	k = p.paint
	crate(k, (0.0, 0.14, -0.02), (0.76, 0.28, 0.6), "blue_plastic", slats=3)
	crate(k, (0.0, 0.42, -0.02), (0.74, 0.28, 0.58), "blue_plastic", turn=3, slats=3)
	crate(k, (-0.14, 0.68, 0.02), (0.42, 0.24, 0.32), "enamel_red", turn=-10)
	for i in range(4):
		bottle(k, (-0.24 + (i % 2) * 0.17, 0.58, -0.05 + (i // 2) * 0.14), 0.036, 0.3, "bin_green", "brass")
	crate(k, (0.22, 0.66, -0.1), (0.28, 0.2, 0.38), "crate_wood", turn=6)
	ball(k, (0.22, 0.62, -0.14), 0.09, "leaf", 6, 0.6)
	ball(k, (0.24, 0.64, 0.0), 0.07, "leaf", 6, 0.6)
	k.rbox((-0.1, 0.285, 0.35), (0.5, 0.52, 0.02), 0.0, "cardboard", xf=rot("x", 6), grad=(0.2, 1.0))
	k.rbox((0.02, 0.24, 0.378), (0.4, 0.42, 0.015), 0.0, "cardboard", xf=rot("x", 3) @ rot("z", 5), grad=(0.2, 0.9))
	return p


def kitchen_sacks() -> Piece:
	"""Dry goods against the wall (front +z): flour sacks stacked three high, a potato sack standing open, two
	crates of vegetables and a carton on them."""
	p = Piece("kitchen_sacks")
	k = p.paint
	sack(k, (-0.42, 0.0, -0.02), 0.62, 0.2, 0.42)
	sack(k, (-0.4, 0.19, 0.0), 0.6, 0.2, 0.4, turn=5)
	sack(k, (-0.44, 0.38, -0.02), 0.58, 0.19, 0.4, turn=-6)
	k.lathe([(0.17, 0.0), (0.21, 0.08), (0.22, 0.4), (0.19, 0.56), (0.2, 0.6)], "sack", 8, c=(0.1, 0.0, -0.02), grad=(0.15, 1.0), cap_top=False)
	for i, (dx, dz) in enumerate(((0, 0), (0.08, 0.05), (-0.07, 0.06), (0.02, -0.08), (-0.06, -0.05))):
		ball(k, (0.1 + dx, 0.55 + (i % 2) * 0.02, -0.02 + dz), 0.06, "crate_wood", 5, 0.8, grad=(0.5, 1.0))
	crate(k, (0.5, 0.14, 0.0), (0.4, 0.28, 0.44), "crate_wood")
	crate(k, (0.5, 0.42, -0.01), (0.4, 0.28, 0.44), "crate_wood", turn=4)
	for i, sw in enumerate(("orange", "leaf", "enamel_red", "orange", "leaf", "enamel_red")):
		ball(k, (0.38 + (i % 3) * 0.12, 0.5, -0.1 + (i // 3) * 0.18), 0.065, sw, 6, 0.85)
	return p


def kitchen_mop_corner() -> Piece:
	"""The cleaner's corner against the wall (front +z): a yellow mop bucket on castors with its wringer and a mop
	standing in it, a broom leaning on the wall, a wet-floor cone."""
	p = Piece("kitchen_mop_corner")
	k = p.paint
	k.rbox((-0.1, 0.24, 0.0), (0.36, 0.3, 0.44), 0.03, "yellow", 1, True, grad=(0.15, 1.0))
	rim(k, -0.1, 0.39, 0.0, 0.38, 0.46, 0.03, 0.03, "yellow")
	k.rbox((-0.1, 0.43, -0.12), (0.3, 0.14, 0.16), 0.012, "enamel_red", 1, False, grad=(0.3, 1.0))
	for sx in (-1, 1):
		for sz in (-1, 1):
			disc(k, (-0.1 + sx * 0.14, 0.045, sz * 0.17), 0.045, 0.03, "rubber", 6, face="+x")
	k.tube([(-0.1, 0.3, 0.08), (-0.06, 0.9, -0.06), (-0.02, 1.45, -0.2)], 0.014, "crate_wood", 5, grad=(0.3, 1.0))
	k.lathe([(0.1, 0.0), (0.09, 0.1), (0.04, 0.16)], "enamel_cream", 7, c=(-0.1, 0.28, 0.08), grad=(0.4, 1.0))
	k.tube([(0.3, 0.06, 0.02), (0.3, 0.8, -0.1), (0.3, 1.5, -0.22)], 0.013, "crate_wood", 5, grad=(0.3, 1.0))
	k.rbox((0.3, 0.05, 0.03), (0.3, 0.1, 0.06), 0.01, "enamel_red", 1, False, xf=rot("x", -10), grad=(0.2, 1.0))
	k.lathe([(0.15, 0.0), (0.15, 0.02), (0.13, 0.025), (0.035, 0.5), (0.0, 0.5)], "yellow", 4, c=(0.22, 0.0, 0.26), grad=(0.2, 1.0), soft=False, turn=45)
	k.rbox((0.22, 0.25, 0.26), (0.13, 0.03, 0.13), 0.0, "iron", grad=(0.5, 0.9))
	return p


def kitchen_trolley() -> Piece:
	"""A steel clearing trolley against the wall (front +z): three shelves on castors, a tub of dirty plates, a
	stack of trays, a rack of glasses."""
	p = Piece("kitchen_trolley")
	k = p.paint
	w, d = 0.86, 0.52
	for sx in (-1, 1):
		for sz in (-1, 1):
			k.tube([(sx * (w / 2 - 0.02), 0.09, sz * (d / 2 - 0.02)), (sx * (w / 2 - 0.02), 0.92, sz * (d / 2 - 0.02))], 0.016, "steel", 5, grad=(0.2, 1.0))
			disc(k, (sx * (w / 2 - 0.02), 0.05, sz * (d / 2 - 0.02)), 0.05, 0.03, "rubber", 6, face="+x")
	for y in (0.18, 0.5, 0.82):
		k.rbox((0, y, 0), (w, 0.025, d), 0.006, "steel", 1, False, grad=(0.5, 1.0))
		rim(k, 0.0, y + 0.025, 0.0, w, d, 0.012, 0.025, "steel")
	k.tube([(-w / 2 - 0.06, 0.9, -d / 2 + 0.04), (-w / 2 - 0.06, 0.9, d / 2 - 0.04)], 0.014, "steel", 5, grad=(0.5, 1.0))
	k.rbox((-0.18, 0.92, 0.0), (0.4, 0.14, 0.4), 0.02, "bin_grey", 1, True, grad=(0.2, 1.0))
	for i in range(4):
		k.lathe([(0.08, 0.0), (0.13, 0.012)], "enamel_white", 9, c=(-0.18, 0.96 + i * 0.012, 0.0), grad=(0.6, 1.0))
	for i in range(5):
		k.rbox((0.2, 0.855 + i * 0.016, 0.0), (0.34, 0.012, 0.44), 0.0, "enamel_red" if i % 2 else "crate_wood", grad=(0.4, 1.0))
	crate(k, (0.0, 0.6, 0.0), (0.5, 0.14, 0.4), "blue_plastic", slats=1)
	for i in range(6):
		tin(k, (-0.16 + (i % 3) * 0.16, 0.54, -0.09 + (i // 3) * 0.18), 0.04, 0.12, "glass_pale", 6)
	for i in range(3):
		pot(k, (-0.26 + i * 0.26, 0.205, 0.0), 0.1, 0.14 + (i % 2) * 0.04, "steel", lid=i != 1, sides=8)
	return p


def bin_yard_bags() -> Piece:
	"""Against the yard's wall (front +z): a heap of black bin bags tied at the neck, a bundle of flattened
	cardboard on end, a dented oil tin."""
	p = Piece("bin_yard_bags")
	k = p.paint
	for x, y, z, r, q in ((-0.36, 0.0, 0.0, 0.24, 0.8), (0.02, 0.0, 0.06, 0.26, 0.75), (-0.18, 0.26, -0.04, 0.21, 0.8), (0.34, 0.0, -0.06, 0.2, 0.85)):
		k.lathe([(r * 0.7, 0.0), (r, r * q * 0.5), (r * 0.92, r * q * 1.1), (r * 0.45, r * q * 1.6), (0.05, r * q * 1.75), (0.09, r * q * 2.0)], "rubber", 7, c=(x, y, z), grad=(0.1, 0.9), cap_top=False)
	for i in range(4):
		k.rbox((0.46 + i * 0.022, 0.36, 0.06), (0.018, 0.72, 0.46), 0.0, "cardboard", xf=rot("z", -6 - i), grad=(0.2, 1.0))
	k.tube([(0.44, 0.4, -0.18), (0.56, 0.4, -0.18), (0.56, 0.4, 0.3), (0.44, 0.4, 0.3)], 0.006, "sack", 3, grad=(0.6, 1.0))
	tin(k, (-0.5, 0.0, 0.2), 0.09, 0.24, "rust", 8)
	return p


def bin_yard_pallets() -> Piece:
	"""Two delivery pallets leaning on the wall behind them (front +z) and one flat on the ground with a keg on it."""
	p = Piece("bin_yard_pallets")
	k = p.paint

	# a pallet is 1.0 x 0.12 x 0.8: three bearers, five boards over them, three under
	def flat(cx: float, cy: float, cz: float) -> None:
		for sx in (-1, 0, 1):
			k.rbox((cx + sx * 0.44, cy + 0.06, cz), (0.09, 0.08, 0.8), 0.0, "crate_wood", grad=(0.2, 0.8))
		for i in range(5):
			k.rbox((cx, cy + 0.11, cz - 0.34 + i * 0.17), (1.0, 0.02, 0.11), 0.0, "crate_wood", grad=(0.5, 1.0))
		for i in range(3):
			k.rbox((cx, cy + 0.01, cz - 0.34 + i * 0.34), (1.0, 0.02, 0.1), 0.0, "crate_wood", grad=(0.2, 0.6))

	def leaning(cx: float, z0: float, lean: float, tilt: float) -> None:
		xf = rot("x", -lean) @ rot("z", tilt)
		h = 0.8
		cy = h / 2 * math.cos(math.radians(lean)) + 0.02
		cz = z0 + h / 2 * math.sin(math.radians(lean))
		for sx in (-1, 0, 1):
			k.rbox((cx + sx * 0.44, cy, cz), (0.09, h, 0.08), 0.0, "crate_wood", xf=xf, grad=(0.2, 0.9))
		for i in range(5):
			dy = -0.34 + i * 0.17
			k.rbox((cx, cy + dy * math.cos(math.radians(lean)), cz + dy * math.sin(math.radians(lean)) + 0.05), (1.0, 0.11, 0.02), 0.0, "crate_wood", xf=xf, grad=(0.4, 1.0))

	leaning(-0.4, -0.3, -12.0, 0.0)
	leaning(-0.3, -0.18, -16.0, 3.0)
	flat(0.75, 0.0, 0.05)
	k.lathe([(0.17, 0.0), (0.19, 0.03), (0.2, 0.2), (0.19, 0.37), (0.17, 0.4), (0.0, 0.4)], "steel", 10, c=(0.68, 0.12, 0.02), grad=(0.2, 1.0))
	for y in (0.15, 0.36):
		k.lathe([(0.205, y), (0.205, y + 0.02)], "steel_dark", 10, c=(0.68, 0.12, 0.02), grad=(0.4, 0.8), cap_bottom=False, cap_top=False)
	return p


def bin_yard_stack() -> Piece:
	"""By the yard's fence (front +z): milk crates stacked four high, a broken café chair on its side, a bucket."""
	p = Piece("bin_yard_stack")
	k = p.paint
	for i in range(4):
		crate(k, (-0.3, 0.15 + i * 0.3, 0.0), (0.36, 0.3, 0.36), "enamel_red" if i % 2 else "blue_plastic", turn=4.0 * (i % 3) - 4, slats=2)
	crate(k, (0.12, 0.15, 0.04), (0.36, 0.3, 0.36), "blue_plastic", turn=8)
	k.rbox((0.55, 0.22, 0.0), (0.4, 0.04, 0.4), 0.01, "enamel_red", 1, False, xf=rot("x", 80), grad=(0.3, 1.0))
	for sx in (-1, 1):
		k.tube([(0.55 + sx * 0.17, 0.4, 0.02), (0.55 + sx * 0.17, 0.36, 0.42)], 0.014, "crate_wood", 5, grad=(0.3, 1.0))
	k.tube([(0.38, 0.05, 0.02), (0.38, 0.04, 0.4)], 0.014, "crate_wood", 5, grad=(0.3, 1.0))
	k.rbox((0.55, 0.42, -0.2), (0.4, 0.34, 0.03), 0.008, "crate_wood", 1, False, xf=rot("x", -10), grad=(0.3, 1.0))
	k.lathe([(0.11, 0.0), (0.14, 0.26), (0.15, 0.27)], "steel_dark", 9, c=(0.1, 0.0, 0.34), grad=(0.2, 1.0), cap_top=False)
	return p


def bin_yard_drain() -> Piece:
	"""The yard's gully: a cast-iron grate in a concrete surround."""
	p = Piece("bin_yard_drain")
	k = p.paint
	rim(k, 0.0, 0.012, 0.0, 0.48, 0.48, 0.08, 0.012, "concrete", grad=(0.4, 0.9))
	facing(k, [(-0.24, 0.004, -0.24), (0.24, 0.004, -0.24), (0.24, 0.004, 0.24), (-0.24, 0.004, 0.24)], (0, 1, 0), "rubber", (0.2, 0.4))
	rim(k, 0.0, 0.016, 0.0, 0.4, 0.4, 0.04, 0.012, "iron", grad=(0.5, 0.95))
	for i in range(5):
		k.rbox((-0.16 + i * 0.08, 0.012, 0.0), (0.036, 0.008, 0.4), 0.0, "iron", grad=(0.6, 1.0))
	return p


PANEL_T = 0.095
PANEL_H = 3.5

# kind -> (builder, yaw): the turn that stands the piece as the plan has it.
KINDS = {
	"kitchen_range": (kitchen_range, 90.0),
	"kitchen_fryer": (kitchen_fryer, 90.0),
	"kitchen_line_counter": (kitchen_line_counter, 90.0),
	"extractor_hood": (extractor_hood, 90.0),
	"prep_island": (prep_island, 0.0),
	"pans_rack": (pans_rack, 0.0),
	"sink_run": (sink_run, -90.0),
	"kitchen_wall_shelf": (kitchen_wall_shelf, -90.0),
	"kitchen_fridge": (kitchen_fridge, -90.0),
	"serving_pass": (serving_pass, 180.0),
	"kitchen_swing_door": (kitchen_swing_door, 180.0),
	"dry_store_shelving": (dry_store_shelving, 90.0),
	"empty_crates": (empty_crates, 0.0),
	"kitchen_back_door": (kitchen_back_door, 180.0),
	"kitchen_wall_board": (kitchen_wall_board, 90.0),
	"kitchen_wall_clock": (kitchen_wall_clock, -90.0),
	"kitchen_aprons": (kitchen_aprons, 180.0),
	"kitchen_sacks": (kitchen_sacks, -90.0),
	"kitchen_mop_corner": (kitchen_mop_corner, 90.0),
	"kitchen_trolley": (kitchen_trolley, -90.0),
	"bin_yard_bags": (bin_yard_bags, -90.0),
	"bin_yard_pallets": (bin_yard_pallets, 180.0),
	"bin_yard_stack": (bin_yard_stack, 90.0),
	"freezer_door": (freezer_door, 90.0),
	"freezer_strip_curtain": (freezer_strip_curtain, 0.0),
	"freezer_shelving_east": (lambda: freezer_shelving("freezer_shelving_east", 1.5, 31), -90.0),
	"freezer_shelving_west": (lambda: freezer_shelving("freezer_shelving_west", 1.2, 37), 90.0),
	"freezer_frost_north": (freezer_frost_north, 0.0),
	"freezer_frost_floor": (freezer_frost_floor, 0.0),
	"freezer_lamp": (freezer_lamp, 0.0),
	"freezer_hatch": (freezer_hatch, 0.0),
	"freezer_hatch_rim": (freezer_hatch_rim, 0.0),
	"freezer_box": (freezer_box, 0.0),
	"freezer_panel": (freezer_panel, 0.0),
	"wheelie_bin": (lambda: wheelie_bin("wheelie_bin", "bin_green", "shut"), -90.0),
	"wheelie_bin_full": (lambda: wheelie_bin("wheelie_bin_full", "bin_green", "ajar"), -90.0),
	"wheelie_bin_grey": (lambda: wheelie_bin("wheelie_bin_grey", "bin_grey", "open"), -90.0),
	"grease_drum": (grease_drum, 0.0),
	"bin_yard_crates": (bin_yard_crates, 0.0),
	"bin_yard_drain": (bin_yard_drain, 0.0),
}
# A solid kind's footprint as it stands (x, z m): HSCafeBack's box, the collider.
FOOT = {
	"kitchen_range": (0.8, 1.2), "kitchen_fryer": (0.8, 0.6), "kitchen_line_counter": (0.8, 1.3), "prep_island": (2.0, 1.0), "sink_run": (0.7, 2.4),
	"kitchen_fridge": (0.8, 0.9), "serving_pass": (1.6, 0.6), "dry_store_shelving": (0.5, 1.6), "empty_crates": (0.6, 0.5), "freezer_door": (0.14, 1.6),
	"freezer_shelving_east": (0.45, 1.5), "freezer_shelving_west": (0.45, 1.2), "freezer_box": (0.6, 0.5), "wheelie_bin": (0.7, 0.75),
	"wheelie_bin_full": (0.7, 0.75), "wheelie_bin_grey": (0.7, 0.75), "grease_drum": (0.6, 0.6), "bin_yard_crates": (0.8, 0.8),
}


# --- Build -------------------------------------------------------------------------------------------

def image_material(name: str, image) -> bpy.types.Material:
	mat = bpy.data.materials.new(name)
	mat.use_nodes = True
	bsdf = next(n for n in mat.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
	bsdf.inputs["Roughness"].default_value = 0.55
	tex = mat.node_tree.nodes.new("ShaderNodeTexImage")
	tex.image = image
	mat.node_tree.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
	return mat


def check_fits(p: Piece, kind: str) -> bool:
	lo, hi = p.bounds()
	line = "[hs-cafe-back] %-22s x %.3f..%.3f  y %.3f..%.3f  z %.3f..%.3f" % (kind, lo[0], hi[0], lo[1], hi[1], lo[2], hi[2])
	if kind not in FOOT:
		print(line)
		return True
	fx, fz = FOOT[kind]
	tol = 0.003
	inside = lo[0] >= -fx / 2 - tol and hi[0] <= fx / 2 + tol and lo[2] >= -fz / 2 - tol and hi[2] <= fz / 2 + tol and lo[1] >= -tol
	print(line + ("  fits" if inside else "  OUTSIDE its %s x %s footprint" % (fx, fz)))
	return inside


def main() -> None:
	argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
	preview = next((a.split("=", 1)[1] for a in argv if a.startswith("--preview=")), "")
	only = next((a.split("=", 1)[1].split(",") for a in argv if a.startswith("--only=")), [])
	scene = bpy.context.scene
	for obj in list(scene.objects):
		bpy.data.objects.remove(obj, do_unlink=True)
	TEX_DIR.mkdir(parents=True, exist_ok=True)
	sheet, orm = ck.paint_sheet()
	image = hs_paint.save_png(bpy, ck.SHEET, sheet.to_bytes(), str(TEX_DIR / (ck.SHEET + ".png")))
	small = orm[::4, ::4]
	orm_rgba = np.ones((small.shape[0], small.shape[1], 4), np.float32)
	orm_rgba[..., :3] = small
	hs_paint.save_png(bpy, ck.SHEET + "_orm", orm_rgba, str(TEX_DIR / (ck.SHEET + "_orm.png")))
	material = image_material(ck.SHEET, image)

	objects = {}
	fronts = {}
	tris = {}
	outside = []
	for kind, (builder, yaw) in KINDS.items():
		p = builder()
		p.spin(yaw)
		if not check_fits(p, kind):
			outside.append(kind)
		tris[kind] = 0
		objects[kind] = []
		fronts[kind] = yaw
		for key, k in p.kits().items():
			name = "kit__%s__%s" % (kind, key)
			mesh = k.to_mesh(bpy, name, material)
			obj = bpy.data.objects.new(name, mesh)
			scene.collection.objects.link(obj)
			objects[kind].append(obj)
			tris[kind] += len(mesh.polygons)
		print("[hs-cafe-back] %-22s %5d triangles" % (kind, tris[kind]))
	if outside:
		raise SystemExit("outside their footprints: %s" % ", ".join(outside))

	GLB.parent.mkdir(parents=True, exist_ok=True)
	BLEND.parent.mkdir(parents=True, exist_ok=True)
	bpy.ops.export_scene.gltf(filepath=str(GLB), export_format="GLB", use_selection=False, export_apply=True, export_yup=True,
		export_materials="EXPORT", export_image_format="NONE", export_normals=True, export_texcoords=True)
	for img in bpy.data.images:
		if img.filepath_raw:
			img.filepath = bpy.path.relpath(img.filepath_raw, start=str(BLEND.parent))
	bpy.ops.wm.save_as_mainfile(filepath=str(BLEND), relative_remap=False)
	if os.path.exists(str(BLEND) + "1"):
		os.remove(str(BLEND) + "1")  # Blender's backup of the last save: not a source
	print("[hs-cafe-back] %d kinds, %d triangles -> %s" % (len(KINDS), sum(tris.values()), GLB))
	if preview:
		render_previews(scene, objects, fronts, preview, only)


def render_previews(scene, objects: dict, fronts: dict, folder: str, only: list) -> None:
	"""Workbench stills (textured, studio light): each kind alone on a floor, seen from its front quarter."""
	x = 0.0
	spots = {}
	for kind, objs in objects.items():
		lo = Vector((min(o.bound_box[i][j] for o in objs for i in range(8)) for j in range(3)))
		hi = Vector((max(o.bound_box[i][j] for o in objs for i in range(8)) for j in range(3)))
		x += -lo.x + 3.0
		for o in objs:
			o.location = Vector((x, 0.0, 0.0))
		size = hi - lo
		spots[kind] = ((lo + hi) / 2 + Vector((x, 0.0, 0.0)), max(size.x, size.y, size.z, 0.5), lo.z)
		x += hi.x + 3.0
	floor_mesh = bpy.data.meshes.new("PreviewFloor")
	floor_mesh.from_pydata([(-6, 30, 0), (x + 6, 30, 0), (x + 6, -30, 0), (-6, -30, 0)], [], [(0, 3, 2, 1)])
	floor_mat = bpy.data.materials.new("PreviewFloor")
	floor_mat.diffuse_color = (0.42, 0.44, 0.5, 1.0)
	floor_mesh.materials.append(floor_mat)
	floor = bpy.data.objects.new("PreviewFloor", floor_mesh)
	scene.collection.objects.link(floor)
	cam = bpy.data.cameras.new("PreviewCam")
	cam_obj = bpy.data.objects.new("PreviewCam", cam)
	scene.collection.objects.link(cam_obj)
	scene.camera = cam_obj
	scene.render.engine = "BLENDER_WORKBENCH"
	shading = scene.display.shading
	shading.light = "STUDIO"
	shading.color_type = "TEXTURE"
	shading.show_shadows = True
	shading.show_cavity = True
	scene.render.film_transparent = False
	cam.lens = 50
	scene.render.resolution_x, scene.render.resolution_y = (900, 800)
	for kind, (target, reach, low) in spots.items():
		if only and kind not in only:
			continue
		for other, objs in objects.items():
			for o in objs:
				o.hide_render = other != kind
		floor.location = Vector((0.0, 0.0, min(0.0, low) if low < 1.0 else low - 0.4))
		yaw = math.radians(fronts[kind] + (34.0 if kind not in ("freezer_hatch", "freezer_hatch_rim", "bin_yard_drain", "freezer_frost_floor") else 20.0))
		pitch = math.radians(16.0 if reach > 0.5 and kind not in ("freezer_hatch", "freezer_hatch_rim", "bin_yard_drain", "freezer_frost_floor") else 42.0)
		away = Vector((math.sin(yaw) * math.cos(pitch), -math.cos(yaw) * math.cos(pitch), math.sin(pitch)))
		cam_obj.location = target + away * (reach * 1.75 + 0.45)
		cam_obj.rotation_euler = (target - cam_obj.location).normalized().to_track_quat("-Z", "Y").to_euler()
		scene.render.filepath = os.path.join(folder, "r7_prop_%s.png" % kind)
		bpy.ops.render.render(write_still=True)


main()
