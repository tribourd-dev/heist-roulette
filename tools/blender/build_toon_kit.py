"""Builds the Heist Roulette toon character kit from nothing (Blender 5.x, bpy).

    blender -b --factory-startup --python tools/blender/build_toon_kit.py -- [flags]

Repeatable and non-destructive: every run starts from an empty file and rebuilds
the rig, every option mesh, the control actions, the baked clips, the GLBs, the
generated Godot spec, the checks and the renders. Nothing is edited in place.

Flags (after --):
    --no-render     skip the lineup and motion renders
    --no-motion     render the lineups but not the motion frames
    --out=DIR       where the .blend, renders and check report go (default art/toon_kit)

Coordinates: everything in this file is written in the GAME's space (Godot:
+Y up, -Z forward, the character's right hand at +X, feet at the origin) and
converted at the Blender boundary by B(). Every bone's rest axes equal the
game's axes, so pose numbers here are the numbers Godot drives.

Naming rule the game relies on:
    *_id, socket_*   identity bones: set once from the saved appearance, never keyed
    teeth            derived: its Y scale follows the mouth (a rule, not a clip track)
    everything else  performance bones: only these (and the mouth_* / mitt_* shape
                     keys) appear in clips, as offsets from the character's own rest
"""
import bpy
import bmesh
import json
import math
import os
import struct
import sys
from math import sin, cos, asin, atan, atan2, sqrt, pi, radians, degrees
from mathutils import Vector, Quaternion, Matrix

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.dirname(os.path.dirname(HERE))
ARGS = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
OUT = os.path.join(REPO, "art", "toon_kit")
for _a in ARGS:
    if _a.startswith("--out="):
        OUT = os.path.abspath(_a.split("=", 1)[1])
APPEARANCES = os.path.join(HERE, "toon_kit", "appearances")
GLB = os.path.join(REPO, "assets", "models", "shared", "char_toon_kit.glb")
GLB_CLIPBOARD = os.path.join(REPO, "assets", "models", "shared", "prop_clipboard.glb")
SPEC_GD = os.path.join(REPO, "scripts", "gameplay", "toon_kit_spec.gd")
RESOLVED_JSON = os.path.join(HERE, "toon_kit", "resolved.json")
FPS = 30
SIDES = (("l", -1), ("r", 1))

# --------------------------------------------------------------------------------------
# The kit's data: option ids, slider bounds, colours. Emitted to Godot as ToonKitSpec.
# --------------------------------------------------------------------------------------
SPEC = {
    "version": 1,
    "base": {
        "eye_r": 0.07, "belt_r": 0.38, "reach0": 0.4709, "belt_t": -0.24, "head_sink": 0.10, "zr": 0.92,
        "mouth_hw": 0.08, "mouth_h": 0.007, "mouth_open": 0.11, "wrap_c0": 1.0 / 0.30, "wrap_c1": 9.0,
        "mask_scale": 0.62, "mask_offset": [0.0, 0.02, -0.06],
        "gaze_yaw": 35.0, "gaze_pitch": 25.0, "lid_blink": 130.0, "lid_squint": 45.0, "lid_low_squint": 30.0,
    },
    "options": {
        "torso": {
            "round_bean": {"y0": 0.25, "y1": 1.25, "R": 0.38, "p": 2.4, "pear": 0.06},
            "tall_bean": {"y0": 0.25, "y1": 1.22, "R": 0.29, "p": 2.6, "pear": 0.10},
            "squat_barrel": {"y0": 0.25, "y1": 1.02, "R": 0.47, "p": 3.4, "pear": 0.03},
        },
        "head": {
            "round": {"rx": 0.30, "ry": 0.30, "rz": 0.30, "taper": 0.0},
            "egg": {"rx": 0.235, "ry": 0.35, "rz": 0.25, "taper": 0.14},
            "wide": {"rx": 0.36, "ry": 0.27, "rz": 0.30, "taper": -0.05},
        },
        "brows": {"none": {}, "straight": {}, "arched": {}},
        "nose": {"none": {}, "button": {}, "wedge": {}, "long": {}},
        "mouth_shape": {"line": {"open": 0.0}, "oval": {"open": 0.075}, "pout": {"open": 0.007}},
        "teeth": {"none": {"h": 0.0, "always": 0}, "one": {"h": 0.036, "always": 0},
                  "two": {"h": 0.032, "always": 0}, "buck": {"h": 0.046, "always": 1}},
        "mitts": {"round": {"r": 0.12}, "work_glove": {"r": 0.125}, "oversized": {"r": 0.18}},
        "shoes": {"stubby_boot": {}, "long_shoe": {}, "chunky_loafer": {}},
        "belt_strap": {"plain": {}, "wide": {}, "double": {}},
        "belt_buckle": {"square": {}, "round": {}, "plate": {}},
        # "award": earned by winning that crew award (blooper_reel.gd AWARDS; the rules are in
        # award_rewards.gd, #443), never worn by a random NPC. "hair": the hair still shows.
        "headwear": {"bare": {"rim": 9.0}, "parcel_cap": {"rim": 0.30}, "beanie": {"rim": 0.14},
                     "top_hat": {"rim": 0.64, "award": "escape_artist"},
                     "convict_cap": {"rim": 0.50, "award": "jailbird"},
                     "traffic_cone": {"rim": 0.62, "award": "loudest"},
                     "butter_hat": {"rim": 0.64, "award": "butterfingers"},
                     "sweatband": {"rim": 0.30, "award": "muscle", "hair": 1},
                     "ghost_hood": {"rim": 0.17, "award": "ghost"}},
        "hair": {"none": {}, "tuft": {}},
        # "face": worn on the face or the head, so a mask hides it.
        "accessories": {"glasses": {"face": 1}, "moustache": {"face": 1}, "badge": {}, "satchel": {},
                        "mule_ears": {"face": 1, "award": "pack_mule"}, "halo": {"face": 1, "award": "helpful"}},
    },
    # name: [min, max, default]
    "sliders": {
        "head_size": [0.75, 1.25, 1.0], "head_width": [0.85, 1.2, 1.0], "head_height": [0.85, 1.2, 1.0],
        "eye_size": [0.02, 0.12, 0.06], "eye_spacing": [0.2, 0.8, 0.36], "eye_height": [-0.1, 0.5, 0.18],
        "eye_asymmetry": [-1.0, 1.0, 0.0], "eye_bulge": [0.0, 1.0, 0.35], "lid_droop": [0.0, 1.0, 0.0],
        "pupil_size": [-1.0, 1.0, 0.0], "eye_align_x": [-1.0, 1.0, 0.0], "eye_align_y": [-1.0, 1.0, 0.0],
        "brow_thickness": [0.0, 1.0, 0.4], "brow_tilt": [-1.0, 1.0, 0.0], "brow_height": [0.0, 1.0, 0.3],
        "nose_size": [0.6, 1.6, 1.0],
        "mouth_width": [0.4, 1.6, 1.0], "mouth_curve": [-1.0, 1.0, 0.0], "mouth_height": [-0.7, -0.15, -0.42],
        "headwear_tilt": [-0.3, 1.0, 0.2],
    },
    "colors": {
        "body": "#2b2b33", "skin": "#f2c5a0", "hair": "#241f1e", "gloves": "#2b2b33", "shoes": "#1d1b1b",
        "headwear": "#6ab33e", "iris": "#141414", "nose": "",
    },
    "default": {
        "options": {
            "torso": "round_bean", "head": "round", "brows": "straight", "nose": "button", "mouth_shape": "line",
            "teeth": "none", "mitts": "round", "shoes": "stubby_boot", "belt_strap": "plain",
            "belt_buckle": "square", "headwear": "bare", "hair": "tuft", "accessories": [], "mask": "",
        },
    },
}
# Fixed materials (not part of a saved appearance). crew_stripe is the player's own colour.
FIXED_COLORS = {
    "crew_stripe": "#ffd91a", "buckle": "#c9c4b8", "eye_white": "#fbfbf7", "mouth": "#2a1512",
    "teeth": "#fffdf2", "accent": "#e3b53a", "accent_dark": "#26262b", "satchel": "#8a5a33",
    "satchel_flap": "#6f4526", "paper": "#f4eedc", "board": "#8b5a3c",
    "cone": "#f0641e", "butter": "#f7d955", "sheet": "#f1efe6",
}
# Materials tinted from an appearance colour: material -> (colour key, lighten/darken)
DERIVED_COLORS = {"gloves_trim": ("gloves", -0.25), "shoes_sole": ("shoes", -0.3), "headwear_trim": ("headwear", 0.2)}

# name, parent, kind (id | perf | derived | ctrl)
BONES = [("root", None, "perf"), ("torso_id", "root", "id"), ("torso", "torso_id", "perf"),
         ("belt_id", "torso", "id"), ("socket_buckle", "torso", "id"), ("socket_chest", "torso", "id"),
         ("socket_hip_l", "torso", "id"), ("socket_hip_r", "torso", "id"),
         ("head_id", "root", "id"), ("head", "head_id", "perf"), ("head_shape_id", "head", "id")]
for _s, _g in SIDES:
    BONES += [("eye_%s_id" % _s, "head", "id"), ("eye_" + _s, "eye_%s_id" % _s, "perf"),
              ("lid_up_%s_id" % _s, "eye_" + _s, "id"), ("lid_up_" + _s, "lid_up_%s_id" % _s, "perf"),
              ("lid_low_" + _s, "eye_" + _s, "perf"),
              ("pupil_" + _s, "eye_" + _s, "perf"), ("pupil_%s_id" % _s, "pupil_" + _s, "id"),
              ("brow_%s_id" % _s, "head", "id"), ("brow_" + _s, "brow_%s_id" % _s, "perf"),
              ("socket_eye_" + _s, "head", "id")]
BONES += [("nose_id", "head", "id"), ("mouth_id", "head", "id"), ("mouth", "mouth_id", "perf"),
          ("teeth_id", "head", "id"), ("teeth", "teeth_id", "derived"),
          ("headwear_fit_id", "head", "id"), ("socket_headwear", "headwear_fit_id", "id"),
          ("socket_head_top", "head", "id"), ("socket_face", "head", "id"), ("socket_lip", "head", "id"),
          ("socket_mask", "head", "id")]
for _s, _g in SIDES:
    BONES += [("mitt_%s_id" % _s, "root", "id"), ("mitt_" + _s, "mitt_%s_id" % _s, "perf"),
              ("mitt_%s_fit_id" % _s, "mitt_" + _s, "id"), ("socket_tool_" + _s, "mitt_%s_fit_id" % _s, "id"),
              ("foot_%s_id" % _s, "root", "id"), ("foot_" + _s, "foot_%s_id" % _s, "perf")]
BONES += [("ctrl_gaze", "head_id", "ctrl"), ("ctrl_pupil_l", "head_id", "ctrl"), ("ctrl_pupil_r", "head_id", "ctrl"),
          ("ctrl_face", "head", "ctrl"), ("ctrl_mitt_l", "mitt_l", "ctrl"), ("ctrl_mitt_r", "mitt_r", "ctrl")]
CTRL_REST = {"ctrl_gaze": (0, 0, -3.0), "ctrl_pupil_l": (-0.16, 0.6, 0), "ctrl_pupil_r": (0.16, 0.6, 0),
             "ctrl_face": (0.62, 0.0, 0), "ctrl_mitt_l": (0, 0.28, 0), "ctrl_mitt_r": (0, 0.28, 0)}
PARENT = {n: p for n, p, _ in BONES}
KIND = {n: k for n, _, k in BONES}
# The bones a clip may hold (root is left to the game's own movement).
PERF_BONES = [n for n, _, k in BONES if k == "perf" and n != "root"]
# Animator controls -> what they drive. Used for the Blender drivers AND for the bake.
FACE_PROPS = {"blink_l": (0, 1), "blink_r": (0, 1), "squint_l": (0, 1), "squint_r": (0, 1),
              "mouth_open": (0, 1), "mouth_smile": (-1, 1), "mouth_purse": (0, 1), "mouth_skew": (-1, 1)}
MITT_PROPS = {"grip": (0, 1), "point": (0, 1), "open": (0, 1)}
MOUTH_KEYS = {"mouth_open": ("mouth_open", "v"), "mouth_smile": ("mouth_smile", "max(v,0)"),
              "mouth_frown": ("mouth_smile", "max(-v,0)"), "mouth_purse": ("mouth_purse", "v"),
              "mouth_skew_l": ("mouth_skew", "max(-v,0)"), "mouth_skew_r": ("mouth_skew", "max(v,0)")}
MITT_KEYS = {"mitt_grip": "grip", "mitt_point": "point", "mitt_open": "open"}


def clamp(x, lo, hi):
    return max(lo, min(hi, x))


def q_euler(x, y, z):
    """Godot's default Euler order (YXZ): Basis = Ry * Rx * Rz. Radians."""
    return Quaternion((0, 1, 0), y) @ Quaternion((1, 0, 0), x) @ Quaternion((0, 0, 1), z)


def is_hex(v):
    return isinstance(v, str) and len(v) == 7 and v[0] == "#" and all(c in "0123456789abcdefABCDEF" for c in v[1:])


def sanitize(app):
    """A full appearance from any dictionary: unknown ids fall back, sliders are clamped."""
    d = SPEC["default"]["options"]
    opts_in = app.get("options", {}) if isinstance(app.get("options"), dict) else {}
    out = {"version": 1, "id": str(app.get("id", "custom")), "name": str(app.get("name", "")),
           "options": {}, "sliders": {}, "colors": {}}
    for k, dv in d.items():
        v = opts_in.get(k, dv)
        if k == "accessories":
            out["options"][k] = [a for a in SPEC["options"]["accessories"] if isinstance(v, list) and a in v]
        elif k == "mask":
            out["options"][k] = v if isinstance(v, str) else ""
        else:
            out["options"][k] = v if v in SPEC["options"][k] else dv
    sl = app.get("sliders", {}) if isinstance(app.get("sliders"), dict) else {}
    for k, (lo, hi, dv) in SPEC["sliders"].items():
        v = sl.get(k, dv)
        out["sliders"][k] = clamp(float(v), lo, hi) if isinstance(v, (int, float)) else dv
    co = app.get("colors", {}) if isinstance(app.get("colors"), dict) else {}
    for k, dv in SPEC["colors"].items():
        v = co.get(k, dv)
        out["colors"][k] = v if (is_hex(v) or (k == "nose" and v == "")) else dv
    return out


