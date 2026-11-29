---
name: npc-behavior-debugging
description: "Use when a Heist Roulette guard, civilian, teller or camera behaves wrongly: stuck, oblivious, omniscient, jittering, wrong state. Trigger on: guard is stuck, NPC doesn't react, civilian weird, AI bug."
---

# NPC behaviour debugging

1. Reproduce with a seed: `--seed=0 --level=ID --start-heist --log`. `--log` prints guard positions and states once a second.
2. Open the debug overlay (F3 or `--debug-overlay`): NPC states and stuck flags.
3. Write a GUT test that steps the NPC directly (`_patrol`, `_think`, `step` with `process_mode` disabled). Known trap: `velocity = step / delta` then `move_and_slide()` moves by the engine frame time, not your delta (#211).
4. Check the information model: what the NPC can know (sight cone, noise radius, walls) must match what the HUD tells the player.
5. Fix, rerun the seed, compare the `--log` traces.
