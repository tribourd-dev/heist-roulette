---
name: game-feel-evaluation
description: "Use to judge or improve how Heist Roulette feels moment to moment: movement, camera, interaction feedback, impacts, UI responsiveness. Trigger on: feels floaty, unresponsive, juice, feedback, polish, game feel."
---

# Game feel evaluation

Automation can measure responsiveness; only people can judge feel. Say which one you did.

- **Measurable**: frames from an action press to a velocity change, time to top speed and to stop, camera FOV and offset curves, prompt-to-progress delay. Log them in a scenario report and compare before and after.
- **Per action**: anticipation (prompt, highlight), action (sound and visual together), result (state change visible within 100 ms), recovery (the player can act again at once).
- Every camera motion (bob, FOV kick, landing dip) has a setting and respects reduced motion.
- Don't add feedback that hides information (shake during stealth, flashes over prompts).
- Write before-and-after observations in `docs/PLAYTEST_REPORT.md`.
