"""Build the masked heist roster without replacing the customization assets."""
import argparse
import json
from pathlib import Path
import shutil
import sys

import bpy

sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).resolve().parent))
from build_character_roster import ROOT, ROSTER, PREVIEWS, independent_blink, load_kit
from character_fit import compatible_appearance, extend, mesh_bvh
from character_parts import describe
from character_roster_clips import author_roster_clips
from goofy_masks import (
    PRESETS as GOOFY_PRESETS, add_goofy_masks, check_combinations, customize_appearance, fit_parts, update_catalog,
)

OUTPUT = ROOT / "art" / "heist-roster"
STYLES = {
    "blinker": ("nightshift", "#313354", "#9869e4", "#d5eef1"),
    "foreman": ("riveter", "#414c46", "#d3a02f", "#c5ddd5"),
    "gulper": ("breather", "#4d3436", "#e48652", "#d9e5cf"),
    "mix": ("patchwork", "#254e56", "#e583a2", "#9de4ed"),
}


def add_masks(kit):
    original_table = kit.mesh_table
    kit.FIXED_COLORS.update({"mask_gasket": "#151b29", "mask_hardware": "#75838a"})
    for mask, shell, trim, lens in STYLES.values():
        kit.FIXED_COLORS.update({f"{mask}_shell": shell, f"{mask}_trim": trim, f"{mask}_lens": lens})

    def geometry(mask):
        base = f"{mask}_shell"
        trim = f"{mask}_trim"
        lens = f"{mask}_lens"
        e = kit.ellipsoid
        shell_shapes = {
            "nightshift": ((.298, .318, .295), 1.10, .84),
            "riveter": ((.320, .309, .304), .49, .63),
            "breather": ((.309, .309, .304), .86, .92),
            "patchwork": ((.312, .297, .296), .65, .86),
        }
        radii, vertical, horizontal = shell_shapes[mask]
        pieces = [e((0, .018, 0), radii, base, ev=vertical, eh=horizontal, nu=32, nv=18,
                    fn=lambda p: type(p)((p.x, max(p.y, -.150), p.z)))]
        if mask == "nightshift":
            for sign, width, y in ((-1, .095, .07), (1, .073, .037)):
                x = sign * .103
                pieces += [e((x, y, -.264), (width + .019, .052, .059), "mask_gasket", ev=.44),
                           e((x, y, -.309), (width, .033, .027), lens, ev=.44),
                           e((x, y + .052, -.284), (width * .75, .013, .029), trim, ev=.55)]
            pieces.append(e((0, -.111, -.283), (.074, .014, .025), trim, ev=.48))
        elif mask == "riveter":
            pieces += [e((0, .077, -.289), (.222, .066, .052), "mask_gasket", ev=.38, eh=.60),
                       e((0, .083, -.327), (.198, .034, .028), lens, ev=.36, eh=.55)]
            for x in (-.163, -.081, 0, .081, .163):
                pieces.append(e((x, -.116, -.291), (.017, .054, .030), trim, ev=.4))
            for x in (-.218, .218):
                pieces.append(e((x, .158, -.226), (.028, .027, .027), "mask_hardware"))
        elif mask == "breather":
            for x in (-.112, .112):
                pieces += [e((x, .091, -.263), (.080, .071, .067), "mask_gasket"),
                           e((x, .091, -.317), (.056, .054, .023), lens)]
            pieces += [e((0, -.105, -.286), (.117, .084, .065), trim),
                       e((0, -.105, -.342), (.084, .061, .027), "mask_gasket")]
            for y in (-.130, -.105, -.080):
                pieces.append(e((0, y, -.363), (.052, .006, .006), "mask_hardware", nu=12, nv=6))
        else:
            pieces += [e((-.071, .064, -.274), (.185, .064, .057), "mask_gasket", ev=.45, rot=(0, 0, -8)),
                       e((-.071, .064, -.317), (.163, .036, .029), lens, ev=.51, rot=(0, 0, -8)),
                       e((.141, -.075, -.251), (.069, .104, .056), trim, ev=.49, rot=(0, 0, -19))]
            for x, y in ((-.114, -.123), (-.074, -.139), (-.036, -.144)):
                pieces.append(e((x, y, -.277), (.016, .012, .023), "mask_hardware"))
        for part in pieces:
            for point in part["pts"]:
                point.y += .045
        return pieces

    def mesh_table(rest):
        return original_table(rest) + [
            (f"mask__{style}", "headwear_fit_id", lambda style=style: geometry(style), {})
            for style, *_ in STYLES.values()
        ]

    kit.mesh_table = mesh_table


