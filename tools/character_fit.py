"""Additional kit meshes and appearance compatibility tests."""
from collections import Counter
from itertools import combinations
from math import cos, pi, sin, sqrt
import json

import bpy
from mathutils import Vector
from mathutils.bvhtree import BVHTree


HEADWEAR = ("watch_cap", "hard_hat")
ACCESSORIES = ("aviators", "star_pin", "utility_pouch")
EXCLUSIVE_GROUPS = {
    "eyewear": ["aviators", "glasses"],
    "chest_pin": ["star_pin", "badge"],
}
FACE_ACCESSORIES = ["glasses", "aviators", "moustache"]


def compatible_appearance(appearance):
    """Later selection wins on a mount. Preserve the original appearance dictionary."""
    options = dict(appearance.get("options", {}))
    accessories = list(dict.fromkeys(options.get("accessories", [])))
    for category in EXCLUSIVE_GROUPS.values():
        selected = [part for part in accessories if part in category]
        if len(selected) > 1:
            accessories = [part for part in accessories if part not in selected[:-1]]
    options["accessories"] = accessories
    return {**appearance, "options": options}


def extend(kit):
    kit.SPEC["options"]["headwear"].update({"watch_cap": {"rim": .56}, "hard_hat": {"rim": .58}})
    kit.SPEC["options"]["hair"]["side_sweep"] = {}
    kit.SPEC["options"]["accessories"].update({name: {} for name in ACCESSORIES})
    existing_table = kit.mesh_table

    def watch_cap():
        radius, rim = .345, .168
        ring = sqrt(radius**2 - (rim + .02)**2)
        return [kit.dome(radius, rim, "headwear", 28, 10),
                kit.band(ring, rim + .019, .012, .019, "headwear_trim")]

    def hard_hat():
        radius, rim = .362, .174
        ring = sqrt(radius**2 - rim**2)
        return [kit.dome(radius, rim, "headwear", 24, 9),
                kit.band(ring + .022, rim + .012, .024, .012, "headwear_trim"),
                kit.ellipsoid((0, .354, .012), (.045, .025, .156), "headwear_trim")]

    def side_sweep():
        return [kit.ellipsoid((-.038, -.028, .085), (.153, .042, .095), "hair", rot=(9, 0, 13)),
                kit.ellipsoid((.087, -.035, .064), (.064, .037, .063), "hair", rot=(14, 0, -16))]

    def aviators(rest):
        parts = kit.gen_glasses(rest)
        for rim in parts[:2]:
            rim["pts"] = [Vector((p.x * 1.06, p.y * .73 + .012, p.z - .085)) for p in rim["pts"]]
            rim["mat"] = "accent"
        parts[-1]["pts"] = [p + Vector((0, .012, -.085)) for p in parts[-1]["pts"]]
        return parts

    def star_pin():
        outline = []
        for i in range(10):
            theta = pi / 2 + i * pi / 5
            radius = .052 if i % 2 == 0 else .023
            outline.append((radius * cos(theta), radius * sin(theta)))
        vertices = [Vector((x, y, z)) for z in (-.012, -.029) for x, y in outline]
        sides = [(i, (i + 1) % 10, (i + 1) % 10 + 10, i + 10) for i in range(10)]
        sides.extend([tuple(reversed(range(10))), tuple(range(10, 20))])
        return [kit.part(vertices, sides, "accent", smooth=False)]

    def utility_pouch():
        return [
            kit.ellipsoid((-.015, -.095, .125), (.042, .077, .068), "satchel", ev=.42, eh=.48),
            kit.ellipsoid((-.015, -.054, .114), (.044, .034, .069), "satchel_flap", ev=.46),
            kit.ellipsoid((-.027, -.072, .045), (.012, .013, .006), "accent", nu=12, nv=6),
        ]

    def adjusted(parts, offset):
        for part in parts:
            part["pts"] = [point + Vector(offset) for point in part["pts"]]
        return parts

    def mesh_table(rest):
        replacements = {
            "acc__glasses": lambda: adjusted(kit.gen_glasses(rest), (0, 0, -.065)),
            "acc__moustache": lambda: adjusted(kit.gen_moustache(), (0, -.022, -.034)),
            "acc__satchel": lambda: adjusted(kit.gen_satchel(), (-.050, -.022, .145)),
        }
        originals = [(name, joint, replacements.get(name, generator), keys)
                     for name, joint, generator, keys in existing_table(rest)]
        return originals + [
            ("headwear__watch_cap", "socket_headwear", watch_cap, {}),
            ("headwear__hard_hat", "socket_headwear", hard_hat, {}),
            ("hair__side_sweep", "socket_head_top", side_sweep, {}),
            ("acc__aviators", "socket_eye_l", lambda: aviators(rest), {}),
            ("acc__star_pin", "socket_chest", star_pin, {}),
            ("acc__utility_pouch", "socket_hip_l", utility_pouch, {}),
        ]

    kit.mesh_table = mesh_table


def mesh_bvh(obj, depsgraph):
    evaluated = obj.evaluated_get(depsgraph)
    mesh = evaluated.to_mesh()
    try:
        vertices = [evaluated.matrix_world @ vertex.co for vertex in mesh.vertices]
        mesh.calc_loop_triangles()
        polygons = [tuple(triangle.vertices) for triangle in mesh.loop_triangles]
        return BVHTree.FromPolygons(vertices, polygons, all_triangles=True)
    finally:
        evaluated.to_mesh_clear()


