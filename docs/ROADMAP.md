# Heist Roulette — Production Roadmap

> Owner: team lead · Status: v1, 2026-11-28 · Living document: update it when a milestone closes or scope changes.
> Game design lives in [`DESIGN.md`](DESIGN.md). Feature specs live in [`docs/superpowers/specs/`](superpowers/specs/). This file is **how we get from today to a shipped 1.0**.

## 1. What we're shipping

**Heist Roulette 1.0** is a first-person, 3–4 player online co-op heist game on Steam (PC, Steam Deck Verified). It has a hidden traitor:
- The crew arrives in a van full of tools.
- One player is secretly the **saboteur**.
- Everyone else has a secret personal objective.
- The crew plans from a job brief, picks tools, and pulls off the job.
- The saboteur tries to get the alarm tripped and run out the clock.
- Suspects get grabbed and tied up by their own crew.
- The **reveal** at the end is the clip moment.

### 1.0 scope (target)

| Area | 1.0 target |
|---|---|
| **Targets (levels)** | 4 hand-built targets: **Bank**, **Jewelry Store**, **Casino**, **Armored Truck Depot**. Each has 2–3 layout variants and randomised elements (guard routes, loot spread, vault position). |
| **Tools** | ~10 physical tools, each with a clean use, plus a dirty fallback for every essential step |
| **People** | Guards (patrol, investigate, search, chase), civilians (witness, panic, hostages), one or more "key" NPCs per level (e.g. the teller) |
| **Social** | Saboteur + crew objectives (~30), grab/tie/untie, **proximity voice chat**, the reveal |
| **Online** | Steam lobbies, invites, P2P, late join into staging, smooth remote movement |
| **Progression** | Cash and payouts, crew rank, unlocks (cosmetic masks/outfits/van paints, tool variants), save data + Steam Cloud, stats |
| **Look & sound** | A consistent stylised low-poly art direction, animated characters and first-person hands, full SFX, adaptive music (stealth → alarm), polished UI |
| **Shell** | Main menu, lobby, settings (graphics, audio, controls, rebinding, FOV, sensitivity), tutorial heist, accessibility, 6 languages |
| **Release** | Store page, trailer, Next Fest demo, achievements, crash reporting, launch + post-launch plan |

### Non-goals for 1.0

- Matchmaking with strangers or a server browser (friends-first; revisit after launch).
- Dedicated servers (host-run P2P only).
- Consoles other than Steam Deck.
- Microtransactions.
- A single-player story.
- Procedurally assembled levels (replaced by hand-built targets with variants).

## 2. Phases and milestones

| Phase | Milestone | Goal | Exit criteria (all must hold) |
|---|---|---|---|
| Prototype | ~~M1 Networking~~ ~~M2 Core heist~~ ~~M3 The Roulette~~ | Prove the loop | **Done**: first-person LAN co-op, the bank heist, the saboteur mode and the reveal |
| **Systems** | **M4 Van tools** | Tools make planning matter | Every M4 issue closed; `--dev-tools-run` passes; a 4-player playtest uses every tool |
| | **M5 Levels + hostages** | More than one target; civilians | A level framework (host picks the target in staging); the **Jewelry Store** playable end to end; civilians witness/panic; hostages can be tied and moved to a hostage area |
| | **M6 Online & voice** | Playable over the internet with friends | Steam lobby + invite join works between two homes; proximity voice chat; remote players move smoothly at 150 ms ping; host leaving ends the session cleanly |
| **Vertical slice** | **M7 Vertical slice** | One heist that looks and sounds like the final game | The bank at final quality: art direction, characters, first-person hands, lighting, all SFX, adaptive music, final UI; median playtest rating ≥ 4/5 |
| **Production** | **M8 Progression & economy** | Reasons to come back | Payouts, rank, unlocks, save + Steam Cloud, a tuned economy sheet, the post-heist summary |
| | **M9 Content complete** | All 1.0 content in | 4 targets with variants, ~10 tools, ~30 objectives, sabotage tasks per level, difficulty tiers; every target playable start to finish |
| **Alpha → Beta** | **M10 Steam page + demo** | Wishlists | Store page live, trailer, demo (bank) for Next Fest, achievements, crash reporting, Steam Playtest running |
| | **M11 Beta & polish** | Shippable quality | Settings, accessibility, tutorial, localisation (EN + 5), performance at 60 fps on min spec, Steam Deck Verified checklist, zero open P0/P1 bugs |
| **Launch** | **M12 Launch 1.0** | Ship | Release candidate signed off, launch checklist done, day-1 patch process rehearsed, post-launch roadmap published |

### Order and overlap

- M4 → M5 → M6 are mostly sequential for gameplay. **Art and audio pre-production** (style guide, character concepts, audio direction) starts **during M5** so M7 isn't blocked on it.
- **M6 (online) can run alongside M5**: different people, different files (`network.gd`, a new Steam layer).
- M8 and M9 overlap. The M10 demo is cut from the M7 vertical slice plus whatever of M8/M9 is ready.

