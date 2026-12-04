"""Rebuild the Grand Bank's animated desk machines (bill counter, mail
date press, tube dispatch, bundle bander) into assets/models/grand_bank/*.glb.

Dev tool, optional: blender -b --factory-startup -P tools/build_grand_bank_machines.py
(Blender 5.3; docs/DEPENDENCIES.md). The GLBs are rebuilt from this script alone.
Set HR_BLEND_OUT=<folder> to also save each machine's .blend there: source art
stays outside the repo (docs/ROADMAP.md section 4).
Made by the owner with Codex, 2026-12-02.
"""
import os
from pathlib import Path
from math import radians, sin, cos, pi

import bpy

OUT = Path(__file__).resolve().parents[1] / "assets/models/grand_bank"
OUT.mkdir(parents=True, exist_ok=True)
SOURCE = Path(os.environ["HR_BLEND_OUT"]) if os.environ.get("HR_BLEND_OUT") else None
bpy.context.preferences.filepaths.save_version = 0
palette = {}
for name, rgb in {
    "Enamel": (0.037, 0.19, 0.15), "Ivory": (0.85, 0.75, 0.52),
    "Rubber": (0.026, 0.035, 0.038), "Brass": (0.66, 0.38, 0.10),
    "Note": (0.48, 0.72, 0.38), "Ink": (0.12, 0.32, 0.17),
    "Wax": (0.58, 0.09, 0.055), "Paper": (0.90, 0.82, 0.63),
}.items():
    mat = bpy.data.materials.new(name)
    mat.diffuse_color = (*rgb, 1)
    mat.use_nodes = True
    shader = mat.node_tree.nodes.get("Principled BSDF")
    shader.inputs["Base Color"].default_value = (*rgb, 1)
    shader.inputs["Metallic"].default_value = 0.62 if name == "Brass" else 0.05
    shader.inputs["Roughness"].default_value = 0.39 if name == "Enamel" else 0.52
    palette[name] = mat


def reset(end):
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.object.delete(use_global=False)
    scene = bpy.context.scene
    scene.frame_start, scene.frame_end = 1, end
    scene.render.fps = 24
    scene.frame_set(1)


def finish(name, material, bevel):
    obj = bpy.context.object
    obj.name = name
    obj.data.materials.append(palette[material])
    if bevel:
        mod = obj.modifiers.new("Rounded edges", "BEVEL")
        mod.width, mod.segments = bevel, 3
        bpy.ops.object.modifier_apply(modifier=mod.name)
        obj.modifiers.new("Face normals", "WEIGHTED_NORMAL")
        bpy.ops.object.modifier_apply(modifier="Face normals")
    return obj


def box(name, xyz, size, material, bevel=0.008):
    bpy.ops.mesh.primitive_cube_add(size=1, location=xyz)
    bpy.context.object.dimensions = size
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    return finish(name, material, bevel)


def cylinder(name, xyz, radius, height, material, angle=None, vertices=24):
    bpy.ops.mesh.primitive_cylinder_add(vertices=vertices, radius=radius, depth=height, location=xyz)
    obj = finish(name, material, min(0.005, height / 4))
    if angle:
        obj.rotation_euler = angle
    return obj


def assembly(name, objects):
    bpy.ops.object.select_all(action="DESELECT")
    for obj in objects:
        obj.select_set(True)
    bpy.context.view_layer.objects.active = objects[0]
    bpy.ops.object.join()
    objects[0].name = name
    return objects[0]


def export(name):
    fixed = [obj for obj in bpy.context.scene.objects if not obj.animation_data]
    assembly("Housing", fixed)
    bpy.context.scene.frame_set(1)
    if SOURCE is not None:
        SOURCE.mkdir(parents=True, exist_ok=True)
        bpy.ops.wm.save_as_mainfile(filepath=str(SOURCE / (name + ".blend")), compress=True)
    # One clip for the whole machine (the game loops it), not one per moving part.
    bpy.ops.export_scene.gltf(filepath=str(OUT / (name + ".glb")), export_format="GLB",
                              export_animation_mode="SCENE", export_anim_scene_split_object=False,
                              export_frame_range=True,
                              export_frame_step=1, export_cameras=False, export_lights=False)


