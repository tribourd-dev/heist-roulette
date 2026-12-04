"""Create the Blender parts catalog and its customization-screen manifest."""
import json
from collections import defaultdict
from math import pi

import bpy
from character_fit import EXCLUSIVE_GROUPS, FACE_ACCESSORIES
from mathutils import Matrix, Vector


SLOT_TITLES = {
    "torso": "Body", "head": "Head", "eye": "Eye whites", "pupil": "Pupils",
    "lid_up": "Upper lids", "lid_low": "Lower lids", "brow": "Brows",
    "nose": "Noses", "mouth": "Mouths", "teeth": "Teeth", "mitt": "Gloves",
    "shoe": "Shoes", "belt": "Belt straps", "buckle": "Buckles",
    "headwear": "Headwear", "hair": "Hair", "acc": "Accessories", "prop": "Props",
}
OPTION_SLOTS = {
    "torso": "torso", "head": "head", "brows": "brow", "nose": "nose",
    "mouth_shape": "mouth", "teeth": "teeth", "mitts": "mitt", "shoes": "shoe",
    "belt_strap": "belt", "belt_buckle": "buckle", "headwear": "headwear",
    "hair": "hair", "accessories": "acc",
}
PAIRED = {"eye", "pupil", "lid_up", "lid_low", "brow", "mitt", "shoe"}


def describe(part_id, slot, choice, side, bone, model_node):
    return {
        "id": part_id,
        "label": choice.replace("_", " ").title() + ({"l": " (L)", "r": " (R)"}.get(side, "")),
        "slot": slot,
        "choice": choice,
        "side": side,
        "joint": bone,
        "model_node": model_node,
    }


def catalog(kit, rig):
    entries = []
    for name, bone, _, _ in kit.mesh_table(rig.rest_abs):
        if name == "mouth":
            for choice in kit.SPEC["options"]["mouth_shape"]:
                part = describe("mouth__" + choice, "mouth", choice, None, bone, "m_mouth")
                part["identity_morphs"] = {f"id_mouth_{variant}": float(choice == variant)
                                           for variant in ("oval", "pout")}
                entries.append((part, rig.meshes[name]))
            continue
        slot, _, choice = name.partition("__")
        if not choice:
            slot, side = slot.rsplit("_", 1)
            choice = slot
        elif slot in PAIRED:
            choice, side = choice.rsplit("_", 1)
        else:
            side = None
        entries.append((describe(name, slot, choice, side, bone, "m_" + name), rig.meshes[name]))
    clipboard = describe("prop_clipboard", "prop", "clipboard", None, "socket_tool_l", None)
    clipboard["external_glb"] = "prop_clipboard.glb"
    entries.append((clipboard, rig.add_clipboard()))
    rig.clipboard.name = "Source Clipboard"
    return entries


def write_manifest(kit, entries, clips, uses, events, output, model_nodes, clipping):
    parts = [part for part, _ in entries]
    assert len({part["id"] for part in parts}) == len(parts)
    assert {part["model_node"] for part in parts if part["model_node"]} == {
        name for name in model_nodes if name and name.startswith("m_")
    }
    choices = {}
    for option, slot in OPTION_SLOTS.items():
        choices[option] = {
            choice: [part["id"] for part in parts if part["slot"] == slot and part["choice"] == choice]
            for choice in kit.SPEC["options"][option]
        }
        assert all(ids or choice in ("none", "bare") for choice, ids in choices[option].items())
    manifest = {
        "version": 1,
        "shared_model": "char_toon_roster.glb",
        "blender_library": "Character-Parts.blend",
        "slots": SLOT_TITLES,
        "exclusive_accessory_groups": EXCLUSIVE_GROUPS,
        "face_accessories": FACE_ACCESSORIES,
        "clipping_report": "clipping_report.json",
        "sampled_collision_pairs": [record["parts"] for record in clipping],
        "parts": parts,
        "option_parts": choices,
        "default_options": kit.SPEC["default"]["options"],
        "sliders": {
            name: {"min": bounds[0], "max": bounds[1], "default": bounds[2]}
            for name, bounds in kit.SPEC["sliders"].items()
        },
        "default_colors": kit.SPEC["colors"],
        "animations": {
            name: {
                "loop": clip["loop"],
                "duration_seconds": (clip["length"] if clip["loop"] else clip["length"] - 1) / kit.FPS,
                "group": uses.get(name, ("performance", ""))[0],
                "description": uses.get(name, ("performance", ""))[1],
                "events": {event: (frame - 1) / kit.FPS for event, frame in events.get(name, {}).items()},
            }
            for name, clip in clips.items()
        },
    }
    output.write_text(json.dumps(manifest, indent=2) + "\n", encoding="utf-8")