def resolve(app, masked=False):
    """Appearance -> identity bone transforms (local to the parent), visible meshes,
    identity shape keys and material colours. Pure maths; scripts/gameplay/toon_kit.gd
    carries the same function and tests/unit/test_toon_kit.gd compares the two."""
    A = sanitize(app)
    o, s, b, O = A["options"], A["sliders"], SPEC["base"], SPEC["options"]
    bones, keys, vis = {}, {}, []

    def bone(n, pos=(0, 0, 0), rot=(0, 0, 0), scale=(1, 1, 1)):
        if isinstance(scale, (int, float)):
            scale = (scale, scale, scale)
        bones[n] = {"pos": [float(c) for c in pos], "rot": [float(c) for c in rot], "scale": [float(c) for c in scale]}

    # --- torso, belt, mitts, feet
    T = O["torso"][o["torso"]]
    H = T["y1"] - T["y0"]
    yc = (T["y0"] + T["y1"]) / 2.0
    zr = b["zr"]

    def torso_r(t):
        return T["R"] * (1.0 - abs(t) ** T["p"]) ** (1.0 / T["p"]) * (1.0 - T["pear"] * t)

    bone("torso_id", (0, yc, 0))
    bt = b["belt_t"]
    rb = torso_r(bt)
    by = bt * H / 2.0
    k = rb / b["belt_r"]
    ks = clamp(k, 0.8, 1.25)
    bone("belt_id", (0, by, 0), scale=(k, 1, k))
    bone("socket_buckle", (0, by, -(rb * zr + 0.016)), scale=ks)
    ct, ca = 0.40, 0.38
    rc = torso_r(ct)
    slope = (torso_r(ct + 0.01) - torso_r(ct - 0.01)) / (0.01 * H)
    bone("socket_chest", (rc * sin(ca), ct * H / 2.0, -rc * zr * cos(ca) - 0.004), rot=(atan(-slope), -ca, 0), scale=ks)
    M = O["mitts"][o["mitts"]]
    my = T["y0"] + 0.47 * H
    rm = torso_r((my - yc) / (H / 2.0))
    mx = rm + 1.2 * M["r"] + 0.04  # the thumb sits on the body side: keep a clear gap
    # Reach: clips move the mitts by offsets drawn for the default body; a deeper body
    # or a bigger mitt scales them so the mitts still clear the torso.
    reach = (rm * zr + M["r"]) / b["reach0"]
    fx = 0.18 * clamp(T["R"] / 0.38, 0.8, 1.2)
    for sd, sg in SIDES:
        bone("socket_hip_" + sd, (sg * (rb + 0.012), by - 0.02, 0), scale=ks)
        bone("mitt_%s_id" % sd, (sg * mx, my, 0), scale=reach)
        bone("mitt_%s_fit_id" % sd, scale=1.0 / reach)
        bone("socket_tool_" + sd, (0, 0, -1.15 * M["r"]))
        bone("foot_%s_id" % sd, (sg * fx, 0.07, 0))

    # --- head
    Hd = O["head"][o["head"]]
    hs = s["head_size"]
    rx, ry, rz = Hd["rx"] * hs * s["head_width"], Hd["ry"] * hs * s["head_height"], Hd["rz"] * hs
    tp = Hd["taper"]
    hy = T["y1"] + ry - b["head_sink"] * hs
    bone("head_id", (0, hy, 0))
    bone("head_shape_id", scale=(rx / Hd["rx"], ry / Hd["ry"], rz / Hd["rz"]))

    def ring(v):
        return sqrt(max(1.0 - v * v, 1e-6)) * (1.0 - tp * v)

    def surf(xo, v):
        f = ring(v)
        a = asin(clamp(xo / (rx * f), -0.98, 0.98))
        p = Vector((rx * f * sin(a), ry * v, -rz * f * cos(a)))
        n = Vector((p.x / (rx * rx), p.y / (ry * ry), p.z / (rz * rz))).normalized()
        return p, n

    def pitch_yaw(n):
        return asin(clamp(n.y, -1.0, 1.0)), atan2(-n.x, -n.z)

    # --- eyes, lids, pupils, brows
    eyes = []
    hat = O["headwear"][o["headwear"]]
    tilt = radians(22.0) * s["headwear_tilt"]
    eye_u, brow_u = [], {}
    for sd, sg in SIDES:
        asym = s["eye_asymmetry"] * -sg
        r = s["eye_size"] * (1.0 + 0.3 * asym)
        v = clamp(s["eye_height"] + 0.07 * asym, -0.3, 0.7)
        p, n = surf(sg * s["eye_spacing"] * rx, v)
        c = p + n * (r * (s["eye_bulge"] - 0.55))
        eyes.append((c, r))
        bone("eye_%s_id" % sd, c, scale=r / b["eye_r"])
        bone("lid_up_%s_id" % sd, rot=(-radians(60.0) * s["lid_droop"], 0, 0))
        bone("pupil_%s_id" % sd, rot=(radians(12.0) * s["eye_align_y"] * -sg, radians(15.0) * s["eye_align_x"] * -sg, 0))
        bone("socket_eye_" + sd, (c.x, c.y, c.z - 0.55 * r), scale=r / b["eye_r"])
        bv = clamp(v + (r * 0.95 + (0.02 + 0.05 * s["brow_height"]) * hs) / ry, -0.2, 0.92)
        pb, nb = surf(sg * s["eye_spacing"] * rx, bv)
        bp, byaw = pitch_yaw(nb)
        bone("brow_%s_id" % sd, pb + nb * 0.012, rot=(bp, byaw, radians(25.0) * s["brow_tilt"] * sg), scale=hs)
        brow_u[sd] = Vector((pb.x / rx, pb.y / ry, pb.z / rz))
        eye_u.append((Vector((c.x / rx, c.y / ry, c.z / rz)), r / min(rx, ry, rz)))
        ps = s["pupil_size"]
        keys["pupil_" + sd] = {"id_pupil_small": max(-ps, 0.0), "id_pupil_big": max(ps, 0.0)}

    # Headwear rule: the rim never cuts through an eyeball. The hat tips back until its
    # rim plane clears both eyes (to -35 degrees), then rides a little higher if it must.
    def hat_over(t):
        return max(cu.x * 0.0 + cu.y * cos(t) - cu.z * sin(t) + ru for cu, ru in eye_u) - hat["rim"]

    while hat_over(tilt) > 0.0 and tilt > radians(-35.0):
        tilt -= radians(2.0)
    hat_n = Vector((0, cos(tilt), -sin(tilt)))
    hat_raise = clamp(hat_over(tilt), 0.0, 0.3)

    # --- nose, mouth, teeth
    ev = s["eye_height"]
    nv = clamp(ev - 0.30, -0.6, 0.3)
    pn, nn = surf(0.0, nv)
    bone("nose_id", pn, rot=(pitch_yaw(nn)[0], 0, 0), scale=hs * s["nose_size"])
    mv = s["mouth_height"]
    pm, nm = surf(0.0, mv)
    mp = pitch_yaw(nm)[0]
    rest_open = O["mouth_shape"][o["mouth_shape"]]["open"]
    sm = min(hs, (mv + 0.92) * ry / (b["mouth_h"] + rest_open + b["mouth_open"]))
    sx = min(s["mouth_width"] * sm, 0.8 * rx * ring(mv) / b["mouth_hw"])
    mpos = pm + nm * 0.006
    bone("mouth_id", mpos, rot=(mp, 0, 0), scale=(sx, sm, sm))
    wrap = sx * sx / (sm * (rx * rx * ring(mv) / rz))
    cur = s["mouth_curve"]
    keys["mouth"] = {
        "id_mouth_wrap_tight": clamp((wrap - b["wrap_c0"]) / (b["wrap_c1"] - b["wrap_c0"]), 0.0, 1.0),
        "id_mouth_wrap_flat": clamp((b["wrap_c0"] - wrap) / b["wrap_c0"], 0.0, 1.0),
        "id_mouth_curve_up": max(cur, 0.0), "id_mouth_curve_down": max(-cur, 0.0),
        "id_mouth_oval": 1.0 if o["mouth_shape"] == "oval" else 0.0,
        "id_mouth_pout": 1.0 if o["mouth_shape"] == "pout" else 0.0,
    }
    qm = Quaternion((1, 0, 0), mp)
    bone("teeth_id", mpos + qm @ Vector((0, 0.004 * sm, -0.003 * sm)), rot=(mp, 0, 0), scale=sm)
    pl, nl = surf(0.0, (nv + mv) / 2.0)
    bone("socket_lip", pl + nl * 0.008, rot=(pitch_yaw(nl)[0], 0, 0), scale=hs)

    # --- sockets on the head, headwear, mask
    bone("socket_face", (0, ry * ev, -rz * ring(ev) - 0.01), scale=hs)
    bone("socket_head_top", (0, ry, 0), scale=(rx / 0.3 * (1.0 - tp), (rx + rz) / 0.6, rz / 0.3))
    bone("headwear_fit_id", scale=(rx / 0.3, ry / 0.3, rz / 0.3))
    bone("socket_headwear", hat_n * (hat_raise * 0.3), rot=(-tilt, 0, 0))
    mk = (rx + rz) / 0.6
    bone("socket_mask", [c * mk for c in b["mask_offset"]], scale=b["mask_scale"] * mk)

    # --- what shows. A mask hides the face and whatever sits on the head; the saved
    # appearance is untouched, so taking the mask off brings the same face back.
    face = not masked
    bare = o["headwear"] == "bare"
    vis += ["torso__" + o["torso"], "head__" + o["head"], "belt__" + o["belt_strap"], "buckle__" + o["belt_buckle"]]
    for sd, sg in SIDES:
        vis += ["mitt__%s_%s" % (o["mitts"], sd), "shoe__%s_%s" % (o["shoes"], sd)]
        if face:
            vis += ["eye_" + sd, "pupil_" + sd, "lid_up_" + sd, "lid_low_" + sd]
            under_hat = (not bare) and brow_u[sd].dot(hat_n) > hat["rim"] + hat_raise - 0.02
            if o["brows"] != "none" and not under_hat:
                name = "brow__%s_%s" % (o["brows"], sd)
                vis.append(name)
                keys[name] = {"id_brow_thick": s["brow_thickness"]}
    if face:
        vis.append("mouth")
        if o["nose"] != "none":
            vis.append("nose__" + o["nose"])
        if o["teeth"] != "none":
            vis.append("teeth__" + o["teeth"])
        if not bare:
            vis.append("headwear__" + o["headwear"])
        if (bare or hat.get("hair")) and o["hair"] != "none":
            vis.append("hair__" + o["hair"])
    for a in o["accessories"]:
        if face or not O["accessories"][a].get("face"):
            vis.append("acc__" + a)

    colors = {k: v for k, v in A["colors"].items() if k != "nose"}
    colors["nose"] = A["colors"]["nose"] or mix_hex(A["colors"]["skin"], "#e8703a", 0.4)
    for m, (src, amt) in DERIVED_COLORS.items():
        colors[m] = mix_hex(A["colors"][src], "#ffffff" if amt > 0 else "#000000", abs(amt))
    Tth = O["teeth"][o["teeth"]]
    derived = {"teeth_rest_open": rest_open, "teeth_h": Tth["h"], "teeth_always": Tth["always"],
               "hat_raise": hat_raise, "hat_tilt": degrees(tilt), "top": hy + ry, "head_y": hy, "belt_y": yc + by,
               "head_r": [rx, ry, rz], "taper": tp, "reach": reach, "eye_r": [eyes[0][1], eyes[1][1]], "masked": masked}
    return {"appearance": A, "bones": bones, "keys": keys, "visible": vis, "colors": colors, "derived": derived}


def mix_hex(a, b, t):
    ca = [int(a[i:i + 2], 16) for i in (1, 3, 5)]
    cb = [int(b[i:i + 2], 16) for i in (1, 3, 5)]
    return "#%02x%02x%02x" % tuple(int(round(x + (y - x) * t)) for x, y in zip(ca, cb))


def hex_linear(h):
    def f(c):
        c = c / 255.0
        return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4
    return tuple(f(int(h[i:i + 2], 16)) for i in (1, 3, 5)) + (1.0,)


def B(v):
    """Game space -> Blender space."""
    return Vector((v[0], -v[2], v[1]))


def G(v):
    """Blender space -> game space."""
    return Vector((v[0], v[2], -v[1]))


# --------------------------------------------------------------------------------------
# Geometry: a few primitives, all in a bone's local game space (origin = the bone)
# --------------------------------------------------------------------------------------
_TOPO = {}


def topo(nu, nv):
    """A UV sphere's (phi, theta) list and faces; rings from the bottom pole up."""
    if (nu, nv) not in _TOPO:
        angs = [(-pi / 2, 0.0)]
        for j in range(1, nv):
            for i in range(nu):
                angs.append((-pi / 2 + pi * j / nv, 2 * pi * i / nu))
        angs.append((pi / 2, 0.0))
        top = len(angs) - 1
        faces = [(0, 1 + (i + 1) % nu, 1 + i) for i in range(nu)]
        for j in range(nv - 2):
            a, c = 1 + j * nu, 1 + (j + 1) * nu
            faces += [(a + i, a + (i + 1) % nu, c + (i + 1) % nu, c + i) for i in range(nu)]
        a = 1 + (nv - 2) * nu
        faces += [(a + i, a + (i + 1) % nu, top) for i in range(nu)]
        _TOPO[(nu, nv)] = (angs, faces)
    return _TOPO[(nu, nv)]


def spow(c, e):
    return math.copysign(abs(c) ** e, c)


def part(pts, faces, mat, smooth=True, bone=None, wts=None, absolute=False):
    return {"pts": pts, "faces": faces, "mat": mat, "smooth": smooth, "bone": bone, "wts": wts, "abs": absolute}


def ellipsoid(c, r, mat, ev=1.0, eh=1.0, nu=20, nv=12, rot=None, fn=None, smooth=True, bone=None):
    """A superellipsoid: ev/eh below 1 square it off toward a rounded box. rot in degrees."""
    angs, faces = topo(nu, nv)
    q = q_euler(*[radians(a) for a in rot]) if rot else None
    pts = []
    for phi, th in angs:
        cp, sp = cos(phi), sin(phi)
        p = Vector((r[0] * spow(cp, ev) * spow(cos(th), eh), r[1] * spow(sp, ev), r[2] * spow(cp, ev) * spow(sin(th), eh)))
        if fn:
            p = fn(p)
        if q:
            p = q @ p
        pts.append(p + Vector(c))
    return part(pts, faces, mat, smooth, bone)


def revolve(profile, mat, nu=28, nv=18):
    """profile(t in -1..1) -> (rx, y, rz): a body of revolution about Y."""
    angs, faces = topo(nu, nv)
    pts = []
    for phi, th in angs:
        rxx, y, rzz = profile(sin(phi))
        pts.append(Vector((rxx * cos(th), y, rzz * sin(th))))
    return part(pts, faces, mat)


def grid(nu, nv, fn, mat, smooth=True):
    """An open patch: fn(a, b) with a, b in 0..1."""
    pts = [fn(i / nu, j / nv) for j in range(nv + 1) for i in range(nu + 1)]
    faces = [(j * (nu + 1) + i, j * (nu + 1) + i + 1, (j + 1) * (nu + 1) + i + 1, (j + 1) * (nu + 1) + i)
             for j in range(nv) for i in range(nu)]
    return part(pts, faces, mat, smooth)