def banknote():
    # A bowed sheet with a printed frame, portrait and four corner marks.
    verts, faces, colors = [], [], []
    for j in range(9):
        for i in range(19):
            verts.append(((i / 18 - 0.5) * 0.255, (j / 8 - 0.5) * 0.128,
                          0.012 * sin(pi * j / 8)))
    for j in range(8):
        for i in range(18):
            a = j * 19 + i
            faces.append((a, a + 1, a + 20, a + 19))
            printed = (i in (1, 16) or j in (1, 6)) and 0 < i < 17 and 0 < j < 7
            printed |= ((i - 8.5) / 2.2) ** 2 + ((j - 3.5) / 2) ** 2 < 1
            colors.append(int(printed))
    mesh = bpy.data.meshes.new("Curled bill")
    mesh.from_pydata(verts, [], faces)
    for mat in ("Note", "Ink"):
        mesh.materials.append(palette[mat])
    for poly, color in zip(mesh.polygons, colors):
        poly.material_index = color
    obj = bpy.data.objects.new("Flipping bill", mesh)
    bpy.context.collection.objects.link(obj)
    return obj


def counter():
    reset(25)
    box("Machine foot", (0, 0, .035), (.53, .43, .07), "Rubber", .022)
    box("Cast body", (0, .015, .11), (.52, .42, .15), "Enamel", .033)
    for x in (-.214, .214):
        box("Hopper cheek", (x, .045, .236), (.075, .30, .22), "Ivory", .026)
    box("Feed hood", (0, .112, .267), (.38, .15, .16), "Enamel", .025)
    cylinder("Feed roller", (0, .018, .23), .046, .36, "Rubber", (0, pi/2, 0))
    box("Output stack", (0, -.122, .192), (.258, .133, .03), "Note")
    for x in (-.09, 0, .09):
        box("Indicator lens", (x, .102, .35), (.05, .034, .009), "Brass", .004)
    for shift in (0, 8, 16):
        bill = banknote()
        for f in range(1, 26):
            t = ((f - 1 + shift) % 24) / 24
            bill.location = (0, .059 - .188 * t, .228 + .125 * sin(pi*t) - .023*t)
            bill.rotation_euler.x = radians(65 - 73*t)
            bill.scale = (1, 1, 1) if 0.04 < t < .96 else (0.015, 0.015, 1)
            for path in ("location", "rotation_euler", "scale"):
                bill.keyframe_insert(data_path=path, frame=f)
    export("bill_counter")


def post_press():
    reset(61)
    box("Foot", (0, 0, .05), (.66, .49, .10), "Enamel", .026)
    box("Platen", (0, -.065, .108), (.54, .29, .023), "Brass")
    box("Envelope pile", (0, -.065, .14), (.37, .21, .043), "Paper")
    box("Spine", (0, .17, .32), (.14, .13, .57), "Enamel", .023)
    box("Press head", (0, .042, .57), (.24, .38, .16), "Enamel", .026)
    ram = assembly("Stamp ram", [
        cylinder("Piston", (0, -.066, .412), .04, .32, "Brass"),
        box("Die", (0, -.066, .255), (.18, .12, .046), "Rubber")])
    rest = ram.location.z
    for f, down in ((1,0),(14,0),(17,.070),(21,.070),(27,0),(61,0)):
        ram.location.z = rest - down
        ram.keyframe_insert(data_path="location", frame=f)
    for side in (-1, 1):
        box("Mail tray", (side*.46, -.064, .068), (.35,.27,.136), "Ivory", .014)
        box("Sorted letters", (side*.46, -.064, .148), (.32,.20,.024), "Paper")
    letter = assembly("Envelope feed", [
        box("Letter", (0,-.066,.164), (.32,.20,.006), "Paper", .002),
        box("Postage seal", (.123,-.116,.169), (.045,.034,.004), "Wax", .001)])
    for f,x in ((1,-.46),(8,0),(23,0),(31,.46),(54,.46),(55,-.46),(61,-.46)):
        letter.location.x = x
        # The empty return happens inside the tray between batches.
        letter.scale = (.015,.015,1) if 53 <= f <= 55 else (1,1,1)
        for path in ("location", "scale"):
            letter.keyframe_insert(data_path=path, frame=f)
    export("post_press")


