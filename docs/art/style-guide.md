# Art style guide (one page)

> **Superseded in part (2026-12-05):** the look now comes from `docs/art/ART_BIBLE.md`. The flat, muted "environments stay muted" rules no longer apply to High Street; the readability rules still do.

The short version of the art spec (`docs/superpowers/specs/2026-11-29-art-direction-design.md`). If this page and the spec disagree, the spec wins.

## The look

- **Chunky flat-shaded low-poly, comedic caper.** Bright, a bit silly, readable.
- Real proportions, slightly oversized details (handles, buttons, bevels). Details under ~5 cm are colour, not geometry.
- Hard (flat) normals on props and rooms; smooth shading on characters.

## Colour: one palette texture

- Everything UV-maps onto `assets/textures/shared/palette.png` (256×256, 16×16 swatches of 16 px). Change a colour by moving UVs, not by adding a material.
- Rows: 1–2 neutrals · 3–4 bank · 5–6 jewelry / casino / depot · 7–8 characters (suits, skin, hair) · **9–10 gameplay accents (tools, loot, interactables only)** · 11–12 player colour bands · 13–14 masks · 15–16 emissive / UI.
- Environments stay muted; gameplay accents and masks are the most saturated things on screen.

## Materials

Use only these (in `assets/materials/shared/`); anything else needs a reason in the PR:

| Material | For |
|---|---|
| `mat_palette` | Almost everything |
| `mat_palette_emissive` | Screens, lamps, beacons |
| `mat_glass` | Display cases, windows, the van windscreen |

## Triangle guide (reported by `tests/unit/test_asset_budgets.gd`)

Not a cap since 2026-12-02 (the owner's decision): the test lists models over the guide
and does not fail. The whole-level figure below is still the Steam Deck target.
Name your model with its prefix so the test knows its guide:

| Prefix | What | Guide triangles |
|---|---|---|
| `char_` | Character body + clothes | 3,000 |
| `mask_` | Mask | 600 |
| `tool_` | Tool (held and pickup) | 800 |
| `loot_` | Loot item | 400 |
| `prop_` | Small prop | 300 |
| `kit_` | Environment kit piece (1 m grid, 3 m walls) | 1,500 |
| `big_` | Large prop (vault door, van) | 5,000 |
| _other_ | | 5,000 |

Whole level on screen: ≤ 300k triangles (Steam Deck, #97).

## Readability

- Name every tool and loot type from a 10 m screenshot at 720p (`--shot`).
- Accent colours (rows 9–10) mean "you can use this". Never on decoration.
- Players: mask + colour band, front and back. **Nothing in the art may tell who the saboteur is.**
- Colour is never the only signal (see `docs/accessibility.md`); nothing flashes faster than 3×/s.

## Characters

- One shared humanoid skeleton for crew, guards, staff, civilians and police.
- Crew: boiler suit (outfit unlock colour), gloves, colour band on the upper arm, a mask. Same body for everyone.
- Masks are separate meshes on a head attachment, under the existing ids (`mask_clown`, `mask_fox`, ...). First set: novelty party masks; never a real person or brand.
- Tied, cuffed and busted are slapstick, never distressing.

## Files

`assets/<type>/<shared|level id>/<snake_case>.<ext>`, Git LFS, `.import` files committed (`tools/check_assets.sh`).