def band(R, y, hr, hy, mat, zr=1.0, n=40, m=8):
    """A belt: a ring about Y with a rounded-box cross-section."""
    pts, faces = [], []
    for i in range(n):
        th = 2 * pi * i / n
        for j in range(m):
            a = 2 * pi * j / m
            rr = R + hr * spow(cos(a), 0.6)
            pts.append(Vector((rr * cos(th), y + hy * spow(sin(a), 0.6), rr * zr * sin(th))))
    for i in range(n):
        for j in range(m):
            faces.append((i * m + j, i * m + (j + 1) % m, ((i + 1) % n) * m + (j + 1) % m, ((i + 1) % n) * m + j))
    return part(pts, faces, mat)


def torus_z(c, R, r, mat, n=24, m=6, bone=None):
    """A ring facing -Z (a glasses rim)."""
    pts, faces = [], []
    for i in range(n):
        th = 2 * pi * i / n
        for j in range(m):
            a = 2 * pi * j / m
            rr = R + r * cos(a)
            pts.append(Vector((rr * cos(th), rr * sin(th), r * sin(a))) + Vector(c))
    for i in range(n):
        for j in range(m):
            faces.append((i * m + j, ((i + 1) % n) * m + j, ((i + 1) % n) * m + (j + 1) % m, i * m + (j + 1) % m))
    return part(pts, faces, mat, bone=bone)


def dome(R, rim_y, mat, nu, nr, smooth=True):
    """The top of a sphere of radius R above height rim_y (open underneath)."""
    phi0 = asin(clamp(rim_y / R, -1, 1))
    pts, faces = [], []
    for j in range(nr):
        phi = phi0 + (pi / 2 - phi0) * j / nr
        for i in range(nu):
            th = 2 * pi * i / nu
            pts.append(Vector((R * cos(phi) * cos(th), R * sin(phi), R * cos(phi) * sin(th))))
    pts.append(Vector((0, R, 0)))
    top = len(pts) - 1
    for j in range(nr - 1):
        for i in range(nu):
            faces.append((j * nu + i, j * nu + (i + 1) % nu, (j + 1) * nu + (i + 1) % nu, (j + 1) * nu + i))
    a = (nr - 1) * nu
    faces += [(a + i, a + (i + 1) % nu, top) for i in range(nu)]
    return part(pts, faces, mat, smooth)


def tube(y0, y1, r0, r1, mat, nu=20, nv=8, ev=0.3, eh=1.0):
    """A rounded cylinder or cone section about Y: radius r0 at y0, r1 at y1 (eh below 1: squarer)."""
    h = (y1 - y0) / 2.0

    def fn(p):
        f = (r0 + (r1 - r0) * (p.y + h) / (2.0 * h)) / r0
        return Vector((p.x * f, p.y, p.z * f))
    return ellipsoid((0, (y0 + y1) / 2.0, 0), (r0, h, r0), mat, ev=ev, eh=eh, nu=nu, nv=nv, fn=fn)


def vscale(v, k):
    return tuple(c * k for c in v)


# --- the parts --------------------------------------------------------------------------

def gen_torso(opt):
    T = SPEC["options"]["torso"][opt]
    H, zr = T["y1"] - T["y0"], SPEC["base"]["zr"]

    def prof(t):
        r = T["R"] * max(1.0 - abs(t) ** T["p"], 0.0) ** (1.0 / T["p"]) * (1.0 - T["pear"] * t)
        return r, t * H / 2.0, r * zr
    return [revolve(prof, "body")]


def gen_head(opt):
    Hd = SPEC["options"]["head"][opt]

    def prof(v):
        f = sqrt(max(1.0 - v * v, 0.0)) * (1.0 - Hd["taper"] * v)
        return Hd["rx"] * f, Hd["ry"] * v, Hd["rz"] * f
    return [revolve(prof, "skin", 32, 20)]


EYE_R = SPEC["base"]["eye_r"]


def gen_eye():
    return [ellipsoid((0, 0, 0), (EYE_R,) * 3, "eye_white", nu=24, nv=14)]


def gen_pupil(amax=40.0):
    """A cap on the eyeball: it turns about the eye's centre, so it cannot leave the ball."""
    R, n, rings = EYE_R * 1.035, 16, 5
    pts, faces = [Vector((0, 0, -R))], []
    for j in range(1, rings + 1):
        a = radians(amax) * j / rings
        for i in range(n):
            t = 2 * pi * i / n
            pts.append(Vector((R * sin(a) * cos(t), R * sin(a) * sin(t), -R * cos(a))))
    faces += [(0, 1 + i, 1 + (i + 1) % n) for i in range(n)]
    for j in range(rings - 1):
        a, c = 1 + j * n, 1 + (j + 1) * n
        faces += [(a + i, c + i, c + (i + 1) % n, a + (i + 1) % n) for i in range(n)]
    return [part(pts, faces, "iris")]


def gen_lid(phi0, phi1, k):
    """A shell round the eyeball between two elevations about X (0 = forward, 90 = up)."""
    R = EYE_R * k

    def fn(a, b):
        al = radians(-88 + 176 * a)
        ph = radians(phi0 + (phi1 - phi0) * b)
        return Vector((R * sin(al), R * cos(al) * sin(ph), -R * cos(al) * cos(ph)))
    return [grid(12, 16, fn, "skin")]


def gen_brow(arched, thick=0.011):
    def fn(p):
        x = p.x / 0.065
        p.y += (0.024 if arched else 0.0) * (1.0 - x * x)
        p.z += 1.5 * p.x * p.x
        return p
    return [ellipsoid((0, 0, 0), (0.065, thick, 0.011), "hair", ev=0.6, eh=0.6, nu=16, nv=8, fn=fn)]


def gen_nose(kind):
    if kind == "button":
        return [ellipsoid((0, 0, -0.012), (0.034, 0.032, 0.034), "nose", nu=16, nv=10)]
    if kind == "wedge":
        def fn(p):
            f = 1.0 - 0.6 * max(-p.z / 0.065, 0.0)
            p.x *= f
            p.y *= f
            return p
        return [ellipsoid((0, 0, -0.03), (0.034, 0.03, 0.065), "nose", nu=12, nv=8, fn=fn, smooth=False)]
    return [ellipsoid((0, -0.012, -0.05), (0.03, 0.03, 0.09), "nose", nu=16, nv=10, rot=(-18, 0, 0))]


WRAP_C0, WRAP_C1, WRAP_CY = SPEC["base"]["wrap_c0"], SPEC["base"]["wrap_c1"], 1.0 / 0.30
MOUTH_HW, MOUTH_H, MOUTH_OPEN = SPEC["base"]["mouth_hw"], SPEC["base"]["mouth_h"], SPEC["base"]["mouth_open"]


def gen_mouth(hw=MOUTH_HW, hu=MOUTH_H, hd=MOUTH_H, curve=0.0, shift=0.0, tilt=0.0, cx=WRAP_C0, rnd=1.0):
    """A dark lens just proud of the face. The top edge's middle never moves down or
    sideways with `open`, so upper teeth hung there stay put."""
    def fn(a, bv):
        u = -cos(pi * a)
        e = max(0.0, 1.0 - u * u) ** (0.5 * rnd)
        x = hw * u + shift * (0.5 + 0.5 * bv)
        yt = hu * e + curve * u * u
        yb = -hd * e + curve * u * u
        y = yt + (yb - yt) * bv + tilt * u
        return Vector((x, y, 0.5 * cx * x * x + 0.5 * WRAP_CY * y * y))
    return [grid(20, 6, fn, "mouth")]


MOUTH_SHAPES = {
    "mouth_open": {"hd": MOUTH_H + MOUTH_OPEN, "hu": 0.012, "hw": 0.074, "rnd": 0.8},
    "mouth_smile": {"curve": 0.035, "hw": 0.088},
    "mouth_frown": {"curve": -0.035, "hw": 0.078},
    "mouth_purse": {"hw": 0.032, "hu": 0.014, "hd": 0.016},
    "mouth_skew_l": {"shift": -0.03, "tilt": 0.010},
    "mouth_skew_r": {"shift": 0.03, "tilt": -0.010},
    "id_mouth_oval": {"hd": MOUTH_H + 0.075, "hu": 0.02, "rnd": 0.85},
    "id_mouth_pout": {"hw": 0.045, "hu": 0.012, "hd": 0.014},
    "id_mouth_curve_up": {"curve": 0.03},
    "id_mouth_curve_down": {"curve": -0.03},
    "id_mouth_wrap_tight": {"cx": WRAP_C1},
    "id_mouth_wrap_flat": {"cx": 0.0},
}


def gen_teeth(kind):
    h = SPEC["options"]["teeth"][kind]["h"]
    if kind == "one":
        return [ellipsoid((0.012, -h / 2, -0.004), (0.017, h / 2, 0.007), "teeth", ev=0.5, eh=0.5, nu=12, nv=8)]
    if kind == "two":
        return [ellipsoid((x, -h / 2, -0.004), (0.016, h / 2, 0.007), "teeth", ev=0.5, eh=0.5, nu=12, nv=8)
                for x in (-0.019, 0.019)]
    return [ellipsoid((x, -h / 2, -0.009), (0.019, h / 2, 0.009), "teeth", ev=0.5, eh=0.5, nu=12, nv=8, rot=(12, 0, 0))
            for x in (-0.021, 0.021)]


MITT_K = {"round": 1.0, "work_glove": 1.04, "oversized": 1.5}


def gen_mitt(sd, kind, pose="rest"):
    inn = 1 if sd == "l" else -1  # the side facing the body
    k = MITT_K[kind]
    sq = 0.75 if kind == "work_glove" else 1.0
    main, th_c, th_r, fi_c, fi_r = {
        "rest": ((0.12, 0.11, 0.12), (inn * 0.09, 0.03, -0.06), 0.05, (0, 0, -0.055), (0.03, 0.03, 0.05)),
        "grip": ((0.105, 0.115, 0.115), (inn * 0.055, 0.005, -0.115), 0.052, (0, -0.005, -0.085), (0.09, 0.05, 0.04)),
        "point": ((0.105, 0.10, 0.105), (inn * 0.07, -0.03, -0.085), 0.048, (-inn * 0.02, 0.02, -0.17), (0.034, 0.034, 0.095)),
        "open": ((0.065, 0.13, 0.13), (inn * 0.085, 0.085, -0.04), 0.045, (0, 0, -0.05), (0.03, 0.03, 0.05)),
    }[pose]
    parts = [ellipsoid((0, 0, 0), vscale(main, k), "gloves", ev=sq, eh=sq),
             ellipsoid(vscale(th_c, k), (th_r * k,) * 3, "gloves", nu=12, nv=8),
             ellipsoid(vscale(fi_c, k), vscale(fi_r, k), "gloves", nu=12, nv=8)]
    if kind == "work_glove":
        parts.append(ellipsoid((0, 0, 0.1), (0.095, 0.095, 0.045), "gloves_trim", nu=16, nv=8))
    return parts


def gen_shoe(kind):
    if kind == "stubby_boot":
        return [ellipsoid((0, 0.005, -0.03), (0.105, 0.075, 0.145), "shoes", ev=0.7, eh=0.8)]
    if kind == "long_shoe":
        return [ellipsoid((0, -0.01, -0.06), (0.085, 0.06, 0.2), "shoes", ev=0.8),
                ellipsoid((0, 0.0, -0.2), (0.08, 0.07, 0.08), "shoes", nu=16, nv=10)]
    return [ellipsoid((0, 0.01, -0.04), (0.115, 0.06, 0.165), "shoes", ev=0.6, eh=0.7),
            ellipsoid((0, -0.05, -0.04), (0.125, 0.02, 0.175), "shoes_sole", ev=0.4, eh=0.7)]


def gen_belt(kind):
    R, zr = SPEC["base"]["belt_r"] + 0.012, SPEC["base"]["zr"]
    if kind == "plain":
        return [band(R, 0, 0.022, 0.035, "crew_stripe", zr)]
    if kind == "wide":
        return [band(R, 0, 0.022, 0.058, "crew_stripe", zr)]
    return [band(R, y, 0.022, 0.017, "crew_stripe", zr) for y in (-0.034, 0.034)]


def gen_buckle(kind):
    if kind == "square":
        return [ellipsoid((0, 0, 0), (0.05, 0.045, 0.012), "buckle", ev=0.3, eh=0.3, nu=16, nv=8),
                ellipsoid((0, 0, -0.008), (0.03, 0.026, 0.008), "accent_dark", ev=0.3, eh=0.3, nu=16, nv=8)]
    if kind == "round":
        return [ellipsoid((0, 0, 0), (0.05, 0.012, 0.05), "buckle", ev=0.3, nu=20, nv=8, rot=(90, 0, 0))]
    return [ellipsoid((0, 0, 0), (0.075, 0.012, 0.042), "buckle", ev=0.3, nu=20, nv=8, rot=(90, 0, 0))]


def gen_headwear(kind):
    """Built round the head centre for the 0.3 m base head; headwear_fit_id fits it."""
    rim = SPEC["options"]["headwear"][kind]["rim"] * 0.3
    if kind == "parcel_cap":  # faceted on purpose, like the sheet
        return [dome(0.3 * 1.07, rim, "headwear", 12, 4, smooth=False),
                ellipsoid((0, rim + 0.012, -0.25), (0.22, 0.014, 0.17), "headwear", nu=12, nv=6, smooth=False, rot=(-20, 0, 0),
                          fn=lambda p: p + Vector((0, 0, -0.16))),  # the peak droops from the rim's front edge
                ellipsoid((0, 0.3 * 1.07 + 0.004, 0), (0.03, 0.014, 0.03), "headwear_trim", nu=10, nv=6)]
    # --- the award hats (#443): one per crew award, in fixed colours so each reads at a glance
    if kind == "top_hat":  # Escape Artist: a stage magician's hat, the ribbon in your headwear colour
        return [tube(rim - 0.012, rim + 0.012, 0.36, 0.36, "accent_dark", nu=24, nv=6, ev=0.5),
                tube(rim, 0.50, 0.24, 0.255, "accent_dark", nu=24),
                tube(rim + 0.012, rim + 0.075, 0.249, 0.251, "headwear", nu=24, nv=6)]
    if kind == "convict_cap":  # Jailbird: a striped pillbox
        radii = (0.277, 0.272, 0.264, 0.25)
        return [tube(rim + 0.06 * i, rim + 0.06 * (i + 1) + 0.004, radii[i], radii[i] - 0.004,
                     "paper" if i % 2 else "accent_dark", nv=6) for i in range(4)]
    if kind == "traffic_cone":  # Loudest
        return [tube(rim - 0.02, rim + 0.016, 0.34, 0.34, "cone", nv=6, eh=0.35),
                tube(rim, 0.76, 0.25, 0.07, "cone"),
                tube(0.42, 0.54, 0.181, 0.143, "paper", nv=6)]
    if kind == "butter_hat":  # Butterfingers: a stick of butter, half out of its wrapper
        return [ellipsoid((0, 0.33, 0), (0.29, 0.14, 0.24), "butter", ev=0.25, eh=0.25),
                ellipsoid((0, 0.268, 0), (0.297, 0.08, 0.247), "paper", ev=0.25, eh=0.25, nv=8),
                ellipsoid((0.07, 0.468, 0.02), (0.075, 0.024, 0.06), "butter", nu=12, nv=8)]
    if kind == "sweatband":  # The Muscle: the hair still shows over it
        y = rim + 0.035
        return [band(sqrt(0.09 - y * y) + 0.012, y, 0.014, 0.035, "headwear", 1.0, 32, 8)] + \
               [ellipsoid((x, y - 0.04, 0.305), (0.028, 0.06, 0.016), "headwear_trim", nu=10, nv=6, rot=(-12, 0, r))
                for x, r in ((-0.035, -20), (0.035, 20))]
    if kind == "ghost_hood":  # Ghost: a bedsheet with its own two eyes, pushed back off your face
        Rg = 0.3 * 1.09
        return [dome(Rg, rim, "sheet", 24, 8),
                ellipsoid((0, -0.05, 0.14), (0.315, 0.27, 0.24), "sheet", nu=20, nv=12),
                ellipsoid((-0.1, 0.115, -0.289), (0.04, 0.058, 0.022), "accent_dark", nu=10, nv=6, rot=(-20, 0, 0)),
                ellipsoid((0.1, 0.115, -0.289), (0.04, 0.058, 0.022), "accent_dark", nu=10, nv=6, rot=(-20, 0, 0))]
    Rd = 0.3 * 1.08
    cuff_y = rim + 0.03
    return [dome(Rd, rim, "headwear", 24, 8),
            band(sqrt(Rd * Rd - cuff_y * cuff_y) + 0.008, cuff_y, 0.02, 0.036, "headwear_trim", 1.0, 32, 8),
            ellipsoid((0, Rd + 0.035, 0), (0.055,) * 3, "headwear_trim", nu=14, nv=10)]


