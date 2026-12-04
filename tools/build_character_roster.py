"""Build an editable roster and a shared game-format asset using the Toon Kit."""
import argparse
import importlib.util
import json
from pathlib import Path
import shutil
import sys

import bpy

sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).resolve().parent))
from character_parts import build_library
from character_fit import clipping_report, compatible_appearance, extend
from character_roster_clips import CLIP_USES, EVENTS, author_roster_clips


ROOT = Path(__file__).resolve().parents[1]
ROSTER = ROOT / "art" / "character-roster"
PREVIEWS = {
    "blinker": ("side_eye", "#a44fd6"),
    "foreman": ("fake_confidence", "#f2c81e"),
    "gulper": ("caught", "#f08a2c"),
    "mix": ("idle", "#2bd1c4"),
}


def load_kit(checkout):
    script = checkout / "tools" / "blender" / "build_toon_kit.py"
    spec = importlib.util.spec_from_file_location("toon_kit_builder", script)
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


def independent_blink(kit, character):
    author = kit.Author(character)
    author.begin("staggered_blink", 18)
    for frame, left, right in ((4, 0, 0), (7, 1, 0), (10, 0, 0),
                               (13, 0, 1), (17, 0, 0), (18, 0, 0)):
        author.face(frame, blink_l=left, blink_r=right)
    author.end()
    return author.clips


def check_blink(character, clip):
    character.play(clip["action"])
    scene = bpy.context.scene

    def lids_at(frame):
        scene.frame_set(frame)
        pose = character.arm.evaluated_get(bpy.context.evaluated_depsgraph_get()).pose
        return [pose.bones[f"lid_up_{side}"].rotation_euler.x for side in ("l", "r")]

    baseline = lids_at(1)
    for frame, active in ((7, 0), (13, 1)):
        delta = [abs(actual - rest) for actual, rest in zip(lids_at(frame), baseline)]
        assert delta[active] > 1.0 and delta[1 - active] < 0.001, (character.tag, frame, delta)


