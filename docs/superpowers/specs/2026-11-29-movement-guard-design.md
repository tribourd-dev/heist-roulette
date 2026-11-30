# Movement guard: host-side movement sanity check (#255)

> 2026-11-29. Issue #255 (K15 follow-up, `docs/qa/rpc-audit.md` "Not covered"). Owner-approved response: **A, refuse actions**.

## Why

Movement is owner-authoritative: each player's machine moves its own body and sends the position (`player.gd` `_publish` → `$Sync`). Every host range check (`INTERACT_RANGE`, takedown reach, takes, `HoldGate.MOVE_LIMIT`) trusts that position. A modded client can teleport next to the vault, crack it (K15 still makes them hold E), and teleport back, or simply outrun everything. In co-op that's mostly self-harm, but the **saboteur** is effectively an opponent, so a cheating saboteur ruins the game for the rest of the crew.

## Goals

- A client that moves further than any honest player could gains nothing from it: for a short time after, the host ignores that player's **actions**.
- Honest players never trigger it, including under lag where position updates arrive bunched together.
- Cheap: O(1) per received position update, nothing per frame.

## Non-goals

- **Moving the cheater back** (option B, rejected): no correction RPC, no fight with owner authority, no rubber-banding on a false positive.
- **Stopping a cheater from flying around and scouting.** Accepted: they see more, but can't act on it.
- **Vertical checks.** Levels are near-flat, and falls are fast and legitimate. Horizontal (XZ) distance only.
- **Kicking or banning, or telling the player.** Friends play together; the host log is enough.
- Wall-clipping (walking through walls at normal speed). That needs host-side collision checks; out of scope.

## Anti-goals

- An honest player sees "nothing happens" when pressing E because of lag. That's worse than the exploit. Thresholds err generous.
- Growing `game.gd` / `heist.gd` with the logic. It lives in its own script.

## Approaches considered

| | How | Verdict |
|---|---|---|
| Per-update speed | distance / time between two updates > limit → flag | **Rejected**: two updates arriving bunched (0 ms apart) look infinitely fast. |
| **Distance allowance (picked)** | a per-player allowance refills at a bit over sprint speed, up to a reserve; each update spends the distance moved; overdrawn → flag | Tolerates bunched updates (they fit in the reserve); a teleport overdraws it. Pure function, easy to test. |
| Host re-simulation | the host replays each player's movement with collision | Rejected: heavy, duplicates `player.gd`, and would need inputs, not positions. |

Response options (owner chose **A**): **A** refuse actions for a moment; B snap back; C log only.

## Design

### `MoveGuard` (new: `scripts/gameplay/move_guard.gd`)

Pure logic, in the style of `HoldGate`:

```
const MAX_SPEED := 9.0      # m/s: sprint 7.0 + 25 % slack, rounded up
const RESERVE := 4.0        # m: bunched updates (~0.45 s of sprint) fit
const PAUSE := 2.0          # s: actions refused after a violation
const GRACE := 3.0          # s: after a respawn, any jump is accepted (covers the round trip)

## state: {pos: Vector3, t: float, allowance: float, paused_until: float, grace_until: float}
static func step(state: Dictionary, pos: Vector3, now: float) -> bool  # true = violation
static func paused(state: Dictionary, now: float) -> bool
static func grace(state: Dictionary, now: float) -> void
```

`step` is called **at most once per host physics frame per player**, with that player's latest `net_position`. Updates that arrive in the same frame (a burst after a host hitch, or a Wi-Fi drop clearing) collapse into one measurement over the real time that passed:
1. First update for a player: store `pos`, `t`, `allowance = RESERVE`; no violation.
2. `allowance = min(RESERVE, allowance) + (now - t) * MAX_SPEED`. The **stored** allowance is capped at `RESERVE`, but the refill for *this* gap isn't. So a long gap (lost packets, a frozen host) allows as much movement as the gap could honestly hold.
3. `moved` = XZ distance from the stored `pos`.
4. In grace (`now < grace_until`), or the stored `pos.y < -5` (fell off the map; `player.gd` puts them back at spawn): accept and re-baseline, allowance back to `RESERVE`.
5. Otherwise `allowance -= moved`. If `allowance < 0`: violation. Set `paused_until = now + PAUSE`, then accept the new position as the baseline with `allowance = RESERVE`, so one teleport costs one pause, not a permanent lockout.
6. Store `pos`, `t`.

*Builder-check call:* a cheater who stops sending updates for a while can then jump `MAX_SPEED ×` that gap. That's indistinguishable from honest lag, and they freeze on everyone's screen meanwhile. Accepted.