def gen_hair():
    return [ellipsoid((0, -0.03, 0.02), (0.14, 0.055, 0.12), "hair", nu=18, nv=10),
            ellipsoid((0.03, -0.012, -0.085), (0.07, 0.035, 0.06), "hair", nu=14, nv=8, rot=(8, 0, -8))]


def gen_glasses(rest_abs):
    """Each rim rides its own eye socket; the bridge is shared between the two."""
    R = EYE_R * 1.22
    pl, pr = rest_abs["socket_eye_l"], rest_abs["socket_eye_r"]
    parts = [torus_z((0, 0, 0), R, 0.008, "accent_dark", bone="socket_eye_l"),
             torus_z((0, 0, 0), R, 0.008, "accent_dark", bone="socket_eye_r")]
    a, c = pl + Vector((R, 0, 0)), pr - Vector((R, 0, 0))
    br = ellipsoid((0, 0, 0), ((c.x - a.x) / 2 + 0.006, 0.007, 0.007), "accent_dark", nu=12, nv=6)
    mid = (a + c) / 2
    br["pts"] = [p + mid for p in br["pts"]]
    br["abs"] = True
    br["wts"] = [clamp((p.x - a.x) / max(c.x - a.x, 1e-6), 0.0, 1.0) for p in br["pts"]]
    return parts + [br]


def gen_moustache():
    return [ellipsoid((x, -0.004, -0.012), (0.055, 0.02, 0.02), "hair", nu=14, nv=8, rot=(0, 0, r))
            for x, r in ((-0.045, 18), (0.045, -18))]


def gen_badge():
    return [ellipsoid((0, 0, 0), (0.06, 0.012, 0.06), "accent", ev=0.3, nu=20, nv=8, rot=(90, 0, 0)),
            ellipsoid((0, 0, -0.006), (0.036, 0.012, 0.036), "paper", ev=0.3, nu=16, nv=8, rot=(90, 0, 0))]


def gen_satchel():
    return [ellipsoid((0.07, -0.10, 0), (0.055, 0.10, 0.12), "satchel", ev=0.4, eh=0.5),
            ellipsoid((0.085, -0.045, 0), (0.046, 0.05, 0.125), "satchel_flap", ev=0.4, eh=0.5),
            ellipsoid((0.03, 0.0, 0), (0.04, 0.03, 0.022), "satchel_flap", nu=12, nv=8)]


def gen_mule_ears():
    """Pack Mule (#443): two long ears, on socket_head_top so they poke out of a hat."""
    parts = []
    for x, r in ((-0.13, 18), (0.13, -18)):
        parts.append(ellipsoid((x, 0.12, 0.02), (0.048, 0.17, 0.03), "satchel", nu=14, nv=10, rot=(0, 0, r)))
        parts.append(ellipsoid((x * 1.02, 0.125, 0.0), (0.026, 0.12, 0.022), "satchel_flap", nu=10, nv=8, rot=(0, 0, r)))
    return parts


def gen_halo():
    """Suspiciously Helpful (#443): floats over the head, and over most hats."""
    return [band(0.2, 0.23, 0.02, 0.014, "accent", 1.0, 28, 6)]


def gen_clipboard():
    """Faces -Z (toward whoever the holder faces), clip at the top (+Y)."""
    parts = [ellipsoid((0, 0, 0), (0.11, 0.15, 0.008), "board", ev=0.25, eh=0.25, nu=16, nv=10),
             ellipsoid((0, -0.01, -0.008), (0.095, 0.125, 0.004), "paper", ev=0.2, eh=0.2, nu=16, nv=10),
             ellipsoid((0, 0.135, -0.012), (0.042, 0.02, 0.008), "accent", ev=0.3, eh=0.3, nu=12, nv=8)]
    for y in (0.055, 0.0, -0.055):
        parts.append(ellipsoid((-0.02, y, -0.0125), (0.045, 0.006, 0.002), "accent_dark", ev=0.3, eh=0.3, nu=8, nv=6))
        parts.append(ellipsoid((0.058, y, -0.0125), (0.014, 0.014, 0.002), "accent_dark", ev=0.3, eh=0.3, nu=8, nv=6))
    return parts


def mesh_table(rest_abs):
    """name, bone, generator, {shape key: generator kwargs}"""
    T = []
    for o in SPEC["options"]["torso"]:
        T.append(("torso__" + o, "torso", lambda o=o, **k: gen_torso(o), {}))
    for o in SPEC["options"]["head"]:
        T.append(("head__" + o, "head_shape_id", lambda o=o, **k: gen_head(o), {}))
    for sd, sg in SIDES:
        T.append(("eye_" + sd, "eye_" + sd, lambda **k: gen_eye(), {}))
        T.append(("pupil_" + sd, "pupil_%s_id" % sd, gen_pupil, {"id_pupil_small": {"amax": 14.0}, "id_pupil_big": {"amax": 66.0}}))
        T.append(("lid_up_" + sd, "lid_up_" + sd, lambda **k: gen_lid(80, 300, 1.07), {}))
        T.append(("lid_low_" + sd, "lid_low_" + sd, lambda **k: gen_lid(-170, -50, 1.05), {}))
        for o, arched in (("straight", False), ("arched", True)):
            T.append(("brow__%s_%s" % (o, sd), "brow_" + sd, lambda arched=arched, **k: gen_brow(arched, **k),
                      {"id_brow_thick": {"thick": 0.03}}))
        for o in SPEC["options"]["mitts"]:
            T.append(("mitt__%s_%s" % (o, sd), "mitt_%s_fit_id" % sd, lambda sd=sd, o=o, **k: gen_mitt(sd, o, **k),
                      {"mitt_grip": {"pose": "grip"}, "mitt_point": {"pose": "point"}, "mitt_open": {"pose": "open"}}))
        for o in SPEC["options"]["shoes"]:
            T.append(("shoe__%s_%s" % (o, sd), "foot_" + sd, lambda o=o, **k: gen_shoe(o), {}))
    for o in ("button", "wedge", "long"):
        T.append(("nose__" + o, "nose_id", lambda o=o, **k: gen_nose(o), {}))
    T.append(("mouth", "mouth", gen_mouth, MOUTH_SHAPES))
    for o in ("one", "two", "buck"):
        T.append(("teeth__" + o, "teeth", lambda o=o, **k: gen_teeth(o), {}))
    for o in SPEC["options"]["belt_strap"]:
        T.append(("belt__" + o, "belt_id", lambda o=o, **k: gen_belt(o), {}))
    for o in SPEC["options"]["belt_buckle"]:
        T.append(("buckle__" + o, "socket_buckle", lambda o=o, **k: gen_buckle(o), {}))
    for o in SPEC["options"]["headwear"]:
        if o == "bare":
            continue
        T.append(("headwear__" + o, "socket_headwear", lambda o=o, **k: gen_headwear(o), {}))
    T.append(("hair__tuft", "socket_head_top", lambda **k: gen_hair(), {}))
    T.append(("acc__glasses", "socket_eye_l", lambda **k: gen_glasses(rest_abs), {}))
    T.append(("acc__moustache", "socket_lip", lambda **k: gen_moustache(), {}))
    T.append(("acc__badge", "socket_chest", lambda **k: gen_badge(), {}))
    T.append(("acc__satchel", "socket_hip_r", lambda **k: gen_satchel(), {}))
    T.append(("acc__mule_ears", "socket_head_top", lambda **k: gen_mule_ears(), {}))
    T.append(("acc__halo", "socket_head_top", lambda **k: gen_halo(), {}))
    return T


# --------------------------------------------------------------------------------------
# The rig: one armature datablock shared by every character
# --------------------------------------------------------------------------------------

def rest_tables():
    """Each bone's rest position, local to its parent and absolute: the default appearance."""
    r0 = resolve({})["bones"]
    local, absolute = {}, {}
    for n, p, k in BONES:
        local[n] = Vector(CTRL_REST[n]) if k == "ctrl" else Vector(r0[n]["pos"]) if n in r0 else Vector((0, 0, 0))
        absolute[n] = local[n] + (absolute[p] if p else Vector((0, 0, 0)))
    return local, absolute


def make_armature_data(rest_abs):
    arm = bpy.data.armatures.new("ToonKitRig")
    tmp = bpy.data.objects.new("_rig_tmp", arm)
    bpy.context.scene.collection.objects.link(tmp)
    bpy.context.view_layer.objects.active = tmp
    bpy.ops.object.mode_set(mode='EDIT')
    for n, p, k in BONES:
        eb = arm.edit_bones.new(n)
        eb.head = B(rest_abs[n])
        eb.tail = eb.head + Vector((0, 0, 0.1 if k == "ctrl" else 0.05))
        eb.align_roll(Vector((0, -1, 0)))
        if p:
            eb.parent = arm.edit_bones[p]
            eb.use_connect = False
        eb.use_deform = k != "ctrl"
        eb.inherit_scale = 'FULL'
    bpy.ops.object.mode_set(mode='OBJECT')
    want = Matrix(((1, 0, 0), (0, 0, -1), (0, 1, 0)))
    for bn in arm.bones:  # every bone's rest axes are the game's axes
        m = bn.matrix_local.to_3x3()
        assert all(abs(m[i][j] - want[i][j]) < 1e-5 for i in range(3) for j in range(3)), bn.name
    for title, kind in (("Performance", "perf"), ("Identity", "id"), ("Derived", "derived"), ("Controls", "ctrl")):
        coll = arm.collections.new(title)
        for n, p, k in BONES:
            if k == kind:
                coll.assign(arm.bones[n])
    arm.display_type = 'STICK'
    bpy.data.objects.remove(tmp)
    return arm


def widget(name, pts, edges):
    me = bpy.data.meshes.new(name)
    me.from_pydata(pts, edges, [])
    ob = bpy.data.objects.new(name, me)
    return ob