def tube_station():
    reset(97)
    box("Switchboard", (0,.06,.65), (.74,.14,1.30), "Enamel", .04)
    # Origin is 0.92 m above the floor. The next slab starts at 3.50 m.
    floor, ceiling = -0.92, 2.58
    axis_y = -0.16
    glass = bpy.data.materials.new("Clear aqua glass")
    glass.use_nodes = True
    glass.surface_render_method = "BLENDED"
    glass.use_backface_culling = True
    shader = glass.node_tree.nodes.get("Principled BSDF")
    shader.inputs["Base Color"].default_value = (0.44, 0.81, 0.85, 1)
    shader.inputs["Roughness"].default_value = 0.15
    shader.inputs["Alpha"].default_value = 0.24
    bpy.ops.mesh.primitive_cylinder_add(vertices=32, radius=0.113, depth=ceiling-floor,
                                        end_fill_type="NOTHING",
                                        location=(0, axis_y, (floor+ceiling)/2))
    pipe = bpy.context.object
    pipe.name = "Glass riser"
    pipe.data.materials.append(glass)
    for face in pipe.data.polygons:
        face.use_smooth = True
    for z in (floor + 0.04, ceiling - 0.04):
        cylinder("Pipe flange", (0,axis_y,z), .17,.08,"Brass")
    for z in (.19,1.11):
        cylinder("Terminal bell", (0,axis_y,z), .14,.32,"Brass")
        cylinder("Collar", (0,axis_y,z), .151,.052,"Rubber")
    for x in (-.117,.117):
        # Thin rods: 16 sides (under the bevel's 30 degree limit, so unbevelled) and a
        # 32-sided riser keep the machine inside the 5,000-triangle budget.
        cylinder("Guide", (x,axis_y+.085,.65), .015,.72,"Brass", vertices=16)
    carrier = assembly("Dispatch capsule", [
        cylinder("Carrier", (0,axis_y,.65), .08,.17,"Ivory"),
        cylinder("Band", (0,axis_y,.65), .083,.043,"Wax")])
    for f,z in ((1,floor+.13),(15,floor+.13),(32,ceiling-.13),
                (55,ceiling-.13),(74,floor+.13),(97,floor+.13)):
        carrier.location.z = z
        carrier.keyframe_insert(data_path="location", frame=f)
    # The gauge kicks as a carrier leaves and settles while it is parked.
    gauge = (.226,-.049,.82)
    cylinder("Gauge rim", gauge, .092,.045,"Brass",(pi/2,0,0))
    cylinder("Gauge face", (.226,-.079,.82), .077,.017,"Ivory",(pi/2,0,0))
    needle = box("Pressure needle", (.226,-.092,.82), (.095,.009,.012),"Wax", .003)
    for f,angle in ((1,-34),(15,-34),(18,47),(25,12),(44,-34),(55,-34),(58,48),(70,5),(83,-34),(97,-34)):
        needle.rotation_euler.y = radians(angle)
        needle.keyframe_insert(data_path="rotation_euler", frame=f)
    export("tube_dispatch")


def bundle_bander():
    reset(73)
    box("Cast base", (0,0,.035), (.52,.39,.07), "Enamel", .022)
    box("Rubber feed bed", (0,-.042,.079), (.37,.29,.023), "Rubber")
    box("Arch crown", (0,.008,.307), (.34,.099,.061), "Enamel", .014)
    for x in (-.147,.147):
        box("Side frame", (x,.008,.187), (.061,.101,.238), "Enamel", .014)
        cylinder("Frame cap", (x,-.045,.275), .015,.015,"Brass",(pi/2,0,0))
    cylinder("Paper reel", (.202,.092,.192), .069,.068,"Paper",(0,pi/2,0))
    cylinder("Reel hub", (.24,.092,.192), .035,.02,"Brass",(0,pi/2,0))
    box("Tape guide", (.132,.092,.267), (.140,.037,.009),"Paper",.001)
    box("Outgoing tray", (0,-.158,.081), (.305,.100,.026),"Brass",.008)
    bundle = assembly("Cash stack", [
        box("Note layer", (0,0,.012*i), (.212,.105,.010),
            "Note" if i % 2 else "Paper", .001) for i in range(5)])
    band = assembly("Bundle wrapper", [
        box("Band top", (0,0,.052), (.052,.111,.004),"Ivory",.001),
        *[box("Fold", (0,y,.027), (.052,.004,.052),"Ivory",.001)
          for y in (-.054,.054)]])
    band.parent = bundle
    jaw = box("Press shoe", (0,.008,.236), (.14,.105,.042),"Brass",.01)
    piston = cylinder("Press link", (0,.008,.264), .022,.119,"Brass")
    jaw = assembly("Binding head", [jaw,piston])
    for frame,y,z in ((1,.111,.056),(6,.111,.097),(20,.008,.098),(39,.008,.098),
                      (57,-.144,.097),(61,-.144,.056),(67,-.144,.056),(68,.111,.056),(73,.111,.056)):
        bundle.location = (0,y,z)
        bundle.keyframe_insert(data_path="location",frame=frame)
    for frame,z in ((1,.236),(20,.236),(29,.167),(34,.167),(42,.236),(73,.236)):
        jaw.location.z = z
        jaw.keyframe_insert(data_path="location",frame=frame)
    for frame,z in ((1,-.064),(29,-.064),(30,.003),(63,.003),(64,-.064),(73,-.064)):
        band.location = (0,0,z)
        band.keyframe_insert(data_path="location",frame=frame)
    export("bundle_bander")


