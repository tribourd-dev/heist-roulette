# Customizable heist masks

The crew now defaults to goofy masks on two modular shells. **Goofball** has a rounded outline and mismatched eyes. **Lunchbox** has a boxy outline and a deadpan stare. The original Nightshift, Riveter, Breather and Patchwork masks remain selectable as fixed designs.

| Slot | Choices |
| --- | --- |
| Shell | Goofball, Lunchbox |
| Brows | Alarmed, unibrow, confused, none |
| Nose | Squeaker, pickle, button, none |
| Mouth | Bucktooth, duckbill, gasp, none |
| Colors | Shell, eyes, brows, nose and mouth |

Choose a shell under `options.mask`. Set the three part choices under `mask_parts` and use hex colors under `mask_colors`. The defaults in `appearances` give Blinker a worried bucktooth grin, Foreman an alarmed gasp, Gulper a duckbill and Mix-up a pickle nose. The IDs and available choices are in `heist_catalog.json`. For example:

```json
{
  "options": {"mask": "lunchbox"},
  "mask_parts": {"brows": "unibrow", "nose": "pickle", "mouth": "duckbill"},
  "mask_colors": {"shell": "#395577", "nose": "#a4da54", "mouth": "#f99330"}
}
```

Open **Masked-Heist-Roster.blend** for the masked lineup. `mask_up` raises both hands and settles them. The catalog marks the reveal at frame 18 in Blender, or 0.567 seconds from the start of the exported clip. The other 17 shared animations are included.

## Godot handoff

Import `char_heist_roster.glb` and use the matching generated `toon_kit_spec.gd` in the Toon Kit project. Keep one `ToonKitSpec` class. Instantiate the imported scene and pass it with `heist_catalog.json` to `roster_preview.gd`'s `create()`. Call `heist_look.gd`'s `sync(kit, appearance, crew_color, catalog, body_state)` from the crew visual controller and when the player edits an appearance.

The adapter reads `body_state.masked`, changes the face and accessories as a group, and applies per-character mask colors. Casing restores the saved unmasked appearance. The live crew scene still needs to instantiate the Toon Kit roster to use these visuals in a heist.

## Verification and rebuild

`mask_fit_report.json` records cross-slot part intersections and motion clearance against visible torsos, gloves, belts and accessories. Motion checks sample the first, last and every third frame of all 18 clips. The cross-slot pieces move rigidly on the same joint. Their geometry relative to one another does not change with the animation. Decorative pieces are designed to sit partly inside the shell at their mounts.

```powershell
& D:\Blender\blender.exe --background --threads 4 --disable-autoexec --python-exit-code 1 --python .\tools\build_heist_roster.py
```

The builder reads the roster presets and writes to `art/heist-roster`. Use `-- --out <folder>` to preserve edits in another output copy.
