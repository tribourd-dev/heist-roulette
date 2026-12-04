# Modular character roster

Open **Character-Roster.blend** for the four editable rigs. Press Space to play the lineup. Each rig starts with its own preview action. Set another action in the Dope Sheet's Action Editor. The palette and proportions are independent of the animation, so all eight actions work on each rig.

| Character | Look | Preview action |
| --- | --- | --- |
| The Blinker | Tall body, wide asymmetrical eyes, side-swept hair and star pin | `side_eye.ctrl` |
| The Foreman | Barrel body, work gloves, hard hat, upside-down clipboard | `fake_confidence.ctrl` |
| The Gulper | Round silhouette, pin eyes, watch cap and a single tooth | `caught.ctrl` |
| The Mix-up | Wide face, hard hat, aviators, moustache and paired pouches | `idle.ctrl` |

## Customize a character

Copy a JSON file in `appearances` and give the file, `id` and `name` distinct values. Pick parts under `options`, set face proportions under `sliders`, and set hex colors under `colors`. For example, use `"headwear": "beanie"` and `"accessories": ["glasses", "satchel"]`. The shared Toon Kit's `SPEC` lists available parts and slider ranges.

The Blender rigs have gaze and per-pupil controls, independent lid controls on `ctrl_face`, mouth shapes, and mitt gestures. To make a new mesh option available in both Blender and Godot, add it to the upstream Toon Kit's option spec and mesh table, then regenerate its Godot spec. Use the existing sockets for one-off attachments. The Foreman's clipboard uses `socket_tool_l`. Face, headwear, chest and hip sockets are also available.

## Rebuild

The builder uses the existing Toon Kit source in the sibling `hr-charkit` checkout. Pass `--kit` after `--` if that checkout is elsewhere. Regenerating replaces the files in the output folder. Use a separate `--out` directory to preserve hand edits in an existing Blender file.

```powershell
& D:\Blender\blender.exe --background --threads 4 --disable-autoexec --python-exit-code 1 --python .\tools\build_character_roster.py
```

## Godot asset

`char_toon_roster.glb` contains the shared skeleton, option meshes and clips. The meshes are a parts library. Apply one appearance JSON through the existing `ToonKit` adapter to select visible parts, fit them and set colors. The belt color comes from the adapter's crew-color argument. `prop_clipboard.glb` is a separate socket attachment. The asset and all four presets were checked with the adapter in Godot. The live player and NPC scenes still use their existing character setup.

## Parts and animation library

Open `Character-Parts.blend` for 59 separate mesh objects, grouped by slot and marked as Blender assets. The shelf positions and display scales are for browsing. Use `char_toon_roster.glb` for the rigged, fitted versions, with geometry bound to the shared skeleton. The three mouths are separate Blender objects and share one morphable mouth in the GLB. `parts_catalog.json` maps each part ID to its mesh or morph, joint, slot and side. It also lists default options, slider ranges, colors and animation timing.

For a Godot customization preview in the Toon Kit project, load the GLB scene and catalog and call `roster_preview.gd`'s `create(model, catalog)` with a fresh scene instance. Add the returned kit to the viewport's scene, then call `apply(kit, appearance, crew_color, catalog)` when a choice changes. Brows, gloves and shoes also accept per-side overrides. For example, add this field to an appearance:

```json
{
  "side_options": {
    "brows": {"l": "arched", "r": "none"},
    "mitts": {"l": "oversized", "r": "work_glove"},
    "shoes": {"l": "stubby_boot", "r": "chunky_loafer"}
  }
}
```

The Blender lineup reads paired appearance options. The Godot preview adapter applies the optional per-side overrides and keeps the glove and tool socket fit correct for each hand. Parts such as glasses, eyebrows and hats use the existing fit and visibility rules.

| Use | Clips |
| --- | --- |
| Customization | `preview_inspect`, `preview_equip` |
| Locomotion | `idle`, `walk`, `run`, `sneak` |
| Hands and props | `interact`, `tool_use` |
| Emotes and reactions | `wave`, `celebrate`, `startled`, `side_eye`, `caught`, `fake_confidence`, `nervous` |
| Face checks | `blink`, `staggered_blink` |

Use the manifest's event times to swap a visible part during `preview_equip`, attach a prop at the grip beat in `interact`, or synchronize contact during `tool_use`. These are timing markers for the caller. The preview adapter sets loop modes and preserves appearance morphs during playback.

## Expanded options and clipping checks

New options include a watch cap, hard hat, side-swept hair, aviator frames, a star pin and a left-hip utility pouch. Use the included generated `toon_kit_spec.gd` in place of the Toon Kit project's existing spec when importing this version. Keep one `ToonKitSpec` class in that project.

The Blender build checks intersections between evaluated mesh triangles at sampled frames from all 17 clips. `clipping_report.json` lists the tested frame numbers and the first observed overlap for each pair. The scan covers hats, hair, and accessories against one another and against visible face parts and gloves. Designed attachments such as a hat resting on the scalp are excluded. Custom slider values and poses between samples can still produce clipping.

The Godot preview adapter prevents two items from occupying an eyewear or pin mount. The last selected item wins and the saved selection remains intact. Its return value includes `suppressed_accessories` and `sampled_collision_risks`. The risk list shows currently visible pairs that overlapped somewhere in the build's sampled outfits. It is a warning list, since the current proportions or pose may differ from the sample.

To test the fitted meshes of one saved appearance, including optional left/right choices, run:

```powershell
& D:\Blender\blender.exe --background --threads 4 --disable-autoexec --python-exit-code 1 --python .\tools\build_character_roster.py -- --check-appearance .\art\character-roster\appearances\mix.json
```

This writes `mix-fit.json` and leaves the Blender and GLB assets alone. The check uses the same sampled animation frames as the full build.
