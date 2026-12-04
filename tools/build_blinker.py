"""Run Blender in background with -t 4 --python build_blinker.py -- OUTPUT MASK_GLB."""
import bpy
import json
import math
import sys
from pathlib import Path
from mathutils import Vector

args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
out = Path(args[0] if args else ".").resolve()
out.mkdir(parents=True, exist_ok=True)
mask_path = Path(args[1]).resolve() if len(args)>1 else out / "mask_plain.glb"

def aim(obj, target):
    obj.rotation_euler = (Vector(target)-obj.location).to_track_quat("-Z","Y").to_euler()

def build(name, head_width, spacing, lift, belt_color):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    mats = {}
    def mat(name, color):
        if name not in mats:
            m = bpy.data.materials.new(name)
            m.diffuse_color = (*color,1)
            m.use_nodes = True
            bsdf = m.node_tree.nodes.get("Principled BSDF")
            bsdf.inputs["Base Color"].default_value = m.diffuse_color
            bsdf.inputs["Roughness"].default_value = .57
            mats[name] = m
        return mats[name]

    arm = bpy.data.armatures.new("Shared Goon Skeleton")
    rig = bpy.data.objects.new("Blinker Rig",arm)
    scene.collection.objects.link(rig)
    rig.show_in_front = True
    bpy.context.view_layer.objects.active = rig
    rig.select_set(True)
    bpy.ops.object.mode_set(mode="EDIT")
    def bone(name, pos, parent=None):
        b = arm.edit_bones.new(name)
        b.head = pos
        b.tail = Vector(pos) + Vector((0,.14,0))
        if parent:
            b.parent = arm.edit_bones[parent]
    bone("Root",(0,0,0))
    bone("Torso",(0,0,.71),"Root")
    bone("Head",(0,0,1.44),"Root")
    for tag, side in (("L",1),("R",-1)):
        bone("Mitt."+tag,(side*.51,-.11,.76),"Root")
        bone("Shoe."+tag,(side*.20,-.055,.105),"Root")
        eye = (side*.115,-.217 if side>0 else -.225,1.54 + side*.042)
        bone("Eye."+tag,eye,"Head")
        bone("Gaze."+tag,eye,"Eye."+tag)
        bone("Blink."+tag,eye,"Eye."+tag)
        bone("Brow."+tag,(side*.12,-.213,1.68 + side*.04),"Head")
        bone("ToolSocket."+tag,(side*.51,-.20,.78),"Mitt."+tag)
    bone("MaskSocket",(0,-.06,1.46),"Head")
    bpy.ops.object.mode_set(mode="OBJECT")
    bpy.context.view_layer.update()

    def attach(obj, part):
        transform = obj.matrix_world.copy()
        obj.parent = rig
        obj.parent_type = "BONE"
        obj.parent_bone = part
        obj.matrix_world = transform

    def shape(name, loc, size, material, part, cube=False):
        if cube:
            bpy.ops.mesh.primitive_cube_add(size=2,location=loc)
        else:
            bpy.ops.mesh.primitive_uv_sphere_add(segments=32,ring_count=16,location=loc)
        obj = bpy.context.object
        obj.name = name
        obj.scale = size
        bpy.ops.object.transform_apply(location=False,rotation=False,scale=True)
        if cube:
            mod = obj.modifiers.new("Rounded corners","BEVEL")
            mod.width = min(size)*.52
            mod.segments = 3
            bpy.ops.object.modifier_apply(modifier=mod.name)
            mod = obj.modifiers.new("Face normals","WEIGHTED_NORMAL")
            bpy.ops.object.modifier_apply(modifier=mod.name)
        for poly in obj.data.polygons:
            poly.use_smooth = True
        obj.data.materials.append(material)
        attach(obj,part)
        return obj

    peach = mat("Skin",(.83,.42,.248))
    white = mat("Eye white",(.97,.92,.79))
    black = mat("Pupil and mouth",(.018,.012,.021))
    navy = mat("Charcoal workwear",(.075,.085,.125))
    sole = mat("Rubber soles",(.031,.025,.039))
    gold = mat("Buckle",(.69,.39,.107))
    stripe = mat("Player belt color",belt_color)
    shape("Bean Torso",(0,0,.73),(.337,.224,.455),navy,"Torso")
    shape("Belt Stripe",(0,0,.65),(.344,.234,.059),stripe,"Torso",True)
    shape("Brass Belt Buckle",(0,-.237,.65),(.088,.019,.052),gold,"Torso",True)
    shape("Buckle Center",(0,-.253,.65),(.049,.012,.027),stripe,"Torso",True)
    face = shape("Head Width",(0,0,1.45),(.245,.23,.357),peach,"Head")
    face.scale.x = head_width
    hair = shape("Side Part",(0,.023,1.745),(.206*head_width,.189,.075),black,"Head")
    hair.rotation_euler.y = -.20
    shape("Little Mouth",(0,-.199,1.312),(.058,.024,.014),black,"Head",True)
    for tag, side in (("L",1),("R",-1)):
        center = Vector((side*.115*spacing,-.217 if side>0 else -.225,1.54+side*.042))
        size = .101 if side>0 else .086
        shape("Eye White."+tag,center,(size, size*.88, size),white,"Blink."+tag)
        shape("Pupil."+tag,center+Vector((side*.013,-size*.84,.008)),(.025,.016,.027),black,"Gaze."+tag)
        brow = shape("Brow."+tag,(side*.12*spacing,-.216,1.68+side*.04),(.064,.016,.018),black,"Brow."+tag,True)
        brow.rotation_euler.y = side*.14
        shape("Mitten."+tag,(side*.51,-.11,.76),(.114,.132,.133),navy,"Mitt."+tag)
        shape("Thumb."+tag,(side*.43,-.17,.779),(.058,.087,.062),navy,"Mitt."+tag)
        shoe = shape("Shoe."+tag,(side*.2,-.055,.105),(.128,.201,.103),sole,"Shoe."+tag,True)
        shoe.rotation_euler.z = side*.095
        shape("Heel Stripe."+tag,(side*.2,.146,.118),(.065,.008,.025),stripe,"Shoe."+tag,True)

    bpy.ops.object.select_all(action="DESELECT")
    costume=[]
    if mask_path.is_file():
        bpy.ops.import_scene.gltf(filepath=str(mask_path))
        costume = [obj for obj in bpy.context.selected_objects if obj.type=="MESH"]
        for i,obj in enumerate(costume):
            obj.name = "LockerMask_plain_" + str(i)
            obj.parent = None
            obj.rotation_euler = (0,0,math.pi)
            obj.location = (0,-.065,1.46)
            obj.scale = (.62*head_width,.62,.73)
            bpy.context.view_layer.update()
            attach(obj,"MaskSocket")
    def key(bone_name, channel, value, frame):
        obj = rig.pose.bones[bone_name]
        obj.rotation_mode = "XYZ"
        setattr(obj,channel,value)
        obj.keyframe_insert(channel,frame=frame,group=bone_name)

    for frame, gaze, yaw, blink, wink in [(1,0,0,1,1),(10,-.30,0,1,1),(21,-.34,.21,1,1),
            (28,-.34,.26,.10,1),(31,-.34,.26,1,.13),(34,-.34,.26,1,1),(47,0,.06,1,1),(60,0,0,1,1)]:
        key("Head","rotation_euler",(.025*abs(yaw),0,yaw),frame)
        for tag,turn,lid in [("L",gaze,blink),("R",gaze*.68,wink)]:
            key("Gaze."+tag,"rotation_euler",(0,0,turn),frame)
            key("Blink."+tag,"scale",(1,1,lid),frame)
            key("Gaze."+tag,"scale",(1,1,lid),frame)
        key("Brow.L","location",(0,0,abs(yaw)*lift),frame)

    rig.animation_data.action.name = "Suspicious Side-Eye"
    scene.frame_start = 1
    scene.frame_end = 60
    scene.render.fps = 24
    scene.frame_set(1)
    for obj in costume:
        obj.hide_set(True)
        obj.hide_render = True

    bpy.ops.object.select_all(action="DESELECT")
    for obj in [rig]+list(rig.children):
        if obj not in costume:
            obj.select_set(True)
    bpy.context.view_layer.objects.active = rig
    bpy.ops.export_scene.gltf(filepath=str(out/f"Blinker-{name}.glb"),use_selection=True,
                              export_animations=True,export_materials="EXPORT")
    if costume and name=="Classic":
        bpy.ops.object.select_all(action="DESELECT")
        for obj in costume:
            obj.hide_set(False)
            obj.select_set(True)
        rig.select_set(True)
        bpy.ops.export_scene.gltf(filepath=str(out/"Blinker-Locker-Mask.glb"),use_selection=True,
                                  export_animations=False)
        for obj in costume:
            obj.hide_set(True)

    studio = bpy.data.collections.new("Preview Studio")
    scene.collection.children.link(studio)
    cam = bpy.data.objects.new("Preview Camera",bpy.data.cameras.new("Preview Lens"))
    studio.objects.link(cam)
    cam.location = (1.85,-5.2,2.14)
    aim(cam,(0,0,.99))
    cam.data.type="ORTHO"
    cam.data.ortho_scale=2.35
    scene.camera=cam
    scene.render.engine = "BLENDER_WORKBENCH"
    scene.display.shading.light = "STUDIO"
    scene.display.shading.color_type = "MATERIAL"
    scene.display.shading.show_shadows = True
    scene.display.shading.show_cavity = True
    scene.display.shading.cavity_type = "BOTH"
    scene.display.shading.background_type = "WORLD"
    scene.world = bpy.data.worlds.new("Warm Paper")
    scene.world.color = (.33,.28,.24)
    scene.render.resolution_x=660
    scene.render.resolution_y=720
    scene.render.resolution_percentage=100
    scene.render.image_settings.file_format="PNG"
    for screen in bpy.data.screens:
        for area in screen.areas:
            if area.type=="VIEW_3D":
                area.spaces.active.region_3d.view_perspective="CAMERA"
                area.spaces.active.shading.color_type="MATERIAL"
    bpy.ops.object.select_all(action="DESELECT")
    rig.select_set(True)
    bpy.context.view_layer.objects.active=rig
    scene.frame_set(1)
    bpy.ops.wm.save_as_mainfile(filepath=str(out/f"Blinker-{name}.blend"))
    for frame,label in [(1,"neutral"),(21,"side-eye")]:
        scene.frame_set(frame)
        scene.render.filepath=str(out/f"{name}-{label}.png")
        bpy.ops.render.render(write_still=True)

for config in [("Classic",.88,.86,.105,(.41,.147,.67)),
               ("Wide",1.24,1.38,.16,(.12,.57,.42))]:
    build(*config)