def mask_up(kit, character):
    author = kit.Author(character)
    author.begin("mask_up", 37)
    for frame, lift, reach, grip in ((7, .12, .16, .6), (14, .54, .31, 1),
                                      (19, .57, .33, 1), (26, .23, .16, .2), (37, 0, 0, 0)):
        for side, sign in kit.SIDES:
            author.k("mitt_" + side, frame, loc=(sign * lift * .07, lift, -reach),
                     rot=(reach * -66, 0, sign * lift * 28))
            author.mitt(side, frame, grip=grip)
        author.k("head", frame, rot=(lift * 20, 0, 0))
    author.end()
    return author.clips


def fit_mask(character, appearance, belt, style):
    resolved = character.apply(appearance, belt, masked=True)
    for name in list(resolved["visible"]):
        if name.startswith("head__"):
            character.meshes[name].hide_viewport = character.meshes[name].hide_render = True
            resolved["visible"].remove(name)
    mask = "mask__" + style
    character.meshes[mask].hide_viewport = character.meshes[mask].hide_render = False
    resolved["visible"].append(mask)
    return [mask, *fit_parts(character, appearance, style)]


def verify_motion(kit, character, masks, clips):
    targets = [name for name in character.resolved["visible"] if name.startswith(
        ("torso__", "mitt__", "acc__", "belt__", "buckle__"))]
    hits = []
    for name, clip in clips.items():
        character.play(clip["action"])
        for frame in sorted({1, *range(3, clip["length"] + 1, 3), clip["length"]}):
            kit.refresh(frame)
            dg = bpy.context.evaluated_depsgraph_get()
            fitted = {mask: mesh_bvh(character.meshes[mask], dg) for mask in masks}
            for part in targets:
                target = mesh_bvh(character.meshes[part], dg)
                for mask, tree in fitted.items():
                    if tree.overlap(target):
                        hits.append({"clip": name, "frame": frame, "part": part, "mask_mesh": mask})
    return hits


