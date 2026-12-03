# Architecture

> How Heist Roulette is put together. Kept short. Each system's details live in its script's `##` header and its spec under `docs/superpowers/specs/`. Updated 2026-11-29 (Phase 4).

## Engine and runtime

- **Godot 4.7.2.stable.official** (`ed1daf0bf`), GDScript only (typed), tabs. Installed outside the repo by `tools/setup.sh`; the path is in `.godot-bin`.
- **Renderer:** Forward+ (the default; `project.godot` doesn't override it). **3D physics:** the engine default (Jolt since 4.6); `project.godot` doesn't override it.
- **Window:** 1280×720 base, `canvas_items` stretch, `expand` aspect.
- **Networking:** Godot high-level multiplayer (ENet on LAN, or a Steam P2P peer, `steam_peer.gd`). 1–4 players. The host is authoritative for game state, and each peer owns its own player's movement.

## Autoloads

| Autoload | Script | Role |
|---|---|---|
| `Network` | `scripts/autoload/network.gd` | Host/join, peers, dev flags (`parse_dev_args`), bots |
| `SteamService` | `scripts/autoload/steam_service.gd` | GodotSteam wrapper: lobbies, achievements; inert without Steam |
| `Profile` | `scripts/autoload/profile.gd` | Versioned JSON save (`user://profile.json`): XP, cash, unlocks, stats; corrupt-file recovery |
| `Glyphs` | `scripts/ui/input_glyphs.gd` | `{action}` → key or pad glyph in prompts |
| `Settings` | `scripts/autoload/settings.gd` | Options, rebinding (`REBINDABLE`, `GAMEPAD`), accessibility |
| `Telemetry` | `scripts/autoload/telemetry.gd` | Crash reports and anonymous stats, both on by default and turned off in Settings (Sentry), `docs/privacy.md` |

## Scene tree at runtime

```mermaid
graph TD
  Main[scenes/main.tscn · game.gd<br/>session, spawn, HUD wiring] --> Heist[heist.gd · the rules<br/>host-authoritative state machine]
  Main --> Players[Players · player.tscn ×1–4<br/>own movement, interaction routing]
  Main --> UI[HUD · role card · results · pause · captions]
  Main --> Roles[roles.gd · saboteur deal, reveal, payouts]
  Main --> Tracker[objective_tracker.gd · secret objectives]
  Main --> Audio[sfx.gd · music.gd · barks.gd]
  Heist --> Level[Level child · scripts/levels/*_level.gd<br/>built in code: walls, NPCs, loot, obstacles]
  Heist --> Mods[Modules: Hostages · Takedowns · Weapons · Negotiation<br/>Planning · Surprises · Footsteps · SkillChecks · Vfx]
  Heist --> Items[Carryables: loot bags, tools on the van rack]
  Level --> NPC[Guards · Cameras · Civilians · Teller/keyholder]
  Level --> Obs[Obstacles: vault, doors, safe, gates, lasers,<br/>keycard doors, trucks, pay phone, tape recorder]
  Main -. debug builds only .-> Dev[scripts/dev: DebugOverlay F3<br/>ScenarioRunner --scenario]
```

## Test layers

```mermaid
graph LR
  Unit[GUT unit tests<br/>tests/unit, about 790] --> Check[tools/check.sh<br/>CI gate]
  Lint[gdlint<br/>tools/lint.sh] --> Check
  Valid[Validation tests<br/>scenes load, scripts compile,<br/>reachability per level and seed] --> Unit
  Smoke[smoke + session<br/>host and bot client] --> Check
  Quick[3 quick scenarios<br/>real input] --> Check
  Full[tools/playtest.sh<br/>7 scenarios, JSON reports] -.-> Phase[per phase / before merge of gameplay]
  Dev[--dev-*-run<br/>component level] -.-> Phase
```

## Key patterns

- **State:** `heist.state` is one of `STAGING → CASING → ALARM → ESCAPED | FAILED`. Synced through `NetUtil.add_sync()`, one MultiplayerSynchronizer per node.
- **Interactions:** nodes in group `interaction_providers` implement `get_interaction(target, peer) -> {prompt, time, …}` and the RPC `request_interact(target)`. Timed holds use `request_action_start/end`, and the host re-checks them every tick. `player.gd` asks every provider about the target under the crosshair and picks one.
- **F channel:** `Takedowns` (empty hands: takedown or frisk) and `Weapons` (pistol or taser) share one API.
- **Events:** `heist.heist_event(kind, data)` feeds objectives (`objective_tracker.gd`), SFX (`sfx.gd`, which needs an entry for every kind; a test checks), VFX, achievements and the heist log.
- **Gate for every action:** `heist.can_act(peer)`: not cuffed, tied, held or unmasked.
- **Levels:** `Level` subclasses build their geometry in code (`_wall_x`, `_box`, `_add_obstacle`…). `choice()` and mirroring come from the layout seed, so every peer builds the same map. The navmesh is baked at build time.
- **NPCs:** simulated on the host only. Clients see synced position and state. Guards: patrol → suspicion → chase/catch, plus investigating noises. Civilians: a state machine (IDLE, WITNESS, RUN, CALL, PANIC, HELD, TIED, OUT, RELEASED).
- **Text:** `tr()` / `I18n`; `tools/i18n/extract.py` writes `locale/*.po`.

## Phase 4 review (2026-11-29)

**Checked:**
- **Coupling:** modules reach `heist` through a few methods; levels reach it through `heist` and the groups.
- **Signals:** `heist_event` is the one event bus, and a test checks every kind has a sound.
- **Input:** all of it is in `player.gd` plus `game.gd` (pause), using actions only, so rebinding and gamepad work.
- **Saves:** versioned JSON, migrations, unknown keys kept, corrupt-file recovery, all tested in `test_profile.gd`.
- **Seeds:** every peer builds from the layout seed.
- **Navmesh:** every guard can walk his loop on every target in both layouts, plus the training warehouse (`test_mission_reachability.gd`, one layout per test).

**Fixed:**
- T1: the guard's and the civilian's follow steps now move exactly one step whatever the engine frame time, with regression tests.

**Added:**
- Scene and script validation (`test_scenes_load.gd`).
- Reachability per level and seed.
- Lint (Phase 2) and input-driven scenarios (Phase 3).

**Deliberately not done:**
- **Splitting `heist.gd`.** Collaborators are actively changing it (#224, #225 and #228 landed today). An extraction now would be a merge-conflict risk for little player benefit. Do it when it's quiet, one module at a time, behind the existing tests.
- **A resource-driven config rewrite.** Tuning lives in `const`s at the top of each script with tests that pin them. Moving them to `.tres` adds indirection without a designer who needs it yet.
- **Object pooling.** No profile shows allocation cost (`docs/PERFORMANCE.md`).

## Physical bodies (2026-12-03, #409-#412)

- **The first RigidBody3D in the project:** `PhysBody` (`phys_body.gd`), the base for everything physical. Only the host simulates it with Jolt. It syncs one transform (`net_position`, `net_quat`) plus `carried_by` and `asleep`. Clients keep it frozen and kinematic, placed through NetInterp and a slerp. It's on layer 64 with mask world, props and bodies, so players and NPCs walk through it and sight rays ignore it. It freezes after 2 s at rest and goes back where it last lay if it falls below y −12.5.
- **`LimpBody`** is the sack of anyone knocked out. **`LimpBodies`** (under Heist) spawns and frees bodies on every peer by RPC (the police's pattern: per-peer sync visibility, late joiners replayed, Play again cleans up).
- **The character stays in charge of its own rules.** The host keeps an NPC at the floor under its body. A player's own machine keeps them there, so movement networking is unchanged. Tying, dragging, finding bodies and the van all read the character's position.
- **Part 2: loose things** (2026-12-03, #413-#415). Every Carryable gets an **`ItemBody`** (`item_body.gd`, a host-only PhysBody: no synchronizer; mass and box by kind) the first time the host needs it. The item syncs `net_pos` and `tumble`; clients interpolate and slerp, and only its meshes tumble. Parked (at its spot, or placed by a rule) the body is frozen and follows the item; awake (thrown, dropped, shoved, knocked) the item follows the body. `launch()` is a push; landing is "at rest after a throw"; out of reach it moves to the navmesh (`Reach`). **`Shoves`** (under Heist) shoves loose things players walk into. Props topple with their item's body; **`FurnitureItem`** adds the bank's chairs, cones and parcels (`Level._add_furniture`); the **gold cart** is a steered 60 kg body. The Founder's Statue stays non-physical (`physical() = false`). Knock-downs hook in at `Carryable.struck` / `Shoves.item_struck`.

## Known structural debt

- `heist.gd` (1,439 lines) is the hub for rules, boards, the rack and level wiring. New features go in modules, but the core is still large.
- Levels are code-only: no editor-authored scenes, no ceilings, no art.
- There's no animation system (no AnimationPlayer or AnimationTree). Characters are capsules.
- Bags fly on a hand-rolled arc. There are no RigidBody props.
- Rooms behind doors (the casino count room, vaults) are navmesh islands by design: guards never path into them. If a future feature needs guards inside, the door obstacles need navigation links.


## Architecture kit (2026-11-30, `scripts/levels/arch.gd`)

`Arch` is a set of static helpers that give buildings character beyond axis-aligned boxes, without growing `level.gd`. Every helper takes the level first and **unmirrored** points (floor points: `y` = the floor they stand on); the kit mirrors positions *and* geometry on odd seeds itself. `out` is a wall's outward normal; facade pieces sit on the face `WALL_T / 2` from the wall's centre line. The small bank (`bank_architecture.gd`) is the worked example.

**Solid vs visual.** Solid pieces are `StaticBody3D` (layer 1) under the level's navmesh region, so players, guards, `ApproachCheck` and the navmesh all respect them: walls, curved walls, columns, posts, trees (trunk), lamp posts, bollards, benches, planters, hedges, fences, chimneys and roof AC units, `dome(solid=true)`. Everything else is visual only: keep visual pieces at walking height thin (≤0.12 m: steps, kerbs, wall dressing a few cm proud) and anything bigger above **2.75 m** (a jumping player's head reaches 2.7 m). Keep every solid piece clear of the approaches' legs by its radius plus `ApproachCheck.RADIUS`, and of the spawn points, van zone and tool rack (`test_bank_arch.gd` shows how to check it). A barrier between public and private ground, or at a drop off the map, must be at least `Arch.EDGE_MIN` (1.25 m); `fence` and `hedge` default to 1.3 m.

| Group | Helpers (one line each in `arch.gd`) |
|---|---|
| Walls | `wall(a, b)` angled wall between floor points (overlaps neighbours, notes the ceiling); `curved_wall(center, r, from°, to°, gaps)` arcs with door gaps, no seams; `arc_points` |
| Columns, arches | `column(at, r, h, sides)` round/octagonal with base and capital (cylinder collider 1.2 r; `solid=false` for engaged or decorative); `pilaster`; `door_arch(at, along, span, spring, crown)` (visual, spring ≥ 2.9 m); `arcade(from, to, bays)`; `arch_height` (pure) |
| Roofs (visual; `area.position.y` = eaves) | `gable_roof`, `hip_roof`, `mansard_roof`, `sawtooth_roof`, `dome(base, r, h, solid, inner)` |
| Facade (visual) | `band` (plinths, string courses, dados, copings), `cornice`, `window(at, out, w, h, sill, arched)`, `awning`, `canopy` (solid posts), `sign_board` (a Label3D that translates its key), `chimney`, `ac_unit` |
| Outdoor | `tree`, `hedge`, `fence`, `planter`, `lamp_post` (emissive, no light), `bollard`, `post`, `bench`, `kerb`, `pavement` |
| Floors and walls | `checker`, `border`, `rug`; `paint_room(rect, base, colour, dado)`: wall colour zoning on the room faces, only where a wall really is (reads the level's colliders; doorways, vents, breaches and obstacles stay bare) |
| Materials | `mat(colour, roughness, metallic, emission)` (shared, so they batch), `glass` (opaque glossy), `PALETTES` / `palette(name)`: `bank`, `street`, `industrial`, `luxury` |
| Custom geometry | `buf(level)` / `part(level, parts, material)` give a `Buf` (`tri`, `quad`, `box`, `cylinder`, `dome`, `blob`) in level space; `emit(level, name, parts)` makes one mesh per material |

**Ceilings.** A wall noted for the ceiling adds its bounding box to the building's, and the ceiling is that box: give round or angled buildings their own roof (`dome`, `gable_roof`) and pass `ceiling=false`, or the square ceiling shows outside the curve. Columns that reach a ceiling now keep light fittings off them too (`_ceiling_boxes` reads cylinders).

**Static batching.** `Level.build()` ends with `Arch.batch_static(self)` on rendering peers (not headless: tests and headless hosts keep their nodes). It merges every plain, visible, opaque visual mesh into one `ArrayMesh` per material, shadow setting and 16 m cell, then frees the originals. It never touches anything with a script (NPCs, props, loot, scripted obstacles), an `interact_id` (doors, the vault), a `Breach*` (hidden in the assault), the van (painted), a body with an `ObstacleDress` (it swaps the box for a model), transparent or textured materials, or a node with `no_batch` meta: set that meta on anything a level later moves, hides or recolours. On the bank it took draw calls from 920 to about 545 before the showcase (`docs/PERFORMANCE.md`).

## Storeys (2026-11-30, #259 rev. 2)

Maps can stack storeys: storey *k*'s floor is at `Storey.y(k)` (3.7 m apart), basements are negative. `scripts/levels/storey.gd` holds the shared floor rules every distance check uses: `same`, `near` (flat range + same floor), `in_vertical_view` (no seeing straight up or down an atrium), `in_area` (floor-aware boxes), `hears` (noise muffled through floors) and `settle` (NPC gravity when they aren't walking). Level builders take the floor height from their points (`base` for walls); `_slab` makes floors with holes, `ground_holes()` cuts the ground for stairs down, and ceilings are per building per storey. Any new range check across the map should use `Storey.near`, not a flat `Vector2` distance.
