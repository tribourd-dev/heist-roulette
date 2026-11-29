# Art direction and style guide — design

> Date: 2026-11-29 · Status: approved by the owner (2026-11-29) · Issue: #65 · Milestone: M7 Vertical slice

## Intent

Every model, texture, light and UI element in Heist Roulette should look like it belongs to one game. The game is a **comedic caper**: friends in silly masks robbing a bank in broad daylight, one of them secretly sabotaging it. The art has to stay funny and readable in a busy four-player heist, be cheap enough that a small team (and our local AI asset pipeline) can make all of it, and never give away who the saboteur is.

## Decisions (made by the owner in conversation)

- **Look: chunky flat-shaded low-poly.** Flat colours, low polygon counts, almost no textures.
- **Tone: comedic caper.** Bright, a bit silly, slapstick when things go wrong.
- **Characters: proportional low-poly.** Realistic human proportions in simplified geometry, not big-headed toys.
- **Lighting: daytime → lockdown.** The heist starts in a bright, open, daytime building. At the alarm, shutters drop and emergency lighting takes over.
- **Masks: novelty party masks first** (animals, caricature-style faces of no real person, clowns, food). Stylish designer masks and everyday disguises come later as more unlock sets.

## Goals

- One art style that every contributor can follow without asking: palette, materials, budgets, naming.
- Tools and loot **readable at 10 m**: you can tell a drill from a laptop and a gold bar from a cash bag at a glance.
- Players easy to tell apart (mask + colour band), but **roles never readable from looks**.
- Stealth and alarm look clearly different, without relying on red alone (colour-blind setting, #94).
- Runs on a Steam Deck at 60 fps in the bank (see #97).

## Non-goals

- Photorealism, PBR texture sets or normal maps.
- Facial animation or lip sync (masks cover faces).
- A day/night cycle. Each target has one time of day.
- Final marketing art (key art, capsule images: #87).

## Anti-goals (failure even if it "works")

- **A role tell in the art.** No outfit, mask, animation, idle or sound differs by role. Cosmetics are chosen by players and synced the same way for everyone.
- **Gore or cruelty.** Being tied up, cuffed or "busted" stays slapstick: no blood, no injury, no weapons fired at people.
- **Mocking real people.** Caricature masks are generic types (the tycoon, the rock star), never a recognisable real person or brand.
- **Clutter that hides gameplay.** Decoration never looks like a tool, loot or an interactable.

## Approaches considered

| | Approach | Trade-off | Decision |
|---|---|---|---|
| **A** | Chunky flat-shaded, one shared palette texture | Cheapest per asset, reads well at a distance, batches well, and suits AI-generated meshes (which need only a retopo and palette UVs) | **Chosen** |
| B | Painterly low-poly (hand-painted gradients) | Warmer, but each asset needs painting; hard to keep consistent across contributors | Rejected |
| C | Toon / cel-shaded with outlines | Strong silhouettes, but a custom shader and outline tuning on every asset | Rejected (a light outline on interactables is still allowed, see Readability) |
| D | Semi-realistic PBR | Most expensive, fights the comedy and readability | Rejected |

## Style

### Shapes

- **Chunky and slightly exaggerated**: bevelled edges as one extra loop, thick counters, oversized buttons and handles. Proportions are real; details are bigger than real.
- **Flat shading**: hard normals per face on props and environment. Characters use smooth shading so bodies read as soft against hard rooms.
- Few, large faces. If a detail is smaller than ~5 cm in the world, it's colour on the palette texture, not geometry.

### Palette

One shared **palette texture** (`assets/textures/shared/palette.png`, 256×256, 16×16 swatches) holds every colour. Models UV-map faces onto swatches, so the whole game uses **one material** for most things and changes colour by moving UVs, not by making new materials.

Rows of the palette (top to bottom):

| Rows | Use | Notes |
|---|---|---|
| 1–2 | Neutrals | Warm off-white to charcoal, in 16 steps |
| 3–4 | Bank interior | Cream walls, marble greys, mahogany wood, brass, bottle-green leather |
| 5–6 | Jewelry store / future targets | Each target gets one row pair with its own accent |
| 7–8 | Characters | Boiler suits, skin tones (8 steps, light to dark), hair |
| 9–10 | **Gameplay accents** | Reserved: tools, loot and interactables only. Never used on decoration |
| 11–12 | Player colour bands | The 8 player colours, chosen to differ in lightness as well as hue (colour-blind safe) |
| 13–14 | Masks | Bright novelty colours |
| 15–16 | Emissive / UI | Screens, lamps, emergency light colours |

Rules:

- **Saturation budget**: environments stay muted (low to mid saturation); gameplay accents and masks are the most saturated things on screen.
- **Gameplay accent colours (rows 9–10) are reserved**: if it's that colour, you can interact with it.
- Player colour bands are never used on NPCs.

### Materials

- `mat_palette`: unshaded-ish lit material using the palette texture, roughness 0.8, no metal, no normal map. Used by almost everything.
- `mat_palette_emissive`: the same, with emission from the palette (screens, lamps, beacons).
- `mat_glass`: one transparent material (display cases, windows, the van windscreen).
- No other materials without an art lead's OK (an exception has to say why in its PR).

### Characters

- **Proportional low-poly humans**, ~3,000 triangles each including the mask, one shared skeleton (Godot humanoid-compatible) for crew, guards, staff, civilians and police, so animations are shared.
- **Crew**: a boiler suit (outfit colour = the player's chosen outfit unlock), gloves, a **colour band** on the upper arm in the player's own colour (row 11–12), and a mask. Body shape is the same for every crew member, so nobody can be told apart by silhouette alone, only by mask and band.
- **NPCs** are told apart by outfit and silhouette: guards (cap, dark uniform, belt), tellers and staff (shirt and tie or blouse, lanyard), civilians (varied casual clothes from a small set of swaps), police (hat, hi-vis vest). NPCs never wear masks or colour bands.
- **Masks** are separate meshes (≤ 600 triangles) on a head attachment point. First pass: novelty party masks, replacing today's programmer-art ids (`mask_plain`, `mask_clown`, `mask_fox`, `mask_skull`, `mask_crown`, `mask_gold`, `mask_mirror`, `mask_neon`, ...) with a matching novelty look under the **same ids**. Later sets: designer masks and everyday disguises.
- **Animation style**: snappy and a little exaggerated (anticipation before a throw, a stumble when let go after being dragged). Tied and cuffed poses are comic (hands behind the back, a hop), never distressing.

### Environments

- **Modular kit** per target on a **1 m grid**: wall pieces 1 m / 2 m / 4 m wide × 3 m high, floor and ceiling tiles 2 × 2 m, door frames for the existing door widths, plus props. Pieces snap so the seeded layout variants (#81) can rebuild from the same kit.
- Each target has one **architectural theme** and one accent row on the palette: the bank (1920s marble, brass and wood), the jewelry store (bright modern glass and white), future targets each with their own.
- Big readable landmarks per room (the vault door, the teller counter, the manager's desk), so players can call out locations in voice chat: "I'm at the big clock".

### Readability rules

- **Tools and loot**: unique silhouettes, gameplay accent colours, and a soft **outline / rim highlight** when within interaction reach. Test: name every tool and loot type from a 10 m screenshot at 720p.
- **Interactables** (doors, panels, cases, safes) carry a small gameplay-accent detail (a keypad, a brass lock) so players learn "accent colour = something to do".
- **Players**: mask + colour band, visible from the front and the back. Nameplates (Steam names, #128) cover the rest.
- **Roles**: identical for everyone. A review checklist item on every character or animation PR: "Could this tell anyone who the saboteur is?"
- **Colour is never the only signal**: anything that means "danger" also moves, flashes, sounds or is labelled.

## Lighting

### Daytime (STAGING, CASING)

- Warm **sunlight** through big windows (one DirectionalLight with soft shadows), a bright sky-coloured ambient light, and a few warm interior lamps. It should feel like 11 a.m. on a quiet weekday.
- Light **probes / ReflectionProbe** per room; no baked lightmaps (layouts change with the seed).
- Gentle colour grading: slightly warm, a little lifted shadows (comedy, not noir).

### Lockdown (ALARM)

When the alarm trips:

1. **Shutters drop** over the windows and the front doors (a 1.5 s animation with a big clang). Visual only: they never change paths, collision or gameplay rules.
2. Normal lights cut to ~25 %; **emergency lights** take over: amber wall lamps and **rotating beacons** that sweep light across the room.
3. Through gaps in the shutters, **police lights** pulse outside, getting stronger as the police timer runs down.
4. The beacon colour is **amber/red** normally and **amber/vermillion** with the colour-blind setting on (Palette, #94). The alarm always also reads from the beacon **motion**, the sound and the HUD, not from colour alone.

### ESCAPED / FAILED

- The van interior or exterior shots for the results screen keep the current lighting state; no special light rigs.

## Budgets

| Asset | Triangles | Notes |
|---|---|---|
| Character (body + clothes) | ≤ 3,000 | One skeleton for every human |
| Mask | ≤ 600 | Attaches to the head |
| Tool held in hand | ≤ 800 | Also used as the world pickup |
| Loot item | ≤ 400 | |
| Small prop | ≤ 300 | |
| Large prop (vault door, van) | ≤ 5,000 | |
| Environment kit piece | ≤ 1,500 | |
| Whole level, on screen at once | ≤ 300k | Steam Deck target, see #97 |

- **Textures**: the shared palette (256×256) plus at most one 512×512 decal atlas per target (signs, posters, logos of made-up brands).
- **Draw calls**: aim for under ~800 in the bank's busiest view; one material per kit makes this realistic.
- **Formats**: `.glb` models, `.png` textures, in the `assets/` folders and naming from ROADMAP §4 (checked by `tools/check_assets.sh`).

## UI style (pointer for #73)

- Big, chunky, slightly rounded sans-serif; heavy black outlines on HUD text (already in place), so text reads over bright daytime scenes.
- UI colours come from palette rows 15–16 and `Palette` (good / danger / loyal / chaos), so the colour-blind setting keeps working.
- Comic touches in transitions: the role card's roulette spin, a "BUSTED" stamp on the results screen.

## Reference board

`docs/art/reference.md` collects links and short notes on what to take from each (shape language, palette, lighting), organised by section above. It lists references only as links with a sentence each; no copied images go in the repo.

## Open questions

1. **Outline shader** for interactables in reach: a cheap inverted-hull outline vs a screen-space edge pass. Decide during #73 / #69 with a Steam Deck test.
2. **Skin tones and hair** for NPC variety: how many swaps keep the bank lively without bloating the asset list (#117)?
3. **AI pipeline output**: which assets the local pipeline makes first, and how much retopo each needs to hit these budgets. Try one tool, one prop and one kit piece first.

## Testing

- `tools/check_assets.sh` keeps checking names, folders and LFS; extend it to check triangle counts against the budgets above for `.glb` files once the importer exposes them.
- A **10 m readability screenshot** (`--shot`) per target, reviewed in the PR for each art pass.
- A **role-tell review** item in the PR template for character and animation work.
