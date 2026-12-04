# The Informant: build plan

> **Team note:** each task below is one GitHub issue under a `type:epic` "The Informant". Claim the issue, then follow `CLAUDE.md`: branch, GUT tests, `tools/check.sh` → `CHECK PASSED`, PR with `Closes #N`, self-merge when green and up to date. **Depends on** says which tasks must be merged first.

**Spec:** [`../specs/2026-12-03-informant-design.md`](../specs/2026-12-03-informant-design.md). Read it first: the rules and numbers live there, and change there first.

**Goal:** the saboteur wins only by gathering evidence, calling it in from a pay phone and riding the van into a sting. A crew that fails on its own no longer hands them the win. Every cut phone line can be repaired.

## Global constraints

- Host-authoritative: clients only send requests, and the host re-checks role, range, state and hold time on every use.
- The saboteur's missions and progress travel by `rpc_id` to the saboteur only: never in a `MultiplayerSynchronizer`, a synced var, a node or group name, or a client `print`. The sting's clock is host-only; only its *visible* result (the florist van) is synced.
- Nothing names the informant before the reveal.
- New features in their own scripts (`informant.gd`, `sting.gd`), children of `heist.gd`, hooked in with a few lines. Don't grow `game.gd` or `main.tscn`.
- Tuning numbers are named constants at the top of their script, with the spec's values.
- New dev flags go in `Network.parse_dev_args()` with a test in `tests/unit/test_network.gd`, plus the CLAUDE.md and README tables.
- New text: `tr()` / `I18n`, then `python3 tools/i18n/extract.py`.
- Rollback: each task is a small PR; the rules switch (task 1) is the only behaviour change that needs the rest, and it lands behind the others.

## Tasks

### 1. Phone line repair (`pay_phone.gd`)

Stands on its own. Useful even before the rest (the crew can undo a mistaken rip).

- [ ] Keep *how* a phone was disabled: `cut` (bolt cutters) or `ripped`, synced, plus `repairs: int`.
- [ ] A disabled phone offers anyone "Splice the line" (5 s, quiet) or "Rewire the phone" (10 s, a 3 m noise at the end). It works again (`works()`), and civilians can call from it again.
- [ ] The label shows "PAY PHONE (spliced)" / "(taped together)" after a repair; tape on the cord mesh.
- [ ] `heist_event` `phone_repaired` `{by, how}`; the blooper reel can use it.
- [ ] Tests (`test_pay_phone_repair.gd`): cut → splice, rip → rewire, repeated cycles, a civilian's call after a repair raises the alarm, the label on a client.
- [ ] Record the tape and the two sounds in `docs/ASSET_MANIFEST.md`.

### 2. The `call_home` Chaos objective

**Depends on:** 1 (a repaired phone has to count as working).

- [ ] Add `call_home` to `Objectives` (Chaos pool): hold E 3 s on a working phone, prompt "Make a call". Completes on `phone_call` `{by, kind: "home"}`.
- [ ] Tests: dealt like any Chaos objective, completes once, not on a dead phone.

### 3. Evidence missions (`informant.gd`)

**Depends on:** nothing (stub the call in task 4).

