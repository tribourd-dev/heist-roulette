# Game design (summary)

> The one-page version. **The full design is `docs/DESIGN.md`** (pitch, saboteur, heist structure, per-milestone notes); system specs are in `docs/superpowers/specs/`. This page is the identity every feature is judged against.

## Identity

**Heist Roulette** is a first-person co-op heist for 1–4 players with a twist: one of the crew may be a **saboteur**. You case a target unmasked, mask up, and pull off the job with tools, hostages and nerve. Meanwhile everyone has a secret objective, and someone might be quietly making it go wrong. The tone is a **comedic caper**: non-lethal, exaggerated, never grim.

Inspirations, used as references only: Payday 2 (mission structure, progression), Hitman (freedom, NPC readability), Dishonored (interconnected systems), Left 4 Dead 2 (directed pacing), Teardown and Garry's Mod (physical comedy).

## Pillars

1. **Trust no one, but you need everyone.** Co-op tasks need teammates, and any of them could be the saboteur. Every action is also evidence.
2. **Plan, then improvise.** Casing, hires and the brief set up a plan; guards, civilians, phones and surprises break it. Recovering is the fun.
3. **Readable systems, emergent stories.** Every NPC and device works by visible, fair rules, so players can predict, exploit and laugh at them.
4. **Caper, not crime sim.** Fictional abstractions (meters, holds, prompts) and slapstick consequences. No real-world procedure.

## The loop

- **Every 5 seconds:** move, look, crouch; read a guard's "?"; hold E on something.
- **Every 30 seconds:** solve one obstacle (a door, the panel, a hostage, a phone), or recover from being noticed.
- **Every 5 minutes:** a heist ends: escape or bust. Then the reveal (who was the saboteur, who did their objective) and the payout.
- **Between heists:** rank, cash, cosmetics; pick the next target, tier and hires.

## Signature mechanics

- **The saboteur reveal**: secret objectives (loyal or chaos) and deniable sabotage tasks.
- **Casing unmasked**: the first beat of a heist; scouting has a cost (the security tapes). Scouting also reads the crowd (Phase 6). Civilians are calm, nervous (they scream and guards come), bold (they report fast) or nosy (they come to look at loud noises). That changes who you grab first, where you sprint, and whether you deal with that customer before masking up.

## Feature list

`README.md` (the controls table) lists every player-facing mechanic. `docs/ARCHITECTURE.md` maps them to code.
