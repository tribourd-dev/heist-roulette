# Blender (headless) processing for the NPC stand-in models, kept for reproducibility:
# merges duplicate vertices, recalculates normals and decimates each mesh to the
# char_ budget (<=3,000 triangles), or drops meshes (animation-only files), then
# re-exports glTF with every action. Run (Blender 4.x/5.x, from outside the download folder):
#   blender -b --factory-startup --python tools/process_npc_models.py -- SRC.glb DST.glb RATIO KEEP_MESH
#   char_npc_m.glb:      AnimationLibrary_Godot_Standard.glb  0.2   1
#   char_npc_f.glb:      Mannequin_F.glb                      0.19  1
#   npc_anims_extra.glb: UAL2_Standard.glb                    1     0
# Sources: Quaternius' Universal Animation Library 1 and 2 (CC0), docs/ASSET_MANIFEST.md.
import bpy, sys
a = sys.argv[sys.argv.index("--") + 1:]
src, dst, ratio, keep_mesh = a[0], a[1], float(a[2]), a[3] == "1"
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=src)
for o in list(bpy.data.objects):
    if o.type == "MESH" and o.name.startswith("Icosphere"):
        bpy.data.objects.remove(o, do_unlink=True)
for o in list(bpy.data.objects):
    if o.type != "MESH":
        continue
    if not keep_mesh:
        bpy.data.objects.remove(o, do_unlink=True)
        continue
    bpy.context.view_layer.objects.active = o
    o.select_set(True)
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.mesh.remove_doubles(threshold=0.0005)
    bpy.ops.mesh.normals_make_consistent(inside=False)
    bpy.ops.object.mode_set(mode="OBJECT")
    m = o.modifiers.new("dec", "DECIMATE")
    m.ratio = ratio
    m.use_collapse_triangulate = True
    while o.modifiers[0].name != "dec":
        bpy.ops.object.modifier_move_up(modifier="dec")
    bpy.ops.object.modifier_apply(modifier="dec")
    tris = sum(len(p.vertices) - 2 for p in o.data.polygons)
    print("TRIS", o.name, tris)
print("ACTIONS", len(bpy.data.actions))
bpy.ops.export_scene.gltf(filepath=dst, export_format="GLB", export_animations=True, export_animation_mode="ACTIONS", export_skins=True)
print("EXPORTED", dst)