class Character:
    """One armature object on the shared rig plus every option mesh, skinned rigidly."""

    def __init__(self, tag, arm_data, rest_local, rest_abs, parent_coll, controls=True):
        self.tag = tag
        self.px = (tag + ".") if tag else ""
        self.rest_local, self.rest_abs = rest_local, rest_abs
        self.coll = bpy.data.collections.new(tag or "KIT")
        parent_coll.children.link(self.coll)
        self.arm = bpy.data.objects.new(self.px + "ToonKit", arm_data)
        self.coll.objects.link(self.arm)
        bpy.context.view_layer.update()  # gives the new object its pose
        self.meshes, self.mats, self.resolved, self.clipboard = {}, {}, None, None
        self.default_colors = dict(FIXED_COLORS)
        self.default_colors.update(resolve({})["colors"])
        self.default_colors["lids"] = self.default_colors["skin"]
        for name, bone, gen, keyspec in mesh_table(rest_abs):
            self.add_mesh(name, bone, gen, keyspec)
        for b_ in self.arm.pose.bones:
            b_.rotation_mode = 'QUATERNION' if KIND[b_.name] == "id" else 'XYZ'
        self.arm["teeth_rest_open"] = 0.0
        self.arm["teeth_h"] = 0.03
        self.arm["teeth_always"] = 0.0
        f = self.arm.pose.bones["ctrl_face"]
        for k, (lo, hi) in FACE_PROPS.items():
            f[k] = 0.0
            f.id_properties_ui(k).update(min=lo, max=hi, soft_min=lo, soft_max=hi)
        for sd, sg in SIDES:
            m = self.arm.pose.bones["ctrl_mitt_" + sd]
            for k, (lo, hi) in MITT_PROPS.items():
                m[k] = 0.0
                m.id_properties_ui(k).update(min=lo, max=hi, soft_min=lo, soft_max=hi)
        if controls:
            self.add_controls()

    # --- meshes and materials

    def material(self, name):
        if name not in self.mats:
            m = bpy.data.materials.new(self.px + name)
            try:
                m.use_nodes = True
            except Exception:
                pass
            m.use_backface_culling = name not in ("mouth", "iris", "lids", "headwear", "sheet")
            self.mats[name] = m
            self.set_color(name, self.default_colors.get(name, "#ff00ff"))
        return self.mats[name]

    def set_color(self, name, hx):
        m = self.mats.get(name)
        if m is None:
            return
        col = hex_linear(hx)
        m.diffuse_color = col
        bsdf = next((n for n in m.node_tree.nodes if n.type == 'BSDF_PRINCIPLED'), None)
        if bsdf is None:
            bsdf = m.node_tree.nodes.new("ShaderNodeBsdfPrincipled")
            outn = next((n for n in m.node_tree.nodes if n.type == 'OUTPUT_MATERIAL'), None) or m.node_tree.nodes.new("ShaderNodeOutputMaterial")
            m.node_tree.links.new(bsdf.outputs[0], outn.inputs[0])
        metal = name in ("buckle", "accent")
        bsdf.inputs["Base Color"].default_value = col
        bsdf.inputs["Roughness"].default_value = 0.4 if metal else 0.72
        bsdf.inputs["Metallic"].default_value = 0.5 if metal else 0.0

    def add_mesh(self, name, bone, gen, keyspec):
        parts = gen()
        verts, faces, mat_idx, smooth, vbone, mats = [], [], [], [], [], []
        for pt in parts:
            origin = Vector((0, 0, 0)) if pt["abs"] else self.rest_abs[pt["bone"] or bone]
            base = len(verts)
            for i, p in enumerate(pt["pts"]):
                verts.append(B(p + origin))
                vbone.append(pt["wts"][i] if pt["wts"] else (pt["bone"] or bone))
            if pt["mat"] not in mats:
                mats.append(pt["mat"])
            for fc in pt["faces"]:
                faces.append(tuple(base + i for i in fc))
                mat_idx.append(mats.index(pt["mat"]))
                smooth.append(pt["smooth"])
        me = bpy.data.meshes.new(self.px + name)
        me.from_pydata(verts, [], faces)
        for m in mats:
            me.materials.append(self.material(m))
        for poly, mi, sm in zip(me.polygons, mat_idx, smooth):
            poly.material_index = mi
            poly.use_smooth = sm
        bm = bmesh.new()
        bm.from_mesh(me)
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        bm.to_mesh(me)
        bm.free()
        me.update()
        # "m_": glTF nodes share one namespace, and a mesh named like a bone (mouth,
        # eye_l) makes Godot rename the bone.
        ob = bpy.data.objects.new(self.px + "m_" + name, me)
        self.coll.objects.link(ob)
        ob.parent = self.arm
        by_bone = {}
        for i, vb in enumerate(vbone):
            if isinstance(vb, str):
                by_bone.setdefault(vb, []).append(i)
            else:  # the glasses' bridge: shared between the two eye sockets
                for g, w in (("socket_eye_l", 1.0 - vb), ("socket_eye_r", vb)):
                    (ob.vertex_groups.get(g) or ob.vertex_groups.new(name=g)).add([i], w, 'REPLACE')
        for g, idx in by_bone.items():
            (ob.vertex_groups.get(g) or ob.vertex_groups.new(name=g)).add(idx, 1.0, 'REPLACE')
        mod = ob.modifiers.new("Armature", 'ARMATURE')
        mod.object = self.arm
        if keyspec:
            ob.shape_key_add(name="Basis")
            for kn, kw in keyspec.items():
                kb = ob.shape_key_add(name=kn)
                i = 0
                for pt, kpt in zip(parts, gen(**kw)):
                    origin = Vector((0, 0, 0)) if pt["abs"] else self.rest_abs[pt["bone"] or bone]
                    for p in kpt["pts"]:
                        kb.data[i].co = B(p + origin)
                        i += 1
                assert i == len(verts), name
        self.meshes[name] = ob
        return ob

    def add_clipboard(self):
        """The Foreman's clipboard in the left mitt, upside down. Bone-parented, so its
        mesh is written straight in the bone's (= the game's) axes."""
        me = bpy.data.meshes.new(self.px + "prop_clipboard")
        verts, faces, mats, mi = [], [], [], []
        for pt in gen_clipboard():
            base = len(verts)
            verts += [Vector(p) for p in pt["pts"]]
            if pt["mat"] not in mats:
                mats.append(pt["mat"])
            for fc in pt["faces"]:
                faces.append(tuple(base + i for i in fc))
                mi.append(mats.index(pt["mat"]))
        me.from_pydata(verts, [], faces)
        for m in mats:
            me.materials.append(self.material(m))
        for poly, i in zip(me.polygons, mi):
            poly.material_index = i
            poly.use_smooth = True
        ob = bpy.data.objects.new(self.px + "prop_clipboard", me)
        self.coll.objects.link(ob)
        ob.parent = self.arm
        ob.parent_type = 'BONE'
        ob.parent_bone = "socket_tool_l"
        ob.location = (0.0, -0.05 + 0.12, -0.03)  # -0.05: bone children hang off the tail
        ob.rotation_euler = (0, 0, pi)  # upside down
        ob.hide_render = True
        self.clipboard = ob
        return ob

    # --- animator controls (Blender only; baked before export)

    def driver(self, id_block, path, index, expr, variables):
        fc = id_block.driver_add(path, index) if index is not None else id_block.driver_add(path)
        d = fc.driver
        d.type = 'SCRIPTED'
        for vn, dp in variables.items():
            v = d.variables.new()
            v.name = vn
            v.type = 'SINGLE_PROP'
            v.targets[0].id = self.arm
            v.targets[0].data_path = dp
        d.expression = expr
        return fc

    def add_controls(self):
        pb, b = self.arm.pose.bones, SPEC["base"]
        for sd, sg in SIDES:
            p = pb["pupil_" + sd]
            c = p.constraints.new('DAMPED_TRACK')
            c.name = "Gaze target"
            c.target, c.subtarget, c.track_axis = self.arm, "ctrl_gaze", 'TRACK_NEGATIVE_Z'
            c = p.constraints.new('COPY_ROTATION')
            c.name = "Own offset"
            c.target, c.subtarget = self.arm, "ctrl_pupil_" + sd
            c.mix_mode, c.target_space, c.owner_space = 'AFTER', 'LOCAL', 'LOCAL'
            c = p.constraints.new('LIMIT_ROTATION')
            c.name = "Stay on the eyeball"
            c.owner_space = 'LOCAL'
            c.use_limit_x = c.use_limit_y = c.use_limit_z = True
            c.min_x, c.max_x = -radians(b["gaze_pitch"]), radians(b["gaze_pitch"])
            c.min_y, c.max_y = -radians(b["gaze_yaw"]), radians(b["gaze_yaw"])
            c.min_z = c.max_z = 0.0
            face = 'pose.bones["ctrl_face"]["%s"]'
            bl, sq, lo = radians(b["lid_blink"]), radians(b["lid_squint"]), radians(b["lid_low_squint"])
            self.driver(self.arm, 'pose.bones["lid_up_%s"].rotation_euler' % sd, 0,
                        "-min(%.5f, bl*%.5f + sq*%.5f)" % (bl, bl, sq), {"bl": face % ("blink_" + sd), "sq": face % ("squint_" + sd)})
            self.driver(self.arm, 'pose.bones["lid_low_%s"].rotation_euler' % sd, 0,
                        "sq*%.5f" % lo, {"sq": face % ("squint_" + sd)})
            for o in SPEC["options"]["mitts"]:
                kbs = self.meshes["mitt__%s_%s" % (o, sd)].data.shape_keys.key_blocks
                for kn, prop in MITT_KEYS.items():
                    self.driver(kbs[kn], "value", None, "v", {"v": 'pose.bones["ctrl_mitt_%s"]["%s"]' % (sd, prop)})
        self.driver(self.arm, 'pose.bones["teeth"].scale', 1,
                    "max(al, min(1.0, max(0.0, (ro + %.4f*op)/max(th, 0.001))))" % b["mouth_open"],
                    {"al": '["teeth_always"]', "ro": '["teeth_rest_open"]', "th": '["teeth_h"]',
                     "op": 'pose.bones["ctrl_face"]["mouth_open"]'})
        kbs = self.meshes["mouth"].data.shape_keys.key_blocks
        for kn, (prop, expr) in MOUTH_KEYS.items():
            self.driver(kbs[kn], "value", None, expr, {"v": 'pose.bones["ctrl_face"]["%s"]' % prop})
        circle = [(0.12 * cos(2 * pi * i / 16), 0.0, 0.12 * sin(2 * pi * i / 16)) for i in range(16)]
        w = bpy.data.objects.get("WGT_ring") or widget("WGT_ring", circle, [(i, (i + 1) % 16) for i in range(16)])
        for n in ("ctrl_gaze", "ctrl_pupil_l", "ctrl_pupil_r", "ctrl_face", "ctrl_mitt_l", "ctrl_mitt_r"):
            pb[n].custom_shape = w
            pb[n].custom_shape_scale_xyz = (3.0, 3.0, 3.0) if n == "ctrl_gaze" else (1.0, 1.0, 1.0)

    def strip_controls(self):
        """The export rig keeps only baked clips: no constraints, no drivers."""
        for p in self.arm.pose.bones:
            for c in list(p.constraints):
                p.constraints.remove(c)
        if self.arm.animation_data:
            for fc in list(self.arm.animation_data.drivers):
                self.arm.animation_data.drivers.remove(fc)
        for ob in self.meshes.values():
            sk = ob.data.shape_keys
            if sk and sk.animation_data:
                for fc in list(sk.animation_data.drivers):
                    sk.animation_data.drivers.remove(fc)

    # --- identity

    def apply(self, app, crew="#ffd91a", masked=False):
        """Puts a saved appearance on the rig: identity bones, visibility, identity
        shape keys and colours. Performance bones and controls are not touched."""
        R = resolve(app, masked)
        self.resolved = R
        pb = self.arm.pose.bones
        for n, t in R["bones"].items():
            pb[n].location = Vector(t["pos"]) - self.rest_local[n]
            pb[n].rotation_quaternion = q_euler(*t["rot"])
            pb[n].scale = t["scale"]
        for name, ob in self.meshes.items():
            ob.hide_render = ob.hide_viewport = name not in R["visible"]
        for mesh, kv in R["keys"].items():
            for k, v in kv.items():
                self.meshes[mesh].data.shape_keys.key_blocks[k].value = v
        for m, hx in R["colors"].items():
            self.set_color(m, hx)
        self.set_color("lids", R["colors"]["skin"])
        self.set_color("crew_stripe", crew)
        d = R["derived"]
        self.arm["teeth_rest_open"] = float(d["teeth_rest_open"])
        self.arm["teeth_h"] = float(max(d["teeth_h"], 0.001))
        self.arm["teeth_always"] = float(d["teeth_always"])
        return R

    def reset_performance(self):
        pb = self.arm.pose.bones
        for n, p, k in BONES:
            if k in ("perf", "ctrl", "derived"):
                pb[n].location = (0, 0, 0)
                pb[n].rotation_euler = (0, 0, 0)
                pb[n].scale = (1, 1, 1)
        for k in FACE_PROPS:
            pb["ctrl_face"][k] = 0.0
        for sd, sg in SIDES:
            for k in MITT_PROPS:
                pb["ctrl_mitt_" + sd][k] = 0.0

    def play(self, action):
        """Assigns a control action (or None) to this character's armature."""
        self.reset_performance()
        ad = self.arm.animation_data or self.arm.animation_data_create()
        ad.action = action
        if action is not None and len(action.slots):
            ad.action_slot = action.slots[0]


# --------------------------------------------------------------------------------------
# Control clips: keyed on the controls and performance bones only, as offsets from rest
# --------------------------------------------------------------------------------------

class Author:
    def __init__(self, ch):
        self.ch, self.arm, self.pb = ch, ch.arm, ch.arm.pose.bones
        self.clips = {}

    def begin(self, name, length, loop=False):
        if getattr(self, "name", None):
            self.end()
        self.ch.reset_performance()
        ad = self.arm.animation_data or self.arm.animation_data_create()
        ad.action = None
        self.name, self.length, self.loop = name, length, loop
        for n in PERF_BONES + ["ctrl_gaze", "ctrl_pupil_l", "ctrl_pupil_r"]:  # every channel exists in every clip
            self.k(n, 1, loc=(0, 0, 0), rot=(0, 0, 0), scale=(1, 1, 1))
        self.face(1, **{k: 0.0 for k in FACE_PROPS})
        for sd, sg in SIDES:
            self.mitt(sd, 1, **{k: 0.0 for k in MITT_PROPS})

    def k(self, bone, f, loc=None, rot=None, scale=None):
        p = self.pb[bone]
        if loc is not None:
            p.location = loc
            p.keyframe_insert("location", frame=f)
        if rot is not None:
            p.rotation_euler = [radians(a) for a in rot]
            p.keyframe_insert("rotation_euler", frame=f)
        if scale is not None:
            p.scale = (scale, scale, scale) if isinstance(scale, (int, float)) else scale
            p.keyframe_insert("scale", frame=f)

    def face(self, f, **props):
        p = self.pb["ctrl_face"]
        for k, v in props.items():
            p[k] = float(v)
            p.keyframe_insert('["%s"]' % k, frame=f)

    def mitt(self, sd, f, **props):
        p = self.pb["ctrl_mitt_" + sd]
        for k, v in props.items():
            p[k] = float(v)
            p.keyframe_insert('["%s"]' % k, frame=f)

    def end(self):
        act = self.arm.animation_data.action
        act.name = self.name + ".ctrl"
        act.use_fake_user = True
        self.arm.animation_data.action = None
        self.clips[self.name] = {"action": act, "length": self.length, "loop": self.loop}
        self.name = None
        self.ch.reset_performance()