def build(kit, output):
    extend(kit)
    add_masks(kit)
    add_goofy_masks(kit)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    stage, camera = kit.setup_stage()
    rest_local, rest_world = kit.rest_tables()
    armature = kit.make_armature_data(rest_world)
    export = kit.Character("", armature, rest_local, rest_world, scene.collection)
    clips = kit.author_clips(export)
    clips.update(independent_blink(kit, export))
    clips.update(author_roster_clips(kit, export))
    clips.update(mask_up(kit, export))
    kit.SPEC_GD = str(output / "toon_kit_spec.gd")
    kit.write_spec_gd(clips)
    kit.write_baked(export, kit.bake(export, clips))
    kit.refresh(1)
    asset = output / "char_heist_roster.glb"
    kit.gltf_export(str(asset), [export.arm, *export.meshes.values()], export.arm, True)
    document, _ = kit.strip_identity_tracks(str(asset))
    assert {node.get("name") for node in document["nodes"]} >= {
        f"m_mask__{style}" for style, *_ in STYLES.values()
    }
    assert {animation["name"] for animation in document["animations"]} == set(clips)
    bpy.data.collections.remove(export.coll)
    for obj in [export.arm, *export.meshes.values()]:
        bpy.data.objects.remove(obj, do_unlink=True)

    report = {}
    all_variant_motion = {}
    pair_count = 0
    part_conflicts = []
    appearances = output / "appearances"
    appearances.mkdir(exist_ok=True)
    for index, preset in enumerate(STYLES):
        appearance = json.loads((ROSTER / "appearances" / (preset + ".json")).read_text(encoding="utf-8-sig"))
        appearance = compatible_appearance(appearance)
        customize_appearance(appearance, preset)
        style = appearance["options"]["mask"]
        belt = PREVIEWS[preset][1]
        (appearances / (preset + ".json")).write_text(json.dumps(appearance, indent=2) + "\n", encoding="utf-8")
        character = kit.Character(appearance["name"], armature, rest_local, rest_world, scene.collection)
        mask = fit_mask(character, appearance, belt, style)
        variants = [name for name in character.meshes if name.startswith(("mask_brows__", "mask_nose__", "mask_mouth__"))
                    or name in ("mask__goofball", "mask__lunchbox")]
        for part in variants:
            character.meshes[part].hide_viewport = False
        hits = verify_motion(kit, character, variants, clips)
        all_variant_motion[preset] = hits
        report[preset] = [hit for hit in hits if hit["mask_mesh"] in mask]
        if index == 0:
            pair_count, part_conflicts = check_combinations(kit, character, mesh_bvh)
        fit_mask(character, appearance, belt, style)
        character.play(clips["mask_up"]["action"])
        x = (3 - 2 * index) * .96
        character.arm.location.x = x
        kit.add_blob_shadow(stage, x, .57)
        kit.add_label(stage, appearance["name"].upper(), x, size=.12)
    data = {"presets": report, "all_variant_motion": all_variant_motion,
            "cross_slot_pairs_checked": pair_count, "part_conflicts": part_conflicts}
    (output / "mask_fit_report.json").write_text(json.dumps(data, indent=2) + "\n", encoding="utf-8")
    print("Mask overlaps across all novelty options:", {name: len(hits) for name, hits in all_variant_motion.items()}, flush=True)

    catalog = json.loads((ROSTER / "parts_catalog.json").read_text(encoding="utf-8"))
    catalog.pop("blender_library", None)
    catalog.pop("clipping_report", None)
    catalog["shared_model"] = asset.name
    catalog["mask_styles"] = {name: data[0] for name, data in STYLES.items()}
    catalog["default_mask_styles"] = {name: preset[0] for name, preset in GOOFY_PRESETS.items()}
    catalog["slots"]["mask"] = "Heist masks"
    catalog["option_parts"]["mask"] = {"": []}
    for style, *_ in STYLES.values():
        part_id = "mask__" + style
        catalog["parts"].append(describe(part_id, "mask", style, None, "headwear_fit_id", "m_" + part_id))
        catalog["option_parts"]["mask"][style] = [part_id]
    update_catalog(catalog, describe)
    catalog["mask_part_conflicts"] = part_conflicts
    catalog["animations"]["mask_up"] = {
        "loop": False, "group": "heist", "description": "Raise both mitts and settle into the masked look.",
        "duration_seconds": 36 / kit.FPS, "events": {"reveal": 17 / kit.FPS},
    }
    (output / "heist_catalog.json").write_text(json.dumps(catalog, indent=2) + "\n", encoding="utf-8")
    scene.frame_start, scene.frame_end = 1, clips["mask_up"]["length"]
    camera.data.type, camera.data.ortho_scale = "ORTHO", 7.65
    kit.aim(camera, (.5, 15, 2.9), (0, 0, .85), 75)
    kit.refresh(32)
    for screen in bpy.data.screens:
        for area in screen.areas:
            if area.type == "VIEW_3D":
                area.spaces.active.region_3d.view_perspective = "CAMERA"
                area.spaces.active.shading.color_type = "MATERIAL"
                area.spaces.active.overlay.show_overlays = False
    bpy.context.preferences.filepaths.save_version = 0
    bpy.ops.wm.save_as_mainfile(filepath=str(output / "Masked-Heist-Roster.blend"), compress=True)
    kit.render(str(output / "Masked-Preview.png"), 1760, 690)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--kit", type=Path, default=ROOT.with_name("hr-charkit"))
    parser.add_argument("--out", type=Path, default=OUTPUT)
    args = parser.parse_args(sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else [])
    output = args.out.resolve()
    output.mkdir(parents=True, exist_ok=True)
    build(load_kit(args.kit.resolve()), output)
    for name in ("prop_clipboard.glb", "roster_preview.gd"):
        shutil.copyfile(ROSTER / name, output / name)


if __name__ == "__main__":
    main()
