# Toon character kit

A modular, customizable version of the cartoon body (`ToonBody`): one shared skeleton,
every option as its own mesh, a saved appearance per player, and reusable clips.
**Not wired into the game yet.** `ToonBody`, `ToonCrew` and `ToonNpc` still draw every
player and NPC; this pass is the kit, the lineup and the motion test for approval.

![Lineup, front](../screenshots/toon-kit-lineup-front.png)
![Lineup, three-quarter](../screenshots/toon-kit-lineup-three-quarter.png)
![Motion test, three frames per beat](../screenshots/toon-kit-motion-sheet.png)

Motion preview: `docs/screenshots/toon-kit-motion-test.mp4`. The same kit in Godot:
`docs/screenshots/toon-kit-godot.png`.

## Files

| File | What |
|---|---|
| `tools/blender/build_toon_kit.py` | The whole build, from an empty Blender file (about 95 s with renders, 12 s with `--no-render`) |
| `tools/blender/run.sh [--no-render\|--no-motion]` | Runs it (Blender 5.3; `BLENDER=/path` to override) |
| `tools/blender/toon_kit/appearances/*.json` | Example saved appearances: `blinker`, `foreman`, `gulper`, `mix` |
| `tools/blender/toon_kit/resolved.json` | Generated: where Blender puts every identity bone for those four (the Godot test compares) |
| `assets/models/shared/char_toon_kit.glb` | Generated: skeleton, 50 option meshes, 7 clips |
| `assets/models/shared/prop_clipboard.glb` | Generated: the Foreman's clipboard |
| `scripts/gameplay/toon_kit_spec.gd` | Generated: option ids, slider bounds, colours, bone and clip names (`ToonKitSpec.DATA`) |
| `scripts/gameplay/toon_kit.gd` | `ToonKit`: applies an appearance to the GLB, masks, sockets, gaze, the tooth rule |
| `tools/toon_kit_sheet.gd` | Godot lineup, beat frames and engine checks |
| `tests/unit/test_toon_kit.gd` | Appearance logic and Blender/Godot parity |
| `art/toon_kit/` (not in git) | `toon_kit.blend`, renders, `checks_blender.json`, `checks_godot.txt` |

`art/` holds a `.gdignore`, so Godot does not try to import the `.blend`.

## Matching the game

Measured against `ToonBody.pose_targets("idle")`, in Blender and again in Godot:

| | ToonBody | Kit default |
|---|---|---|
| Forward | -Z | -Z (no half-turn needed, unlike the mask models) |
| Head top | 1.75 m | 1.750 m |
| Belt | y 0.63 | y 0.630 |
| Feet | x ±0.18, y 0.07 | the same |
| Mitts | x ±0.50, y 0.72 | x ±0.565, y 0.72 (moved out so the thumb leaves a visible gap) |
| Mask | scale 0.62, offset (0, 0.02, -0.06) on the head | `socket_mask` carries the same scale and offset, times the head's size |

Every bone's rest axes are the game's axes, so `pose_targets()` numbers can be used as
bone offsets directly.

## Identity and performance

Two layers that never touch the same channel:

- **Identity** (saved): `*_id` and `socket_*` bones, `id_*` shape keys, which meshes
  show, colours. Set once by `ToonKit.apply(appearance, crew_colour)`.
- **Performance** (animated): every other bone and the `mouth_*` / `mitt_*` shape keys.
  Clips hold offsets from the character's own rest, so one clip fits every body.
  `ToonKit.neutral()` clears this layer and the saved face is what remains.

The belt strap is always the player's own colour (`crew_stripe` material); it is not part
of the saved appearance.

Mitt movement is scaled per body (`mitt_*_id` scales, `mitt_*_fit_id` undoes it for the
mesh), so a clip drawn for the default body keeps the mitts clear of a squat barrel with
oversized gloves.

## Blender control -> what Godot drives

| Blender control | Exported as |
|---|---|
| Bones `torso`, `head`, `mitt_l/r`, `foot_l/r` (move, turn, scale) | The same bones |
| `ctrl_gaze` (shared target) + `ctrl_pupil_l/r` (own offsets), limited to ±35° / ±25° | Baked rotation on `pupil_l`, `pupil_r`. Live in Godot: `ToonKit.look_at_point()` |
| `ctrl_face["blink_l/r"]`, `["squint_l/r"]` | Baked X rotation on `lid_up_l/r` (blink 130°, squint 45°) and `lid_low_l/r` (squint 30°) |
| Bones `brow_l`, `brow_r` (lift, tilt, pinch) | The same bones |
| Bones `eye_l`, `eye_r` (scale: pop) | The same bones |
| `ctrl_face["mouth_open"]`, `["mouth_purse"]` | Shape keys `mouth_open`, `mouth_purse` on mesh `m_mouth` |
| `ctrl_face["mouth_smile"]` (-1..1) | `mouth_smile` / `mouth_frown` |
| `ctrl_face["mouth_skew"]` (-1..1) | `mouth_skew_r` / `mouth_skew_l` |
| `ctrl_mitt_l/r["grip"]`, `["point"]`, `["open"]` | `mitt_grip`, `mitt_point`, `mitt_open` on `m_mitt__<option>_<side>` |
| (driver) upper teeth | **Not in clips.** `ToonKit` sets `teeth` scale Y from `mouth_open` every frame |