def author_clips(ch):
    A = Author(ch)
    k, face, mitt = A.k, A.face, A.mitt

    # 1. Suspicious side-eye: pupils first, then one brow, then the head follows.
    A.begin("side_eye", 66)
    k("ctrl_gaze", 4, loc=(0, 0, 0))
    k("ctrl_gaze", 9, loc=(2.6, 0, 1.6))
    k("ctrl_gaze", 52, loc=(2.6, 0, 1.6))
    k("ctrl_gaze", 60, loc=(0, 0, 0))
    for f, up, tilt, dn, sq in ((14, 0, 0, 0, 0), (20, 0.034, 9, -0.008, 0.5), (54, 0.034, 9, -0.008, 0.5), (61, 0, 0, 0, 0)):
        k("brow_l", f, loc=(0, up, 0), rot=(0, 0, tilt))
        k("brow_r", f, loc=(0, dn, 0), rot=(0, 0, 0))
        face(f, squint_r=sq, squint_l=sq * 0.3)
    for f, yaw, roll in ((24, 0, 0), (36, -22, 4), (52, -22, 4), (63, 0, 0)):
        k("head", f, rot=(0, yaw, roll))
        k("torso", f + 2 if f < 60 else f, rot=(0, yaw * 0.22, 0))

    # 2. Caught stealing: the body freezes, mitts drift apart, the jaw drops.
    A.begin("caught", 80)
    for f in (8, 14):  # reaching for it
        k("mitt_l", f, loc=(0.1, 0.2, -0.42))
        k("mitt_r", f, loc=(-0.1, 0.2, -0.42))
        k("torso", f, rot=(-10, 0, 0), scale=(1, 1, 1))
        k("head", f, loc=(0, -0.02, -0.07), rot=(-9, 0, 0))
        k("ctrl_gaze", f, loc=(0, -1.3, 2.0))
        mitt("l", f, grip=1.0, open=0.0)
        mitt("r", f, grip=1.0, open=0.0)
        face(f, mouth_open=0.0)
        for b_ in ("brow_l", "brow_r"):
            k(b_, f, loc=(0, 0, 0))
        for e in ("eye_l", "eye_r"):
            k(e, f, scale=1.0)
    k("torso", 17, rot=(3, 0, 0), scale=(0.97, 1.06, 0.97))  # the jolt
    k("head", 17, loc=(0, 0.035, 0), rot=(0, 0, 0))
    k("ctrl_gaze", 17, loc=(0, 0, 0))
    for f in (20, 66):  # frozen: nothing on the torso, head or feet changes between these
        k("torso", f, rot=(2, 0, 0), scale=(1, 1, 1))
        k("head", f, loc=(0, 0.01, 0), rot=(0, 0, 0))
        k("ctrl_gaze", f, loc=(0, 0, 0))
        k("foot_l", f, loc=(0, 0, 0))
        k("foot_r", f, loc=(0, 0, 0))
    for e in ("eye_l", "eye_r"):
        k(e, 18, scale=1.2)
        k(e, 24, scale=1.1)
        k(e, 66, scale=1.1)
        k(e, 74, scale=1.0)
    for b_ in ("brow_l", "brow_r"):
        k(b_, 18, loc=(0, 0.036, 0))
        k(b_, 66, loc=(0, 0.036, 0))
        k(b_, 74, loc=(0, 0, 0))
    k("mitt_l", 20, loc=(0.1, 0.2, -0.42))
    k("mitt_r", 20, loc=(-0.1, 0.2, -0.42))
    k("mitt_l", 62, loc=(-0.14, 0.34, -0.12))  # drifting apart, slowly
    k("mitt_r", 62, loc=(0.14, 0.3, -0.12))
    k("mitt_l", 66, loc=(-0.15, 0.345, -0.12))
    k("mitt_r", 66, loc=(0.15, 0.305, -0.12))
    for sd in ("l", "r"):
        mitt(sd, 20, grip=1.0, open=0.0)
        mitt(sd, 30, grip=0.0, open=1.0)
        mitt(sd, 66, grip=0.0, open=1.0)
        mitt(sd, 76, grip=0.0, open=0.0)
    face(18, mouth_open=0.0)
    face(38, mouth_open=1.0)
    face(66, mouth_open=1.0)
    face(76, mouth_open=0.0)
    for n in ("torso", "head", "mitt_l", "mitt_r"):
        k(n, 79, loc=(0, 0, 0), rot=(0, 0, 0), scale=(1, 1, 1))

    # 3. Fake confidence: points firmly, glances at the upside-down clipboard, then
    # quietly points the other way. The clipboard rides the left mitt's tool socket.
    A.begin("fake_confidence", 124)
    for f in (1, 112):
        mitt("l", f, grip=1.0)
    k("mitt_l", 6, loc=(0.04, 0.1, -0.26))
    k("mitt_l", 42, loc=(0.04, 0.1, -0.26))
    k("mitt_r", 4, loc=(0, 0, 0), rot=(0, 0, 0))
    k("mitt_r", 11, loc=(0.26, 0.56, -0.34), rot=(0, -55, 0))  # overshoot
    k("mitt_r", 15, loc=(0.22, 0.52, -0.3), rot=(0, -50, 0))
    k("mitt_r", 74, loc=(0.22, 0.52, -0.3), rot=(0, -50, 0))
    mitt("r", 5, point=0.0)
    mitt("r", 10, point=1.0)
    mitt("r", 112, point=1.0)
    mitt("r", 120, point=0.0)
    k("torso", 6, rot=(0, 0, 0), scale=(1, 1, 1))
    k("torso", 13, rot=(4, -6, 0), scale=(1.03, 1.04, 1.03))
    k("torso", 62, rot=(4, -6, 0), scale=(1.03, 1.04, 1.03))
    k("torso", 72, rot=(0, 0, 0), scale=(1, 1, 1))
    k("head", 6, rot=(0, 0, 0))
    k("head", 13, rot=(7, -8, 0))
    k("head", 44, rot=(7, -8, 0))
    face(6, mouth_smile=0.0)
    face(13, mouth_smile=0.7)
    face(58, mouth_smile=0.7)
    for b_ in ("brow_l", "brow_r"):
        k(b_, 6, loc=(0, 0, 0))
        k(b_, 13, loc=(0, -0.01, 0))
        k(b_, 58, loc=(0, -0.01, 0))
        k(b_, 64, loc=(0, 0.026, 0))
        k(b_, 108, loc=(0, 0.02, 0))
        k(b_, 118, loc=(0, 0, 0))
    k("ctrl_gaze", 40, loc=(0, 0, 0))  # the glance: pupils lead again
    k("ctrl_gaze", 45, loc=(-1.7, -2.2, 2.2))
    k("ctrl_gaze", 68, loc=(-1.7, -2.2, 2.2))
    k("head", 54, rot=(-11, 13, 0))
    k("head", 68, rot=(-11, 13, 0))
    k("mitt_l", 54, loc=(0.12, 0.28, -0.36))
    k("mitt_l", 76, loc=(0.12, 0.28, -0.36))
    for f, v in ((55, 0), (58, 1), (61, 0), (63, 0), (66, 1), (69, 0)):  # a double blink
        face(f, blink_l=v, blink_r=v)
    face(64, mouth_smile=0.0, mouth_skew=0.0)
    face(70, mouth_skew=0.7)
    face(110, mouth_skew=0.7)
    face(118, mouth_skew=0.0)
    k("ctrl_gaze", 75, loc=(1.6, 1.3, 1.4))  # looking anywhere else
    k("ctrl_gaze", 110, loc=(1.6, 1.3, 1.4))
    k("ctrl_gaze", 119, loc=(0, 0, 0))
    k("head", 78, rot=(4, -7, 0))
    k("head", 110, rot=(4, -7, 0))
    k("head", 120, rot=(0, 0, 0))
    k("mitt_r", 88, loc=(-0.2, 0.4, -0.52), rot=(0, 12, 0))  # quietly, the other way
    k("mitt_r", 102, loc=(-0.6, 0.22, -0.5), rot=(0, 78, 0))
    k("mitt_r", 112, loc=(-0.6, 0.22, -0.5), rot=(0, 78, 0))
    k("mitt_r", 118, loc=(-0.12, 0.16, -0.46), rot=(0, 30, 0))  # swings out round the body, not through it
    k("mitt_r", 123, loc=(0, 0, 0), rot=(0, 0, 0))
    k("mitt_l", 96, loc=(-0.04, 0.0, 0.2))  # and the clipboard goes behind the back
    k("mitt_l", 112, loc=(-0.04, 0.0, 0.2))
    k("mitt_l", 122, loc=(0, 0, 0))

    # Reusable basics.
    A.begin("idle", 60, loop=True)
    for i in range(0, 61, 5):
        f, t = 1 + i, i / 60.0
        bq = sin(t * 2 * pi)
        k("torso", f, scale=(1 - bq * 0.02, 1 + bq * 0.03, 1 - bq * 0.02))
        k("head", f, loc=(0, bq * 0.015, 0))
        k("mitt_l", f, loc=(0, bq * 0.02, sin(t * 2 * pi + 1.0) * 0.03))
        k("mitt_r", f, loc=(0, -bq * 0.02, -sin(t * 2 * pi + 1.0) * 0.03))
    for f, v in ((38, 0), (41, 1), (44, 0)):
        face(f, blink_l=v, blink_r=v)

    A.begin("walk", 20, loop=True)  # the game's walk cycle (ToonBody.pose_targets), as offsets
    for i in range(0, 21, 2):
        f, sv = 1 + i, sin(i / 20.0 * 2 * pi)
        bob = 0.05 * abs(sv)
        k("torso", f, loc=(0, bob, 0), rot=(degrees(-0.12), 0, degrees(sv * 0.05)))
        k("head", f, loc=(0, bob, -0.072))
        k("foot_l", f, loc=(0, max(0.0, sv) * 0.1, -sv * 0.2))
        k("foot_r", f, loc=(0, max(0.0, -sv) * 0.1, sv * 0.2))
        k("mitt_l", f, loc=(0.02, 0, sv * 0.2))
        k("mitt_r", f, loc=(-0.02, 0, -sv * 0.2))

    A.begin("blink", 8)
    for f, v in ((1, 0), (3, 1), (4, 1), (8, 0)):
        face(f, blink_l=v, blink_r=v)

    A.begin("nervous", 40, loop=True)  # the Blinker's wringing mitts and darting eyes
    for i in range(0, 41, 4):
        f, t = 1 + i, i / 40.0 * 2 * pi
        k("mitt_l", f, loc=(0.36 + 0.03 * sin(2 * t), 0.14 + 0.03 * cos(2 * t), -0.5))
        k("mitt_r", f, loc=(-0.36 + 0.03 * sin(2 * t), 0.14 - 0.03 * cos(2 * t), -0.5))
        k("head", f, loc=(0, 0.012 * sin(4 * t), 0), rot=(-3, 0, 3 * sin(2 * t)))
        k("torso", f, rot=(-5, 0, 0), scale=(1, 1 + 0.015 * sin(4 * t), 1))
    for f, x in ((1, 0), (6, 1.3), (16, 1.3), (21, -1.3), (33, -1.3), (41, 0)):
        k("ctrl_gaze", f, loc=(x, 0, 0))
    for sd in ("l", "r"):
        mitt(sd, 2, grip=0.6)
    A.end()
    return A.clips


# --------------------------------------------------------------------------------------
# Bake: play each control clip and record only what the game can drive
# --------------------------------------------------------------------------------------

def bake(ch, clips):
    sc, arm, data = bpy.context.scene, ch.arm, {}
    for name, c in clips.items():
        ch.play(c["action"])
        frames, prev = [], {}
        for f in range(1, c["length"] + (2 if c["loop"] else 1)):  # a loop's last frame equals its first
            sc.frame_set(f)
            ev = arm.evaluated_get(bpy.context.evaluated_depsgraph_get())
            fr = {"bones": {}, "keys": {}}
            for n in PERF_BONES:
                p = ev.pose.bones[n]
                rest = p.parent.bone.matrix_local.inverted() @ p.bone.matrix_local
                loc, rot, scl = (rest.inverted() @ (p.parent.matrix.inverted() @ p.matrix)).decompose()
                if n in prev and rot.dot(prev[n]) < 0.0:
                    rot.negate()
                prev[n] = rot.copy()
                fr["bones"][n] = (loc.copy(), rot.copy(), scl.copy())
            face = ev.pose.bones["ctrl_face"]
            for kn, (prop, expr) in MOUTH_KEYS.items():
                fr["keys"][("mouth", kn)] = float(eval(expr, {"max": max, "min": min, "v": face[prop]}))
            for sd, sg in SIDES:
                m = ev.pose.bones["ctrl_mitt_" + sd]
                for kn, prop in MITT_KEYS.items():
                    fr["keys"][(sd, kn)] = float(m[prop])
            frames.append(fr)
        data[name] = frames
    ch.play(None)
    sc.frame_set(1)
    return data


def write_baked(ch, data):
    """Baked clips become same-named NLA tracks on the armature and on each animated
    shape-key block; the glTF exporter merges same-named tracks into one animation."""
    arm = ch.arm
    ch.strip_controls()
    pb = arm.pose.bones
    for p in pb:
        p.rotation_mode = 'QUATERNION'
    mitts = {sd: [ch.meshes["mitt__%s_%s" % (o, sd)].data.shape_keys for o in SPEC["options"]["mitts"]] for sd, _ in SIDES}
    mouth = ch.meshes["mouth"].data.shape_keys
    blocks = [arm, mouth] + mitts["l"] + mitts["r"]
    for idb in blocks:
        (idb.animation_data or idb.animation_data_create()).action = None
    for name, frames in data.items():
        for i, fr in enumerate(frames):
            f = i + 1
            for n, (loc, rot, scl) in fr["bones"].items():
                p = pb[n]
                p.location, p.rotation_quaternion, p.scale = loc, rot, scl
                p.keyframe_insert("location", frame=f)
                p.keyframe_insert("rotation_quaternion", frame=f)
                p.keyframe_insert("scale", frame=f)
            for (who, kn), v in fr["keys"].items():
                for sk in ([mouth] if who == "mouth" else mitts[who]):
                    sk.key_blocks[kn].value = v
                    sk.key_blocks[kn].keyframe_insert("value", frame=f)
        for idb in blocks:
            ad = idb.animation_data
            act = ad.action
            act.name = name if idb is arm else "%s.%s" % (name, idb.name)
            tr = ad.nla_tracks.new()
            tr.name = name
            tr.strips.new(name, 1, act)
            tr.mute = True
            ad.action = None
    for n in PERF_BONES:
        pb[n].location, pb[n].rotation_quaternion, pb[n].scale = (0, 0, 0), (1, 0, 0, 0), (1, 1, 1)
    for sk in [mouth] + mitts["l"] + mitts["r"]:
        for kb in sk.key_blocks:
            kb.value = 0.0


def gltf_export(path, objs, active, anims):
    for o in bpy.context.view_layer.objects:
        o.select_set(False)
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = active
    want = dict(filepath=path, export_format='GLB', use_selection=True, export_yup=True, export_apply=False,
                export_skins=True, export_def_bones=True, export_morph=True, export_morph_normal=True,
                export_animations=anims, export_animation_mode='NLA_TRACKS', export_force_sampling=True,
                export_optimize_animation_size=False, export_anim_slide_to_zero=True,
                export_rest_position_armature=True, export_extras=False, export_cameras=False, export_lights=False,
                export_nla_strips=True)
    known = set(bpy.ops.export_scene.gltf.get_rna_type().properties.keys())
    os.makedirs(os.path.dirname(path), exist_ok=True)
    bpy.ops.export_scene.gltf(**{k: v for k, v in want.items() if k in known})


def glb_read(path):
    with open(path, "rb") as fh:
        raw = fh.read()
    n = struct.unpack_from("<I", raw, 12)[0]
    return json.loads(raw[20:20 + n].decode("utf-8")), raw[20 + n:]


def glb_write(path, j, rest):
    js = json.dumps(j, separators=(",", ":")).encode("utf-8")
    js += b" " * ((4 - len(js) % 4) % 4)
    with open(path, "wb") as fh:
        fh.write(struct.pack("<III", 0x46546C67, 2, 12 + 8 + len(js) + len(rest)))
        fh.write(struct.pack("<II", len(js), 0x4E4F534A))
        fh.write(js)
        fh.write(rest)


def strip_identity_tracks(path):
    """Clips may only move performance bones and animated shape keys: the exporter
    samples every bone, so identity, socket and derived tracks are removed here."""
    j, rest = glb_read(path)
    names = [n.get("name", "") for n in j["nodes"]]
    removed = 0
    for a in j.get("animations", []):
        keep, samplers = [], []
        for c in a["channels"]:
            if c["target"]["path"] == "weights" or names[c["target"]["node"]] in PERF_BONES:
                samplers.append(a["samplers"][c["sampler"]])
                c["sampler"] = len(samplers) - 1
                keep.append(c)
            else:
                removed += 1
        a["channels"], a["samplers"] = keep, samplers
    glb_write(path, j, rest)
    return j, removed


def write_spec_gd(clips):
    data = dict(SPEC)
    data["bones"] = {"performance": PERF_BONES, "derived": ["teeth"],
                     "identity": [n for n, p, k in BONES if k == "id"]}
    data["shape_keys"] = {"mouth": list(MOUTH_KEYS), "mitt": list(MITT_KEYS)}
    data["clips"] = {n: {"frames": c["length"], "loop": c["loop"]} for n, c in clips.items()}
    data["fixed_colors"] = FIXED_COLORS
    data["derived_colors"] = {k: list(v) for k, v in DERIVED_COLORS.items()}
    body = json.dumps(data, indent="\t")
    with open(SPEC_GD, "w", encoding="utf-8", newline="\n") as fh:
        fh.write("class_name ToonKitSpec\nextends RefCounted\n"
                 "## The toon character kit's data (option ids, slider bounds, colours, bone and\n"
                 "## clip names). GENERATED by tools/blender/build_toon_kit.py together with\n"
                 "## assets/models/shared/char_toon_kit.glb: change it there, not here.\n\n"
                 "const DATA := " + body + "\n")


