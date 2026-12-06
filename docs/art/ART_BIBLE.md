# Art bible

Owner order, 2026-12-05: "Art should be on par with games such as Gamble With Your Friends, or better." Scope for now: **High Street only** (owner, same day). The structure below is general so other maps can add their section later; only High Street has a palette and lighting recipe today. This bible supersedes the flat and muted parts of `docs/art/style-guide.md`. The readability rules there still hold. Assets are built in Blender (`docs/BLENDER_SETUP.md`). Copy no other game's assets, names, characters or levels; this is a quality and mood target only.

## The look in three sentences

1. A bright, saturated, chunky caper: warm light falls through the branch, strong colour sits on every surface, and the shapes read at a glance.
2. Light does the work: a warm key, a cool fill, lit signage and lamps that glow, and soft contact shadows that ground every prop.
3. Everything the player can use is clear; decoration supports the mood and never competes with the tools, loot and exits.

## High Street palette

Anchored to the Branch Office's green and brass (the bank's identity) and the street's warm evening.

| Role | Colour (sRGB) | Where |
|---|---|---|
| Dominant (public rooms) | `#2F7A62` jade green | hall, café, lounge walls |
| Secondary (staff) | `#6B6A78` slate | corridors, offices |
| Accent (brass) | `#D9A441` | rails, frames, lamp hoods |
| Floor (public) | `#4A4238` warm umber, darker than walls | hall, café |
| Floor (staff) | `#3A3F46` cool grey | corridors |
| Street | `#7C5B73` dusk plum with `#E8B66A` lamp glow | front, lane |

Contrast rules: every room has one dominant colour and one accent; floors are darker than walls; props are a notch more saturated than the walls they sit against.

**Readability guard:** the gameplay accent rows of the palette texture (rows 9-10, "you can use this") never appear on decoration. Brass and jade are environment colours; they stay out of rows 9-10.

## Lighting recipe

- **Key:** the sun, warm (`#FFE6C2`), from high and to one side, shadows on.
- **Fill:** the ambient, cool (`#A8B8D8`), low energy, so shadows keep their colour.
- **Room light:** a warm omni per 8 m cell (`hs_lighting.gd`), no shadows.
- **Signage and lamps:** emissive, warm, bloom only above the HDR threshold (1.2), so lit walls don't glow.
- **Atmosphere** (`ArtProfile`, `hs_atmosphere.gd`): the air is felt, never seen first. A thin warm haze indoors (nothing nearer than 5 m), a cool one down the street (from 10 m), light shafts and motes under the lantern, a gentle plum vignette. If a guard, a loot bag or the wall's colour is harder to read with it on, it is too strong.
- **Exposure target:** the hall at about 0.5 on the average luma of a 1280x720 frame, with highlights not clipped on the brass.
- **Lockdown** (the alarm) keeps the existing dimming and beacons from `lighting.gd`; nothing flashes above 3 Hz.

## Material rules (stylised PBR)

- Hand-painted albedo from the shared palette texture (`assets/textures/shared/palette.png`); UVs move, materials stay in `assets/materials/shared/`.
- Roughness varies in steps (0.35 to 0.8), never a photoreal noise map.
- Bevelled edges (about 2-3 cm) on everything the player sees up close.
- Chunky proportions: handles, buttons and frames slightly oversized.

## Prop quality checklist

- [ ] Silhouette reads in a 10 m 720p screenshot.
- [ ] Bevelled edges on visible corners.
- [ ] A material per part (frame, glass, metal, cloth), from the palette.
- [ ] One small detail pass: a handle, a label, or wear on a corner.
- [ ] Triangles inside the guide for its prefix (`docs/art/style-guide.md`).
- [ ] Gameplay props use the gameplay accent only when the player can use them.

## Triangle budget (High Street)

Per-prop guides are in `style-guide.md` (`prop_` 300, `kit_` 1,500, `big_` 5,000). The whole High Street level stays at or under 300k triangles on screen (the Steam Deck target). These are reported, not capped.

## What "done" looks like for a High Street room

Screenshot checklist, taken with `--shot` at the room's worst view:

- [ ] The room's dominant colour reads at once, with one accent.
- [ ] Floor darker than walls; shadows under furniture.
- [ ] At least one lit light source (lamp, sign or room light) visible.
- [ ] No grey or flat-looking surfaces left from greybox materials.
- [ ] Every usable object is readable without the HUD.
- [ ] Measured fps at or near 60 windowed on the dev PC.

## Examples

The High Street hall, café and street front are the reference. The before shots live in the session scratchpad until the after set is accepted, then they go to `docs/screenshots/high_street/`.
