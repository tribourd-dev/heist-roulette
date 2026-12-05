"""Builds the High Street Branch's hall landmarks (#618) in Blender 5.x (bpy).

Run headless (your own preferences; never --factory-startup):
    blender -b --python tools/blender/build_high_street_hall.py -- [--preview=PNG]

Repeatable and non-destructive: it works in a scene of its own ("HS_Hall"),
rebuilds every object from nothing each run, saves a copy of the file to
art/high_street/hs_hall.blend and exports one GLB per asset to
assets/models/high_street/. The current file is never saved over.

Coordinates are written in the GAME's space (Godot: +Y up, -Z forward) and
converted at the Blender boundary by G(). The palette is the Branch Office's
green marble and brass (spec section 5). Every glass pane is its own object
named "Glass..." so the game can keep it out of the shadow pass.

| Asset | What | Origin |
|---|---|---|
| hs_atrium_lantern | the glass lantern over the atrium (22 x 10 m hole) | the hole's centre, roof level |
| hs_grand_stair | marble treads, runner, stringers, balustrades, newel lamps (11 m run, 3.7 m rise, 3 m wide) | the low end's centre, on the floor; runs along -Z |
| hs_tellers_counter | one 2 m teller window: marble counter, brass panels, glass screen, grille | its back on the wall, on the floor; the hall at +Z |
| hs_tellers_pier | a 1 m marble pier (scaled in x to fill a run's ends and flank the gate) | as the counter |
| hs_glass_door | the antechamber's glass door, two leaves in brass (2 x 2.4 x 0.15 m) | its box's centre |
| hs_glass_door_surround | jambs, the transom fanlight and the head round the 2 m gap in a 0.3 m wall, 3.5 m high | the gap's centre, on the floor |
"""
import bpy
import bmesh
import math
import os
import sys
from mathutils import Vector, Matrix

try:
	REPO  # noqa: F821 (given by the exec() caller)
except NameError:
	REPO = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
OUT_GLB = os.path.join(REPO, "assets", "models", "high_street")
OUT_BLEND = os.path.join(REPO, "art", "high_street", "hs_hall.blend")

# --- Palette: name -> (base colour, metallic, roughness, alpha, emission) -----------------
## Colours in sRGB (as picked); material() converts them to linear for glTF.
PALETTE = {
	"marble_green": ((0.20, 0.40, 0.32), 0.0, 0.25, 1.0, 0.0),
	"marble_dark": ((0.09, 0.18, 0.15), 0.0, 0.3, 1.0, 0.0),
	"marble_cream": ((0.90, 0.87, 0.78), 0.0, 0.3, 1.0, 0.0),
	"plaster": ((0.86, 0.84, 0.77), 0.0, 0.8, 1.0, 0.0),
	"brass": ((0.86, 0.67, 0.33), 1.0, 0.32, 1.0, 0.0),
	"iron": ((0.13, 0.21, 0.19), 0.6, 0.45, 1.0, 0.0),
	"mahogany": ((0.42, 0.20, 0.12), 0.0, 0.45, 1.0, 0.0),
	"carpet": ((0.11, 0.37, 0.25), 0.0, 0.95, 1.0, 0.0),
	"booth": ((0.07, 0.09, 0.08), 0.0, 0.6, 1.0, 0.0),
	"glow": ((1.0, 0.90, 0.70), 0.0, 0.5, 1.0, 3.0),
	"glass": ((0.80, 0.90, 0.92), 0.0, 0.05, 0.22, 0.0),
}


def G(x, y, z):
	"""Game space (Godot, +Y up) to Blender (+Z up)."""
	return Vector((x, -z, y))


def _linear(c):
	return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4