### Where it stands (2026-11-29)

| Milestone | State |
|---|---|
| M4 Van tools, M5 Levels + hostages | Code complete. Each epic waits on one 4-player playtest (`docs/qa/test-plan.md` §6) |
| M6 Online & voice | Steam transport, lobbies, invites and names are in. Left: proximity voice (#62, #127) and the two-homes playtest (#129) |
| M7 Vertical slice | Lighting, first SFX and effects are in. Left: **art and music by artists**: characters, hands, the bank and UI art (#68–#70, #73), music (#72), voice barks (#120); the asset list is #117 |
| M8 Progression & economy | Code complete (payouts, rank, Locker, save). Left: Steam Cloud and tuning from playtest logs |
| M9 Content complete | Code complete (4 targets, 10 tools, 29 objectives, layouts, tiers). Left: the playtest, and the Jewelry Store art (#118) |
| M10 Steam page + demo | Demo build, achievements and crash reporting are in. Left: store art (#87) and the trailer (#88), which need the vertical slice |
| M11 Beta & polish | Settings, localisation, the tutorial, the performance budget and the Deck fixes are in. Left: accessibility review, the Deck hardware pass, P0/P1 bugs from the beta |
| M12 Launch | The launch checklist and hotfix process (#100, #101) and the post-launch plan below |

### Improvement project (from 2026-11-29)

The game is a **playable prototype** (`docs/QUALITY_SCORECARD.md`). Polish the **bank vertical slice** before adding scope. The phased plan:

1. Phase 1, audit and baseline (`docs/audit/2026-11-29-baseline.md`).
2. Tools.
3. Runtime playtesting.
4. Architecture.
5. Game feel and interactions.
6. NPC intelligence.
7. Creative depth and replayability.
8. Presentation.
9. Performance and release.
10. An independent studio review.

The ranked gameplay and technical backlogs are in the baseline doc. Progress is recorded in `docs/PROGRESS.md`.

### After 1.0 (post-launch roadmap, #102)

Post-launch is driven by what the beta and launch data say: heist logs, opt-in stats, reviews and the community. These are the candidates in priority order, each a milestone of its own once 1.0 ships. The order gets revisited monthly.

| Update | What | Why players would care | Signal that moves it up |
|---|---|---|---|
| **P1 Patch cadence** (first 6 weeks) | Weekly fixes, saboteur balance passes from the heist logs, quality-of-life (quick rematch, kick and vote-kick, ping display) | A stable game and a fair saboteur matter more than new content | Crash rate, the saboteur win rate outside 35–50%, review complaints |
| **P2 Fifth target** (~3 months) | The Museum: a night-time gallery with pressure plates and a curator keyholder; a new tool/obstacle pair, as with every target | Fresh plans for regular crews | Average heists per player levelling off |
| **P3 Matchmaking + lobby browser** | Public lobbies, quick-join, a 3/4-player filter, region | Players without a full friend group can play | Share of hosts who never get a full crew; a growing solo-tutorial-only audience |
| **P4 New modes** | **Two saboteurs** at 5–6 players (needs the crew cap raised and tested); **Heist series**: three targets in a row, where cash and suspicion carry over | Replayability for regular groups | Session length, repeat-play rate |
| **P5 Cosmetic seasons** | Seasonal mask and outfit sets earned by playing (no paid loot boxes, as in M8) | Something to chase without touching balance | Rank-50 share of active players |
| **P6 Workshop / custom targets** | Level framework docs, a target template, Steam Workshop upload | Community-made heists extend the game's life cheaply | Modding interest, a stable framework API |
| **P7 Console and Deck verified ports** | After Verified on Deck: console feasibility study (GodotSteam alternative networking) | Reach | Sales curve after launch |

Rules for post-launch:
- **No pay-to-win, ever.** Paid content, if any, is new targets or cosmetics; DLC targets are playable by everyone in a lobby where the host owns them.
- **Every content update keeps the clean/dirty-way rule** (van tools spec) and ships with tests and a `--dev-tools-run` path.
- **Saboteur balance is checked from data before anything else ships.**

## 3. Disciplines and ownership

Everyone works through GitHub issues. Each issue carries **one `area:` label**, which is its discipline. Anyone (human or Claude) can claim any unassigned issue.

| Label | Discipline | Owns |
|---|---|---|
| `area:gameplay` | Gameplay engineering | Heist rules, tools, objectives, saboteur, restraints |
| `area:ai` | AI engineering | Guards, civilians, NPC behaviour, navigation |
| `area:network` | Network engineering | Sync, RPCs, Steam, voice, reconnects |
| `area:level` | Level design | Target layouts, variants, obstacles, loot placement |
| `area:design` | Game design | Specs, balance, economy, objectives, tuning |
| `area:art` | Art | Style guide, models, materials, lighting, VFX, animation |
| `area:audio` | Audio | SFX, music, voice, mix |
| `area:ui` | UI/UX | HUD, menus, screens, accessibility of UI |
| `area:tooling` | Tools & build | CI, tests, dev flags, pipelines |
| `area:qa` | QA | Test plans, playtests, bug triage, performance captures |
| `area:production` | Production | Roadmap, store page, marketing assets, release |

Type labels:
- `type:epic`: one per milestone. It's a checklist of the milestone's issues and its exit criteria.
- `type:design`: the deliverable is a **spec** in `docs/superpowers/specs/`, approved by the owner before any code is written.

## 4. How we work

The workflow in [`CLAUDE.md`](../CLAUDE.md) applies to everything: claim, branch, test, PR, `CHECK PASSED`, self-merge when green and up to date. Studio-wide additions:

1. **Design before build.** Anything bigger than a few files starts as a `type:design` issue. Its output is a spec with approaches, decisions and open questions, approved by the owner. The spec is then split into tasks in a plan (`docs/superpowers/plans/`), one issue per task.
2. **Definition of done** for any task:
   - Its done-when list is met.
   - GUT tests cover the new logic.
   - `tools/check.sh` passes.
   - Docs/README/CLAUDE.md are updated if controls, flags or rules changed.
   - Anything visual has a `--shot` screenshot in the PR.
   - Anything networked has been run with 2+ local instances.
3. **Playtests**: one scheduled crew playtest per milestone, plus whenever an epic's gameplay lands. Run them from [`docs/qa/test-plan.md`](qa/test-plan.md) (per-feature cases, the release regression checklist, the bug-bash process). Notes go in a `type:design` issue comment. Bugs become `bug` issues.
4. **Bugs**: label `bug`, plus a priority in the title: **P0** (crash/blocker: fix before anything else, per the main-is-red rule), **P1** (broken feature), **P2** (minor).
5. **Assets** (from M7):
   - Source files (`.blend`, `.wav` masters) live outside the repo for now.
   - Exported files go in `assets/<type>/<shared|level id>/<snake_case_name>.<ext>`. Types and what they hold: `models` (.glb), `textures` (.png .jpg .webp), `materials` (.tres), `audio` (.ogg .wav), `music` (.ogg), `fonts` (.ttf .otf .woff2), `ui` (.png .svg), `vfx` (.tres .tscn .png). Commit the `.import` file with each asset.
   - Binaries under `assets/` go through **Git LFS** (`.gitattributes`; `tools/setup.sh` installs the hooks and pulls). `tools/check_assets.sh`, run by `tools/check.sh`, enforces the folders, the names and LFS.
   - Import defaults (`project.godot`): models generate LODs and bake static lighting; textures are VRAM-compressed with mipmaps, which suits 3D. **UI art** should be switched to *Lossless* in the Import dock, which writes it into its `.import` file.
   - `assets/*/shared/sample_*` are the pipeline's test fixtures; leave them in.
6. **No scope creep inside a milestone.** New ideas become issues in a later milestone, or `M12 Launch 1.0` → "post-launch".

## 5. Risks

| Risk | Impact | Mitigation |
|---|---|---|
| **Voice chat** is hard (latency, echo, NAT) and the social deduction depends on it | High | Prototype Steam Voice first in M6 (target ≤ 250 ms mouth-to-ear); no fallback, keep fixing Steam Voice until it's good enough (owner's decision, see `docs/superpowers/specs/2026-11-29-online-voice-design.md`) |
| **P2P over the internet** (NAT, host quality) | High | GodotSteam relay (Steam Datagram Relay) in M6; test across homes before M7 |
| **Saboteur balance**: too strong or too weak | High | Instrument heist outcomes (winner, time, alarm source) from M5; tune every playtest |
| **Art scope** for 4 targets at vertical-slice quality | High | Kit-based modular environments from the style guide; reuse across targets |
| **One host's machine runs all AI** (guards + civilians) | Medium | AI budget per level; performance captures from M5; LOD for distant AI |
| **Godot 4.7 / GodotSteam compatibility** | Medium | Pin versions in `tools/setup.sh`; smoke test in CI |
| **Contributors working in parallel** collide in `heist.gd` | Medium | Split level content out of `heist.gd` in M5 (level framework); keep features in their own scripts |

## 6. Where the work is

- Each milestone has a **`type:epic` issue** listing its tasks and exit criteria. Start there.
- `gh issue list --milestone "M5 Levels + hostages" --search "no:assignee"` shows what's free in a milestone.
- The **first task of every future milestone is its `type:design` spec**. Nothing else in that milestone should be built before the spec is approved, except tasks marked *can start now*.
