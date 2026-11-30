# Progress

> What's been done, newest first, with where it was verified. The milestone plan is `docs/ROADMAP.md`; the backlog is `docs/audit/`.

## 2026-11-29

| Change | PR | Verified by |
|---|---|---|
| First-person hands: generated gloves hold what you carry (one or two hands, bags by the top, a support hand when aiming), jiggle while using, drop and throw out of view; `tools/held_contact_sheet.gd` | #69 | `test_fp_hands.gd` (8), `test_item_models.gd`, `test_holdup*`; the held contact sheet; the `held_items` scenario windowed (36 checks) |
| Crew characters: remote players are the rigged CC0 mannequin in their outfit and player colours with their locker mask, animated from synced state (tied, hands up, aim, crouch, carry, walk/run); `--shot-at`; `tools/crew_contact_sheet.gd` | #68 | `test_crew_body.gd`, `test_network.gd`; two-instance runs (windowed host, two clients): walking, grabbed and tied bodies, then (after the review fixes) masked bodies in staging with no leftover box mask; the contact sheet of every mask; an independent review (fixed: a second box mask and the trim band coming back, mask details facing backwards, outfit shine and glow lost, aiming standing up a crouched player) |
| Multi-storey framework (#259 rev. 2): `Storey` floor rules; walls, slabs, roofs, railings, vents, skylights, drill walls on any storey; basements (ground holes); ceilings per storey; gameplay floor-aware (catching, sight, hearing, reach, areas, lasers, EMP, drops, NPC gravity, falls) | this PR | `test_storeys.gd` (16), the full suite, all dev runs and scenarios, an independent review (9 findings fixed) |
| Art batch 3: obstacle models (pay phone, tape recorder, security panel, jewelry safe, bank vault door) dressed over the gameplay boxes, facing away from their walls | #271 | `test_obstacle_dress.gd` (11: every target on seeds 0 and 1, exact facings, hides when open, the vault door swings, fallbacks); windowed screenshots on all four targets after the review fixes |
| Guns you hold and aim (CC0 Kenney blasters for the pistol and taser; aim down sights on RMB/LT: zoom, sight line, slower move and look, sway, kick; LMB/RT fires; others see the gun raised) and hold-up lines while aiming the pistol: Hands up / Phone / Walk with me / Stay here / Count to a hundred / Open the vault, and crowd lines (Everybody on the floor / Nobody move / Phones on the floor), answered in character by temperament, staff and guard state | #267 | `test_holdup_lines.gd` (31), `test_item_models.gd`, `test_weapons.gd`; the `holdup_lines` scenario headless and windowed (28 checks, screenshots); `--dev-stealth-run`; an independent review |
| Art batch 2 from the local pipeline: the four other non-weapon van tools (keycard cloner, spreader, EMP, smoke), depot crates and casino cash boxes | #265 | `test_item_models.gd`, `test_asset_budgets.gd`; `held_items` windowed (all ten tools, 36 checks); casino and depot screenshots |
| Proximity voice chat (Steam Voice): push-to-talk V / open mic, host-relayed unreliable packets, 80 ms jitter buffer with catch-up, 3D at the speaker's head (full ≤ 3 m, silent at 20 m, walls muffle), speaking icon, per-player mute, spectator routing (players never hear spectators), latency estimate in `--log`; `--voice-test` and `tools/voice_check.sh` | #127, #62 | `test_voice_rules.gd`, `test_voice_jitter.gd`, `test_steam_voice.gd` (FakeSteam); `tools/voice_check.sh` (host, player, mid-heist spectator; fails when routing is broken); windowed client with the real audio driver (3D path, clean exits). **Not yet:** a real two-home Steam test (K19) |
| Playtest fixes: guards no longer freeze for joined players after Play again (K17); guards and cameras warn before the alarm (K18); `--restart-after` | #266 | `session_check.sh` case C (fails without the fix), a host + client run after Play again (0.1 m apart), `test_detection_warning.gd` (11), the full suite and scenarios |
| First art from the local ComfyUI pipeline: generated, palette-snapped models for the six bank van tools and the loot bags; what you carry shows in the corner of your view (K7, partly) | #262 | `test_item_models.gd`, `test_asset_budgets.gd`; the `held_items` scenario (windowed: rack and each tool in view, 24 checks) |
| Big maps framework (#259): roofs, stairs, crouch-only vents, skylights, drill walls, `approaches()` + ways in on the brief, a crouch-sized player capsule, `ApproachCheck` and `--dev-route-run`; the bank expanded to five ways in (inside job, roof skylight, janitor's vent, through the cafe, loading dock); guard steering fix (stale skip index after a repath) | #263 | `test_map_approaches.gd` (12: every way in walkable on seeds 0-2, blocked with its gates shut, needs floor; guard paths through the new doors; the phone stays at the target), the full suite, `npc_life`/`bank_stealth` scenarios, `--dev-route-run` headless, an independent review (10 findings fixed) |
| NPC life: rigged, animated NPCs (CC0 mannequins retargeted to Godot's humanoid profile), idle activities by temperament, NPC-to-NPC chats with overheard intel, chatting guards (distracted) and customers/staff up while casing | #260 | `test_npc_life.gd` (16), the `npc_life` scenario windowed and headless, 8 seeded headless heists on all 4 targets, windowed perf on bank and casino (59 fps), an independent review |
| Host-side movement guard: a player's actions are ignored for 2 s after an impossible move (K15 follow-up) | #257 | 24 unit tests; a two-instance run (a 13.3 m teleport flagged, the door stayed shut, an honest hold after the pause opened it); a 60 s honest bot client with a restart: no flags |
| Client RPC validation: host-timed holds, capped struggle taps (K15) | #254 | `test_rpc_validation.gd`; a two-instance run (an instant request refused, an honest hold accepted) |
| Advanced training: casing, masks, tapes and takedowns (K9, partly) | #252 | `test_tutorial.gd`, `--dev-tutorial-run` |
| Police assault in overtime (K4) | #249 | `test_assault.gd`; `--dev-assault-run` re-run 2026-11-29: two officers from two entries, an escape from the van, a player caught deep inside after 3.8 s |
| Skill interactions: drill jams, lockpick pins (K6, partly) | #237 | `test_skill_checks.gd` |
| Readable native crash reports: Windows template with debug symbols, symbol upload, the missing Windows crash handler shipped, `--native-crash-test` | #221 | Export runs 46293676292 / 46294285652; a forced crash in the exported Windows build reached Sentry as a minidump with engine file:line frames (HEIST-ROULETTE-3); 708 unit tests |
| Stealth movement: crouch, footstep gait and noise, stance-based sight | #216 | 13 unit tests, all dev runs, a crouched screenshot, an independent review (7 fixes) |
| Claude setup: 11 specialist agents, 9 vetted skills | #214 | Source review (licences, scripts, permissions) |
| Mid-heist surprises (patrol car, shift change, power flicker) | #212 | 8 tests, a real headless session fired one |
| Planning board (inside man, phone tap, cleaner) | #211 | 7 tests, a screenshot of the signs |
| Mobile phones and frisking | #210 | 10 tests, dev runs |
| Hostage negotiation | #209 | 10 tests |
| Security tapes | #208 | 9 tests, dev runs |
| Casing (start unmasked, mask up) | #202 | 8 tests, a screenshot |
| Non-lethal weapons (pistol hold-ups, warning shots, taser) | #200 | 16 tests, the stealth-run weapons part |
| Radio check-ins removed | #196 | Tests |
| Takedowns, bodies, pay phones | #189–#195 | Tests, `--dev-stealth-run` |
| Phase 1 baseline audit and project docs | this PR | Runtime baseline (`PERFORMANCE.md`), `PLAYTEST_REPORT.md` |

Earlier milestones (M1–M9: core heist, saboteur, van tools, levels and hostages, online, progression, content) are summarised in `docs/ROADMAP.md` §2 and `docs/DESIGN.md`.
