# Quality scorecard

> Assessments with evidence, no invented numbers. Confidence is how sure we are given the evidence we have. "Human playtest needed" means automation can't settle it.
>
> **Updated 2026-11-29 (Phase 10)** from an independent studio review by three reviewer groups:
> - design and experience;
> - presentation and accessibility;
> - engineering and release.
>
> They used input-driven scenarios, windowed screenshots, telemetry, the code and the docs. **No human has playtested the game.** The Phase 1 baseline is in git history (`baseline-2026-11-29`).

| Category | Current assessment | Evidence | Main weaknesses | Next improvement | Effort | Confidence | Human playtest? |
|---|---|---|---|---|---|---|---|
| Fun and engagement | Promising, unproven | Hidden saboteur, secret objectives, casing that reads the crowd; a full heist plays end to end through real input (`jewelry_heist`) | The loud half has no climax yet (K4; police assault #226 being built); solo bank stealth wasn't achievable by a patient bot | Land #226; a 4-player bank playtest | L | Low | **Yes** |
| Originality | Good | A saboteur in a co-op heist; temperament reading while casing; public perks | The traitor pillar lives in voice chat (no ping, no accusation) | A ping or mark key; then an accuse-at-the-van vote (needs owner sign-off) | S / M | Medium | Yes |
| Game feel | Solid mechanics, feel unverified | Movement scenario at 30, 60 and 144 fps: walk 4.5, sprint 7.0, crouch 2.2; bob, landing dip and sprint FOV; jump buffer and coyote time | No hands or held items (K7); most interactions are holds, part offset by pins and jams (#228) | Placeholder viewmodel; a small kick on takedowns and alarms | M | Medium | **Yes** |
| Gameplay depth | Wide, deepening | Pins, jams, temperaments, perks, guard search, surprises, hostages, negotiation | The same job every heist until #227; no challenges | The job (#227); challenges | M | Medium | Yes |
| Replayability | Moderate | Seeded layouts with mirroring, variants, temperaments per seed, surprises, random saboteur and objectives | Only 5 perks; programmer-art unlocks; no long-term goals | The job; challenges and achievements players can see | M | Medium | Yes |
| NPC intelligence | Alive, readable | Search and call (#224); K11 steering fix; stuck recovery; temperaments, now with visible idle activities (bold lean, nervous fidget); guards stop to chat and are distracted; customers gossip; overheard and chatted-out intel about the job (2026-11-29) | All three bank guards converge within about 3 s of an alarm; chat frequency tuned by bot only | Stagger responses by distance; tune chat frequency in a human playtest | S–M | Medium | **Yes** |
| Physics interaction | Stable, light | Props and swinging doors (#229); jump and landing checks; no stuck NPCs in reachability tests | No stress test of throws and drags; lag behaviour untested at 4 players | A throw and drag scenario; a `--net-delay` 4-player run | S | Medium | Partly |
| Level design | Solid greybox | 5 levels; reachability for every target and layout (`test_mission_reachability.gd`); ceilings per building | Bank hall guard covers the hall (solo); tuned by bot, not people | Solo guard tuning after a human solo test | S–M | Low–Medium | **Yes** |
| Immersion | Low (greybox) | Ceilings hide the sky; captions; adaptive music hooks | Capsules, generated blips, no room acoustics, no ambience | Art and audio per `ASSET_MANIFEST.md`; a reverb bus and a muffle through walls | L (+ assets) | High | Yes |
| Animation | NPCs animated (crew not) | Rigged CC0 mannequins on Godot's humanoid profile: walk/run by real speed, idle, talk, cower, tied, out cold, hands up, phone, kneeling at the vault (`NpcBody`, `npc_life` screenshots) | Crew still capsules; no first-person hands; generic mannequin look (2.7k tris each) | Crew on the same rig (#68); hands (#69); styled characters | M / L | High | Partly |
| Audio | Architecture ahead of content | Buses with ducking, captioned barks, adaptive music layers (#71, #72, #120); footsteps per surface | Placeholder SFX; no reverb or occlusion; mix unheard | Deliver assets; add the reverb bus; audition the mix | M (+ assets) | Medium | **Yes** |
| UI and UX | Readable, crowded at the start | K12 fixed (captions clear of the results); the results backdrop is solid; menus scale at 3 resolutions; gamepad focus (Phase 10) | The role card covers about 25% of the view in the first seconds (K1 partly fixed); a text-heavy HUD (K3) | Auto-fade or shrink the role card; shorten the status line | S | Medium–High | Yes |
| Accessibility | Strong | Rebinding, colour-blind palette, UI scale, hold-to-toggle, captions, camera motion 0–100%, flashing ≤3 Hz, graphics presets, **gamepad menu focus** (Phase 10) | No caption size or background option; no text-size audit; no haptics | A caption size setting; an 18 px minimum text pass | S | Medium–High | Partly |
| Stability | Good locally | About 850 tests; lint; smoke and session checks; 9 scenarios; `level_soak` (16 swaps, no node or orphan leak, +0.12 MB a cycle); `random_input` | No real-network, long-session or reconnect test. Client RPCs audited and validated (K15, #254, #257) | An RPC validation audit; a 30–60 min 4-player soak over a real network | M | Medium | **Yes** |
| Performance | Good on one machine | Idle host 1.0–1.5 ms of 4 ms; windowed bank 59 fps, 251 draw calls; the pack check | 1% low about 32 fps (slow frames spread through the run, cause open); one dev machine; presets unmeasured | Profile the slow frames; bench a weak and an integrated GPU; set a minimum spec and a default preset | S–M | Medium | Partly |
| Maintainability | Fair | Modules, tests and docs per feature; lint in CI; specialist agents and skills | `heist.gd` 1,464 lines (T2); several contributors change it in parallel | Extract the van and tool rack when it's quiet | M | Medium | No |
| Commercial readiness | Early | Steam, telemetry, export presets, localisation, release-safety tests, a demo build | Steam app id 480 (K14); no human playtests; greybox. Release builds now built and played (`release_check.sh`) | Owner: a real app id, playtests | L | Medium | **Yes** |

## Prioritized improvements (Phase 10)

Ranked by player benefit × exposure × severity, against effort and risk.

| # | Improvement | Who and when |
|---|---|---|
| 1 | The police assault (K4) | WildE-dev, in progress (#244) |
| 2 | Human playtests: solo bank, 4-player bank | Owner (protocol in `PLAYTEST_REPORT.md`) |
| 3 | Gamepad menu navigation (K13) | **Done in Phase 10** |
| 4 | Role card auto-fade or shrink (K1) | Small; touches #225's banner design: offer to its owner |
| 5 | Client RPC validation audit (K15) | **Done**: #254, #257 |
| 6 | Stagger the guard response; solo guard tuning | S each, after the human playtest |
| 7 | Ping or mark key | S; a new issue |
| 8 | Profile the 1% low; set a minimum spec and a default preset | S–M |

## Release assessment

**Stage: playable prototype, close to a vertical slice on the bank.**
- **Playable prototype:**
  - Every target plays start to finish, with real input (scenarios).
  - The automated checks are green.
  - Stability and performance are good on the dev machine.
  - Systems are deep and tested.
- **Not yet a polished vertical slice:**
  - Greybox art and placeholder audio.
  - No animation.
  - The loud climax isn't in yet.
  - Fun has never been tested by people.

**Release blockers** (before a public demo or early access):
1. A real Steam app id, and a two-machine Steam lobby test (K14). Owner.
2. ~~Run a release-template export and play the shipped build.~~ **Done 2026-11-29.** All four presets build. The Windows full game and demo pass `tools/release_check.sh`: connect, every scripted run, the demo lock, and a windowed run at 59 fps. The Linux full game and demo pass too, on CI (`release-check`). Still open: Sentry from a release build with a real DSN, and a Steam lobby (K14).
3. ~~Client RPC validation (K15).~~ **Done** (#254, #257).
4. Human playtests: solo and 4-player, including a 30+ minute online session.
5. The police assault (K4), and art and audio for the vertical slice (#70, #71–#73, #68, #69).
6. A minimum spec and a default graphics preset measured on it.

**Optional:**
- the `heist.gd` split;
- physics interpolation;
- on-change replication (T3);
- a formatter;
- signing the Windows build;
- the memory slope (about 30 KB per level swap).

## Grand Bank, the combined branch (2026-12-03, gb-grand): the one full test

| Category | Change | Evidence | Still open |
|---|---|---|---|
| Stability | The combined stages pass everything automated: the full check, every dev run, both session checks, voice, 21 route seeds | `docs/PROGRESS.md` 2026-12-03 | Two scenarios failed once under heavy load (K46) |
| Multiplayer | The set pieces' synced state checked with a joined client (K35); two client-side resets fixed (the chandelier, the sign's letters) | `--dev-setpiece-run=all` on host and client: 0 final differences | The client watches; nobody has ridden the chandelier or spun the door as a client |
| NPC intelligence | Guards no longer stall the frame chasing someone they can't reach (K47) | 500+ engine errors a minute to 50–70 | The roof sign's ledge is still navmesh nobody can reach |
| Exploits | Closed: a free deposit appointment with the clerk out, tied, panicking or at the fire drill; the freezer as a permanent takedown; a $50,000 payout on the small map from a bad host | QA reviews 1 and 2, with tests | Human playtests |
| Performance | Head Office 60 fps windowed at the hall's door with everything in; host 5.5 ms headless | `tools/bench.sh` | Steam Deck |

## Grand Bank stage 6 (2026-12-03, #356): what changed in the assessment

| Category | Change | Evidence | Still open |
|---|---|---|---|
| Replayability | Up: the Head Office varies its renovation, open shortcuts, the spur, cameras down, patrol direction, the vault lock, the time lock and the day's cash by seed, and has one of eight nights | `test_grand_bank_stage6.gd` (every option of every choice turns up over 300 layouts), `test_grand_bank_nights.gd`, route runs on seeds 0–20 | One way in still wins the planner on 17 of 20 layouts (K42) |
| Level design | The vault reads as the destination (jade, brass, gold shelving, the round door) | `scratchpad/shots_stage6/vault3/` screenshots | Human playtest: does it feel like the big moment? |
| Gameplay depth | Two jobs on the board: a 15-minute headline and a 5-minute quick job | `--dev-grand-run`: three bots 10:35–10:43 (no waiting or hiding), solo 7–8.5 min | The 13–17 minute target is unmeasured with guards awake (K43) |
| Performance | The build 2.1 s to 1.4 s; 60 fps at the worst viewpoint after the owner lifted the caps | `--perf=12` at the hall floor | Steam Deck unmeasured |
