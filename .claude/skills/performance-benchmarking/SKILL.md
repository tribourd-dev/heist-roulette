---
name: performance-benchmarking
description: "Use to measure Heist Roulette performance repeatably and compare against the baseline. Trigger on: is it fast, fps, frame time, profile, optimise, benchmark, performance regression."
---

# Performance benchmarking

- **Repeatable**: `tools/bench.sh` runs every level headless (`--host --start-heist --seed=0 --saboteur=none --start-at=0,40 --perf=10`) and writes `.smoke/bench.json`. Compare against `docs/PERFORMANCE.md`.
- Windowed runs add GPU and vsync: read frame time, never the process column (it includes the vsync wait).
- Budgets (`docs/qa/performance.md`): host sim under 4 ms; 60 fps on the minimum profile.
- Measure before optimising; record method, machine and result. Under 5% is noise unless repeated.