def laundry_washer():
    reset(121)
    box("Rubber feet", (0,0,.025), (.61,.59,.05),"Rubber",.015)
    box("Enamel cabinet", (0,.017,.453), (.641,.601,.835),"Enamel",.029)
    box("Ivory fascia", (0,-.288,.790), (.61,.071,.151),"Ivory",.014)
    for x in (-.225,.225):
        cylinder("Programme knob", (x,-.331,.787),.032,.035,"Brass",(pi/2,0,0))
    box("Programme line", (0,-.33,.79),(.277,.012,.044),"Rubber",.008)
    for x in (-.071,0,.071):
        box("Indicator", (x,-.338,.791),(.025,.013,.012),"Note",.002)
    # Layered gasket, recessed opening, and chrome door rim.
    for radius,depth,y,material in ((.259,.036,-.314,"Brass"),
                                    (.228,.043,-.331,"Rubber"),
                                    (.204,.012,-.346,"Rubber")):
        cylinder("Door seat", (0,y,.42),radius,depth,material,(pi/2,0,0),48)
    drum = cylinder("Drum face",(0,-.359,.42),.199,.014,"Enamel",(pi/2,0,0),48)
    bpy.ops.object.transform_apply(location=False,rotation=True,scale=False)
    pieces = [drum]
    for n in range(20):
        angle = n*2*pi/20
        pieces.append(cylinder("Drum perforation",(.177*sin(angle),-.371,.42+.177*cos(angle)),
                               .006,.007,"Brass",(pi/2,0,0),12))
    for x,z,angle,tint in ((-.075,.38,-24,"Wax"),(.071,.433,34,"Paper"),(-.014,.478,72,"Note")):
        cloth = box("Tumbling cloth",(x,-.373,z),(.138,.022,.087),tint,.011)
        cloth.rotation_euler.y = radians(angle)
        pieces.append(cloth)
    drum = assembly("Washer drum",pieces)
    for frame,turns,y in ((1,0,-.359),(12,0.3,-.359),(30,1.5,-.359),(48,3.8,-.359),
                          (64,5.7,-.359),(75,6.1,-.358),(79,5.96,-.360),
                          (85,6.05,-.359),(94,6,-.359),(121,6,-.359)):
        drum.rotation_euler.y = turns*2*pi
        drum.location.y = y
        for channel in ("rotation_euler","location"):
            drum.keyframe_insert(data_path=channel,frame=frame)
    glass = bpy.data.materials.new("Tinted washer glass")
    glass.use_nodes = True
    glass.surface_render_method = "BLENDED"
    glaze = glass.node_tree.nodes.get("Principled BSDF")
    glaze.inputs["Base Color"].default_value = (.25,.54,.58,1)
    glaze.inputs["Alpha"].default_value = .19
    glaze.inputs["Roughness"].default_value = .24
    bpy.ops.mesh.primitive_cylinder_add(vertices=48,radius=.205,depth=.012,
                                        location=(0,-.393,.42),rotation=(pi/2,0,0))
    bpy.context.object.name = "Door glass"
    bpy.context.object.data.materials.append(glass)
    box("Door grip",(.219,-.390,.42),(.052,.068,.122),"Ivory",.012)
    export("laundry_washer")


counter()
post_press()
tube_station()
bundle_bander()
laundry_washer()

