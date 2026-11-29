# Quality scorecard

> Assessments with evidence, no invented numbers. Confidence is how sure we are given the evidence we have. "Human playtest needed" means automation can't settle it. Baseline 2026-11-29 (Phase 1); update it at the end of every phase.

| Category | Current assessment | Evidence | Main weaknesses | Next improvement | Effort | Confidence | Human playtest needed? |
|---|---|---|---|---|---|---|---|
| Fun and engagement | Promising concept, unproven | The saboteur and secret objectives create social tension on paper; no sessions recorded | The loud half is an anticlimax (K4); detection resets easily (K5) | A police assault phase; guard search | M–L | Low | **Yes** |
| Originality | Good | A hidden saboteur in a co-op heist, plus casing unmasked and secret chaos objectives: an uncommon mix | Many mechanics are familiar on their own | Deepen saboteur-specific play | M | Medium | Yes |
| Game feel | Basic | Code: walk/sprint/jump/crouch only; no head bob, lean or footstep audio; screenshots | No animation; all interactions are timers (K6) | Hands and held-item feedback (needs assets); interaction feedback | M | Medium | **Yes** |
| Gameplay depth | Wide, shallow | About 20 systems (README controls); each is one hold or meter | Few decisions inside each system | Skill or risk in interactions; guards that adapt | M–L | Medium | Yes |
| Replayability | Moderate | 4 targets × mirrored layouts × 2-way variants; random surprises; a random saboteur and objectives | The primary goal never changes | A randomized primary objective per heist | M | Medium | Yes |
| NPC intelligence | Functional, predictable | `guard.gd`: patrol, suspicion, chase, investigating noises; civilians run a 9-state machine | No search, no shared alerts, no personalities | Last-known-position search; alerting nearby guards | M | High | Partly |
| Physics interaction | Minimal | Bags on a scripted arc; doors vanish; no RigidBody props | Nothing to knock over or push; no physical comedy | Physics props that make noise; swinging doors | M | High | Partly |
| Level design | Solid greybox | 4 distinct targets with restricted areas, variants and routes; dev runs finish on all | No ceilings (K2), no landmarks or dressing; built in code | Readability pass on the bank; ceilings and lights | M | Medium | Yes |
| Immersion | Low | Screenshots: capsules, flat boxes, sky indoors, text labels everywhere | Greybox; placeholder audio | Ceilings and lighting; fewer floating labels | M (plus assets) | High | Yes |
| Animation | Absent | No AnimationPlayer or AnimationTree | Everything is static capsules | Blocked on #68/#69 assets; procedural squash only | L | High | No |
| Audio | Placeholder | `sfx.gd` plays pitched blips per event; music stems missing | No footsteps or ambience; no spatial mix verified | Wire footsteps and spatial SFX hooks; the audio director in Phase 8 | M (plus assets) | High | Yes |
| UI and UX | Functional, cluttered | Screenshots: role card overlap (K1), a multi-line banner (K3) | Text-heavy; no directional detection indicator | Fix the overlap; trim the banner; a detection arc | S–M | High | Yes |
| Accessibility | Good foundation | `docs/accessibility.md`: rebinding, gamepad, captions, colour-blind palette, hold/toggle, UI scale | Crouch is toggle only; visual noise indicator missing | A noise and stance indicator; a hold-crouch option | S | Medium | Partly |
| Stability | Good | `tools/check.sh` green; about 700 tests; no runtime warnings on 5 levels; smoke and session checks | One timing-flaky pattern left (T1) | Fix T1 | S | High | No |
| Performance | Good for greybox | Host sim 1.4–1.6 ms of a 4 ms budget; 58 fps vsync-bound windowed | No GPU or art-load data yet | Re-baseline with art; Deck pass (#97) | M | Medium | No |
| Maintainability | Fair | Modules, tests and docs per feature; `heist.gd` is 1,407 lines (T2) | Hub file; code-built levels | Keep extracting modules | M | Medium | No |
| Commercial readiness | Early | Steam, telemetry, export and localisation are in place; greybox art; no human playtests | Art, animation, audio and fun are all unproven | A polished bank vertical slice | L | Medium | **Yes** |

**Overall stage: playable prototype.** The systems are complete enough to play every target start to finish, and automated checks are green. Presentation is greybox, and fun has not been validated with players.
