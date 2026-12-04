# Toon character kit

A modular, customizable version of the cartoon body (`ToonBody`): one shared skeleton,
every option as its own mesh, a saved appearance per player, and reusable clips.
**The game's default look since #423:** `ToonKitSkin` draws every player and NPC that
`ToonBody` poses (`ToonCrew`, `ToonNpc`), and the first-person mitts use the kit's mitt.
`--bean-bodies` brings back the old primitive shapes.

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
| `assets/models/shared/char_toon_kit.glb` | Generated: skeleton, 58 option meshes (8 of them the award items, #443), 7 clips |
| `assets/models/shared/prop_clipboard.glb` | Generated: the Foreman's clipboard |
| `scripts/gameplay/toon_kit_spec.gd` | Generated: option ids, slider bounds, colours, bone and clip names (`ToonKitSpec.DATA`) |
| `scripts/gameplay/toon_kit.gd` | `ToonKit`: applies an appearance to the GLB, masks, sockets, gaze, the tooth rule |
| `tools/toon_kit_sheet.gd` | Godot lineup, beat frames and engine checks |
| `tests/unit/test_toon_kit.gd` | Appearance logic and Blender/Godot parity |
| `art/toon_kit/` (not in git) | `toon_kit.blend`, renders, `checks_blender.json`, `checks_godot.txt` |

`art/` holds a `.gdignore`, so Godot does not try to import the `.blend`.

Character art made outside the kit build is also in `art/` (a plain-git folder, about 21 MB with the `.blend` files; `.blend1` backups are not kept): `art/blinker/` (the first Blinker pass, `tools/build_blinker.py`), `art/character-roster/` (`tools/build_character_roster.py`, `character_parts.py`, `character_fit.py`, `character_roster_clips.py`) and `art/heist-roster/` (`tools/build_heist_roster.py`, `goofy_masks.py`). Each folder has its own README. None of it is loaded by the game yet: Godot ignores `art/`, and nothing here has been reviewed by a person.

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
| Hat and hair | The hair tuft is hidden under any headwear, except one the kit marks `"hair": 1` (the sweatband) |
| Mask on | Eyes, pupils, lids, brows, nose, mouth, teeth, headwear, hair and every accessory the kit marks `"face": 1` (glasses, moustache, mule ears, halo) are hidden. Badge and satchel stay. The saved appearance is not changed |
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
under the cap and the biggest eyes stay below its rim (the caps, and since #443 each of
the six award hats; the head-under-the-crown part only for the domes: both caps and the
ghost hood); an oversized mitt still shows a
0.24 m tool; the biggest eyes against four real mask models.

Godot (`art/toon_kit/checks_godot.txt`, 10 of 10 passed): the GLB imports; all bones,
clips and shape keys are found by name; clips have no identity tracks; height, belt and
forward against `ToonBody`; identity bones land where Blender puts them (difference 0 at
six decimals); the Gulper's tooth stays put while `caught` drops the jaw; `neutral()`
restores every saved face; `look_at_point()` respects the limits; the four real locker
masks hide the face and give it back.

In the game (#423): a host and three joined clients saw each other's saved looks and masks
in the ride and the bank; bank and Grand Bank NPCs, the tutorial's bots and a full
`--dev-stealth-run` ran with the kit. Not covered: the Steam Deck. The Blender gap check
samples every fourth frame.

## Earned items (#443)

![The eight award items](../screenshots/earned-cosmetics-items.png)
![Awards tab: two earned, six to go](../screenshots/earned-cosmetics-awards-tab.png)

Each crew award on the results screen (`BlooperReel.AWARDS`) unlocks one kit item, the
first time you win it. Spare titles (Team Player, Bystander...) unlock nothing.

| Award | Item | Slot | Built as |
|---|---|---|---|
| Escape Artist | `top_hat` | headwear | Brim, tall crown, a ribbon in your headwear colour |
| Jailbird | `convict_cap` | headwear | A pillbox of four black and white stripes |
| Loudest | `traffic_cone` | headwear | Orange cone on a square foot, one white band |
| Butterfingers | `butter_hat` | headwear | A stick of butter half out of its paper |
| The Muscle | `sweatband` | headwear | A band in your headwear colour, knot tails behind; the hair still shows |
| Ghost | `ghost_hood` | headwear | A white hood with its own two eyes |
| Pack Mule | `mule_ears` | accessory (`socket_head_top`) | Two long ears; they poke out of a hat |
| Suspiciously Helpful | `halo` | accessory (`socket_head_top`) | A gold ring over the head |

- **One source:** an option with an `"award"` entry in the build script's `SPEC` (so in
  `ToonKitSpec.DATA`). `scripts/gameplay/award_rewards.gd` (pure rules) reads it;
  `tests/unit/test_award_rewards.gd` checks every award has exactly one item and that
  what was free stays free.
- **Profile:** `awards_won: {award id: times won}`, an extra key like `toon_look` (no
  version bump: an older save has none, `Profile.migrate()` keeps unknown keys, bad values
  count as 0). `AwardLocker` (in `main.tscn`) records only the local player's own award
  when the reveal arrives, on their own machine; not in the training warehouse.
- **Character screen:** reward items sit in the same lists as "Butter hat — Win
  Butterfingers" until earned, and the **Awards** tab lists all eight with a "Try it on"
  button. A locked item shows on the preview; Save takes it off and says why.
- **Results screen:** one line under the payout, "New for your character: Butter hat
  (Butterfingers)", only on the first win.
- **NPCs and the Shuffle** never pick a reward item (`AwardRewards.free_ids`); the NPC
  picks for a given seed are the same as before.
- **Other players** see it: the look you share is your saved look minus anything you
  haven't earned (`CharacterScreen.saved_look`). **Not enforced between machines:**
  `ToonKit.sanitize()` only bounds the ids, it can't know what a remote player earned, so
  a hand-edited save can wear any hat. Accepted for a cosmetic.
- **Dev:** `--dev-award=ID` pretends your award at the next results was ID;
  `--customize=awards` opens the Character screen on that tab.
- Tall hats: the preview camera stands a little further back so the traffic cone fits.
  The name label over a crew member still sits at the head's top, so a tall hat can reach it.
- Placeholders in the kit's style; final art is listed in `docs/ASSET_MANIFEST.md`.
- Verified in a real run: a headless `--dev-heist-run` won Butterfingers and unlocked the
  butter hat; a host saw a joined client's butter hat and halo in its shared look.
  Not covered: an eyes-on look at another player's hat inside a heist, the Steam Deck, and
  extreme eye sliders against the ghost hood's sides.

## Known limits

- Some locker masks are open at the back; their inside is drawn (no back-face culling,
  `ToonKit.close_mask_back`) so you can't see into them from behind.
- NPCs that are staff or civilians wear whatever kit hat their pick gives them; there are
  no role outfits yet.
- glTF animates all of a mesh's shape keys together, so the imported clips carry the
  mouth's `id_*` keys too. `ToonKit` removes those tracks when it loads the model.
- New clips are added in the build script (`author_clips`). Clips keyed by hand in the
  `.blend` are lost on the next build; there is no re-bake step for them yet.
- The Blinker has thin brows the sheet doesn't show, so the brow beat reads. Set
  `"brows": "none"` to match the sheet.
- The clipboard faces the viewer, not the Foreman, so the upside-down gag can be seen.

## Masks (#423)

A generated locker mask is a whole head, so it **takes the head's place**: the kit head
hides under it (`ToonKit.apply`), and `ToonKit.mask_fit()` sizes it to the head's width
and depth (`MASK_MARGIN`, at most `MASK_SQUASH` out of the mask's own shape), at least as
tall, stretched upward at most `MASK_STRETCH_Y` for a tall head, chin on the head's chin
and back at the back of the head, so snouts, visors and crowns stick out in front or on
top. An egg's wider jaw (`taper`) counts. Without the model (a Git LFS pointer) the game's
fallback shapes are fitted the same way and the head stays. Someone with no mask on record
wears the plain mask (`ToonKit.DEFAULT_MASK`). `test_mask_fit_covers_every_head` checks
every mask size on every preset and the slider extremes.

**Face plates (Codex, 2026-12).** A mask whose look has a `design` (Copper Owl, Night
Courier, Tin Grin, Domino Jester; `scripts/gameplay/heist_mask_art.gd`) is a plate drawn
for a 0.30 m head with an elastic band round the back. It does not replace the head:
`ToonKit._mask_in_head()` scales it by `head_r / 0.30` onto the face, the head, the ears
and (when bare-headed) the hair stay on show, and hats, glasses and moustache hide as for
any mask. `test_new_masks_clear_the_collar_at_customization_limits` checks the chin clears
the collar on every head and torso at the head sliders' limits.

**Wardrobe (Codex, 2026-12).** `scripts/gameplay/toon_wardrobe.gd` builds the clothes on the
torso's own cross sections: `options.top` (`jacket`, `crew_neck`, `zip_hoodie`) and
`options.trousers` (`charcoal`, `denim`, `khaki`), shaped by role for NPCs, plus a baseball
cap that stands in for the kit's `parcel_cap` mesh. Arms and legs get sleeve shapes
(one MultiMesh per character). Meshes are cached per shape/role/top/trousers.

## In the game (#423)

- `ToonKitSkin` copies `ToonBody`'s six parts onto the kit's performance bones and adds
  a face per pose (blinks, gaze, expressions). The old shapes stay in the tree for
  `ToonBody` but are culled by a draw range (not their render layers: that broke the
  renderer's light pairing at exit in Godot 4.7.2).
- Cost control: hidden bodies are skipped; past 10 m the pose is copied every 2nd
  frame, past 20 m every 3rd; past 14 m the face stops; face parts cast no shadow.
  Numbers in `docs/PERFORMANCE.md`.
- A crew member's name label floats over the kit head or mask (`ToonCrew._lift_label`).

## Character screen and flags

![Character screen](../screenshots/toon-kit-character-screen.png)

- **Character** on the main menu (`scripts/ui/character_screen.gd`, or `--customize` to open it
  at once, `--customize=awards` on a given tab): a preview you can drag round, the presets and a shuffle, every option, slider and
  colour, the three beats and a mask toggle. Save writes a bounded look to the profile as
  `toon_look` (an extra key: older builds keep it and ignore it). The outfit colour and the
  mask stay the Locker's.
- A player's saved look is shared in their public profile (`toon_look`) and bounded by
  `ToonKit.sanitize()` on arrival. Without a saved look nothing is sent, and the others see
  a character picked from the player's peer id.
- **`--bean-bodies`**: the old primitive shapes, local to the machine that passes it (your
  saved look isn't shared). `--toon-kit` is still accepted and does nothing.
- Not done: option and slider names on the screen are English only.
