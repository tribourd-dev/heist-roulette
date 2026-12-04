Heist Roulette | Blinker first pass
===================================

Open Blinker-Classic.blend or Blinker-Wide.blend in Blender 4.3 or later.
Press Space in the viewport or scrub frames 1–60 for Suspicious Side-Eye.
The pupils move first, then the head turns, then the independent blinks fire.

Customize in Blender
--------------------
Head Width is the face mesh. Adjust its local X scale in Object Mode.
In Pose Mode adjust Eye.L and Eye.R along X for spacing. Each Eye bone moves
both its Gaze and Blink children, so the animation follows the changed setup.
Move the Brow.L and Brow.R mesh objects to keep the eyebrows above the eyes.
To inspect the locker mask, unhide LockerMask_plain_0 in the Outliner.
Hide it again to see the face. The mask fit is a prototype.

Control mapping
---------------
Head             Head turn and tilt
Eye.L / Eye.R    Resting eye placement
Gaze.L / Gaze.R  Pupil rotation and blink synchronization
Blink.L / Blink.R Eyewhite compression
Brow.L / Brow.R  Eyebrow movement
Torso            Outfit and player-colored belt geometry
Mitt.L / Mitt.R  Floating hand poses
Shoe.L / Shoe.R  Floating foot poses
ToolSocket.R     Right-hand tool anchor
MaskSocket       Mask anchor on the head

The .glb files use the same joint names. In Godot, those names are on
Skeleton3D. Attach held tools with BoneAttachment3D at ToolSocket.R.
For runtime cosmetics, use the skeleton poses and material overrides.
The locker-mask export is a reference asset with the rig and mask mesh.
Use the game's existing locker-mask mesh at MaskSocket for integration.

Regenerate in your project folder (PowerShell)
---------------------------------------------
& "<path-to-blender.exe>" --background --threads 4 --python "<path-to-build_blinker.py>" -- "<output-folder>" "assets/models/shared/mask_plain.glb"

The script starts a clean Blender scene in a separate process. Use a new
output folder for each run. Adjust the two presets at the bottom of the
script to generate different head widths and eye spacing.

Verification
------------
Both Blender presets saved and rendered in the workspace. Godot loaded
both GLB scenes, imported the 2.5-second clip, and moved both faces through
the clip. The separate mask GLB loaded in the same import test. This is
a standalone art prototype. The game character selection UI and live
character replacement are future integration work.