def clipping_report(kit, rig, clips, output, custom=None, presets=None):
    # Test deformed surfaces in the assembled rig. Skip designed joins such as
    # hat-to-scalp, belt-to-body, and a lid closing over its eyeball.
    head_profiles = [
        ("egg", {"eye_size": .06, "eye_spacing": .48}),
        ("wide", {"head_width": 1.2, "head_size": 1.25, "eye_size": .12, "eye_bulge": 1, "eye_height": .5, "eye_spacing": .65, "headwear_tilt": 1}),
        ("round", {"head_width": .85, "head_size": .75, "eye_size": .095, "eye_bulge": .8, "eye_spacing": .26, "headwear_tilt": -.3}),
    ]
    wardrobe = ("bare", "parcel_cap", "beanie", *HEADWEAR)
    frames = {
        "idle": [1, 41], "walk": [6, 16], "run": [5, 13], "sneak": [10, 28],
        "preview_equip": [17], "preview_inspect": [28, 46], "wave": [20, 36],
        "staggered_blink": [7, 13], "blink": [4], "side_eye": [35], "caught": [20],
        "fake_confidence": [28, 75], "nervous": [12, 24], "interact": [16],
        "tool_use": [14], "celebrate": [17, 36], "startled": [5, 23],
    }
    checked = Counter()
    collisions = {}
    scenarios = [
        {"options": {
            "head": head, "headwear": hat, "hair": "side_sweep", "brows": "arched",
            "nose": "wedge", "teeth": "one", "mitts": "oversized", "torso": torso,
            "accessories": [eyewear, "moustache", "badge", "star_pin", "satchel", "utility_pouch"],
        }, "sliders": sliders}
        for (head, sliders), torso in zip(head_profiles, ("tall_bean", "squat_barrel", "round_bean"))
        for hat in wardrobe
        for eyewear in ("glasses", "aviators")
    ] if custom is None else [custom]
    named = [(None, app) for app in scenarios] + list((presets or {}).items())
    preset_collisions = {name: {} for name in presets or {}}
    for preset, requested in named:
        app = compatible_appearance(requested)
        resolved = rig.apply(app)
        visible = set(resolved["visible"])
        head = resolved["appearance"]["options"]["head"]
        hat = resolved["appearance"]["options"]["headwear"]
        for option, slot in (("brows", "brow"), ("mitts", "mitt"), ("shoes", "shoe")):
            for side, selection in app.get("side_options", {}).get(option, {}).items():
                if side not in ("l", "r") or selection not in kit.SPEC["options"][option]:
                    continue
                alternate = {**app, "options": {**app["options"], option: selection}}
                fit = kit.resolve(alternate)
                prefix = f"{slot}__"
                side_suffix = f"_{side}"
                for name, obj in rig.meshes.items():
                    if name.startswith(prefix) and name.endswith(side_suffix):
                        obj.hide_viewport = obj.hide_render = name not in fit["visible"]
                        if obj.hide_viewport:
                            visible.discard(name)
                        else:
                            visible.add(name)
                            for key, value in fit["keys"].get(name, {}).items():
                                obj.data.shape_keys.key_blocks[key].value = value
                if option == "mitts":
                    for name in (f"mitt_{side}_id", f"mitt_{side}_fit_id", f"socket_tool_{side}"):
                        pose = rig.arm.pose.bones[name]
                        pose.location = Vector(fit["bones"][name]["pos"]) - rig.rest_local[name]
                        pose.scale = fit["bones"][name]["scale"]

        fitted = sorted(name for name in visible if name.startswith(("headwear__", "hair__", "acc__")))
        targets = sorted(name for name in visible if name.startswith(
            ("brow__", "eye_", "pupil_", "lid_", "nose__", "mitt__", "mouth")))
        referenced = set(fitted + targets)
        pairs = list(combinations(fitted, 2)) + [(a, b) for a in fitted for b in targets]
        for action, samples in frames.items():
            rig.play(clips[action]["action"])
            for frame in samples:
                kit.refresh(frame)
                depsgraph = bpy.context.evaluated_depsgraph_get()
                trees = {name: mesh_bvh(rig.meshes[name], depsgraph) for name in referenced}
                for first, second in pairs:
                    pair = tuple(sorted((first, second)))
                    checked[pair] += 1
                    overlaps = trees[first].overlap(trees[second])
                    if overlaps:
                        record = {"parts": list(pair), "head": head, "headwear": hat,
                                  "clip": action, "frame": frame, "triangle_pairs": len(overlaps)}
                        collisions.setdefault(pair, record)
                        if preset is not None:
                            preset_collisions[preset].setdefault(pair, record)
    rig.play(None)
    records = list(collisions.values())
    report = {
        "method": "Evaluated Blender mesh triangle overlaps; intentional body attachment joins excluded",
        "head_profiles": sorted({kit.sanitize(app)["options"]["head"] for app in scenarios}),
        "combinations": len(named),
        "preset_collisions": {name: list(hits.values()) for name, hits in preset_collisions.items()},
        "clip_frames": frames,
        "frames_per_combination": sum(map(len, frames.values())),
        "pair_checks": sum(checked.values()),
        "same_mount_rules": EXCLUSIVE_GROUPS,
        "collisions": records,
    }
    output.write_text(json.dumps(report, indent=2) + "\n", encoding="utf-8")
    print(f"Clipping check: {report['pair_checks']} pair checks and {len(records)} overlapping part pairs", flush=True)
    return records