### Host node

A host-only node (the builder picks where it's instanced, e.g. as a child of the heist created in `heist._ready`; **not** in `game.gd`). It:

- watches each **remote** player's `$Sync.synchronized` signal (the raw arrival, not the interpolated render position) and marks that player as updated; in its `_physics_process` it calls `MoveGuard.step` once for each updated player, with the player's `net_position` and `Time.get_ticks_msec() / 1000.0`;
- prints `[move-guard] peer %d moved %.1f m in %.2f s: actions paused` on a violation;
- calls `grace` for every player when the host restarts the heist (`_respawn_players`), and when a player spawns (including a mid-heist spectator getting a body) or the level changes. Grace starts when the host sends the restart; `GRACE` (3 s) covers the round trip to the client and back (*builder-check call*: a round trip over 3 s is unplayable anyway);
- forgets a player on `Network.player_disconnected`; resets everything in `heist.reset_state()`.

The host's own player and tutorial bots are never checked (same rule as `hold_ok`: the host is the authority, and the scripted dev runs teleport the host's player).

### Where actions are refused

`heist.move_ok(sender) -> bool`: true for the host, bots, and anyone not paused. Called at the top of:

- `heist.hold_ok` (before the `time <= 0` shortcut), which already covers every `request_interact` (heist, obstacles, job, jammer, hostage clone), the take and the drag;
- `heist._record_start` (hold starts);
- each `request_action_start`: `hostages`, `restraints`, `takedowns`, `teller`, `weapons`.

Also gated, because they act on position alone without an RPC (*builder-check call*):
- **securing carried loot in the van zone** (`heist.gd`, the per-frame check around the van): a paused carrier's bag waits, and secures once the pause ends if they're still in the zone;
- **getting away** (`_escape`, the green-zone check): a paused player doesn't count as in the van until the pause ends.

Actions **already running** (a drag, hold-up or takedown begun before the jump) aren't cancelled: they started legitimately, and they already re-check reach every tick.

A source-grep test (like K15's) asserts each of those calls `move_ok(`. Not gated: `request_drop`, `request_throw` (throw distance is from the carrier's position, but throwing loot isn't worth guarding), `request_mask_up`, `request_struggle_tap`, `request_action_end`, `tutorial.request_skip`.

No new RPC, so no `PROTOCOL_VERSION` bump.

### Legitimate jumps (must not trigger)

| Jump | Handled by |
|---|---|
| Respawn on Play again / restart | `grace` when the host calls `_respawn_players` |
| Falling below the map (`y < -10` → spawn) | step 4: previous `y < -5` |
| First spawn, joining mid-heist as a spectator then spawning, level change | first update = baseline; `grace` on spawn / level build |
| Being dragged while tied | `Hostages.follow_step` moves at most `DRAG_SPEED × 1.3`, under `MAX_SPEED`. Test it. |
| Sprinting, jumping, carrying | all ≤ 7 m/s horizontal |
| Lag bursts | `RESERVE` |

## Acceptance criteria

1. **Teleport refused:** a client that jumps 10 m in one update has `request_interact` / take / takedown / hold start refused for `PAUSE`, then accepted again. Unit test + two-instance run (a probe like K15's).
2. **Speed refused:** sustained 15 m/s for 1 s flags; sustained 8.5 m/s never does. Unit test.
3. **Lag tolerated:** a 0.4 s burst, and a 2 s gap (lost packets or a frozen host) with honest sprinting, measured as one step, don't flag. Unit test.
3b. **Position-only gates:** a paused carrier standing in the van zone doesn't secure the bag until the pause ends; a paused player isn't counted at the getaway. Unit test.
4. **Every legitimate jump in the table** has a test that it doesn't flag.
5. **Honest run:** a two-instance run with a `--bot` client walking for 60 s, plus a restart, prints no `[move-guard]` line.
6. **Gates wired:** source-grep test for every caller listed above; host and bots exempt.
7. `docs/qa/rpc-audit.md` updated (movement row; remove from "Not covered"); `tools/check.sh` CHECK PASSED.
8. **Human playtest:** two homes at real latency, nobody's actions are ever ignored. **(human playtest)** Done 2026-11-30: the owner ran it and reports it looked good (no numbers recorded).

## Left to the builder

- Exactly where the host node is instanced, and how it finds players as they spawn (`players_root.child_entered_tree` or similar).
- Whether `--debug-overlay` shows paused peers (nice, not required).
- Tuning `MAX_SPEED` / `RESERVE` if the honest-run test shows a near miss. Change the constants, not the shape.
