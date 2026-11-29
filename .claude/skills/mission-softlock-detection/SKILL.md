---
name: mission-softlock-detection
description: "Use to find states in a Heist Roulette heist where the crew can no longer win or lose (softlocks): unreachable objectives, a lost required tool, a door that can't open, a timer that never ends."
---

# Mission softlock detection

- **Definition**: the heist is in progress, nothing has progressed for N seconds, and no win or fail path is reachable.
- Scenarios assert the heist reaches a terminal state (escaped or failed) within their time limit, and report the last heist events if not.
- **Reachability**: every required obstacle has a way to open it (a tool on the rack, a keyholder, a code), and every tool has a spawn. `tests/unit/test_mission_reachability.gd` checks this per level and seed.
- **Lost items**: a dropped tool or bag below y = -20 must respawn.
- Report the seed, the level and the last heist events for any softlock.
