---
name: level-validation
description: "Use after editing a Heist Roulette level script (`scripts/levels/*.gd`) or adding a variant. Trigger on: new level, layout change, variant, spawn, navigation."
---

# Level validation

1. All seeds build: run every level with `--seed=0`, an odd seed (mirrored) and a random one; no errors in `--log`.
2. Reachability (see `mission-softlock-detection`): every objective, tool, van and exit reachable from the spawn.
3. Navigation: no NPC flagged stuck in the debug overlay during a 60 s `--start-heist` run.
4. Sightlines: restricted areas visible to at least one guard or camera, and at least one unseen route exists.
5. Look at it: `--shot=PATH --start-at=X,Z` from the entrance and the main room. Readable landmarks? A ceiling?
6. `--perf=10` against the baseline in `docs/PERFORMANCE.md`.