Sockets (attach with `ToonKit.socket(name)`): `socket_tool_l`, `socket_tool_r`,
`socket_headwear`, `socket_head_top`, `socket_face`, `socket_eye_l`, `socket_eye_r`,
`socket_lip`, `socket_chest`, `socket_hip_l`, `socket_hip_r`, `socket_buckle`, `socket_mask`.

Clips: `side_eye`, `caught`, `fake_confidence`, `idle` (loop), `walk` (loop, the game's
cycle), `blink`, `nervous` (loop). 30 fps.

Meshes are named `m_<slot>__<option>[_l|_r]` in the GLB (`ToonKit` drops the `m_`).

## Visibility rules

| Combination | Rule |
|---|---|
| Hat over eyes | The rim never cuts an eyeball: the hat tips back (to -35°), then rides up to 0.3 head radii higher |
| Hat over brows | A brow above the rim is hidden |
| Hat and hair | The hair tuft is hidden under any headwear |
| Mask on | Eyes, pupils, lids, brows, nose, mouth, teeth, glasses, moustache, headwear and hair are hidden. Badge and satchel stay. The saved appearance is not changed |
| Teeth | One or two teeth show as far as the mouth is open; buck teeth always show |
| Mouth | Scaled down to fit between the nose line and the chin, and to 80% of the face's width |

## Checks performed

Blender (`art/toon_kit/checks_blender.json`, 15 of 15 passed on the last build):
height, belt, forward and floor against the game's numbers; every vertex rigid on one
bone (the glasses' bridge is shared between two sockets); the GLB has the whole skeleton
and no control bones; clips carry only performance tracks; mitts and shoes stay detached
from the torso through all three beats on all four characters (smallest gap 0.051 m);
pupils stay on the eyeball with the gaze target thrown 60 m to each side; clearing a
performance restores the saved face to the vertex; the mouth opens fully on the narrowest
and the widest face; upper teeth do not move as the mouth opens; the widest head fits
under the cap and the biggest eyes stay below its rim; an oversized mitt still shows a
0.24 m tool; the biggest eyes against four real mask models.

Godot (`art/toon_kit/checks_godot.txt`, 10 of 10 passed): the GLB imports; all bones,
clips and shape keys are found by name; clips have no identity tracks; height, belt and
forward against `ToonBody`; identity bones land where Blender puts them (difference 0 at
six decimals); the Gulper's tooth stays put while `caught` drops the jaw; `neutral()`
restores every saved face; `look_at_point()` respects the limits; the four real locker
masks hide the face and give it back.

Not covered: nothing was tested inside a running heist (the kit is not in the game), over
the network, or on Steam Deck. The Blender gap check samples every fourth frame.

## Known limits

- The locker masks keep `ToonBody`'s fit (scale 0.62), which looks small on the larger
  heads. Raising it is a look decision for the approval pass.
- glTF animates all of a mesh's shape keys together, so the imported clips carry the
  mouth's `id_*` keys too. `ToonKit` removes those tracks when it loads the model.
- New clips are added in the build script (`author_clips`). Clips keyed by hand in the
  `.blend` are lost on the next build; there is no re-bake step for them yet.
- The Blinker has thin brows the sheet doesn't show, so the brow beat reads. Set
  `"brows": "none"` to match the sheet.
- The clipboard faces the viewer, not the Foreman, so the upside-down gag can be seen.

## Character screen and playtest flags

![Character screen](../screenshots/toon-kit-character-screen.png)

- **Character** on the main menu (`scripts/ui/character_screen.gd`, or `--customize` to open it
  at once): a preview you can drag round, the presets and a shuffle, every option, slider and
  colour, the three beats and a mask toggle. Save writes a bounded look to the profile as
  `toon_look` (an extra key: older builds keep it and ignore it). The outfit colour and the
  mask stay the Locker's.
- **`--toon-kit`** (`scripts/gameplay/toon_kit_skin.gd`): NPCs and other players are drawn with
  the kit. `ToonBody` still poses them. A player's saved look is shared in their public
  profile only when the flag is on, and is bounded by `ToonKit.sanitize()` on arrival.
- Not done: option and slider names on the screen are English only; two players seeing each
  other's saved look has not been run; without `--toon-kit` the saved look shows nowhere in a heist.