def material(name):
	key = "HS_" + name
	m = bpy.data.materials.get(key) or bpy.data.materials.new(key)
	col, metal, rough, alpha, emit = PALETTE[name]
	col = tuple(_linear(c) for c in col)  # the palette is written in sRGB, as picked; glTF wants linear
	m.use_nodes = True
	p = next(n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
	p.inputs["Base Color"].default_value = (col[0], col[1], col[2], 1.0)
	p.inputs["Metallic"].default_value = metal
	p.inputs["Roughness"].default_value = rough
	p.inputs["Alpha"].default_value = alpha
	if emit > 0.0:
		p.inputs["Emission Color"].default_value = (col[0], col[1], col[2], 1.0)
		p.inputs["Emission Strength"].default_value = emit
	else:
		p.inputs["Emission Strength"].default_value = 0.0
	# glTF: doubleSided = not backface culling. Only the glass is seen from both sides.
	m.use_backface_culling = alpha >= 1.0
	if alpha < 1.0:
		try:
			m.surface_render_method = "BLENDED"
		except (AttributeError, TypeError):
			pass
	m.diffuse_color = (col[0], col[1], col[2], alpha)
	return m


class Part:
	"""One mesh object being built: boxes, cylinders and polygons, a material per face."""

	def __init__(self):
		self.bm = bmesh.new()
		self.mats = []

	def _mi(self, name):
		if name not in self.mats:
			self.mats.append(name)
		return self.mats.index(name)

	def box(self, c, size, mat, rot=None):
		"""A box at game point c, game size (x, y, z), turned by rot (a game-space Matrix3)."""
		res = bmesh.ops.create_cube(self.bm, size=1.0)
		vs = res["verts"]
		mi = self._mi(mat)
		r = rot if rot is not None else Matrix.Identity(3)
		for v in vs:
			g = Vector((v.co.x * size[0], v.co.y * size[1], v.co.z * size[2]))
			g = r @ g
			v.co = G(c[0] + g.x, c[1] + g.y, c[2] + g.z)
		for f in {f for v in vs for f in v.link_faces}:
			f.material_index = mi

	def cyl(self, base, r0, r1, h, sides, mat, axis=None):
		"""A (tapered) cylinder from game point base along `axis` (default up), h long."""
		a = (axis or Vector((0, 1, 0))).normalized()
		u = a.cross(Vector((0, 0, 1)) if abs(a.z) < 0.9 else Vector((1, 0, 0))).normalized()
		w = a.cross(u).normalized()
		mi = self._mi(mat)
		b = Vector(base)
		ring0, ring1 = [], []
		for i in range(sides):
			t = 2 * math.pi * i / sides
			d = u * math.cos(t) + w * math.sin(t)
			p0 = b + d * r0
			p1 = b + a * h + d * r1
			ring0.append(self.bm.verts.new(G(p0.x, p0.y, p0.z)))
			ring1.append(self.bm.verts.new(G(p1.x, p1.y, p1.z)))
		for i in range(sides):
			j = (i + 1) % sides
			f = self.bm.faces.new((ring0[i], ring0[j], ring1[j], ring1[i]))
			f.material_index = mi
		if r1 > 0.001:
			f = self.bm.faces.new(ring1)
			f.material_index = mi
		if r0 > 0.001:
			f = self.bm.faces.new(list(reversed(ring0)))
			f.material_index = mi

	def poly(self, pts, mat):
		"""A flat face through game points `pts`."""
		vs = [self.bm.verts.new(G(*p)) for p in pts]
		f = self.bm.faces.new(vs)
		f.material_index = self._mi(mat)

	def finish(self, name, coll, parent=None):
		bmesh.ops.recalc_face_normals(self.bm, faces=self.bm.faces)
		me = bpy.data.meshes.new(name)
		self.bm.to_mesh(me)
		self.bm.free()
		for m in self.mats:
			me.materials.append(material(m))
		ob = bpy.data.objects.new(name, me)
		coll.objects.link(ob)
		if parent is not None:
			ob.parent = parent
		return ob


def slope_rot(angle):
	"""Game-space rotation about +X by `angle`."""
	return Matrix.Rotation(angle, 3, "X")


# --- The assets -------------------------------------------------------------------------

def atrium_lantern(coll):
	hx, hz = 11.0, 5.0  # half the hole
	curb_h, rise = 0.55, 3.0
	p = Part()
	g = Part()
	# The curb round the hole: dark marble with a brass cap.
	for (cx, cz, sx, sz) in [(0, -hz - 0.2, 2 * hx + 0.8, 0.4), (0, hz + 0.2, 2 * hx + 0.8, 0.4),
			(-hx - 0.2, 0, 0.4, 2 * hz), (hx + 0.2, 0, 0.4, 2 * hz)]:
		p.box((cx, curb_h / 2, cz), (sx, curb_h, sz), "marble_dark")
		p.box((cx, curb_h + 0.02, cz), (sx + 0.04, 0.04, sz + 0.04), "brass")
	y0 = curb_h + 0.04
	top = y0 + rise
	# The glazing: two long slopes and the gable ends.
	for s in (-1, 1):
		g.poly([(-hx, y0, s * hz), (hx, y0, s * hz), (hx, top, 0), (-hx, top, 0)], "glass")
		g.poly([(s * hx, y0, -hz), (s * hx, y0, hz), (s * hx, top, 0)], "glass")
	ang = math.atan2(rise, hz)
	length = math.hypot(rise, hz)
	# Rafters over each slope, purlins across them, the ridge with its cresting.
	bays = 20
	for i in range(bays + 1):
		x = -hx + 2 * hx * i / bays
		for s in (-1, 1):
			rot = slope_rot(s * ang)
			p.box((x, (y0 + top) / 2 + 0.05, s * hz / 2), (0.08, 0.1, length), "iron", rot)
	for s in (-1, 1):
		rot = slope_rot(s * ang)
		for f in (1 / 3, 2 / 3):
			p.box((0, y0 + rise * f + 0.07, s * hz * (1 - f)), (2 * hx, 0.07, 0.07), "iron", rot)
		p.box((0, y0 + 0.04, s * hz), (2 * hx + 0.3, 0.12, 0.16), "iron")  # the gutter
		for zf in (-0.5, 0.0, 0.5):  # the gable ends' mullions
			z = zf * hz
			hgt = rise * (1 - abs(z) / hz)
			p.box((s * hx, y0 + hgt / 2, z), (0.08, hgt, 0.08), "iron")
	p.box((0, top + 0.05, 0), (2 * hx + 0.3, 0.14, 0.2), "iron")
	for i in range(11):
		x = -hx + 2 * hx * (i + 0.5) / 11
		p.cyl((x, top + 0.1, 0), 0.03, 0.0, 0.28, 6, "brass")
	for s in (-1, 1):  # the finials at the ends
		p.cyl((s * (hx + 0.1), top + 0.1, 0), 0.08, 0.05, 0.3, 8, "brass")
		p.cyl((s * (hx + 0.1), top + 0.4, 0), 0.12, 0.0, 0.35, 8, "brass")
	root = p.finish("hs_atrium_lantern", coll)
	g.finish("GlassLantern", coll, root)
	return root


def grand_stair(coll):
	run, rise, w, n = 11.0, 3.7, 3.0, 22
	t = run / n
	r = rise / n
	ang = math.atan2(rise, run)
	length = math.hypot(run, rise)
	p = Part()
	for i in range(n):
		top = (i + 0.5) * r if i < n - 1 else rise
		z0 = -i * t
		p.box((0, top - 0.03, z0 - t / 2 + 0.02), (w, 0.06, t + 0.04), "marble_cream")  # the tread, nosing proud
		lo = max(0.0, (i - 0.5) * r)
		p.box((0, (lo + top - 0.06) / 2, z0 - 0.015), (w - 0.04, max(0.02, top - 0.06 - lo), 0.03), "plaster")
		p.box((0, top + 0.006, z0 - t / 2 + 0.03), (1.9, 0.012, t - 0.02), "carpet")  # the runner
		p.box((0, (lo + top) / 2, z0 + 0.012), (1.9, max(0.02, top - lo), 0.012), "carpet")
		p.cyl((-1.0, top + 0.016, z0 - t + 0.03), 0.014, 0.014, 2.0, 6, "brass", Vector((1, 0, 0)))  # a stair rod
	# Along the slope: a box's long (z) axis turned about +X by ang runs toward -Z rising.
	rot = slope_rot(ang)
	mid = Vector((0, rise / 2, -run / 2))
	off = Vector((0, math.cos(ang), math.sin(ang)))  # the slope's upward normal (game space)
	axis = Vector((0, rise, -run)).normalized()
	for s in (-1, 1):
		x = s * (w / 2 + 0.11)
		# The stringer: a marble beam along the slope, its top 0.15 m over the treads' line.
		c = mid + off * (0.15 - 0.22)
		p.box((x, c.y, c.z), (0.22, 0.44, length + 0.6), "marble_green", rot)
		cb = mid + off * 0.155
		p.box((x, cb.y, cb.z), (0.26, 0.03, length + 0.6), "brass", rot)
		# Balusters (cast iron) and the brass handrail.
		nb = 34
		for k in range(nb):
			d = run * (k + 0.5) / nb
			base = Vector((x, rise * d / run + 0.15 / math.cos(ang), -d))
			p.cyl(base, 0.03, 0.05, 0.4, 6, "iron")
			p.cyl(base + Vector((0, 0.4, 0)), 0.05, 0.025, 0.5, 6, "iron")
		hr = Vector((x, 0.15 / math.cos(ang) + 0.92, 0.0))
		p.cyl(hr, 0.045, 0.045, length, 8, "brass", axis)
	# The soffit under the treads.
	c = mid + off * -0.34
	p.box((0, c.y, c.z), (w, 0.04, length + 0.6), "plaster", rot)
	# Newel posts: lamps at the foot, plain caps at the head.
	for s in (-1, 1):
		x = s * (w / 2 + 0.11)
		p.box((x, 0.6, 0.35), (0.36, 1.2, 0.36), "marble_green")
		p.box((x, 0.06, 0.35), (0.44, 0.12, 0.44), "marble_dark")
		p.box((x, 1.22, 0.35), (0.42, 0.06, 0.42), "brass")
		p.cyl((x, 1.25, 0.35), 0.03, 0.03, 0.55, 6, "brass")
		p.cyl((x, 1.72, 0.35), 0.13, 0.16, 0.14, 10, "glow")
		p.cyl((x, 1.86, 0.35), 0.16, 0.0, 0.16, 10, "glow")
		p.box((x, rise + 0.5, -run - 0.1), (0.32, 1.0, 0.32), "marble_green")
		p.box((x, rise + 1.02, -run - 0.1), (0.38, 0.05, 0.38), "brass")
	return p.finish("hs_grand_stair", coll)


def tellers_counter(coll):
	p = Part()
	g = Part()
	p.box((0, 0.06, 0.29), (2.0, 0.12, 0.58), "marble_dark")  # the plinth
	p.box((0, 0.56, 0.27), (2.0, 0.88, 0.54), "marble_green")
	p.box((0, 0.55, 0.545), (1.62, 0.62, 0.015), "brass")  # the raised panel
	p.box((0, 0.55, 0.553), (1.46, 0.5, 0.015), "marble_green")
	p.box((0, 1.03, 0.32), (2.02, 0.06, 0.66), "mahogany")  # the top
	p.box((0, 1.03, 0.655), (2.02, 0.05, 0.02), "brass")
	p.box((0, 1.7, 0.01), (2.0, 1.4, 0.02), "booth")  # the booth's dark back
	for x in (-0.97, 0.97):  # the screen's posts
		p.box((x, 1.7, 0.18), (0.06, 1.3, 0.06), "brass")
		p.box((x, 1.7, 0.09), (0.06, 1.3, 0.12), "marble_green")
	p.box((0, 1.12, 0.3), (0.5, 0.06, 0.28), "brass")  # the deal tray
	g.poly([(-0.94, 1.2, 0.18), (0.94, 1.2, 0.18), (0.94, 2.15, 0.18), (-0.94, 2.15, 0.18)], "glass")
	p.cyl((0, 1.6, 0.17), 0.08, 0.08, 0.02, 10, "brass", Vector((0, 0, 1)))  # the speaking grille
	p.box((0, 2.17, 0.18), (2.0, 0.04, 0.05), "brass")  # the grille band
	p.box((0, 2.31, 0.18), (2.0, 0.04, 0.05), "brass")
	for k in range(19):
		p.box((-0.9 + 0.1 * k, 2.24, 0.18), (0.015, 0.12, 0.015), "brass")
	p.box((0, 2.24, 0.2), (0.22, 0.1, 0.02), "brass")  # the window's number plate
	p.box((0, 2.37, 0.12), (2.04, 0.08, 0.26), "marble_green")  # the cornice
	p.box((0, 2.415, 0.12), (2.06, 0.02, 0.28), "brass")
	root = p.finish("hs_tellers_counter", coll)
	g.finish("GlassScreen", coll, root)
	return root


def tellers_pier(coll):
	p = Part()
	p.box((0, 0.06, 0.29), (1.0, 0.12, 0.58), "marble_dark")
	p.box((0, 1.2, 0.26), (1.0, 2.16, 0.52), "marble_green")
	p.box((0, 1.03, 0.53), (1.0, 0.05, 0.02), "brass")
	p.box((0, 2.37, 0.27), (1.04, 0.08, 0.56), "marble_green")
	p.box((0, 2.415, 0.27), (1.06, 0.02, 0.58), "brass")
	return p.finish("hs_tellers_pier", coll)


def glass_door(coll):
	p = Part()
	g = Part()
	h, d = 2.4, 0.15
	for cx in (-0.5, 0.5):  # two leaves
		for sx in (-0.465, 0.465):
			p.box((cx + sx, 0, 0), (0.07, h, d), "brass")
		p.box((cx, h / 2 - 0.05, 0), (1.0, 0.1, d), "brass")
		p.box((cx, -h / 2 + 0.14, 0), (1.0, 0.28, d), "brass")  # the kick plate
		g.poly([(cx - 0.43, -h / 2 + 0.28, 0), (cx + 0.43, -h / 2 + 0.28, 0), (cx + 0.43, h / 2 - 0.1, 0),
			(cx - 0.43, h / 2 - 0.1, 0)], "glass")
		for s in (-1, 1):  # push bars both sides
			p.cyl((cx - 0.35, -0.15, s * 0.1), 0.02, 0.02, 0.7, 6, "brass", Vector((1, 0, 0)))
	root = p.finish("hs_glass_door", coll)
	g.finish("GlassLeaves", coll, root)
	return root


def glass_door_surround(coll):
	p = Part()
	g = Part()
	gap, wall_h, half_t = 1.0, 3.5, 0.15
	for s in (-1, 1):
		x = s * (gap + 0.15)
		for f in (-1, 1):  # pilasters on both faces
			p.box((x, 1.55, f * (half_t + 0.03)), (0.3, 3.1, 0.06), "marble_green")
			p.box((x, 0.08, f * (half_t + 0.04)), (0.36, 0.16, 0.08), "marble_dark")
			p.box((x, 3.12, f * (half_t + 0.045)), (0.36, 0.06, 0.09), "brass")
		p.box((s * (gap - 0.02), wall_h / 2, 0), (0.04, wall_h, 2 * half_t), "brass")  # the jamb's lining
	p.box((0, 2.45, 0), (2 * gap, 0.1, 2 * half_t), "brass")  # the transom bar
	g.poly([(-gap, 2.5, 0), (gap, 2.5, 0), (gap, wall_h, 0), (-gap, wall_h, 0)], "glass")
	for k in range(5):  # the fanlight's sunburst
		a = math.pi * (k + 1) / 6
		axis = Vector((math.cos(a), math.sin(a), 0))
		p.cyl((0, 2.5, 0), 0.012, 0.012, 0.95, 4, "brass", axis)
	for f in (-1, 1):  # the head on both faces
		p.box((0, 3.3, f * (half_t + 0.04)), (2 * gap + 0.9, 0.36, 0.08), "marble_green")
		p.box((0, 3.1, f * (half_t + 0.05)), (2 * gap + 0.9, 0.04, 0.1), "brass")
		p.box((0, 3.48, f * (half_t + 0.06)), (2 * gap + 1.0, 0.04, 0.12), "brass")
	root = p.finish("hs_glass_door_surround", coll)
	g.finish("GlassFanlight", coll, root)
	return root


ASSETS = [atrium_lantern, grand_stair, tellers_counter, tellers_pier, glass_door, glass_door_surround]


def preview(scn, path, width):
	"""A Workbench still of every asset, laid out along x, from the front and above."""
	cam_data = bpy.data.cameras.get("HS_PreviewCam") or bpy.data.cameras.new("HS_PreviewCam")
	cam = bpy.data.objects.get("HS_PreviewCam") or bpy.data.objects.new("HS_PreviewCam", cam_data)
	if cam.name not in scn.collection.objects:
		scn.collection.objects.link(cam)
	cx = width / 2.0
	cam.location = Vector((cx, -width * 0.55, width * 0.32))
	cam.rotation_euler = (Vector((cx, 0, 1.5)) - cam.location).to_track_quat("-Z", "Y").to_euler()
	cam_data.lens = 35
	scn.camera = cam
	try:
		scn.render.engine = "BLENDER_WORKBENCH"
	except TypeError:
		pass
	scn.display.shading.light = "STUDIO"
	scn.display.shading.color_type = "MATERIAL"
	scn.render.resolution_x = 1600
	scn.render.resolution_y = 700
	scn.render.filepath = path
	bpy.ops.render.render(write_still=True, scene=scn.name)
	return "preview " + path


def main():
	"""Builds through bpy.data only: no selection, no mode or window-scene
	switching (a select_all from the MCP thread once crashed a live Blender).
	Each asset is a collection in a scene of its own ("HS_Hall", made with
	bpy.data), and the glTF exporter takes it by name, so nothing else in the
	file (a startup file's default cube) is ever exported. `--preview=PNG`
	(after `--`) renders the lot with Workbench for a look without a GUI."""
	scn = bpy.data.scenes.get("HS_Hall") or bpy.data.scenes.new("HS_Hall")
	for ob in list(scn.collection.all_objects):
		bpy.data.objects.remove(ob, do_unlink=True)
	for c in list(scn.collection.children):
		bpy.data.collections.remove(c)
	os.makedirs(OUT_GLB, exist_ok=True)
	os.makedirs(os.path.dirname(OUT_BLEND), exist_ok=True)
	report = []
	x = 0.0
	for build in ASSETS:
		coll = bpy.data.collections.new(build.__name__)
		scn.collection.children.link(coll)
		root = build(coll)
		tris = sum(len(p.vertices) - 2 for o in coll.objects for p in o.data.polygons)
		path = os.path.join(OUT_GLB, root.name + ".glb")
		with bpy.context.temp_override(scene=scn, view_layer=scn.view_layers[0]):
			bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", collection=coll.name, use_selection=False,
				export_apply=True, export_yup=True, export_cameras=False, export_lights=False, export_extras=False)
		# Spread them out in the .blend for review (after the export: the GLBs keep their origins).
		root.location.x = x
		x += max(root.dimensions.x, 3.0) + 2.0
		report.append("%s: %d tris -> %s" % (root.name, tris, path))
	bpy.ops.wm.save_as_mainfile(filepath=OUT_BLEND, copy=True)
	report.append("saved " + OUT_BLEND)
	args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
	for a in args:
		if a.startswith("--preview="):
			report.append(preview(scn, a.split("=", 1)[1], x))
	print("\n".join(report))
	return report


main()