def build_library(kit, output, clips, uses, events, model_nodes, clipping):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    stage, camera = kit.setup_stage()
    rest_local, rest_world = kit.rest_tables()
    armature = kit.make_armature_data(rest_world)
    source = kit.Character("", armature, rest_local, rest_world, scene.collection, controls=False)
    entries = catalog(kit, source)
    write_manifest(kit, entries, clips, uses, events, output / "parts_catalog.json", model_nodes, clipping)
    slots = defaultdict(list)
    for part, obj in entries:
        slots[part["slot"]].append((part, obj))

    for row, (slot, title) in enumerate(SLOT_TITLES.items()):
        collection = bpy.data.collections.new(title)
        scene.collection.children.link(collection)
        z = -row * .86
        kit.add_label(stage, title.upper(), 3.05, size=.17, z=z - .04)
        for column, (part, original) in enumerate(slots[slot]):
            mesh = original.data.copy()
            center = sum((vertex.co for vertex in mesh.vertices), Vector()) / len(mesh.vertices)
            mesh.transform(Matrix.Translation(-center), shape_keys=True)
            obj = bpy.data.objects.new(part["id"], mesh)
            collection.objects.link(obj)
            if part["slot"] == "prop":
                mesh.transform(Matrix.Rotation(pi / 2, 4, "X"))
            if mesh.shape_keys:
                weights = part.get("identity_morphs", {})
                for key in list(mesh.shape_keys.key_blocks)[1:]:
                    key.value = weights.get(key.name, 0.0)
            # Normalize only the catalog display size. Mesh dimensions remain in meters.
            bpy.context.view_layer.update()
            obj.scale *= .5 / max(obj.dimensions)
            obj.location = (2.0 - column * .98, 0, z + .06)
            obj["joint"] = part["joint"]
            obj["part_id"] = part["id"]
            obj.asset_mark()
            obj.asset_data.description = f"{title} / {part['label']}. Joint: {part['joint']}"
            obj.asset_data.tags.new(slot)
            kit.add_label(stage, part["label"], obj.location.x, size=.108, z=z - .31)
    bpy.data.collections.remove(source.coll)
    for ob in [source.arm, *source.meshes.values(), source.clipboard]:
        bpy.data.objects.remove(ob, do_unlink=True)

    middle = -(.86 * (len(SLOT_TITLES) - 1)) / 2
    kit.aim(camera, (0.2, 18, middle), (0.2, 0, middle), 70)
    camera.data.type = "ORTHO"
    camera.data.ortho_scale = 15.6
    scene.render.resolution_x, scene.render.resolution_y = 1320, 2200
    for screen in bpy.data.screens:
        for area in screen.areas:
            if area.type == "VIEW_3D":
                area.spaces.active.region_3d.view_perspective = "CAMERA"
                area.spaces.active.shading.color_type = "MATERIAL"
                area.spaces.active.overlay.show_overlays = False
    bpy.context.preferences.filepaths.save_version = 0
    assets = {obj.name for obj in scene.objects if obj.type == "MESH" and obj.asset_data}
    assert assets == {part["id"] for part, _ in entries}
    bpy.ops.wm.save_as_mainfile(filepath=str(output / "Character-Parts.blend"), compress=True)
    kit.render(str(output / "Parts-Preview.png"), 1320, 2200)
    print(f"Verified {len(entries)} separate Blender part objects", flush=True)
