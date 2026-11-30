# Asset manifest

> What art and audio the game needs, where the placeholder lives today, and what a delivered asset must meet. Assets are produced outside this repo (the ComfyUI workflow and the art/audio team). Claude does **not** generate visual assets.
>
> - **Master list:** issue #117 (every model, animation, VFX, sound, music and UI asset for 1.0, ticked as it lands).
> - **Style and budgets:** `docs/art/style-guide.md`, `docs/art/reference.md`, the art and audio direction specs in `docs/superpowers/specs/`.
> - **Enforcement:** `tools/check_assets.sh` (folders, names, LFS) and `tests/unit/test_asset_budgets.gd` (triangle budgets by prefix).

## Import requirements (every 3D asset)

| Requirement | Value |
|---|---|
| Format | glTF 2.0 (`.glb`); textures embedded or beside it in the same folder |
| Scale | 1 unit = 1 m. A crew member is 1.8 m tall (the capsule in `player.tscn`) |
| Orientation | Godot convention: +Y up, the model faces **−Z** (forward) |
| Pivot | At floor level, centred on the footprint (characters: between the feet; props: bottom centre) |
| Materials | The shared palette texture `assets/textures/shared/palette.png` and the 3 shared materials in `assets/materials/shared/`. No per-asset PBR sets |
| Triangle budget | By name prefix: `char_` ≤3,000 · `mask_` ≤600 · `tool_` ≤800 · `loot_` ≤400 · `prop_` ≤300 · `kit_` ≤1,500 · `big_` ≤5,000 |
| LOD | Auto-generated on import (`meshes/generate_lods`); `char_` and `big_` must look right at LOD1 |
| Collision | Never use the render mesh. Gameplay collision stays the code-built boxes and capsules unless the asset ships a `-col` simple hull |
| Paths | `assets/<type>/<shared\|level id>/<snake_case>.<ext>`, tracked by Git LFS |
| Animation | One shared humanoid skeleton for all characters; clip names as in #117 §1 |

## Placeholders in the code today (programmer art to replace, same ids)

