# Performance

> Budgets, method and history: **`docs/qa/performance.md`** (the authoritative page, #97). This file only records the latest baseline and the open questions.

## Baseline (2026-11-29, Phase 1, `main` after #212 plus the stealth movement branch)

Same machine and method as `docs/qa/performance.md`. Headless host, seed 0, Normal, `--start-heist --saboteur=none --start-at=0,40 --perf=10`:

| Target | Simulating | Process ms avg / p95 | Physics ms avg / p95 | Nodes |
|---|---|---|---|---|
| Bank | 3 guards, 2 cameras, 2 civilians | 0.68 / 1.08 | 0.73 / 0.90 | 733 |
| Jewelry | 1 guard, 2 cameras, 7 civilians | 0.69 / 1.28 | 0.85 / 0.94 | 779 |
| Casino | 2 guards, 3 cameras, 8 civilians | 0.65 / 1.16 | 0.92 / 1.46 | 788 |
| Depot | 3 guards, 2 cameras, 2 civilians | 0.68 / 1.42 | 0.72 / 0.79 | 765 |
| Training | 1 guard, 1 camera, 1 civilian | 0.66 / 1.45 | 0.66 / 2.38 | 669 |

Windowed (vsync): bank and casino both **58 fps**. Frame-time p95 22–25 ms, worst 69–75 ms; the worst frame is in the first second (the level build).

**Reading it:**
- The host simulation is about 1.4–1.6 ms, inside the 4 ms budget.
- Process time rose from about 0.42 to about 0.68 ms since the earlier baseline. The cause is the batch of host modules added since (tapes, negotiation, phones, planning, surprises, footsteps). That's still small.
- Windowed process/physics columns include the vsync wait: don't read them as cost. (The first audit draft did; corrected.)

## Phase 8 check (2026-11-29)

Casino windowed with the greybox ceiling: 59 fps, frame avg 16.95 ms, p95 21.9 ms, worst 32 ms (the first second). That's no measurable change from the 58 fps baseline.

## Open questions

- No GPU timing, draw-call or VRAM figures yet: greybox only. Repeat once art lands (#70, #118).
- Not measured yet: 4 players on Hard, and the Steam Deck (#97).
- Per-frame string building in `game.gd _banner_text` and Label3D updates are cheap now. They should be watched once more HUD lines exist.