# --------------------------------------------------------------------------------------
# Checks actually run on the built rig (written to checks_blender.json)
# --------------------------------------------------------------------------------------
CHECKS = []


def check(name, ok, detail):
    CHECKS.append({"check": name, "ok": bool(ok), "detail": detail})
    print("[check] %s %s: %s" % ("PASS" if ok else "FAIL", name, detail))


def eval_pts(ch, name, dg=None):
    """A visible mesh's deformed vertices in the character's own game space."""
    import numpy as np
    dg = dg or bpy.context.evaluated_depsgraph_get()
    ev = ch.meshes[name].evaluated_get(dg)
    me = ev.to_mesh()
    inv = ch.arm.matrix_world.inverted() @ ev.matrix_world
    pts = np.array([G(inv @ v.co) for v in me.vertices])
    ev.to_mesh_clear()
    return pts


def refresh(frame=None):
    sc = bpy.context.scene
    sc.frame_set(sc.frame_current if frame is None else frame)
    bpy.context.view_layer.update()


def head_implicit(R, pts):
    """> 1 outside the head's surface, < 1 inside (points in the character's space, head at rest)."""
    import numpy as np
    d = R["derived"]
    rx, ry, rz = d["head_r"]
    p = pts - np.array([0.0, d["head_y"], 0.0])
    v = np.clip(p[:, 1] / ry, -0.999, 0.999)
    k = 1.0 - d["taper"] * v
    return np.sqrt((p[:, 0] / (rx * k)) ** 2 + (p[:, 1] / ry) ** 2 + (p[:, 2] / (rz * k)) ** 2)


def check_rest(kit):
    import numpy as np
    dg = bpy.context.evaluated_depsgraph_get()
    head, torso = eval_pts(kit, "head__round", dg), eval_pts(kit, "torso__round_bean", dg)
    belt, nose = eval_pts(kit, "belt__plain", dg), eval_pts(kit, "nose__button", dg)
    ml, sh = eval_pts(kit, "mitt__round_l", dg), eval_pts(kit, "shoe__stubby_boot_l", dg)
    check("height matches the game's body (head top 1.75 m)", abs(head[:, 1].max() - 1.75) < 0.005,
          "head top %.3f, torso %.3f..%.3f" % (head[:, 1].max(), torso[:, 1].min(), torso[:, 1].max()))
    check("belt sits where ToonBody puts it (y 0.63)", abs(belt[:, 1].mean() - 0.63) < 0.005, "belt centre y %.3f" % belt[:, 1].mean())
    check("faces -Z like the game (nose and eyes in front)", nose[:, 2].min() < head[:, 2].min() and eval_pts(kit, "eye_l", dg)[:, 2].mean() < -0.2,
          "nose tip z %.3f, head front z %.3f" % (nose[:, 2].min(), head[:, 2].min()))
    check("left mitt is on -X, feet on the floor", ml[:, 0].mean() < -0.45 and abs(sh[:, 1].min()) < 0.004,
          "mitt_l x %.3f, shoe bottom y %.4f" % (ml[:, 0].mean(), sh[:, 1].min()))
    bad = []
    for name, ob in kit.meshes.items():
        for v in ob.data.vertices:
            ws = [g.weight for g in v.groups if g.weight > 1e-6]
            if name == "acc__glasses":
                if abs(sum(ws) - 1.0) > 1e-5:
                    bad.append(name)
                    break
            elif len(ws) != 1 or abs(ws[0] - 1.0) > 1e-6:
                bad.append(name)
                break
    check("every part is rigid: one bone at full weight per vertex", not bad,
          "%d meshes, %d vertices; only the glasses' bridge is shared between two sockets%s"
          % (len(kit.meshes), sum(len(o.data.vertices) for o in kit.meshes.values()), (" FAILED: %s" % bad) if bad else ""))


def min_gap(a, b):
    import numpy as np
    d = a[:, None, :] - b[None, ::3, :]
    return float(np.sqrt((d * d).sum(axis=2)).min())


def check_gaps(chars, clips, beats):
    worst = {}
    for ch in chars:
        o = ch.resolved["appearance"]["options"]
        torso = "torso__" + o["torso"]
        parts = ["mitt__%s_%s" % (o["mitts"], sd) for sd, _ in SIDES] + ["shoe__%s_%s" % (o["shoes"], sd) for sd, _ in SIDES]
        for clip in ["rest"] + beats:
            ch.play(None if clip == "rest" else clips[clip]["action"])
            for f in ([1] if clip == "rest" else range(1, clips[clip]["length"] + 1, 4)):
                refresh(f)
                dg = bpy.context.evaluated_depsgraph_get()
                tp = eval_pts(ch, torso, dg)
                for pn in parts:
                    g = min_gap(eval_pts(ch, pn, dg), tp)
                    key = (ch.tag, pn.split("__")[0])
                    if g < worst.get(key, (9, ""))[0]:
                        worst[key] = (g, "%s f%d" % (clip, f))
        ch.play(None)
    refresh(1)
    lo = min(worst.values())
    check("mitts and shoes stay detached from the torso in every beat", lo[0] > 0.01,
          "smallest gap %.3f m (%s); per character: %s" % (lo[0], lo[1], ", ".join(
              "%s %s %.3f" % (k[0], k[1], v[0]) for k, v in sorted(worst.items()))))


def check_pupils(chars):
    import numpy as np
    b, worst_r, worst_in, worst_ang = SPEC["base"], 0.0, 9.0, 0.0
    for ch in chars:
        ch.play(None)
        g = ch.arm.pose.bones["ctrl_gaze"]
        for tx, ty in ((60, 0), (-60, 0), (0, 60), (0, -60), (60, 60), (-60, -60), (0, 0)):
            g.location = (tx, ty, 0.0)
            refresh()
            dg = bpy.context.evaluated_depsgraph_get()
            ev = ch.arm.evaluated_get(dg)
            for i, (sd, sg) in enumerate(SIDES):
                pm, em = ev.pose.bones["pupil_%s_id" % sd].matrix, ev.pose.bones["eye_" + sd].matrix
                centre = np.array(G(em.translation))
                pts = eval_pts(ch, "pupil_" + sd, dg)
                r = ch.resolved["derived"]["eye_r"][i]
                dist = np.sqrt(((pts - centre) ** 2).sum(axis=1))
                worst_r = max(worst_r, float(np.abs(dist / r - 1.035).max()))
                assert dist.min() / r > 1.0, "pupil sank into the eyeball"
                fwd = G(pm.to_3x3() @ Vector((0, 0, -1))).normalized()  # the cap's own forward
                worst_ang = max(worst_ang, degrees(Vector((0, 0, -1)).angle(fwd)))
                tip = centre + np.array(fwd) * r * 1.035
                worst_in = min(worst_in, float(head_implicit(ch.resolved, tip[None, :])[0]))
        g.location = (0, 0, 0)
    refresh()
    lim = sqrt(b["gaze_yaw"] ** 2 + b["gaze_pitch"] ** 2) + 20.0
    check("pupils cannot slide off the eyeball", worst_r < 0.03 and worst_ang < lim and worst_in > 1.0,
          "gaze target thrown 60 m to each side on %d characters: cap stays within %.2f%% of the ball's radius, "
          "turns at most %.0f deg from straight ahead (limit %.0f), and its centre stays outside the head (%.2f > 1)"
          % (len(chars), worst_r * 100, worst_ang, lim, worst_in))


def snapshot(ch):
    import numpy as np
    dg = bpy.context.evaluated_depsgraph_get()
    return {n: eval_pts(ch, n, dg) for n, ob in ch.meshes.items() if not ob.hide_viewport}


