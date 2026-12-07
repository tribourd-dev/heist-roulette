# Client RPC audit (K15)

> 2026-11-29, issue #253. Every `@rpc("any_peer")` function: what a client sends, and what the host checks before acting. **Update this table when you add a client-callable RPC.**

All of them share these properties:

- **Sender identity comes from the network** (`multiplayer.get_remote_sender_id()`, through each script's `_sender()`). A client can't claim to be someone else. `Network.bot_sender` is only set by the host itself, for tutorial bots.
- **The host re-derives what's allowed from its own state.** It calls `get_interaction`, `get_takedown`, `get_take` or `can_act` again, rather than trusting what the client thought it was offered.
- **Spectators and players who left have no body** (`get_player()` is null), so body-based requests do nothing.
- **A player who just moved further than anyone could is ignored for a moment** (#255, `MoveGuard` / `MoveWatch`, `heist.move_ok`). Every action request above, plus securing loot in the van and the getaway, waits out a 2 s pause.

| RPC | Client sends | Host checks |
|---|---|---|
| `heist.request_interact(target)` | a target id | the offer for that sender; flat range ≤ `INTERACT_RANGE` + 1; **a host-timed hold** (`hold_ok`) |
| `heist.request_hold_start(target)` / `request_take_start(target)` | the target an E / T hold began on (K15) | the sender has a body; target length ≤ 128; records sender, time and position (`HoldGate`) |
| `heist.request_mask_up()` | — | heist active; sender is in `unmasked_ids` |
| `heist.request_drop()` | — | the sender's own carried item or body only |
| `heist.request_take_target(target)` | a target | the `get_take` offer (a bag, or a body to pick up, #853); both bodies within `INTERACT_RANGE`; **host-timed T hold** (the untimed `request_take(from)` was removed) |
| `heist.request_throw()` | — | heist active; `can_act`; the sender's own carried item |
| `crowd_read.request_interact(target)` (chat a customer up, NPC life #258) | a `civ:` target | the offer for that sender (casing, unmasked, within `NpcTalk.CHAT_RANGE`); **host-timed hold** (`hold_ok`); a per-NPC limit (`NpcTalk.CHAT_LIMIT` a minute) so nobody is pinned or farmed for intel |
| `npc_talk.request_interact(target)` (chat a guard or staff up) | a `guard:` / staff target | the offer for that sender (casing, unmasked, in range, the guard awake and calm); **host-timed hold**; the same per-NPC limit |
| `heist._level_built(id)` | a level id | `id == level_id`, so stale acks are ignored |
| `obstacle.request_interact(target)` | a target id | the offer; range ≤ `INTERACT_RANGE` + 1; **host-timed hold** |
| `job.request_interact(target)` | `"job"` | the offer (action jobs, within `ACTION_RANGE`); **host-timed hold** |
| `jammer.request_interact(target)` | `camera:<name>` | the camera exists; eye within range + slack; no wall between; **host-timed hold**; then charge and cooldown in `_jam` |
| `hostages.request_interact(target)` | `civ:<name>` | the clone offer; `CLONE_RANGE`; **host-timed hold** |
| `planning.request_interact(target)` | a sign id | the offer, **and sender is the host** |
| `hostages / teller / restraints .request_action_start(kind, id)` | a hold kind | the kind must match the host's own offer; reach; the action is **timed on the host** and re-checked every tick |
| `takedowns / weapons .request_action_start(target)` | a target | `get_takedown` for that sender; **timed on the host**, re-checked every tick; cooldowns and charges on the host |
| `holdup_lines.request_line(line, target)` (#267) | a line id, a target | `say_line`: heist active, `can_act`, `move_ok`, the pistol in hand, a known line, per-speaker cooldowns (1 s, crowd 6 s), the target in reach and sight (`Weapons.reachable`), the line in the host's own `available()` for that target. The client's `aiming` flag only adds 2 m of reach (an honest client could aim anyway) |
| `… .request_action_end()` | — | ends only the sender's own action |
| `restraints.request_loosen(on)` (#853) | a bool: holding Jump | only the sender's own ropes; ignored unless the sender is tied; the progress (20 s in all) is **timed on the host** |
| `punches.request_wriggle()` (#411, #853) | — | the sender is carried and not tied; **a token bucket: 15 taps a second, bursts of 4** (K15); 8 taps per carry |
| `restraints.request_interact` | — | does nothing |
| `tutorial.request_skip()` | — | `can_skip` (shown after `SKIP_AFTER`) |
| `punches.request_punch(aim)` (#332) | an aim direction | the sender has a body, is free (`can_act`: not caught, tied, held, unmasked, staggered or knocked out), hands empty (no item or body in your arms); one per 0.6 s per peer, refused requests too; a finite aim; after a 0.15 s wind-up the host sweeps from the sender's own position (1.6 m, line of sight) and resolves every effect itself. No lag compensation: a target that steps back during the wind-up is missed |
| `hostages.request_knot(hit)` (#279) | a bool: "the needle was in the gold on my screen" | only the actor of a tie that's paused at its knot; one answer ends the knot either way. The host owns the pause, the progress and the cost (a slip: −1 s and a yelp); a missing press slips after 4.5 s. A modded client can always claim a hit: that only matches a perfect press, the tie still takes its full time (same trust as the lock pins, #228) |
| `pings.request_ping(path, pos)` (#275) | a node path under the level (or ""), a point | the sender has a body (no spectators); one ping per 0.5 s per peer; the path stays inside the level (no `..` or absolute paths, ≤ 128 chars) and its node is near the point; the point within 60 m and in the sender's line of sight (standing or crouched eye); the host classifies the target itself |

## Host-timed holds (K15)

"Hold E" is timed on the player's own machine (`player.gd`), which then sends `request_interact`. Before K15, a modded client could send that at once and crack the vault, pick a lock or cut a gate instantly.

How it works now:
- The client also sends `request_hold_start(target)` the moment a hold begins.
- The host (`HoldGate`, `heist.hold_ok`) only accepts the finished request when at least the hold's `time` has passed since that start, minus slack for jitter or a late start packet: a quarter of the hold, at least `HoldGate.SLACK` (0.35 s).
- The start must be recent (within `MAX_AGE`, 30 s, past the hold), and the player must still be within `MOVE_LIMIT` (2 m) of where they started. So a hold can't be "charged" at spawn, or started across the map.
- One start allows one use. Starts are cleared on Play again (`reset_state`) and when the player leaves.
- "Hold T" (take a teammate's bag, pick up someone down or tied) works the same way with its own table (`request_take_start`), so an E hold can't pay for a T action.
- The host's own player and tutorial bots aren't timed: the host is the authority anyway, and the scripted dev runs rely on it.

**Cost:** a start packet delayed by more than the slack can refuse an honest hold. The player simply holds again.

**Limit:** very short holds are barely timed. With the 0.35 s minimum slack, picking up (0.35 s) is effectively instant, and the van alarm (0.75 s) save well under half a second. That's accepted: skipping them gains nothing meaningful.

**Verified:**
- `test_rpc_validation.gd`;
- a two-instance run (a host plus a joined client). The client's instant `request_interact("office_door")` was refused (the door stayed shut), and a hold reported with `request_hold_start` was accepted after `DOOR_BREAK_TIME` ("office door broken open").

## Movement guard (#255)

Movement is owner-authoritative by design (`player.gd`): each peer sends its own position, so range checks trust it. The host can't stop a modded client teleporting, but it makes a teleport worthless:
- `MoveWatch` (host only) feeds each remote player's synced position to `MoveGuard` once per physics frame.
- Each player has a movement allowance: it refills at `MAX_SPEED` (9 m/s, sprint + 25 %), holds up to `RESERVE` (4 m) for lag bursts, and a long gap allows what the gap could honestly hold. Each update spends the horizontal distance moved.
- What's left of a lag gap's allowance lasts `BANK` (0.5 s), so a burst of queued updates split over two host frames isn't flagged.
- Overdrawn: the host prints `[move-guard] peer … moved …`, `move_ok` refuses that player's actions for `PAUSE` (2 s), and whatever they carry is dropped where they last stood honestly (so teleporting loot to the van is pointless). The player isn't moved back.
- Exempt: the host and tutorial bots; respawns and level builds (`GRACE`, 3 s); falling off the map.
- Real latency: the owner ran a two-home session on 2026-11-30 and reports it looked good (no honest player's actions ignored; no numbers recorded).

**Not covered:**
- A cheater can still fly around and scout, or teleport, wait out the 2 s and then act (pick up a bag, crack a lock). The pause only delays them.
- A client that goes silent for a while can then jump `MAX_SPEED ×` the gap. That looks the same as honest lag, and they freeze on everyone's screen meanwhile.
- Walking through walls at normal speed (needs host-side collision checks).
- Vertical movement isn't checked (levels are near-flat).
