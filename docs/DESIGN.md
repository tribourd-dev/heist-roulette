# Heist Roulette — Design Doc

> Status: v0.2 draft · Engine: Godot 4.7 · Target: Steam (PC), 2–4 player online co-op · **First-person**

## 1. Pitch

**A co-op heist where everyone spins a secret wheel before the job — and some of you are working for the other side.**

Pull off procedurally generated vault jobs with friends. Before each heist, every player secretly spins the Roulette and gets a personal objective. Most are harmless ("steal the golden duck"), some are chaotic ("trip at least 3 alarms"), and some are pure betrayal ("make sure the crew escapes with less than $10k").

## 2. Pillars

1. **Paranoia is fun** — every mistake *might* be sabotage. Accusations are the content.
2. **Short, punchy runs** — a heist is 8–15 minutes. Always "one more job".
3. **Up close and personal** — first-person, low-poly. You only see what *you* see, so a teammate slipping out of view is suspicious, and a streamer's audience shares their paranoia.
4. **Friends-first** — no matchmaking needed; Steam invites, host-run games, no servers.

## 3. Core loop

```
Lobby → Spin the Roulette (secret objectives) → Plan (pick loadout, see blueprint)
  → Heist (sneak / loot / escape) → The Reveal (objectives exposed, payouts, accusations)
  → Spend cash on unlocks → next job
```

## 4. The Roulette

Each player draws one objective from a weighted pool. Objectives come in three colours:

| Type | Share | Examples | Payout |
|------|-------|----------|--------|
| **Loyal** (green) | ~60% | Steal a specific item; escape with no damage; crack the vault yourself | Bonus cash |
| **Chaos** (yellow) | ~30% | Trip 3 alarms; carry the heaviest loot bag; knock out every guard | Bonus cash + cosmetic token |
| **Saboteur** (red) | 0–1 per game | Crew escapes with < $X; a specific teammate gets caught; destroy the main prize | Big bonus — but only if not voted out |

Rules:
- Max one Saboteur per game (sometimes zero — this keeps paranoia alive).
- Mid-heist **Accuse**: once per heist the crew can vote to "cuff" someone. Wrong vote = penalty.
- **The Reveal** screen is the hero moment: wheels re-spin dramatically, objectives flip one by one. Design this for clips.

### M3 implementation notes (the draw)

- Pool and draw live in `scripts/gameplay/objectives.gd` (`Objectives`, pure/static, unit-tested). Objectives are written against what the M2 bank can observe.
- **Saboteur**: in a game with 2+ players, 60% chance (`SABOTEUR_CHANCE`) that one random player is the Saboteur; otherwise nobody is. Never more than one, and a solo player never is.
- **Everyone else**: Loyal vs Chaos at 2:1, giving roughly the 60/30 split. No objective is dealt twice in one game.
- **Pool**:
  - Loyal ($1.5k–2.5k): crack the vault yourself; secure 2 bags yourself; escape with no alarm; disable the cameras yourself; whole crew escapes.
  - Chaos ($2k–3k + cosmetic token): set off the alarm; secure the most valuable bag; grab both cash drawers; get caught then freed by a teammate.
  - Saboteur ($8k, only if not voted out): crew escapes with < $10k; heist fails; vault never cracked.
- The draw takes a seeded `RandomNumberGenerator`, so the host can reproduce a game's draw from its seed.

## 5. Heist structure

- **Vaults** are built from hand-authored room chunks (entrance, security office, corridors, vault, escape route) assembled procedurally.
- **Guards** follow patrol routes with vision cones; cameras and laser grids are the main hazards.
- **Loot** is physical: bags slow you down, can be thrown, dropped, stolen by teammates.
- **Escape**: van timer starts after the vault opens. Leave on time or get left behind.

### M2 implementation notes (the bank)

- Level is built in code (`scripts/gameplay/heist.gd`) from a simple box layout: hall, security office, vault antechamber, vault, street with van. Navmesh is baked at load for guards.
- **Guards** (3): patrol routes; vision cone 80° / 11 m (shown by their flashlight); suspicion "?" builds faster up close; full = alarm. On alarm they chase at 4.0 m/s and catch within 1.2 m.
- **Cameras** (2): sweep ±40°, 52° cone / 13 m, ~0.8 s to spot. Disabled at the office security panel (4 s hold).
- **Vault**: 6 s hold to crack. 6 bags inside ($2.5k–$7.5k) + 2 cash drawers in the office ($1k).
- **Speeds**: walk 4.5, sprint 7.0, carrying 3.4 (no sprint/jump) — guards (4.0) catch loot carriers, so dropping loot is a real decision.
- **Alarm** → 90 s police timer. Lose if the timer runs out or everyone is caught. Win by leaving in the van with at least one crew member in the green zone.
- All rules run on the host; clients send `request_interact` / `request_drop` RPCs which the host re-validates (range, state).

## 6. Progression (meta)

- Cash → unlock gadgets (lockpicks, EMP, decoy duck), new vault themes (bank, museum, casino, space station), new objective cards.
- Cosmetics: masks, outfits, van paint — the main long-term chase.
- No microtransactions at launch.

## 7. Tech plan

| Area | Choice |
|------|--------|
| Engine | Godot 4.7, GDScript |
| Networking | Host-authoritative, `MultiplayerSynchronizer` / RPCs. ENet for dev, GodotSteam P2P for release — both behind `Network` autoload |
| Lobby | Steam lobbies + friend invites (GodotSteam) |
| Procgen | Room-chunk graph with seeded RNG (seed shared by host so all clients build the same map) |
| Testing | GUT unit tests for objectives/procgen; multiple local instances for netcode |
| Art | Kenney placeholders → low-poly style pass later |

## 8. Milestones

| # | Milestone | Done when… |
|---|-----------|------------|
| **M1** | Networking skeleton | 2–4 players host/join over LAN, move around in one room, positions in sync |
| M2 | Core heist | One hand-made vault: guards, loot bags, alarm, escape van, win/lose |
| M3 | The Roulette | Secret objectives, Saboteur, Accuse vote, Reveal screen |
| M4 | Procedural vaults | Chunk-based generation, 2 themes |
| M5 | Meta progression | Cash, unlocks, cosmetics, save data |
| M6 | Steam + Demo | GodotSteam lobbies/invites, achievements, Next Fest demo build |

## 9. Open questions

- ~~Top-down vs first-person?~~ **Decided: first-person**, low-poly 3D. Consider a third-person "spectate" view for caught players.
- Proximity voice chat? Even more valuable in first-person and huge for streamer content, but adds scope — revisit after M3.
- Price point: $9.99–$14.99 with a 4-pack bundle discount.