| Asset need | Placeholder lives in | Acceptance criteria |
|---|---|---|
| Crew body, masks, colour band, outfits | `scenes/player.tscn` (capsule, box mask), `player.gd _add_bands`, `unlocks.gd` looks | Reads at 20 m; mask silhouettes distinct; the band visible from behind; own body shadow-only in first person |
| Guards, civilians, staff | **Licensed stand-ins since 2026-11-29:** rigged CC0 mannequins (below) via `scripts/npc/npc_body.gd`, tinted per role, a cap for guards and police; the capsules remain as the headless fallback | States readable without labels: patrol, suspicious, chasing, out cold, tied, hands up, cowering, calling. **Met with the stand-ins** for every state (poses in `NpcBody.POSES`); a final art pass replaces the mannequins with styled characters on the same humanoid profile |
| First-person hands and held tools | none (nothing is drawn in hand) | #69: an idle, use, pick-up, drop and throw pose per tool and the loot bag |
| Crouch poses (new, P1) | `player.gd _update_stance` squashes the capsule | Crouch idle and walk for crew; others can tell a crouched player at a glance |
| Bank, jewelry, casino, depot environments | `scripts/levels/*_level.gd` boxes, plus a flat greybox ceiling over each building (Phase 8: `level.gd _add_ceiling`, no shadow, no collision) | Kits per the style guide; ceilings with light fittings and interior lights that keep the guards' "?" and civilians' "!" readable; same footprints as the code layout (gameplay geometry stays) |
| Tape recorder, pay phone, planning signs, security panel | `obstacles/tape_recorder.gd`, `pay_phone.gd`, `planning.gd`, level `_add_obstacle` boxes | Each recognisable from 5 m; interaction point obvious |
| Loot bags, tools on the rack | `loot_bag.gd`, `tool_item.gd` meshes | Value tiers distinct by shape/colour, not only by label |
| SFX for every heist event | `scripts/audio/sfx.gd` `EVENTS` (placeholder blips by name) | One file per sound id (`sfx_<id>.ogg`); loudness per `tools/check_audio.sh`; new ids this batch: `tape_eject`, `phone_ring`, `frisk`, `surprise_sting`; big maps (#259): `vent_unscrew`, `drill_breakthrough` (and `glass_cut`, `glass_smash` reused for skylights) |
| Footsteps (new, P1) | none | Walk/sprint sets per surface; crouch near-silent; louder sprint matches the 9 m gameplay radius |
| Music stems | `scripts/audio/music.gd` | #72 adaptive layers: casing, stealth, alarm, escape |
| UI art | `scripts/ui/*.gd` built in code | #73 HUD, role card, reveal, menus |

## Licensed third-party assets (not generated)

| Asset | Source | Licence | In the repo | Notes |
|---|---|---|---|---|
| `models/shared/char_npc_m.glb` | Quaternius, *Universal Animation Library* (Standard), `AnimationLibrary_Godot_Standard.glb`, from opengameart.org (2026-11-29) | CC0 1.0 | Decimated | Male mannequin, 13.7k → 2,748 tris, + 46 clips |
| `models/shared/char_npc_f.glb` | Quaternius, *Universal Animation Library 2* (Standard), `Mannequin_F.glb` | CC0 1.0 | Vertices merged, decimated | Female mannequin, 14.6k → 2,776 tris, no clips |
| `models/shared/npc_anims_extra.glb` | Quaternius, *Universal Animation Library 2* (Standard), `UAL2_Standard.glb` | CC0 1.0 | Mesh removed | 43 more clips (phone, folded arms, lean, coffee…) on the armature only |

- **Retargeting:** both rigs are mapped to Godot's `SkeletonProfileHumanoid` at import (`scenes/npc/bone_map_ual1.tres`, `bone_map_ual2.tres`, written by `tools/make_npc_bone_maps.gd` and set in the `.glb.import` files). So every clip plays on both bodies, and a future character only needs the same profile.
- **Within the `char_` budget** (≤3,000 tris, `test_asset_budgets.gd`): processed in Blender by `tools/process_npc_models.py` (merge duplicate vertices, decimate; the animation file keeps only its armature). The downloads were 16 MB; the three files are now 5.6 MB.
- **Picking clips:** `tools/npc_contact_sheet.gd` renders any clips side by side.

## Briefs for the ComfyUI pipeline (Phase 8)

Each brief has what a generated or modelled asset needs to drop in without code changes. The general import rules above apply to all of them.

| Asset | Purpose and where it's used | Size and scale | Pivot and orientation | Budget | Textures and materials | Collision | Animation | LOD | Format | Placeholder | Acceptance |
|---|---|---|---|---|---|---|---|---|---|---|---|
| `char_crew` | Crew member, third person (`scenes/player.tscn`) | 1.8 m tall, 0.7 m across the shoulders | Between the feet; faces −Z | ≤3,000 tris | Palette texture; outfit colour from `unlocks.gd` tints one material slot; the colour band is a separate slot | Code capsule (r 0.35, h 1.8) | idle, walk, run, crouch idle and walk, jump, carry (heavy), held, tied, cuffed, hands up | LOD1 must read at 20 m | `.glb` | Capsule | Silhouette distinct crouched and standing; band visible from behind |
| `mask_*` (9) | Masks in the locker (`unlocks.gd` ids) | Fits a 0.3 m head | Head centre; faces −Z | ≤600 tris | Palette, or one metal/glow material | None | None | Auto | `.glb` | Box/sphere/prism | Each readable at 10 m; matches the locker name |
| `fp_hands` | First-person hands and held tools (#69) | Real scale at the camera (head at 1.6 m standing) | Camera origin; −Z forward | ≤4,000 tris with a tool | Palette | None | Per tool: idle, use loop, pick up, drop, throw; lockpick pin "set" flick (#228) | None | `.glb` | Nothing drawn | Never covers the crosshair or the prompt; doesn't clip at FOV 110° |
| `char_guard`, `char_police` | Guards and the arriving police (#226) | 1.8 m | Between the feet; −Z | ≤3,000 tris | Palette; police reads as police at a glance (colour and silhouette, not text) | Code capsule | patrol walk, suspicious look-around, chase run, cuffing, out cold, tied, hands up, search sweep (#224) | LOD1 at 25 m | `.glb` | Capsule and Label3D | States readable without labels |
| `char_civilian_*` | Customers and staff (`civilian.gd`) | 1.7 m | Between the feet; −Z | ≤2,500 tris | Palette; per-person colour | Code capsule | idle variants, walk, witness gasp, run, cower, held, tied, calling; **temperament idles** (Phase 6): nervous fidget, bold stand-square, nosy glance | LOD1 at 20 m | `.glb` | Capsule | Temperament readable from posture at 5 m (now only from the casing read prompt) |
| `kit_bank_ceiling` | Replaces the greybox ceiling (`level.gd _add_ceiling`) | Covers the wall AABB at 3.5 m | Bottom centre | ≤1,500 per tile set | Palette; a light-fitting variant | None (visual only) | None | Auto | `.glb` | A flat grey slab | Interiors read as indoors and stay bright enough to read NPC tells |
| `prop_star_marker` | The job's marked item (#227) | 0.3 m icon | Centre | ≤100 tris | Emissive gold | None | A slow spin | None | `.glb` or a sprite | A Label3D | Visible through the level at 15 m, not mistaken for loot value |
| `sfx_*` (new ids) | `civilian_screamed` (Phase 6), `police_arrived` (#226) | — | — | — | — | — | — | — | `.ogg`, 44.1 kHz | The sfx table reuses other sounds | Loudness per `tools/check_audio.sh` |
