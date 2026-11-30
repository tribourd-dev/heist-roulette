# Progress

> What's been done, newest first, with where it was verified. The milestone plan is `docs/ROADMAP.md`; the backlog is `docs/audit/`.

## 2026-11-29

| Change | PR | Verified by |
|---|---|---|
| NPC life: rigged, animated NPCs (CC0 mannequins retargeted to Godot's humanoid profile), idle activities by temperament, NPC-to-NPC chats with overheard intel, chatting guards (distracted) and customers/staff up while casing | this PR | `test_npc_life.gd` (16), the `npc_life` scenario windowed and headless, 8 seeded headless heists on all 4 targets, windowed perf on bank and casino (59 fps), an independent review |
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
