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
| Guards, civilians, staff | `guard.gd`, `civilian.gd`, `teller.gd` (capsules + Label3D) | States readable without labels: patrol, suspicious, chasing, out cold, tied, hands up, cowering, calling |
| First-person hands and held tools | none (nothing is drawn in hand) | #69: an idle, use, pick-up, drop and throw pose per tool and the loot bag |
| Crouch poses (new, P1) | `player.gd _update_stance` squashes the capsule | Crouch idle and walk for crew; others can tell a crouched player at a glance |
| Bank, jewelry, casino, depot environments | `scripts/levels/*_level.gd` boxes, **no ceilings** | Kits per the style guide; ceilings and lights for interiors; same footprints as the code layout (gameplay geometry stays) |
| Tape recorder, pay phone, planning signs, security panel | `obstacles/tape_recorder.gd`, `pay_phone.gd`, `planning.gd`, level `_add_obstacle` boxes | Each recognisable from 5 m; interaction point obvious |
| Loot bags, tools on the rack | `loot_bag.gd`, `tool_item.gd` meshes | Value tiers distinct by shape/colour, not only by label |
| SFX for every heist event | `scripts/audio/sfx.gd` `EVENTS` (placeholder blips by name) | One file per sound id (`sfx_<id>.ogg`); loudness per `tools/check_audio.sh`; new ids this batch: `tape_eject`, `phone_ring`, `frisk`, `surprise_sting` |
| Footsteps (new, P1) | none | Walk/sprint sets per surface; crouch near-silent; louder sprint matches the 9 m gameplay radius |
| Music stems | `scripts/audio/music.gd` | #72 adaptive layers: casing, stealth, alarm, escape |
| UI art | `scripts/ui/*.gd` built in code | #73 HUD, role card, reveal, menus |