- [ ] New `Informant` node, a child of `heist.gd` next to `SaboteurLevers`. At the deal, the host picks 2 missions from `Informant.POOL` with the deal's seeded RNG; it sends them to the saboteur by `rpc_id`.
- [ ] Each mission listens to existing `heist_event`s (spec table). Add any event that's missing (for example a `tool_used` on an obstacle, if `hands_on` has none). `tag_bag` reuses `SlapstickSabotage`'s T-on-a-bag hold, as a separate host-only mark.
- [ ] Progress goes to the saboteur by `rpc_id`; `done() -> bool` on the host.
- [ ] Tests (`test_informant_missions.gd`): each mission completes on its event and not on a near miss; never two of a kind; nothing in synced state (copy the role-secrecy test's approach).

### 4. The call and the sting (`informant.gd`, `sting.gd`, `pay_phone.gd`)

**Depends on:** 1, 3.

- [ ] `PayPhone._offer`: once the informant's missions are done, offer the saboteur "Make a call" (4 s) on a working phone; the same wording as `call_home`. Before that, their normal crew prompts.
- [ ] The call: a 6 m dial sound, `phone_warm()` for 30 s, `phone_call` `{by, kind: "contact"}` (host only; never broadcast with `by`).
- [ ] `Sting` (host clock, `STING_SETUP` 75 s, `TELL_AT` 25 s): spawns the florist van placeholder (synced, so every peer sees it) at a fixed spot per level in sight of the getaway van (add a `sting_spot` to each level; the Grand Bank too). `in_place() -> bool`.
- [ ] Reset on Play again.
- [ ] Tests (`test_sting.gd`): no van before the call or before 25 s, the van on a client at 25 s, in place at 75 s, the alarm doesn't cancel it, a reset clears it.
- [ ] Record the florist van and the dial sound in `docs/ASSET_MANIFEST.md`.

### 5. The new win rules and the levers (`heist.gd`, `saboteur_levers.gd`)

**Depends on:** 4.

- [ ] `decide_winner(s)` takes `sting_in_place` and the saboteur's state (aboard and free, or not) and returns the spec's table: `saboteur`, `crew` or `none`. A failure on the crew's own (SWAT, all caught, short getaway) is `none`.
- [ ] Retire the tip lever (`tip()`, `can_tip()`, `TIP_*`, the tip banner, the phone's tip prompt). Keep `phone_warm()` for the call.
- [ ] The stall: available once the call is made, not on the alarm.
- [ ] `progression.gd`: `none` with a saboteur pays the saboteur the loss pay; the short-share rules stay.
- [ ] Update every test that asserted the old rule (`grep -rn "saboteur" tests/unit` for `decide_winner`, the levers and progression).
- [ ] Tests (`test_informant_rules.gd`): every row of the spec's table, the informant tied and left behind, the informant held at the moment the van leaves.

### 6. Role card, results, reveal, sabotage tasks

**Depends on:** 5.

- [ ] `RoleCard.secret_lines("saboteur", …)`: the informant's lines, missions with ✓, then the call, then "The sting is in place".
- [ ] Results screen and reveal: "X was the informant", the three new result lines.
- [ ] Blooper reel: the call and repairs.
- [ ] `SabotageTasks.BY_LEVEL`: rewrite for the new goal (spec "What happens to today's levers").
- [ ] Extract strings; update the role card and results tests.

### 7. Tutorial part 2 and the practice warehouse

**Depends on:** 6. Settle the spec's open question first (the warehouse rule).

- [ ] Part 2 steps: see your missions, do one, find the phone (a bot cuts it; splice it), make the call, spot the florist van, be on the van. Part 1's reveal line mentions the phone.
- [ ] `--dev-tutorial-run` and `--tutorial-part=2` pass.

### 8. `--dev-informant-run` and the docs

**Depends on:** 6.

- [ ] A dev run (host + 2 bots, bank, seed 0) as in the spec's criterion 7, ending `[informant-run] done: 3/3`; a client check like `--dev-statue-run` (the florist van and a repaired label seen on the client).
- [ ] A reachable-phone check on every target (criterion 8), in the route run or its own line.
- [ ] Update `docs/DESIGN.md` §4 (goal, levers, win/lose), §tutorial, the payout lines; `CLAUDE.md` and README flag tables; `docs/TESTING.md`; `docs/PROGRESS.md`.
- [ ] Add the human playtest questions from the spec to `docs/PLAYTEST_REPORT.md`, marked for humans.
- [ ] Independent review (`.claude/agents/qa-reviewer.md`) of the whole loop: role leaks, a phone that can't be reached or repaired, a van that can leave with the informant on a technicality.

## Order

```
1 phone repair ──► 2 call_home
      │
      └──────────► 4 call + sting ──► 5 win rules ──► 6 UI ──► 7 tutorial
3 missions ───────┘                                    └─────► 8 dev run + docs
```

Tasks 1 and 3 can run in parallel. Task 5 is the only one that changes who wins. Until it lands, the game plays as today.
