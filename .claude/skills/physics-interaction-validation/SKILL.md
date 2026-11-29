---
name: physics-interaction-validation
description: "Use when adding or changing carried, thrown or knocked-over objects, doors, or physics props in Heist Roulette. Trigger on: physics prop, throw, knock over, carry, door, rigid body, stuck object."
---

# Physics interaction validation

- Jolt is the physics engine (project default). Props are host-simulated RigidBody3D; clients get position sync.
- For every prop check: it sleeps at rest; it can't tunnel through walls at throw speed; it can't trap a player in a doorway or block an objective (a required door, the van); it stays in the level (respawn below y = -20).
- Test at different rates: run the scenario with `--fixed-fps=30` and at the default, and compare outcomes.
- Noise: impacts above the threshold call `heist.make_noise(pos, radius, false)`; check guards react with `--log`.
- Budget: count awake bodies in the debug overlay; keep the `--perf` physics p95 under 2 ms on the bank.
