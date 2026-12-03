# Performance budget and Steam Deck pass (#97)

The target is **60 fps on the minimum spec**, and **Steam Deck Verified**. This page has the minimum spec, the frame budgets, how to measure them, the baselines so far, and the Deck checklist. Re-capture the GPU numbers after the art pass (#70, #148, #149): today everything is greybox, so rendering is nearly free.

## Minimum and recommended spec (proposal, for the store page, #87)

| | Minimum (60 fps, Low) | Recommended (60 fps, High) |
|---|---|---|
| OS | Windows 10 64-bit, SteamOS 3 | Windows 10/11 64-bit |
| CPU | 4 cores, ~3 GHz (Intel i5-6500 / Ryzen 3 1200) | 6 cores (Intel i5-9600K / Ryzen 5 3600) |
| RAM | 8 GB | 16 GB |
| GPU | GTX 960 / RX 470 (4 GB), Vulkan 1.2 | GTX 1660 / RX 5600 XT |
| Disk | 2 GB | 2 GB SSD |
| Network | Broadband for online play | |

## Budgets (per frame, 60 fps = 16.6 ms)

| Item | Budget | Why |
|---|---|---|
| **Host simulation** (process + physics, headless) | **≤ 4 ms** at 4 players on Hard, busiest target | The host runs every guard, camera, civilian and hostage for everyone, then renders its own frame on top |
| **Client simulation** | ≤ 2 ms | Interpolation and visuals only |
| **Rendering** (min spec, Low) | ≤ 10 ms | Leaves headroom for spikes |
| **Single-frame spikes** | ≤ 33 ms, never during play | No hitch when a level loads mid-session |
| **Scene size** | ≤ 2,000 nodes per level | Today about 700 |
| **Grand Bank only** | nodes ≤ 4,500, draw calls ≤ 1,100 (worst viewpoint), build ≤ 2 s: **reported, not gating (owner, 2026-12-02)**. The floor is about 60 fps at the worst viewpoint on the dev machine, a load under about 5 s, and about 30 NPCs | The owner lifted the caps for the polish pass (`docs/DECISIONS.md`) |
| **Draw calls** (after art) | ≤ 1,500 on Low | Check with the windowed `--perf` capture and Godot's monitors |
| **Memory** | ≤ 2 GB | Below the Deck's shared-memory pressure |

## How to measure

```
"$(godot_bin)" --headless --path . -- --host --level=casino --seed=0 --start-heist --saboteur=none --start-at=0,40 --perf=10 --quit-after=13
```

- **Headless** measures the simulation (CPU) only: process and physics times.
  - Headless frames are paced at about 145 fps, so ignore its frame time.
  - `--start-at=0,40` keeps the host player off the map, so guards don't chase it.
- **Windowed** (drop `--headless`) adds rendering. It's vsync-locked: use frame time and fps, not the process and physics columns, which include the engine waiting for vsync.
- Capture each target, on Normal and Hard, with 1 and 4 players. A 4-player capture needs clients joining (`--join`), or `--tutorial`'s bots on the warehouse.

## Baselines (2026-11-29, greybox, a desktop with an RTX 2060)

Headless, host only, seed 0, Normal, 10 s:

| Target | Simulating | Process ms avg / p95 / max | Physics ms avg / p95 / max | Nodes |
|---|---|---|---|---|
| Bank | 3 guards, 2 cameras, 2 civilians | 0.42 / 1.14 / 1.93 | 0.77 / 0.53 / 17.13 | 672 |
| Jewelry Store | 1 guard, 2 cameras, 7 civilians | 0.44 / 1.10 / 2.37 | 0.82 / 0.63 / 19.17 | 718 |
| Casino | 2 guards, 3 cameras, 8 civilians, lasers | 0.42 / 1.34 / 2.01 | 0.79 / 0.59 / 15.02 | 726 |
| Casino, re-measured with the 2 s warm-up | same | 0.51 / 1.27 / 1.27 | 0.59 / 0.75 / **0.75** | 739 |
| Depot | 3 guards, 2 cameras, 2 civilians | 0.43 / 1.16 / 2.97 | 0.84 / 0.67 / 17.29 | 704 |

Windowed, the bank and the casino: **58 fps** (vsync-bound) with a frame-time p95 of 18–21 ms.

**What this says:**
- The host simulation averages about **1.3 ms**, well inside its 4 ms budget, with plenty of room for 4 players and Hard.
- The **15–19 ms physics "spike"** in the first captures was the level build, not play. The monitor keeps reporting that one physics frame (the navmesh bake and first navigation sync) for about the first second after the build, then it's gone. The probe now warms up for 2 s, and play shows no physics frame over 5 ms. A level build happens at session start, on a job-board switch and on Play again (always at the van, before the heist), so it's never mid-heist.

## Steam Deck checklist (Valve's "Deck Verified" criteria)

| Criterion | Status |
|---|---|
| **Input**: the game is fully playable with the Deck's controls, with gamepad defaults for every action | Partly: gamepad defaults exist (`settings.gd`). Check aiming and look sensitivity on the sticks, and the hold-E/T interactions on face buttons |
| **Glyphs**: on-screen prompts show controller buttons, not keys, when a controller is in use | ✓ (text): prompts use `{action}` tokens filled by the `Glyphs` autoload with the rebound key, or the gamepad button once a pad was used last. Icon art comes with the UI art pass (#73) |
| **Text input**: an on-screen keyboard where text is typed | ✓: focusing the Join IP field with a gamepad opens Steam's floating keyboard (`SteamService.show_keyboard`). Steam lobbies avoid typing anyway (#139) |
| **Readability**: text legible at 1280×800, with the smallest text ≥ 9 px tall | ✓ for the HUD: the smallest is about 15 px at 1280×800 (`docs/screenshots/deck-1280x800.png`). Label3D signs in the world still need a look on a real Deck |
| **Resolution**: 1280×800 (16:10) supported by default | ✓: the stretch aspect is `expand`, so 16:10 shows more of the view instead of black bars, and the anchored HUD follows |
| **Performance**: a stable 30 fps or better at the default settings (aim for 60) | Re-capture after the art pass; set a "Deck" preset in Settings (lower shadows, 40 fps cap) |
| **Launcher**: none, and no external anti-cheat | ✓ |
| **Offline**: playable without a network (solo tutorial) | ✓ (the tutorial runs with bots, offline) |
| **Suspend / resume**: survives a sleep without losing the session state | Check: an online session will drop; solo must resume |

## Follow-ups to file when the art lands

- Re-capture every target windowed on min-spec hardware, and on a Deck.
- If level builds get heavier with art, bake the navmesh on a thread (`bake_navigation_mesh(true)`) and wait for `bake_finished` before allowing "Start heist".
- Controller glyphs in prompts, and the on-screen keyboard for the IP field.