def build(kit, output):
    extend(kit)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    stage, camera = kit.setup_stage()
    rest_local, rest_world = kit.rest_tables()
    armature = kit.make_armature_data(rest_world)
    export = kit.Character("", armature, rest_local, rest_world, scene.collection)
    clips = kit.author_clips(export)
    clips.update(independent_blink(kit, export))
    clips.update(author_roster_clips(kit, export))
    kit.SPEC_GD = str(output / "toon_kit_spec.gd")
    kit.write_spec_gd(clips)
    baked = kit.bake(export, clips)
    kit.write_baked(export, baked)
    kit.refresh(1)

    asset = output / "char_toon_roster.glb"
    kit.gltf_export(str(asset), [export.arm, *export.meshes.values()], export.arm, True)
    document, _ = kit.strip_identity_tracks(str(asset))
    nodes = [node.get("name") for node in document["nodes"]]
    assert {name for name, _, kind in kit.BONES if kind != "ctrl"} <= set(nodes)
    assert not any(name and name.startswith("ctrl_") for name in nodes)
    assert {animation["name"] for animation in document["animations"]} == set(clips)
    blink = next(animation for animation in document["animations"] if animation["name"] == "staggered_blink")
    assert {"lid_up_l", "lid_up_r"} <= {
        nodes[channel["target"]["node"]] for channel in blink["channels"]
        if channel["target"]["path"] == "rotation"
    }
    assert all(
        channel["target"]["path"] == "weights" or nodes[channel["target"]["node"]] in kit.PERF_BONES
        for animation in document["animations"] for channel in animation["channels"]
    )
    bpy.data.collections.remove(export.coll)
    for obj in [export.arm, *export.meshes.values()]:
        bpy.data.objects.remove(obj, do_unlink=True)

    appearances = {path.stem: json.loads(path.read_text(encoding="utf-8-sig"))
                   for path in (ROSTER / "appearances").glob("*.json")}
    probe = kit.Character("Fit Check", armature, rest_local, rest_world, scene.collection)
    clipping = clipping_report(kit, probe, clips, output / "clipping_report.json", presets=appearances)
    bpy.data.collections.remove(probe.coll)
    for obj in [probe.arm, *probe.meshes.values()]:
        bpy.data.objects.remove(obj, do_unlink=True)

    sort_order = {name: index for index, name in enumerate(PREVIEWS)}
    presets = sorted(appearances, key=lambda name: (sort_order.get(name, len(PREVIEWS)), name))
    assert presets, "No appearance presets found"
    characters = []
    for index, name in enumerate(presets):
        appearance = appearances[name]
        clip, belt = PREVIEWS.get(name, ("idle", "#ffd91a"))
        character = kit.Character(appearance["name"], armature, rest_local, rest_world, scene.collection)
        appearance = compatible_appearance(appearance)
        character.apply(appearance, belt)
        character.arm["appearance_preset"] = name + ".json"
        character.arm["preview_action"] = clips[clip]["action"].name
        for key, value in character.resolved["appearance"]["options"].items():
            requested = appearance["options"].get(key, value)
            if key == "accessories":
                assert sorted(value) == sorted(requested), (name, key, value)
            else:
                assert value == requested, (name, key, value)
        if name == "foreman":
            clipboard = character.add_clipboard()
            clipboard.hide_render = False
        check_blink(character, clips["staggered_blink"])
        character.play(clips[clip]["action"])
        x = (len(presets) - 1 - 2 * index) * .96
        character.arm.location.x = x
        kit.add_blob_shadow(stage, x, .57)
        kit.add_label(stage, appearance["name"].upper(), x, size=.12)
        characters.append(character)

    kit.check_gaps(characters, clips, [*kit.BEATS, *CLIP_USES])
    assert all(result["ok"] for result in kit.CHECKS), kit.CHECKS
    for name, character in zip(presets, characters):
        clip, _ = PREVIEWS.get(name, ("idle", "#ffd91a"))
        character.play(clips[clip]["action"])
    scene.frame_start = 1
    scene.frame_end = max(clips[PREVIEWS.get(name, ("idle", ""))[0]]["length"] for name in presets)
    camera.data.type = "ORTHO"
    camera.data.ortho_scale = max(3.5, len(presets) * 1.91)
    kit.aim(camera, (0, 15, 2.7), (0, 0, .85), 75)
    kit.refresh(28)
    for screen in bpy.data.screens:
        for area in screen.areas:
            if area.type == "VIEW_3D":
                area.spaces.active.region_3d.view_perspective = "CAMERA"
                area.spaces.active.shading.color_type = "MATERIAL"
                area.spaces.active.overlay.show_overlays = False
    bpy.context.preferences.filepaths.save_version = 0
    bpy.ops.wm.save_as_mainfile(filepath=str(output / "Character-Roster.blend"), compress=True)
    kit.render(str(output / "Roster-Preview.png"), max(1100, len(presets) * 440), 690)
    print(f"Verified {len(characters)} presets and {len(clips)} shared clips", flush=True)
    build_library(kit, output, clips, CLIP_USES, EVENTS, nodes, clipping)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--kit", type=Path, default=ROOT.with_name("hr-charkit"))
    parser.add_argument("--out", type=Path, default=ROSTER)
    parser.add_argument("--check-appearance", type=Path, help="Check one appearance without rebuilding assets")
    arguments = parser.parse_args(sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else [])
    output = arguments.out.resolve()
    output.mkdir(parents=True, exist_ok=True)
    kit = load_kit(arguments.kit.resolve())
    if arguments.check_appearance:
        extend(kit)
        bpy.ops.wm.read_factory_settings(use_empty=True)
        scene = bpy.context.scene
        scene.render.fps = kit.FPS
        rest_local, rest_world = kit.rest_tables()
        rig = kit.Character("Fit Check", kit.make_armature_data(rest_world), rest_local, rest_world, scene.collection)
        clips = kit.author_clips(rig)
        clips.update(independent_blink(kit, rig))
        clips.update(author_roster_clips(kit, rig))
        preset_path = arguments.check_appearance
        appearance = json.loads(preset_path.read_text(encoding="utf-8-sig"))
        clipping_report(kit, rig, clips, output / (preset_path.stem + "-fit.json"), custom=appearance)
        return
    build(kit, output)
    shutil.copyfile(arguments.kit / "assets/models/shared/prop_clipboard.glb", output / "prop_clipboard.glb")


if __name__ == "__main__":
    main()
