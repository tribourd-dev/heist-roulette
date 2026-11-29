# Architecture

> How Heist Roulette is put together. Kept short. Each system's details live in its script's `##` header and its spec under `docs/superpowers/specs/`. Updated 2026-11-29 (Phase 1 baseline).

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
  Heist --> Mods[Modules: Hostages · Takedowns · Weapons · Negotiation<br/>Planning · Surprises · Footsteps · Vfx]
  Heist --> Items[Carryables: loot bags, tools on the van rack]
  Level --> NPC[Guards · Cameras · Civilians · Teller/keyholder]
  Level --> Obs[Obstacles: vault, doors, safe, gates, lasers,<br/>keycard doors, trucks, pay phone, tape recorder]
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

## Known structural debt (from the Phase 1 audit)

- `heist.gd` (1,407 lines) is the hub for rules, boards, the rack and level wiring. New features go in modules, but the core is still large.
- Levels are code-only: no editor-authored scenes, no ceilings, no art.
- There's no animation system (no AnimationPlayer or AnimationTree). Characters are capsules.
- Bags fly on a hand-rolled arc. There are no RigidBody props.
- Several "follow" helpers set `velocity = step / delta` before `move_and_slide()`. That's only right inside the physics frame (fixed for the teller in #211; `civilian.gd:199` and `guard.gd:220` remain).