def check_neutral(chars, clips, beats):
    import numpy as np
    worst, moved = 0.0, 9.0
    for ch in chars:
        ch.play(None)
        refresh(1)
        before = snapshot(ch)
        for clip in beats:
            ch.play(clips[clip]["action"])
            refresh(clips[clip]["length"] // 2)
            mid = snapshot(ch)
            moved = min(moved, max(float(np.abs(mid[n] - before[n]).max()) for n in before))
            ch.play(None)
            refresh(1)
            after = snapshot(ch)
            worst = max(worst, max(float(np.abs(after[n] - before[n]).max()) for n in before))
    check("neutralising a performance restores the saved resting face", worst < 1e-5 and moved > 0.02,
          "after each beat, clearing the performance layer leaves every vertex within %.1e m of the saved "
          "face (mid-beat they had moved at least %.3f m)" % (worst, moved))


def check_mouth(probe):
    import numpy as np
    cases = {
        "narrowest head, widest mouth": {"options": {"head": "egg", "mouth_shape": "oval", "teeth": "one"},
                                         "sliders": {"head_width": 0.85, "head_size": 0.75, "mouth_width": 1.6}},
        "narrowest head, low mouth": {"options": {"head": "egg", "mouth_shape": "line", "teeth": "two"},
                                      "sliders": {"head_width": 0.85, "head_size": 0.75, "mouth_width": 0.4, "mouth_height": -0.7}},
        "widest head, widest mouth": {"options": {"head": "wide", "mouth_shape": "oval", "teeth": "buck"},
                                      "sliders": {"head_width": 1.2, "head_size": 1.25, "mouth_width": 1.6}},
        "widest head, narrow mouth": {"options": {"head": "wide", "mouth_shape": "pout", "teeth": "one"},
                                      "sliders": {"head_width": 1.2, "head_size": 1.25, "mouth_width": 0.4, "mouth_height": -0.15}},
    }
    ok, notes, tooth_move = True, [], 0.0
    face = probe.arm.pose.bones["ctrl_face"]
    for label, app in cases.items():
        R = probe.apply(app)
        d = R["derived"]
        face["mouth_open"] = 0.0
        refresh()
        tname = [v for v in R["visible"] if v.startswith("teeth__")][0]
        t0 = eval_pts(probe, tname)
        face["mouth_open"] = 1.0
        refresh()
        m, t1 = eval_pts(probe, "mouth"), eval_pts(probe, tname)
        g = head_implicit(R, m)
        rx, ry, rz = d["head_r"]
        chin = (m[:, 1].min() - d["head_y"]) / ry
        width = np.abs(m[:, 0]).max() / rx
        tooth_move = max(tooth_move, float(np.abs(t1[:, 1].max() - t0[:, 1].max())), float(np.abs(t1[:, 0].mean() - t0[:, 0].mean())))
        inside_cavity = t1[:, 1].min() >= m[:, 1].min() - 0.002
        good = g.min() > 0.97 and g.max() < 1.12 and chin > -0.97 and width < 0.9 and inside_cavity
        ok = ok and good
        notes.append("%s: surface fit %.2f..%.2f, chin at %.2f, width %.0f%% of the head, tooth %s"
                     % (label, g.min(), g.max(), chin, width * 100, "inside the mouth" if inside_cavity else "OUTSIDE"))
    face["mouth_open"] = 0.0
    check("the mouth opens fully on the narrowest and the widest face", ok, "; ".join(notes))
    check("upper teeth stay fixed while the mouth opens", tooth_move < 1e-5, "tooth root moved %.1e m between closed and fully open" % tooth_move)


def check_hat(probe):
    import numpy as np
    worst_out, eye_over, notes, ok = 0.0, 0.0, [], True
    cases = [("cap pulled low", 1.0, "parcel_cap"), ("cap tipped back", -0.3, "parcel_cap"), ("beanie", 0.4, "beanie")]
    cases += [(h.replace("_", " "), 1.0, h) for h, d in SPEC["options"]["headwear"].items() if d.get("award")]
    domes = {"parcel_cap": 1.07, "beanie": 1.08, "ghost_hood": 1.09}
    for label, tilt, hat in cases:
        app = {"options": {"head": "wide", "headwear": hat, "brows": "straight"},
               "sliders": {"head_width": 1.2, "head_size": 1.25, "eye_size": 0.12, "eye_bulge": 1.0, "eye_height": 0.5,
                           "headwear_tilt": tilt}}
        R = probe.apply(app)
        refresh()
        dg = bpy.context.evaluated_depsgraph_get()
        ev = probe.arm.evaluated_get(dg)
        pbn = ev.pose.bones["socket_headwear"]
        back = (pbn.matrix @ pbn.bone.matrix_local.inverted()).inverted()  # posed -> the cap's build space
        centre = probe.rest_abs["socket_headwear"]
        rim = SPEC["options"]["headwear"][hat]["rim"] * 0.3
        Rd = 0.3 * domes.get(hat, 0.0)
        for name in ["head__wide", "eye_l", "eye_r"]:
            pts = eval_pts(probe, name, dg)
            q = np.array([G(back @ B(p)) - centre for p in pts])
            above = q[q[:, 1] >= rim]
            if name.startswith("eye"):
                eye_over = max(eye_over, float(len(above)))
            elif len(above) and hat in domes:  # the other award hats are not domes: only their rim is checked
                worst_out = max(worst_out, float(np.sqrt((above ** 2).sum(axis=1)).max() - Rd))
        hidden = [n for n in ("brow__straight_l", "brow__straight_r") if n not in R["visible"]]
        notes.append("%s: hat tips to %.0f deg and rides %.2f higher, brows hidden %d" % (label, R["derived"]["hat_tilt"], R["derived"]["hat_raise"], len(hidden)))
    ok = worst_out < 0.0005 and eye_over == 0
    check("the widest head fits under the cap, and the biggest eyes stay below its rim", ok,
          "head 1.25 x wide 1.2, eyes 0.12 m at full bulge: head pokes %.4f m through the crown, %d eye vertices above the rim; %s"
          % (max(worst_out, 0.0), int(eye_over), "; ".join(notes)))


def check_grip(probe):
    import numpy as np
    probe.apply({"options": {"mitts": "oversized"}})
    m = probe.arm.pose.bones["ctrl_mitt_r"]
    m["grip"] = 1.0
    refresh()
    dg = bpy.context.evaluated_depsgraph_get()
    ev = probe.arm.evaluated_get(dg)
    sock = np.array(G(ev.pose.bones["socket_tool_r"].matrix.translation))
    pts = eval_pts(probe, "mitt__oversized_r", dg)
    near = pts[np.sqrt((pts[:, 0] - sock[0]) ** 2 + (pts[:, 1] - sock[1]) ** 2) < 0.06]
    front = near[:, 2].min()
    zs = np.linspace(sock[2] + 0.12, sock[2] - 0.12, 25)  # the guard's torch: 0.24 m, centred on the socket
    out = float((zs < front).mean())
    centre = pts.mean(axis=0)
    inside = sock[2] > front and abs(sock[0] - centre[0]) < 0.05
    m["grip"] = 0.0
    check("an oversized mitt still shows the tool it grips", out >= 0.3 and inside,
          "a 0.24 m tool on socket_tool_r: grip point inside the fist, %.0f%% of its length clear of the mitt's front" % (out * 100))


def check_mask(probe):
    import numpy as np
    app = {"options": {"head": "egg", "headwear": "parcel_cap", "accessories": ["glasses", "moustache", "mule_ears", "halo"]},
           "sliders": {"eye_size": 0.12, "eye_bulge": 1.0, "eye_asymmetry": 1.0, "eye_spacing": 0.6}}
    R = probe.apply(app)
    refresh()
    dg = bpy.context.evaluated_depsgraph_get()
    eyes = np.concatenate([eval_pts(probe, "eye_l", dg), eval_pts(probe, "eye_r", dg)])
    t = R["bones"]["socket_mask"]
    centre = np.array([0.0, R["derived"]["head_y"], 0.0]) + np.array(t["pos"])
    notes, need = [], False
    folder = os.path.join(REPO, "assets", "models", "shared")
    for mid in ("mask_plain", "mask_fox", "mask_skull", "mask_crown"):
        path = os.path.join(folder, mid + ".glb")
        if not os.path.exists(path) or os.path.getsize(path) < 2000:
            notes.append(mid + ": no model here (Git LFS pointer)")
            continue
        before = set(bpy.data.objects)
        bpy.ops.import_scene.gltf(filepath=path)
        new = [o for o in bpy.data.objects if o not in before]
        pts = np.array([G(o.matrix_world @ v.co) for o in new if o.type == 'MESH' for v in o.data.vertices])
        for o in new:
            bpy.data.objects.remove(o)
        size = pts.max(axis=0) - pts.min(axis=0)
        half = size * (0.72 / size[0]) * t["scale"][0] / 2.0  # MaskModels.WIDTH, then the socket's scale
        over = np.abs(eyes - centre) - half
        poke = float(np.maximum(over, 0.0).max())
        need = need or poke > 0.0
        notes.append("%s %.2f x %.2f x %.2f m: eyes poke %.3f m out" % (mid, half[0] * 2, half[1] * 2, half[2] * 2, poke))
    Rm = probe.apply(app, masked=True)
    facey = [v for v in Rm["visible"] if v.split("__")[0] in ("eye_l", "eye_r", "pupil_l", "pupil_r", "lid_up_l", "lid_up_r",
             "lid_low_l", "lid_low_r", "brow", "nose", "mouth", "teeth", "headwear", "hair") or v in ("acc__glasses", "acc__moustache", "acc__mule_ears", "acc__halo")]
    same = probe.apply(app)["appearance"] == R["appearance"]
    check("the biggest eyes behind a mask: the mask rule hides what would poke through", not facey and same,
          "0.12 m eyes at full bulge and asymmetry on the egg head, fitted like MaskModels.apply; %s. With the mask on, "
          "%d face or head parts stay visible; the saved appearance is unchanged by the toggle: %s"
          % ("; ".join(notes), len(facey), same))


# --------------------------------------------------------------------------------------
# Stage, renders, main
# --------------------------------------------------------------------------------------
BG = "#ddd6cf"


def setup_stage():
    sc = bpy.context.scene
    sc.render.fps = FPS
    for eng in ('BLENDER_EEVEE', 'BLENDER_EEVEE_NEXT'):
        try:
            sc.render.engine = eng
            break
        except TypeError:
            continue
    sc.view_settings.view_transform = 'Standard'
    try:
        sc.eevee.taa_render_samples = 32
    except Exception:
        pass
    world = bpy.data.worlds.new("Stage")
    sc.world = world
    try:
        world.use_nodes = True
    except Exception:
        pass
    bgn = next(n for n in world.node_tree.nodes if n.type == 'BACKGROUND')
    bgn.inputs[0].default_value = hex_linear(BG)
    bgn.inputs[1].default_value = 1.0
    stage = bpy.data.collections.new("Stage")
    sc.collection.children.link(stage)
    sun = bpy.data.objects.new("Sun", bpy.data.lights.new("Sun", 'SUN'))
    sun.data.energy, sun.data.angle = 2.6, radians(18)
    sun.rotation_euler = Vector((0.45, -0.75, -0.7)).to_track_quat('-Z', 'Y').to_euler()
    stage.objects.link(sun)
    cam = bpy.data.objects.new("Camera", bpy.data.cameras.new("Camera"))
    stage.objects.link(cam)
    sc.camera = cam
    return stage, cam


def aim(cam, loc, target, lens):
    cam.location = loc
    cam.rotation_euler = (Vector(target) - Vector(loc)).to_track_quat('-Z', 'Y').to_euler()
    cam.data.lens = lens


def flat_material(name, hx):
    m = bpy.data.materials.new(name)
    try:
        m.use_nodes = True
    except Exception:
        pass
    nt = m.node_tree
    for n in list(nt.nodes):
        nt.nodes.remove(n)
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    em = nt.nodes.new("ShaderNodeEmission")
    em.inputs[0].default_value = hex_linear(hx)
    nt.links.new(em.outputs[0], out.inputs[0])
    return m, nt, em, out


def add_label(stage, text, x, y=0.0, size=0.15, z=-0.36):
    cu = bpy.data.curves.new("Label", 'FONT')
    cu.body, cu.align_x, cu.size, cu.extrude = text, 'CENTER', size, 0.002
    ob = bpy.data.objects.new("Label." + text, cu)
    ob.location, ob.rotation_euler = (x, y, z), (pi / 2, 0, pi)
    ob.data.materials.append(bpy.data.materials.get("label") or flat_material("label", "#141414")[0])
    stage.objects.link(ob)
    return ob


def add_blob_shadow(stage, x, r):
    """A soft dark blob under the feet (the stage has no floor to catch a real shadow)."""
    m = bpy.data.materials.get("blob")
    if m is None:
        m, nt, em, out = flat_material("blob", "#7d756f")
        tc, gr = nt.nodes.new("ShaderNodeTexCoord"), nt.nodes.new("ShaderNodeTexGradient")
        gr.gradient_type = 'SPHERICAL'
        tr, mix = nt.nodes.new("ShaderNodeBsdfTransparent"), nt.nodes.new("ShaderNodeMixShader")
        nt.links.new(tc.outputs["Object"], gr.inputs[0])
        nt.links.new(gr.outputs[0], mix.inputs[0])
        nt.links.new(tr.outputs[0], mix.inputs[1])
        nt.links.new(em.outputs[0], mix.inputs[2])
        nt.links.new(mix.outputs[0], out.inputs[0])
        try:
            m.surface_render_method = 'BLENDED'
        except Exception:
            m.blend_method = 'BLEND'
    me = bpy.data.meshes.new("Blob")
    me.from_pydata([(cos(2 * pi * i / 24), sin(2 * pi * i / 24), 0) for i in range(24)], [], [tuple(range(24))])
    me.materials.append(m)
    ob = bpy.data.objects.new("Blob", me)
    ob.location, ob.scale = (x, 0, 0.003), (r, r * 0.9, 1)
    stage.objects.link(ob)
    return ob


def render(path, w, h):
    sc = bpy.context.scene
    sc.render.resolution_x, sc.render.resolution_y, sc.render.resolution_percentage = w, h, 100
    sc.render.filepath = path
    sc.render.image_settings.file_format = 'PNG'
    bpy.ops.render.render(write_still=True)


def load_appearances():
    out = {}
    for fn in sorted(os.listdir(APPEARANCES)):
        if fn.endswith(".json"):
            with open(os.path.join(APPEARANCES, fn), encoding="utf-8") as fh:
                out[fn[:-5]] = json.load(fh)
    return out


LINEUP = [("blinker", "Blinker", "#a44fd6"), ("foreman", "Foreman", "#f2c81e"), ("gulper", "Gulper", "#f08a2c"), ("mix", "Mix", "#2bd1c4")]
BEATS = ["side_eye", "caught", "fake_confidence"]
TITLES = {"side_eye": "1  SUSPICIOUS SIDE-EYE", "caught": "2  CAUGHT STEALING", "fake_confidence": "3  FAKE CONFIDENCE"}


def main():
    import shutil
    import subprocess
    os.makedirs(OUT, exist_ok=True)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    sc = bpy.context.scene
    stage, cam = setup_stage()
    rest_local, rest_abs = rest_tables()
    arm_data = make_armature_data(rest_abs)

    # --- the export rig: author the clips on its controls, bake, strip, export
    kit = Character("", arm_data, rest_local, rest_abs, sc.collection)
    clips = author_clips(kit)
    data = bake(kit, clips)
    write_baked(kit, data)
    refresh(1)
    check_rest(kit)
    gltf_export(GLB, [kit.arm] + list(kit.meshes.values()), kit.arm, True)
    j, removed = strip_identity_tracks(GLB)
    names = [n.get("name", "") for n in j["nodes"]]
    stray = sorted({names[c["target"]["node"]] for a in j["animations"] for c in a["channels"]
                    if c["target"]["path"] != "weights" and names[c["target"]["node"]] not in PERF_BONES})
    missing = [b_ for b_, p, k in BONES if k != "ctrl" and b_ not in names]
    check("the GLB carries the whole skeleton and no control bones", not missing and not any(n.startswith("ctrl_") for n in names),
          "%d joints exported; missing: %s" % (len([n for n in names if n in PARENT]), missing or "none"))
    check("clips drive performance bones and animated shape keys only", not stray and len(j["animations"]) == len(clips),
          "%d clips (%s); %d identity/socket/derived tracks removed after export; stray tracks: %s"
          % (len(j["animations"]), ", ".join(a["name"] for a in j["animations"]), removed, stray or "none"))
    write_spec_gd(clips)
    board = bpy.data.objects.new("prop_clipboard", bpy.data.meshes.new("prop_clipboard"))
    verts, faces, mats, mi = [], [], [], []
    for pt in gen_clipboard():
        base = len(verts)
        verts += [B(p) for p in pt["pts"]]
        if pt["mat"] not in mats:
            mats.append(pt["mat"])
        faces += [tuple(base + i for i in fc) for fc in pt["faces"]]
        mi += [mats.index(pt["mat"])] * len(pt["faces"])
    board.data.from_pydata(verts, [], faces)
    for m in mats:
        board.data.materials.append(kit.material(m))
    for poly, i in zip(board.data.polygons, mi):
        poly.material_index, poly.use_smooth = i, True
    kit.coll.objects.link(board)
    gltf_export(GLB_CLIPBOARD, [board], board, False)
    kit.arm.location = (0, -6, 0)  # parked behind the stage; it is the export rig, not a preview
    board.location = (0.8, -6, 1.0)
    kit.coll.hide_render = True

    # --- the lineup: the three presets and the deliberately mismatched mix, live controls on
    apps = load_appearances()
    chars, resolved = [], {}
    xs = [2.7, 0.9, -0.9, -2.7]  # the camera looks along -Y, so +X is screen left
    for (aid, tag, crew), x in zip(LINEUP, xs):
        ch = Character(tag, arm_data, rest_local, rest_abs, sc.collection)
        ch.apply(apps[aid], crew)
        ch.add_clipboard()
        ch.arm.location = (x, 0, 0)
        chars.append(ch)
        add_blob_shadow(stage, x, 0.62)
        add_label(stage, apps[aid].get("name", tag).upper(), x)
        resolved[aid] = {"plain": resolve(apps[aid]), "masked": resolve(apps[aid], masked=True)}
    with open(RESOLVED_JSON, "w", encoding="utf-8", newline="\n") as fh:
        json.dump(resolved, fh, indent=1)
    probe = Character("Probe", arm_data, rest_local, rest_abs, sc.collection)
    probe.arm.location = (0, -9, 0)
    probe.coll.hide_render = True
    probe.apply({})
    refresh(1)

    check_gaps(chars, clips, BEATS)
    check_pupils(chars)
    check_neutral(chars, clips, BEATS)
    check_mouth(probe)
    check_hat(probe)
    check_grip(probe)
    check_mask(probe)
    probe.apply({})
    for ch in chars:
        ch.play(None)
    refresh(1)

    # --- renders
    if "--no-render" not in ARGS:
        aim(cam, (0, 17.0, 1.2), (0, 0, 0.74), 84)
        render(os.path.join(OUT, "lineup_front.png"), 2400, 1040)
        for ch in chars:
            ch.arm.rotation_euler = (0, 0, radians(-38))
        render(os.path.join(OUT, "lineup_three_quarter.png"), 2400, 1040)
        for ch in chars:
            ch.arm.rotation_euler = (0, 0, radians(-12))
        if "--no-motion" not in ARGS:
            title = add_label(stage, "", 0.0, y=0.0, size=0.17, z=2.28)
            try:
                sc.eevee.taa_render_samples = 16
            except Exception:
                pass
            aim(cam, (0, 17.0, 1.3), (0, 0, 0.98), 84)
            for clip in BEATS:
                title.data.body = TITLES[clip]
                for ch in chars:
                    ch.play(clips[clip]["action"])
                    ch.clipboard.hide_render = clip != "fake_confidence"
                for f in range(1, clips[clip]["length"] + 1):
                    sc.frame_set(f)
                    render(os.path.join(OUT, "motion", "%s_%04d.png" % (clip, f)), 1600, 760)
            title.data.body = ""
            ff = shutil.which("ffmpeg")
            if ff:
                lst = os.path.join(OUT, "motion", "list.txt")
                with open(lst, "w", encoding="utf-8") as fh:
                    for clip in BEATS:
                        for f in range(1, clips[clip]["length"] + 1):
                            fh.write("file '%s_%04d.png'\nduration %.5f\n" % (clip, f, 1.0 / FPS))
                        for _ in range(12):  # hold the last frame between beats
                            fh.write("file '%s_%04d.png'\nduration %.5f\n" % (clip, clips[clip]["length"], 1.0 / FPS))
                subprocess.run([ff, "-y", "-loglevel", "error", "-f", "concat", "-safe", "0", "-i", lst, "-vf", "fps=%d,format=yuv420p" % FPS,
                                "-c:v", "libx264", "-crf", "20", os.path.join(OUT, "motion_test.mp4")], cwd=os.path.join(OUT, "motion"))
        for ch in chars:
            ch.play(None)
            ch.clipboard.hide_render = True
            ch.arm.rotation_euler = (0, 0, 0)
        refresh(1)

    with open(os.path.join(OUT, "checks_blender.json"), "w", encoding="utf-8", newline="\n") as fh:
        json.dump({"blender": bpy.app.version_string, "checks": CHECKS}, fh, indent=1)
    sc.frame_start, sc.frame_end = 1, max(c["length"] for c in clips.values())
    bpy.ops.wm.save_as_mainfile(filepath=os.path.join(OUT, "toon_kit.blend"), compress=True)
    failed = [c["check"] for c in CHECKS if not c["ok"]]
    print("[toon-kit] %d checks, %d failed%s" % (len(CHECKS), len(failed), (": " + "; ".join(failed)) if failed else ""))
    print("[toon-kit] wrote %s" % GLB)


if __name__ == "__main__":
    main()
