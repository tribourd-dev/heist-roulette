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
| `Telemetry` | `scripts/autoload/telemetry.gd` | Opt-out crash reports, opt-in stats (Sentry), `docs/privacy.md` |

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

## Known structural debt

- `heist.gd` (1,439 lines) is the hub for rules, boards, the rack and level wiring. New features go in modules, but the core is still large.
- Levels are code-only: no editor-authored scenes, no ceilings, no art.
- There's no animation system (no AnimationPlayer or AnimationTree). Characters are capsules.
- Bags fly on a hand-rolled arc. There are no RigidBody props.
- Rooms behind doors (the casino count room, vaults) are navmesh islands by design: guards never path into them. If a future feature needs guards inside, the door obstacles need navigation links.


## Storeys (2026-11-30, #259 rev. 2)

Maps can stack storeys: storey *k*'s floor is at `Storey.y(k)` (3.7 m apart), basements are negative. `scripts/levels/storey.gd` holds the shared floor rules every distance check uses: `same`, `near` (flat range + same floor), `in_vertical_view` (no seeing straight up or down an atrium), `in_area` (floor-aware boxes), `hears` (noise muffled through floors) and `settle` (NPC gravity when they aren't walking). Level builders take the floor height from their points (`base` for walls); `_slab` makes floors with holes, `ground_holes()` cuts the ground for stairs down, and ceilings are per building per storey. Any new range check across the map should use `Storey.near`, not a flat `Vector2` distance.
